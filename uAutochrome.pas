unit uAutochrome;

// Autochrom (2026-12-24): barwne zdjecie na szklanej plycie z poczatku XX wieku.
// Sposob sprawdzony w Pythonie (tools/tmp/autochrom/proba5.py):
//   1. kontrast i zakres jasnosci plyty, lekkie zmiekczenie szczegolow
//   2. barwy rozmyte i sprowadzone do kilku kotwic: cegla, skora, ochra,
//      oliwka, szara zielen, przygaszony granat, wrzos
//   3. zabarwienie plyty zalezne od jasnosci i odmiany
//   4. ziarno skrobi: jasnosc drobin i trojbarwna domieszka, najmocniejsza
//      w jasnych, gladkich miejscach
// Modul nie zna okien. Analiza liczy sie raz z calego obrazu, a podglad,
// fragment 100% i wynik korzystaja z tych samych map.

interface

uses
  System.SysUtils, System.Classes, System.Math, System.Threading, Vcl.Graphics;

type
  TAutoBgr = packed record
    B, G, R: Byte;
  end;
  PAutoRow = ^TAutoRow;
  TAutoRow = array[0..MaxInt div 3 - 1] of TAutoBgr;

  TAutoRange = procedure(ALo, AHi: Integer) of object;

  TAutochromeParams = record
    Look: Integer;        // odmiana, patrz cAutochromeLooks w oknie
    Colour: Integer;      // sila barw w %, 100 = wzorzec
    GrainSize: Integer;   // wielkosc ziarna w %, 100 = wzorzec
    Grain: Integer;       // sila ziarna w %, 100 = wzorzec
    Seed: Cardinal;
  end;

  TAutochrome = class
  private
    FImgW, FImgH: Integer;        // zbadany obraz
    FDiag: Double;                // przekatna calego zdjecia w pikselach
    FCell: Integer;               // bok komorki mapy w pikselach obrazu
    FMapW, FMapH: Integer;
    FL: TArray<Single>;           // jasnosc 0..1 (komorki)
    FA, FB: TArray<Single>;       // barwa Lab, potem barwa po sprowadzeniu
    FSoft: TArray<Single>;        // szeroko rozmyta jasnosc
    FGlat: TArray<Single>;        // 1 = gladkie miejsce, 0 = szczegoly
    FLow, FSpan: Double;          // zakres jasnosci obrazu
    FMedA, FMedB: Double;
    FLinR, FLinG, FLinB: TArray<Single>; // bajt -> skladnik Y
    FLin: TArray<Single>;         // bajt -> swiatlo 0..1
    FRoot: TArray<Single>;        // swiatlo -> f() z CIELAB
    FEnc: TArray<Single>;         // swiatlo -> poziom 0..255
    // dane dla watkow
    FSrc, FDst: TArray<PAutoRow>;
    FSrcW, FSrcH, FOutW: Integer;
    FOrgX, FOrgY: Integer;
    FPlane, FPass: TArray<Single>;
    FKernel: TArray<Single>;
    FRad: Integer;
    FScale: Double;               // pikseli zbadanego obrazu na piksel zrodla
    FTone, FTintA, FTintB, FChroma, FAmp, FMixK: TArray<Single>;
    FMapCol: TArray<Integer>;
    FMapFrac: TArray<Single>;
    FGrCol: TArray<Integer>;
    FGr0, FGr1, FGr2, FGr3: TArray<Single>;
    FGrStep: Double;
    FGrShiftY: Integer;
    FTile: TArray<ShortInt>;      // 4 warstwy na przemian: jasnosc, R, G, B
    FRaw, FRawPass: TArray<Single>;
    FKernMono, FKernTint: TArray<Single>;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TAutoRange);
    procedure BuildTables;
    procedure SetKernel(ASigma: Double);
    procedure BlurRowsH(ALo, AHi: Integer);
    procedure BlurRowsV(ALo, AHi: Integer);
    procedure BlurPlane(const APlane: TArray<Single>; ASigma: Double);
    function CellSigma(ASigma: Double): Double;
    procedure MapRows(ALo, AHi: Integer);
    procedure ColourRows(ALo, AHi: Integer);
    procedure FindRange;
    function MedianOf(const APlane: TArray<Single>): Double;
    procedure TileRowsH(ALo, AHi: Integer);
    procedure TileRowsV(ALo, AHi: Integer);
    procedure BuildTile;
    procedure BuildLook(const AParams: TAutochromeParams; AAtten: Double);
    procedure BuildColumns(ASeed: Cardinal);
    procedure RenderRows(ALo, AHi: Integer);
  public
    // Analiza calego obrazu (24 bity); wycinek zaznaczenia zna skale zdjecia
    // z uEffectScale.
    procedure Analyse(Bmp: TBitmap);
    // Dst (24 bity) = wynik dla Src od punktu (X0, Y0). Src to zbadany obraz
    // albo jego pomniejszenie; Src i Dst musza byc roznymi bitmapami.
    procedure Render(Src, Dst: TBitmap; X0, Y0: Integer;
      const AParams: TAutochromeParams);
    // Wynik w miejscu zbadanego obrazu
    procedure Apply(Bmp: TBitmap; const AParams: TAutochromeParams);
  end;

