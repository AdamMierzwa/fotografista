unit uShadowPaint;

// Retusz > Usuwanie cienia, sposob "Zamalowanie" (2026-12-27): cien na kartce
// albo stronie ksiazki. Papier jest wszedzie taki sam, wiec cien widac wprost
// z jego jasnosci miedzy literami. Brzegu cienia nie trzeba szukac: miekkie
// i szerokie cienie licza sie tak samo jak ostre.
//   1. caly obraz zmniejszony do 800 px, jasnosc w logarytmie, osobno R, G, B
//   2. litery i kreski znikaja (percentyl 85, potem 15, okno 9 x 9)
//   3. papier = duze plamy bez naglych skokow, ktorych barwa da sie wyjasnic
//      przyciemnieniem jasnego papieru; zdjecia i kolorowe tla odpadaja
//   4. pod zdjeciami i literami jasnosc papieru dopelniona z otoczenia
//   5. cien = papier w swietle - papier w tym miejscu
//   6. zamalowane miejsce rozjasnione o cien; poza zamalowaniem poprawka
//      wygasa na szerokosci brzegu, i tylko na papierze
// Piksele pochodza tylko z samego cienia, nic nie jest kopiowane.
// Modul nie zna okien. Prepare niczego w obrazie nie zmienia i pamieta wycinek,
// dlatego Apply mozna wolac wiele razy z inna sila.
// Sila dziala na logarytm: 50 = polowa rozjasnienia, 150 = poltora raza tyle.
// Sposob "Probki" liczy TShadowRemover (uShadowRemoval).
// Proby: tools\tmp\cienie (papier3.py, ks6.py).

interface

uses
  System.SysUtils, System.Types, System.Math, System.Threading, Vcl.Graphics,
  uShadowRemoval;

type
  TShadowPainter = class(TShadowRemover)
  private
    FCancel: TShadowCancel;
    FImgW, FImgH: Integer;             // caly obraz
    FLeft, FTop, FCW, FCH: Integer;    // wycinek do poprawienia
    FBase: TArray<TShadowBgr>;         // wycinek sprzed zmiany
    FW, FH: Integer;                   // caly obraz zmniejszony
    FLin: TArray<Double>;              // bajt sRGB -> liniowo
    FGamma: TBytes;                    // liniowo -> bajt sRGB
    FM: TBytes;                        // zamalowanie zmniejszone
    FLog: TArray<Single>;              // R, G, B, logarytm, bez liter
    FBin, FBinOut: TArray<Integer>;
    FRank: Integer;                    // ktory z 81 punktow okna
    FBar: TBytes;                      // 1 = nagly skok jasnosci albo barwy
    FPap: TBytes;                      // 1 = papier
    FHi, FLo, FHi2, FLo2: TArray<Single>;
    FBlur, FBlurT: TArray<Single>;
    FBlurCh, FKernR: Integer;
    FKern: TArray<Double>;
    FLev: TArray<Double>;              // wynik PartLevel
    FLight: TArray<Double>;            // papier w swietle
    FShade: TArray<Single>;            // cien, logarytm, R, G, B
    FNearPap: TArray<Single>;          // 1 = papier z literami, 0 = co innego
    FMap: TArray<Single>;              // R, G, B cienia i udzial poprawki
    // zapis wyniku
    FStrip, FStripY: Integer;
    FOut: TArray<TShadowBgr>;
    FStrength: Double;
    function IsCancelled: Boolean;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TShadowRangeProc);
    procedure BuildTables;
    procedure Distance(const AMask: TBytes; AValue: Integer;
      out D: TArray<Single>);
    procedure LabelParts(const AMask: TBytes; AValue: Integer;
      out Lab: TArray<Integer>; out Count: Integer);
    procedure Smooth(const A: TArray<Single>; ACh: Integer; ASigma: Double);
    procedure FillGaps(const A: TArray<Single>; const AOk: TBytes;
      AW, AH: Integer; out Res: TArray<Single>);
    procedure PartLevel(const AList: TArray<Integer>; AFirst, ACount: Integer;
      ATop: Boolean);
    function IsShade(DR, DG, DB: Double): Boolean;
    function FindPaper: Boolean;
    procedure MeasureShade;
    // czesci rownolegle
    procedure RankRows(ALo, AHi: Integer);
    procedure JumpRows(ALo, AHi: Integer);
    procedure SpreadRows(ALo, AHi: Integer);
    procedure SpreadCols(ALo, AHi: Integer);
    procedure SmoothRows(ALo, AHi: Integer);
    procedure SmoothCols(ALo, AHi: Integer);
    procedure OutRows(ALo, AHi: Integer);
  public
    // AMask: 0 = swiatlo, wielkosci MaskRect; AHalf: szerokosc brzegu z suwaka
    // w pikselach obrazu
    function Prepare(Bmp: TBitmap; const AMask: TBytes; const MaskRect: TRect;
      AHalf: Double; const ACancel: TShadowCancel): TShadowResult; override;
    // to samo zamalowanie i zdjecie, inna szerokosc brzegu
    function Recompute(AHalf: Double;
      const ACancel: TShadowCancel): TShadowResult; override;
    // AStrength 0..150, 100 = tyle, ile wyszlo z pomiaru; ProtMask <> 0
    // i AlphaMask = 0: piksel jak przed zmiana
    procedure Apply(Bmp: TBitmap; AStrength: Integer;
      ProtMask, AlphaMask: TBitmap); override;
  end;

