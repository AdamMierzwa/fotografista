unit uLut3D;

// Korektor > Wyglad z pliku LUT (BR-29, 2026-12-23): odczyt tablic .cube
// (Adobe / DaVinci Resolve, 3D albo 1D), nakladanie i krok makra LUT3D
// (sciezka|sila). Interpolacja czworoscienna - os szarosci bez przeklaman.
// Projekt: tools\tmp\neon_lut_1.txt, neon_lut_2.txt.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  System.Threading, Vcl.Graphics, uMacros;

type
  TLutEntry = packed record
    R, G, B: Single;
  end;

  TLutData = record
    Is1D: Boolean;
    Size: Integer;
    Title: string;
    DomainMin: TLutEntry;
    DomainMax: TLutEntry;
    Entries: TArray<TLutEntry>;
    IsLogLike: Boolean;
    procedure Clear;
    function IsValid: Boolean;
  end;

// Wyglady z programu (zasob wyglady.RES, tools\wyglady_lut.py). Zamiast sciezki
// maja nazwe "builtin:KOD" - makro z takim krokiem dziala na kazdym komputerze.
function LutBuiltinCount: Integer;
function LutBuiltinPath(Index: Integer): string;
function LutIsBuiltin(const APath: string): Boolean;
// Nazwa do pokazania: przetlumaczona nazwa wygladu albo sama nazwa pliku.
function LutDisplayName(const APath: string): string;

// APath: plik .cube albo wyglad z programu.
function LoadCubeLut(const APath: string; out ALut: TLutData;
  out AError: string): Boolean;
// Jak LoadCubeLut, ale ostatnia tablica zostaje w pamieci (seria zdjec) - plik
// czytany ponownie po zmianie sciezki, daty albo wielkosci.
function LoadCubeLutCached(const APath: string; out ALut: TLutData;
  out AError: string): Boolean;
// Pliki .cube wszystkich krokow LUT3D przed startem makra, serii i Powtorz.
function ValidateMacroLuts(const Steps: array of TMacroStep;
  out AError: string): Boolean;
procedure ApplyLutToBitmap(Bitmap: TBitmap; const ALut: TLutData;
  Strength: Integer);

function LutEsc(const S: string): string;
function LutUnesc(const S: string): string;
function DoLutFromStr(Bitmap: TBitmap; const S: string;
  out AError: string): Boolean;

implementation

uses
  uI18n;

{$R wyglady.res}

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  cMax3DSize = 65;
  cMax1DSize = 65536;

  cBuiltinPrefix = 'builtin:';
  cBuiltinSize = 33;

type
  TLutBuiltin = record
    Code: string;     // zasob LUT_<Code>; zapisany w makrach, nie zmieniac
    NameEN: string;
  end;

const
  // kolejnosc = kolejnosc na liscie
  cLutBuiltins: array[0..9] of TLutBuiltin = (
    (Code: 'FADED';  NameEN: 'Faded print'),
    (Code: 'MUTED';  NameEN: 'Muted film'),
    (Code: 'MATTE';  NameEN: 'Matte black'),
    (Code: 'SILVER'; NameEN: 'Raw silver'),
    (Code: 'SLIDE';  NameEN: 'Vivid slide'),
    (Code: 'WARM';   NameEN: 'Warm evening'),
    (Code: 'COOL';   NameEN: 'Cool morning'),
    (Code: 'TEAL';   NameEN: 'Teal and orange'),
    (Code: 'AUTUMN'; NameEN: 'Golden autumn'),
    (Code: 'PASTEL'; NameEN: 'Pastels')
  );

{ TLutData }

procedure TLutData.Clear;
begin
  Is1D := False;
  Size := 0;
  Title := '';
  DomainMin.R := 0.0; DomainMin.G := 0.0; DomainMin.B := 0.0;
  DomainMax.R := 1.0; DomainMax.G := 1.0; DomainMax.B := 1.0;
  Entries := nil;
  IsLogLike := False;
end;

function TLutData.IsValid: Boolean;
begin
  if Size < 2 then Exit(False);
  if Is1D then
    Result := Length(Entries) = Size
  else
    Result := Length(Entries) = Size * Size * Size;
end;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

function Clamp01(V: Single): Single; inline;
begin
  if V < 0.0 then Result := 0.0
  else if V > 1.0 then Result := 1.0
  else Result := V;
end;

procedure EvalLut3D(const ALut: TLutData; InR, InG, InB: Single;
  out OutR, OutG, OutB: Single); inline;