// Numer wzoru ziarna, nigdy 0
function NewAutochromeSeed: Cardinal;
// Dla makr: analiza i wynik; Seed = 0 losuje wzor ziarna.
procedure DoAutochrome(Bitmap: TBitmap; Look, Colour, GrainSize, Grain: Integer;
  Seed: Cardinal = 0);

implementation

uses
  uEffectScale;

const
  cMapDiag = 1400.0;           // przekatna mapy w komorkach (najwyzej)
  cRootMax = 16383;
  cToneMax = 4095;
  cLightMax = 1000;            // tablice po jasnosci wyniku: 0,1 L
  cBins = 4096;
  cMinSpan = 0.6;              // najmniejszy zakres rozciagany na cala plyte
  cTile = 2048;                // bok kafelka ziarna w polowkach drobiny
  cTileMask = 2047;
  cTileScale = 28.0;           // odchylenie 1 = 28 w kafelku
  cGrainDiag = 1700.0;         // drobin na przekatnej zdjecia przy 100%
  cAnchors = 7;
  // kotwice barw: cegla, skora, ochra, oliwka, szara zielen, granat, wrzos
  cHue: array[0..6] of Double = (22, 46, 78, 112, 158, 264, 345);
  cSat: array[0..6] of Double = (30, 13, 21, 26, 19, 19, 22);
  // odmiany: dobrze zachowany, rozowy, zielonkawy, niebieskie cienie
  cLookLo: array[0..3] of Double = (4, 24, 9, 8);
  cLookHi: array[0..3] of Double = (85, 86, 80, 93);
  cLookGamma: array[0..3] of Double = (0.92, 0.80, 1.10, 0.88);
  cLookSat: array[0..3] of Double = (1.05, 0.95, 1.0, 0.95);
  // zabarwienie plyty dla L = 10, 45, 85 (po trzy liczby na odmiane)
  cLookA: array[0..11] of Double = (0, 1, 0, 9, 12, 14, -5, -1, 4, 4, 1, -2);
  cLookB: array[0..11] of Double = (1, 4, 5, 3, 12, 21, 2, 5, 7, -12, -1, 6);
  // sila ziarna (poziomy 0-255) zaleznie od jasnosci
  cAmpL: array[0..4] of Double = (0, 12, 40, 65, 95);
  cAmpV: array[0..4] of Double = (1, 4, 10, 9, 7);
  // drobiny pomaranczowe, zielone, fioletowe: po R, G, B
  cStarch: array[0..8] of Double = (1.3, 0.1, -1.2, -1.0, 0.9, -0.5, -0.3, -1.0, 1.7);

var
  // liczony raz, przy pierwszym uzyciu
  StarchTile: TArray<ShortInt>;

{$IFOPT Q+}{$DEFINE AC_Q_ON}{$Q-}{$ENDIF}
{$IFOPT R+}{$DEFINE AC_R_ON}{$R-}{$ENDIF}

// Liczba 0..16777215 z polozenia. Mnozenie i dodawanie Cardinal modulo 2^32
// jest zamierzone.
function StarchHash(AX, AY, ASalt: Integer): Integer;
var
  H: Cardinal;
begin
  H := Cardinal(AX) * Cardinal(374761393) + Cardinal(AY) * Cardinal(668265263) +
    Cardinal(ASalt) * Cardinal(1442695041);
  H := (H xor (H shr 13)) * Cardinal(1274126177);
  H := H xor (H shr 16);
  H := H * Cardinal(1540483477);
  Result := Integer(H shr 8);
end;

{$IFDEF AC_Q_ON}{$Q+}{$UNDEF AC_Q_ON}{$ENDIF}
{$IFDEF AC_R_ON}{$R+}{$UNDEF AC_R_ON}{$ENDIF}

function SmoothStep01(AValue: Double): Double;
begin
  Result := EnsureRange(AValue, 0.0, 1.0);
  Result := Result * Result * (3.0 - 2.0 * Result);
end;

function LabInv(AValue: Double): Double;
begin
  if AValue > 0.2068966 then
    Result := AValue * AValue * AValue
  else
    Result := (AValue - 0.1379310) / 7.787037;
end;

// Jadro Gaussa o sumie 1, srodek w polowie tablicy
function GaussKernel(ASigma: Double): TArray<Single>;
var
  I, Rad: Integer;
  Sum: Double;
begin
  Rad := 0;
  if ASigma >= 0.25 then
    Rad := Ceil(ASigma * 3.0);
  SetLength(Result, 2 * Rad + 1);
  Sum := 0;
  for I := 0 to 2 * Rad do
  begin
    if Rad = 0 then
      Result[I] := 1.0
    else
      Result[I] := Exp(-(I - Rad) * (I - Rad) / (2.0 * ASigma * ASigma));
    Sum := Sum + Result[I];
  end;
  for I := 0 to 2 * Rad do
    Result[I] := Result[I] / Sum;
end;

{ TAutochrome }

procedure TAutochrome.ParFor(ACount, AChunk: Integer; const ABody: TAutoRange);
var
  Chunks, Total, Chunk: Integer;
  Body: TAutoRange;
