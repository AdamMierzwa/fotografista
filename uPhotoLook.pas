unit uPhotoLook;

// Fotografia > Kolorystyka ze zdjecia (2026-12-27): jasnosc, nasycenie i barwa
// przejete ze zdjecia wzorcowego. Trzy suwaki 0-100: 0 = nic ze wzorca,
// 100 = wszystko; bez ukrytych ograniczen (ustalone z autorem).
// Obliczenia w Lab:
//   Jasnosc   - krzywa z 50 kwantyli L zdjecia i wzorca,
//   Nasycenie - jeden mnoznik a,b: srednia chroma wzorca / zdjecia,
//   Barwa     - przesuniecie sredniej a,b osobno w cieniach, poltonach
//               i swiatlach.
// Kolor spoza sRGB traci nasycenie, kanaly nie sa obcinane.
// Krok makra PHOTOLOOK: jasnosc|nasycenie|barwa i 57 liczb wzorca (razy 100),
// bez sciezki pliku - makro dziala bez zdjecia wzorcowego.
// Proby: tools\tmp\kolorystyka.

interface

uses
  System.SysUtils, System.Math, System.Threading, Vcl.Graphics;

const
  cLookQuantiles = 50;

type
  // co zdjecie wzorcowe daje obrabianemu
  TPhotoLook = record
    Quant: TArray<Double>;      // kwantyle L 0,01..0,99
    Chroma: Double;             // srednia chroma
    MeanA, MeanB: TArray<Double>;   // srednie a,b w trzech strefach L
  end;

  // rozklad obrabianego zdjecia co 0,1 L
  TLookSource = record
    Count, SumA, SumB: TArray<Double>;
    Chroma: Double;
    Total: Double;
  end;

  TLookAmounts = record
    Light, Sat, Hue: Integer;   // 0..100
  end;

function MeasureLookSource(Bitmap: TBitmap): TLookSource;
function LookFromSource(const Src: TLookSource): TPhotoLook;
// Src mierzone raz: podglad i pelne zdjecie dostaja te same krzywe.
procedure ApplyPhotoLook(Bitmap: TBitmap; const Src: TLookSource;
  const Look: TPhotoLook; const Amounts: TLookAmounts);

function PhotoLookToParams(const Look: TPhotoLook;
  const Amounts: TLookAmounts): string;
function PhotoLookFromParams(const Params: string; out Look: TPhotoLook;
  out Amounts: TLookAmounts): Boolean;
// Krok makra; False = niepelny zapis kroku, zdjecie bez zmian.
function DoPhotoLookFromStr(Bitmap: TBitmap; const Params: string): Boolean;

implementation

type
  TBgr = packed record
    B, G, R: Byte;
  end;
  PBgrRow = ^TBgrRow;
  TBgrRow = array[0..MaxInt div SizeOf(TBgr) - 1] of TBgr;

  // wszystko, co zalezy od suwakow i statystyk, policzone przed pikselami
  TLookTables = record
    Lin: TArray<Double>;        // bajt sRGB -> liniowo
    Root: TArray<Double>;       // f(t) z definicji Lab, 0..1
    Gamma: TArray<Byte>;        // liniowo -> bajt sRGB
    NewL, ShiftA, ShiftB: TArray<Double>;   // wg L zdjecia co 0,1
    Gain: Double;
  end;

const
  cBins = 1000;
  cMeasureSide = 900;
  cRootSteps = 16384;
  cGammaSteps = 65535;
  cZoneWidth = 22.0;
  cWhiteX = 0.9504700;
  cWhiteZ = 1.0888300;

function ZoneCentre(Zone: Integer): Double;
begin
  Result := 50;
  if Zone = 0 then Result := 15;
  if Zone = 2 then Result := 85;
end;

function ZoneWeight(L: Double; Zone: Integer): Double;
begin
  Result := Exp(-Sqr((L - ZoneCentre(Zone)) / cZoneWidth)) + 1E-9;
end;

function SrgbToLinear(V: Double): Double;
begin
  if V <= 0.04045 then
    Result := V / 12.92
  else
    Result := Power((V + 0.055) / 1.055, 2.4);
end;

function LabRoot(V: Double): Double;
begin
  if V > 0.008856 then
    Result := Power(V, 1 / 3)
  else
    Result := 7.787 * V + 16 / 116;
