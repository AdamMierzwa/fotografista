unit uColorICM;

// Zarzadzanie kolorem w jednym silniku: lcms2.dll / LittleCMS 2.x (BR-15,
// 2026-12-18). Ten sam silnik obsluguje wczytywanie CMYK/GRAY/RGB, podglad
// wydruku i eksport CMYK - dzieki temu podglad i plik wyjsciowy sa spojne.
// Profile RGB sa przeliczane sami (raw decode w uImageIO), zeby nie bylo
// podwojnej konwersji GDI+ + ICM.
// Kolejnosc kanalow: pf24bit = B,G,R (TYPE_BGR_8), WIC 32bppCMYK = C,M,Y,K
// (TYPE_CMYK_8). lcms zapisuje je bezposrednio - bez recznego odwracania bajtow.
// BPC (cmsFLAGS_BLACKPOINTCOMPENSATION) dziala we wszystkich trzech klasach;
// nie jest ustawiany dla intencji 3 (absolutna kolorymetryczna).
// Wymagany plik lcms2.dll w katalogu programu (wersja zgodna z EXE).
// Brak biblioteki = czytelny blad (uLcms2.Lcms2LastError), bez awaryjnego mscms.
// Zrodla: mm2/Little-CMS utils/delphi/lcms2dll.pas, include/lcms2.h,
// src/cmsxform.c (kody alarmowe sa podstawiane w buforze wyjsciowym).

interface

uses
  Winapi.Windows, System.SysUtils, uLcms2;

type
  TICMSourceKind = (iskCMYK, iskGray, iskRGB);

  // Metoda przeliczania kolorow ICC (BR-15). Wartosci zgodne ze stalymi
  // lcms2.h / ICM: 0=percepcyjna, 1=wzgledna kolorymetryczna, 2=nasycenie,
  // 3=absolutna kolorymetryczna.
  TICMRenderingIntent = 0..3;

  // Przelicza wiersze CMYK/GRAY/RGB do wiersza pf24bit (B,G,R) w sRGB.
  TICMConverter = class
  private
    FSrcProfile, FDstProfile: cmsHPROFILE;
    FTransform: cmsHTRANSFORM;
    FKind: TICMSourceKind;
    // bajty profili otwartych z pamieci - musza zyc do zamkniecia profili
    FSrcBytes, FDstBytes: TBytes;
  public
    // nil, gdy profilu nie da sie otworzyc, biblioteki nie ma albo transformacja
    // nie powstanie. AIntent: metoda przeliczania (domyslnie 1).
    // ABPC: kompensacja punktu czerni (ignorowana dla intencji 3).
    class function CreateFor(const AProfile: TBytes;
      AKind: TICMSourceKind; AIntent: Integer = 1;
      ABPC: Boolean = False): TICMConverter;
    destructor Destroy; override;
    // ASrc: CMYK = C,M,Y,K (WIC), GRAY = 1 bajt, RGB = B,G,R (pf24bit).
    // ADst: wiersz pf24bit. False = brak transformacji.
    function ConvertRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
  end;

  // Podglad wydruku: sRGB -> profil druku -> sRGB, jedna transformacja
  // cmsCreateProofingTransform z SOFTPROOFING, opcjonalnie GAMUTCHECK.
  // Kolory poza gama maluje lcms szarym 128 (kody alarmowe $8080).
  TICMProofer = class
  private
    FSRGB, FPrinter: cmsHPROFILE;
    FProof: cmsHTRANSFORM;
    FSRGBBytes, FPrinterBytes: TBytes;
    FRowBuf: TBytes;
  public
    // nil, gdy pliku/biblioteki nie da sie wczytac albo transformacja nie powstanie.
    // AGamut = False: bez zaznaczania kolorow poza gama.
    // AIntent/ABPC: jw.
    class function CreateFor(const AProfilePath: string;
      AGamut: Boolean; AIntent: Integer = 1;
      ABPC: Boolean = False): TICMProofer;
    destructor Destroy; override;
    // Wiersz pf24bit (B,G,R) w miejscu. Kolory poza gama -> szary 128.
    function ProofRow(ARow: PByte; AWidth: Integer): Boolean;
  end;

  // Eksport CMYK do druku (BR-20): sRGB -> profil druku jednym lcms2.
  TICMSeparator = class
  private
    FSRGB, FPrinter: cmsHPROFILE;
    FXf: cmsHTRANSFORM;
    FSRGBBytes, FPrinterBytes: TBytes;
  public
    // nil, gdy pliku/biblioteki nie da sie wczytac albo transformacja nie powstanie.
    // AIntent/ABPC: jw.
    class function CreateFor(const AProfilePath: string;
      AIntent: Integer = 1; ABPC: Boolean = False): TICMSeparator;
    destructor Destroy; override;
    // ASrc: wiersz pf24bit (B,G,R); ADst: 4 bajty na piksel C,M,Y,K (WIC).
    function SeparateRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
    // bajty profilu druku - do osadzenia w pliku
    property ProfileBytes: TBytes read FPrinterBytes;
  end;