begin
  if ACount <= 0 then Exit;
  Total := ACount;
  Chunk := AChunk;
  Body := ABody;
  Chunks := (Total + Chunk - 1) div Chunk;
  if Chunks <= 1 then
    Body(0, Total - 1)
  else
    TParallel.For(0, Chunks - 1,
      procedure(C: Integer)
      begin
        Body(C * Chunk, Min(Total, (C + 1) * Chunk) - 1);
      end);
end;

procedure TAutochrome.BuildTables;
var
  I: Integer;
  V: Double;
begin
  if Length(FLin) > 0 then Exit;
  SetLength(FLin, 256);
  SetLength(FLinR, 256);
  SetLength(FLinG, 256);
  SetLength(FLinB, 256);
  for I := 0 to 255 do
  begin
    V := I / 255.0;
    if V <= 0.04045 then
      V := V / 12.92
    else
      V := Power((V + 0.055) / 1.055, 2.4);
    FLin[I] := V;
    FLinR[I] := V * 0.2126729;
    FLinG[I] := V * 0.7151522;
    FLinB[I] := V * 0.0721750;
  end;
  SetLength(FRoot, cRootMax + 1);
  SetLength(FEnc, cRootMax + 1);
  for I := 0 to cRootMax do
  begin
    V := I / cRootMax;
    if V > 0.008856 then
      FRoot[I] := Power(V, 1.0 / 3.0)
    else
      FRoot[I] := 7.787037 * V + 0.1379310;
    if V <= 0.0031308 then
      FEnc[I] := 255.0 * 12.92 * V
    else
      FEnc[I] := 255.0 * (1.055 * Power(V, 1.0 / 2.4) - 0.055);
  end;
end;

procedure TAutochrome.SetKernel(ASigma: Double);
begin
  FKernel := GaussKernel(ASigma);
  FRad := (Length(FKernel) - 1) div 2;
end;

procedure TAutochrome.BlurRowsH(ALo, AHi: Integer);
var
  X, Y, K, Base: Integer;
  Sum: Single;
begin
  for Y := ALo to AHi do
  begin
    Base := Y * FMapW;
    for X := 0 to FMapW - 1 do
    begin
      Sum := 0;
      if (X >= FRad) and (X + FRad < FMapW) then
        for K := -FRad to FRad do
          Sum := Sum + FKernel[K + FRad] * FPlane[Base + X + K]
      else
        for K := -FRad to FRad do
          Sum := Sum + FKernel[K + FRad] *
            FPlane[Base + EnsureRange(X + K, 0, FMapW - 1)];
      FPass[Base + X] := Sum;
    end;
  end;
end;

procedure TAutochrome.BlurRowsV(ALo, AHi: Integer);
var
  X, Y, K, Base, From: Integer;
  W: Single;
begin
  for Y := ALo to AHi do
  begin
    Base := Y * FMapW;
    for X := 0 to FMapW - 1 do
      FPlane[Base + X] := 0;
    for K := -FRad to FRad do
    begin
      From := EnsureRange(Y + K, 0, FMapH - 1) * FMapW;
      W := FKernel[K + FRad];
      for X := 0 to FMapW - 1 do
        FPlane[Base + X] := FPlane[Base + X] + W * FPass[From + X];
    end;
  end;
end;

// Rozmycie mapy w miejscu (sigma w komorkach)
procedure TAutochrome.BlurPlane(const APlane: TArray<Single>; ASigma: Double);
begin
  SetKernel(ASigma);
  if FRad = 0 then Exit;
  FPlane := APlane;
  ParFor(FMapH, 32, BlurRowsH);
  ParFor(FMapH, 32, BlurRowsV);
end;

// Sigma w pikselach obrazu -> w komorkach; srednia z komorki juz rozmywa
function TAutochrome.CellSigma(ASigma: Double): Double;
begin
  Result := Sqrt(Max(ASigma * ASigma - (FCell * FCell - 1) / 12.0, 0.0)) / FCell;
end;

// Srednie Lab w komorkach mapy
procedure TAutochrome.MapRows(ALo, AHi: Integer);
var
  MY, MX, X, Y, Y0, Y1, Base, Cnt, CR, CG, CB: Integer;
  Row: PAutoRow;
  SL, SA, SB: TArray<Single>;
  LR, LG, LB, FX, FY, FZ: Single;
