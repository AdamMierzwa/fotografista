unit uShadowRemoval;

// Retusz > Usuwanie cienia (2026-12-27). Uzytkownik zamalowuje cien z grubsza,
// modul sam znajduje miekki brzeg i rozjasnia zamalowane miejsce.
//   obraz (liniowo) = pelne swiatlo * (1 - m * (1 - g)),
// m = ile cienia jest w pikselu (0..1), g = ile swiatla zostalo w cieniu,
// osobno w R, G, B - barwa cienia zalezy od swiatla, wiec nie jest zakladana.
//   1. wycinek wokol zamalowania zmniejszony do 640 px
//   2. pas nieznany wzdluz brzegu; w waskich miejscach wezszy, zeby starty
//      przeswit zachowal pewny srodek
//   3. m w pasie: Laplasjan mattingu (Levin), gradienty sprzezone
//   4. g z par probek po obu stronach zewnetrznego brzegu
//   5. nic nie wychodzi jasniejsze niz oswietlone miejsca wokol cienia
//   6. ostry brzeg (slonce) liczony jeszcze raz w wiekszym rozmiarze
//   7. obwodka brzegu (rozjechane kolory obiektywu, wyostrzanie aparatu)
//      wyrownana osobno w R, G, B srednia wzdluz krawedzi
// Drugi sposob (SetSamples): pary probek - to samo tlo w swietle i w cieniu.
//   a. kopia 480 px; skok jasnosci podobny do roznicy probek = brzeg cienia,
//      pozostale skoki = rysunek
//   b. z samych brzegow cienia zlozona mapa cienia (rownanie Poissona), jej
//      czesc powyzej progu (zasieg) i polaczona z probka zastepuje zamalowanie;
//      linia graniczna przerywa rozchodzenie sie cienia
//   c. g z par probek i z pomiarow wzdluz brzegu, rozlane po podobnym tle
// dalej jak wyzej od punktu 1.
// Kwadraty (pomysl autora, 2026-12-27): wycinek podzielony na kwadraty.
//   - ktore sa cieniem: ciemny jednolity material (kraweznik) nie ma przez
//     brzeg takiej roznicy jak cien, a kwadrat rownie ciemny jak cien i tak
//     samo rozny od swiatla obok jest jego dalsza czescia (tylko probki)
//   - barwa i kontrast: porownanie z podobnymi kwadratami w swietle. Swiatlo
//     sluzy tylko do pomiaru, piksele zawsze pochodza z samego cienia.
// Modul nie zna okien. Prepare niczego w obrazie nie zmienia i pamieta wycinek,
// dlatego Apply mozna wolac wiele razy z inna sila.
// Zamalowanie w programie liczy potomek TShadowPainter (uShadowPaint).
// Proby: tools\tmp\cienie.

interface

uses
  System.SysUtils, System.Types, System.Math, System.Threading, Vcl.Graphics;

const
  cShadowStrengthMax = 150;   // najwieksza Sila w Apply

type
  TShadowResult = (srOk, srCancelled, srNothingPainted, srTooLittleLight,
    srBadSamples);

  // True = przerwac; wolane tylko w watku glownym
  TShadowCancel = function: Boolean of object;

  TShadowBgr = packed record
    B, G, R: Byte;
  end;

  TShadowRangeProc = procedure(ALo, AHi: Integer) of object;

  TShadowRemover = class
  private
    FCancel: TShadowCancel;
    FLeft, FTop, FCW, FCH: Integer;    // wycinek w obrazie
    FBase: TArray<TShadowBgr>;         // wycinek sprzed zmiany
    FPaint: TBytes;                    // zamalowanie wycinka, 0/1
    FW, FH: Integer;                   // wycinek zmniejszony
    FLin: TArray<Double>;              // bajt sRGB -> liniowo
    FGamma: TBytes;                    // liniowo -> bajt sRGB
    FSmall, FSoft: TArray<Single>;     // R, G, B liniowo; FSoft po medianie
    FM: TBytes;                        // zamalowanie zmniejszone
    FKnown: TBytes;
    FAlpha: TArray<Single>;            // m
    FGain: TArray<Single>;             // g, trzy kanaly, wielkosc FGW x FGH
    FGW, FGH: Integer;
    FMedRad: Integer;                  // promien mediany FSoft
    FNear: TBytes;                     // tylko te piksele licza FSoft; nil = wszystkie
    FWinIdx: TArray<Integer>;          // numer okna w FWin albo -1
    // obwodka: siatka krawedz x odleglosc od brzegu
    FDist: TArray<Single>;             // odleglosc od brzegu, dodatnia w cieniu
    FUnit: Double;                     // jeden przedzial odleglosci w pikselach
    FEW, FEH: Integer;
    FEdge: TArray<Double>;             // poprawka: R, G, B
    FEdgeSum: TArray<Double>;          // R, G, B, liczba
    FEnds: TArray<Double>;             // piksele na koncach siatki, w tym polcien
    FTmp: TArray<Single>;
    // uklad rownan
    FWin: TArray<Double>;              // srednia i odwrotna kowariancja okien 3 x 3
    FIdx: TArray<Integer>;             // numer niewiadomej albo -1
    FPos: TArray<Integer>;
    FN: Integer;
    FCoef: TArray<Double>;             // 25 wspolczynnikow na niewiadoma
    FX, FR, FZ, FP, FAp, FB: TArray<Double>;
    FDotA, FDotB, FDotPart: TArray<Double>;
    FStepA, FStepB: Double;
    // probki brzegu
    FPtX, FPtY: TArray<Integer>;
    FPtN, FPtR: Integer;
    FSide: TBytes;                     // 1 = pewny cien, 2 = pewne swiatlo
    FBin: TArray<Integer>;
    FPtV: TArray<Double>;
    FPtOk: TBytes;
    // probki
    FSampled: Boolean;
    FFull: TArray<TShadowBgr>;         // caly obraz sprzed zmiany
    FFullW, FFullH: Integer;
    FSW, FSH: Integer;                 // kopia robocza
    FPairs: TArray<Double>;            // swiatlo X, Y, cien X, Y w pikselach kopii
    FPairU: TArray<Double>;            // ln(swiatlo / cien) kazdej pary: R, G, B
    FPairN: Integer;
    FLog, FCalm: TArray<Single>;       // logarytm kopii i to samo rozmyte
    FWX, FWY: TArray<Double>;          // przewodzenie w prawo i w dol
    FGX, FGY: TArray<Double>;          // skok cienia w prawo i w dol
    FHold: TArray<Double>;             // jak mocno punkt trzyma swoja wartosc
    FWant: TArray<Double>;             // 3 x wartosc punktu, bez FMid
    FMid: TArray<Double>;              // srednia par: R, G, B
    FWall: TBytes;                     // linia graniczna
    FMap: TArray<Double>;              // mapa cienia
    FSGain: TArray<Single>;            // g, trzy kanaly, wielkosc FSW x FSH
    FDoneL, FDoneT, FDoneW, FDoneH: Integer;   // czesc obrazu juz zmieniona
    // zapis wyniku
    FStrip, FStripY: Integer;
    FOut: TArray<TShadowBgr>;
    FStrength: Double;
    // kwadraty
    FReach: Double;
    FCell, FCellW, FCellH: Integer;    // oczko: srednia ln jasnosci
    FCells: TArray<Single>;
    FSqW, FSqH: Integer;               // kwadrat = 4 x 4 oczka
    FSqLog: TArray<Single>;            // srednia ln kwadratu: R, G, B
    FSqDark, FSqLight: TArray<Single>; // odchylenie w dol i w gore
    FSqKind: TBytes;                   // 1 = srodek cienia, 2 = swiatlo
    FSqFix: TArray<Single>;            // poprawka: R, G, B, kontrast w dol, w gore
    FSqOk: TArray<Single>;             // zaufanie do poprawki
    FCap: TArray<Single>;              // najjasniejsze miejsca w poblizu, ln
    function IsCancelled: Boolean;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TShadowRangeProc);
    procedure BuildTables;
    procedure Distance(AValue: Integer; out D: TArray<Single>);
    procedure LabelParts(AValue: Integer; out Lab: TArray<Integer>;
      out Count: Integer);
    procedure BuildBand(AHalf: Double);
    procedure OuterMask(out Outer: TBytes);
    procedure StartAlpha(AHalf: Double);
    function SolveAlpha: Boolean;
    function RefineLevel(ASide: Integer): Boolean;
    procedure MeasureDist;
    procedure MeasureEdge(ARad: Integer);
    function DistAt(X, Y: Integer): Double;
    procedure ShadePixel(X, Y: Integer; out R, G, B, M: Double);
    procedure FinalPixel(X, Y: Integer; out R, G, B, M: Double);
    function GridAt(const A: TArray<Single>; AW, AH, AChans, AChan: Integer;
      PX, PY: Double): Double;
    procedure FixAlpha;
    procedure MeasureCells;
    procedure MeasureSquares;
    procedure MeasureCaps;
    function MeasureGain(AHalf: Double): Boolean;
    procedure LimitToLight;
    function DetDot(const A, B: TArray<Double>): Double;
    function PatchLog(X, Y, ARad, AChan: Integer): Double;
    procedure BlurPlane(const ASrc: TArray<Single>; AChan, AChans: Integer;
      ASigma: Double; out ARes: TArray<Single>);
    function SolveGrid(const ARhs: TArray<Double>; out X: TArray<Double>): Boolean;
    procedure DrawWall(const ALine: TArray<Double>);
    procedure MarkSamples;
    function BuildMap: Boolean;
    procedure CutMap(AReach: Double);
    procedure MeasureBorder(AHalf: Double);
    function SpreadGain(AHalf: Double): Boolean;
    procedure FillOutside;
    procedure TakeSampleGain;
    // czesci rownolegle
    procedure JumpRows(ALo, AHi: Integer);
    procedure GainPlanes(ALo, AHi: Integer);
    procedure ShrinkRows(ALo, AHi: Integer);
    procedure MedianRows(ALo, AHi: Integer);
    procedure WindowRows(ALo, AHi: Integer);
    procedure CoefRange(ALo, AHi: Integer);
    procedure MulRange(ALo, AHi: Integer);
    procedure DotRange(ALo, AHi: Integer);
    procedure StepXRange(ALo, AHi: Integer);
    procedure StepPRange(ALo, AHi: Integer);
    procedure PointRange(ALo, AHi: Integer);
    procedure AlphaMedianRows(ALo, AHi: Integer);
    procedure EdgeRows(ALo, AHi: Integer);
    procedure CellRows(ALo, AHi: Integer);
    procedure SquareRows(ALo, AHi: Integer);
    procedure MatchRange(ALo, AHi: Integer);
    procedure CapRows(ALo, AHi: Integer);
    procedure OutRows(ALo, AHi: Integer);
  public
    // AMask: 0 = swiatlo, wielkosci MaskRect; AHalf: polowa szerokosci brzegu
    // w pikselach obrazu
    function Prepare(Bmp: TBitmap; const AMask: TBytes; const MaskRect: TRect;
      AHalf: Double; const ACancel: TShadowCancel): TShadowResult;
      virtual;
    // to samo zamalowanie i zdjecie, inna szerokosc brzegu
    function Recompute(AHalf: Double;
      const ACancel: TShadowCancel): TShadowResult; virtual;
    // Probki: TakeImage pamieta caly obraz, SetSamples liczy cien z niego (mozna
    // wolac wiele razy). APairs: swiatlo X, Y, cien X, Y; ALine: odcinki linii
    // granicznej X1, Y1, X2, Y2, wszystko w pikselach obrazu; AReach 0..1.
    procedure TakeImage(Bmp: TBitmap);
    function SetSamples(const APairs, ALine: TArray<Double>; AReach, AHalf: Double;
      const ACancel: TShadowCancel): TShadowResult;
    // te same probki, inny zasieg albo szerokosc brzegu
    function RecomputeSamples(AReach, AHalf: Double;
      const ACancel: TShadowCancel): TShadowResult;
    // AStrength 0..150, 100 = tyle, ile wyszlo z pomiaru; ProtMask <> 0 i AlphaMask = 0: piksel jak przed zmiana
    procedure Apply(Bmp: TBitmap; AStrength: Integer;
      ProtMask, AlphaMask: TBitmap); virtual;
  end;

implementation

{$R-}{$Q-}
{$O+}  // takze w kompilacji Debug: same petle po pikselach

const
  cSide = 640;            // dluzszy bok zmniejszonego wycinka
  cEps = 1.0E-5;
  cChunk = 4096;
  cBins = 1024;
  cPoints = 200;
  cMinSamples = 20;
  cSigma = 46.0;          // zasieg jednej probki brzegu
  cPrior = 0.3;           // udzial wspolnego wzmocnienia
  cGammaMax = 65535;
  cFineSide = 2560;       // dluzszy bok przy ostrym brzegu
  cCell = 24;             // oczko siatki obwodki w pikselach
  cHalfBins = 12;         // przedzialy po kazdej stronie brzegu
  cEdgeBins = 25;
  cMapSide = 480;         // dluzszy bok kopii do mapy cienia
  cMinPair = 0.45;        // R + G + B ln(swiatlo / cien): mniej = zla para
  cPairHold = 5.0;
  cBorderHold = 0.004;    // pomiar wzdluz brzegu; mocniejszy odbijal swoj kwadrat
  cGridTol = 1.0E-5;

type
  PShadowRow = ^TShadowRow;
  TShadowRow = array[0..MaxInt div 3 - 1] of TShadowBgr;
  PShadowMask = ^TShadowMask;
  TShadowMask = array[0..MaxInt div 2] of Byte;

{ TShadowRemover }

function TShadowRemover.IsCancelled: Boolean;
begin
  Result := Assigned(FCancel) and FCancel();
end;

