unit uMacroExchange;

// Wymiana makr miedzy uzytkownikami (2026-12-23): plik .fmacro = jedno makro
// w JSON, ten sam zapis co wpis w macros.json (uMacros.MacroToJson). Format
// jest jeden, na stale zgodny wstecz, bez numerow wersji - zasady w AGENTS.md
// (Makra). Plik pochodzi od obcej osoby: limity, kontrola wartosci, a z logo
// i pliku LUT tylko nazwa, nigdy sciezka z dysku autora.

interface

uses
  uMacros;

const
  cMacroExt = '.fmacro';
  cMacroNameMax = 120;
  cMacroAuthorMax = 120;
  cMacroDescMax = 2000;

// Zapis jednego makra. Blad zapisu = wyjatek.
procedure SaveMacroFile(const APath: string; const M: TMacro);

// Czy pliki .fmacro obu makr bylyby takie same.
function SameMacro(const A, B: TMacro): Boolean;

// Odczyt i kontrola pliku. False = AError z gotowym komunikatem.
function LoadMacroFile(const APath: string; out M: TMacro;
  out AError: string): Boolean;

// Plik z dysku, ktorego uzywa krok (logo znaku wodnego, .cube); '' = zaden.
function MacroStepFile(const Step: TMacroStep): string;
procedure SetMacroStepFile(var Step: TMacroStep; const APath: string);
// Czy krok nie zadziala bez tego pliku (znak tekstowy moze miec zapamietane
// logo, ale go nie uzywa).
function MacroStepNeedsFile(const Step: TMacroStep): Boolean;

// Przed odtworzeniem i przed seria: czy sa wszystkie pliki LUT i logo.
function ValidateMacroFiles(const Steps: array of TMacroStep;
  out AError: string): Boolean;

// Nazwa makra jako nazwa pliku (bez znakow zakazanych w Windows).
function MacroFileName(const AName: string): string;

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.JSON,
  uI18n, uImageIO, uLut3D, uWatermark, uDistortOld, GR32;

const
  cMaxFileBytes = 256 * 1024;
  cMaxSteps = 256;
  cMaxParams = 16384;
  cMaxDepth = 16;          // zagniezdzenie JSON; makro ma 3 poziomy

type
  TMacroRange = record
    Code: string;
    Idx: Integer;
    Lo, Hi: Integer;
  end;