begin
  SetLength(SL, FMapW);
  SetLength(SA, FMapW);
  SetLength(SB, FMapW);
  for MY := ALo to AHi do
  begin
    for MX := 0 to FMapW - 1 do
    begin
      SL[MX] := 0;
      SA[MX] := 0;
      SB[MX] := 0;
    end;
    Y0 := MY * FCell;
    Y1 := Min(FImgH, Y0 + FCell) - 1;
    for Y := Y0 to Y1 do
    begin
      Row := FSrc[Y];
      MX := 0;
      Cnt := 0;
      for X := 0 to FImgW - 1 do
      begin
        CR := Row[X].R;
        CG := Row[X].G;
        CB := Row[X].B;
        LR := FLin[CR];
        LG := FLin[CG];
        LB := FLin[CB];
        FX := FRoot[Round((0.4339499 * LR + 0.3762098 * LG + 0.1898403 * LB) * cRootMax)];
        FY := FRoot[Round((FLinR[CR] + FLinG[CG] + FLinB[CB]) * cRootMax)];
        FZ := FRoot[Round((0.0177566 * LR + 0.1094680 * LG + 0.8727754 * LB) * cRootMax)];
        SL[MX] := SL[MX] + FY;
        SA[MX] := SA[MX] + FX - FY;
        SB[MX] := SB[MX] + FY - FZ;
        Cnt := Cnt + 1;
        if Cnt = FCell then
        begin
          Cnt := 0;
          MX := MX + 1;
        end;
      end;
    end;
    Base := MY * FMapW;
    for MX := 0 to FMapW - 1 do
    begin
      Cnt := (Min(FImgW, (MX + 1) * FCell) - MX * FCell) * (Y1 - Y0 + 1);
      FL[Base + MX] := 1.16 * SL[MX] / Cnt - 0.16;
      FA[Base + MX] := 500.0 * SA[MX] / Cnt;
      FB[Base + MX] := 200.0 * SB[MX] / Cnt;
    end;
  end;
end;

// Barwa sprowadzona do kotwic (bez zaleznosci od jasnosci)
procedure TAutochrome.ColourRows(ALo, AHi: Integer);
var
  Y, X, I, K: Integer;
  A, B, C, Hue, D, S, Sum, Weight, OutA, OutB: Double;
begin
  for Y := ALo to AHi do
    for X := 0 to FMapW - 1 do
    begin
      I := Y * FMapW + X;
      A := FA[I] - 0.5 * FMedA;
      B := FB[I] - 0.5 * FMedB;
      C := Sqrt(A * A + B * B);
      OutA := 0;
      OutB := 0;
      if C > 4.0 then
      begin
        Hue := ArcTan2(B, A) * 57.29577951;
        Sum := 0;
        for K := 0 to cAnchors - 1 do
        begin
          D := Hue - cHue[K];
          if D < -180.0 then
            D := D + 360.0;
          if D < -180.0 then
            D := D + 360.0;
          D := D / 15.0;
          Weight := Exp(-D * D) + 1.0e-9;
          Sum := Sum + Weight;
          OutA := OutA + Weight * cSat[K] * Cos(cHue[K] / 57.29577951);
          OutB := OutB + Weight * cSat[K] * Sin(cHue[K] / 57.29577951);
        end;
        S := SmoothStep01((C - 4.0) / 14.0) * (1.0 - Exp(-C / 22.0)) / Sum;
        OutA := OutA * S;
        OutB := OutB * S;
      end;
      FA[I] := OutA;
      FB[I] := OutB;
    end;
end;

// Zakres jasnosci: 0,5% i 99,5% rozkladu
procedure TAutochrome.FindRange;
var
  Hist: TArray<Integer>;
  I, Bin, Cum, Total, LoBin, HiBin: Integer;
begin
  SetLength(Hist, cBins);
  Total := FMapW * FMapH;
  for I := 0 to Total - 1 do
  begin
    Bin := EnsureRange(Round(FL[I] * (cBins - 1)), 0, cBins - 1);
    Hist[Bin] := Hist[Bin] + 1;
  end;
  LoBin := -1;
  HiBin := -1;
  Cum := 0;
  for I := 0 to cBins - 1 do
  begin
    Cum := Cum + Hist[I];
    if (LoBin < 0) and (Cum >= 0.005 * Total) then
      LoBin := I;
    if (HiBin < 0) and (Cum >= 0.995 * Total) then
      HiBin := I;
  end;
  FLow := LoBin / (cBins - 1);
  FSpan := (HiBin - LoBin) / (cBins - 1);
  // Malo zroznicowany obraz (samo niebo w zaznaczeniu): zakres poszerzony
  // tak, zeby jasny obraz zostal jasny, a ciemny ciemny.
  if FSpan < cMinSpan then
  begin
    FLow := FLow - (cMinSpan - FSpan) * FLow / (1.0 - FSpan);
    FSpan := cMinSpan;
  end;
end;

// Mediana mapy barwy (zakres -128..128)
function TAutochrome.MedianOf(const APlane: TArray<Single>): Double;
var
  Hist: TArray<Integer>;
  I, Bin, Cum, Total: Integer;
begin
  Result := 0;
  SetLength(Hist, cBins);
  Total := FMapW * FMapH;
  for I := 0 to Total - 1 do
  begin
    Bin := EnsureRange(Round((APlane[I] + 128.0) * 16.0), 0, cBins - 1);
    Hist[Bin] := Hist[Bin] + 1;
  end;
  Cum := 0;
  for I := 0 to cBins - 1 do
  begin
    Cum := Cum + Hist[I];
    if Cum * 2.0 >= Total then
    begin
      Result := I / 16.0 - 128.0;
      Break;
    end;
  end;
end;

procedure TAutochrome.Analyse(Bmp: TBitmap);
var
  I, Y: Integer;
  Grain: Double;