implementation

{$R-}{$Q-}
{$O+}  // takze w kompilacji Debug: same petle po pikselach

const
  cSide = 800;            // dluzszy bok zmniejszonego obrazu
  cBins = 2048;           // przedzialy logarytmu od -6,22 do 0,03
  cJump = 0.05;           // wiekszy skok na piksel: juz nie ten sam papier
  cMinPart = 60;          // mniejsze plamy sie nie licza
  cSpread = 12;           // tyle w bok siega ostry brzeg cienia
  cMaxShade = 3.5;        // najwieksze rozjasnienie (logarytm)
  cMaxEdge = 0.17;        // najwieksza szerokosc brzegu, ulamek boku obrazu
  cGammaMax = 65535;

type
  PShadowRow = ^TShadowRow;
  TShadowRow = array[0..MaxInt div 3 - 1] of TShadowBgr;
  PShadowMask = ^TShadowMask;
  TShadowMask = array[0..MaxInt div 2] of Byte;

{ TShadowPainter }

function TShadowPainter.IsCancelled: Boolean;
begin
  Result := Assigned(FCancel) and FCancel();
end;

procedure TShadowPainter.ParFor(ACount, AChunk: Integer;
  const ABody: TShadowRangeProc);
var
  Body: TShadowRangeProc;
  Total, Chunk, Chunks: Integer;
begin
  if ACount <= 0 then Exit;
  Body := ABody;
  Total := ACount;
  Chunk := AChunk;
  Chunks := (Total + Chunk - 1) div Chunk;
  if Chunks = 1 then
    Body(0, Total - 1)
  else
    TParallel.For(0, Chunks - 1,
      procedure(C: Integer)
      begin
        Body(C * Chunk, Min(Total, (C + 1) * Chunk) - 1);
      end);
end;

procedure TShadowPainter.BuildTables;
var
  I: Integer;
  V: Double;
begin
  if Length(FLin) = 256 then Exit;
  SetLength(FLin, 256);
  for I := 0 to 255 do
  begin
    V := I / 255.0;
    if V <= 0.04045 then
      FLin[I] := V / 12.92
    else
      FLin[I] := Power((V + 0.055) / 1.055, 2.4);
  end;
  SetLength(FGamma, cGammaMax + 1);
  for I := 0 to cGammaMax do
  begin
    V := I / cGammaMax;
    if V <= 0.0031308 then
      V := V * 12.92
    else
      V := 1.055 * Power(V, 1 / 2.4) - 0.055;
    FGamma[I] := EnsureRange(Round(V * 255), 0, 255);
  end;
end;

// Odleglosc euklidesowa od najblizszego piksela rownego AValue.
procedure TShadowPainter.Distance(const AMask: TBytes; AValue: Integer;
  out D: TArray<Single>);
var
  Res, F, Z: TArray<Single>;
  V: TArray<Integer>;
  X, Y, K, Q, Run: Integer;
  S: Double;
begin
  SetLength(Res, FW * FH);
  for Y := 0 to FH - 1 do
  begin
    Run := 1000000;
    for X := 0 to FW - 1 do
    begin
      if AMask[Y * FW + X] = AValue then Run := 0
      else if Run < 1000000 then Run := Run + 1;
      Res[Y * FW + X] := Run;
    end;
    Run := 1000000;
    for X := FW - 1 downto 0 do
    begin
      if AMask[Y * FW + X] = AValue then Run := 0
      else if Run < 1000000 then Run := Run + 1;
      if Run < Res[Y * FW + X] then Res[Y * FW + X] := Run;
    end;
  end;
  SetLength(F, FH);
  SetLength(V, FH + 1);
  SetLength(Z, FH + 2);
  for X := 0 to FW - 1 do
  begin
    K := -1;
    for Q := 0 to FH - 1 do
    begin
      F[Q] := Res[Q * FW + X];
      if F[Q] >= 1000000 then Continue;
      S := -1.0E9;
      while K >= 0 do
      begin
        S := (Sqr(1.0 * F[Q]) + Sqr(1.0 * Q) - Sqr(1.0 * F[V[K]]) -
          Sqr(1.0 * V[K])) / (2.0 * (Q - V[K]));
        if S > Z[K] then Break;
        K := K - 1;
        S := -1.0E9;
      end;
      K := K + 1;
      V[K] := Q;
      Z[K] := S;
    end;
    if K < 0 then Continue;
    Run := K;
    K := 0;
    for Q := 0 to FH - 1 do
    begin
      while K < Run do
      begin
        if Z[K + 1] > Q then Break;
        K := K + 1;
      end;
      Res[Q * FW + X] := Sqrt(Sqr(1.0 * F[V[K]]) + Sqr(1.0 * (Q - V[K])));
    end;
  end;
  D := Res;
end;

// Spojne plamy pikseli rownych AValue, numery od 1.
procedure TShadowPainter.LabelParts(const AMask: TBytes; AValue: Integer;
  out Lab: TArray<Integer>;
  out Count: Integer);
var
  Res, Stack: TArray<Integer>;
  I, J, N, Num, Top, X, Y: Integer;
