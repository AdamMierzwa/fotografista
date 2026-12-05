unit uColorICM;

// Zarzadzanie kolorem Windows (mscms.dll, ICM) dla profili, ktorych GDI+ nie
// stosuje: CMYK i GRAY -> sRGB (2026-12-05). Profile RGB przelicza nadal GDI+.
// Pomiar wzgledem Little CMS (tools\tmp\icm_win\WYNIKI.md): CMYK FOGRA39 i
// GRAY gamma 2.2 roznia sie najwyzej o 4 na 255.
// Zrodla (Microsoft Learn): CreateMultiProfileTransform (nIntents = 1 albo
// nProfiles), TranslateBitmapBits, BMFORMAT (tabela Remarks: BM_RGBTRIPLETS =
// bajty B,G,R jak pf24bit, BM_CMYKQUADS = bajty K,Y,M,C). Delphi 13 nie ma
// deklaracji mscms - sa ponizej.

interface

uses
  Winapi.Windows, System.SysUtils;

type
  TICMSourceKind = (iskCMYK, iskGray);

  // Przelicza wiersze CMYK albo szarosci do wiersza pf24bit (B,G,R) w sRGB.
  TICMConverter = class
  private
    FSrcProfile, FDstProfile, FTransform: THandle;
    FKind: TICMSourceKind;
    FTmp: TBytes;
    // bajty profili otwartych z pamieci - musza zyc do CloseColorProfile
    FSrcBytes, FDstBytes: TBytes;
  public
    // nil, gdy profilu nie da sie otworzyc albo transformacja nie powstanie.
    class function CreateFor(const AProfile: TBytes;
      AKind: TICMSourceKind): TICMConverter;
    destructor Destroy; override;
    // ASrc: CMYK = 4 bajty na piksel w kolejnosci C,M,Y,K (jak WIC
    // 32bppCMYK), GRAY = 1 bajt; ADst: wiersz pf24bit. False = blad mscms.
    function ConvertRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
  end;

  // Podglad wydruku (2026-12-05): sRGB -> profil druku -> sRGB, opcjonalnie
  // z zaznaczeniem kolorow poza gama druku. Obraz w programie jest w sRGB.
  TICMProofer = class
  private
    FSRGB, FPrinter, FProof, FGamutXf: THandle;
    FSRGBBytes, FPrinterBytes: TBytes;
    FMarks: TBytes;
  public
    // nil, gdy pliku nie da sie wczytac albo transformacja nie powstanie.
    // AGamut = False: bez kontroli gamy (ProofRow nie zaznacza niczego).
    class function CreateFor(const AProfilePath: string;
      AGamut: Boolean): TICMProofer;
    destructor Destroy; override;
    // Wiersz pf24bit (B,G,R) w miejscu. Kolory poza gama -> szary 128.
    function ProofRow(ARow: PByte; AWidth: Integer): Boolean;
  end;

// Profile drukarek z katalogu kolorow Windows (klasa 'prtr', przestrzen CMYK),
// pelne sciezki, posortowane po nazwie pliku.
function SystemPrinterProfiles: TArray<string>;

// Systemowy profil sRGB ("sRGB IEC61966-2.1", 3144 bajty); nil, gdy go nie ma.
// Uzywany tez przy zapisie: osadzany w JPEG, TIFF i WebP (uImageIO).
function SRGBProfileBytes: TBytes;

implementation

uses
  System.Classes, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults;

type
  TProfileRec = record
    dwType: DWORD;
    pProfileData: Pointer;
    cbDataSize: DWORD;
  end;
  PProfileRec = ^TProfileRec;

const
  mscmsDll = 'mscms.dll';
  PROFILE_MEMBUFFER = 2;
  PROFILE_READ = 1;
  BEST_MODE = 3;
  INTENT_RELATIVE_COLORIMETRIC = 1;
  BM_RGBTRIPLETS = $0002;   // bajty B,G,R
  BM_CMYKQUADS = $0020;     // bajty K,Y,M,C
  // Strona BMFORMAT nie podaje wartosci BM_GRAY; $0209 z icm.h, potwierdzone
  // testem (tools\tmp\icm_win\test_icm.py, gray.jpg).
  BM_GRAY = $0209;
  // icm.h; bez tej flagi CheckBitmapBits konczy sie bledem 2020 (test
  // tools\tmp\icm_win\test_gamut.py).
  ENABLE_GAMUT_CHECKING = $00010000;

