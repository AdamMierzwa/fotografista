unit uLcms2;

// Cienka warstwa dynamicznie ladowanego lcms2.dll (LittleCMS 2.x, licencja MIT).
// 2026-12-18: jeden silnik koloru dla calego uColorICM (BR-15).
// Biblioteka jest ladowana WYLACZNIE z katalogu programu (wersja 32/64-bitowa
// musi odpowiadac wersji EXE). Brak pliku albo brak ktorejkolwiek z 7 funkcji
// konczy sie czytelnym bledem w Lcms2LastError - bez cichego powrotu do mscms.
// Konwencja wywolan: stdcall (CMS_DLL_BUILD w lcms2.h); na Win64 Delphi uzywa
// natywnego ABI. Zrodla: utils/delphi/lcms2dll.pas i include/lcms2.h (mm2/Little-CMS).

interface

uses
  Winapi.Windows, System.SysUtils;

type
  cmsHPROFILE = Pointer;
  cmsHTRANSFORM = Pointer;
  cmsUInt32Number = LongWord;
  cmsUInt16Number = Word;
  TCmsAlarmCodes = array[0..15] of cmsUInt16Number;

  // cmsCIExyY / cmsCIExyYTRIPLE z lcms2.h (trzy liczby double: x, y, Y).
  // Pole Y nazwane YLum - Pascal nie rozroznia y i Y.
  TCmsCIExyY = record
    X, Y, YLum: Double;
  end;
  TCmsCIExyYTriple = record
    Red, Green, Blue: TCmsCIExyY;
  end;

const
  LCMS_MAXCHANNELS = 16;

  // Intencje ICC - te same wartosci co w stalych Windows ICM.
  LCMS_INTENT_PERCEPTUAL = 0;
  LCMS_INTENT_RELATIVE_COLORIMETRIC = 1;
  LCMS_INTENT_SATURATION = 2;
  LCMS_INTENT_ABSOLUTE_COLORIMETRIC = 3;

  // Formaty pikseli z lcms2.h (utils/delphi/lcms2dll.pas:
  // TYPE_GRAY_8 = $030009, TYPE_BGR_8 = $040419, TYPE_CMYK_8 = $060021).
  // BGR to uklad pf24bit; CMYK to kolejnos C,M,Y,K zgodna z WIC 32bppCMYK.
  LCMS_TYPE_GRAY_8 = $030009;
  LCMS_TYPE_BGR_8 = $040419;
  LCMS_TYPE_CMYK_8 = $060021;

  // Flagi z lcms2.h: cmsFLAGS_GAMUTCHECK, cmsFLAGS_SOFTPROOFING,
  // cmsFLAGS_BLACKPOINTCOMPENSATION.
  LCMS_FLAGS_GAMUTCHECK = $1000;
  LCMS_FLAGS_SOFTPROOFING = $4000;
  LCMS_FLAGS_BLACKPOINTCOMPENSATION = $2000;

function Lcms2Available: Boolean;
function Lcms2LastError: string;
function LcmsOpenProfile(const ABytes: TBytes): cmsHPROFILE;
procedure LcmsCloseProfile(AProfile: cmsHPROFILE);
function LcmsCreateTransform(AInput, AOutput: cmsHPROFILE;
  AInputFormat, AOutputFormat, AIntent, AFlags: cmsUInt32Number): cmsHTRANSFORM;
function LcmsCreateProofingTransform(AInput, AOutput, AProofing: cmsHPROFILE;
  AInputFormat, AOutputFormat, AIntent, AProofingIntent,
  AFlags: cmsUInt32Number): cmsHTRANSFORM;
// APixels to liczba pikseli, nie bajtow (cmsDoTransform).
procedure LcmsDoTransform(ATransform: cmsHTRANSFORM; ASrc, ADst: Pointer;
  APixels: cmsUInt32Number);
procedure LcmsDeleteTransform(ATransform: cmsHTRANSFORM);
// BR-16: profil RGB matrycowy zbudowany przez lcms2 (cmsCreateRGBProfile) i
// zapisany do bajtow ICC. Ta sama krzywa tonalna dla R, G, B: krzywa
// parametryczna lcms2 typu ACurveType (1: Y = X^g; 4: krzywa jak sRGB),
// AParams w kolejnosci z lcms2.h (g, a, b, c, d). nil = brak biblioteki,
// brak funkcji w bibliotece albo blad budowy.
function LcmsBuildRGBProfile(const AWhite: TCmsCIExyY;
  const APrimaries: TCmsCIExyYTriple; ACurveType: Integer;
  const AParams: array of Double): TBytes;

implementation