begin
  N := FW * FH;
  SetLength(Res, N);
  SetLength(Stack, N);
  Num := 0;
  for I := 0 to N - 1 do
  begin
    if (Res[I] <> 0) or (AMask[I] <> AValue) then Continue;
    Num := Num + 1;
    Res[I] := Num;
    Stack[0] := I;
    Top := 1;
    while Top > 0 do
    begin
      Top := Top - 1;
      J := Stack[Top];
      X := J mod FW;
      Y := J div FW;
      if X > 0 then
        if (Res[J - 1] = 0) and (AMask[J - 1] = AValue) then
        begin
          Res[J - 1] := Num; Stack[Top] := J - 1; Top := Top + 1;
        end;
      if X < FW - 1 then
        if (Res[J + 1] = 0) and (AMask[J + 1] = AValue) then
        begin
          Res[J + 1] := Num; Stack[Top] := J + 1; Top := Top + 1;
        end;
      if Y > 0 then
        if (Res[J - FW] = 0) and (AMask[J - FW] = AValue) then
        begin
          Res[J - FW] := Num; Stack[Top] := J - FW; Top := Top + 1;
        end;
      if Y < FH - 1 then
        if (Res[J + FW] = 0) and (AMask[J + FW] = AValue) then
        begin
          Res[J + FW] := Num; Stack[Top] := J + FW; Top := Top + 1;
        end;
    end;
  end;
  Lab := Res;
  Count := Num;
end;

procedure TShadowPainter.SmoothRows(ALo, AHi: Integer);
var
  X, Y, C, K: Integer;
  S: Double;
begin
  for Y := ALo to AHi do
    for X := 0 to FW - 1 do
      for C := 0 to FBlurCh - 1 do
      begin
        S := FKern[0] * FBlur[(Y * FW + X) * FBlurCh + C];
        for K := 1 to FKernR do
          S := S + FKern[K] * (FBlur[(Y * FW + Max(0, X - K)) * FBlurCh + C] +
            FBlur[(Y * FW + Min(FW - 1, X + K)) * FBlurCh + C]);
        FBlurT[(Y * FW + X) * FBlurCh + C] := S;
      end;
end;

procedure TShadowPainter.SmoothCols(ALo, AHi: Integer);
var
  X, Y, K, Q: Integer;
  S: Double;
begin
  Q := FW * FBlurCh;
  for Y := ALo to AHi do
    for X := 0 to Q - 1 do
    begin
      S := FKern[0] * FBlurT[Y * Q + X];
      for K := 1 to FKernR do
        S := S + FKern[K] * (FBlurT[Max(0, Y - K) * Q + X] +
          FBlurT[Min(FH - 1, Y + K) * Q + X]);
      FBlur[Y * Q + X] := S;
    end;
end;

// Rozmycie Gaussa w miejscu.
procedure TShadowPainter.Smooth(const A: TArray<Single>; ACh: Integer;
  ASigma: Double);
var
  K: Integer;
  S: Double;
begin
  FBlur := A;
  FBlurCh := ACh;
  FKernR := Trunc(ASigma * 4 + 0.5);
  SetLength(FKern, FKernR + 1);
  S := 0;
  for K := 0 to FKernR do
  begin
    FKern[K] := Exp(-K * K / (2 * ASigma * ASigma));
    S := S + FKern[K];
    if K > 0 then S := S + FKern[K];
  end;
  for K := 0 to FKernR do
    FKern[K] := FKern[K] / S;
  FBlurT := nil;
  SetLength(FBlurT, FW * FH * ACh);
  ParFor(FH, 8, SmoothRows);
  ParFor(FH, 8, SmoothCols);
  FBlurT := nil;
  FBlur := nil;
end;

// Ktorys z kolei punkt okna 9 x 9, od najciemniejszego. Histogram przesuwa sie
// razem z oknem.
procedure TShadowPainter.RankRows(ALo, AHi: Integer);
var
  X, Y, C, DX, DY, K, Below, Row: Integer;
  Hist: array[0..2047] of Integer;
begin
  for Y := ALo to AHi do
    for C := 0 to 2 do
    begin
      for K := 0 to cBins - 1 do
        Hist[K] := 0;
      for DY := -4 to 4 do
      begin
        Row := EnsureRange(Y + DY, 0, FH - 1) * FW;
        for DX := -4 to 4 do
        begin
          K := FBin[(Row + EnsureRange(DX, 0, FW - 1)) * 3 + C];
          Hist[K] := Hist[K] + 1;
        end;
      end;
      K := 0;
      Below := 0;      // punkty ponizej przedzialu K
      for X := 0 to FW - 1 do
      begin
        if X > 0 then
          for DY := -4 to 4 do
          begin
            Row := EnsureRange(Y + DY, 0, FH - 1) * FW;
            DX := FBin[(Row + EnsureRange(X - 5, 0, FW - 1)) * 3 + C];
            Hist[DX] := Hist[DX] - 1;
            if DX < K then Below := Below - 1;
            DX := FBin[(Row + EnsureRange(X + 4, 0, FW - 1)) * 3 + C];
            Hist[DX] := Hist[DX] + 1;
            if DX < K then Below := Below + 1;
          end;
        while Below > FRank do
        begin
          K := K - 1;
          Below := Below - Hist[K];
        end;
        while Below + Hist[K] <= FRank do
        begin
          Below := Below + Hist[K];
          K := K + 1;
        end;
        FBinOut[(Y * FW + X) * 3 + C] := K;
      end;
    end;