begin
  BuildTables;
  FImgW := Bmp.Width;
  FImgH := Bmp.Height;
  if (FImgW = 0) or (FImgH = 0) then Exit;
  FDiag := Sqrt(Sqr(FImgW * gEffectRefScale) + Sqr(FImgH * gEffectRefScaleY));
  FCell := Max(1, Ceil(FDiag / cMapDiag));
  FMapW := (FImgW + FCell - 1) div FCell;
  FMapH := (FImgH + FCell - 1) div FCell;
  SetLength(FL, FMapW * FMapH);
  SetLength(FA, FMapW * FMapH);
  SetLength(FB, FMapW * FMapH);
  SetLength(FPass, FMapW * FMapH);
  SetLength(FSrc, FImgH);
  for Y := 0 to FImgH - 1 do
    FSrc[Y] := Bmp.ScanLine[Y];
  ParFor(FMapH, 8, MapRows);

  FSoft := Copy(FL);
  BlurPlane(FSoft, CellSigma(FDiag / 300.0));
  BlurPlane(FL, CellSigma(FDiag / 2300.0));
  for I := 0 to FMapW * FMapH - 1 do
    FL[I] := 0.75 * FL[I] + 0.25 * FSoft[I];
  FindRange;

  // gladkie miejsca: male odchylenia od otoczenia
  Grain := Max(1.0, FDiag / cGrainDiag);
  FGlat := Copy(FL);
  BlurPlane(FGlat, CellSigma(2.5 * Grain));
  for I := 0 to FMapW * FMapH - 1 do
    FGlat[I] := Abs(FL[I] - FGlat[I]);
  BlurPlane(FGlat, CellSigma(4.0 * Grain));
  for I := 0 to FMapW * FMapH - 1 do
    FGlat[I] := Exp(-FGlat[I] / 0.02);

  BlurPlane(FA, CellSigma(FDiag / 420.0));
  BlurPlane(FB, CellSigma(FDiag / 420.0));
  FMedA := MedianOf(FA);
  FMedB := MedianOf(FB);
  ParFor(FMapH, 8, ColourRows);
end;

procedure TAutochrome.TileRowsH(ALo, AHi: Integer);
var
  X, Y, K, C, Kind, RadM, RadT, Src: Integer;
  Sum: Single;
  Line: TArray<Single>;
begin
  SetLength(Line, cTile * 4);
  RadM := (Length(FKernMono) - 1) div 2;
  RadT := (Length(FKernTint) - 1) div 2;
  for Y := ALo to AHi do
  begin
    for X := 0 to cTile - 1 do
    begin
      Line[X * 4] := StarchHash(X, Y, 1) / 8388607.5 - 1.0;
      Kind := StarchHash(X, Y, 2) mod 3;
      for C := 0 to 2 do
        Line[X * 4 + C + 1] := cStarch[Kind * 3 + C];
    end;
    for X := 0 to cTile - 1 do
    begin
      Sum := 0;
      for K := -RadM to RadM do
        Sum := Sum + FKernMono[K + RadM] * Line[((X + K) and cTileMask) * 4];
      FRawPass[(Y * cTile + X) * 4] := Sum;
      for C := 1 to 3 do
      begin
        Sum := 0;
        for K := -RadT to RadT do
        begin
          Src := ((X + K) and cTileMask) * 4 + C;
          Sum := Sum + FKernTint[K + RadT] * Line[Src];
        end;
        FRawPass[(Y * cTile + X) * 4 + C] := Sum;
      end;
    end;
  end;
end;

procedure TAutochrome.TileRowsV(ALo, AHi: Integer);
var
  X, Y, K, C, RadM, RadT, Base, From: Integer;
  W: Single;
begin
  RadM := (Length(FKernMono) - 1) div 2;
  RadT := (Length(FKernTint) - 1) div 2;
  for Y := ALo to AHi do
  begin
    Base := Y * cTile * 4;
    for X := 0 to cTile * 4 - 1 do
      FRaw[Base + X] := 0;
    for K := -RadM to RadM do
    begin
      From := ((Y + K) and cTileMask) * cTile * 4;
      W := FKernMono[K + RadM];
      for X := 0 to cTile - 1 do
        FRaw[Base + X * 4] := FRaw[Base + X * 4] + W * FRawPass[From + X * 4];
    end;
    for K := -RadT to RadT do
    begin
      From := ((Y + K) and cTileMask) * cTile * 4;
      W := FKernTint[K + RadT];
      for X := 0 to cTile - 1 do
        for C := 1 to 3 do
          FRaw[Base + X * 4 + C] := FRaw[Base + X * 4 + C] +
            W * FRawPass[From + X * 4 + C];
    end;
  end;
end;

// Kafelek ziarna w polowkach drobiny: jasnosc (sigma 0,42 drobiny) i barwa
// (0,5 drobiny). Srednia 0, odchylenie 1 (barwa: wspolne dla trzech skladowych).
procedure TAutochrome.BuildTile;
var
  I, C, Count: Integer;
  Mean, Dev, MonoDev, TintDev: Double;
  Means: TArray<Double>;
  Tile: TArray<ShortInt>;