procedure TShadowRemover.ParFor(ACount, AChunk: Integer;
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

procedure TShadowRemover.BuildTables;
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

// Srednia liniowa z prostokata zrodla.
procedure TShadowRemover.ShrinkRows(ALo, AHi: Integer);
var
  X, Y, SX, SY, X0, X1, Y0, Y1, I, N, Cnt: Integer;
  R, G, B: Double;
begin
  for Y := ALo to AHi do
  begin
    Y0 := Integer(Int64(Y) * FCH div FH);
    Y1 := Max(Y0, Integer(Int64(Y + 1) * FCH div FH) - 1);
    for X := 0 to FW - 1 do
    begin
      X0 := Integer(Int64(X) * FCW div FW);
      X1 := Max(X0, Integer(Int64(X + 1) * FCW div FW) - 1);
      R := 0; G := 0; B := 0; Cnt := 0;
      for SY := Y0 to Y1 do
        for SX := X0 to X1 do
        begin
          I := SY * FCW + SX;
          R := R + FLin[FBase[I].R];
          G := G + FLin[FBase[I].G];
          B := B + FLin[FBase[I].B];
          Cnt := Cnt + FPaint[I];
        end;
      N := (Y1 - Y0 + 1) * (X1 - X0 + 1);
      I := Y * FW + X;
      FSmall[I * 3] := R / N;
      FSmall[I * 3 + 1] := G / N;
      FSmall[I * 3 + 2] := B / N;
      FM[I] := Ord(Cnt * 2 > N);
    end;
  end;
end;

// Mediana w kazdym kanale: litery i drobne szczegoly znikaja, brzeg cienia
// zostaje.
procedure TShadowRemover.MedianRows(ALo, AHi: Integer);
var
  X, Y, C, K, DX, DY, SX, SY, I, J, N: Integer;
  V: array[0..80] of Single;
  T: Single;
begin
  for Y := ALo to AHi do
    for X := 0 to FW - 1 do
    begin
      if FNear <> nil then
        if FNear[Y * FW + X] = 0 then Continue;
      for C := 0 to 2 do
      begin
        K := 0;
        for DY := -FMedRad to FMedRad do
        begin
          SY := EnsureRange(Y + DY, 0, FH - 1);
          for DX := -FMedRad to FMedRad do
          begin
            SX := EnsureRange(X + DX, 0, FW - 1);
            V[K] := FSmall[(SY * FW + SX) * 3 + C];
            K := K + 1;
          end;
        end;
        // sortowanie Shella
        N := K;
        K := N div 2;
        while K > 0 do
        begin
          for I := K to N - 1 do
          begin
            T := V[I];
            J := I;
            while J >= K do
            begin
              if V[J - K] <= T then Break;
              V[J] := V[J - K];
              J := J - K;
            end;
            V[J] := T;
          end;
          K := K div 2;
        end;
        FSoft[(Y * FW + X) * 3 + C] := V[N div 2];
      end;
    end;
end;

// Odleglosc od najblizszego piksela, w ktorym FM = AValue (1E6, gdy nie ma).
procedure TShadowRemover.Distance(AValue: Integer; out D: TArray<Single>);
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
      if FM[Y * FW + X] = AValue then Run := 0
      else if Run < 1000000 then Run := Run + 1;
      Res[Y * FW + X] := Run;
    end;
    Run := 1000000;
    for X := FW - 1 downto 0 do
    begin
      if FM[Y * FW + X] = AValue then Run := 0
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

// Numery spojnych kawalkow pikseli FM = AValue; 0 = inne piksele.
procedure TShadowRemover.LabelParts(AValue: Integer; out Lab: TArray<Integer>;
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
    if (Res[I] <> 0) or (FM[I] <> AValue) then Continue;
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
        if (Res[J - 1] = 0) and (FM[J - 1] = AValue) then
        begin
          Res[J - 1] := Num; Stack[Top] := J - 1; Top := Top + 1;
        end;
      if X < FW - 1 then
        if (Res[J + 1] = 0) and (FM[J + 1] = AValue) then
        begin
          Res[J + 1] := Num; Stack[Top] := J + 1; Top := Top + 1;
        end;
      if Y > 0 then
        if (Res[J - FW] = 0) and (FM[J - FW] = AValue) then
        begin
          Res[J - FW] := Num; Stack[Top] := J - FW; Top := Top + 1;
        end;
      if Y < FH - 1 then
        if (Res[J + FW] = 0) and (FM[J + FW] = AValue) then
        begin
          Res[J + FW] := Num; Stack[Top] := J + FW; Top := Top + 1;
        end;
    end;
  end;
  Lab := Res;
  Count := Num;
end;

// Pas nieznany po obu stronach brzegu. Waska czesc (reka, przeswit) nie
// siega glebiej niz pas, a musi miec znany srodek: piksel jest srodkiem, gdy
// w odleglosci D od niego nigdzie nie jest wyraznie glebiej.
procedure TShadowRemover.BuildBand(AHalf: Double);
var
  Side, I, X, Y, K, H, NX, NY: Integer;
  D: TArray<Single>;
  Deep, R: Double;
  DirX, DirY: array[0..15] of Double;
begin
  for K := 0 to 15 do
  begin
    DirX[K] := Cos(K * Pi / 8);
    DirY[K] := Sin(K * Pi / 8);
  end;
  for Side := 0 to 1 do
  begin
    Distance(1 - Side, D);
    for Y := 0 to FH - 1 do
      for X := 0 to FW - 1 do
      begin
        I := Y * FW + X;
        if FM[I] <> Side then Continue;
        FKnown[I] := 1;
        if D[I] > AHalf then Continue;
        Deep := D[I];
        for H := 1 to 2 do
        begin
          R := D[I] * H / 2;
          for K := 0 to 15 do
          begin
            NX := EnsureRange(Round(X + R * DirX[K]), 0, FW - 1);
            NY := EnsureRange(Round(Y + R * DirY[K]), 0, FH - 1);
            if (FM[NY * FW + NX] = Side) and (D[NY * FW + NX] > Deep) then
              Deep := D[NY * FW + NX];
          end;
        end;
        FKnown[I] := Ord((D[I] > 0.3 * AHalf) and (D[I] > 0.85 * Deep));
      end;
  end;
end;

// Zamalowanie bez dziur: sila cienia mierzona jest tylko na zewnetrznym brzegu,
// bo przy malym przeswicie probki sa z innych miejsc zdjecia.
procedure TShadowRemover.OuterMask(out Outer: TBytes);
var
  Res: TBytes;
  Lab, Area: TArray<Integer>;
  I, X, Y, Count, Painted, Light: Integer;
begin
  LabelParts(0, Lab, Count);
  SetLength(Area, Count + 1);
  SetLength(Res, FW * FH);
  Painted := 0;
  for I := 0 to FW * FH - 1 do
  begin
    if Lab[I] = 0 then Painted := Painted + 1
    else if Area[Lab[I]] < 1000000000 then Area[Lab[I]] := Area[Lab[I]] + 1;
    X := I mod FW;
    Y := I div FW;
    // dochodzi do krawedzi wycinka: to nie jest dziura
    if (X = 0) or (Y = 0) or (X = FW - 1) or (Y = FH - 1) then
      Area[Lab[I]] := 1000000000;
  end;
  Light := 0;
  for I := 0 to FW * FH - 1 do
  begin
    Res[I] := FM[I];
    if (Lab[I] > 0) and (Area[Lab[I]] < 0.15 * Painted) then Res[I] := 1;
    if Res[I] = 0 then Light := Light + 1;
  end;
  if Light = 0 then
    for I := 0 to FW * FH - 1 do
      Res[I] := FM[I];
  Outer := Res;
end;

// Okna 3 x 3: srednia i odwrotnosc kowariancji (z regularyzacja).
procedure TShadowRemover.WindowRows(ALo, AHi: Integer);
var
  X, Y, I, J, DX, DY, K: Integer;
  MR, MG, MB, R, G, B, RR, RG, RB, GG, GB, BB, Det: Double;
begin
  for Y := ALo to AHi do
  begin
    if (Y = 0) or (Y = FH - 1) then Continue;
    for X := 1 to FW - 2 do
    begin
      I := Y * FW + X;
      if FWinIdx[I] < 0 then Continue;
      MR := 0; MG := 0; MB := 0;
      RR := 0; RG := 0; RB := 0; GG := 0; GB := 0; BB := 0;
      for DY := -1 to 1 do
        for DX := -1 to 1 do
        begin
          J := I + DY * FW + DX;
          MR := MR + FSoft[J * 3];
          MG := MG + FSoft[J * 3 + 1];
          MB := MB + FSoft[J * 3 + 2];
        end;
      MR := MR / 9; MG := MG / 9; MB := MB / 9;
      for DY := -1 to 1 do
        for DX := -1 to 1 do
        begin
          J := I + DY * FW + DX;
          R := FSoft[J * 3] - MR;
          G := FSoft[J * 3 + 1] - MG;
          B := FSoft[J * 3 + 2] - MB;
          RR := RR + R * R; RG := RG + R * G; RB := RB + R * B;
          GG := GG + G * G; GB := GB + G * B; BB := BB + B * B;
        end;
      RR := (RR + cEps) / 9; GG := (GG + cEps) / 9; BB := (BB + cEps) / 9;
      RG := RG / 9; RB := RB / 9; GB := GB / 9;
      Det := RR * (GG * BB - GB * GB) - RG * (RG * BB - GB * RB) +
        RB * (RG * GB - GG * RB);
      K := FWinIdx[I] * 9;
      FWin[K] := MR; FWin[K + 1] := MG; FWin[K + 2] := MB;
      FWin[K + 3] := (GG * BB - GB * GB) / Det;
      FWin[K + 4] := (RB * GB - RG * BB) / Det;
      FWin[K + 5] := (RG * GB - RB * GG) / Det;
      FWin[K + 6] := (RR * BB - RB * RB) / Det;
      FWin[K + 7] := (RB * RG - RR * GB) / Det;
      FWin[K + 8] := (RR * GG - RG * RG) / Det;
    end;
  end;
end;

// Wiersz Laplasjanu niewiadomej: 5 x 5 sasiadow; znane przechodza na prawa
// strone (FB).
procedure TShadowRemover.CoefRange(ALo, AHi: Integer);
var
  N, P, X, Y, WX, WY, DX, DY, J, K, Q: Integer;
  R, G, B, A1, A2, A3, V, Sum: Double;
begin
  for N := ALo to AHi do
  begin
    P := FPos[N];
    X := P mod FW;
    Y := P div FW;
    for K := 0 to 24 do
      FCoef[N * 25 + K] := 0;
    for WY := Max(1, Y - 1) to Min(FH - 2, Y + 1) do
      for WX := Max(1, X - 1) to Min(FW - 2, X + 1) do
      begin
        K := FWinIdx[WY * FW + WX] * 9;
        R := FSoft[P * 3] - FWin[K];
        G := FSoft[P * 3 + 1] - FWin[K + 1];
        B := FSoft[P * 3 + 2] - FWin[K + 2];
        A1 := FWin[K + 3] * R + FWin[K + 4] * G + FWin[K + 5] * B;
        A2 := FWin[K + 4] * R + FWin[K + 6] * G + FWin[K + 7] * B;
        A3 := FWin[K + 5] * R + FWin[K + 7] * G + FWin[K + 8] * B;
        for DY := -1 to 1 do
          for DX := -1 to 1 do
          begin
            J := (WY + DY) * FW + WX + DX;
            V := -(1 + A1 * (FSoft[J * 3] - FWin[K]) +
              A2 * (FSoft[J * 3 + 1] - FWin[K + 1]) +
              A3 * (FSoft[J * 3 + 2] - FWin[K + 2])) / 9;
            if J = P then V := V + 1;
            Q := N * 25 + (WY + DY - Y + 2) * 5 + WX + DX - X + 2;
            FCoef[Q] := FCoef[Q] + V;
          end;
      end;
    Sum := 0;
    for DY := -2 to 2 do
      for DX := -2 to 2 do
      begin
        if (X + DX < 0) or (X + DX >= FW) or (Y + DY < 0) or (Y + DY >= FH) then
          Continue;
        J := P + DY * FW + DX;
        if FIdx[J] >= 0 then Continue;
        Q := N * 25 + (DY + 2) * 5 + DX + 2;
        Sum := Sum - FCoef[Q] * FAlpha[J];
        FCoef[Q] := 0;
      end;
    FB[N] := Sum;
  end;
end;

procedure TShadowRemover.MulRange(ALo, AHi: Integer);
var
  N, P, K, DX, DY: Integer;
  S: Double;
begin
  for N := ALo to AHi do
  begin
    P := FPos[N];
    S := 0;
    K := N * 25;
    for DY := -2 to 2 do
      for DX := -2 to 2 do
      begin
        if FCoef[K] <> 0 then
          S := S + FCoef[K] * FP[FIdx[P + DY * FW + DX]];
        K := K + 1;
      end;
    FAp[N] := S;
  end;
end;

procedure TShadowRemover.DotRange(ALo, AHi: Integer);
var
  I: Integer;
  S: Double;
begin
  S := 0;
  for I := ALo to AHi do
    S := S + FDotA[I] * FDotB[I];
  FDotPart[ALo div cChunk] := S;
end;

function TShadowRemover.DetDot(const A, B: TArray<Double>): Double;
var
  I: Integer;
begin
  FDotA := A;
  FDotB := B;
  ParFor(FN, cChunk, DotRange);
  Result := 0;
  for I := 0 to High(FDotPart) do
    Result := Result + FDotPart[I];
  FDotA := nil;
  FDotB := nil;
end;

procedure TShadowRemover.StepXRange(ALo, AHi: Integer);
var
  I: Integer;
begin
  for I := ALo to AHi do
  begin
    FX[I] := FX[I] + FStepA * FP[I];
    FR[I] := FR[I] - FStepA * FAp[I];
    FZ[I] := FR[I] / FCoef[I * 25 + 12];
  end;
end;

procedure TShadowRemover.StepPRange(ALo, AHi: Integer);
var
  I: Integer;
begin
  for I := ALo to AHi do
    FP[I] := FZ[I] + FStepB * FP[I];
end;

// Poczatek: znane piksele 0 i 1, w pasie rowny spadek w poprzek.
procedure TShadowRemover.StartAlpha(AHalf: Double);
var
  I: Integer;
  DIn, DOut: TArray<Single>;
begin
  Distance(0, DIn);
  Distance(1, DOut);
  for I := 0 to FW * FH - 1 do
    if FKnown[I] <> 0 then
      FAlpha[I] := FM[I]
    else if FM[I] <> 0 then
      FAlpha[I] := Min(1.0, 0.5 + 0.5 * DIn[I] / AHalf)
    else
      FAlpha[I] := Max(0.0, 0.5 - 0.5 * DOut[I] / AHalf);
end;

// Liczy FAlpha tam, gdzie FKnown = 0; pozostale wartosci sa stale.
function TShadowRemover.SolveAlpha: Boolean;
var
  I, X, Y, WX, WY, Iter, N, Wins: Integer;
  RzOld, RzNew, Pap, Stop: Double;
begin
  Result := False;
  N := FW * FH;
  SetLength(FIdx, N);
  SetLength(FPos, N);
  SetLength(FWinIdx, N);
  for I := 0 to N - 1 do
    FWinIdx[I] := -1;
  FN := 0;
  Wins := 0;
  for I := 0 to N - 1 do
  begin
    FIdx[I] := -1;
    if FKnown[I] = 0 then
    begin
      FIdx[I] := FN;
      FPos[FN] := I;
      FN := FN + 1;
      X := I mod FW;
      Y := I div FW;
      for WY := Max(1, Y - 1) to Min(FH - 2, Y + 1) do
        for WX := Max(1, X - 1) to Min(FW - 2, X + 1) do
          if FWinIdx[WY * FW + WX] < 0 then
          begin
            FWinIdx[WY * FW + WX] := Wins;
            Wins := Wins + 1;
          end;
    end;
  end;
  if FN > 0 then
  begin
    SetLength(FWin, Wins * 9);
    ParFor(FH, 8, WindowRows);
    SetLength(FCoef, FN * 25);
    SetLength(FB, FN);
    ParFor(FN, 1024, CoefRange);
    FWin := nil;
    if IsCancelled then Exit;
    SetLength(FX, FN); SetLength(FR, FN); SetLength(FZ, FN);
    SetLength(FP, FN); SetLength(FAp, FN);
    FDotPart := nil;
    SetLength(FDotPart, (FN + cChunk - 1) div cChunk);
    for I := 0 to FN - 1 do
    begin
      FX[I] := FAlpha[FPos[I]];
      FP[I] := FX[I];
    end;
    ParFor(FN, 1024, MulRange);
    for I := 0 to FN - 1 do
    begin
      FR[I] := FB[I] - FAp[I];
      FZ[I] := FR[I] / FCoef[I * 25 + 12];
      FP[I] := FZ[I];
    end;
    Stop := Max(1.0E-5 * Sqrt(DetDot(FB, FB)), 1.0E-9);
    RzOld := DetDot(FR, FZ);
    for Iter := 1 to 3000 do
    begin
      if Iter and 7 = 0 then
      begin
        if Sqrt(DetDot(FR, FR)) <= Stop then Break;
        if IsCancelled then Exit;
      end;
      ParFor(FN, 1024, MulRange);
      Pap := DetDot(FP, FAp);
      if Pap < 1.0E-30 then Break;
      FStepA := RzOld / Pap;
      ParFor(FN, cChunk, StepXRange);
      RzNew := DetDot(FR, FZ);
      if RzOld < 1.0E-30 then Break;
      FStepB := RzNew / RzOld;
      RzOld := RzNew;
      ParFor(FN, cChunk, StepPRange);
    end;
    for I := 0 to FN - 1 do
      FAlpha[FPos[I]] := Min(1.0, Max(0.0, FX[I]));
    FCoef := nil; FB := nil; FX := nil; FR := nil; FZ := nil;
    FP := nil; FAp := nil;
  end;
  FIdx := nil;
  FPos := nil;
  FWinIdx := nil;
  Result := True;
end;

// Ostry brzeg w zmniejszonym wycinku jest rozmyty o kilka pikseli zdjecia.
// Wycinek wiekszy, niewiadome tylko tam, gdzie m zmienia sie gwaltownie;
// miekki brzeg zostaje przepisany.
function TShadowRemover.RefineLevel(ASide: Integer): Boolean;
var
  Old: TArray<Single>;
  Flag: TBytes;
  OW, OH, X, Y, DX, DY, I, J, X0, Y0, X1, Y1, Count: Integer;
  Lo, Hi, V, PX, PY: Double;
begin
  OW := FW;
  OH := FH;
  SetLength(Flag, OW * OH);
  Count := 0;
  for Y := 0 to OH - 1 do
    for X := 0 to OW - 1 do
    begin
      I := Y * OW + X;
      if (FAlpha[I] < 0.3) or (FAlpha[I] > 0.7) then Continue;
      Lo := 1;
      Hi := 0;
      for DY := -2 to 2 do
        for DX := -2 to 2 do
        begin
          V := FAlpha[EnsureRange(Y + DY, 0, OH - 1) * OW +
            EnsureRange(X + DX, 0, OW - 1)];
          Lo := Min(Lo, V);
          Hi := Max(Hi, V);
        end;
      if Hi - Lo < 0.6 then Continue;
      Count := Count + 1;
      // 2 = niewiadome, 1 = tylko kolory obok nich
      for DY := -5 to 5 do
        for DX := -5 to 5 do
        begin
          X0 := X + DX;
          Y0 := Y + DY;
          if (X0 < 0) or (Y0 < 0) or (X0 >= OW) or (Y0 >= OH) then Continue;
          J := Y0 * OW + X0;
          if DX * DX + DY * DY <= 16 then Flag[J] := 2
          else if Flag[J] = 0 then Flag[J] := 1;
        end;
    end;
  if Count = 0 then Exit(True);

  Old := FAlpha;
  if Max(FCW, FCH) <= ASide then
  begin
    FW := FCW;
    FH := FCH;
  end
  else
  begin
    FW := Max(3, Round(1.0 * FCW * ASide / Max(FCW, FCH)));
    FH := Max(3, Round(1.0 * FCH * ASide / Max(FCW, FCH)));
  end;
  FAlpha := nil;
  FSmall := nil;
  FSoft := nil;
  SetLength(FAlpha, FW * FH);
  SetLength(FSmall, FW * FH * 3);
  SetLength(FSoft, FW * FH * 3);
  SetLength(FM, FW * FH);
  SetLength(FKnown, FW * FH);
  SetLength(FNear, FW * FH);
  for Y := 0 to FH - 1 do
  begin
    PY := Max(0.0, (Y + 0.5) * OH / FH - 0.5);
    Y0 := Min(OH - 1, Trunc(PY));
    Y1 := Min(OH - 1, Y0 + 1);
    PY := PY - Y0;
    for X := 0 to FW - 1 do
    begin
      PX := Max(0.0, (X + 0.5) * OW / FW - 0.5);
      X0 := Min(OW - 1, Trunc(PX));
      X1 := Min(OW - 1, X0 + 1);
      PX := PX - X0;
      I := Y * FW + X;
      FAlpha[I] := (Old[Y0 * OW + X0] * (1 - PX) + Old[Y0 * OW + X1] * PX) * (1 - PY) +
        (Old[Y1 * OW + X0] * (1 - PX) + Old[Y1 * OW + X1] * PX) * PY;
      J := Integer(Int64(Y) * OH div FH) * OW + Integer(Int64(X) * OW div FW);
      FNear[I] := Ord(Flag[J] <> 0);
      FKnown[I] := Ord(Flag[J] <> 2);
    end;
  end;
  ParFor(FH, 8, ShrinkRows);
  FMedRad := 1;
  ParFor(FH, 8, MedianRows);
  Result := SolveAlpha;
  FNear := nil;
end;

// Jedna probka brzegu: 70. percentyl logarytmu jasnosci w pewnym cieniu
// i w pewnym swietle obok, osobno w kanalach.
procedure TShadowRemover.PointRange(ALo, AHi: Integer);
var
  P, X, Y, S, C, K, NIn, NOut, Sum, Need: Integer;
  Hist: array[0..6143] of Integer;
  V: array[0..5] of Double;
begin
  for P := ALo to AHi do
  begin
    for K := 0 to 6143 do
      Hist[K] := 0;
    NIn := 0;
    NOut := 0;
    for Y := Max(0, FPtY[P] - FPtR) to Min(FH - 1, FPtY[P] + FPtR) do
      for X := Max(0, FPtX[P] - FPtR) to Min(FW - 1, FPtX[P] + FPtR) do
      begin
        S := FSide[Y * FW + X];
        if S = 0 then Continue;
        if S = 1 then NIn := NIn + 1 else NOut := NOut + 1;
        for C := 0 to 2 do
        begin
          K := ((S - 1) * 3 + C) * cBins + FBin[(Y * FW + X) * 3 + C];
          Hist[K] := Hist[K] + 1;
        end;
      end;
    FPtOk[P] := Ord((NIn >= cMinSamples) and (NOut >= cMinSamples));
    if FPtOk[P] = 0 then Continue;
    for C := 0 to 5 do
    begin
      Need := NIn;
      if C >= 3 then Need := NOut;
      Need := Trunc(Need * 0.7);
      Sum := 0;
      K := 0;
      while (K < cBins - 1) and (Sum + Hist[C * cBins + K] <= Need) do
      begin
        Sum := Sum + Hist[C * cBins + K];
        K := K + 1;
      end;
      V[C] := K + (Need - Sum + 0.5) / Max(1, Hist[C * cBins + K]);
    end;
    for C := 0 to 2 do
      FPtV[P * 3 + C] := (V[C + 3] - V[C]) * 6.25 / cBins;
  end;
end;

function MedianOf(const A: TArray<Double>; ACount: Integer): Double;
var
  B: TArray<Double>;
  I, J: Integer;
  T: Double;
begin
  B := Copy(A);
  for I := 1 to ACount - 1 do
  begin
    T := B[I];
    J := I;
    while J > 0 do
    begin
      if B[J - 1] <= T then Break;
      B[J] := B[J - 1];
      J := J - 1;
    end;
    B[J] := T;
  end;
  Result := (B[(ACount - 1) div 2] + B[ACount div 2]) / 2;
end;

// g w kazdym miejscu: srednia probek wazona odlegloscia i wspolna mediana.
function TShadowRemover.MeasureGain(AHalf: Double): Boolean;
var
  Outer: TBytes;
  I, X, Y, C, N, Total, Step, P, GW, GH, GX, GY: Integer;
  Vals, Grid, Sums: TArray<Double>;
  Med, Lim: array[0..2] of Double;
  W, WMax, FXp, FYp, V, Prior: Double;
  Edge: Boolean;
begin
  Result := False;
  OuterMask(Outer);
  N := FW * FH;
  SetLength(FSide, N);
  SetLength(FBin, N * 3);
  SetLength(FPtX, N);
  SetLength(FPtY, N);
  Total := 0;
  for I := 0 to N - 1 do
  begin
    FSide[I] := 0;
    if FKnown[I] <> 0 then
    begin
      if FM[I] <> 0 then FSide[I] := 1
      else if Outer[I] = 0 then FSide[I] := 2;
    end;
    for C := 0 to 2 do
      FBin[I * 3 + C] := EnsureRange(Trunc((Ln(FSmall[I * 3 + C] + 0.002) +
        6.22) * cBins / 6.25), 0, cBins - 1);
    if Outer[I] = 0 then Continue;
    X := I mod FW;
    Y := I div FW;
    Edge := False;
    if X > 0 then
      if Outer[I - 1] = 0 then Edge := True;
    if X < FW - 1 then
      if Outer[I + 1] = 0 then Edge := True;
    if Y > 0 then
      if Outer[I - FW] = 0 then Edge := True;
    if Y < FH - 1 then
      if Outer[I + FW] = 0 then Edge := True;
    if Edge then
    begin
      FPtX[Total] := X;
      FPtY[Total] := Y;
      Total := Total + 1;
    end;
  end;
  Step := Max(1, Total div cPoints);
  FPtN := 0;
  I := 0;
  while I < Total do
  begin
    FPtX[FPtN] := FPtX[I];
    FPtY[FPtN] := FPtY[I];
    FPtN := FPtN + 1;
    I := I + Step;
  end;
  FPtR := Max(4, Round(Min(AHalf * 2.6, AHalf + 60)));
  SetLength(FPtV, FPtN * 3);
  SetLength(FPtOk, FPtN);
  ParFor(FPtN, 4, PointRange);
  FBin := nil;
  FSide := nil;

  // probki odstajace (inny przedmiot po drugiej stronie brzegu) odpadaja
  SetLength(Vals, FPtN);
  for C := 0 to 2 do
  begin
    N := 0;
    for P := 0 to FPtN - 1 do
      if FPtOk[P] <> 0 then
      begin
        Vals[N] := FPtV[P * 3 + C];
        N := N + 1;
      end;
    if N = 0 then Exit;
    Med[C] := MedianOf(Vals, N);
    for I := 0 to N - 1 do
      Vals[I] := Abs(Vals[I] - Med[C]);
    Lim[C] := 2 * (1.5 * MedianOf(Vals, N) + 0.03);
  end;
  for P := 0 to FPtN - 1 do
    for C := 0 to 2 do
      if (FPtOk[P] <> 0) and (Abs(FPtV[P * 3 + C] - Med[C]) >= Lim[C]) then
        FPtOk[P] := 0;

  // siatka co 8 px, miedzy wezlami liniowo
  GW := (FW - 1) div 8 + 2;
  GH := (FH - 1) div 8 + 2;
  SetLength(Grid, GW * GH * 3);
  SetLength(Sums, GW * GH);
  WMax := 0;
  for GY := 0 to GH - 1 do
    for GX := 0 to GW - 1 do
    begin
      I := GY * GW + GX;
      for P := 0 to FPtN - 1 do
        if FPtOk[P] <> 0 then
        begin
          W := Exp(-(Sqr(1.0 * (FPtX[P] - GX * 8)) + Sqr(1.0 * (FPtY[P] - GY * 8))) /
            (2 * cSigma * cSigma));
          Sums[I] := Sums[I] + W;
          for C := 0 to 2 do
            Grid[I * 3 + C] := Grid[I * 3 + C] + W * FPtV[P * 3 + C];
        end;
      WMax := Max(WMax, Sums[I]);
    end;
  Prior := cPrior * WMax + 1.0E-9;
  // cien nie moze byc jasniejszy niz swiatlo obok, stad Max(0, ...)
  for I := 0 to GW * GH - 1 do
    for C := 0 to 2 do
      Grid[I * 3 + C] := Exp(-Max(0.0, (Grid[I * 3 + C] + Prior * Med[C]) /
        (Sums[I] + Prior)));
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      GX := X div 8;
      GY := Y div 8;
      FXp := (X - GX * 8) / 8;
      FYp := (Y - GY * 8) / 8;
      I := (GY * GW + GX) * 3;
      for C := 0 to 2 do
      begin
        V := (Grid[I + C] * (1 - FXp) + Grid[I + 3 + C] * FXp) * (1 - FYp) +
          (Grid[I + GW * 3 + C] * (1 - FXp) + Grid[I + GW * 3 + 3 + C] * FXp) * FYp;
        FGain[(Y * FW + X) * 3 + C] := V;
      end;
    end;
  Result := True;
end;

// Tam, gdzie pelne rozjasnienie przekracza wszystkie kanaly oswietlonych
// miejsc wokol, cienia jest mniej (jasny przeswit): m wprost z jasnosci.
procedure TShadowRemover.LimitToLight;
var
  D: TArray<Single>;
  Hist: array[0..1023] of Integer;
  I, C, N, Need, Sum, K: Integer;
  Top: array[0..2] of Double;
  Over, T, MC: Double;
begin
  Distance(1, D);
  for C := 0 to 2 do
  begin
    for K := 0 to 1023 do
      Hist[K] := 0;
    N := 0;
    for I := 0 to FW * FH - 1 do
      if (FM[I] = 0) and (FKnown[I] <> 0) and (D[I] < 0.25 * FW) then
      begin
        K := EnsureRange(Trunc(FSoft[I * 3 + C] * 1023), 0, 1023);
        Hist[K] := Hist[K] + 1;
        N := N + 1;
      end;
    if N = 0 then Exit;
    Need := Trunc(N * 0.97);
    Sum := 0;
    K := 0;
    while (K < 1023) and (Sum + Hist[K] <= Need) do
    begin
      Sum := Sum + Hist[K];
      K := K + 1;
    end;
    Top[C] := (K + 1) / 1023.0 * 1.03;
  end;
  for I := 0 to FW * FH - 1 do
  begin
    if FAlpha[I] <= 0 then Continue;
    Over := 1.0E9;
    MC := 0;
    for C := 0 to 2 do
    begin
      Over := Min(Over, FSoft[I * 3 + C] / FGain[I * 3 + C] / Top[C]);
      MC := MC + Min(1.0, Max(0.0, (1 - FSoft[I * 3 + C] / Top[C]) /
        Max(0.02, 1 - FGain[I * 3 + C]))) / 3;
    end;
    if Over <= 1 then Continue;
    T := Min(1.0, (Over - 1) / 0.12);
    FAlpha[I] := Min(1.0 * FAlpha[I], FAlpha[I] * (1 - T) +
      Min(1.0 * FAlpha[I], MC) * T);
  end;
end;

// Mediana 7 x 7: pojedyncze skoki m znikaja, brzeg zostaje.
procedure TShadowRemover.AlphaMedianRows(ALo, AHi: Integer);
var
  X, Y, DX, DY, K, I, J: Integer;
  V: array[0..48] of Single;
  T, Lo, Hi: Single;
begin
  for Y := ALo to AHi do
    for X := 0 to FW - 1 do
    begin
      K := 0;
      Lo := 1;
      Hi := 0;
      for DY := -3 to 3 do
        for DX := -3 to 3 do
        begin
          T := FAlpha[EnsureRange(Y + DY, 0, FH - 1) * FW +
            EnsureRange(X + DX, 0, FW - 1)];
          if T < Lo then Lo := T;
          if T > Hi then Hi := T;
          V[K] := T;
          K := K + 1;
        end;
      if Lo = Hi then
      begin
        FTmp[Y * FW + X] := Lo;
        Continue;
      end;
      for I := 1 to 48 do
      begin
        T := V[I];
        J := I;
        while J > 0 do
        begin
          if V[J - 1] <= T then Break;
          V[J] := V[J - 1];
          J := J - 1;
        end;
        V[J] := T;
      end;
      FTmp[Y * FW + X] := V[24];
    end;
end;

function TShadowRemover.Recompute(AHalf: Double;
  const ACancel: TShadowCancel): TShadowResult;
var
  I, X, Y, K, Pass, Painted: Integer;
  Half, S: Double;
  Kern: array[0..5] of Double;
begin
  FCancel := ACancel;
  Result := srCancelled;
  BuildTables;
  K := Max(FCW, FCH);
  if K <= cSide then
  begin
    FW := FCW;
    FH := FCH;
  end
  else
  begin
    FW := Max(3, Round(1.0 * FCW * cSide / K));
    FH := Max(3, Round(1.0 * FCH * cSide / K));
  end;
  FGW := FW;
  FGH := FH;
  FMedRad := 4;
  FNear := nil;
  Half := Max(1.5, AHalf * FW / FCW);
  SetLength(FSmall, FW * FH * 3);
  SetLength(FSoft, FW * FH * 3);
  SetLength(FM, FW * FH);
  SetLength(FKnown, FW * FH);
  SetLength(FAlpha, FW * FH);
  SetLength(FGain, FW * FH * 3);
  ParFor(FH, 8, ShrinkRows);
  Painted := 0;
  for I := 0 to FW * FH - 1 do
    Painted := Painted + FM[I];
  if Painted = 0 then Exit(srNothingPainted);
  if Painted = FW * FH then Exit(srTooLittleLight);
  if IsCancelled then Exit;
  ParFor(FH, 4, MedianRows);
  BuildBand(Half);
  if IsCancelled then Exit;
  if FSampled then
    TakeSampleGain
  else if not MeasureGain(Half) then
    Exit(srTooLittleLight);
  StartAlpha(Half);
  if not SolveAlpha then Exit;
  LimitToLight;
  SetLength(FTmp, FW * FH);
  ParFor(FH, 8, AlphaMedianRows);
  // rozmycie 1,2 px
  S := 0;
  for K := 0 to 5 do
  begin
    Kern[K] := Exp(-K * K / 2.88);
    S := S + Kern[K];
    if K > 0 then S := S + Kern[K];
  end;
  for K := 0 to 5 do
    Kern[K] := Kern[K] / S;
  for Pass := 0 to 1 do
  begin
    for Y := 0 to FH - 1 do
      for X := 0 to FW - 1 do
      begin
        S := Kern[0] * FTmp[Y * FW + X];
        for K := 1 to 5 do
          if Pass = 0 then
            S := S + Kern[K] * (FTmp[Y * FW + Max(0, X - K)] +
              FTmp[Y * FW + Min(FW - 1, X + K)])
          else
            S := S + Kern[K] * (FTmp[Max(0, Y - K) * FW + X] +
              FTmp[Min(FH - 1, Y + K) * FW + X]);
        FAlpha[Y * FW + X] := S;
      end;
    for I := 0 to FW * FH - 1 do
      FTmp[I] := FAlpha[I];
  end;
  FTmp := nil;
  if FW = FCW then
  begin
    if not RefineLevel(cFineSide) then Exit;
  end
  else
  begin
    K := cSide;
    while (FW < FCW) and (K < cFineSide) do
    begin
      K := K * 2;
      if not RefineLevel(K) then Exit;
    end;
  end;
  if FSampled then FixAlpha;
  if IsCancelled then Exit;
  FEdge := nil;   // z poprzedniego liczenia
  MeasureCells;
  MeasureSquares;
  if IsCancelled then Exit;
  MeasureEdge(2);
  if IsCancelled then Exit;
  MeasureEdge(1);   // co zostalo, na krotszych odcinkach
  MeasureCells;
  MeasureCaps;
  FSmall := nil;
  FSoft := nil;
  FKnown := nil;
  FM := nil;
  Result := srOk;
end;

function TShadowRemover.Prepare(Bmp: TBitmap; const AMask: TBytes;
  const MaskRect: TRect; AHalf: Double;
  const ACancel: TShadowCancel): TShadowResult;
var
  X, Y, X0, X1, Y0, Y1, MW, Margin: Integer;
  Row: PShadowRow;
begin
  FSampled := False;
  FFull := nil;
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
  Margin := Round(Max(3 * AHalf, 0.25 * Max(X1 - X0, Y1 - Y0))) + 8;
  FLeft := Max(0, X0 - Margin);
  FTop := Max(0, Y0 - Margin);
  FCW := Min(Bmp.Width, X1 + 1 + Margin) - FLeft;
  FCH := Min(Bmp.Height, Y1 + 1 + Margin) - FTop;
  if (FCW < 3) or (FCH < 3) then Exit(srTooLittleLight);
  FBase := nil;
  FPaint := nil;
  SetLength(FBase, FCW * FCH);
  SetLength(FPaint, FCW * FCH);
  for Y := 0 to FCH - 1 do
  begin
    Row := Bmp.ScanLine[FTop + Y];
    for X := 0 to FCW - 1 do
      FBase[Y * FCW + X] := Row[FLeft + X];
  end;
  for Y := Y0 to Y1 do
    for X := X0 to X1 do
      FPaint[(Y - FTop) * FCW + X - FLeft] :=
        Ord(AMask[(Y - MaskRect.Top) * MW + X - MaskRect.Left] <> 0);
  Result := Recompute(AHalf, ACancel);
end;

{ probki swiatla i cienia }

procedure TShadowRemover.TakeImage(Bmp: TBitmap);
var
  X, Y: Integer;
  Row: PShadowRow;
begin
  FFullW := Bmp.Width;
  FFullH := Bmp.Height;
  FFull := nil;
  SetLength(FFull, FFullW * FFullH);
  for Y := 0 to FFullH - 1 do
  begin
    Row := Bmp.ScanLine[Y];
    for X := 0 to FFullW - 1 do
      FFull[Y * FFullW + X] := Row[X];
  end;
  FDoneL := 0;
  FDoneT := 0;
  FDoneW := 0;
  FDoneH := 0;
  FMap := nil;
end;

// Mediana logarytmu w kwadracie wokol punktu (ARad najwyzej 9).
function TShadowRemover.PatchLog(X, Y, ARad, AChan: Integer): Double;
var
  V: array[0..360] of Single;
  T: Single;
  N, I, J, K, SX, SY: Integer;
begin
  N := 0;
  for SY := Max(0, Y - ARad) to Min(FSH - 1, Y + ARad) do
    for SX := Max(0, X - ARad) to Min(FSW - 1, X + ARad) do
    begin
      V[N] := FLog[(SY * FSW + SX) * 3 + AChan];
      N := N + 1;
    end;
  K := N div 2;
  while K > 0 do
  begin
    for I := K to N - 1 do
    begin
      T := V[I];
      J := I;
      while J >= K do
      begin
        if V[J - K] <= T then Break;
        V[J] := V[J - K];
        J := J - K;
      end;
      V[J] := T;
    end;
    K := K div 2;
  end;
  Result := V[N div 2];
end;

procedure TShadowRemover.BlurPlane(const ASrc: TArray<Single>;
  AChan, AChans: Integer; ASigma: Double; out ARes: TArray<Single>);
var
  Kern: array[0..16] of Double;
  Mid, Res: TArray<Single>;
  X, Y, K, Rad: Integer;
  S: Double;
begin
  Rad := Min(16, Round(ASigma * 3));
  S := 0;
  for K := 0 to Rad do
  begin
    Kern[K] := Exp(-K * K / (2 * ASigma * ASigma));
    S := S + Kern[K];
    if K > 0 then S := S + Kern[K];
  end;
  for K := 0 to Rad do
    Kern[K] := Kern[K] / S;
  SetLength(Mid, FSW * FSH);
  SetLength(Res, FSW * FSH);
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
    begin
      S := Kern[0] * ASrc[(Y * FSW + X) * AChans + AChan];
      for K := 1 to Rad do
        S := S + Kern[K] * (ASrc[(Y * FSW + Max(0, X - K)) * AChans + AChan] +
          ASrc[(Y * FSW + Min(FSW - 1, X + K)) * AChans + AChan]);
      Mid[Y * FSW + X] := S;
    end;
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
    begin
      S := Kern[0] * Mid[Y * FSW + X];
      for K := 1 to Rad do
        S := S + Kern[K] * (Mid[Max(0, Y - K) * FSW + X] +
          Mid[Min(FSH - 1, Y + K) * FSW + X]);
      Res[Y * FSW + X] := S;
    end;
  ARes := Res;
end;

// Uklad: suma przewodzen razy roznica sasiadow + FHold * X = ARhs. Gradienty
// sprzezone z niepelnym rozkladem (MIC). Bez pol zapisywanych, bo dziala
// w kilku watkach naraz. Ostatnia kolumna FWX i ostatni wiersz FWY sa zerami,
// wiec sasiad spoza wiersza nic nie wnosi. Punkty odciete od reszty i bez
// prawej strony (wszystko poza cieniem) sa pomijane.
function TShadowRemover.SolveGrid(const ARhs: TArray<Double>;
  out X: TArray<Double>): Boolean;
var
  Res, R, Z, P, Q, Dia, WL, WR, WU, WD: TArray<Double>;
  Act: TArray<Integer>;
  N, W, I, K, Cnt, It: Integer;
  E, T, RZ, RZ2, Al, Lim: Double;
  Pre: TArray<Double>;
begin
  W := FSW;
  N := FSW * FSH;
  SetLength(Res, N);
  SetLength(Act, N);
  Cnt := 0;
  for I := 0 to N - 1 do
  begin
    T := FWX[I] + FWY[I];
    if I > 0 then T := T + FWX[I - 1];
    if I >= W then T := T + FWY[I - W];
    if (T > 0) or (ARhs[I] <> 0) then
    begin
      Act[Cnt] := I;
      Cnt := Cnt + 1;
    end;
  end;
  // jeden wiersz zapasu z kazdej strony
  SetLength(R, N + 2 * W);
  SetLength(Z, N + 2 * W);
  SetLength(P, N + 2 * W);
  SetLength(Q, N + 2 * W);
  SetLength(Dia, N + 2 * W);
  SetLength(Pre, N + 2 * W);
  SetLength(WL, N + 2 * W);
  SetLength(WR, N + 2 * W);
  SetLength(WU, N + 2 * W);
  SetLength(WD, N + 2 * W);
  Lim := 0;
  for K := 0 to Cnt - 1 do
  begin
    I := Act[K] + W;
    Act[K] := I;
    WR[I] := FWX[I - W];
    WD[I] := FWY[I - W];
    if I > W then WL[I] := FWX[I - W - 1];
    if I >= 2 * W then WU[I] := FWY[I - 2 * W];
    T := FHold[I - W] + WL[I] + WR[I] + WU[I] + WD[I];
    Dia[I] := T;
    E := T - WL[I] * (WL[I] + 0.97 * WD[I - 1]) * Sqr(Pre[I - 1]) -
      WU[I] * (WU[I] + 0.97 * WR[I - W]) * Sqr(Pre[I - W]);
    if E < 0.1 * T then E := T;
    Pre[I] := 1 / Sqrt(E);
    R[I] := ARhs[I - W];
    Lim := Lim + Sqr(R[I]) / T;
  end;
  Lim := Lim * Sqr(cGridTol);
  RZ := 0;
  It := 0;
  while It < 600 do
  begin
    // Z = odwrotnosc rozkladu razy R
    for K := 0 to Cnt - 1 do
    begin
      I := Act[K];
      Z[I] := (R[I] + WL[I] * Pre[I - 1] * Z[I - 1] +
        WU[I] * Pre[I - W] * Z[I - W]) * Pre[I];
    end;
    RZ2 := 0;
    for K := Cnt - 1 downto 0 do
    begin
      I := Act[K];
      T := (Z[I] + (WR[I] * Z[I + 1] + WD[I] * Z[I + W]) * Pre[I]) * Pre[I];
      Z[I] := T;
      RZ2 := RZ2 + T * R[I];
    end;
    if RZ2 <= Lim then Break;
    T := 0;
    if It > 0 then T := RZ2 / RZ;
    RZ := RZ2;
    for K := 0 to Cnt - 1 do
    begin
      I := Act[K];
      P[I] := Z[I] + T * P[I];
    end;
    Al := 0;
    for K := 0 to Cnt - 1 do
    begin
      I := Act[K];
      T := Dia[I] * P[I] - WL[I] * P[I - 1] - WR[I] * P[I + 1] -
        WU[I] * P[I - W] - WD[I] * P[I + W];
      Q[I] := T;
      Al := Al + T * P[I];
    end;
    if Al <= 0 then Break;
    Al := RZ / Al;
    for K := 0 to Cnt - 1 do
    begin
      I := Act[K];
      Res[I - W] := Res[I - W] + Al * P[I];
      R[I] := R[I] - Al * Q[I];
    end;
    It := It + 1;
  end;
  X := Res;
  Result := True;
end;

// Linia graniczna szerokosci 3 px w kopii.
procedure TShadowRemover.DrawWall(const ALine: TArray<Double>);
var
  I, J, N, X, Y, DX, DY: Integer;
  X0, Y0, X1, Y1, T: Double;
begin
  FWall := nil;
  SetLength(FWall, FSW * FSH);
  for I := 0 to Length(ALine) div 4 - 1 do
  begin
    X0 := ALine[I * 4] * FSW / FFullW;
    Y0 := ALine[I * 4 + 1] * FSH / FFullH;
    X1 := ALine[I * 4 + 2] * FSW / FFullW;
    Y1 := ALine[I * 4 + 3] * FSH / FFullH;
    N := Trunc(2 * Max(Abs(X1 - X0), Abs(Y1 - Y0))) + 1;
    for J := 0 to N do
    begin
      T := J / N;
      X := Trunc(X0 + (X1 - X0) * T);
      Y := Trunc(Y0 + (Y1 - Y0) * T);
      for DY := -1 to 1 do
        for DX := -1 to 1 do
          if (X + DX >= 0) and (X + DX < FSW) and (Y + DY >= 0) and
             (Y + DY < FSH) then
            FWall[(Y + DY) * FSW + X + DX] := 1;
    end;
  end;
end;

// Dla kazdej pary sasiadow: ile w ich skoku jest brzegu cienia (podobienstwo
// do roznicy probek w kilku rozpietosciach) i jak dobrze przewodza.
procedure TShadowRemover.JumpRows(ALo, AHi: Integer);
var
  X, Y, Ax, Step, Pos, Last, S, H, K, C, I, IA, IB, I1: Integer;
  B, BB, T, T1, TB, UU, Res, Draw, V, Wt: Double;
begin
  for Y := ALo to AHi do
    for X := 0 to FSW - 1 do
    begin
      I := Y * FSW + X;
      for Ax := 0 to 1 do
      begin
        if Ax = 0 then
        begin
          Step := 1; Pos := X; Last := FSW - 1;
        end
        else
        begin
          Step := FSW; Pos := Y; Last := FSH - 1;
        end;
        Wt := 0;
        TB := 0;
        BB := 0;
        if Pos < Last then
        begin
          I1 := I + Step;
          for K := 0 to FPairN - 1 do
          begin
            UU := Sqr(FPairU[K * 3]) + Sqr(FPairU[K * 3 + 1]) + Sqr(FPairU[K * 3 + 2]);
            T1 := 0;
            for C := 0 to 2 do
              T1 := T1 + (FLog[I1 * 3 + C] - FLog[I * 3 + C]) * FPairU[K * 3 + C];
            for S := 0 to 5 do
            begin
              H := 1;
              if S = 1 then H := 2;
              if S = 2 then H := 3;
              if S = 3 then H := 5;
              if S = 4 then H := 9;
              if S = 5 then H := 16;
              IB := I + (Min(Last, Pos + H) - Pos) * Step;
              IA := I - (Pos - Max(0, Pos - H + 1)) * Step;
              T := 0;
              for C := 0 to 2 do
                T := T + (FLog[IB * 3 + C] - FLog[IA * 3 + C]) * FPairU[K * 3 + C];
              T := T / UU;
              if Abs(T) <= 0.25 then Continue;
              Res := 0;
              for C := 0 to 2 do
                Res := Res + Sqr(1.0 * FLog[IB * 3 + C] - FLog[IA * 3 + C] -
                  T * FPairU[K * 3 + C]);
              T := Abs(T);
              B := Min(1.0, (T - 0.25) / 0.3) * Exp(-Res / UU / 0.09);
              if T > 1.2 then B := B * Exp(-Sqr((T - 1.2) / 0.25));
              if B > BB then
              begin
                BB := B;
                TB := T1 / UU;
              end;
            end;
          end;
          Draw := 0;
          for C := 0 to 2 do
          begin
            V := Abs(FLog[I1 * 3 + C] - FLog[I * 3 + C]);
            Draw := Max(Draw, V);
          end;
          Wt := Max(0.12, 1 - 3.4 * BB * (1 - BB)) / (1 + Sqr(Draw * (1 - BB) / 0.25));
          if (FWall[I] <> 0) or (FWall[I1] <> 0) then Wt := 0.00001;
        end;
        if Ax = 0 then
        begin
          FWX[I] := Wt;
          FGX[I] := -TB * BB;
        end
        else
        begin
          FWY[I] := Wt;
          FGY[I] := -TB * BB;
        end;
      end;
    end;
end;

// Probki trzymaja swoje wartosci: swiatlo 0, cien 1. Miejsca, ktore po
// rozjasnieniu bylyby duzo jasniejsze od bieli zdjecia, to raczej swiatlo.
procedure TShadowRemover.MarkSamples;
var
  Hist: array[0..1023] of Integer;
  I, K, C, X, Y, PX, PY, Sum, Need: Integer;
  Top: Double;
begin
  FHold := nil;
  FWant := nil;
  SetLength(FHold, FSW * FSH);
  SetLength(FWant, FSW * FSH);
  for I := 0 to FSW * FSH - 1 do
    FHold[I] := 0.000002;
  for C := 0 to 2 do
  begin
    for K := 0 to 1023 do
      Hist[K] := 0;
    for I := 0 to FSW * FSH - 1 do
    begin
      K := EnsureRange(Trunc(FSoft[I * 3 + C] * 1023), 0, 1023);
      Hist[K] := Hist[K] + 1;
    end;
    Need := Trunc(FSW * FSH * 0.995);
    Sum := 0;
    K := 0;
    while (K < 1023) and (Sum + Hist[K] <= Need) do
    begin
      Sum := Sum + Hist[K];
      K := K + 1;
    end;
    Top := (K + 1) / 1023.0 * 2.6 * Exp(-FMid[C]);
    for I := 0 to FSW * FSH - 1 do
      if FSoft[I * 3 + C] > Top then FHold[I] := 0.01;
  end;
  for K := 0 to FPairN * 2 - 1 do
  begin
    PX := Trunc(FPairs[K * 2]);
    PY := Trunc(FPairs[K * 2 + 1]);
    for Y := Max(0, PY - 4) to Min(FSH - 1, PY + 4) do
      for X := Max(0, PX - 4) to Min(FSW - 1, PX + 4) do
        if Sqr(X - PX) + Sqr(Y - PY) <= 16 then
        begin
          FHold[Y * FSW + X] := cPairHold;
          FWant[Y * FSW + X] := K mod 2;
        end;
  end;
end;

function TShadowRemover.BuildMap: Boolean;
var
  Rhs: TArray<Double>;
  I, N: Integer;
  T: Double;
begin
  N := FSW * FSH;
  SetLength(FWX, N);
  SetLength(FWY, N);
  SetLength(FGX, N);
  SetLength(FGY, N);
  ParFor(FSH, 8, JumpRows);
  MarkSamples;
  if IsCancelled then Exit(False);
  SetLength(Rhs, N);
  for I := 0 to N - 1 do
    Rhs[I] := FHold[I] * FWant[I];
  for I := 0 to N - 1 do
  begin
    if I mod FSW < FSW - 1 then
    begin
      T := FWX[I] * FGX[I];
      Rhs[I] := Rhs[I] - T;
      Rhs[I + 1] := Rhs[I + 1] + T;
    end;
    if I < N - FSW then
    begin
      T := FWY[I] * FGY[I];
      Rhs[I] := Rhs[I] - T;
      Rhs[I + FSW] := Rhs[I + FSW] + T;
    end;
  end;
  Result := SolveGrid(Rhs, FMap);
  FGX := nil;
  FGY := nil;
end;

// FM := czesc mapy powyzej progu polaczona z probkami cienia.
procedure TShadowRemover.CutMap(AReach: Double);
var
  Raw: TBytes;
  Lab: TArray<Integer>;
  Keep: TBytes;
  X, Y, DX, DY, I, K, N, Pass, Count: Integer;
  Lim: Double;
begin
  N := FSW * FSH;
  Lim := EnsureRange(1 - AReach, 0.02, 0.98);
  SetLength(Raw, N);
  for I := 0 to N - 1 do
    if (FMap[I] > Lim) and (FWall[I] = 0) then Raw[I] := 1;
  FM := nil;
  SetLength(FM, N);
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
    begin
      K := 0;
      for DY := -2 to 2 do
        for DX := -2 to 2 do
          K := K + Raw[EnsureRange(Y + DY, 0, FSH - 1) * FSW +
            EnsureRange(X + DX, 0, FSW - 1)];
      if K > 12 then FM[Y * FSW + X] := 1;
    end;
  LabelParts(1, Lab, Count);
  SetLength(Keep, Count + 1);
  for K := 0 to FPairN - 1 do
  begin
    X := Trunc(FPairs[K * 4 + 2]);
    Y := Trunc(FPairs[K * 4 + 3]);
    for DY := Max(0, Y - 2) to Min(FSH - 1, Y + 2) do
      for DX := Max(0, X - 2) to Min(FSW - 1, X + 2) do
        Keep[Lab[DY * FSW + DX]] := 1;
  end;
  Keep[0] := 0;
  for I := 0 to N - 1 do
    FM[I] := Keep[Lab[I]];
  // polowa szerokosci linii wraca do cienia
  for Pass := 0 to 1 do
  begin
    for I := 0 to N - 1 do
      Raw[I] := FM[I];
    for I := 0 to N - 1 do
    begin
      if (FWall[I] = 0) or (Raw[I] <> 0) then Continue;
      X := I mod FSW;
      K := 0;
      if X > 0 then K := K + Raw[I - 1];
      if X < FSW - 1 then K := K + Raw[I + 1];
      if I >= FSW then K := K + Raw[I - FSW];
      if I < N - FSW then K := K + Raw[I + FSW];
      if K > 0 then FM[I] := 1;
    end;
  end;
end;

// Pomiary wzdluz brzegu: mediana po obu stronach w poprzek krawedzi. Rozne
// powierzchnie po obu stronach (barwa roznicy inna niz w probkach) odpadaja.
procedure TShadowRemover.MeasureBorder(AHalf: Double);
var
  DIn, DOut, Flat, Soft: TArray<Single>;
  Pts: TArray<Integer>;
  I, J, K, C, X, Y, N, Rad, Step, AX, AY, BX, BY, SX, SY: Integer;
  GX, GY, L, Off, T, TT, E, EE, UU, Q: Double;
  U: array[0..2] of Double;
begin
  Distance(0, DIn);
  Distance(1, DOut);
  N := FSW * FSH;
  SetLength(Flat, N);
  for I := 0 to N - 1 do
    Flat[I] := FM[I];
  BlurPlane(Flat, 0, 1, 3, Soft);
  Rad := EnsureRange(Trunc(AHalf * 0.6), 3, 9);
  Off := AHalf + Rad;
  SetLength(Pts, N);
  J := 0;
  for I := 0 to N - 1 do
    if (FM[I] <> 0) and (DIn[I] <= 1.5) then
    begin
      Pts[J] := I;
      J := J + 1;
    end;
  Step := Max(1, J div 400);
  K := 0;
  while K < J do
  begin
    I := Pts[K];
    K := K + Step;
    X := I mod FSW;
    Y := I div FSW;
    if (X < 5) or (Y < 5) or (X >= FSW - 5) or (Y >= FSH - 5) then Continue;
    // przy linii granicznej brzeg wyznaczyl uzytkownik, a nie swiatlo
    if (FWall[I] <> 0) or (FWall[I - 4] <> 0) or (FWall[I + 4] <> 0) or
       (FWall[I - 4 * FSW] <> 0) or (FWall[I + 4 * FSW] <> 0) then Continue;
    GX := 0.5 * (Soft[I + 1] - Soft[I - 1]);
    GY := 0.5 * (Soft[I + FSW] - Soft[I - FSW]);
    L := Sqrt(GX * GX + GY * GY);
    if L < 0.0001 then Continue;
    GX := GX / L * Off;
    GY := GY / L * Off;
    if (Min(X - Abs(GX), Y - Abs(GY)) < Rad) or
       (X + Abs(GX) >= FSW - Rad) or (Y + Abs(GY) >= FSH - Rad) then Continue;
    AX := Trunc(X + GX);
    AY := Trunc(Y + GY);
    BX := Trunc(X - GX);
    BY := Trunc(Y - GY);
    if (DIn[AY * FSW + AX] < AHalf) or (DOut[BY * FSW + BX] < AHalf) then Continue;
    for C := 0 to 2 do
      U[C] := PatchLog(BX, BY, Rad, C) - PatchLog(AX, AY, Rad, C);
    EE := 1.0E9;
    TT := 0;
    for SX := 0 to FPairN - 1 do
    begin
      UU := 0;
      T := 0;
      for C := 0 to 2 do
      begin
        UU := UU + Sqr(FPairU[SX * 3 + C]);
        T := T + U[C] * FPairU[SX * 3 + C];
      end;
      T := T / UU;
      E := 0;
      for C := 0 to 2 do
        E := E + Sqr(U[C] - T * FPairU[SX * 3 + C]);
      E := E / UU;
      if E < EE then
      begin
        EE := E;
        TT := T;
      end;
    end;
    if (TT <= 0.3) or (TT >= 1.5) or (EE >= 0.09) then Continue;
    Q := cBorderHold * Exp(-EE / 0.0225);
    for SY := AY - Rad to AY + Rad do
      for SX := AX - Rad to AX + Rad do
      begin
        I := SY * FSW + SX;
        for C := 0 to 2 do
          FWant[I * 3 + C] := (FWant[I * 3 + C] * FHold[I] + (U[C] - FMid[C]) * Q) /
            (FHold[I] + Q);
        FHold[I] := FHold[I] + Q;
      end;
  end;
end;

procedure TShadowRemover.GainPlanes(ALo, AHi: Integer);
var
  Rhs, X: TArray<Double>;
  C, I, N: Integer;
begin
  N := FSW * FSH;
  for C := ALo to AHi do
  begin
    SetLength(Rhs, N);
    for I := 0 to N - 1 do
      Rhs[I] := FHold[I] * FWant[I * 3 + C];
    if SolveGrid(Rhs, X) then
      for I := 0 to N - 1 do
        FSGain[I * 3 + C] := EnsureRange(Exp(-(X[I] + FMid[C])), 0.005, 1.0);
  end;
end;

// Sila z par i z brzegu rozlana po podobnym tle; mur i bruk osobno.
function TShadowRemover.SpreadGain(AHalf: Double): Boolean;
var
  Pl: TArray<Single>;
  U: array[0..2] of Double;
  I, C, K, N, X, Y, PX, PY: Integer;
  T: Double;
begin
  N := FSW * FSH;
  FHold := nil;
  FWant := nil;
  SetLength(FHold, N);
  SetLength(FWant, N * 3);
  SetLength(FCalm, N * 3);
  for I := 0 to N - 1 do
    FHold[I] := 0.0000001;
  MeasureBorder(AHalf);
  if IsCancelled then Exit(False);
  for K := 0 to FPairN - 1 do
  begin
    PX := Trunc(FPairs[K * 4 + 2]);
    PY := Trunc(FPairs[K * 4 + 3]);
    for C := 0 to 2 do
      U[C] := PatchLog(Trunc(FPairs[K * 4]), Trunc(FPairs[K * 4 + 1]), 6, C) -
        PatchLog(PX, PY, 6, C) - FMid[C];
    for Y := Max(0, PY - 6) to Min(FSH - 1, PY + 6) do
      for X := Max(0, PX - 6) to Min(FSW - 1, PX + 6) do
        if Sqr(X - PX) + Sqr(Y - PY) <= 36 then
        begin
          I := Y * FSW + X;
          FHold[I] := cPairHold;
          for C := 0 to 2 do
            FWant[I * 3 + C] := U[C];
        end;
  end;
  for C := 0 to 2 do
  begin
    BlurPlane(FLog, C, 3, 2, Pl);
    for I := 0 to N - 1 do
      FCalm[I * 3 + C] := Pl[I];
  end;
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
    begin
      I := Y * FSW + X;
      T := 0;
      for C := 0 to 2 do
        T := Max(T, Abs(1.0 * FCalm[(Y * FSW + Min(FSW - 1, X + 2)) * 3 + C] -
          FCalm[(Y * FSW + Max(0, X - 1)) * 3 + C]));
      FWX[I] := 0;
      if X < FSW - 1 then
        if (FM[I] <> 0) and (FM[I + 1] <> 0) then
          FWX[I] := 1 / (1 + Sqr(Sqr(T / 0.12))) + 0.003;
      T := 0;
      for C := 0 to 2 do
        T := Max(T, Abs(1.0 * FCalm[(Min(FSH - 1, Y + 2) * FSW + X) * 3 + C] -
          FCalm[(Max(0, Y - 1) * FSW + X) * 3 + C]));
      FWY[I] := 0;
      if Y < FSH - 1 then
        if (FM[I] <> 0) and (FM[I + FSW] <> 0) then
          FWY[I] := 1 / (1 + Sqr(Sqr(T / 0.12))) + 0.003;
    end;
  FCalm := nil;
  // poza cieniem nie liczy sie nic, wartosc przychodzi potem z brzegu
  for I := 0 to N - 1 do
    if FM[I] = 0 then
    begin
      FHold[I] := 1;
      for C := 0 to 2 do
        FWant[I * 3 + C] := 0;
    end;
  SetLength(FSGain, N * 3);
  ParFor(3, 1, GainPlanes);
  FillOutside;
  FHold := nil;
  FWant := nil;
  Result := not IsCancelled;
end;

// Polcien wychodzi poza mape: tam g z najblizszego punktu cienia. Dwa
// przejscia, w kazdym najkrotsza droga przez juz odwiedzonych sasiadow.
procedure TShadowRemover.FillOutside;
var
  D: TArray<Integer>;
  X, Y, C, I, J, K, Pass, Dir, SX, SY, Cost, Best, From: Integer;
begin
  SetLength(D, FSW * FSH);
  for I := 0 to FSW * FSH - 1 do
    if FM[I] = 0 then D[I] := 1000000;
  for Pass := 0 to 1 do
  begin
    Dir := 1 - 2 * Pass;
    for K := 0 to FSW * FSH - 1 do
    begin
      I := K;
      if Pass = 1 then I := FSW * FSH - 1 - K;
      if D[I] = 0 then Continue;
      X := I mod FSW;
      Y := I div FSW;
      Best := D[I];
      From := -1;
      for J := 0 to 3 do
      begin
        SX := X - Dir;
        SY := Y;
        Cost := 3;
        if J > 0 then
        begin
          SX := X + J - 2;
          SY := Y - Dir;
          if J <> 2 then Cost := 4;
        end;
        if (SX < 0) or (SY < 0) or (SX >= FSW) or (SY >= FSH) then Continue;
        if D[SY * FSW + SX] + Cost < Best then
        begin
          Best := D[SY * FSW + SX] + Cost;
          From := SY * FSW + SX;
        end;
      end;
      if From < 0 then Continue;
      D[I] := Best;
      for C := 0 to 2 do
        FSGain[I * 3 + C] := FSGain[From * 3 + C];
    end;
  end;
end;

// g w wielkosci zmniejszonego wycinka (najblizszy punkt siatki)
procedure TShadowRemover.TakeSampleGain;
var
  X, Y, C, I, SX, SY: Integer;
begin
  for Y := 0 to FH - 1 do
  begin
    SY := Min(FSH - 1, Trunc((FTop + (Y + 0.5) * FCH / FH) * FSH / FFullH));
    for X := 0 to FW - 1 do
    begin
      SX := Min(FSW - 1, Trunc((FLeft + (X + 0.5) * FCW / FW) * FSW / FFullW));
      I := SY * FSW + SX;
      for C := 0 to 2 do
        FGain[(Y * FW + X) * 3 + C] := FSGain[I * 3 + C];
    end;
  end;
end;

function TShadowRemover.SetSamples(const APairs, ALine: TArray<Double>;
  AReach, AHalf: Double; const ACancel: TShadowCancel): TShadowResult;
var
  I, K, C, M: Integer;
  Sum: Double;
begin
  FCancel := ACancel;
  FSampled := True;
  FMap := nil;
  M := Max(FFullW, FFullH);
  if (FFullW < 16) or (FFullH < 16) then Exit(srTooLittleLight);
  if M <= cMapSide then
  begin
    FSW := FFullW;
    FSH := FFullH;
  end
  else
  begin
    FSW := Max(8, Round(1.0 * FFullW * cMapSide / M));
    FSH := Max(8, Round(1.0 * FFullH * cMapSide / M));
  end;
  // kopia 480 px tymi samymi procedurami co wycinek
  BuildTables;
  FLeft := 0;
  FTop := 0;
  FCW := FFullW;
  FCH := FFullH;
  FBase := FFull;
  FPaint := nil;
  SetLength(FPaint, FCW * FCH);
  FW := FSW;
  FH := FSH;
  FMedRad := 2;
  FNear := nil;
  SetLength(FSmall, FW * FH * 3);
  SetLength(FSoft, FW * FH * 3);
  SetLength(FM, FW * FH);
  ParFor(FH, 8, ShrinkRows);
  ParFor(FH, 4, MedianRows);
  SetLength(FLog, FW * FH * 3);
  for I := 0 to High(FLog) do
    FLog[I] := Ln(FSoft[I] + 0.004);

  // pary: swiatlo musi byc jasniejsze od cienia
  K := Length(APairs) div 4;
  SetLength(FPairs, K * 4);
  SetLength(FPairU, K * 3);
  FPairN := 0;
  FMid := nil;
  SetLength(FMid, 3);
  for I := 0 to K - 1 do
  begin
    for C := 0 to 1 do
    begin
      FPairs[FPairN * 4 + C * 2] :=
        EnsureRange(APairs[I * 4 + C * 2] * FSW / FFullW, 0.0, FSW - 1.0);
      FPairs[FPairN * 4 + C * 2 + 1] :=
        EnsureRange(APairs[I * 4 + C * 2 + 1] * FSH / FFullH, 0.0, FSH - 1.0);
    end;
    Sum := 0;
    for C := 0 to 2 do
    begin
      FPairU[FPairN * 3 + C] :=
        PatchLog(Trunc(FPairs[FPairN * 4]), Trunc(FPairs[FPairN * 4 + 1]), 4, C) -
        PatchLog(Trunc(FPairs[FPairN * 4 + 2]), Trunc(FPairs[FPairN * 4 + 3]), 4, C);
      Sum := Sum + FPairU[FPairN * 3 + C];
    end;
    if Sum < cMinPair then Continue;
    for C := 0 to 2 do
      FMid[C] := FMid[C] + FPairU[FPairN * 3 + C];
    FPairN := FPairN + 1;
  end;
  if FPairN = 0 then Exit(srBadSamples);
  for C := 0 to 2 do
    FMid[C] := FMid[C] / FPairN;
  if IsCancelled then Exit(srCancelled);
  DrawWall(ALine);
  if not BuildMap then
  begin
    FMap := nil;
    Exit(srCancelled);
  end;
  Result := RecomputeSamples(AReach, AHalf, ACancel);
end;

function TShadowRemover.RecomputeSamples(AReach, AHalf: Double;
  const ACancel: TShadowCancel): TShadowResult;
var
  X, Y, X0, X1, Y0, Y1, I, SX, SY, SX1, SY1, Margin: Integer;
  PX, PY, V: Double;
begin
  FCancel := ACancel;
  if FMap = nil then Exit(srCancelled);
  FReach := AReach;
  FW := FSW;
  FH := FSH;
  CutMap(AReach);
  X0 := FSW; X1 := -1;
  Y0 := FSH; Y1 := -1;
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
      if FM[Y * FSW + X] <> 0 then
      begin
        X0 := Min(X0, X); X1 := Max(X1, X);
        Y0 := Min(Y0, Y); Y1 := Max(Y1, Y);
      end;
  if X1 < X0 then Exit(srNothingPainted);
  if not SpreadGain(Max(2.0, AHalf * FSW / FFullW)) then Exit(srCancelled);

  // wycinek pelnej wielkosci i zamalowanie z mapy
  X0 := Integer(Int64(X0) * FFullW div FSW);
  X1 := Integer(Int64(X1 + 1) * FFullW div FSW);
  Y0 := Integer(Int64(Y0) * FFullH div FSH);
  Y1 := Integer(Int64(Y1 + 1) * FFullH div FSH);
  Margin := Round(Max(3 * AHalf, 0.25 * Max(X1 - X0, Y1 - Y0))) + 8;
  FLeft := Max(0, X0 - Margin);
  FTop := Max(0, Y0 - Margin);
  FCW := Min(FFullW, X1 + Margin) - FLeft;
  FCH := Min(FFullH, Y1 + Margin) - FTop;
  FBase := nil;
  FPaint := nil;
  SetLength(FBase, FCW * FCH);
  SetLength(FPaint, FCW * FCH);
  for Y := 0 to FCH - 1 do
  begin
    PY := EnsureRange((FTop + Y + 0.5) * FSH / FFullH - 0.5, 0.0, FSH - 1.0);
    SY := Trunc(PY);
    SY1 := Min(FSH - 1, SY + 1);
    PY := PY - SY;
    for X := 0 to FCW - 1 do
    begin
      I := Y * FCW + X;
      FBase[I] := FFull[(FTop + Y) * FFullW + FLeft + X];
      PX := EnsureRange((FLeft + X + 0.5) * FSW / FFullW - 0.5, 0.0, FSW - 1.0);
      SX := Trunc(PX);
      SX1 := Min(FSW - 1, SX + 1);
      PX := PX - SX;
      V := (FM[SY * FSW + SX] * (1 - PX) + FM[SY * FSW + SX1] * PX) * (1 - PY) +
        (FM[SY1 * FSW + SX] * (1 - PX) + FM[SY1 * FSW + SX1] * PX) * PY;
      if V > 0.5 then FPaint[I] := 1;
    end;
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

// Jeden piksel po rozjasnieniu, liniowo: m szesciennie, g liniowo ze
// zmniejszonych tablic. Bez zmiany, gdy nie ma w nim cienia.
procedure TShadowRemover.ShadePixel(X, Y: Integer; out R, G, B, M: Double);
var
  IX, IY, X0, X1, X2, X3, R0, R1, R2, R3, I: Integer;
  PX, PY, G0, G1: Double;
  WY0, WY1, WY2, WY3, WX0, WX1, WX2, WX3: Double;
begin
  I := Y * FCW + X;
  R := FLin[FBase[I].R];
  G := FLin[FBase[I].G];
  B := FLin[FBase[I].B];
  PY := (Y + 0.5) * FH / FCH - 0.5;
  IY := Trunc(PY + 1) - 1;
  PX := (X + 0.5) * FW / FCW - 0.5;
  IX := Trunc(PX + 1) - 1;
  R0 := EnsureRange(IY - 1, 0, FH - 1) * FW;
  R1 := EnsureRange(IY, 0, FH - 1) * FW;
  R2 := EnsureRange(IY + 1, 0, FH - 1) * FW;
  R3 := EnsureRange(IY + 2, 0, FH - 1) * FW;
  X0 := EnsureRange(IX - 1, 0, FW - 1);
  X1 := EnsureRange(IX, 0, FW - 1);
  X2 := EnsureRange(IX + 1, 0, FW - 1);
  X3 := EnsureRange(IX + 2, 0, FW - 1);
  CubicWeights(PY - IY, WY0, WY1, WY2, WY3);
  CubicWeights(PX - IX, WX0, WX1, WX2, WX3);
  M := WY0 * (WX0 * FAlpha[R0 + X0] + WX1 * FAlpha[R0 + X1] +
         WX2 * FAlpha[R0 + X2] + WX3 * FAlpha[R0 + X3]) +
       WY1 * (WX0 * FAlpha[R1 + X0] + WX1 * FAlpha[R1 + X1] +
         WX2 * FAlpha[R1 + X2] + WX3 * FAlpha[R1 + X3]) +
       WY2 * (WX0 * FAlpha[R2 + X0] + WX1 * FAlpha[R2 + X1] +
         WX2 * FAlpha[R2 + X2] + WX3 * FAlpha[R2 + X3]) +
       WY3 * (WX0 * FAlpha[R3 + X0] + WX1 * FAlpha[R3 + X1] +
         WX2 * FAlpha[R3 + X2] + WX3 * FAlpha[R3 + X3]);
  M := Min(1.0, M);
  if M <= 0.0005 then Exit;
  PX := Max(0.0, (X + 0.5) * FGW / FCW - 0.5);
  PY := Max(0.0, (Y + 0.5) * FGH / FCH - 0.5);
  X0 := Min(FGW - 1, Trunc(PX));
  X1 := Min(FGW - 1, X0 + 1);
  R0 := Min(FGH - 1, Trunc(PY));
  R1 := Min(FGH - 1, R0 + 1) * FGW;
  PX := PX - X0;
  PY := PY - R0;
  R0 := R0 * FGW;
  X2 := (R1 + X0) * 3;
  X3 := (R1 + X1) * 3;
  X0 := (R0 + X0) * 3;
  X1 := (R0 + X1) * 3;
  G0 := FGain[X0] + (FGain[X1] - FGain[X0]) * PX;
  G1 := FGain[X2] + (FGain[X3] - FGain[X2]) * PX;
  R := R / Max(0.001, 1 - M * (1 - G0 - (G1 - G0) * PY));
  G0 := FGain[X0 + 1] + (FGain[X1 + 1] - FGain[X0 + 1]) * PX;
  G1 := FGain[X2 + 1] + (FGain[X3 + 1] - FGain[X2 + 1]) * PX;
  G := G / Max(0.001, 1 - M * (1 - G0 - (G1 - G0) * PY));
  G0 := FGain[X0 + 2] + (FGain[X1 + 2] - FGain[X0 + 2]) * PX;
  G1 := FGain[X2 + 2] + (FGain[X3 + 2] - FGain[X2 + 2]) * PX;
  B := B / Max(0.001, 1 - M * (1 - G0 - (G1 - G0) * PY));
end;

// Odleglosc piksela od brzegu w przedzialach siatki; dodatnia w cieniu.
function TShadowRemover.DistAt(X, Y: Integer): Double;
var
  X0, X1, Y0, Y1: Integer;
  PX, PY: Double;
begin
  PX := Max(0.0, (X + 0.5) * FW / FCW - 0.5);
  PY := Max(0.0, (Y + 0.5) * FH / FCH - 0.5);
  X0 := Min(FW - 1, Trunc(PX));
  X1 := Min(FW - 1, X0 + 1);
  Y0 := Min(FH - 1, Trunc(PY));
  Y1 := Min(FH - 1, Y0 + 1);
  PX := PX - X0;
  PY := PY - Y0;
  Y0 := Y0 * FW;
  Y1 := Y1 * FW;
  Result := ((FDist[Y0 + X0] * (1 - PX) + FDist[Y0 + X1] * PX) * (1 - PY) +
    (FDist[Y1 + X0] * (1 - PX) + FDist[Y1 + X1] * PX) * PY) / FUnit;
end;

// Jeden wiersz oczek siatki = cCell wierszy zdjecia: watki sie nie spotykaja.
procedure TShadowRemover.EdgeRows(ALo, AHi: Integer);
var
  L, X, Y, K: Integer;
  D, R, G, B, W: Double;
begin
  for L := ALo to AHi do
    for Y := L * cCell to Min(FCH, (L + 1) * cCell) - 1 do
      for X := 0 to FCW - 1 do
      begin
        D := DistAt(X, Y);
        if Abs(D) > cHalfBins + 0.49 then Continue;
        // miekki brzeg: na koncach siatki nadal polcien
        if Abs(D) > 6 then
        begin
          R := FAlpha[Min(FH - 1, Integer(Int64(Y) * FH div FCH)) * FW +
            Min(FW - 1, Integer(Int64(X) * FW div FCW))];
          K := (L * FEW + X div cCell) * 2;
          FEnds[K] := FEnds[K] + 1;
          if (R > 0.1) and (R < 0.9) then FEnds[K + 1] := FEnds[K + 1] + 1;
        end;
        FinalPixel(X, Y, R, G, B, W);
        K := ((L * FEW + X div cCell) * cEdgeBins + Round(D) + cHalfBins) * 4;
        FEdgeSum[K] := FEdgeSum[K] + Ln(Min(1.0, R) + 0.002);
        FEdgeSum[K + 1] := FEdgeSum[K + 1] + Ln(Min(1.0, G) + 0.002);
        FEdgeSum[K + 2] := FEdgeSum[K + 2] + Ln(Min(1.0, B) + 0.002);
        FEdgeSum[K + 3] := FEdgeSum[K + 3] + 1;
      end;
end;

// Odleglosc od brzegu i szerokosc przedzialu siatki obwodki.
procedure TShadowRemover.MeasureDist;
var
  DIn, DOut: TArray<Single>;
  I, K: Integer;
  T, W, V, Half: Double;
  Prof: array[0..99] of Double;
begin
  FDist := nil;
  for I := 0 to FW * FH - 1 do
    FM[I] := Ord(FAlpha[I] >= 0.5);
  Distance(0, DIn);
  Distance(1, DOut);
  SetLength(FDist, FW * FH);
  T := 1.0 * FCW / FW;
  for I := 0 to FW * FH - 1 do
    if FM[I] <> 0 then
      FDist[I] := (DIn[I] - 0.5) * T
    else
      FDist[I] := (0.5 - DOut[I]) * T;
  FUnit := Max(1.0, T);
  // miekki brzeg: przedzial szerszy, zeby konce siatki wyszly poza polcien
  for K := 0 to 99 do
    Prof[K] := 0;
  Half := 0;
  W := Max(FCW, FCH) / 90;
  for I := 0 to FW * FH - 1 do
    if (FAlpha[I] > 0.12) and (FAlpha[I] < 0.88) and (Abs(FDist[I]) < 3 * W) then
    begin
      K := Min(99, Trunc(Abs(FDist[I]) / W * 33));
      Prof[K] := Prof[K] + 1;
      Half := Half + 1;
    end;
  K := 0;
  V := 0;
  while (K < 99) and (V + Prof[K] < 0.65 * Half) do
  begin
    V := V + Prof[K];
    K := K + 1;
  end;
  if Half > 0 then
    FUnit := Max(FUnit, Min(W * 2, (K + 1) / 33 * W * 2) / 6);
end;

// Srednia jasnosc wzdluz krawedzi w zaleznosci od odleglosci od niej powinna
// przechodzic rowno z jednej strony na druga. Co odstaje, to obwodka; w FEdge
// zostaje poprawka logarytmu.
procedure TShadowRemover.MeasureEdge(ARad: Integer);
var
  Sum: TArray<Double>;
  I, X, Y, DX, DY, B, C, K, Q: Integer;
  W, NIn, NOut, T, V, Same, Ends, Half: Double;
  Prof: array[0..99] of Double;
  LIn, LOut: array[0..2] of Double;
begin
  FEdgeSum := nil;
  if FEdge = nil then MeasureDist;
  FEW := (FCW - 1) div cCell + 1;
  FEH := (FCH - 1) div cCell + 1;
  SetLength(FEdgeSum, FEW * FEH * cEdgeBins * 4);
  FEnds := nil;
  SetLength(FEnds, FEW * FEH * 2);
  ParFor(FEH, 1, EdgeRows);
  SetLength(Sum, FEW * FEH * cEdgeBins * 4);
  for Y := 0 to FEH - 1 do
    for X := 0 to FEW - 1 do
    begin
      for K := 0 to 99 do
        Prof[K] := 0;
      Ends := 0;
      Half := 0;
      for DY := -ARad to ARad do
        for DX := -ARad to ARad do
        begin
          if (X + DX < 0) or (Y + DY < 0) or (X + DX >= FEW) or (Y + DY >= FEH) then
            Continue;
          W := (3 - Abs(DX)) * (3 - Abs(DY));
          Q := ((Y + DY) * FEW + X + DX) * 2;
          Ends := Ends + W * FEnds[Q];
          Half := Half + W * FEnds[Q + 1];
          Q := Q div 2 * cEdgeBins * 4;
          for K := 0 to 99 do
            Prof[K] := Prof[K] + W * FEdgeSum[Q + K];
        end;
      NIn := 0;
      NOut := 0;
      for C := 0 to 2 do
      begin
        LIn[C] := 0;
        LOut[C] := 0;
      end;
      for B := 0 to 3 do
      begin
        K := B * 4;
        Q := (cEdgeBins - 1 - B) * 4;
        NOut := NOut + Prof[K + 3];
        NIn := NIn + Prof[Q + 3];
        for C := 0 to 2 do
        begin
          LOut[C] := LOut[C] + Prof[K + C];
          LIn[C] := LIn[C] + Prof[Q + C];
        end;
      end;
      if (NIn < 200) or (NOut < 200) or (Half > 0.3 * Ends) then Continue;
      // rozne przedmioty po obu stronach (but i chodnik): bez poprawki
      Same := 1;
      for C := 0 to 2 do
        Same := Min(Same, 1 - (Abs(LIn[C] / NIn - LOut[C] / NOut) - 0.25) / 0.35);
      if Same <= 0 then Continue;
      for B := 0 to cEdgeBins - 1 do
      begin
        K := B * 4;
        if Prof[K + 3] < 50 then Continue;
        T := B / (cEdgeBins - 1);
        // pelna poprawka do 7 przedzialow od brzegu, od 9 zadna
        W := Same * Min(1.0, Max(0.0, (9 - Abs(B - cHalfBins)) / 2));
        Q := ((Y * FEW + X) * cEdgeBins + B) * 4;
        for C := 0 to 2 do
        begin
          V := LOut[C] / NOut * (1 - T) + LIn[C] / NIn * T - Prof[K + C] / Prof[K + 3];
          Sum[Q + C] := W * Min(1.0, Max(-1.0, V));
        end;
      end;
    end;
  if FEdge <> nil then
    for I := 0 to High(Sum) do
      Sum[I] := Sum[I] + FEdge[I];
  FEdge := Sum;
  FEdgeSum := nil;
  FEnds := nil;
end;

// Wartosc siatki miedzy oczkami; PX, PY w oczkach.
function TShadowRemover.GridAt(const A: TArray<Single>; AW, AH, AChans,
  AChan: Integer; PX, PY: Double): Double;
var
  X0, X1, Y0, Y1: Integer;
  TX, TY: Double;
begin
  TX := Max(0.0, PX - 0.5);
  TY := Max(0.0, PY - 0.5);
  X0 := Min(AW - 1, Trunc(TX));
  Y0 := Min(AH - 1, Trunc(TY));
  X1 := Min(AW - 1, X0 + 1);
  Y1 := Min(AH - 1, Y0 + 1);
  TX := TX - X0;
  TY := TY - Y0;
  Result := (A[(Y0 * AW + X0) * AChans + AChan] * (1 - TX) +
    A[(Y0 * AW + X1) * AChans + AChan] * TX) * (1 - TY) +
    (A[(Y1 * AW + X0) * AChans + AChan] * (1 - TX) +
    A[(Y1 * AW + X1) * AChans + AChan] * TX) * TY;
end;

// Kwadraty na zmniejszonym wycinku: najpierw odpada ciemny material, ktory nie
// jest cieniem, potem dochodza pominiete dalsze czesci cienia.
procedure TShadowRemover.FixAlpha;
var
  S, W, H, N, I, J, K, C, X, Y, SX, SY, Dir, R, DX, DY, Q, Cnt, Tot, Good, Head,
    Tail, Pass, Steps, BX, BY: Integer;
  L, Med, KP, Soft: TArray<Single>;
  M: TArray<Double>;
  Lab, Queue, Size: TArray<Integer>;
  Keep, Core, Wall, Grown, Lit, Fresh: TBytes;
  V: array[0..8] of Double;
  G, D, MD, LS, CS: array[0..2] of Double;
  QA: TArray<Double>;
  T, A, GL, Dev, Sum, Sq, Pr, PrN, WL, WC, F: Double;
  Any, Fits: Boolean;
begin
  S := Max(3, Round(Max(FW, FH) / 250));
  W := (FW - 1) div S + 1;
  H := (FH - 1) div S + 1;
  N := W * H;
  SetLength(L, N * 3);
  SetLength(M, N);
  SetLength(KP, N);
  for C := 0 to 2 do
    G[C] := 0;
  Cnt := 0;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      K := 0;
      for SY := Y * S to Min(FH, (Y + 1) * S) - 1 do
        for SX := X * S to Min(FW, (X + 1) * S) - 1 do
        begin
          J := SY * FW + SX;
          for C := 0 to 2 do
            L[I * 3 + C] := L[I * 3 + C] + Ln(FSmall[J * 3 + C] + 0.003);
          M[I] := M[I] + FAlpha[J];
          K := K + 1;
        end;
      for C := 0 to 2 do
        L[I * 3 + C] := L[I * 3 + C] / K;
      M[I] := M[I] / K;
      if M[I] < 0.9 then Continue;
      SX := Min(FGW - 1, (X * S + S div 2) * FGW div FW);
      SY := Min(FGH - 1, (Y * S + S div 2) * FGH div FH);
      for C := 0 to 2 do
        G[C] := G[C] - Ln(Max(0.01, 1.0 * FGain[(SY * FGW + SX) * 3 + C]));
      Cnt := Cnt + 1;
    end;
  if Cnt = 0 then Exit;
  GL := 0;
  for C := 0 to 2 do
  begin
    G[C] := G[C] / Cnt;
    GL := GL + G[C] / 3;
  end;
  if GL < 0.1 then Exit;
  // mediana 3 x 3
  SetLength(Med, N * 3);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      for C := 0 to 2 do
      begin
        K := 0;
        for DY := -1 to 1 do
          for DX := -1 to 1 do
          begin
            T := L[(EnsureRange(Y + DY, 0, H - 1) * W + EnsureRange(X + DX, 0, W - 1)) * 3 + C];
            J := K;
            while J > 0 do
            begin
              if V[J - 1] <= T then Break;
              V[J] := V[J - 1];
              J := J - 1;
            end;
            V[J] := T;
            K := K + 1;
          end;
        Med[(Y * W + X) * 3 + C] := V[4];
      end;
  // linia graniczna
  SetLength(Wall, N);
  for Y := 0 to FSH - 1 do
    for X := 0 to FSW - 1 do
      if FWall[Y * FSW + X] <> 0 then
      begin
        BX := Trunc(((X + 0.5) * FFullW / FSW - FLeft) * FW / FCW / S);
        BY := Trunc(((Y + 0.5) * FFullH / FSH - FTop) * FH / FCH / S);
        if (BX >= 0) and (BY >= 0) and (BX < W) and (BY < H) then
          Wall[BY * W + BX] := 1;
      end;
  SetLength(Lit, N);
  for I := 0 to N - 1 do
    Lit[I] := Ord(M[I] < 0.12);
  // fragmenty: sasiednie kwadraty cienia o podobnej barwie
  SetLength(Lab, N);
  SetLength(Queue, N);
  SetLength(Size, N + 1);
  SetLength(Keep, N + 1);
  SetLength(QA, W * H * 12 * 3);
  Cnt := 0;
  Any := False;
  for I := 0 to N - 1 do
  begin
    if (M[I] <= 0.5) or (Lab[I] <> 0) then Continue;
    Cnt := Cnt + 1;
    Lab[I] := Cnt;
    Keep[Cnt] := 1;
    Head := 0;
    Tail := 1;
    Queue[0] := I;
    while Head < Tail do
    begin
      J := Queue[Head];
      Head := Head + 1;
      for Dir := 0 to 3 do
      begin
        DX := 0;
        DY := 0;
        if Dir = 0 then DX := 1;
        if Dir = 1 then DX := -1;
        if Dir = 2 then DY := 1;
        if Dir = 3 then DY := -1;
        X := J mod W + DX;
        Y := J div W + DY;
        if (X < 0) or (Y < 0) or (X >= W) or (Y >= H) then Continue;
        K := Y * W + X;
        if (M[K] <= 0.5) or (Lab[K] <> 0) then Continue;
        A := 0;
        for C := 0 to 2 do
        begin
          D[C] := Med[K * 3 + C] - Med[J * 3 + C];
          A := A + D[C] / 3;
        end;
        Dev := Max(Abs(D[0] - A), Max(Abs(D[1] - A), Abs(D[2] - A)));
        if (Abs(A) >= 0.22) or (Dev >= 0.07) then Continue;
        Lab[K] := Cnt;
        Queue[Tail] := K;
        Tail := Tail + 1;
      end;
    end;
    Size[Cnt] := Tail;
    if Tail < 8 then Continue;
    // roznica przez brzeg fragmentu
    Tot := 0;
    Good := 0;
    Sum := 0;
    Sq := 0;
    for Q := 0 to Tail - 1 do
      for Dir := 0 to 3 do
      begin
        DX := 0;
        DY := 0;
        if Dir = 0 then DX := 1;
        if Dir = 1 then DX := -1;
        if Dir = 2 then DY := 1;
        if Dir = 3 then DY := -1;
        X := Queue[Q] mod W;
        Y := Queue[Q] div W;
        if (X + DX >= 0) and (X + DX < W) and (Y + DY >= 0) and (Y + DY < H) then
          if Lab[(Y + DY) * W + X + DX] = Cnt then Continue;
        if (X - DX < 0) or (X - DX >= W) or (Y - DY < 0) or (Y - DY >= H) then Continue;
        J := (Y - DY) * W + X - DX;
        for R := 3 to 5 do
        begin
          BX := X + DX * R;
          BY := Y + DY * R;
          if (BX < 0) or (BY < 0) or (BX >= W) or (BY >= H) then Continue;
          K := BY * W + BX;
          if Lit[K] = 0 then Continue;
          A := 0;
          for C := 0 to 2 do
          begin
            D[C] := L[K * 3 + C] - L[J * 3 + C];
            A := A + D[C] / 3;
            QA[C * N * 12 + Tot] := D[C];
          end;
          Dev := 0;
          for C := 0 to 2 do
            Dev := Max(Dev, Abs(D[C] - A - G[C] + GL));
          if (Dev < 0.1) and (Abs(A - GL) < 0.4) then Good := Good + 1;
          Sum := Sum + A;
          Sq := Sq + A * A;
          Tot := Tot + 1;
        end;
      end;
    // odpada tylko duzy, jednolity material
    if (Tot < 100) or (Good >= 0.12 * Tot) then Continue;
    if Sqrt(Max(0.0, Sq / Tot - Sqr(Sum / Tot))) >= 0.3 then Continue;
    A := 0;
    for C := 0 to 2 do
    begin
      MD[C] := MedianOf(Copy(QA, C * N * 12, Tot), Tot);
      A := A + MD[C] / 3;
    end;
    Pr := 0;
    PrN := 0.0001;
    for C := 0 to 2 do
    begin
      Pr := Pr + (MD[C] - A) * (G[C] - GL);
      PrN := PrN + Sqr(G[C] - GL);
    end;
    if (Pr / PrN < 0.25) or (A > 1.5 * GL) then
    begin
      Keep[Cnt] := 0;
      Any := True;
    end;
  end;
  // klikniety cien zawsze zostaje
  for I := 0 to FPairN - 1 do
  begin
    BX := Trunc(((FPairs[I * 4 + 2] + 0.5) * FFullW / FSW - FLeft) * FW / FCW / S);
    BY := Trunc(((FPairs[I * 4 + 3] + 0.5) * FFullH / FSH - FTop) * FH / FCH / S);
    if (BX >= 0) and (BY >= 0) and (BX < W) and (BY < H) then
      Keep[Lab[BY * W + BX]] := 1;
  end;
  for I := 0 to N - 1 do
    KP[I] := 1;
  if Any then
  begin
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        I := Y * W + X;
        K := Lab[I];
        if K > 0 then
          if Size[K] >= 8 then
          begin
            KP[I] := Keep[K];
            Continue;
          end;
        // drobny kawalek i brzeg ida za najblizszym duzym
        R := 3;
        if K > 0 then R := 12;
        J := 1000000;
        for DY := -R to R do
          for DX := -R to R do
          begin
            if (X + DX < 0) or (Y + DY < 0) or (X + DX >= W) or (Y + DY >= H) then Continue;
            Q := Lab[(Y + DY) * W + X + DX];
            if Q = 0 then Continue;
            if (Size[Q] >= 8) and (DX * DX + DY * DY < J) then
            begin
              J := DX * DX + DY * DY;
              KP[I] := Keep[Q];
            end;
          end;
      end;
    for Y := 0 to FH - 1 do
      for X := 0 to FW - 1 do
      begin
        T := GridAt(KP, W, H, 1, 0, (X + 0.5) / S, (Y + 0.5) / S) * 2 - 0.5;
        FAlpha[Y * FW + X] := FAlpha[Y * FW + X] * EnsureRange(T, 0.0, 1.0);
      end;
  end;

  // dorastanie
  SetLength(Core, N);
  for I := 0 to N - 1 do
    Core[I] := Ord(M[I] * KP[I] > 0.75);
  SetLength(Grown, N);
  SetLength(Fresh, N);
  Steps := Round(240 * FReach * FReach);
  Any := False;
  for Pass := 1 to Steps do
  begin
    Tail := 0;
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        I := Y * W + X;
        if (Core[I] <> 0) or (Wall[I] <> 0) or (KP[I] <= 0.5) then Continue;
        Fits := False;
        if X > 0 then Fits := Core[I - 1] <> 0;
        if (X < W - 1) and not Fits then Fits := Core[I + 1] <> 0;
        if (Y > 0) and not Fits then Fits := Core[I - W] <> 0;
        if (Y < H - 1) and not Fits then Fits := Core[I + W] <> 0;
        if not Fits then Continue;
        WL := 0;
        WC := 0;
        for C := 0 to 2 do
        begin
          LS[C] := 0;
          CS[C] := 0;
        end;
        for BY := Max(0, Y - 8) to Min(H - 1, Y + 8) do
          for BX := Max(0, X - 8) to Min(W - 1, X + 8) do
          begin
            K := BY * W + BX;
            T := Sqr(BX - X) + Sqr(BY - Y);
            if Core[K] <> 0 then
            begin
              if T > 25 then Continue;
              F := Exp(-T / 8);
              WC := WC + F;
              for C := 0 to 2 do
                CS[C] := CS[C] + F * L[K * 3 + C];
            end
            else if Lit[K] <> 0 then
            begin
              F := Exp(-T / 32);
              WL := WL + F;
              for C := 0 to 2 do
                LS[C] := LS[C] + F * L[K * 3 + C];
            end;
          end;
        if (WC < 0.1) or (WL < 0.5) then Continue;
        A := 0;
        F := 0;
        for C := 0 to 2 do
        begin
          D[C] := L[I * 3 + C] - CS[C] / WC;
          A := A + D[C] / 3;
          MD[C] := LS[C] / WL - L[I * 3 + C];
          F := F + MD[C] / 3;
        end;
        if (Abs(A) >= 0.22) or (F <= 0.55 * GL) then Continue;
        Dev := 0;
        T := 0;
        for C := 0 to 2 do
        begin
          Dev := Max(Dev, Abs(D[C] - A));
          T := Max(T, Abs(MD[C] - F - G[C] + GL));
        end;
        if (Dev >= 0.07) or (T >= 0.16) then Continue;
        Queue[Tail] := I;
        Tail := Tail + 1;
      end;
    if Tail = 0 then Break;
    for Q := 0 to Tail - 1 do
    begin
      I := Queue[Q];
      Core[I] := 1;
      if M[I] >= 0.6 then Continue;
      Any := True;
      Fresh[I] := 1;
    end;
  end;
  if not Any then Exit;
  // kawalek urwany w srodku ciemnego miejsca bylby jasna latka: odpada
  Any := False;
  for I := 0 to N - 1 do
  begin
    if Fresh[I] <> 1 then Continue;
    Fresh[I] := 2;
    Head := 0;
    Tail := 1;
    Queue[0] := I;
    Tot := 0;
    Good := 0;
    while Head < Tail do
    begin
      J := Queue[Head];
      Head := Head + 1;
      for DY := -1 to 1 do
        for DX := -1 to 1 do
        begin
          X := J mod W + DX;
          Y := J div W + DY;
          if (X < 0) or (Y < 0) or (X >= W) or (Y >= H) then Continue;
          K := Y * W + X;
          if Fresh[K] = 1 then
          begin
            Fresh[K] := 2;
            Queue[Tail] := K;
            Tail := Tail + 1;
          end;
          if (Core[K] <> 0) or (Wall[K] <> 0) then Continue;
          Tot := Tot + 1;
          A := 0;
          for C := 0 to 2 do
            A := A + (L[K * 3 + C] - L[J * 3 + C]) / 3;
          if A < 0.35 * GL then Good := Good + 1;
        end;
    end;
    if Good > 0.1 * Tot then Continue;
    Any := True;
    for Q := 0 to Tail - 1 do
      for BY := Max(0, Queue[Q] div W - 3) to Min(H - 1, Queue[Q] div W + 3) do
        for BX := Max(0, Queue[Q] mod W - 3) to Min(W - 1, Queue[Q] mod W + 3) do
          if Wall[BY * W + BX] = 0 then Grown[BY * W + BX] := 1;
  end;
  if not Any then Exit;
  // granica dorosnietej czesci zanika na kilku kwadratach
  SetLength(Soft, N);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      if Wall[Y * W + X] <> 0 then Continue;
      T := 0;
      F := 0;
      for BY := Max(0, Y - 4) to Min(H - 1, Y + 4) do
        for BX := Max(0, X - 4) to Min(W - 1, X + 4) do
        begin
          A := Exp(-(Sqr(BX - X) + Sqr(BY - Y)) / 8);
          T := T + A;
          F := F + A * Grown[BY * W + BX];
        end;
      Soft[Y * W + X] := EnsureRange(F / T * 1.6 - 0.1, 0.0, 1.0);
    end;
  // m w dorosnietej czesci: ile brakuje do swiatla obok
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      WL := 0;
      Sum := 0;
      if Soft[I] > 0 then
        for BY := Max(0, Y - 8) to Min(H - 1, Y + 8) do
          for BX := Max(0, X - 8) to Min(W - 1, X + 8) do
          begin
            K := BY * W + BX;
            if (Lit[K] = 0) or (Core[K] <> 0) or (Grown[K] <> 0) then Continue;
            F := Exp(-(Sqr(BX - X) + Sqr(BY - Y)) / 24);
            WL := WL + F;
            Sum := Sum + F * (L[K * 3] + L[K * 3 + 1] + L[K * 3 + 2]) / 3;
          end;
      KP[I] := 0;
      M[I] := 0;
      if WL > 0.05 then
      begin
        KP[I] := 1;
        M[I] := Sum / WL;
      end;
    end;
  SetLength(Med, N);
  for I := 0 to N - 1 do
    Med[I] := KP[I] * M[I];
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      WL := GridAt(Soft, W, H, 1, 0, (X + 0.5) / S, (Y + 0.5) / S);
      if WL <= 0.01 then Continue;
      F := GridAt(KP, W, H, 1, 0, (X + 0.5) / S, (Y + 0.5) / S);
      if F <= 0.01 then Continue;
      T := GridAt(Med, W, H, 1, 0, (X + 0.5) / S, (Y + 0.5) / S) / F;
      A := 0;
      for DY := -3 to 3 do
        for DX := -3 to 3 do
        begin
          K := EnsureRange(Y + DY, 0, FH - 1) * FW + EnsureRange(X + DX, 0, FW - 1);
          A := A + Ln((FSmall[K * 3] + FSmall[K * 3 + 1] + FSmall[K * 3 + 2]) / 3 + 0.003);
        end;
      A := EnsureRange(((T - A / 49) / GL - 0.15) / 0.7, 0.0, 1.0) * F * WL;
      if A > FAlpha[Y * FW + X] then FAlpha[Y * FW + X] := A;
    end;
end;

procedure TShadowRemover.CellRows(ALo, AHi: Integer);
var
  X, Y, CX, CY, N: Integer;
  R, G, B, M, Sum: Double;
begin
  for CY := ALo to AHi do
    for CX := 0 to FCellW - 1 do
    begin
      Sum := 0;
      N := 0;
      for Y := CY * FCell to Min(FCH, (CY + 1) * FCell) - 1 do
        for X := CX * FCell to Min(FCW, (CX + 1) * FCell) - 1 do
        begin
          FinalPixel(X, Y, R, G, B, M);
          Sum := Sum + Ln((R + G + B) / 3 + 0.003);
          N := N + 1;
        end;
      FCells[CY * FCellW + CX] := Sum / N;
    end;
end;

// Srednia ln jasnosci po rozjasnieniu w malych oczkach: od niej liczy sie
// szczegol (kontrast).
procedure TShadowRemover.MeasureCells;
begin
  FCell := Max(3, Round(Max(FCW, FCH) / 600));
  FCellW := (FCW - 1) div FCell + 1;
  FCellH := (FCH - 1) div FCell + 1;
  FSqW := (FCW - 1) div (FCell * 4) + 1;
  FSqH := (FCH - 1) div (FCell * 4) + 1;
  FCells := nil;
  SetLength(FCells, FCellW * FCellH);
  ParFor(FCellH, 4, CellRows);
end;

procedure TShadowRemover.SquareRows(ALo, AHi: Integer);
var
  S, X, Y, QX, QY, I, N: Integer;
  R, G, B, M, D, Lo, Hi, V, SR, SG, SB, SD, SU: Double;
begin
  S := FCell * 4;
  for QY := ALo to AHi do
    for QX := 0 to FSqW - 1 do
    begin
      I := QY * FSqW + QX;
      Lo := 1;
      Hi := 0;
      for Y := QY * S * FH div FCH to Min(FH - 1, ((QY + 1) * S - 1) * FH div FCH) do
        for X := QX * S * FW div FCW to Min(FW - 1, ((QX + 1) * S - 1) * FW div FCW) do
        begin
          V := FAlpha[Y * FW + X];
          Lo := Min(Lo, V);
          Hi := Max(Hi, V);
        end;
      if Lo > 0.96 then
        FSqKind[I] := 1
      else if Hi < 0.04 then
        FSqKind[I] := 2;
      if FSqKind[I] = 0 then Continue;
      N := 0;
      SR := 0; SG := 0; SB := 0; SD := 0; SU := 0;
      for Y := QY * S to Min(FCH, (QY + 1) * S) - 1 do
        for X := QX * S to Min(FCW, (QX + 1) * S) - 1 do
        begin
          FinalPixel(X, Y, R, G, B, M);
          SR := SR + Ln(R + 0.003);
          SG := SG + Ln(G + 0.003);
          SB := SB + Ln(B + 0.003);
          D := Ln((R + G + B) / 3 + 0.003) - GridAt(FCells, FCellW, FCellH, 1, 0,
            (X + 0.5) / FCell, (Y + 0.5) / FCell);
          if D < 0 then
            SD := SD + D * D
          else
            SU := SU + D * D;
          N := N + 1;
        end;
      FSqLog[I * 3] := SR / N;
      FSqLog[I * 3 + 1] := SG / N;
      FSqLog[I * 3 + 2] := SB / N;
      FSqDark[I] := Sqrt(SD / N) + 0.01;
      FSqLight[I] := Sqrt(SU / N) + 0.01;
    end;
end;

// Kwadrat ze srodka cienia: srednia podobnych i bliskich kwadratow w swietle.
procedure TShadowRemover.MatchRange(ALo, AHi: Integer);
var
  I, J, C, X, Y: Integer;
  Best, F, V, WS, R2, A, SD, SU, Q, Sp: Double;
  D, Sum: array[0..2] of Double;
begin
  R2 := Sqr(Max(FSqW, FSqH) / 8);
  for I := ALo to AHi do
  begin
    if FSqKind[I] <> 1 then Continue;
    X := I mod FSqW;
    Y := I div FSqW;
    Best := 1.0E9;
    for J := 0 to FSqW * FSqH - 1 do
    begin
      if FSqKind[J] <> 2 then Continue;
      A := 0;
      for C := 0 to 2 do
      begin
        D[C] := FSqLog[J * 3 + C] - FSqLog[I * 3 + C];
        A := A + D[C] / 3;
      end;
      F := (Sqr(J mod FSqW - X) + Sqr(J div FSqW - Y)) / R2 + A * A / 0.36 +
        (Sqr(D[0] - A) + Sqr(D[1] - A) + Sqr(D[2] - A)) / 0.01;
      if F < Best then Best := F;
    end;
    if Best > 20 then Continue;
    WS := 0;
    SD := 0;
    SU := 0;
    Q := 0;
    Sp := 0;
    for C := 0 to 2 do
      Sum[C] := 0;
    for J := 0 to FSqW * FSqH - 1 do
    begin
      if FSqKind[J] <> 2 then Continue;
      A := 0;
      for C := 0 to 2 do
      begin
        D[C] := FSqLog[J * 3 + C] - FSqLog[I * 3 + C];
        A := A + D[C] / 3;
      end;
      F := (Sqr(J mod FSqW - X) + Sqr(J div FSqW - Y)) / R2 + A * A / 0.36 +
        (Sqr(D[0] - A) + Sqr(D[1] - A) + Sqr(D[2] - A)) / 0.01 - Best;
      if F > 6 then Continue;
      V := Exp(-F);
      WS := WS + V;
      for C := 0 to 2 do
        Sum[C] := Sum[C] + V * D[C];
      Q := Q + V * A;
      Sp := Sp + V * A * A;
      SD := SD + V * FSqDark[J];
      SU := SU + V * FSqLight[J];
    end;
    // rozne swiatla wokol: pomiar niepewny
    Sp := Max(0.0, Sp / WS - Sqr(Q / WS));
    FSqOk[I] := Exp(-Best / 6) / (1 + Sp / 0.04);
    for C := 0 to 2 do
      FSqFix[I * 5 + C] := Sum[C] / WS;
    FSqFix[I * 5 + 3] := Ln(SD / WS / FSqDark[I]);
    FSqFix[I * 5 + 4] := Ln(SU / WS / FSqLight[I]);
  end;
end;

// Poprawka to oswietlenie, nie rysunek: wygladzona i ograniczona. Kontrast
// tylko w gore, szarzenie i splaszczanie wychodzilo gorzej niz sam pomiar par.
procedure TShadowRemover.MeasureSquares;
var
  N, I, J, K, C, X, Y, DX, DY: Integer;
  Res: TArray<Single>;
  WS, W, A, T: Double;
  S: array[0..4] of Double;
begin
  N := FSqW * FSqH;
  FSqLog := nil;
  FSqDark := nil;
  FSqLight := nil;
  FSqKind := nil;
  FSqFix := nil;
  FSqOk := nil;
  SetLength(FSqLog, N * 3);
  SetLength(FSqDark, N);
  SetLength(FSqLight, N);
  SetLength(FSqKind, N);
  SetLength(FSqFix, N * 5);
  SetLength(FSqOk, N);
  ParFor(FSqH, 2, SquareRows);
  ParFor(N, 64, MatchRange);
  SetLength(Res, N * 5);
  for Y := 0 to FSqH - 1 do
    for X := 0 to FSqW - 1 do
    begin
      I := Y * FSqW + X;
      WS := 0.3;
      for C := 0 to 4 do
        S[C] := 0;
      for DY := -8 to 8 do
        for DX := -8 to 8 do
        begin
          if (X + DX < 0) or (Y + DY < 0) or (X + DX >= FSqW) or (Y + DY >= FSqH) then
            Continue;
          J := (Y + DY) * FSqW + X + DX;
          if FSqOk[J] <= 0 then Continue;
          W := Exp(-(DX * DX + DY * DY) / 32) * FSqOk[J];
          WS := WS + W;
          for C := 0 to 4 do
          begin
            K := J * 5 + C;
            S[C] := S[C] + W * EnsureRange(1.0 * FSqFix[K], -0.8, 0.8);
          end;
        end;
      A := (S[0] + S[1] + S[2]) / 3 / WS;
      for C := 0 to 2 do
        Res[I * 5 + C] := EnsureRange(A, -0.2, 0.2) +
          EnsureRange(S[C] / WS - A, -0.1, 0.1);
      Res[I * 5 + 3] := EnsureRange(S[3] / WS, 0.0, 0.5);
      Res[I * 5 + 4] := EnsureRange(S[4] / WS, 0.0, 0.1);
    end;
  FSqFix := Res;
  FSqLog := nil;
  FSqDark := nil;
  FSqLight := nil;
  FSqOk := nil;
  // barwa i jasnosc prosto do g
  for Y := 0 to FGH - 1 do
    for X := 0 to FGW - 1 do
      for C := 0 to 2 do
      begin
        T := GridAt(FSqFix, FSqW, FSqH, 5, C,
          (X + 0.5) * FCW / FGW / (FCell * 4), (Y + 0.5) * FCH / FGH / (FCell * 4));
        K := (Y * FGW + X) * 3 + C;
        FGain[K] := Min(1.0, FGain[K] * Exp(-T));
      end;
end;

// Przy brzegu nic nie moze swiecic mocniej niz jasne miejsca w poblizu.
// Liczone z oczek, wiec szczegol zostaje.
procedure TShadowRemover.CapRows(ALo, AHi: Integer);
var
  X, Y, CX, CY, K, Sum, Tot: Integer;
  Hist: array[0..119] of Integer;
begin
  for Y := ALo to AHi do
    for X := 0 to FSqW - 1 do
    begin
      for K := 0 to 119 do
        Hist[K] := 0;
      Tot := 0;
      for CY := Max(0, Y - 8) * 4 to Min(FCellH, (Y + 9) * 4) - 1 do
        for CX := Max(0, X - 8) * 4 to Min(FCellW, (X + 9) * 4) - 1 do
        begin
          if FSqKind[CY div 4 * FSqW + CX div 4] = 0 then Continue;
          K := EnsureRange(Trunc((FCells[CY * FCellW + CX] + 5.9) * 20), 0, 119);
          Hist[K] := Hist[K] + 1;
          Tot := Tot + 1;
        end;
      FCap[Y * FSqW + X] := 1;
      if Tot < 20 then Continue;
      Sum := 0;
      K := 120;
      while (K > 0) and (Sum * 10 <= Tot) do
      begin
        K := K - 1;
        Sum := Sum + Hist[K];
      end;
      FCap[Y * FSqW + X] := (K + 1) / 20 - 5.9;
    end;
end;

procedure TShadowRemover.MeasureCaps;
begin
  FCap := nil;
  SetLength(FCap, FSqW * FSqH);
  ParFor(FSqH, 2, CapRows);
  FSqKind := nil;
end;

// Rozjasnienie razem z wyrownaniem obwodki; M = ile cienia.
procedure TShadowRemover.FinalPixel(X, Y: Integer; out R, G, B, M: Double);
var
  K, Q, BI, CX, CY, DX, DY: Integer;
  D, W, PX, PY, TD, CR, CG, CB: Double;
begin
  ShadePixel(X, Y, R, G, B, M);
  if FEdge = nil then Exit;
  D := DistAt(X, Y);
  if Abs(D) >= 9 then Exit;
  CR := 0; CG := 0; CB := 0;
  PX := Max(0.0, (X + 0.5) / cCell - 0.5);
  PY := Max(0.0, (Y + 0.5) / cCell - 0.5);
  CX := Min(FEW - 1, Trunc(PX));
  CY := Min(FEH - 1, Trunc(PY));
  PX := PX - CX;
  PY := PY - CY;
  BI := Trunc(D + cHalfBins);
  TD := D + cHalfBins - BI;
  for DY := 0 to 1 do
    for DX := 0 to 1 do
    begin
      W := (1 - Abs(DX - PX)) * (1 - Abs(DY - PY));
      K := ((Min(FEH - 1, CY + DY) * FEW + Min(FEW - 1, CX + DX)) *
        cEdgeBins + BI) * 4;
      Q := K + 4;
      CR := CR + W * (FEdge[K] * (1 - TD) + FEdge[Q] * TD);
      CG := CG + W * (FEdge[K + 1] * (1 - TD) + FEdge[Q + 1] * TD);
      CB := CB + W * (FEdge[K + 2] * (1 - TD) + FEdge[Q + 2] * TD);
    end;
  R := R * Exp(CR);
  G := G * Exp(CG);
  B := B * Exp(CB);
end;

// Sila dziala na logarytm: 50 = polowa rozjasnienia, 150 = poltora raza tyle.
procedure TShadowRemover.OutRows(ALo, AHi: Integer);
var
  L, X, Y, I, C: Integer;
  M, D, T, Up, SX, SY: Double;
  V, V0: array[0..2] of Double;
begin
  for L := ALo to AHi do
  begin
    Y := FStripY + L;
    for X := 0 to FCW - 1 do
    begin
      I := L * FCW + X;
      FOut[I] := FBase[Y * FCW + X];
      V0[0] := FLin[FOut[I].R];
      V0[1] := FLin[FOut[I].G];
      V0[2] := FLin[FOut[I].B];
      FinalPixel(X, Y, V[0], V[1], V[2], M);
      if (V[0] = V0[0]) and (V[1] = V0[1]) and (V[2] = V0[2]) then Continue;
      SX := (X + 0.5) / (FCell * 4);
      SY := (Y + 0.5) / (FCell * 4);
      T := GridAt(FCells, FCellW, FCellH, 1, 0, (X + 0.5) / FCell, (Y + 0.5) / FCell);
      Up := 0;
      if M > 0.01 then
      begin
        D := Ln((V[0] + V[1] + V[2]) / 3 + 0.003) - T;
        C := 3;
        if D > 0 then C := 4;
        Up := D * (Exp(GridAt(FSqFix, FSqW, FSqH, 5, C, SX, SY) * M) - 1);
      end;
      // im blizej brzegu, tym pewniejsze, ze to slad po cieniu
      D := Min(1.0, (16 - Abs(DistAt(X, Y))) / 4);
      if D > 0 then
        Up := Up - D * EnsureRange(T - GridAt(FCap, FSqW, FSqH, 1, 0, SX, SY), 0.0, 0.35);
      for C := 0 to 2 do
      begin
        T := Ln(V[C] + 0.003) + Up;
        M := Ln(V0[C] + 0.003);
        V[C] := EnsureRange(Exp(M + (T - M) * FStrength) - 0.003, 0.0, 1.0);
      end;
      FOut[I].R := FGamma[Round(V[0] * cGammaMax)];
      FOut[I].G := FGamma[Round(V[1] * cGammaMax)];
      FOut[I].B := FGamma[Round(V[2] * cGammaMax)];
    end;
  end;
end;

// ScanLine tylko w watku glownym, dlatego paski po 64 wiersze.
procedure TShadowRemover.Apply(Bmp: TBitmap; AStrength: Integer;
  ProtMask, AlphaMask: TBitmap);
var
  X, L: Integer;
  Row: PShadowRow;
  Prot, Alph: PShadowMask;
  Keep: Boolean;
begin
  if FSampled then
  begin
    // poprzedni zasieg mogl byc wiekszy
    for L := FDoneT to FDoneT + FDoneH - 1 do
    begin
      Row := Bmp.ScanLine[L];
      for X := FDoneL to FDoneL + FDoneW - 1 do
        Row[X] := FFull[L * FFullW + X];
    end;
    FDoneL := FLeft;
    FDoneT := FTop;
    FDoneW := FCW;
    FDoneH := FCH;
  end;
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