// mscms.dll ladowany dopiero przy pierwszym pliku CMYK/GRAY (2026-12-05), nie
// na sztywno: brak biblioteki albo ktorejs funkcji w przyszlym Windows nie
// blokuje startu programu - CreateFor zwraca nil i plik otwiera sie zwykla
// droga GDI+ ("profil niezastosowany"). Biblioteka z katalogu systemowego
// (pelna sciezka), zostaje zaladowana do konca dzialania programu.
type
  TOpenColorProfileW = function(pProfile: PProfileRec; dwDesiredAccess,
    dwShareMode, dwCreationMode: DWORD): THandle; stdcall;
  TCloseColorProfile = function(hProfile: THandle): BOOL; stdcall;
  TCreateMultiProfileTransform = function(pahProfiles: PHandle; nProfiles: DWORD;
    padwIntent: PDWORD; nIntents, dwFlags, indexPreferredCMM: DWORD): THandle; stdcall;
  TDeleteColorTransform = function(hxform: THandle): BOOL; stdcall;
  TTranslateBitmapBits = function(hColorTransform: THandle; pSrcBits: Pointer;
    bmInput: DWORD; dwWidth, dwHeight, dwInputStride: DWORD; pDestBits: Pointer;
    bmOutput: DWORD; dwOutputStride: DWORD; pfnCallBack: Pointer;
    ulCallbackData: LPARAM): BOOL; stdcall;
  // paResult: 1 bajt na piksel, 0 = w gamie.
  TCheckBitmapBits = function(hColorTransform: THandle; pSrcBits: Pointer;
    bmInput: DWORD; dwWidth, dwHeight, dwStride: DWORD; paResult: PByte;
    pfnCallBack: Pointer; lpCallbackData: LPARAM): BOOL; stdcall;

var
  MscmsTried: Boolean = False;
  MscmsOK: Boolean = False;
  OpenColorProfileW: TOpenColorProfileW;
  CloseColorProfile: TCloseColorProfile;
  CreateMultiProfileTransform: TCreateMultiProfileTransform;
  DeleteColorTransform: TDeleteColorTransform;
  TranslateBitmapBits: TTranslateBitmapBits;
  // opcjonalna: bez niej podglad wydruku dziala, tylko bez kontroli gamy
  CheckBitmapBits: TCheckBitmapBits;

function SystemDir: string;
var
  Dir: array[0..MAX_PATH] of Char;
begin
  if GetSystemDirectory(Dir, MAX_PATH) = 0 then
    Result := ''
  else
    Result := IncludeTrailingPathDelimiter(Dir);
end;

// True, gdy biblioteka i wszystkie piec funkcji sa dostepne. Proba tylko raz.
function MscmsAvailable: Boolean;
var
  Lib: HMODULE;
begin
  if not MscmsTried then
  begin
    MscmsTried := True;
    Lib := 0;
    if SystemDir <> '' then
      Lib := LoadLibrary(PChar(SystemDir + mscmsDll));
    if Lib <> 0 then
    begin
      @OpenColorProfileW := GetProcAddress(Lib, 'OpenColorProfileW');
      @CloseColorProfile := GetProcAddress(Lib, 'CloseColorProfile');
      @CreateMultiProfileTransform := GetProcAddress(Lib, 'CreateMultiProfileTransform');
      @DeleteColorTransform := GetProcAddress(Lib, 'DeleteColorTransform');
      @TranslateBitmapBits := GetProcAddress(Lib, 'TranslateBitmapBits');
      @CheckBitmapBits := GetProcAddress(Lib, 'CheckBitmapBits');
      MscmsOK := Assigned(OpenColorProfileW) and Assigned(CloseColorProfile) and
        Assigned(CreateMultiProfileTransform) and Assigned(DeleteColorTransform) and
        Assigned(TranslateBitmapBits);
      if not MscmsOK then
        FreeLibrary(Lib);
    end;
  end;
  Result := MscmsOK;
end;

// Profil z pamieci. Bufor musi zyc do CloseColorProfile.
function OpenProfileMem(const ABytes: TBytes): THandle;
var
  P: TProfileRec;