type
  TOpenProfileFromMemFn = function(MemPtr: Pointer;
    dwSize: cmsUInt32Number): cmsHPROFILE; stdcall;
  TCloseProfileFn = function(hProfile: cmsHPROFILE): LongBool; stdcall;
  TCreateTransformFn = function(Input: cmsHPROFILE; InputFormat: cmsUInt32Number;
    Output: cmsHPROFILE; OutputFormat: cmsUInt32Number;
    Intent: cmsUInt32Number; dwFlags: cmsUInt32Number): cmsHTRANSFORM; stdcall;
  TCreateProofingFn = function(Input: cmsHPROFILE; InputFormat: cmsUInt32Number;
    Output: cmsHPROFILE; OutputFormat: cmsUInt32Number;
    Proofing: cmsHPROFILE; Intent, ProofingIntent,
    dwFlags: cmsUInt32Number): cmsHTRANSFORM; stdcall;
  TSetAlarmCodesFn = procedure(NewAlarm: Pointer); stdcall;
  TDoTransformFn = procedure(Transform: cmsHTRANSFORM; InputBuffer,
    OutputBuffer: Pointer; size: cmsUInt32Number); stdcall;
  TDeleteTransformFn = procedure(hTransform: cmsHTRANSFORM); stdcall;
  // BR-16 (lcms2.h: cmsBuildParametricToneCurve, cmsFreeToneCurve,
  // cmsCreateRGBProfile, cmsSaveProfileToMem); krzywa = cmsToneCurve*.
  TBuildParametricFn = function(ContextID: Pointer; CurveType: Integer;
    Params: Pointer): Pointer; stdcall;
  TFreeToneCurveFn = procedure(Curve: Pointer); stdcall;
  TCreateRGBProfileFn = function(WhitePoint, Primaries,
    TransferFunction: Pointer): cmsHPROFILE; stdcall;
  TSaveProfileToMemFn = function(hProfile: cmsHPROFILE; MemPtr: Pointer;
    BytesNeeded: Pointer): LongBool; stdcall;

var
  LcmsTried: Boolean = False;
  LcmsOK: Boolean = False;
  LcmsError: string = '';
  LcmsLib: HMODULE = 0;
  OpenProfileFromMemFn: TOpenProfileFromMemFn;
  CloseProfileFn: TCloseProfileFn;
  CreateTransformFn: TCreateTransformFn;
  CreateProofingFn: TCreateProofingFn;
  SetAlarmCodesFn: TSetAlarmCodesFn;
  DoTransformFn: TDoTransformFn;
  DeleteTransformFn: TDeleteTransformFn;
  // nieobowiazkowe: bez nich dziala wszystko poza budowa profili (BR-16)
  BuildParametricFn: TBuildParametricFn;
  FreeToneCurveFn: TFreeToneCurveFn;
  CreateRGBProfileFn: TCreateRGBProfileFn;
  SaveProfileToMemFn: TSaveProfileToMemFn;

// Kody alarmowe sa wpisywane przez lcms do koncowego bufora wyjsciowego
// (cmsxform.c: fOut[c] = AlarmCodes[c] / 65535.0), wiec $8080 daje na wyjsciu
// 8-bitowym dokladnie szary 128,128,128 - jak dawne reczne malowanie w
// TICMProofer. Ustawiamy raz, przy pierwszym ladowaniu biblioteki.
procedure SetDefaultAlarmCodes;
var
  Codes: TCmsAlarmCodes;
  I: Integer;
begin
  for I := 0 to LCMS_MAXCHANNELS - 1 do
    Codes[I] := 0;
  Codes[0] := $8080;
  Codes[1] := $8080;
  Codes[2] := $8080;
  SetAlarmCodesFn(@Codes[0]);
end;

function Lcms2Available: Boolean;
var
  Path: string;
  Lib: HMODULE;
begin
  if not LcmsTried then
  begin
    LcmsTried := True;
    Path := ExtractFilePath(ParamStr(0)) + 'lcms2.dll';
    Lib := 0;
    if FileExists(Path) then
      Lib := LoadLibrary(PChar(Path));
    if Lib = 0 then
    begin
      LcmsError := 'Nie mozna zaladowac lcms2.dll z katalogu programu: ' + Path +
        '. Sprawdz wersje 32/64-bitową biblioteki.';
      Result := False;
      Exit;
    end;
    @OpenProfileFromMemFn := GetProcAddress(Lib, 'cmsOpenProfileFromMem');
    @CloseProfileFn := GetProcAddress(Lib, 'cmsCloseProfile');
    @CreateTransformFn := GetProcAddress(Lib, 'cmsCreateTransform');
    @CreateProofingFn := GetProcAddress(Lib, 'cmsCreateProofingTransform');
    @SetAlarmCodesFn := GetProcAddress(Lib, 'cmsSetAlarmCodes');
    @DoTransformFn := GetProcAddress(Lib, 'cmsDoTransform');
    @DeleteTransformFn := GetProcAddress(Lib, 'cmsDeleteTransform');
    LcmsOK := Assigned(OpenProfileFromMemFn) and Assigned(CloseProfileFn) and
      Assigned(CreateTransformFn) and Assigned(CreateProofingFn) and
      Assigned(SetAlarmCodesFn) and Assigned(DoTransformFn) and
      Assigned(DeleteTransformFn);
    if not LcmsOK then
    begin
      LcmsError := 'lcms2.dll nie zawiera wszystkich wymaganych funkcji ' +
        '(cmsOpenProfileFromMem, cmsCloseProfile, cmsCreateTransform, ' +
        'cmsCreateProofingTransform, cmsSetAlarmCodes, cmsDoTransform, ' +
        'cmsDeleteTransform).';
      FreeLibrary(Lib);
      Result := False;
      Exit;
    end;
    LcmsLib := Lib;
    @BuildParametricFn := GetProcAddress(Lib, 'cmsBuildParametricToneCurve');
    @FreeToneCurveFn := GetProcAddress(Lib, 'cmsFreeToneCurve');
    @CreateRGBProfileFn := GetProcAddress(Lib, 'cmsCreateRGBProfile');
    @SaveProfileToMemFn := GetProcAddress(Lib, 'cmsSaveProfileToMem');
    SetDefaultAlarmCodes;
  end;
  Result := LcmsOK;