var
  S, S2, R0, G0, B0, R1, G1, B1: Integer;
  FR, FG, FB, Scale: Single;
  DR, DG, DB: Single;
  I000, I111, IA, IB: Integer;
  C000, C111, CA, CB: TLutEntry;
begin
  S := ALut.Size;
  S2 := S * S;
  Scale := S - 1;

  FR := Clamp01((InR - ALut.DomainMin.R) / (ALut.DomainMax.R - ALut.DomainMin.R)) * Scale;
  FG := Clamp01((InG - ALut.DomainMin.G) / (ALut.DomainMax.G - ALut.DomainMin.G)) * Scale;
  FB := Clamp01((InB - ALut.DomainMin.B) / (ALut.DomainMax.B - ALut.DomainMin.B)) * Scale;

  R0 := Trunc(FR); if R0 >= S - 1 then R0 := S - 2;
  G0 := Trunc(FG); if G0 >= S - 1 then G0 := S - 2;
  B0 := Trunc(FB); if B0 >= S - 1 then B0 := S - 2;
  R1 := R0 + 1;
  G1 := G0 + 1;
  B1 := B0 + 1;

  DR := FR - R0;
  DG := FG - G0;
  DB := FB - B0;

  I000 := B0 * S2 + G0 * S + R0;
  I111 := B1 * S2 + G1 * S + R1;
  C000 := ALut.Entries[I000];
  C111 := ALut.Entries[I111];

  // Interpolacja czworoscienna (6 czworoscianow wokol przekatnej 000-111)
  if DR >= DG then
  begin
    if DG >= DB then
    begin
      // DR >= DG >= DB
      IA := B0 * S2 + G0 * S + R1;
      IB := B0 * S2 + G1 * S + R1;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DR * (CA.R - C000.R) + DG * (CB.R - CA.R) + DB * (C111.R - CB.R);
      OutG := C000.G + DR * (CA.G - C000.G) + DG * (CB.G - CA.G) + DB * (C111.G - CB.G);
      OutB := C000.B + DR * (CA.B - C000.B) + DG * (CB.B - CA.B) + DB * (C111.B - CB.B);
    end
    else if DR >= DB then
    begin
      // DR >= DB > DG
      IA := B0 * S2 + G0 * S + R1;
      IB := B1 * S2 + G0 * S + R1;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DR * (CA.R - C000.R) + DB * (CB.R - CA.R) + DG * (C111.R - CB.R);
      OutG := C000.G + DR * (CA.G - C000.G) + DB * (CB.G - CA.G) + DG * (C111.G - CB.G);
      OutB := C000.B + DR * (CA.B - C000.B) + DB * (CB.B - CA.B) + DG * (C111.B - CB.B);
    end
    else
    begin
      // DB > DR >= DG
      IA := B1 * S2 + G0 * S + R0;
      IB := B1 * S2 + G0 * S + R1;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DB * (CA.R - C000.R) + DR * (CB.R - CA.R) + DG * (C111.R - CB.R);
      OutG := C000.G + DB * (CA.G - C000.G) + DR * (CB.G - CA.G) + DG * (C111.G - CB.G);
      OutB := C000.B + DB * (CA.B - C000.B) + DR * (CB.B - CA.B) + DG * (C111.B - CB.B);
    end;
  end
  else
  begin
    if DB >= DG then
    begin
      // DB >= DG > DR
      IA := B1 * S2 + G0 * S + R0;
      IB := B1 * S2 + G1 * S + R0;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DB * (CA.R - C000.R) + DG * (CB.R - CA.R) + DR * (C111.R - CB.R);
      OutG := C000.G + DB * (CA.G - C000.G) + DG * (CB.G - CA.G) + DR * (C111.G - CB.G);
      OutB := C000.B + DB * (CA.B - C000.B) + DG * (CB.B - CA.B) + DR * (C111.B - CB.B);
    end
    else if DB >= DR then
    begin
      // DG > DB >= DR
      IA := B0 * S2 + G1 * S + R0;
      IB := B1 * S2 + G1 * S + R0;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DG * (CA.R - C000.R) + DB * (CB.R - CA.R) + DR * (C111.R - CB.R);
      OutG := C000.G + DG * (CA.G - C000.G) + DB * (CB.G - CA.G) + DR * (C111.G - CB.G);
      OutB := C000.B + DG * (CA.B - C000.B) + DB * (CB.B - CA.B) + DR * (C111.B - CB.B);
    end
    else
    begin
      // DG > DR > DB
      IA := B0 * S2 + G1 * S + R0;
      IB := B0 * S2 + G1 * S + R1;
      CA := ALut.Entries[IA];
      CB := ALut.Entries[IB];
      OutR := C000.R + DG * (CA.R - C000.R) + DR * (CB.R - CA.R) + DB * (C111.R - CB.R);
      OutG := C000.G + DG * (CA.G - C000.G) + DR * (CB.G - CA.G) + DB * (C111.G - CB.G);
      OutB := C000.B + DG * (CA.B - C000.B) + DR * (CB.B - CA.B) + DB * (C111.B - CB.B);
    end;
  end;