end;

function LabCube(V: Double): Double;
begin
  if V > 0.206893 then
    Result := V * V * V
  else
    Result := (V - 16 / 116) / 7.787;
end;

// Zdjecie zmniejszone srednia z kwadratow do ok. 900 px, zeby szum i drobne
// szczegoly nie liczyly sie tyle, co duze plamy koloru.
function MeasureLookSource(Bitmap: TBitmap): TLookSource;
var
  Step, X, Y, BX, BW, YY, N, Bin: Integer;
  Row: PBgrRow;
  SR, SG, SB, SN: TArray<Integer>;
  R, G, B, FX, FY, FZ, L, LA, LB: Double;
begin
  SetLength(Result.Count, cBins + 1);
  SetLength(Result.SumA, cBins + 1);
  SetLength(Result.SumB, cBins + 1);
  Result.Chroma := 0;
  Result.Total := 0;
  for X := 0 to cBins do
  begin
    Result.Count[X] := 0;
    Result.SumA[X] := 0;
    Result.SumB[X] := 0;
  end;
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Step := (Max(Bitmap.Width, Bitmap.Height) + cMeasureSide - 1) div cMeasureSide;
  BW := (Bitmap.Width + Step - 1) div Step;
  SetLength(SR, BW);
  SetLength(SG, BW);
  SetLength(SB, BW);
  SetLength(SN, BW);
  Y := 0;
  while Y < Bitmap.Height do
  begin
    for BX := 0 to BW - 1 do
    begin
      SR[BX] := 0;
      SG[BX] := 0;
      SB[BX] := 0;
      SN[BX] := 0;
    end;
    for YY := Y to Min(Y + Step, Bitmap.Height) - 1 do
    begin
      Row := Bitmap.ScanLine[YY];
      BX := 0;
      N := 0;
      for X := 0 to Bitmap.Width - 1 do
      begin
        SR[BX] := SR[BX] + Row[X].R;
        SG[BX] := SG[BX] + Row[X].G;
        SB[BX] := SB[BX] + Row[X].B;
        SN[BX] := SN[BX] + 1;
        N := N + 1;
        if N = Step then
        begin
          N := 0;
          BX := BX + 1;
        end;
      end;
    end;
    for BX := 0 to BW - 1 do
    begin
      R := SrgbToLinear(SR[BX] / (255.0 * SN[BX]));
      G := SrgbToLinear(SG[BX] / (255.0 * SN[BX]));
      B := SrgbToLinear(SB[BX] / (255.0 * SN[BX]));
      FX := LabRoot((0.4124564 * R + 0.3575761 * G + 0.1804375 * B) / cWhiteX);
      FY := LabRoot(0.2126729 * R + 0.7151522 * G + 0.0721750 * B);
      FZ := LabRoot((0.0193339 * R + 0.1191920 * G + 0.9503041 * B) / cWhiteZ);
      L := 116 * FY - 16;
      LA := 500 * (FX - FY);
      LB := 200 * (FY - FZ);
      Bin := EnsureRange(Round(L * 10), 0, cBins);
      Result.Count[Bin] := Result.Count[Bin] + 1;
      Result.SumA[Bin] := Result.SumA[Bin] + LA;
      Result.SumB[Bin] := Result.SumB[Bin] + LB;
      Result.Chroma := Result.Chroma + Sqrt(LA * LA + LB * LB);
      Result.Total := Result.Total + 1;
    end;
    Y := Y + Step;
  end;
  Result.Chroma := Result.Chroma / Result.Total;
end;

function SourceQuantiles(const Src: TLookSource): TArray<Double>;
var
  I, Bin: Integer;
  Target, Sum: Double;
begin
  SetLength(Result, cLookQuantiles);
  Bin := 0;
  Sum := 0;
  for I := 0 to cLookQuantiles - 1 do
  begin
    Target := (0.01 + 0.98 * I / (cLookQuantiles - 1)) * Src.Total;
    while (Bin < cBins) and (Sum + Src.Count[Bin] < Target) do
    begin
      Sum := Sum + Src.Count[Bin];
      Bin := Bin + 1;
    end;
    Result[I] := Bin / 10.0;
  end;
end;

function RoundStat(V: Double): Double;
begin
  Result := Round(V * 100) / 100.0;