end;

// Nagly skok = krawedz druku, zdjecia albo kartki. Cien zmienia jasnosc
// lagodnie, a barwe slabiej niz jasnosc.
procedure TShadowPainter.JumpRows(ALo, AHi: Integer);
var
  X, Y, C, A, B, D, L, R: Integer;
  Top, Lum, Hue: Double;
  GX, GY: array[0..2] of Double;
begin
  for Y := ALo to AHi do
  begin
    A := Max(0, Y - 1) * FW;
    B := Y * FW;
    D := Min(FH - 1, Y + 1) * FW;
    for X := 0 to FW - 1 do
    begin
      L := Max(0, X - 1);
      R := Min(FW - 1, X + 1);
      Top := 0;
      for C := 0 to 2 do
      begin
        GX[C] := (FLog[(A + R) * 3 + C] - FLog[(A + L) * 3 + C] +
          2 * (FLog[(B + R) * 3 + C] - FLog[(B + L) * 3 + C]) +
          FLog[(D + R) * 3 + C] - FLog[(D + L) * 3 + C]) / 8;
        GY[C] := (FLog[(D + L) * 3 + C] - FLog[(A + L) * 3 + C] +
          2 * (FLog[(D + X) * 3 + C] - FLog[(A + X) * 3 + C]) +
          FLog[(D + R) * 3 + C] - FLog[(A + R) * 3 + C]) / 8;
        Top := Max(Top, Sqrt(Sqr(GX[C]) + Sqr(GY[C])));
      end;
      Lum := Sqrt(Sqr(GX[0] + GX[1] + GX[2]) + Sqr(GY[0] + GY[1] + GY[2])) / 3;
      Hue := Max(Sqrt(Sqr(GX[0] - GX[2]) + Sqr(GY[0] - GY[2])),
        1.4 * Sqrt(Sqr(GX[1] - (GX[0] + GX[2]) / 2) +
          Sqr(GY[1] - (GY[0] + GY[2]) / 2)));
      FBar[B + X] := Ord((Top >= cJump) or ((Hue > 0.012) and (Hue > 0.75 * Lum)));
    end;
  end;
end;

// Najjasniejszy i najciemniejszy papier w poblizu.
procedure TShadowPainter.SpreadRows(ALo, AHi: Integer);
var
  X, Y, K: Integer;
  H, L: Double;
begin
  for Y := ALo to AHi do
    for X := 0 to FW - 1 do
    begin
      H := -99;
      L := 99;
      for K := Max(0, X - cSpread) to Min(FW - 1, X + cSpread) do
      begin
        H := Max(H, FHi[Y * FW + K]);
        L := Min(L, FLo[Y * FW + K]);
      end;
      FHi2[Y * FW + X] := H;
      FLo2[Y * FW + X] := L;
    end;
end;

procedure TShadowPainter.SpreadCols(ALo, AHi: Integer);
var
  X, Y, K: Integer;
  H, L: Double;
begin
  for Y := ALo to AHi do
    for X := 0 to FW - 1 do
    begin
      H := -99;
      L := 99;
      for K := Max(0, Y - cSpread) to Min(FH - 1, Y + cSpread) do
      begin
        H := Max(H, FHi2[K * FW + X]);
        L := Min(L, FLo2[K * FW + X]);
      end;
      FHi[Y * FW + X] := H;
      FLo[Y * FW + X] := L;
    end;
end;

// Srodkowa jasnosc plamy (R, G, B); ATop: tylko z jej jasniejszych 15 procent.
procedure TShadowPainter.PartLevel(const AList: TArray<Integer>;
  AFirst, ACount: Integer; ATop: Boolean);
var
  I, J, C, K, N, Sum, Limit: Integer;
  Hist: array[0..8191] of Integer;

  function BinOf(V: Double): Integer;
  begin
    Result := EnsureRange(Trunc((V + 6.22) * cBins / 6.25), 0, cBins - 1);
  end;

begin
  for K := 0 to 4 * cBins - 1 do
    Hist[K] := 0;
  Limit := 0;
  if ATop then
  begin
    for I := AFirst to AFirst + ACount - 1 do
    begin
      J := AList[I] * 3;
      K := 3 * cBins + BinOf((FLog[J] + FLog[J + 1] + FLog[J + 2]) / 3);
      Hist[K] := Hist[K] + 1;
    end;
    Sum := 0;
    while Sum + Hist[3 * cBins + Limit] <= Trunc(ACount * 0.85) do
    begin
      Sum := Sum + Hist[3 * cBins + Limit];
      Limit := Limit + 1;
    end;
  end;
  N := 0;
  for I := AFirst to AFirst + ACount - 1 do
  begin
    J := AList[I] * 3;
    if ATop then
      if BinOf((FLog[J] + FLog[J + 1] + FLog[J + 2]) / 3) < Limit then Continue;
    N := N + 1;
    for C := 0 to 2 do
    begin
      K := C * cBins + BinOf(FLog[J + C]);
      Hist[K] := Hist[K] + 1;
    end;
  end;
  for C := 0 to 2 do
  begin
    Sum := 0;
    K := 0;
    while Sum + Hist[C * cBins + K] <= (N - 1) div 2 do
    begin
      Sum := Sum + Hist[C * cBins + K];
      K := K + 1;
    end;
    FLev[C] := (K + 0.5) * 6.25 / cBins - 6.22;
  end;