begin
  if Length(StarchTile) = 0 then
  begin
    Count := cTile * cTile;
    FKernMono := GaussKernel(0.84);
    FKernTint := GaussKernel(1.0);
    SetLength(FRaw, Count * 4);
    SetLength(FRawPass, Count * 4);
    ParFor(cTile, 32, TileRowsH);
    ParFor(cTile, 32, TileRowsV);
    SetLength(FRawPass, 0);
    SetLength(Means, 4);
    MonoDev := 0;
    TintDev := 0;
    for C := 0 to 3 do
    begin
      Mean := 0;
      for I := 0 to Count - 1 do
        Mean := Mean + FRaw[I * 4 + C];
      Mean := Mean / Count;
      Dev := 0;
      for I := 0 to Count - 1 do
        Dev := Dev + Sqr(FRaw[I * 4 + C] - Mean);
      Means[C] := Mean;
      if C = 0 then
        MonoDev := Sqrt(Dev / Count)
      else
        TintDev := TintDev + Dev / Count / 3.0;
    end;
    TintDev := Sqrt(TintDev);
    SetLength(Tile, Count * 4);
    for C := 0 to 3 do
    begin
      Dev := TintDev;
      if C = 0 then
        Dev := MonoDev;
      for I := 0 to Count - 1 do
        Tile[I * 4 + C] := EnsureRange(Round((FRaw[I * 4 + C] - Means[C]) / Dev *
          cTileScale), -127, 127);
    end;
    SetLength(FRaw, 0);
    StarchTile := Tile;
  end;
  FTile := StarchTile;
end;

// Tablice odmiany i suwakow
procedure TAutochrome.BuildLook(const AParams: TAutochromeParams; AAtten: Double);
var
  I, K, Look: Integer;
  T, L, F: Double;
begin
  Look := EnsureRange(AParams.Look, 0, 3);
  SetLength(FTone, cToneMax + 1);
  for I := 0 to cToneMax do
  begin
    T := Power(EnsureRange((I / cToneMax - FLow) / FSpan, 0.0, 1.0), cLookGamma[Look]);
    T := 0.6 * T + 0.4 * SmoothStep01(T);
    FTone[I] := cLookLo[Look] + (cLookHi[Look] - cLookLo[Look]) * T;
  end;
  SetLength(FTintA, cLightMax + 1);
  SetLength(FTintB, cLightMax + 1);
  SetLength(FChroma, cLightMax + 1);
  SetLength(FAmp, cLightMax + 1);
  SetLength(FMixK, cLightMax + 1);
  for I := 0 to cLightMax do
  begin
    L := I * 100.0 / cLightMax;
    if L < 45.0 then
    begin
      K := Look * 3;
      F := EnsureRange((L - 10.0) / 35.0, 0.0, 1.0);
    end
    else
    begin
      K := Look * 3 + 1;
      F := EnsureRange((L - 45.0) / 40.0, 0.0, 1.0);
    end;
    FTintA[I] := cLookA[K] + (cLookA[K + 1] - cLookA[K]) * F;
    FTintB[I] := cLookB[K] + (cLookB[K + 1] - cLookB[K]) * F;
    FChroma[I] := EnsureRange(Min(L / 28.0, (100.0 - L) / 22.0), 0.0, 1.0) *
      cLookSat[Look] * 1.35 * AParams.Colour / 100.0;
    K := 0;
    while (K < 3) and (L > cAmpL[K + 1]) do
      K := K + 1;
    F := EnsureRange((L - cAmpL[K]) / (cAmpL[K + 1] - cAmpL[K]), 0.0, 1.0);
    FAmp[I] := (cAmpV[K] + (cAmpV[K + 1] - cAmpV[K]) * F) * AParams.Grain / 100.0 *
      AAtten / cTileScale;
    FMixK[I] := 0.28 * EnsureRange((L - 45.0) / 35.0, 0.0, 1.0);
  end;
end;

// Dla kazdej kolumny wyniku: miejsce w mapie i w kafelku ziarna
procedure TAutochrome.BuildColumns(ASeed: Cardinal);
var
  X, I, Shift: Integer;
  Pos: Double;
  F: Single;
begin
  SetLength(FMapCol, FOutW);
  SetLength(FMapFrac, FOutW);
  SetLength(FGrCol, FOutW);
  SetLength(FGr0, FOutW);
  SetLength(FGr1, FOutW);
  SetLength(FGr2, FOutW);
  SetLength(FGr3, FOutW);
  Shift := Integer(ASeed and cTileMask);
  FGrShiftY := Integer((ASeed shr 11) and cTileMask);
  for X := 0 to FOutW - 1 do
  begin
    Pos := EnsureRange((FOrgX + X + 0.5) * FScale / FCell - 0.5, 0.0, FMapW - 1.0);
    I := Min(Floor(Pos), Max(FMapW - 2, 0));
    FMapCol[X] := I;
    FMapFrac[X] := Pos - I;
    Pos := (FOrgX + X) * FGrStep + Shift;
    I := Floor(Pos);
    F := Pos - I;
    FGrCol[X] := I and cTileMask;
    FGr0[X] := ((-0.5 * F + 1.0) * F - 0.5) * F;
    FGr1[X] := (1.5 * F - 2.5) * F * F + 1.0;
    FGr2[X] := ((-1.5 * F + 2.0) * F + 0.5) * F;
    FGr3[X] := (0.5 * F - 0.5) * F * F;
  end;