function NormalizeICCIntent(AIntent: Integer): DWORD;

// True, gdy lcms2.dll jest obok exe i ma wszystkie funkcje. Do komunikatu
// o braku biblioteki zamiast "nie mozna wczytac <profil>".
function ColorEngineAvailable: Boolean;

// Profile drukarek z katalogu kolorow Windows (klasa 'prtr', przestrzen CMYK),
// pelne sciezki, posortowane po nazwie pliku.
function SystemPrinterProfiles: TArray<string>;

// Systemowy profil sRGB ("sRGB IEC61966-2.1", 3144 bajty); nil, gdy go nie ma.
// Uzywany tez przy zapisie: osadzany w JPEG, TIFF i WebP (uImageIO) oraz jako
// profil zrodlowy wszystkich transformacji lcms w tym module.
function SRGBProfileBytes: TBytes;

type
  // BR-16 (Przypisz profil kolorow): przestrzenie budowane w kodzie.
  TRGBSpace = (rsAdobeRGB, rsDisplayP3, rsProPhotoRGB);

// Profil ICC przestrzeni ASpace zbudowany przez lcms2 z parametrow
// specyfikacji (bez dolaczonych plikow ICC); nil = brak biblioteki.
// Adobe RGB (1998): D65, gamma 563/256 - przeliczenie zgodne co do piksela
// z AdobeRGB1998.icc (test tools/tmp/br16_profile_test.py, 2026-12-19).
// Display P3: D65, krzywa sRGB. ProPhoto RGB: D50, czysta gamma 1,8 - jak
// profile ProPhoto spotykane w plikach (odcinek liniowy ROMM ponizej 1/512
// jest przy 8 bitach niewidoczny).
function BuildRGBSpaceProfile(ASpace: TRGBSpace): TBytes;

implementation

uses
  System.Classes, System.IOUtils, System.Generics.Collections,
  System.Generics.Defaults;

const
  INTENT_PERCEPTUAL = 0;
  INTENT_RELATIVE_COLORIMETRIC = 1;
  INTENT_SATURATION = 2;
  INTENT_ABSOLUTE_COLORIMETRIC = 3;

function SystemDir: string;
var
  Dir: array[0..MAX_PATH] of Char;
begin
  if GetSystemDirectory(Dir, MAX_PATH) = 0 then
    Result := ''
  else
    Result := IncludeTrailingPathDelimiter(Dir);
end;

function ColorEngineAvailable: Boolean;
begin
  Result := Lcms2Available;
end;

function NormalizeICCIntent(AIntent: Integer): DWORD;
begin
  if (AIntent < INTENT_PERCEPTUAL) or (AIntent > INTENT_ABSOLUTE_COLORIMETRIC) then
    Result := INTENT_RELATIVE_COLORIMETRIC
  else
    Result := DWORD(AIntent);
end;

// BPC nie ma sensu przy intencji absolutnej (ICC pomija kompensacje).
function LcmsFlags(AIntent: Integer; ABPC: Boolean): cmsUInt32Number;
begin
  Result := 0;
  if ABPC and (NormalizeICCIntent(AIntent) <> INTENT_ABSOLUTE_COLORIMETRIC) then
    Result := LCMS_FLAGS_BLACKPOINTCOMPENSATION;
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