end;

function Lcms2LastError: string;
begin
  Lcms2Available;
  Result := LcmsError;
end;

function LcmsOpenProfile(const ABytes: TBytes): cmsHPROFILE;
begin
  Result := nil;
  if (not Lcms2Available) or (Length(ABytes) = 0) then Exit;
  Result := OpenProfileFromMemFn(@ABytes[0], Length(ABytes));
end;

procedure LcmsCloseProfile(AProfile: cmsHPROFILE);
begin
  if Lcms2Available and (AProfile <> nil) then
    CloseProfileFn(AProfile);
end;

function LcmsCreateTransform(AInput, AOutput: cmsHPROFILE;
  AInputFormat, AOutputFormat, AIntent, AFlags: cmsUInt32Number): cmsHTRANSFORM;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  Result := CreateTransformFn(AInput, AInputFormat, AOutput, AOutputFormat,
    AIntent, AFlags);
end;

function LcmsCreateProofingTransform(AInput, AOutput, AProofing: cmsHPROFILE;
  AInputFormat, AOutputFormat, AIntent, AProofingIntent,
  AFlags: cmsUInt32Number): cmsHTRANSFORM;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  Result := CreateProofingFn(AInput, AInputFormat, AOutput, AOutputFormat,
    AProofing, AIntent, AProofingIntent, AFlags);
end;

procedure LcmsDoTransform(ATransform: cmsHTRANSFORM; ASrc, ADst: Pointer;
  APixels: cmsUInt32Number);
begin
  if Lcms2Available and (ATransform <> nil) and (ASrc <> nil) and
     (ADst <> nil) and (APixels > 0) then
    DoTransformFn(ATransform, ASrc, ADst, APixels);
end;

procedure LcmsDeleteTransform(ATransform: cmsHTRANSFORM);
begin
  if Lcms2Available and (ATransform <> nil) then
    DeleteTransformFn(ATransform);
end;

function LcmsBuildRGBProfile(const AWhite: TCmsCIExyY;
  const APrimaries: TCmsCIExyYTriple; ACurveType: Integer;
  const AParams: array of Double): TBytes;
var
  White: TCmsCIExyY;
  Prim: TCmsCIExyYTriple;
  Params: array[0..9] of Double;
  Curve: Pointer;
  Curves: array[0..2] of Pointer;
  Prof: cmsHPROFILE;
  Size: cmsUInt32Number;
  I: Integer;
begin
  Result := nil;
  if not Lcms2Available then Exit;
  if not (Assigned(BuildParametricFn) and Assigned(FreeToneCurveFn) and
     Assigned(CreateRGBProfileFn) and Assigned(SaveProfileToMemFn)) then Exit;
  if (Length(AParams) = 0) or (Length(AParams) > Length(Params)) then Exit;
  for I := 0 to High(Params) do
    Params[I] := 0;
  for I := 0 to High(AParams) do
    Params[I] := AParams[I];
  White := AWhite;
  Prim := APrimaries;
  Curve := BuildParametricFn(nil, ACurveType, @Params[0]);
  if Curve = nil then Exit;
  try
    Curves[0] := Curve;
    Curves[1] := Curve;
    Curves[2] := Curve;
    // cmsWriteTag kopiuje krzywa do profilu - wolno ja zwolnic zaraz potem
    Prof := CreateRGBProfileFn(@White, @Prim, @Curves[0]);
  finally
    FreeToneCurveFn(Curve);
  end;
  if Prof = nil then Exit;
  try
    Size := 0;
    if SaveProfileToMemFn(Prof, nil, @Size) and (Size > 0) then
    begin
      SetLength(Result, Size);
      if not SaveProfileToMemFn(Prof, @Result[0], @Size) then
        Result := nil;
    end;
  finally
    CloseProfileFn(Prof);
  end;
end;

end.