end;

// Zaokraglone jak w zapisie kroku: okno i makro licza to samo.
function LookFromSource(const Src: TLookSource): TPhotoLook;
var
  Zone, Bin: Integer;
  W, SW, SA, SB: Double;
begin
  Result.Quant := SourceQuantiles(Src);
  Result.Chroma := RoundStat(Src.Chroma);
  SetLength(Result.MeanA, 3);
  SetLength(Result.MeanB, 3);
  for Zone := 0 to 2 do
  begin
    SW := 0;
    SA := 0;
    SB := 0;
    for Bin := 0 to cBins do
    begin
      W := ZoneWeight(Bin / 10.0, Zone);
      SW := SW + W * Src.Count[Bin];
      SA := SA + W * Src.SumA[Bin];
      SB := SB + W * Src.SumB[Bin];
    end;
    Result.MeanA[Zone] := RoundStat(SA / SW);
    Result.MeanB[Zone] := RoundStat(SB / SW);
  end;
end;

// Krzywa jasnosci co 1 L: kwantyle zdjecia -> kwantyle wzorca, czern i biel
// na miejscu, wygladzona srednia z 9 punktow, nierosnaca nigdzie w dol.
function LightCurve(const A, B: TArray<Double>): TArray<Double>;
var
  PX, PY, Raw: TArray<Double>;
  I, J, K: Integer;
  S: Double;
begin
  SetLength(PX, cLookQuantiles + 2);
  SetLength(PY, cLookQuantiles + 2);
  PX[0] := 0;
  PY[0] := 0;
  for I := 0 to cLookQuantiles - 1 do
  begin
    PX[I + 1] := A[I] + (I + 1) * 1E-6;
    PY[I + 1] := B[I];
  end;
  PX[cLookQuantiles + 1] := Max(100.0, PX[cLookQuantiles] + 1);
  PY[cLookQuantiles + 1] := 100;
  SetLength(Raw, 101);
  K := 0;
  for I := 0 to 100 do
  begin
    while (K < cLookQuantiles) and (PX[K + 1] < I) do
      K := K + 1;
    Raw[I] := PY[K] + (PY[K + 1] - PY[K]) * (I - PX[K]) / (PX[K + 1] - PX[K]);
  end;
  SetLength(Result, 101);
  for I := 0 to 100 do
  begin
    S := 0;
    for J := I - 4 to I + 4 do
    begin
      if J < 0 then
        S := S + 2 * Raw[0] - Raw[-J]
      else if J > 100 then
        S := S + 2 * Raw[100] - Raw[200 - J]
      else
        S := S + Raw[J];
    end;
    Result[I] := S / 9;
    if I > 0 then
      Result[I] := Max(Result[I], Result[I - 1]);
  end;
  for I := 0 to 100 do
    Result[I] := Min(Max(Result[I], 0.0), 100.0);
end;

function BuildTables(const Src: TLookSource; const Look: TPhotoLook;
  const Amounts: TLookAmounts): TLookTables;
var
  Curve, DA, DB: TArray<Double>;
  I, K, Zone: Integer;
  V, W, SW, SA, SB: Double;