end;

procedure EvalLut1D(const ALut: TLutData; InR, InG, InB: Single;
  out OutR, OutG, OutB: Single); inline;
var
  S, I0: Integer;
  F, T, Scale: Single;
begin
  S := ALut.Size;
  Scale := S - 1;

  F := Clamp01((InR - ALut.DomainMin.R) / (ALut.DomainMax.R - ALut.DomainMin.R)) * Scale;
  I0 := Trunc(F); if I0 >= S - 1 then I0 := S - 2;
  T := F - I0;
  OutR := ALut.Entries[I0].R + T * (ALut.Entries[I0 + 1].R - ALut.Entries[I0].R);

  F := Clamp01((InG - ALut.DomainMin.G) / (ALut.DomainMax.G - ALut.DomainMin.G)) * Scale;
  I0 := Trunc(F); if I0 >= S - 1 then I0 := S - 2;
  T := F - I0;
  OutG := ALut.Entries[I0].G + T * (ALut.Entries[I0 + 1].G - ALut.Entries[I0].G);

  F := Clamp01((InB - ALut.DomainMin.B) / (ALut.DomainMax.B - ALut.DomainMin.B)) * Scale;
  I0 := Trunc(F); if I0 >= S - 1 then I0 := S - 2;
  T := F - I0;
  OutB := ALut.Entries[I0].B + T * (ALut.Entries[I0 + 1].B - ALut.Entries[I0].B);
end;

var
  gLutCachePath: string = '';
  gLutCacheTime: TFileTime;
  gLutCacheSize: Int64 = -1;
  gLutCacheData: TLutData;

function TryParseFiniteFloat(const S: string; out V: Single;
  const FS: TFormatSettings): Boolean; inline;
begin
  Result := TryStrToFloat(S, V, FS) and (not IsNan(V)) and (not IsInfinite(V));
end;

function GetFileStamp(const APath: string; out ATime: TFileTime;
  out ASize: Int64): Boolean;
var
  Info: TWin32FileAttributeData;
begin
  Result := GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @Info);
  if Result then
  begin
    ATime := Info.ftLastWriteTime;
    ASize := (Int64(Info.nFileSizeHigh) shl 32) or Cardinal(Info.nFileSizeLow);
  end;
end;

function DetectLogLike(const ALut: TLutData): Boolean;
  function GrayLuma(X: Single): Single;
  var
    R, G, B: Single;
  begin
    if ALut.Is1D then
      EvalLut1D(ALut, X, X, X, R, G, B)
    else
      EvalLut3D(ALut, X, X, X, R, G, B);
    Result := 0.299 * Clamp01(R) + 0.587 * Clamp01(G) + 0.114 * Clamp01(B);
  end;
var
  Y15, Y25, Y75, Y85, Slope: Single;
begin
  Y15 := GrayLuma(0.15);
  Y25 := GrayLuma(0.25);
  Y75 := GrayLuma(0.75);
  Y85 := GrayLuma(0.85);
  Slope := (Y75 - Y25) / 0.5;
  Result := (Slope > 1.45) or (Y75 > 0.98) or ((Y15 < 0.03) and (Y85 > 0.97));
end;

function LutBuiltinCount: Integer;
begin
  Result := Length(cLutBuiltins);
end;

function LutBuiltinPath(Index: Integer): string;
begin
  Result := cBuiltinPrefix + cLutBuiltins[Index].Code;
end;

function LutIsBuiltin(const APath: string): Boolean;
begin
  Result := APath.StartsWith(cBuiltinPrefix, True);
end;

function LutDisplayName(const APath: string): string;
var
  I: Integer;