const
  // Zakresy suwakow w oknach efektow, tylko do kontroli obcych plikow - wlasnych
  // makr nie dotyczy. Suwak dostal wiekszy zakres: zmienic takze tutaj.
  // Efekty, ktore same ograniczaja wartosci, moga tu nie wystepowac.
  cRanges: array[0..155] of TMacroRange = (
    (Code: 'AUTOCHROME'; Idx: 0; Lo: 0; Hi: 3),
    (Code: 'AUTOCHROME'; Idx: 1; Lo: 0; Hi: 200),
    (Code: 'AUTOCHROME'; Idx: 2; Lo: 50; Hi: 200),
    (Code: 'AUTOCHROME'; Idx: 3; Lo: 0; Hi: 200),
    (Code: 'AGONY'; Idx: 0; Lo: 0; Hi: 360),
    (Code: 'AGONY'; Idx: 1; Lo: 0; Hi: 360),
    (Code: 'AGONY'; Idx: 2; Lo: 32; Hi: 256),
    (Code: 'AMIGABG'; Idx: 0; Lo: 1; Hi: 65535),
    (Code: 'AMIGABG'; Idx: 1; Lo: 1; Hi: 65535),
    (Code: 'AMIGABGS'; Idx: 0; Lo: 1; Hi: 65535),
    (Code: 'AMIGABGS'; Idx: 1; Lo: 1; Hi: 65535),
    (Code: 'AMIGAGRADIENT'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'ARC2'; Idx: 0; Lo: -180; Hi: 180),
    (Code: 'BLUR'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'BOKEH'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'BOKEH'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'BOKEH'; Idx: 2; Lo: 0; Hi: 100),
    (Code: 'BOKEH'; Idx: 3; Lo: 1; Hi: 100),
    (Code: 'BOKEH'; Idx: 4; Lo: 0; Hi: 100),
    (Code: 'BRIGHTNESS'; Idx: 0; Lo: 0; Hi: 200),
    (Code: 'BW'; Idx: 0; Lo: 0; Hi: 200),
    (Code: 'BW'; Idx: 1; Lo: 0; Hi: 10),
    (Code: 'CHARCOAL'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'CMYKMISREG'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'CMYKMISREG'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'CMYKMISREG'; Idx: 2; Lo: 0; Hi: 100),
    (Code: 'COLORIZE'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'CONTRAST'; Idx: 1; Lo: 1; Hi: 10),
    (Code: 'CROSSHATCH'; Idx: 0; Lo: 4; Hi: 256),
    (Code: 'CROSSHATCH'; Idx: 1; Lo: 1; Hi: 128),
    (Code: 'DEHAZE'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'DEHAZE'; Idx: 1; Lo: 0; Hi: 1),
    (Code: 'DICE'; Idx: 0; Lo: 4; Hi: 64),
    (Code: 'EDGE'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'EMBOSS'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'ENGRAVING'; Idx: 0; Lo: 0; Hi: 179),
    (Code: 'ENGRAVING'; Idx: 1; Lo: 4; Hi: 256),
    (Code: 'ENGRAVING'; Idx: 2; Lo: 1; Hi: 128),
    (Code: 'ENHANCE'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'ENHANCE'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'FILMGRAIN'; Idx: 0; Lo: 1; Hi: 50),
    (Code: 'FILMGRAIN'; Idx: 1; Lo: 50; Hi: 200),
    (Code: 'GAMMA'; Idx: 0; Lo: 1; Hi: 300),
    (Code: 'GLITCH'; Idx: 0; Lo: 0; Hi: 30),
    (Code: 'GLITCH'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'GLITCH'; Idx: 2; Lo: 0; Hi: 100),
    (Code: 'GLITCH'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'GLITCH'; Idx: 4; Lo: 0; Hi: 100),
    (Code: 'GLITCH'; Idx: 5; Lo: 0; Hi: 100),
    (Code: 'GLOW'; Idx: 0; Lo: 1; Hi: 20),
    (Code: 'GRADFILTER'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'GRADFILTER'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'GRADFILTER'; Idx: 2; Lo: 0; Hi: 359),
    (Code: 'HALFTONE'; Idx: 0; Lo: 4; Hi: 256),
    (Code: 'HSB'; Idx: 0; Lo: 0; Hi: 200),
    (Code: 'HSB'; Idx: 1; Lo: 0; Hi: 200),
    (Code: 'HSB'; Idx: 2; Lo: 0; Hi: 200),
    (Code: 'LENSDIST'; Idx: 0; Lo: -100; Hi: 100),
    (Code: 'LEVELS'; Idx: 0; Lo: 0; Hi: 255),
    (Code: 'LEVELS'; Idx: 1; Lo: 0; Hi: 255),
    (Code: 'LEVELS'; Idx: 2; Lo: 10; Hi: 500),
    (Code: 'LINERASTER'; Idx: 0; Lo: 0; Hi: 179),
    (Code: 'LINERASTER'; Idx: 1; Lo: 4; Hi: 256),
    (Code: 'LINERASTER'; Idx: 2; Lo: 1; Hi: 128),
    (Code: 'LINERASTER'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'LINOCUT'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'LINOCUT2'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'LINOCUT2'; Idx: 1; Lo: 1; Hi: 10),
    (Code: 'LINOCUT2'; Idx: 2; Lo: 0; Hi: 50),
    (Code: 'LUT3D'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'MAKIETA'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'MAKIETA'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'MAKIETA'; Idx: 2; Lo: 1; Hi: 100),
    (Code: 'MAKIETA'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'MIMEOGRAPH'; Idx: 0; Lo: 1; Hi: 10),
    (Code: 'MIMEOGRAPH'; Idx: 1; Lo: 1; Hi: 10),
    (Code: 'MIMEOGRAPH'; Idx: 2; Lo: 0; Hi: 255),
    (Code: 'MIMEOGRAPH'; Idx: 4; Lo: 0; Hi: 100),
    (Code: 'OILPAINT'; Idx: 0; Lo: 1; Hi: 10),
    (Code: 'OLDPRINT'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'OLDPRINT'; Idx: 1; Lo: -100; Hi: 100),
    (Code: 'OLDPRINT'; Idx: 2; Lo: 0; Hi: 200),
    (Code: 'OUTLINE'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'PHOTOLOOK'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'PHOTOLOOK'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'PHOTOLOOK'; Idx: 2; Lo: 0; Hi: 100),
    (Code: 'PHOTOPRINT'; Idx: 0; Lo: 0; Hi: 2),
    (Code: 'PHOTOPRINT'; Idx: 1; Lo: 0; Hi: 1),
    (Code: 'PHOTOPRINT'; Idx: 2; Lo: 0; Hi: 1),
    (Code: 'PHOTOPRINT'; Idx: 3; Lo: 1; Hi: 9999),
    (Code: 'PIXELATE'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'POISSON'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'POISSON'; Idx: 1; Lo: 10; Hi: 500),
    (Code: 'POISSON2'; Idx: 0; Lo: 1; Hi: 20),
    (Code: 'POISSON2'; Idx: 1; Lo: 50; Hi: 200),
    (Code: 'QUANTIZE'; Idx: 0; Lo: 2; Hi: 64),
    (Code: 'RASTERKRZ'; Idx: 0; Lo: 4; Hi: 64),
    (Code: 'RASTERKRZ'; Idx: 1; Lo: 1; Hi: 64),
    (Code: 'RASTERKRZ'; Idx: 2; Lo: 0; Hi: 179),
    (Code: 'RASTERKRZ'; Idx: 3; Lo: 0; Hi: 179),
    (Code: 'RASTERKRZ2'; Idx: 0; Lo: 4; Hi: 64),
    (Code: 'RASTERKRZ2'; Idx: 1; Lo: 1; Hi: 64),
    (Code: 'RASTERKRZ2'; Idx: 2; Lo: 0; Hi: 179),
    (Code: 'RASTERKRZ2'; Idx: 3; Lo: 0; Hi: 179),
    (Code: 'RASTERPUNKT'; Idx: 0; Lo: 4; Hi: 64),
    (Code: 'RASTERPUNKT'; Idx: 1; Lo: 0; Hi: 45),
    (Code: 'RASTERPUNKT'; Idx: 2; Lo: 10; Hi: 100),
    (Code: 'RASTERPUNKT'; Idx: 3; Lo: 30; Hi: 300),
    (Code: 'RASTERPUNKT'; Idx: 4; Lo: 0; Hi: 20),
    (Code: 'RASTERPUNKT2'; Idx: 0; Lo: 4; Hi: 64),
    (Code: 'RASTERPUNKT2'; Idx: 1; Lo: 0; Hi: 45),
    (Code: 'RASTERPUNKT2'; Idx: 2; Lo: 10; Hi: 100),
    (Code: 'RASTERPUNKT2'; Idx: 3; Lo: 30; Hi: 300),
    (Code: 'RASTERPUNKT2'; Idx: 4; Lo: 0; Hi: 20),
    (Code: 'RASTRCMYK'; Idx: 0; Lo: 1; Hi: 256),
    (Code: 'RASTRCMYK'; Idx: 1; Lo: 25; Hi: 300),
    (Code: 'RELIEF'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'RESIZECROP'; Idx: 0; Lo: 1; Hi: 65535),
    (Code: 'RESIZECROP'; Idx: 1; Lo: 1; Hi: 65535),
    (Code: 'RISO1'; Idx: 2; Lo: 0; Hi: 900),
    (Code: 'RISO1'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'RISO1'; Idx: 4; Lo: 0; Hi: 2),
    (Code: 'RISO2'; Idx: 2; Lo: 0; Hi: 900),
    (Code: 'RISO2'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'RISO2'; Idx: 4; Lo: 0; Hi: 2),
    (Code: 'RISO4'; Idx: 2; Lo: 0; Hi: 900),
    (Code: 'RISO4'; Idx: 3; Lo: 0; Hi: 100),
    (Code: 'RISO4'; Idx: 4; Lo: 0; Hi: 2),
    (Code: 'SCREENPRINT'; Idx: 2; Lo: -128; Hi: 128),
    (Code: 'SCREENPRINT'; Idx: 3; Lo: 0; Hi: 900),
    (Code: 'SCREENPRINT'; Idx: 4; Lo: 0; Hi: 100),
    (Code: 'SCREENPRINT'; Idx: 5; Lo: 0; Hi: 2),
    (Code: 'SEPIA'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'SOLARIZE'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'STEREOGRAM'; Idx: 1; Lo: 40; Hi: 100),
    (Code: 'STEREOGRAM'; Idx: 2; Lo: 0; Hi: 30),
    (Code: 'STIPPLE'; Idx: 0; Lo: 3; Hi: 85),
    (Code: 'TSHIRT'; Idx: 2; Lo: 1; Hi: 16),
    (Code: 'TSHIRT'; Idx: 3; Lo: 0; Hi: 50),
    (Code: 'TSHIRT2'; Idx: 2; Lo: 1; Hi: 16),
    (Code: 'TSHIRT2'; Idx: 3; Lo: 0; Hi: 50),
    (Code: 'TSHIRT2'; Idx: 4; Lo: 0; Hi: 900),
    (Code: 'TSHIRT2'; Idx: 5; Lo: 0; Hi: 100),
    (Code: 'TSHIRT2'; Idx: 6; Lo: 0; Hi: 2),
    (Code: 'VIGNETTE'; Idx: 0; Lo: 1; Hi: 100),
    (Code: 'VIVID'; Idx: 0; Lo: 0; Hi: 100),
    (Code: 'VIVID'; Idx: 1; Lo: 0; Hi: 100),
    (Code: 'VIVID'; Idx: 2; Lo: 0; Hi: 100),
    (Code: 'VIVID'; Idx: 3; Lo: 1; Hi: 5),
    (Code: 'WATERRIPPLE'; Idx: 1; Lo: 0; Hi: 200),
    (Code: 'WATERRIPPLE'; Idx: 2; Lo: 3; Hi: 60),
    (Code: 'WHITEBAL'; Idx: 0; Lo: 1; Hi: 300),
    (Code: 'WHITEBAL'; Idx: 1; Lo: 1; Hi: 300),
    (Code: 'WHITEBAL'; Idx: 2; Lo: 1; Hi: 300),
    (Code: 'WHITEBAL'; Idx: 3; Lo: -100; Hi: 100),
    (Code: 'WHITEBAL'; Idx: 4; Lo: -100; Hi: 100)
  );