begin
  SetLength(Result.Lin, 256);
  for I := 0 to 255 do
    Result.Lin[I] := SrgbToLinear(I / 255.0);
  SetLength(Result.Root, cRootSteps + 2);
  for I := 0 to cRootSteps + 1 do
    Result.Root[I] := LabRoot(I / cRootSteps);
  SetLength(Result.Gamma, cGammaSteps + 1);
  for I := 0 to cGammaSteps do
  begin
    V := I / cGammaSteps;
    if V <= 0.0031308 then
      V := V * 12.92
    else
      V := 1.055 * Power(V, 1 / 2.4) - 0.055;
    Result.Gamma[I] := EnsureRange(Round(V * 255), 0, 255);
  end;

  Curve := LightCurve(SourceQuantiles(Src), Look.Quant);
  SetLength(Result.NewL, cBins + 2);
  for I := 0 to cBins + 1 do
  begin
    K := Min(I div 10, 99);
    V := I / 10.0 - K;
    V := Curve[K] + (Curve[K + 1] - Curve[K]) * V;
    Result.NewL[I] := I / 10.0 + (V - I / 10.0) * Amounts.Light / 100.0;
  end;
  Result.Gain := 1 + (Look.Chroma / Max(Src.Chroma, 0.5) - 1) *
    Amounts.Sat / 100.0;

  // srednie zdjecia juz po zmianie jasnosci i nasycenia
  SetLength(DA, 3);
  SetLength(DB, 3);
  for Zone := 0 to 2 do
  begin
    SW := 0;
    SA := 0;
    SB := 0;
    for I := 0 to cBins do
    begin
      W := ZoneWeight(Result.NewL[I], Zone);
      SW := SW + W * Src.Count[I];
      SA := SA + W * Src.SumA[I];
      SB := SB + W * Src.SumB[I];
    end;
    DA[Zone] := (Look.MeanA[Zone] - SA / SW * Result.Gain) * Amounts.Hue / 100.0;
    DB[Zone] := (Look.MeanB[Zone] - SB / SW * Result.Gain) * Amounts.Hue / 100.0;
  end;
  SetLength(Result.ShiftA, cBins + 2);
  SetLength(Result.ShiftB, cBins + 2);
  for I := 0 to cBins + 1 do
  begin
    SW := 0;
    SA := 0;
    SB := 0;
    for Zone := 0 to 2 do
    begin
      W := ZoneWeight(Result.NewL[I], Zone);
      SW := SW + W;
      SA := SA + W * DA[Zone];
      SB := SB + W * DB[Zone];
    end;
    Result.ShiftA[I] := SA / SW;
    Result.ShiftB[I] := SB / SW;
  end;
end;

function RootAt(const T: TLookTables; V: Double): Double;
var
  I: Integer;
begin
  V := V * cRootSteps;
  I := EnsureRange(Trunc(V), 0, cRootSteps);
  Result := T.Root[I] + (T.Root[I + 1] - T.Root[I]) * (V - I);
end;

procedure LabToLinear(L, LA, LB: Double; out R, G, B: Double);
var
  X, Y, Z: Double;
begin
  Y := (L + 16) / 116;
  X := LabCube(Y + LA / 500) * cWhiteX;
  Z := LabCube(Y - LB / 200) * cWhiteZ;
  Y := LabCube(Y);
  R := 3.2404542 * X - 1.5371385 * Y - 0.4985314 * Z;
  G := -0.9692660 * X + 1.8760108 * Y + 0.0415560 * Z;
  B := 0.0556434 * X - 0.2040259 * Y + 1.0572252 * Z;
end;

function InGamut(R, G, B: Double): Boolean;
begin
  Result := (Min(R, Min(G, B)) > -0.002) and (Max(R, Max(G, B)) < 1.002);
end;

function GammaAt(const T: TLookTables; V: Double): Byte;
var
  I: Integer;
begin
  I := EnsureRange(Round(V * cGammaSteps), 0, cGammaSteps);
  Result := T.Gamma[I];
end;

procedure LookRow(Row: PBgrRow; W: Integer; const T: TLookTables);
var
  X, I, Pass: Integer;
  R, G, B, FX, FY, FZ, L, F, LA, LB, Lo, Hi, K: Double;
begin
  for X := 0 to W - 1 do
  begin
    R := T.Lin[Row[X].R];
    G := T.Lin[Row[X].G];
    B := T.Lin[Row[X].B];
    FX := RootAt(T, (0.4124564 * R + 0.3575761 * G + 0.1804375 * B) / cWhiteX);
    FY := RootAt(T, 0.2126729 * R + 0.7151522 * G + 0.0721750 * B);
    FZ := RootAt(T, (0.0193339 * R + 0.1191920 * G + 0.9503041 * B) / cWhiteZ);
    L := Min(Max((116 * FY - 16) * 10, 0.0), cBins + 0.0);
    I := Trunc(L);
    F := L - I;
    L := T.NewL[I] + (T.NewL[I + 1] - T.NewL[I]) * F;
    LA := 500 * (FX - FY) * T.Gain + T.ShiftA[I] +
      (T.ShiftA[I + 1] - T.ShiftA[I]) * F;
    LB := 200 * (FY - FZ) * T.Gain + T.ShiftB[I] +
      (T.ShiftB[I + 1] - T.ShiftB[I]) * F;
    LabToLinear(L, LA, LB, R, G, B);
    if not InGamut(R, G, B) then
    begin
      Lo := 0;
      Hi := 1;
      for Pass := 1 to 9 do
      begin
        K := (Lo + Hi) / 2;
        LabToLinear(L, LA * K, LB * K, R, G, B);
        if InGamut(R, G, B) then
          Lo := K
        else
          Hi := K;
      end;
      LabToLinear(L, LA * Lo, LB * Lo, R, G, B);
    end;
    Row[X].R := GammaAt(T, R);
    Row[X].G := GammaAt(T, G);
    Row[X].B := GammaAt(T, B);
  end;