end;

// Czy to przyciemnienie moze byc cieniem: zaden kolor nie jasniejszy niz
// w swietle, barwa cienia moze byc cieplejsza albo chlodniejsza, ale nie
// dowolna (to juz kolor druku).
function TShadowPainter.IsShade(DR, DG, DB: Double): Boolean;
var
  Top: Double;
begin
  Top := Max(DR, Max(DG, DB));
  Result := (Min(DR, Min(DG, DB)) > -0.06) and (Top < 3.2) and
    (DB > 0.5 * DR - 0.03) and (DB < 2.4 * DR + 0.08) and
    (Abs(DG - (DR + DB) / 2) < 0.12 + 0.12 * Top);
end;

// FLog -> FPap i FLight.
function TShadowPainter.FindPaper: Boolean;
var
  Lab, First, List, Fill: TArray<Integer>;
  Med: TArray<Double>;
  Paint: TArray<Integer>;
  Good: TBytes;
  I, C, P, N, Count, Main: Integer;
  W, Best, V, H, L: Double;
  Base: array[0..2] of Double;
begin
  Result := False;
  N := FW * FH;
  SetLength(FBar, N);
  ParFor(FH, 8, JumpRows);
  LabelParts(FBar, 0, Lab, Count);
  // piksele uporzadkowane plamami
  SetLength(First, Count + 2);
  SetLength(Paint, Count + 1);
  for I := 0 to N - 1 do
  begin
    First[Lab[I]] := First[Lab[I]] + 1;
    if FM[I] <> 0 then Paint[Lab[I]] := Paint[Lab[I]] + 1;
  end;
  P := 0;
  for I := 0 to Count + 1 do
  begin
    C := First[I];
    First[I] := P;
    P := P + C;
  end;
  SetLength(List, N);
  SetLength(Fill, Count + 2);
  for I := 0 to Count + 1 do
    Fill[I] := First[I];
  for I := 0 to N - 1 do
  begin
    P := Lab[I];
    List[Fill[P]] := I;
    Fill[P] := Fill[P] + 1;
  end;
  // glowna plama: najwiecej zamalowania, z przewaga jasnej
  SetLength(Med, (Count + 1) * 3);
  Main := 0;
  Best := 0;
  for P := 1 to Count do
  begin
    if First[P + 1] - First[P] < cMinPart then Continue;
    PartLevel(List, First[P], First[P + 1] - First[P], False);
    for C := 0 to 2 do
      Med[P * 3 + C] := FLev[C];
    W := Paint[P] * Exp((FLev[0] + FLev[1] + FLev[2]) / 9);
    if W > Best then
    begin
      Best := W;
      Main := P;
    end;
  end;
  if Main = 0 then Exit;
  PartLevel(List, First[Main], First[Main + 1] - First[Main], True);
  for C := 0 to 2 do
  begin
    FLight[C] := FLev[C];
    Base[C] := Med[Main * 3 + C];
  end;
  // papier w swietle bywa osobna plama: duza, jasniejsza, a zamalowany papier
  // wyglada jak jej cien
  Best := FLight[0] + FLight[1] + FLight[2] + 0.3;
  for P := 1 to Count do
  begin
    if P = Main then Continue;
    if (First[P + 1] - First[P] < cMinPart) or
       (First[P + 1] - First[P] < 0.15 * (First[Main + 1] - First[Main])) then
      Continue;
    PartLevel(List, First[P], First[P + 1] - First[P], True);
    W := FLev[0] + FLev[1] + FLev[2];
    if (W > Best) and IsShade(FLev[0] - Base[0], FLev[1] - Base[1],
      FLev[2] - Base[2]) then
    begin
      Best := W;
      for C := 0 to 2 do
        FLight[C] := FLev[C];
    end;
  end;
  SetLength(Good, Count + 1);
  for P := 1 to Count do
    if P = Main then
      Good[P] := 1
    else if First[P + 1] - First[P] >= cMinPart then
      Good[P] := Ord(IsShade(FLight[0] - Med[P * 3], FLight[1] - Med[P * 3 + 1],
        FLight[2] - Med[P * 3 + 2]));
  SetLength(FPap, N);
  SetLength(FHi, N);
  SetLength(FLo, N);
  SetLength(FHi2, N);
  SetLength(FLo2, N);
  for I := 0 to N - 1 do
  begin
    FPap[I] := Good[Lab[I]];
    FHi[I] := -99;
    FLo[I] := 99;
    if FPap[I] = 0 then Continue;
    V := (FLog[I * 3] + FLog[I * 3 + 1] + FLog[I * 3 + 2]) / 3;
    FHi[I] := V;
    FLo[I] := V;
  end;
  // ostry brzeg cienia tez jest skokiem: to papier, gdy jego jasnosc lezy
  // miedzy jasnym a ciemnym papierem w poblizu
  ParFor(FH, 8, SpreadRows);
  ParFor(FH, 8, SpreadCols);
  for I := 0 to N - 1 do
  begin
    if FPap[I] <> 0 then Continue;
    H := FHi[I];
    L := FLo[I];
    if H - L <= 0.25 then Continue;
    V := (FLog[I * 3] + FLog[I * 3 + 1] + FLog[I * 3 + 2]) / 3;
    if (V < H + 0.02) and (V > L - 0.02) and IsShade(FLight[0] - FLog[I * 3],
      FLight[1] - FLog[I * 3 + 1], FLight[2] - FLog[I * 3 + 2]) then
      FPap[I] := 1;
  end;
  FHi := nil; FLo := nil; FHi2 := nil; FLo2 := nil;
  FBar := nil;
  Result := True;