// Sama nazwa pliku, takze ze sciezki z ukosnikami /.
function BareName(const APath: string): string;
begin
  Result := ExtractFileName(StringReplace(APath, '/', '\', [rfReplaceAll]));
end;

// Kopia makra z samymi nazwami plikow (logo, .cube), bez sciezek z dysku.
function PortableMacro(const M: TMacro): TMacro;
var
  I: Integer;
begin
  Result := M;
  // kopia krokow: tablica w rekordzie jest wspoldzielona z lista makr
  SetLength(Result.Steps, Length(Result.Steps));
  for I := 0 to High(Result.Steps) do
    SetMacroStepFile(Result.Steps[I], BareName(MacroStepFile(Result.Steps[I])));
end;

function SameMacro(const A, B: TMacro): Boolean;
var
  ObjA, ObjB: TJSONObject;
begin
  ObjB := nil;
  ObjA := MacroToJson(PortableMacro(A));
  try
    ObjB := MacroToJson(PortableMacro(B));
    Result := ObjA.ToJSON = ObjB.ToJSON;
  finally
    ObjB.Free;
    ObjA.Free;
  end;
end;

procedure SaveMacroFile(const APath: string; const M: TMacro);
var
  Obj: TJSONObject;
  S: TStringList;
  Tmp: string;
begin
  S := TStringList.Create;
  try
    Obj := MacroToJson(PortableMacro(M));
    try
      S.Text := Obj.Format(2);
    finally
      Obj.Free;
    end;
    Tmp := TempBeside(APath, '.tmp');
    try
      S.SaveToFile(Tmp, TEncoding.UTF8);
      MoveOver(Tmp, APath);
    finally
      if FileExists(Tmp) then
        DeleteFile(Tmp);
    end;
  finally
    S.Free;
  end;
end;

// Bardzo gleboko zagniezdzony JSON przepelnilby stos parsera.
function DepthOK(const S: string): Boolean;
var
  I, D: Integer;
  InStr: Boolean;
begin
  D := 0;
  InStr := False;
  I := 1;
  while I <= Length(S) do
  begin
    if InStr then
    begin
      if S[I] = '\' then
        Inc(I)
      else if S[I] = '"' then
        InStr := False;
    end
    else
      case S[I] of
        '"': InStr := True;
        '{', '[':
          begin
            Inc(D);
            if D > cMaxDepth then Exit(False);
          end;
        '}', ']': Dec(D);
      end;
    Inc(I);
  end;
  Result := True;
end;

// Wartosci spoza zakresu suwaka sprowadzane do granicy. False = zamiast liczby
// jest cos innego (puste = wartosc domyslna, jak przy odtwarzaniu).
function ClampStep(var Step: TMacroStep): Boolean;
var
  P: TArray<string>;
  I, V, C: Integer;
  Changed: Boolean;
begin
  Result := True;
  // dawny zapis Fal wodnych: gestosc w %, poza zakresem obecnego suwaka
  if SameText(Step.Code, 'WATERRIPPLE') and IsOldRipple(Step.Params) then Exit;
  P := Step.Params.Split(['|']);
  Changed := False;
  for I := Low(cRanges) to High(cRanges) do
    if SameText(cRanges[I].Code, Step.Code) and (cRanges[I].Idx <= High(P)) and
      (P[cRanges[I].Idx] <> '') then
    begin
      if not TryStrToInt(P[cRanges[I].Idx], V) then Exit(False);
      C := EnsureRange(V, cRanges[I].Lo, cRanges[I].Hi);
      if C <> V then
      begin
        P[cRanges[I].Idx] := IntToStr(C);
        Changed := True;
      end;
    end;
  if Changed then
    Step.Params := string.Join('|', P);
end;

function LoadMacroFile(const APath: string; out M: TMacro;
  out AError: string): Boolean;
var
  FS: TFileStream;
  S: TStringList;
  V: TJSONValue;
  I: Integer;
  F, Ref, LutErr: string;
  Lut: TLutData;
begin
  Result := False;
  M := Default(TMacro);
  AError := T('Invalid macro file.');
  S := TStringList.Create;
  try
    try
      FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
      try
        if (FS.Size = 0) or (FS.Size > cMaxFileBytes) then Exit;
        S.LoadFromStream(FS, TEncoding.UTF8);
      finally
        FS.Free;
      end;
      if not DepthOK(S.Text) then Exit;
      V := TJSONObject.ParseJSONValue(S.Text);
      try
        if not MacroFromJson(V, M) then Exit;
      finally
        V.Free;
      end;
    except
      on E: EFOpenError do
      begin
        AError := E.Message;
        Exit;
      end;
      on Exception do
        Exit;   // zle kodowanie albo JSON: "Nieprawidlowy plik makra."
    end;
  finally
    S.Free;
  end;

  M.Name := Trim(Copy(Trim(M.Name), 1, cMacroNameMax));
  M.Author := Trim(Copy(Trim(M.Author), 1, cMacroAuthorMax));
  M.Description := Trim(Copy(Trim(M.Description), 1, cMacroDescMax));
  if (M.Name = '') or (Length(M.Steps) = 0) or (Length(M.Steps) > cMaxSteps) then
    Exit;
  for I := 0 to High(M.Steps) do
  begin
    if Length(M.Steps[I].Params) > cMaxParams then Exit;
    M.Steps[I].Code := UpperCase(Trim(M.Steps[I].Code));
    F := MacroStepFile(M.Steps[I]);
    Ref := '';
    if SameText(M.Steps[I].Code, 'LUT3D') then
    begin
      if M.Steps[I].Params = '' then Exit;
      Ref := LutUnesc(M.Steps[I].Params.Split(['|'])[0]);
      if not LutIsBuiltin(Ref) then
        Ref := '';
    end;
    // Risografii nie ma w makrach (oryginaly z dysku); wyglad LUT z programu,
    // ktorego tu brakuje, tez pochodzi z nowszej wersji
    if not MacroCodeKnown(M.Steps[I].Code) or
      SameText(M.Steps[I].Code, cNoMacroCode) or
      ((Ref <> '') and not LoadCubeLutCached(Ref, Lut, LutErr)) then
    begin
      AError := T('This macro uses an effect that is not available in this version of the program. Please update the program.');
      Exit;
    end;
    // sama nazwa: obca sciezka, takze sieciowa, nigdy nie jest otwierana
    SetMacroStepFile(M.Steps[I], BareName(F));
    if not ClampStep(M.Steps[I]) then Exit;
  end;
  AError := '';
  Result := True;
end;

// Miejsce sciezki w parametrach: LUT3D sciezka|sila, WATERMARK pole 5 (logo).
function FileIndex(const Step: TMacroStep; const P: TArray<string>): Integer;
begin
  Result := -1;
  if SameText(Step.Code, 'LUT3D') then
  begin
    if (Length(P) > 0) and not LutIsBuiltin(LutUnesc(P[0])) then
      Result := 0;
  end
  else if SameText(Step.Code, 'WATERMARK') then
    if Length(P) > 5 then
      Result := 5;
end;

function MacroStepFile(const Step: TMacroStep): string;
var
  P: TArray<string>;
  I: Integer;
begin
  Result := '';
  P := Step.Params.Split(['|']);
  I := FileIndex(Step, P);
  if I >= 0 then
    Result := LutUnesc(P[I]);   // to samo kodowanie co w uWatermark
end;

procedure SetMacroStepFile(var Step: TMacroStep; const APath: string);
var
  P: TArray<string>;
  I: Integer;
begin
  P := Step.Params.Split(['|']);
  I := FileIndex(Step, P);
  if I < 0 then Exit;
  P[I] := LutEsc(APath);
  Step.Params := string.Join('|', P);
end;

function MacroStepNeedsFile(const Step: TMacroStep): Boolean;
begin
  Result := (MacroStepFile(Step) <> '') and (SameText(Step.Code, 'LUT3D') or
    (StrToWatermarkParams(Step.Params).Kind = wkLogo));
end;

function ValidateMacroFiles(const Steps: array of TMacroStep;
  out AError: string): Boolean;
var
  I: Integer;
  P: TWatermarkParams;
  Logo: TBitmap32;
begin
  Result := ValidateMacroLuts(Steps, AError);
  if not Result then Exit;
  for I := 0 to High(Steps) do
  begin
    if not SameText(Steps[I].Code, 'WATERMARK') then Continue;
    P := StrToWatermarkParams(Steps[I].Params);
    if P.Kind <> wkLogo then Continue;   // znak tekstowy pliku nie potrzebuje
    Logo := TBitmap32.Create;
    try
      if not LoadWatermarkLogo(P.LogoPath, Logo) then
      begin
        AError := T('The logo file could not be loaded.') + sLineBreak + P.LogoPath;
        Exit(False);
      end;
    finally
      Logo.Free;
    end;
  end;
end;

function MacroFileName(const AName: string): string;
const
  cReserved: array[0..5] of string = ('CON', 'PRN', 'AUX', 'NUL', 'COM', 'LPT');
var
  I: Integer;
begin
  Result := AName;
  for I := 1 to Length(Result) do
    if (Result[I] < ' ') or (Pos(Result[I], '\/:*?"<>|') > 0) then
      Result[I] := '_';
  Result := Trim(Result).TrimRight(['.', ' ']);
  for I := 0 to High(cReserved) do
    if SameText(Result, cReserved[I]) or
      ((I >= 4) and (Length(Result) = 4) and SameText(Copy(Result, 1, 3), cReserved[I])) then
      Result := '_' + Result;
  if Result = '' then
    Result := 'macro';
end;

end.