end;

procedure LookRows(Bitmap: TBitmap; const ATables: TLookTables);
var
  Rows: TArray<PBgrRow>;
  T: TLookTables;   // kopia odwolan dla procedury anonimowej
  W, Y: Integer;
begin
  T := ATables;
  W := Bitmap.Width;
  SetLength(Rows, Bitmap.Height);
  for Y := 0 to Bitmap.Height - 1 do
    Rows[Y] := Bitmap.ScanLine[Y];
  TParallel.For(0, Bitmap.Height - 1,
    procedure(RowIdx: Integer)
    begin
      LookRow(Rows[RowIdx], W, T);
    end);
end;

procedure ApplyPhotoLook(Bitmap: TBitmap; const Src: TLookSource;
  const Look: TPhotoLook; const Amounts: TLookAmounts);
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) or (Src.Total = 0) then Exit;
  if (Length(Look.Quant) <> cLookQuantiles) or
    (Amounts.Light + Amounts.Sat + Amounts.Hue = 0) then Exit;
  LookRows(Bitmap, BuildTables(Src, Look, Amounts));
end;

function PhotoLookToParams(const Look: TPhotoLook;
  const Amounts: TLookAmounts): string;
var
  I: Integer;

  procedure Add(V: Double);
  begin
    Result := Result + '|' + IntToStr(Round(V * 100));
  end;

begin
  Result := IntToStr(Amounts.Light) + '|' + IntToStr(Amounts.Sat) + '|' +
    IntToStr(Amounts.Hue);
  Add(Look.Chroma);
  for I := 0 to 2 do
  begin
    Add(Look.MeanA[I]);
    Add(Look.MeanB[I]);
  end;
  for I := 0 to cLookQuantiles - 1 do
    Add(Look.Quant[I]);
end;

function PhotoLookFromParams(const Params: string; out Look: TPhotoLook;
  out Amounts: TLookAmounts): Boolean;
var
  P: TArray<string>;
  I: Integer;

  function Value(AIndex, AMin, AMax: Integer): Double;
  begin
    Result := EnsureRange(StrToIntDef(P[AIndex], 0), AMin, AMax) / 100.0;
  end;

begin
  Look := Default(TPhotoLook);
  P := Params.Split(['|']);
  Result := Length(P) >= 10 + cLookQuantiles;
  if Length(P) < 3 then
  begin
    Amounts := Default(TLookAmounts);
    Exit;
  end;
  Amounts.Light := EnsureRange(StrToIntDef(P[0], 0), 0, 100);
  Amounts.Sat := EnsureRange(StrToIntDef(P[1], 0), 0, 100);
  Amounts.Hue := EnsureRange(StrToIntDef(P[2], 0), 0, 100);
  if not Result then Exit;
  Look.Chroma := Value(3, 0, 20000);
  SetLength(Look.MeanA, 3);
  SetLength(Look.MeanB, 3);
  for I := 0 to 2 do
  begin
    Look.MeanA[I] := Value(4 + I * 2, -20000, 20000);
    Look.MeanB[I] := Value(5 + I * 2, -20000, 20000);
  end;
  SetLength(Look.Quant, cLookQuantiles);
  for I := 0 to cLookQuantiles - 1 do
    Look.Quant[I] := Value(10 + I, 0, 10000);
end;

function DoPhotoLookFromStr(Bitmap: TBitmap; const Params: string): Boolean;
var
  Look: TPhotoLook;
  Amounts: TLookAmounts;
begin
  Result := PhotoLookFromParams(Params, Look, Amounts);
  if not Result or (Bitmap.Width = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  ApplyPhotoLook(Bitmap, MeasureLookSource(Bitmap), Look, Amounts);
end;

end.