end;

// Miejsca bez papieru dopelnione z otoczenia: coraz mniejsze obrazy, w kazdym
// srednia tylko ze znanych pikseli.
procedure TShadowPainter.FillGaps(const A: TArray<Single>; const AOk: TBytes;
  AW, AH: Integer; out Res: TArray<Single>);
var
  Half, HalfFull, R: TArray<Single>;
  Ok2: TBytes;
  Cnt: TArray<Integer>;
  W2, H2, I, J, C, X, Y, X0, X1, Y0, Y1, Known: Integer;
  PX, PY: Double;
begin
  SetLength(R, AW * AH * 3);
  Known := 0;
  for I := 0 to AW * AH - 1 do
    Known := Known + AOk[I];
  if (Known = 0) or (Known = AW * AH) or (AW * AH = 1) then
  begin
    for I := 0 to AW * AH * 3 - 1 do
      R[I] := A[I];
    Res := R;
    Exit;
  end;
  W2 := (AW + 1) div 2;
  H2 := (AH + 1) div 2;
  SetLength(Half, W2 * H2 * 3);
  SetLength(Cnt, W2 * H2);
  SetLength(Ok2, W2 * H2);
  for Y := 0 to AH - 1 do
    for X := 0 to AW - 1 do
    begin
      I := Y * AW + X;
      if AOk[I] = 0 then Continue;
      J := (Y div 2) * W2 + X div 2;
      Cnt[J] := Cnt[J] + 1;
      for C := 0 to 2 do
        Half[J * 3 + C] := Half[J * 3 + C] + A[I * 3 + C];
    end;
  for J := 0 to W2 * H2 - 1 do
    if Cnt[J] > 0 then
    begin
      Ok2[J] := 1;
      for C := 0 to 2 do
        Half[J * 3 + C] := Half[J * 3 + C] / Cnt[J];
    end;
  FillGaps(Half, Ok2, W2, H2, HalfFull);
  for Y := 0 to AH - 1 do
  begin
    PY := Max(0.0, (Y + 0.5) / 2 - 0.5);
    Y0 := Min(H2 - 1, Trunc(PY));
    Y1 := Min(H2 - 1, Y0 + 1);
    PY := PY - Y0;
    for X := 0 to AW - 1 do
    begin
      I := (Y * AW + X) * 3;
      if AOk[Y * AW + X] <> 0 then
      begin
        for C := 0 to 2 do
          R[I + C] := A[I + C];
        Continue;
      end;
      PX := Max(0.0, (X + 0.5) / 2 - 0.5);
      X0 := Min(W2 - 1, Trunc(PX));
      X1 := Min(W2 - 1, X0 + 1);
      PX := PX - X0;
      for C := 0 to 2 do
        R[I + C] := (HalfFull[(Y0 * W2 + X0) * 3 + C] * (1 - PX) +
          HalfFull[(Y0 * W2 + X1) * 3 + C] * PX) * (1 - PY) +
          (HalfFull[(Y1 * W2 + X0) * 3 + C] * (1 - PX) +
          HalfFull[(Y1 * W2 + X1) * 3 + C] * PX) * PY;
    end;
  end;
  Res := R;
end;

// FPap i FLight -> FShade i FNearPap.
procedure TShadowPainter.MeasureShade;
var
  Ok, Wide: TBytes;
  D: TArray<Single>;
  I, C, X, Y, DX, DY, N, Sum: Integer;
begin
  N := FW * FH;
  SetLength(Ok, N);
  SetLength(Wide, N);
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      I := Y * FW + X;
      if FPap[I] = 0 then Continue;
      Sum := 0;
      for DY := -1 to 1 do
        for DX := -1 to 1 do
          Sum := Sum + FPap[EnsureRange(Y + DY, 0, FH - 1) * FW +
            EnsureRange(X + DX, 0, FW - 1)];
      Ok[I] := Ord(Sum >= 6);
    end;
  FillGaps(FLog, Ok, FW, FH, FShade);
  Smooth(FShade, 3, 1.0);
  for I := 0 to N - 1 do
    for C := 0 to 2 do
      FShade[I * 3 + C] := Min(cMaxShade, Max(0.0, FLight[C] - FShade[I * 3 + C]));
  // papier razem z literami: domkniecie o 3 piksele
  Distance(Ok, 1, D);
  for I := 0 to N - 1 do
    Wide[I] := Ord(D[I] <= 3);
  Distance(Wide, 0, D);
  FNearPap := nil;
  SetLength(FNearPap, N);
  for I := 0 to N - 1 do
    FNearPap[I] := Ord(D[I] > 3);
  Smooth(FNearPap, 1, 1.5);
end;

function TShadowPainter.Recompute(AHalf: Double;
  const ACancel: TShadowCancel): TShadowResult;
var
  D, F: TArray<Single>;
  I, C: Integer;
  Edge, V: Double;