end;

procedure TAutochrome.RenderRows(ALo, AHi: Integer);
var
  X, Y, K, I, C, Wide, First, Base, M0, M1, MStep, T0, T1, T2, T3: Integer;
  G0, G1, G2, G3, IL, Lvl: Integer;
  Row: PAutoRow;
  Raw, Soft, Lum, LineA, LineB, LineS, LineG, Grain: TArray<Single>;
  Sum, W, W0, W1, W2, W3, F, L, LL, A, B, Mix, MonoK, Mono: Single;
  FX, FY, FZ, XX, YY, ZZ, VR, VG, VB, Amp: Single;
  Pos: Double;
begin
  // 1. jasnosc zrodla z marginesem, rozmyta w poziomie
  Wide := FOutW + 2 * FRad;
  First := ALo - FRad;
  SetLength(Raw, Wide);
  SetLength(Soft, (AHi - ALo + 1 + 2 * FRad) * FOutW);
  for Y := First to AHi + FRad do
  begin
    Row := FSrc[EnsureRange(FOrgY + Y, 0, FSrcH - 1)];
    for X := 0 to Wide - 1 do
    begin
      I := EnsureRange(FOrgX + X - FRad, 0, FSrcW - 1);
      Raw[X] := FRoot[Round((FLinR[Row[I].R] + FLinG[Row[I].G] +
        FLinB[Row[I].B]) * cRootMax)];
    end;
    Base := (Y - First) * FOutW;
    for X := 0 to FOutW - 1 do
    begin
      Sum := 0;
      for K := 0 to 2 * FRad do
        Sum := Sum + FKernel[K] * Raw[X + K];
      Soft[Base + X] := Sum;
    end;
  end;

  SetLength(Lum, FOutW);
  SetLength(LineA, FMapW);
  SetLength(LineB, FMapW);
  SetLength(LineS, FMapW);
  SetLength(LineG, FMapW);
  SetLength(Grain, cTile * 4);
  MStep := Min(1, FMapW - 1);
  for Y := ALo to AHi do
  begin
    // 2. rozmycie w pionie
    for X := 0 to FOutW - 1 do
      Lum[X] := 0;
    for K := 0 to 2 * FRad do
    begin
      Base := (Y - ALo + K) * FOutW;
      W := FKernel[K];
      for X := 0 to FOutW - 1 do
        Lum[X] := Lum[X] + W * Soft[Base + X];
    end;

    // 3. wiersz map
    Pos := EnsureRange((FOrgY + Y + 0.5) * FScale / FCell - 0.5, 0.0, FMapH - 1.0);
    I := Floor(Pos);
    F := Pos - I;
    M0 := I * FMapW;
    M1 := Min(I + 1, FMapH - 1) * FMapW;
    for X := 0 to FMapW - 1 do
    begin
      LineA[X] := FA[M0 + X] + (FA[M1 + X] - FA[M0 + X]) * F;
      LineB[X] := FB[M0 + X] + (FB[M1 + X] - FB[M0 + X]) * F;
      LineS[X] := FSoft[M0 + X] + (FSoft[M1 + X] - FSoft[M0 + X]) * F;
      LineG[X] := FGlat[M0 + X] + (FGlat[M1 + X] - FGlat[M0 + X]) * F;
    end;

    // 4. wiersz ziarna
    Pos := (FOrgY + Y) * FGrStep + FGrShiftY;
    I := Floor(Pos);
    F := Pos - I;
    W0 := ((-0.5 * F + 1.0) * F - 0.5) * F;
    W1 := (1.5 * F - 2.5) * F * F + 1.0;
    W2 := ((-1.5 * F + 2.0) * F + 0.5) * F;
    W3 := (0.5 * F - 0.5) * F * F;
    T0 := ((I - 1) and cTileMask) * cTile * 4;
    T1 := (I and cTileMask) * cTile * 4;
    T2 := ((I + 1) and cTileMask) * cTile * 4;
    T3 := ((I + 2) and cTileMask) * cTile * 4;
    for X := 0 to cTile * 4 - 1 do
      Grain[X] := FTile[T0 + X] * W0 + FTile[T1 + X] * W1 +
        FTile[T2 + X] * W2 + FTile[T3 + X] * W3;

    // 5. piksele
    Row := FDst[Y];
    for X := 0 to FOutW - 1 do
    begin
      I := FMapCol[X];
      F := FMapFrac[X];
      K := I + MStep;
      L := 0.75 * (1.16 * Lum[X] - 0.16) + 0.25 * (LineS[I] + (LineS[K] - LineS[I]) * F);
      LL := FTone[EnsureRange(Round(L * cToneMax), 0, cToneMax)];
      IL := Round(LL * 10.0);
      W := FChroma[IL];
      A := (LineA[I] + (LineA[K] - LineA[I]) * F) * W + FTintA[IL];
      B := (LineB[I] + (LineB[K] - LineB[I]) * F) * W + FTintB[IL];

      FY := (LL + 16.0) / 116.0;
      FX := FY + A / 500.0;
      FZ := FY - B / 200.0;
      XX := 0.95047 * LabInv(FX);
      YY := LabInv(FY);
      ZZ := 1.08883 * LabInv(FZ);
      VR := 3.2404542 * XX - 1.5371385 * YY - 0.4985314 * ZZ;
      VG := -0.9692660 * XX + 1.8760108 * YY + 0.0415560 * ZZ;
      VB := 0.0556434 * XX - 0.2040259 * YY + 1.0572252 * ZZ;

      Amp := FAmp[IL];
      Mix := 0.30 + FMixK[IL] * (LineG[I] + (LineG[K] - LineG[I]) * F);
      MonoK := Sqrt(1.0 - Mix * Mix);
      W0 := FGr0[X];
      W1 := FGr1[X];
      W2 := FGr2[X];
      W3 := FGr3[X];
      G1 := FGrCol[X];
      G0 := ((G1 - 1) and cTileMask) * 4;
      G2 := ((G1 + 1) and cTileMask) * 4;
      G3 := ((G1 + 2) and cTileMask) * 4;
      G1 := G1 * 4;
      Mono := (Grain[G0] * W0 + Grain[G1] * W1 + Grain[G2] * W2 +
        Grain[G3] * W3) * MonoK;
      Mix := Mix * Amp;
      Mono := Mono * Amp;

      for C := 1 to 3 do
      begin
        Sum := Mono + (Grain[G0 + C] * W0 + Grain[G1 + C] * W1 +
          Grain[G2 + C] * W2 + Grain[G3 + C] * W3) * Mix;
        if C = 1 then
          Sum := Sum + FEnc[EnsureRange(Round(VR * cRootMax), 0, cRootMax)]
        else if C = 2 then
          Sum := Sum + FEnc[EnsureRange(Round(VG * cRootMax), 0, cRootMax)]
        else
          Sum := Sum + FEnc[EnsureRange(Round(VB * cRootMax), 0, cRootMax)];
        Lvl := EnsureRange(Round(Sum), 0, 255);
        if C = 1 then
          Row[X].R := Lvl
        else if C = 2 then
          Row[X].G := Lvl
        else
          Row[X].B := Lvl;
      end;
    end;
  end;