begin
  Result := ExtractFileName(APath);
  if not LutIsBuiltin(APath) then Exit;
  Result := APath.Substring(Length(cBuiltinPrefix));   // kod z nowszej wersji
  for I := 0 to High(cLutBuiltins) do
    if SameText(APath, LutBuiltinPath(I)) then
      Exit(T(cLutBuiltins[I].NameEN));
end;

function LoadBuiltinLut(const APath: string; out ALut: TLutData;
  out AError: string): Boolean;
var
  RS: TResourceStream;
  Name: string;
  Raw: TArray<Word>;
  I, N: Integer;
begin
  Result := False;
  ALut.Clear;
  AError := '';
  Name := 'LUT_' + UpperCase(APath.Substring(Length(cBuiltinPrefix)));
  N := cBuiltinSize * cBuiltinSize * cBuiltinSize;
  if FindResource(HInstance, PChar(Name), RT_RCDATA) = 0 then
  begin
    // makro z nowszej wersji programu
    AError := Format(T('File not found: %s'), [LutDisplayName(APath)]);
    Exit;
  end;
  SetLength(Raw, N * 3);
  RS := TResourceStream.Create(HInstance, Name, RT_RCDATA);
  try
    RS.ReadBuffer(Raw[0], N * 3 * SizeOf(Word));
  finally
    RS.Free;
  end;
  ALut.Size := cBuiltinSize;
  SetLength(ALut.Entries, N);
  for I := 0 to N - 1 do
  begin
    ALut.Entries[I].R := Raw[I * 3] / 65535;
    ALut.Entries[I].G := Raw[I * 3 + 1] / 65535;
    ALut.Entries[I].B := Raw[I * 3 + 2] / 65535;
  end;
  Result := True;
end;

function LoadCubeLut(const APath: string; out ALut: TLutData;
  out AError: string): Boolean;
var
  Lines: TStringList;
  FS: TFormatSettings;
  I, HashPos, Expected, Count, Sz: Integer;
  Has1D, Has3D: Boolean;
  Line, Key: string;
  Tokens: TArray<string>;
  V1, V2, V3: Single;