begin
  FCancel := ACancel;
  if FShade = nil then Exit(srTooLittleLight);
  if IsCancelled then Exit(srCancelled);
  Edge := Max(1.0, Min(1.6 * AHalf / Max(FImgW, FImgH), cMaxEdge) * Max(FW, FH));
  Distance(FM, 1, D);
  SetLength(F, FW * FH);
  for I := 0 to FW * FH - 1 do
    if FM[I] <> 0 then
      F[I] := 1
    else
    begin
      V := Max(0.0, 1 - D[I] / Edge);
      F[I] := V * V * (3 - 2 * V) * FNearPap[I];
    end;
  Smooth(F, 1, 0.8);
  SetLength(FMap, FW * FH * 4);
  for I := 0 to FW * FH - 1 do
  begin
    for C := 0 to 2 do
      FMap[I * 4 + C] := FShade[I * 3 + C];
    FMap[I * 4 + 3] := F[I];
  end;
  Result := srOk;
end;

function TShadowPainter.Prepare(Bmp: TBitmap; const AMask: TBytes;
  const MaskRect: TRect; AHalf: Double;
  const ACancel: TShadowCancel): TShadowResult;
var
  X, Y, X0, X1, Y0, Y1, MW, Margin, I, K, SY, N, Painted: Integer;
  Row: PShadowRow;
  Sums: TArray<Double>;
  Cnt, Mark, Col: TArray<Integer>;
begin
  FCancel := ACancel;
  FShade := nil;
  MW := MaskRect.Right - MaskRect.Left;
  X0 := Bmp.Width; X1 := -1;
  Y0 := Bmp.Height; Y1 := -1;
  for Y := MaskRect.Top to MaskRect.Bottom - 1 do
    for X := MaskRect.Left to MaskRect.Right - 1 do
      if AMask[(Y - MaskRect.Top) * MW + X - MaskRect.Left] <> 0 then
      begin
        X0 := Min(X0, X); X1 := Max(X1, X);
        Y0 := Min(Y0, Y); Y1 := Max(Y1, Y);
      end;
  if X1 < X0 then Exit(srNothingPainted);
  FImgW := Bmp.Width;
  FImgH := Bmp.Height;
  K := Max(FImgW, FImgH);
  if Min(FImgW, FImgH) < 8 then Exit(srTooLittleLight);
  FW := FImgW;
  FH := FImgH;
  if K > cSide then
  begin
    FW := Max(3, Round(1.0 * FImgW * cSide / K));
    FH := Max(3, Round(1.0 * FImgH * cSide / K));
  end;
  BuildTables;
  SetLength(FLev, 3);
  SetLength(FLight, 3);

  // caly obraz zmniejszony, bo papier w swietle moze lezec daleko od cienia
  N := FW * FH;
  SetLength(Sums, N * 3);
  SetLength(Cnt, N);
  SetLength(Mark, N);
  SetLength(Col, FImgW);
  for X := 0 to FImgW - 1 do
    Col[X] := Integer(Int64(X) * FW div FImgW);
  for Y := 0 to FImgH - 1 do
  begin
    Row := Bmp.ScanLine[Y];
    SY := Integer(Int64(Y) * FH div FImgH) * FW;
    for X := 0 to FImgW - 1 do
    begin
      I := SY + Col[X];
      Cnt[I] := Cnt[I] + 1;
      Sums[I * 3] := Sums[I * 3] + FLin[Row[X].R];
      Sums[I * 3 + 1] := Sums[I * 3 + 1] + FLin[Row[X].G];
      Sums[I * 3 + 2] := Sums[I * 3 + 2] + FLin[Row[X].B];
    end;
  end;
  for Y := Y0 to Y1 do
    for X := X0 to X1 do
      if AMask[(Y - MaskRect.Top) * MW + X - MaskRect.Left] <> 0 then
      begin
        I := Integer(Int64(Y) * FH div FImgH) * FW + Col[X];
        Mark[I] := Mark[I] + 1;
      end;
  SetLength(FM, N);
  Painted := 0;
  for I := 0 to N - 1 do
  begin
    FM[I] := Ord(Mark[I] * 2 > Cnt[I]);
    Painted := Painted + FM[I];
  end;
  if Painted = 0 then Exit(srNothingPainted);
  if IsCancelled then Exit(srCancelled);

  // bez liter i kresek: najpierw jasniejsze z okna, potem ciemniejsze, zeby
  // brzeg cienia zostal na swoim miejscu
  SetLength(FBin, N * 3);
  SetLength(FBinOut, N * 3);
  for I := 0 to N * 3 - 1 do
    FBin[I] := EnsureRange(Trunc((Ln(Sums[I] / Cnt[I div 3] + 0.002) + 6.22) *
      cBins / 6.25), 0, cBins - 1);
  FRank := 68;
  ParFor(FH, 8, RankRows);
  for I := 0 to N * 3 - 1 do
    FBin[I] := FBinOut[I];
  FRank := 12;
  ParFor(FH, 8, RankRows);
  SetLength(FLog, N * 3);
  for I := 0 to N * 3 - 1 do
    FLog[I] := (FBinOut[I] + 0.5) * 6.25 / cBins - 6.22;
  FBin := nil;
  FBinOut := nil;
  Smooth(FLog, 3, 1.2);
  if IsCancelled then Exit(srCancelled);
  if not FindPaper then Exit(srTooLittleLight);
  if IsCancelled then Exit(srCancelled);
  MeasureShade;
  FLog := nil;
  FPap := nil;

  Margin := Round(cMaxEdge * K) + 8;
  FLeft := Max(0, X0 - Margin);
  FTop := Max(0, Y0 - Margin);
  FCW := Min(FImgW, X1 + 1 + Margin) - FLeft;
  FCH := Min(FImgH, Y1 + 1 + Margin) - FTop;
  FBase := nil;
  SetLength(FBase, FCW * FCH);
  for Y := 0 to FCH - 1 do
  begin
    Row := Bmp.ScanLine[FTop + Y];
    for X := 0 to FCW - 1 do
      FBase[Y * FCW + X] := Row[FLeft + X];
  end;
  Result := Recompute(AHalf, ACancel);