function BuildRGBSpaceProfile(ASpace: TRGBSpace): TBytes;

  function XY(AX, AY: Double): TCmsCIExyY;
  begin
    Result.X := AX;
    Result.Y := AY;
    Result.YLum := 1.0;
  end;

var
  White: TCmsCIExyY;
  Prim: TCmsCIExyYTriple;
begin
  case ASpace of
    rsAdobeRGB:
      begin
        White := XY(0.3127, 0.3290);
        Prim.Red := XY(0.6400, 0.3300);
        Prim.Green := XY(0.2100, 0.7100);
        Prim.Blue := XY(0.1500, 0.0600);
        Result := LcmsBuildRGBProfile(White, Prim, 1, [563.0 / 256.0]);
      end;
    rsDisplayP3:
      begin
        White := XY(0.3127, 0.3290);
        Prim.Red := XY(0.6800, 0.3200);
        Prim.Green := XY(0.2650, 0.6900);
        Prim.Blue := XY(0.1500, 0.0600);
        Result := LcmsBuildRGBProfile(White, Prim, 4,
          [2.4, 1.0 / 1.055, 0.055 / 1.055, 1.0 / 12.92, 0.04045]);
      end;
  else  // rsProPhotoRGB
    begin
      White := XY(0.3457, 0.3585);
      Prim.Red := XY(0.7347, 0.2653);
      Prim.Green := XY(0.1596, 0.8404);
      Prim.Blue := XY(0.0366, 0.0001);
      Result := LcmsBuildRGBProfile(White, Prim, 1, [1.8]);
    end;
  end;
end;

{ TICMConverter }

class function TICMConverter.CreateFor(const AProfile: TBytes;
  AKind: TICMSourceKind; AIntent: Integer; ABPC: Boolean): TICMConverter;
var
  Src, Dst: cmsHPROFILE;
  Xf: cmsHTRANSFORM;
  SRGB: TBytes;
  InFmt: cmsUInt32Number;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  SRGB := SRGBProfileBytes;
  if Length(SRGB) = 0 then Exit;
  Src := LcmsOpenProfile(AProfile);
  if Src = nil then Exit;
  Dst := LcmsOpenProfile(SRGB);
  if Dst = nil then
  begin
    LcmsCloseProfile(Src);
    Exit;
  end;
  case AKind of
    iskCMYK: InFmt := LCMS_TYPE_CMYK_8;
    iskGray: InFmt := LCMS_TYPE_GRAY_8;
    iskRGB:  InFmt := LCMS_TYPE_BGR_8;
  else
    InFmt := LCMS_TYPE_BGR_8;
  end;
  Xf := LcmsCreateTransform(Src, Dst, InFmt, LCMS_TYPE_BGR_8,
    NormalizeICCIntent(AIntent), LcmsFlags(AIntent, ABPC));
  if Xf = nil then
  begin
    LcmsCloseProfile(Dst);
    LcmsCloseProfile(Src);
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
  LcmsDeleteTransform(FTransform);
  LcmsCloseProfile(FDstProfile);
  LcmsCloseProfile(FSrcProfile);
  inherited;
end;

function TICMConverter.ConvertRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
begin
  Result := False;
  if (FTransform = nil) or (AWidth <= 0) then Exit;
  // cmsDoTransform przyjmuje liczbe pikseli; formaty okreslaja liczbe bajtow.
  LcmsDoTransform(FTransform, ASrc, ADst, AWidth);
  Result := True;
end;

{ TICMProofer }

class function TICMProofer.CreateFor(const AProfilePath: string;
  AGamut: Boolean; AIntent: Integer; ABPC: Boolean): TICMProofer;