begin
  Result := 0;
  if Length(ABytes) = 0 then Exit;
  P.dwType := PROFILE_MEMBUFFER;
  P.pProfileData := @ABytes[0];
  P.cbDataSize := Length(ABytes);
  Result := OpenColorProfileW(@P, PROFILE_READ, FILE_SHARE_READ, OPEN_EXISTING);
end;

// Systemowy profil sRGB (jest w kazdym Windows z ICM).
function SRGBProfileBytes: TBytes;
var
  Path: string;
begin
  Result := nil;
  if SystemDir = '' then Exit;
  Path := SystemDir + 'spool\drivers\color\sRGB Color Space Profile.icm';
  if FileExists(Path) then
    Result := TFile.ReadAllBytes(Path);
end;

class function TICMConverter.CreateFor(const AProfile: TBytes;
  AKind: TICMSourceKind): TICMConverter;
var
  Src, Dst, Xf: THandle;
  SRGB: TBytes;
  Profiles: array[0..1] of THandle;
  Intent: DWORD;
begin
  Result := nil;
  if not MscmsAvailable then Exit;
  SRGB := SRGBProfileBytes;
  if Length(SRGB) = 0 then Exit;
  Src := OpenProfileMem(AProfile);
  if Src = 0 then Exit;
  Dst := OpenProfileMem(SRGB);
  if Dst = 0 then
  begin
    CloseColorProfile(Src);
    Exit;
  end;
  Profiles[0] := Src;
  Profiles[1] := Dst;
  Intent := INTENT_RELATIVE_COLORIMETRIC;
  Xf := CreateMultiProfileTransform(@Profiles[0], 2, @Intent, 1, BEST_MODE, 0);
  if Xf = 0 then
  begin
    CloseColorProfile(Dst);
    CloseColorProfile(Src);
    Exit;
  end;
  Result := TICMConverter.Create;
  Result.FSrcProfile := Src;
  Result.FDstProfile := Dst;
  Result.FTransform := Xf;
  Result.FKind := AKind;
  Result.FSrcBytes := AProfile;   // tablice dynamiczne: ta sama pamiec, licznik +1
  Result.FDstBytes := SRGB;
end;

destructor TICMConverter.Destroy;
begin
  if FTransform <> 0 then DeleteColorTransform(FTransform);
  if FDstProfile <> 0 then CloseColorProfile(FDstProfile);
  if FSrcProfile <> 0 then CloseColorProfile(FSrcProfile);
  inherited;
end;

function TICMConverter.ConvertRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
var
  X: Integer;
  S, D: PByte;
begin
  if FKind = iskGray then
    Exit(TranslateBitmapBits(FTransform, ASrc, BM_GRAY, AWidth, 1, AWidth,
      ADst, BM_RGBTRIPLETS, AWidth * 3, nil, 0));

  // WIC oddaje C,M,Y,K, mscms chce K,Y,M,C - odwrocenie bajtow piksela
  if Length(FTmp) < AWidth * 4 then
    SetLength(FTmp, AWidth * 4);
  S := ASrc;
  D := @FTmp[0];
  for X := 0 to AWidth - 1 do
  begin
    D[0] := S[3];
    D[1] := S[2];
    D[2] := S[1];
    D[3] := S[0];
    Inc(S, 4);
    Inc(D, 4);
  end;
  Result := TranslateBitmapBits(FTransform, @FTmp[0], BM_CMYKQUADS, AWidth, 1,
    AWidth * 4, ADst, BM_RGBTRIPLETS, AWidth * 3, nil, 0);
end;

{ TICMProofer }

// Transformacja [sRGB, druk, sRGB] z tym samym uchwytem sRGB dwa razy -
// sprawdzone testem (tools\tmp\icm_win\test_icm.py, roznica do lcms ~6/255).
class function TICMProofer.CreateFor(const AProfilePath: string;
  AGamut: Boolean): TICMProofer;
var
  P: TICMProofer;
  Profiles: array[0..2] of THandle;
  Intents: array[0..2] of DWORD;