end;

procedure CubicWeights(T: Double; out W0, W1, W2, W3: Double);
begin
  W0 := ((-0.5 * T + 1) * T - 0.5) * T;
  W1 := (1.5 * T - 2.5) * T * T + 1;
  W2 := ((-1.5 * T + 2) * T + 0.5) * T;
  W3 := (0.5 * T - 0.5) * T * T;
end;

// Mapa cienia powiekszona szesciennie: najpierw wiersz, potem piksele.
procedure TShadowPainter.OutRows(ALo, AHi: Integer);
var
  L, X, Y, I, C, Q, R0, R1, R2, R3, X0, X1, X2, X3: Integer;
  P, W0, W1, W2, W3, F: Double;
  Line: TArray<Double>;
  V: array[0..2] of Double;
begin
  SetLength(Line, FW * 4);
  for L := ALo to AHi do
  begin
    Y := FStripY + L;
    P := (FTop + Y + 0.5) * FH / FImgH - 0.5;
    I := Trunc(P + 1) - 1;
    CubicWeights(P - I, W0, W1, W2, W3);
    Q := FW * 4;
    R0 := EnsureRange(I - 1, 0, FH - 1) * Q;
    R1 := EnsureRange(I, 0, FH - 1) * Q;
    R2 := EnsureRange(I + 1, 0, FH - 1) * Q;
    R3 := EnsureRange(I + 2, 0, FH - 1) * Q;
    for X := 0 to Q - 1 do
      Line[X] := W0 * FMap[R0 + X] + W1 * FMap[R1 + X] + W2 * FMap[R2 + X] +
        W3 * FMap[R3 + X];
    for X := 0 to FCW - 1 do
    begin
      P := (FLeft + X + 0.5) * FW / FImgW - 0.5;
      I := Trunc(P + 1) - 1;
      CubicWeights(P - I, W0, W1, W2, W3);
      X0 := EnsureRange(I - 1, 0, FW - 1) * 4;
      X1 := EnsureRange(I, 0, FW - 1) * 4;
      X2 := EnsureRange(I + 1, 0, FW - 1) * 4;
      X3 := EnsureRange(I + 2, 0, FW - 1) * 4;
      Q := Y * FCW + X;
      I := L * FCW + X;
      FOut[I] := FBase[Q];
      F := Min(1.0, W0 * Line[X0 + 3] + W1 * Line[X1 + 3] + W2 * Line[X2 + 3] +
        W3 * Line[X3 + 3]) * FStrength;
      if F < 0.002 then Continue;
      for C := 0 to 2 do
        V[C] := Exp(F * Max(0.0, W0 * Line[X0 + C] + W1 * Line[X1 + C] +
          W2 * Line[X2 + C] + W3 * Line[X3 + C]));
      FOut[I].R := FGamma[Round(Min(1.0, FLin[FBase[Q].R] * V[0]) * cGammaMax)];
      FOut[I].G := FGamma[Round(Min(1.0, FLin[FBase[Q].G] * V[1]) * cGammaMax)];
      FOut[I].B := FGamma[Round(Min(1.0, FLin[FBase[Q].B] * V[2]) * cGammaMax)];
    end;
  end;
end;

procedure TShadowPainter.Apply(Bmp: TBitmap; AStrength: Integer;
  ProtMask, AlphaMask: TBitmap);
var
  X, L: Integer;
  Row: PShadowRow;
  Prot, Alph: PShadowMask;
  Keep: Boolean;
begin
  FStrength := AStrength / 100.0;
  SetLength(FOut, FCW * 64);
  FStripY := 0;
  while FStripY < FCH do
  begin
    FStrip := Min(64, FCH - FStripY);
    ParFor(FStrip, 4, OutRows);
    for L := 0 to FStrip - 1 do
    begin
      Row := Bmp.ScanLine[FTop + FStripY + L];
      Prot := nil;
      Alph := nil;
      if ProtMask <> nil then Prot := ProtMask.ScanLine[FTop + FStripY + L];
      if AlphaMask <> nil then Alph := AlphaMask.ScanLine[FTop + FStripY + L];
      for X := 0 to FCW - 1 do
      begin
        Keep := False;
        if Prot <> nil then Keep := Prot[FLeft + X] <> 0;
        if (Alph <> nil) and not Keep then Keep := Alph[FLeft + X] = 0;
        if Keep then
          Row[FLeft + X] := FBase[(FStripY + L) * FCW + X]
        else
          Row[FLeft + X] := FOut[L * FCW + X];
      end;
    end;
    FStripY := FStripY + FStrip;
  end;
  FOut := nil;
end;

end.