var
  P: TICMProofer;
  Flags: cmsUInt32Number;
  Intent: DWORD;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  P := TICMProofer.Create;
  try
    P.FSRGBBytes := SRGBProfileBytes;
    if Length(P.FSRGBBytes) = 0 then Exit;
    try
      P.FPrinterBytes := TFile.ReadAllBytes(AProfilePath);
    except
      Exit;
    end;
    P.FSRGB := LcmsOpenProfile(P.FSRGBBytes);
    if P.FSRGB = nil then Exit;
    P.FPrinter := LcmsOpenProfile(P.FPrinterBytes);
    if P.FPrinter = nil then Exit;
    Flags := LCMS_FLAGS_SOFTPROOFING;
    if AGamut then
      Flags := Flags or LCMS_FLAGS_GAMUTCHECK;
    Flags := Flags or LcmsFlags(AIntent, ABPC);
    Intent := NormalizeICCIntent(AIntent);
    P.FProof := LcmsCreateProofingTransform(P.FSRGB, P.FSRGB, P.FPrinter,
      LCMS_TYPE_BGR_8, LCMS_TYPE_BGR_8, Intent, Intent, Flags);
    if P.FProof = nil then Exit;
    Result := P;
  finally
    if Result = nil then
      P.Free;
  end;
end;

destructor TICMProofer.Destroy;
begin
  LcmsDeleteTransform(FProof);
  LcmsCloseProfile(FPrinter);
  LcmsCloseProfile(FSRGB);
  inherited;
end;

function TICMProofer.ProofRow(ARow: PByte; AWidth: Integer): Boolean;
begin
  Result := False;
  if (FProof = nil) or (AWidth <= 0) then Exit;
  if Length(FRowBuf) < AWidth * 3 then
    SetLength(FRowBuf, AWidth * 3);
  // Transformacja przez bufor: poza gama lcms wpisuje szary 128 ($8080).
  LcmsDoTransform(FProof, ARow, @FRowBuf[0], AWidth);
  Move(FRowBuf[0], ARow^, AWidth * 3);
  Result := True;
end;

{ TICMSeparator }

class function TICMSeparator.CreateFor(const AProfilePath: string;
  AIntent: Integer; ABPC: Boolean): TICMSeparator;
var
  S: TICMSeparator;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  S := TICMSeparator.Create;
  try
    S.FSRGBBytes := SRGBProfileBytes;
    if Length(S.FSRGBBytes) = 0 then Exit;
    try
      S.FPrinterBytes := TFile.ReadAllBytes(AProfilePath);
    except
      Exit;
    end;
    // tylko profil CMYK - inny dalby wynik w innej przestrzeni niz 4 kanaly
    if (Length(S.FPrinterBytes) < 20) or (S.FPrinterBytes[16] <> Ord('C')) or
       (S.FPrinterBytes[17] <> Ord('M')) or (S.FPrinterBytes[18] <> Ord('Y')) or
       (S.FPrinterBytes[19] <> Ord('K')) then Exit;
    S.FSRGB := LcmsOpenProfile(S.FSRGBBytes);
    if S.FSRGB = nil then Exit;
    S.FPrinter := LcmsOpenProfile(S.FPrinterBytes);
    if S.FPrinter = nil then Exit;
    S.FXf := LcmsCreateTransform(S.FSRGB, S.FPrinter,
      LCMS_TYPE_BGR_8, LCMS_TYPE_CMYK_8, NormalizeICCIntent(AIntent),
      LcmsFlags(AIntent, ABPC));
    if S.FXf = nil then Exit;
    Result := S;
  finally
    if Result = nil then
      S.Free;
  end;
end;

destructor TICMSeparator.Destroy;
begin
  LcmsDeleteTransform(FXf);
  LcmsCloseProfile(FPrinter);
  LcmsCloseProfile(FSRGB);
  inherited;
end;

function TICMSeparator.SeparateRow(ASrc, ADst: PByte; AWidth: Integer): Boolean;
begin
  Result := False;
  if (FXf = nil) or (AWidth <= 0) then Exit;
  // TYPE_CMYK_8 zapisuje C,M,Y,K - dokladnie jak oczekuje WIC 32bppCMYK.
  LcmsDoTransform(FXf, ASrc, ADst, AWidth);
  Result := True;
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