begin
  Result := nil;
  if not MscmsAvailable then Exit;
  P := TICMProofer.Create;
  try
    P.FSRGBBytes := SRGBProfileBytes;
    if Length(P.FSRGBBytes) = 0 then Exit;
    try
      P.FPrinterBytes := TFile.ReadAllBytes(AProfilePath);
    except
      Exit;
    end;
    P.FSRGB := OpenProfileMem(P.FSRGBBytes);
    if P.FSRGB = 0 then Exit;
    P.FPrinter := OpenProfileMem(P.FPrinterBytes);
    if P.FPrinter = 0 then Exit;
    Profiles[0] := P.FSRGB;
    Profiles[1] := P.FPrinter;
    Profiles[2] := P.FSRGB;
    Intents[0] := INTENT_RELATIVE_COLORIMETRIC;
    Intents[1] := INTENT_RELATIVE_COLORIMETRIC;
    Intents[2] := INTENT_RELATIVE_COLORIMETRIC;
    P.FProof := CreateMultiProfileTransform(@Profiles[0], 3, @Intents[0], 3,
      BEST_MODE, 0);
    if P.FProof = 0 then Exit;
    // Kontrola gamy na [sRGB, druk]. Gdy sie nie uda - podglad bez niej.
    if AGamut and Assigned(CheckBitmapBits) then
      P.FGamutXf := CreateMultiProfileTransform(@Profiles[0], 2, @Intents[0], 1,
        ENABLE_GAMUT_CHECKING or BEST_MODE, 0);
    Result := P;
  finally
    if Result = nil then
      P.Free;
  end;
end;

destructor TICMProofer.Destroy;
begin
  if FGamutXf <> 0 then DeleteColorTransform(FGamutXf);
  if FProof <> 0 then DeleteColorTransform(FProof);
  if FPrinter <> 0 then CloseColorProfile(FPrinter);
  if FSRGB <> 0 then CloseColorProfile(FSRGB);
  inherited;
end;

function TICMProofer.ProofRow(ARow: PByte; AWidth: Integer): Boolean;
var
  X: Integer;
  Gamut: Boolean;
  D: PByte;
begin
  // Wynik kontroli gamy liczony na oryginale, zanim wiersz zostanie przeliczony.
  Gamut := False;
  if FGamutXf <> 0 then
  begin
    if Length(FMarks) < AWidth then
      SetLength(FMarks, AWidth);
    Gamut := CheckBitmapBits(FGamutXf, ARow, BM_RGBTRIPLETS, AWidth, 1,
      AWidth * 3, @FMarks[0], nil, 0);
  end;
  Result := TranslateBitmapBits(FProof, ARow, BM_RGBTRIPLETS, AWidth, 1,
    AWidth * 3, ARow, BM_RGBTRIPLETS, AWidth * 3, nil, 0);
  if Result and Gamut then
  begin
    D := ARow;
    for X := 0 to AWidth - 1 do
    begin
      if FMarks[X] <> 0 then
      begin
        D[0] := 128;
        D[1] := 128;
        D[2] := 128;
      end;
      Inc(D, 3);
    end;
  end;
end;

// Naglowek ICC: bajty 12-15 klasa urzadzenia, 16-19 przestrzen kolorow.
function IsPrinterCMYKProfile(const APath: string): Boolean;
var
  FS: TFileStream;
  H: array[0..19] of Byte;
begin
  Result := False;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      if FS.Read(H, SizeOf(H)) <> SizeOf(H) then Exit;
    finally
      FS.Free;
    end;
  except
    Exit;
  end;
  Result := (H[12] = Ord('p')) and (H[13] = Ord('r')) and (H[14] = Ord('t')) and
    (H[15] = Ord('r')) and (H[16] = Ord('C')) and (H[17] = Ord('M')) and
    (H[18] = Ord('Y')) and (H[19] = Ord('K'));
end;

function SystemPrinterProfiles: TArray<string>;
var
  Dir, F: string;
  L: TList<string>;
begin
  Result := nil;
  if SystemDir = '' then Exit;
  Dir := SystemDir + 'spool\drivers\color';
  if not TDirectory.Exists(Dir) then Exit;
  L := TList<string>.Create;
  try
    try
      for F in TDirectory.GetFiles(Dir) do
        if (SameText(ExtractFileExt(F), '.icc') or
            SameText(ExtractFileExt(F), '.icm')) and IsPrinterCMYKProfile(F) then
          L.Add(F);
    except
      // brak dostepu do katalogu - lista taka, jaka zdazyla powstac
    end;
    L.Sort(TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result := CompareText(ExtractFileName(A), ExtractFileName(B));
      end));
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

end.