begin
  if LutIsBuiltin(APath) then
    Exit(LoadBuiltinLut(APath, ALut, AError));
  Result := False;
  ALut.Clear;
  AError := '';
  if (APath = '') or not FileExists(APath) then
  begin
    AError := Format(T('File not found: %s'), [APath]);
    Exit;
  end;

  FS := TFormatSettings.Invariant;
  Lines := TStringList.Create;
  try
    try
      Lines.LoadFromFile(APath, TEncoding.UTF8);
    except
      try
        Lines.LoadFromFile(APath, TEncoding.ANSI);
      except
        AError := Format(T('Cannot load: %s'), [APath]);
        Exit;
      end;
    end;

    Expected := 0;
    Count := 0;
    Has1D := False;
    Has3D := False;

    for I := 0 to Lines.Count - 1 do
    begin
      Line := Lines[I];
      if (I = 0) and (Length(Line) > 0) and (Line[1] = #$FEFF) then
        Delete(Line, 1, 1);
      HashPos := Pos('#', Line);
      if HashPos > 0 then
        Line := Copy(Line, 1, HashPos - 1);
      Line := Trim(Line);
      if Line = '' then Continue;

      Tokens := Line.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
      if Length(Tokens) = 0 then Continue;
      Key := UpperCase(Tokens[0]);

      if Key = 'TITLE' then
      begin
        ALut.Title := Trim(Copy(Line, 6, MaxInt)).DeQuotedString('"');
        Continue;
      end;

      if Key = 'LUT_3D_SIZE' then
      begin
        if Has1D then
        begin
          AError := T('This file contains both a 1D and a 3D table (unsupported).');
          ALut.Clear;
          Exit;
        end;
        if (Length(Tokens) < 2) or not TryStrToInt(Tokens[1], Sz) or
          (Sz < 2) or (Sz > cMax3DSize) then
        begin
          AError := T('Unsupported table size (3D: 2-65, 1D: 2-65536).');
          ALut.Clear;
          Exit;
        end;
        Has3D := True;
        ALut.Is1D := False;
        ALut.Size := Sz;
        Expected := Sz * Sz * Sz;
        SetLength(ALut.Entries, Expected);
        Continue;
      end;

      if Key = 'LUT_1D_SIZE' then
      begin
        if Has3D then
        begin
          AError := T('This file contains both a 1D and a 3D table (unsupported).');
          ALut.Clear;
          Exit;
        end;
        if (Length(Tokens) < 2) or not TryStrToInt(Tokens[1], Sz) or
          (Sz < 2) or (Sz > cMax1DSize) then
        begin
          AError := T('Unsupported table size (3D: 2-65, 1D: 2-65536).');
          ALut.Clear;
          Exit;
        end;
        Has1D := True;
        ALut.Is1D := True;
        ALut.Size := Sz;
        Expected := Sz;
        SetLength(ALut.Entries, Expected);
        Continue;
      end;

      if Key = 'DOMAIN_MIN' then
      begin
        if (Length(Tokens) < 4) or
          not TryParseFiniteFloat(Tokens[1], V1, FS) or
          not TryParseFiniteFloat(Tokens[2], V2, FS) or
          not TryParseFiniteFloat(Tokens[3], V3, FS) then
        begin
          AError := T('Invalid .cube file: invalid input range.');
          ALut.Clear;
          Exit;
        end;
        ALut.DomainMin.R := V1;
        ALut.DomainMin.G := V2;
        ALut.DomainMin.B := V3;
        Continue;
      end;

      if Key = 'DOMAIN_MAX' then
      begin
        if (Length(Tokens) < 4) or
          not TryParseFiniteFloat(Tokens[1], V1, FS) or
          not TryParseFiniteFloat(Tokens[2], V2, FS) or
          not TryParseFiniteFloat(Tokens[3], V3, FS) then
        begin
          AError := T('Invalid .cube file: invalid input range.');
          ALut.Clear;
          Exit;
        end;
        ALut.DomainMax.R := V1;
        ALut.DomainMax.G := V2;
        ALut.DomainMax.B := V3;
        Continue;
      end;

      if (Key = 'LUT_3D_INPUT_RANGE') or (Key = 'LUT_1D_INPUT_RANGE') then
      begin
        if (Length(Tokens) < 3) or
          not TryParseFiniteFloat(Tokens[1], V1, FS) or
          not TryParseFiniteFloat(Tokens[2], V2, FS) then
        begin
          AError := T('Invalid .cube file: invalid input range.');
          ALut.Clear;
          Exit;
        end;
        ALut.DomainMin.R := V1; ALut.DomainMin.G := V1; ALut.DomainMin.B := V1;
        ALut.DomainMax.R := V2; ALut.DomainMax.G := V2; ALut.DomainMax.B := V2;
        Continue;
      end;

      if Length(Tokens) = 3 then
      begin
        if not TryParseFiniteFloat(Tokens[0], V1, FS) or
           not TryParseFiniteFloat(Tokens[1], V2, FS) or
           not TryParseFiniteFloat(Tokens[2], V3, FS) then
        begin
          AError := T('Invalid .cube file: invalid number in colour table.');
          ALut.Clear;
          Exit;
        end;
        if Expected = 0 then
        begin
          AError := T('Invalid .cube file: missing LUT size.');
          ALut.Clear;
          Exit;
        end;
        if Count >= Expected then
        begin
          AError := T('Invalid .cube file: wrong number of entries in the table.');
          ALut.Clear;
          Exit;
        end;
        ALut.Entries[Count].R := V1;
        ALut.Entries[Count].G := V2;
        ALut.Entries[Count].B := V3;
        Inc(Count);
      end;
    end;

    if (Expected = 0) or (Count <> Expected) then
    begin
      AError := T('Invalid .cube file: wrong number of entries in the table.');
      ALut.Clear;
      Exit;
    end;

    if (ALut.DomainMax.R <= ALut.DomainMin.R) or
       (ALut.DomainMax.G <= ALut.DomainMin.G) or
       (ALut.DomainMax.B <= ALut.DomainMin.B) then
    begin
      AError := T('Invalid .cube file: invalid input range.');
      ALut.Clear;
      Exit;
    end;

    ALut.IsLogLike := DetectLogLike(ALut);
    Result := True;
  finally
    Lines.Free;
  end;
end;

function LoadCubeLutCached(const APath: string; out ALut: TLutData;
  out AError: string): Boolean;
var
  FT: TFileTime;
  Sz: Int64;
begin
  Result := False;
  ALut.Clear;
  AError := '';
  if LutIsBuiltin(APath) then
  begin
    FT := Default(TFileTime);   // zasob sie nie zmienia
    Sz := 0;
  end
  else if not GetFileStamp(APath, FT, Sz) then
  begin
    AError := Format(T('File not found: %s'), [APath]);
    Exit;
  end;

  if SameText(APath, gLutCachePath) and
     (Sz = gLutCacheSize) and
     (FT.dwLowDateTime = gLutCacheTime.dwLowDateTime) and
     (FT.dwHighDateTime = gLutCacheTime.dwHighDateTime) and
     gLutCacheData.IsValid then
  begin
    ALut := gLutCacheData;
    Exit(True);
  end;

  if not LoadCubeLut(APath, ALut, AError) then Exit;

  gLutCachePath := APath;
  gLutCacheTime := FT;
  gLutCacheSize := Sz;
  gLutCacheData := ALut;
  Result := True;
end;

procedure ApplyLutToBitmap(Bitmap: TBitmap; const ALut: TLutData;
  Strength: Integer);
var
  W, H, Y: Integer;
  Mix, Inv255: Single;
  Rows: TArray<PRGBTripleArray>;
  Lut: TLutData;   // kopia odwolan dla procedury anonimowej
begin
  if (Bitmap = nil) or not ALut.IsValid then Exit;
  Strength := EnsureRange(Strength, 0, 100);
  if Strength = 0 then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  Lut := ALut;
  Mix := Strength / 100.0;
  Inv255 := 1.0 / 255.0;

  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bitmap.ScanLine[Y];

  TParallel.For(0, H - 1,
    procedure(RowIdx: Integer)
    var
      X: Integer;
      Row: PRGBTripleArray;
      InR, InG, InB, OutR, OutG, OutB: Single;
    begin
      Row := Rows[RowIdx];
      for X := 0 to W - 1 do
      begin
        InR := Row[X].R * Inv255;
        InG := Row[X].G * Inv255;
        InB := Row[X].B * Inv255;

        if Lut.Is1D then
          EvalLut1D(Lut, InR, InG, InB, OutR, OutG, OutB)
        else
          EvalLut3D(Lut, InR, InG, InB, OutR, OutG, OutB);

        OutR := Clamp01(OutR);
        OutG := Clamp01(OutG);
        OutB := Clamp01(OutB);

        if Strength < 100 then
        begin
          OutR := InR + Mix * (OutR - InR);
          OutG := InG + Mix * (OutG - InG);
          OutB := InB + Mix * (OutB - InB);
        end;

        Row[X].R := ClampByte(Round(OutR * 255.0));
        Row[X].G := ClampByte(Round(OutG * 255.0));
        Row[X].B := ClampByte(Round(OutB * 255.0));
      end;
    end);
end;

function LutEsc(const S: string): string;
begin
  Result := StringReplace(S, '%', '%25', [rfReplaceAll]);
  Result := StringReplace(Result, '|', '%7C', [rfReplaceAll]);
end;

function LutUnesc(const S: string): string;
begin
  Result := StringReplace(S, '%7C', '|', [rfReplaceAll]);
  Result := StringReplace(Result, '%25', '%', [rfReplaceAll]);
end;

function DoLutFromStr(Bitmap: TBitmap; const S: string;
  out AError: string): Boolean;
var
  P: TArray<string>;
  Path: string;
  Strength: Integer;
  Lut: TLutData;
begin
  Result := False;
  AError := '';
  P := S.Split(['|']);
  if Length(P) = 0 then Exit;
  Path := LutUnesc(P[0]);
  if Length(P) >= 2 then
    Strength := StrToIntDef(P[1], 100)
  else
    Strength := 100;
  if not LoadCubeLutCached(Path, Lut, AError) then Exit;
  ApplyLutToBitmap(Bitmap, Lut, Strength);
  Result := True;
end;

function ValidateMacroLuts(const Steps: array of TMacroStep;
  out AError: string): Boolean;
var
  I: Integer;
  P: TArray<string>;
  Path: string;
  Lut: TLutData;
begin
  Result := True;
  AError := '';
  for I := 0 to High(Steps) do
  begin
    if not SameText(Steps[I].Code, 'LUT3D') then Continue;
    P := Steps[I].Params.Split(['|']);
    if Length(P) = 0 then
      Path := ''
    else
      Path := LutUnesc(P[0]);
    if not LoadCubeLutCached(Path, Lut, AError) then
    begin
      // komunikat zawsze z nazwa pliku, nie tylko przy jego braku
      if (Path <> '') and not LutIsBuiltin(Path) and (Pos(Path, AError) = 0) then
        AError := AError + sLineBreak + Path;
      Exit(False);
    end;
  end;
end;

end.