end;

procedure TAutochrome.Render(Src, Dst: TBitmap; X0, Y0: Integer;
  const AParams: TAutochromeParams);
var
  Y, OutH: Integer;
  Size, Atten: Double;
begin
  FSrcW := Src.Width;
  FSrcH := Src.Height;
  FOutW := Dst.Width;
  OutH := Dst.Height;
  if (FImgW = 0) or (FSrcW = 0) or (FSrcH = 0) or (FOutW = 0) or (OutH = 0) then Exit;
  BuildTile;
  FOrgX := X0;
  FOrgY := Y0;
  FScale := FImgW / FSrcW;
  SetKernel(FDiag / 2300.0 / FScale);

  // Drobina mniejsza od piksela (pomniejszony podglad, male ziarno): piksel
  // obejmuje kilka drobin i ziarno slabnie jak przy zmniejszaniu zdjecia.
  Size := Max(1.0, FDiag / cGrainDiag) * EnsureRange(AParams.GrainSize, 50, 200) /
    100.0 / FScale;
  FGrStep := 2.0 / Size;
  Atten := Min(1.0, Size);

  BuildLook(AParams, Atten);
  BuildColumns(AParams.Seed);
  SetLength(FSrc, FSrcH);
  for Y := 0 to FSrcH - 1 do
    FSrc[Y] := Src.ScanLine[Y];
  SetLength(FDst, OutH);
  for Y := 0 to OutH - 1 do
    FDst[Y] := Dst.ScanLine[Y];
  ParFor(OutH, 32, RenderRows);
end;

procedure TAutochrome.Apply(Bmp: TBitmap; const AParams: TAutochromeParams);
var
  Source: TBitmap;
  Y: Integer;
begin
  Source := TBitmap.Create;
  try
    Source.PixelFormat := pf24bit;
    Source.SetSize(Bmp.Width, Bmp.Height);
    for Y := 0 to Bmp.Height - 1 do
      Move(Bmp.ScanLine[Y]^, Source.ScanLine[Y]^, Bmp.Width * SizeOf(TAutoBgr));
    Render(Source, Bmp, 0, 0, AParams);
  finally
    Source.Free;
  end;
end;

function NewAutochromeSeed: Cardinal;
begin
  Result := Cardinal(TThread.GetTickCount) xor Cardinal(Random(MaxInt));
  if Result = 0 then
    Result := 1;
end;

procedure DoAutochrome(Bitmap: TBitmap; Look, Colour, GrainSize, Grain: Integer;
  Seed: Cardinal = 0);
var
  Engine: TAutochrome;
  Params: TAutochromeParams;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Params.Look := Look;
  Params.Colour := Colour;
  Params.GrainSize := GrainSize;
  Params.Grain := Grain;
  Params.Seed := Seed;
  if Seed = 0 then
    Params.Seed := NewAutochromeSeed;
  Engine := TAutochrome.Create;
  try
    Engine.Analyse(Bitmap);
    Engine.Apply(Bitmap, Params);
  finally
    Engine.Free;
  end;
end;

end.
