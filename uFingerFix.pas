unit uFingerFix;

// Palec na obiektywie (2026-12-25): nieostry brzeg palca przepuszcza zdjecie,
// wiec obraz pod nim da sie odzyskac: I = (1 - a) * B + a * F, gdzie a to krycie,
// F barwa palca, B szukany obraz. Zasada: nic, co widac w oryginale, nie moze
// zostac zakryte - wypelniane sa tylko miejsca bez szczegolow. Prototyp:
// tools/tmp/palec (palec_neon2.py: krycie i brzeg, v8.py: odzyskiwanie).
//   1. kopia robocza (do cWork), polowa roboty na mniejszej (cMid); obraz
//      obrocony tak, ze palec jest u dolu
//   2. rdzen palca: rozlewanie od kliknietego miejsca po podobnych pikselach
//   3. krycie jako funkcja odleglosci od rdzenia, dopasowana do zdjecia
//   4. barwa palca usredniona wzdluz jego brzegu
//   5. krycie ograniczone zakresem barw okolicy (inaczej ciemne i jasne
//      przedmioty wychodza plaskie), odjecie palca filtrem prowadzonym
//      po jasnosci (bez obwodek), wyrownanie smug wzdluz brzegu
//   6. wypelnienie miejsc, w ktorych nic nie widac
// Modul nie zna okien. Mapy powstaja na kopii, pelny obraz dostaje je po
// interpolacji (Apply). Linia graniczna: wypelnienie jej nie przekracza,
// poswiata palca schodzi po obu stronach.

interface

uses
  System.SysUtils, System.Types, System.Math, System.Threading, Vcl.Graphics;

type
  TFingerBgr = packed record
    B, G, R: Byte;
  end;
  PFingerRow = ^TFingerRow;
  TFingerRow = array[0..MaxInt div 3 - 1] of TFingerBgr;

  TFingerRange = procedure(ALo, AHi: Integer) of object;

  TFingerFixer = class
  private
    FSide: Integer;            // krawedz: 0 dol, 1 prawa, 2 gora, 3 lewa
    FFound: Boolean;
    FCW, FCH: Integer;         // kopia robocza
    FCopy: TArray<Single>;     // kopia: R, potem G, potem B, wartosci 0..1
    FW, FH, FN: Integer;       // kopia obrocona (palec u dolu)
    FU: Double;                // skala: 1 = dluzszy bok 1280 px
    FImg: TArray<Single>;      // obrocona kopia
    FMW, FMH, FMN, FML: Integer;   // mniejsza kopia i jej dluzszy bok
    FMid, FMidDet: TArray<Single>; // jej obraz i ilosc szczegolow
    FClickX, FClickY: Double;  // klikniecie w obroconym obrazie (ulamki)
    FFc: TArray<Double>;       // barwa palca w kliknietym miejscu
    FDetLevel: Double;
    FCore: TArray<Boolean>;    // rdzen palca na mniejszej kopii
    FEdge: TArray<Double>;     // jego gorny brzeg w kolumnach
    FDist: TArray<Single>;     // odleglosc od rdzenia, w srodku ujemna
    FFitR, FFitD: Double;      // szerokosc i polozenie przejscia
    FMidA, FMidMu, FMidF: TArray<Single>;  // krycie, okolica, barwa palca
    FIsoLo, FIsoN: Integer;    // zakres odleglosci w ukladzie wzdluz brzegu
    FLineOn: Boolean;
    FLine: TArray<Double>;     // linia graniczna: wiersz w kazdej kolumnie (obrocone)
    // mapy do Apply, wielkosci kopii roboczej
    FA, FVis, FLow, FBase, FMin, FMax, FFill, FShade: TArray<Single>;
    FNoise: TArray<Single>;
    FGrain: Double;
    // dane dla czesci rownoleglych
    FBSrc, FBDst, FBTmp: TArray<Single>;
    FBlurW, FBlurH, FBlurN: Integer;
    FKer: TArray<Double>;
    FKerR: Integer;
    FSolV, FSolW: TArray<Single>;
    FSolIdx: TArray<Integer>;
    FSolW1, FSolH1, FSolCount, FSolSteps: Integer;
    FRows: TArray<PFingerRow>;   // wiersze obrazu, pobrane przed watkami
    FBW, FBH: Integer;
    FRecover, FDarken: Double;
    // faktura: miejsce zrodlowe, siatka kawalkow i ich wybor (w pikselach kopii)
    FHasTex: Boolean;
    FTexOk: TArray<Boolean>;
    FTexW, FTexH, FTexB, FTexStep, FTexX, FTexY, FTexCols, FTexRows: Integer;
    FPieces, FPick: TArray<Integer>;
    FPieceCount: Integer;
    FLayer: TBytes;            // ulozona faktura, R G B
    FLayX, FLayY, FLayW, FLayH: Integer;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TFingerRange);
    procedure SetKernel(ASigma: Double);
    procedure BlurHRows(ALo, AHi: Integer);
    procedure BlurVRows(ALo, AHi: Integer);
    procedure SolveChannels(ALo, AHi: Integer);
    procedure ApplyRows(ALo, AHi: Integer);
    function Blurred(const ASrc: TArray<Single>; AWidth, AHeight: Integer;
      ASy, ASx: Double): TArray<Single>;
    procedure Smooth(AData: TArray<Double>; ASigma: Double);
    procedure LoadCopy(Bmp: TBitmap);
    procedure Orient(ASide: Integer);
    procedure BuildMid;
    function FindCore: Boolean;
    function CoreSide: Integer;
    function BuildEdge: Boolean;
    function EdgeDistance: Boolean;
    procedure BuildLine(const AX, AY: TArray<Double>);
    function LineAxis(const AX, AY: TArray<Double>; AWidth,
      AHeight: Integer): Integer;
    procedure FitCover;
    procedure SkipWhite(const AValue, ADist: TArray<Single>;
      AHole: TArray<Boolean>; AWidth, AHeight: Integer);
    procedure FingerColour;
    function IsoSmooth(const AData: TArray<Single>; ASv, ASh: Double): TArray<Single>;
    function IsoBack(const AData: TArray<Single>): TArray<Single>;
    procedure Solve(AValue: TArray<Single>; const AHole: TArray<Boolean>;
      const ADistance: TArray<Single>; AWidth, AHeight, ASteps: Integer);
    procedure ColourRange;
    procedure LimitCover(const ADist, AColour: TArray<Single>);
    procedure KeepWhite(const ASide: TArray<Single>);
    procedure BuildMaps;
    procedure BuildNoise;
    function MapIndex(AX, AY, AWidth, AHeight: Integer): Integer;
    function FindSource(const AHole: TArray<Boolean>; APx, APy: Integer): Boolean;
    procedure ListPieces;
    procedure Quilt(AWidth, AHeight: Integer; APlan: Boolean);
    function FillPart(ACover, AVisible, ARecover: Double): Double;
  public
    // AClickX, AClickY: wskazany palec (ulamki obrazu 0..1).
    // False = klikniete miejsce nie wyglada na palec przy krawedzi.
    function Analyse(Bmp: TBitmap; AClickX, AClickY: Double): Boolean;
    // Zamiast klikniecia: linia wzdluz brzegu palca przez wskazane punkty (ulamki
    // obrazu, co najmniej dwa). Palcem jest wszystko miedzy nia a krawedzia
    // zdjecia, wypelnienie jej nie przekracza. False = za krotka.
    function SetLine(Bmp: TBitmap; const AX, AY: TArray<Double>): Boolean;
    // Sam ksztalt linii do rysowania w podgladzie, bez liczenia zdjecia
    procedure GuideLine(AWidth, AHeight: Integer; const AX, AY: TArray<Double>);
    // Punkt tej linii: T = 0..1 wzdluz, wynik w ulamkach obrazu
    procedure LinePoint(T: Double; out AX, AY: Double);
    // Faktura do zaslonietej czesci: APicked = z miejsca (AX, AY), inaczej z
    // tego, co lezy przy tej samej krawedzi zdjecia obok palca. Bmp = pomniejszone
    // zdjecie bez poprawek. False = brak dosc duzego jednolitego miejsca.
    function PlanTexture(Bmp: TBitmap; APicked: Boolean; AX, AY: Double): Boolean;
    // Czy punkt nalezy do miejsca, z ktorego brana jest faktura
    function SourceAt(AX, AY: Double): Boolean;
    // Po Apply, na obrazie dowolnej wielkosci: uklada zaplanowana fakture
    procedure FillTexture(Bmp: TBitmap);
    // Gdzie uciac zdjecie, zeby zniknela zaslonieta czesc: ile zostaje (0..1),
    // liczone od krawedzi przeciwnej do palca
    function CutLevel(ARecover: Integer): Double;
    // ARecover 0-100 (50 = zwykle): jak mocno wydobywany jest obraz spod palca;
    // ADarken 0-100 (0 = zwykle): przyciemnienie zaslonietej czesci.
    procedure Apply(Bmp: TBitmap; ARecover, ADarken: Integer);
    property Found: Boolean read FFound;
    property HasLine: Boolean read FLineOn;
    property HasTexture: Boolean read FHasTex;
    property Side: Integer read FSide;
  end;

implementation

{$R-}{$Q-}
{$O+}  // takze w kompilacji Debug: same petle po pikselach

const
  // dluzszy bok kopii roboczej; mapy sa gladkie, wiec 1280 dawalo ten sam obraz
  // (srednio 0,1 poziomu roznicy), a liczylo sie trzy razy dluzej
  cWork = 640;
  cMid = 640;
  cCore = 240;
  cSolve = 320;
  cRange = 160;
  cNoise = 512;
  cMaxCover = 0.985;
  cBins = 40;                  // przedzialy odleglosci w FitCover

function Clamp01(AValue: Double): Double;
begin
  Result := Max(0.0, Min(1.0, AValue));
end;

// Gladkie przejscie 0..1 miedzy AFrom i ATo
function Ramp(AFrom, ATo, AValue: Double): Double;
var
  T: Double;
begin
  T := Clamp01((AValue - AFrom) / (ATo - AFrom));
  Result := T * T * (3.0 - 2.0 * T);
end;

function Luma(AR, AG, AB: Double): Double;
begin
  Result := 0.299 * AR + 0.587 * AG + 0.114 * AB;
end;

// Czesc okraglej przyslony zaslonieta krawedzia: 1 = calkiem (T <= -1), 0 = wcale
function DiscCover(AValue: Double): Double;
var
  T: Double;
begin
  T := Max(-1.0, Min(1.0, AValue));
  Result := 0.5 - (T * Sqrt(1.0 - T * T) + ArcSin(T)) / 3.14159265358979;
end;

// Wartosc, ponizej ktorej jest APart danych (0..AMax, 2000 stopni)
function PartOf(const AData: TArray<Single>; const AUse: TArray<Boolean>;
  AOffset, ACount: Integer; APart, AMax: Double): Double;
var
  Hist: TArray<Integer>;
  I, K, N, Sum: Integer;
begin
  SetLength(Hist, 2001);
  N := 0;
  for I := 0 to ACount - 1 do
    if AUse[I] then
    begin
      K := EnsureRange(Round(Clamp01(AData[AOffset + I] / AMax) * 2000), 0, 2000);
      Inc(Hist[K]);
      Inc(N);
    end;
  Sum := 0;
  I := 0;
  while (I < 2000) and (Sum + Hist[I] <= N * APart) do
  begin
    Sum := Sum + Hist[I];
    Inc(I);
  end;
  Result := AMax * I / 2000;
end;

// Zmiana wielkosci plaszczyzn: w dol srednia, w gore dwuliniowo
function Resized(const ASrc: TArray<Single>; AWidth, AHeight, ANewW,
  ANewH: Integer): TArray<Single>;
var
  Res: TArray<Single>;
  Planes, C, X, Y, Sx, Sy, X0, X1, Y0, Y1, So, O: Integer;
  S, Fx, Fy, Tx, Ty: Double;
begin
  Planes := Length(ASrc) div (AWidth * AHeight);
  if (AWidth = ANewW) and (AHeight = ANewH) then
  begin
    Result := Copy(ASrc);
    Exit;
  end;
  SetLength(Res, Planes * ANewW * ANewH);
  for C := 0 to Planes - 1 do
  begin
    So := C * AWidth * AHeight;
    for Y := 0 to ANewH - 1 do
    begin
      O := C * ANewW * ANewH + Y * ANewW;
      if ANewH < AHeight then
      begin
        Y0 := Y * AHeight div ANewH;
        Y1 := Min(AHeight - 1, Max(Y0, (Y + 1) * AHeight div ANewH - 1));
        for X := 0 to ANewW - 1 do
        begin
          X0 := X * AWidth div ANewW;
          X1 := Min(AWidth - 1, Max(X0, (X + 1) * AWidth div ANewW - 1));
          S := 0.0;
          for Sy := Y0 to Y1 do
            for Sx := X0 to X1 do
              S := S + ASrc[So + Sy * AWidth + Sx];
          Res[O + X] := S / ((X1 - X0 + 1) * (Y1 - Y0 + 1));
        end;
      end
      else
      begin
        Fy := Max(0.0, Min(AHeight - 1.0, (Y + 0.5) * AHeight / ANewH - 0.5));
        Y0 := Min(AHeight - 2, Trunc(Fy));
        Ty := Fy - Y0;
        for X := 0 to ANewW - 1 do
        begin
          Fx := Max(0.0, Min(AWidth - 1.0, (X + 0.5) * AWidth / ANewW - 0.5));
          X0 := Min(AWidth - 2, Trunc(Fx));
          Tx := Fx - X0;
          Sx := So + Y0 * AWidth + X0;
          Res[O + X] := (1.0 - Ty) * ((1.0 - Tx) * ASrc[Sx] + Tx * ASrc[Sx + 1]) +
            Ty * ((1.0 - Tx) * ASrc[Sx + AWidth] + Tx * ASrc[Sx + AWidth + 1]);
        end;
      end;
    end;
  end;
  Result := Res;
end;

// Srednia z kwadratu o boku 2 * ARadius + 1 (przy brzegu tylko to, co jest)
function BoxMean(const ASrc: TArray<Single>; AWidth, AHeight,
  ARadius: Integer): TArray<Single>;
var
  Res: TArray<Single>;
  Planes, C, X, Y, O, N: Integer;
  S: Double;
  T: TArray<Single>;
  Col: TArray<Double>;
begin
  Planes := Length(ASrc) div (AWidth * AHeight);
  SetLength(Res, Length(ASrc));
  SetLength(T, AWidth * AHeight);
  SetLength(Col, AWidth);
  for C := 0 to Planes - 1 do
  begin
    O := C * AWidth * AHeight;
    for Y := 0 to AHeight - 1 do
    begin
      S := 0.0;
      N := 0;
      for X := 0 to Min(AWidth - 1, ARadius - 1) do
      begin
        S := S + ASrc[O + Y * AWidth + X];
        Inc(N);
      end;
      for X := 0 to AWidth - 1 do
      begin
        if X + ARadius < AWidth then
        begin
          S := S + ASrc[O + Y * AWidth + X + ARadius];
          Inc(N);
        end;
        if X - ARadius - 1 >= 0 then
        begin
          S := S - ASrc[O + Y * AWidth + X - ARadius - 1];
          Dec(N);
        end;
        T[Y * AWidth + X] := S / N;
      end;
    end;
    for X := 0 to AWidth - 1 do
      Col[X] := 0.0;
    N := 0;
    for Y := 0 to Min(AHeight - 1, ARadius - 1) do
    begin
      for X := 0 to AWidth - 1 do
        Col[X] := Col[X] + T[Y * AWidth + X];
      Inc(N);
    end;
    for Y := 0 to AHeight - 1 do
    begin
      if Y + ARadius < AHeight then
      begin
        for X := 0 to AWidth - 1 do
          Col[X] := Col[X] + T[(Y + ARadius) * AWidth + X];
        Inc(N);
      end;
      if Y - ARadius - 1 >= 0 then
      begin
        for X := 0 to AWidth - 1 do
          Col[X] := Col[X] - T[(Y - ARadius - 1) * AWidth + X];
        Dec(N);
      end;
      for X := 0 to AWidth - 1 do
        Res[O + Y * AWidth + X] := Col[X] / N;
    end;
  end;
  Result := Res;
end;

// Filtr prowadzony po jasnosci, jak w Usuwaniu mgly: bez obwodek wokol
// konturow. AEps osobno dla kazdego piksela.
function GuidedMean(const AData, AGuide, AEps: TArray<Single>; AWidth, AHeight,
  ARadius: Integer): TArray<Single>;
var
  Res: TArray<Single>;
  M, V, Mp, P, A, B: TArray<Single>;
  Planes, C, I, N: Integer;
  K: Double;
begin
  N := AWidth * AHeight;
  Planes := Length(AData) div N;
  SetLength(V, N);
  for I := 0 to N - 1 do
    V[I] := AGuide[I] * AGuide[I];
  M := BoxMean(AGuide, AWidth, AHeight, ARadius);
  V := BoxMean(V, AWidth, AHeight, ARadius);
  Mp := BoxMean(AData, AWidth, AHeight, ARadius);
  SetLength(P, N * Planes);
  for C := 0 to Planes - 1 do
    for I := 0 to N - 1 do
      P[C * N + I] := AData[C * N + I] * AGuide[I];
  A := BoxMean(P, AWidth, AHeight, ARadius);
  for C := 0 to Planes - 1 do
    for I := 0 to N - 1 do
    begin
      K := (A[C * N + I] - M[I] * Mp[C * N + I]) /
        (Max(0.0, V[I] - M[I] * M[I]) + AEps[I]);
      A[C * N + I] := K;
      Mp[C * N + I] := Mp[C * N + I] - K * M[I];
    end;
  A := BoxMean(A, AWidth, AHeight, ARadius);
  B := BoxMean(Mp, AWidth, AHeight, ARadius);
  SetLength(Res, N * Planes);
  for C := 0 to Planes - 1 do
    for I := 0 to N - 1 do
      Res[C * N + I] := A[C * N + I] * AGuide[I] + B[C * N + I];
  Result := Res;
end;

// Najwieksza (ASign = 1) albo najmniejsza (-1) wartosc w kwadracie
function SquareMax(const ASrc: TArray<Single>; AWidth, AHeight, ARadius: Integer;
  ASign: Double): TArray<Single>;
var
  Res: TArray<Single>;
  Planes, C, X, Y, K, O: Integer;
  S: Double;
  T: TArray<Single>;
begin
  Planes := Length(ASrc) div (AWidth * AHeight);
  SetLength(Res, Length(ASrc));
  SetLength(T, AWidth * AHeight);
  for C := 0 to Planes - 1 do
  begin
    O := C * AWidth * AHeight;
    for Y := 0 to AHeight - 1 do
      for X := 0 to AWidth - 1 do
      begin
        S := -1e9;
        for K := Max(0, X - ARadius) to Min(AWidth - 1, X + ARadius) do
          S := Max(S, ASign * ASrc[O + Y * AWidth + K]);
        T[Y * AWidth + X] := S;
      end;
    for Y := 0 to AHeight - 1 do
    begin
      for X := 0 to AWidth - 1 do
        Res[O + Y * AWidth + X] := T[Y * AWidth + X];
      for K := Max(0, Y - ARadius) to Min(AHeight - 1, Y + ARadius) do
        for X := 0 to AWidth - 1 do
          if T[K * AWidth + X] > Res[O + Y * AWidth + X] then
            Res[O + Y * AWidth + X] := T[K * AWidth + X];
      for X := 0 to AWidth - 1 do
        Res[O + Y * AWidth + X] := ASign * Res[O + Y * AWidth + X];
    end;
  end;
  Result := Res;
end;

// Odleglosc od najblizszego piksela, w ktorym AMask = AWanted
function DistanceTo(const AMask: TArray<Boolean>; AWanted: Boolean;
  AWidth, AHeight: Integer): TArray<Single>;
var
  Res: TArray<Single>;
  X, Y, K, Q, P: Integer;
  G, Z: TArray<Double>;
  V: TArray<Integer>;
  D, S: Double;
begin
  SetLength(Res, AWidth * AHeight);
  for X := 0 to AWidth - 1 do
  begin
    D := 1e5;
    for Y := 0 to AHeight - 1 do
    begin
      if AMask[Y * AWidth + X] = AWanted then D := 0.0 else D := Min(1e5, D + 1.0);
      Res[Y * AWidth + X] := D;
    end;
    D := 1e5;
    for Y := AHeight - 1 downto 0 do
    begin
      if AMask[Y * AWidth + X] = AWanted then D := 0.0 else D := Min(1e5, D + 1.0);
      Res[Y * AWidth + X] := Min(D, 1.0 * Res[Y * AWidth + X]);
    end;
  end;
  SetLength(G, AWidth);
  SetLength(V, AWidth);
  SetLength(Z, AWidth + 1);
  for Y := 0 to AHeight - 1 do
  begin
    P := Y * AWidth;
    for X := 0 to AWidth - 1 do
      G[X] := Sqr(1.0 * Res[P + X]);
    // dolna obwiednia parabol
    K := 0;
    V[0] := 0;
    Z[0] := -1e18;
    Z[1] := 1e18;
    for Q := 1 to AWidth - 1 do
    begin
      S := ((G[Q] + 1.0 * Q * Q) - (G[V[K]] + 1.0 * V[K] * V[K])) / (2.0 * (Q - V[K]));
      while S <= Z[K] do
      begin
        Dec(K);
        S := ((G[Q] + 1.0 * Q * Q) - (G[V[K]] + 1.0 * V[K] * V[K])) / (2.0 * (Q - V[K]));
      end;
      Inc(K);
      V[K] := Q;
      Z[K] := S;
      Z[K + 1] := 1e18;
    end;
    K := 0;
    for Q := 0 to AWidth - 1 do
    begin
      while Z[K + 1] < Q do Inc(K);
      Res[P + Q] := Sqrt(Sqr(1.0 * (Q - V[K])) + G[V[K]]);
    end;
  end;
  Result := Res;
end;

{ TFingerFixer }

procedure TFingerFixer.ParFor(ACount, AChunk: Integer; const ABody: TFingerRange);
var
  Body: TFingerRange;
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

procedure TFingerFixer.SetKernel(ASigma: Double);
var
  I: Integer;
  S: Double;
begin
  FKerR := Max(1, Round(ASigma * 3.5));
  FKer := nil;
  SetLength(FKer, FKerR + 1);
  S := 0.0;
  for I := 0 to FKerR do
  begin
    FKer[I] := Exp(-0.5 * Sqr(I / ASigma));
    if I = 0 then
      S := S + FKer[I]
    else
      S := S + 2.0 * FKer[I];
  end;
  for I := 0 to FKerR do
    FKer[I] := FKer[I] / S;
end;

procedure TFingerFixer.BlurHRows(ALo, AHi: Integer);
var
  Y, X, K, P: Integer;
  S: Double;
begin
  for Y := ALo to AHi do
  begin
    P := Y * FBlurW;
    for X := 0 to FBlurW - 1 do
    begin
      S := FKer[0] * FBSrc[P + X];
      if (X >= FKerR) and (X + FKerR < FBlurW) then
      begin
        for K := 1 to FKerR do
          S := S + FKer[K] * (FBSrc[P + X - K] + FBSrc[P + X + K]);
      end
      else
      begin
        for K := 1 to FKerR do
          S := S + FKer[K] * (FBSrc[P + Max(0, X - K)] +
            FBSrc[P + Min(FBlurW - 1, X + K)]);
      end;
      FBTmp[P + X] := S;
    end;
  end;
end;

procedure TFingerFixer.BlurVRows(ALo, AHi: Integer);
var
  R, Base, Y, X, K, P, Pu, Pd: Integer;
  F: Double;
begin
  for R := ALo to AHi do
  begin
    Base := (R div FBlurH) * FBlurN;
    Y := R mod FBlurH;
    P := Base + Y * FBlurW;
    F := FKer[0];
    for X := 0 to FBlurW - 1 do
      FBDst[P + X] := F * FBTmp[P + X];
    for K := 1 to FKerR do
    begin
      F := FKer[K];
      Pu := Base + Max(0, Y - K) * FBlurW;
      Pd := Base + Min(FBlurH - 1, Y + K) * FBlurW;
      for X := 0 to FBlurW - 1 do
        FBDst[P + X] := FBDst[P + X] + F * (FBTmp[Pu + X] + FBTmp[Pd + X]);
    end;
  end;
end;

// Rozmycie Gaussa: ile plaszczyzn AWidth x AHeight jest w tablicy, tyle liczy
function TFingerFixer.Blurred(const ASrc: TArray<Single>; AWidth,
  AHeight: Integer; ASy, ASx: Double): TArray<Single>;
var
  Res: TArray<Single>;
  Rows: Integer;
begin
  FBlurW := AWidth;
  FBlurH := AHeight;
  FBlurN := AWidth * AHeight;
  Rows := Length(ASrc) div AWidth;
  SetLength(Res, Length(ASrc));
  FBSrc := ASrc;
  FBDst := Res;
  FBTmp := nil;
  SetLength(FBTmp, Length(ASrc));
  SetKernel(Max(0.3, ASx));
  ParFor(Rows, 16, BlurHRows);
  SetKernel(Max(0.3, ASy));
  ParFor(Rows, 16, BlurVRows);
  FBSrc := nil;
  FBDst := nil;
  FBTmp := nil;
  Result := Res;
end;

// Rozmycie dowolnie krotkiej linii
procedure TFingerFixer.Smooth(AData: TArray<Double>; ASigma: Double);
var
  T: TArray<Double>;
  X, K, N: Integer;
  S: Double;
begin
  N := Length(AData);
  SetKernel(Max(0.3, ASigma));
  T := Copy(AData);
  for X := 0 to N - 1 do
  begin
    S := FKer[0] * T[X];
    for K := 1 to FKerR do
      S := S + FKer[K] * (T[Max(0, X - K)] + T[Min(N - 1, X + K)]);
    AData[X] := S;
  end;
end;

// Kopia robocza: srednia pikseli kazdego pola
procedure TFingerFixer.LoadCopy(Bmp: TBitmap);
var
  X, Y, Sx, Sy, X0, X1, Y0, Y1, N, I, Long: Integer;
  SumR, SumG, SumB: Integer;
  Row: PFingerRow;
  AccR, AccG, AccB: TArray<Integer>;
  K: Double;
begin
  Long := Max(Bmp.Width, Bmp.Height);
  K := Min(1.0, cWork / Long);
  FCW := Max(8, Round(Bmp.Width * K));
  FCH := Max(8, Round(Bmp.Height * K));
  FU := Max(FCW, FCH) / 1280.0;
  N := FCW * FCH;
  FCopy := nil;
  SetLength(FCopy, N * 3);
  SetLength(AccR, FCW);
  SetLength(AccG, FCW);
  SetLength(AccB, FCW);
  for Y := 0 to FCH - 1 do
  begin
    Y0 := Y * Bmp.Height div FCH;
    Y1 := Max(Y0, (Y + 1) * Bmp.Height div FCH - 1);
    Y1 := Min(Y1, Bmp.Height - 1);
    for X := 0 to FCW - 1 do
    begin
      AccR[X] := 0;
      AccG[X] := 0;
      AccB[X] := 0;
    end;
    for Sy := Y0 to Y1 do
    begin
      Row := Bmp.ScanLine[Sy];
      for X := 0 to FCW - 1 do
      begin
        X0 := X * Bmp.Width div FCW;
        X1 := Max(X0, (X + 1) * Bmp.Width div FCW - 1);
        X1 := Min(X1, Bmp.Width - 1);
        SumR := 0;
        SumG := 0;
        SumB := 0;
        for Sx := X0 to X1 do
        begin
          SumR := SumR + Row[Sx].R;
          SumG := SumG + Row[Sx].G;
          SumB := SumB + Row[Sx].B;
        end;
        AccR[X] := AccR[X] + SumR;
        AccG[X] := AccG[X] + SumG;
        AccB[X] := AccB[X] + SumB;
      end;
    end;
    for X := 0 to FCW - 1 do
    begin
      X0 := X * Bmp.Width div FCW;
      X1 := Max(X0, (X + 1) * Bmp.Width div FCW - 1);
      X1 := Min(X1, Bmp.Width - 1);
      K := 255.0 * (X1 - X0 + 1) * (Y1 - Y0 + 1);
      I := Y * FCW + X;
      FCopy[I] := AccR[X] / K;
      FCopy[I + N] := AccG[X] / K;
      FCopy[I + 2 * N] := AccB[X] / K;
    end;
  end;
end;

// Obrot kopii tak, zeby krawedz ASide byla u dolu
procedure TFingerFixer.Orient(ASide: Integer);
var
  X, Y, C, P, Q, N: Integer;
begin
  FSide := ASide;
  if (ASide = 0) or (ASide = 2) then
  begin
    FW := FCW;
    FH := FCH;
  end
  else
  begin
    FW := FCH;
    FH := FCW;
  end;
  N := FCW * FCH;
  FN := N;
  FImg := nil;
  SetLength(FImg, N * 3);
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      if ASide = 0 then
        Q := Y * FCW + X
      else if ASide = 1 then
        Q := X * FCW + Y
      else if ASide = 2 then
        Q := (FCH - 1 - Y) * FCW + X
      else
        Q := X * FCW + FCW - 1 - Y;
      P := Y * FW + X;
      for C := 0 to 2 do
      begin
        FImg[P + C * N] := FCopy[Q + C * N];
      end;
    end;
end;

// Mniejsza kopia, ilosc szczegolow i barwa kliknietego miejsca
procedure TFingerFixer.BuildMid;
var
  T: TArray<Single>;
  Nearby: TArray<Boolean>;
  C, I, X, Y: Integer;
  K: Double;
begin
  K := Min(1.0, cMid / Max(FW, FH));
  FMW := Max(8, Round(FW * K));
  FMH := Max(8, Round(FH * K));
  FMN := FMW * FMH;
  FML := Max(FMW, FMH);
  FMid := Resized(FImg, FW, FH, FMW, FMH);
  T := Blurred(FMid, FMW, FMH, 0.003 * FML, 0.003 * FML);
  FMidDet := nil;
  SetLength(FMidDet, FMN);
  for I := 0 to FMN - 1 do
    FMidDet[I] := Sqrt(Sqr(FMid[I] - T[I]) + Sqr(FMid[I + FMN] - T[I + FMN]) +
      Sqr(FMid[I + 2 * FMN] - T[I + 2 * FMN]));
  FMidDet := Blurred(FMidDet, FMW, FMH, 0.010 * FML, 0.010 * FML);
  SetLength(Nearby, FMN);
  for Y := 0 to FMH - 1 do
    for X := 0 to FMW - 1 do
      Nearby[Y * FMW + X] := Sqr(X - FClickX * FMW) + Sqr(Y - FClickY * FMH) <=
        Sqr(Max(2.0, 0.025 * FML));
  FFc := nil;
  SetLength(FFc, 3);
  for C := 0 to 2 do
    FFc[C] := PartOf(FMid, Nearby, C * FMN, FMN, 0.5, 1.0);
  FDetLevel := PartOf(FMidDet, Nearby, 0, FMN, 0.75, 0.2);
end;

// Rdzen palca: rozlewanie od kliknietego miejsca. Koszt przejscia rosnie tam,
// gdzie sa szczegoly, krawedzie albo inna barwa.
function TFingerFixer.FindCore: Boolean;
var
  J, D, B: TArray<Single>;
  Cost, Way, Core: TArray<Single>;
  Stack: TArray<Integer>;
  Gw, Gh, N, C, I, X, Y, X0, X1, Y0, Y1, Pass, Start, Top, Cnt: Integer;
  K, S, Yc, Sc, TolUp, TolDown, TolC, Sum, SumF, Dc, Dy, V: Double;
  Changed: Boolean;

  procedure Relax(APos, AFrom: Integer);
  begin
    if Way[AFrom] + Cost[APos] < Way[APos] - 0.000001 then
    begin
      Way[APos] := Way[AFrom] + Cost[APos];
      Changed := True;
    end;
  end;

  procedure Push(APos: Integer);
  begin
    if (Way[APos] < 0.55) and (Core[APos] < 0.5) then
    begin
      Core[APos] := 1.0;
      Stack[Top] := APos;
      Inc(Top);
    end;
  end;

begin
  K := Min(1.0, cCore / Max(FW, FH));
  Gw := Max(8, Round(FW * K));
  Gh := Max(8, Round(FH * K));
  N := Gw * Gh;
  J := Resized(FMid, FMW, FMH, Gw, Gh);
  D := Resized(FMidDet, FMW, FMH, Gw, Gh);
  B := Blurred(J, Gw, Gh, 0.72, 0.72);
  Yc := Luma(FFc[0], FFc[1], FFc[2]);
  Sc := Max(FFc[0], Max(FFc[1], FFc[2])) - Min(FFc[0], Min(FFc[1], FFc[2]));
  TolUp := 0.075;
  TolDown := 0.075;
  if Yc >= 0.22 then
  begin
    TolUp := 0.28;
    TolDown := 0.28 + 0.24 * Ramp(0.10, 0.25, Sc);
  end;
  TolC := 0.065;
  if (Max(FFc[0], Max(FFc[1], FFc[2])) > 0.90) and (Sc > 0.12) then
    TolC := 0.090;
  SumF := FFc[0] + FFc[1] + FFc[2] + 0.15;
  SetLength(Cost, N);
  SetLength(Way, N);
  for Y := 0 to Gh - 1 do
    for X := 0 to Gw - 1 do
    begin
      I := Y * Gw + X;
      X0 := Max(0, X - 1);
      X1 := Min(Gw - 1, X + 1);
      Y0 := Max(0, Y - 1);
      Y1 := Min(Gh - 1, Y + 1);
      S := 0.0;
      Dc := 0.0;
      Sum := J[I] + J[I + N] + J[I + 2 * N] + 0.15;
      for C := 0 to 2 do
      begin
        V := (B[C * N + Y0 * Gw + X1] + 2.0 * B[C * N + Y * Gw + X1] +
          B[C * N + Y1 * Gw + X1] - B[C * N + Y0 * Gw + X0] -
          2.0 * B[C * N + Y * Gw + X0] - B[C * N + Y1 * Gw + X0]) / 8.0;
        S := S + V * V;
        V := (B[C * N + Y1 * Gw + X0] + 2.0 * B[C * N + Y1 * Gw + X] +
          B[C * N + Y1 * Gw + X1] - B[C * N + Y0 * Gw + X0] -
          2.0 * B[C * N + Y0 * Gw + X] - B[C * N + Y0 * Gw + X1]) / 8.0;
        S := S + V * V;
        Dc := Dc + Sqr((J[C * N + I] + 0.05) / Sum - (FFc[C] + 0.05) / SumF);
      end;
      Dy := Luma(J[I], J[I + N], J[I + 2 * N]) - Yc;
      Cost[I] := 0.001 + 10.0 * Max(0.0, D[I] - Max(0.014, 2.2 * FDetLevel)) +
        12.0 * Max(0.0, Sqrt(S) - 0.025) + 6.0 * Max(0.0, Sqrt(Dc) - TolC) +
        5.0 * (Max(0.0, Dy - TolUp) + Max(0.0, -Dy - TolDown));
      Way[I] := 1e9;
    end;
  Start := Min(Gh - 1, Trunc(FClickY * Gh)) * Gw + Min(Gw - 1, Trunc(FClickX * Gw));
  Way[Start] := 0.0;
  Changed := True;
  Pass := 0;
  while Changed and (Pass < 60) do
  begin
    Changed := False;
    for Y := 0 to Gh - 1 do
    begin
      for X := 0 to Gw - 1 do
      begin
        I := Y * Gw + X;
        if X > 0 then Relax(I, I - 1);
        if Y > 0 then Relax(I, I - Gw);
      end;
      for X := Gw - 2 downto 0 do
        Relax(Y * Gw + X, Y * Gw + X + 1);
    end;
    for Y := Gh - 2 downto 0 do
    begin
      for X := 0 to Gw - 1 do
      begin
        I := Y * Gw + X;
        Relax(I, I + Gw);
        if X > 0 then Relax(I, I - 1);
      end;
      for X := Gw - 2 downto 0 do
        Relax(Y * Gw + X, Y * Gw + X + 1);
    end;
    Inc(Pass);
  end;
  SetLength(Core, N);
  SetLength(Stack, N);
  Top := 0;
  Push(Start);
  Cnt := 0;
  while Top > 0 do
  begin
    Dec(Top);
    I := Stack[Top];
    Inc(Cnt);
    X := I mod Gw;
    if X > 0 then Push(I - 1);
    if X < Gw - 1 then Push(I + 1);
    if I >= Gw then Push(I - Gw);
    if I < N - Gw then Push(I + Gw);
  end;
  Core := Resized(Core, Gw, Gh, FMW, FMH);
  FCore := nil;
  SetLength(FCore, FMN);
  for I := 0 to FMN - 1 do
    FCore[I] := Core[I] > 0.5;
  // niebo albo sciana zamiast palca: prawie cale zdjecie; za malo tez nie
  Result := (Cnt > N div 300) and (Cnt < N * 7 div 10);
end;

// Krawedz, przy ktorej rdzenia jest najwiecej; -1 = nie dotyka zadnej
function TFingerFixer.CoreSide: Integer;
var
  Cnt: TArray<Integer>;
  X, Y, S: Integer;
begin
  SetLength(Cnt, 4);
  for X := 0 to FMW - 1 do
  begin
    if FCore[(FMH - 1) * FMW + X] then Inc(Cnt[0]);
    if FCore[X] then Inc(Cnt[2]);
  end;
  for Y := 0 to FMH - 1 do
  begin
    if FCore[Y * FMW + FMW - 1] then Inc(Cnt[1]);
    if FCore[Y * FMW] then Inc(Cnt[3]);
  end;
  Result := 0;
  for S := 1 to 3 do
    if Cnt[S] > Cnt[Result] then Result := S;
  if Cnt[Result] < 4 then Result := -1;
end;

// Gorny brzeg rdzenia; gdzie jest ostry (przedmiot zlany z palcem), zastepuje
// go parabola z miejsc o miekkim brzegu
function TFingerFixer.BuildEdge: Boolean;
var
  Xs: TArray<Integer>;
  Raw: TArray<Double>;
  Good: TArray<Boolean>;
  N, X, Y, I, J, K, C, B, Cnt, X0, X1, Y0, Y1, R: Integer;
  S, V, M, T, P0, P1, P2: Double;
  A: array[0..11] of Double;

  function Fit(ADegree: Integer): Boolean;
  var
    I1, J1, K1, D1: Integer;
    F1: Double;
    Pw: array[0..2] of Double;
  begin
    D1 := ADegree + 1;
    for I1 := 0 to 11 do
      A[I1] := 0.0;
    for K1 := 0 to N - 1 do
      if Good[K1] then
      begin
        Pw[0] := 1.0;
        Pw[1] := Xs[K1] / FMW;
        Pw[2] := Pw[1] * Pw[1];
        for I1 := 0 to D1 - 1 do
        begin
          for J1 := 0 to D1 - 1 do
            A[I1 * 4 + J1] := A[I1 * 4 + J1] + Pw[I1] * Pw[J1];
          A[I1 * 4 + 3] := A[I1 * 4 + 3] + Pw[I1] * Raw[K1];
        end;
      end;
    for I1 := 0 to D1 - 1 do
      A[I1 * 4 + I1] := A[I1 * 4 + I1] + 0.000001;
    for K1 := 0 to D1 - 1 do
      for I1 := 0 to D1 - 1 do
        if I1 <> K1 then
        begin
          F1 := A[I1 * 4 + K1] / A[K1 * 4 + K1];
          for J1 := 0 to 3 do
            A[I1 * 4 + J1] := A[I1 * 4 + J1] - F1 * A[K1 * 4 + J1];
        end;
    P0 := A[3] / A[0];
    P1 := A[7] / A[5];
    P2 := 0.0;
    if ADegree = 2 then P2 := A[11] / A[10];
    Result := P2 >= 0.0;
  end;

begin
  Result := False;
  SetLength(Xs, FMW);
  SetLength(Raw, FMW);
  SetLength(Good, FMW);
  N := 0;
  for X := 0 to FMW - 1 do
  begin
    K := -1;
    for Y := FMH - Max(2, FMH div 40) to FMH - 1 do
      if FCore[Y * FMW + X] then K := X;
    if K < 0 then Continue;
    Y := 0;
    while not FCore[Y * FMW + X] do Inc(Y);
    Xs[N] := X;
    Raw[N] := Y;
    Inc(N);
  end;
  if N < 5 then Exit;
  B := Max(1, Round(0.012 * FML));
  Cnt := 0;
  for I := 0 to N - 1 do
  begin
    X := Xs[I];
    R := Round(Raw[I]);
    M := 0.0;
    for Y := Max(0, R - B) to Min(FMH - 1, R + B) do
    begin
      X0 := Max(0, X - 1);
      X1 := Min(FMW - 1, X + 1);
      Y0 := Max(0, Y - 1);
      Y1 := Min(FMH - 1, Y + 1);
      S := 0.0;
      for C := 0 to 2 do
      begin
        J := C * FMN;
        V := (FMid[J + Y0 * FMW + X1] + 2.0 * FMid[J + Y * FMW + X1] +
          FMid[J + Y1 * FMW + X1] - FMid[J + Y0 * FMW + X0] -
          2.0 * FMid[J + Y * FMW + X0] - FMid[J + Y1 * FMW + X0]) / 8.0;
        S := S + V * V;
        V := (FMid[J + Y1 * FMW + X0] + 2.0 * FMid[J + Y1 * FMW + X] +
          FMid[J + Y1 * FMW + X1] - FMid[J + Y0 * FMW + X0] -
          2.0 * FMid[J + Y0 * FMW + X] - FMid[J + Y0 * FMW + X1]) / 8.0;
        S := S + V * V;
      end;
      M := Max(M, Sqrt(S / 3.0));
    end;
    Good[I] := M <= 0.055;
    if Good[I] then Inc(Cnt);
  end;
  if Cnt < 0.1 * N then
    for I := 0 to N - 1 do
      Good[I] := True;
  P0 := 0.0;
  P1 := 0.0;
  P2 := 0.0;
  if not Fit(2) then
    Fit(1);
  SetLength(Raw, N);
  for I := 0 to N - 1 do
    if not Good[I] then
    begin
      T := Xs[I] / FMW;
      Raw[I] := Max(Raw[I], P0 + P1 * T + P2 * T * T);
    end;
  Smooth(Raw, 0.015 * FML);
  FEdge := nil;
  SetLength(FEdge, FMW);
  for X := 0 to FMW - 1 do
    FEdge[X] := FMH;
  for I := 0 to N - 1 do
    FEdge[Xs[I]] := Raw[I];
  Result := EdgeDistance;
end;

// Odleglosc od brzegu rdzenia (FEdge), w srodku ujemna. False = pusty rdzen.
function TFingerFixer.EdgeDistance: Boolean;
var
  Under: TArray<Boolean>;
  Din: TArray<Single>;
  X, Y, I, Cnt: Integer;
begin
  Result := False;
  SetLength(Under, FMN);
  Cnt := 0;
  for Y := 0 to FMH - 1 do
    for X := 0 to FMW - 1 do
    begin
      Under[Y * FMW + X] := Y >= FEdge[X];
      if Under[Y * FMW + X] then Inc(Cnt);
    end;
  if Cnt = 0 then Exit;
  FDist := DistanceTo(Under, True, FMW, FMH);
  Din := DistanceTo(Under, False, FMW, FMH);
  for I := 0 to FMN - 1 do
    if Under[I] then
      FDist[I] := -Din[I];
  Result := True;
end;

// Krycie wedlug odleglosci od rdzenia: z tego, jak barwa przechodzi w okolice
// i jak znikaja szczegoly; do pomiaru dopasowana krzywa nieostrej krawedzi
procedure TFingerFixer.FitCover;
var
  Hist: TArray<Integer>;
  Cnt: TArray<Integer>;
  SumF, SumB: TArray<Double>;
  Det, Len: TArray<Double>;
  Nf, Nb: TArray<Integer>;
  Prof, Pos, Avg, W: TArray<Double>;
  X, Y, C, I, K, P, N, Kind, Need, Ri, Oi: Integer;
  D, V, S, Best, R, O, Low: Double;
  Use: Boolean;
begin
  SetLength(SumF, FMW * 3);
  SetLength(SumB, FMW * 3);
  SetLength(Det, FMW);
  SetLength(Len, FMW);
  SetLength(Nf, FMW);
  SetLength(Nb, FMW);
  for Y := 0 to FMH - 1 do
    for X := 0 to FMW - 1 do
    begin
      P := Y * FMW + X;
      D := FDist[P] / FML;
      if (D >= -0.015) and (D <= 0.005) then
      begin
        Inc(Nf[X]);
        for C := 0 to 2 do
          SumF[C * FMW + X] := SumF[C * FMW + X] + FMid[C * FMN + P];
      end;
      if (D >= 0.14) and (D <= 0.22) then
      begin
        Inc(Nb[X]);
        Det[X] := Det[X] + FMidDet[P];
        for C := 0 to 2 do
          SumB[C * FMW + X] := SumB[C * FMW + X] + FMid[C * FMN + P];
      end;
    end;
  for X := 0 to FMW - 1 do
    if (Nf[X] > 0) and (Nb[X] > 0) and (FEdge[X] < FMH) then
    begin
      Det[X] := Det[X] / Nb[X];
      for C := 0 to 2 do
      begin
        SumB[C * FMW + X] := SumB[C * FMW + X] / Nb[X];
        SumF[C * FMW + X] := SumF[C * FMW + X] / Nf[X] - SumB[C * FMW + X];
        Len[X] := Len[X] + Sqr(SumF[C * FMW + X]);
      end;
    end
    else
      Det[X] := 0.0;
  // 28% najnizszych wartosci w kazdym przedziale odleglosci, dwa pomiary
  SetLength(Hist, 2 * cBins * 201);
  SetLength(Cnt, 2 * cBins);
  for Y := 0 to FMH - 1 do
    for X := 0 to FMW - 1 do
    begin
      P := Y * FMW + X;
      D := FDist[P] / FML;
      if (D <= 0.0) or (D >= 0.1999) then Continue;
      I := Trunc(D / 0.005);
      for Kind := 0 to 1 do
      begin
        if Kind = 0 then
          Use := Len[X] > 0.0064
        else
          Use := Det[X] > 3.0 * FDetLevel;
        if not Use then Continue;
        V := 0.0;
        if Kind = 0 then
        begin
          for C := 0 to 2 do
            V := V + (FMid[C * FMN + P] - SumB[C * FMW + X]) * SumF[C * FMW + X];
          V := V / Len[X];
        end
        else
          V := 1.0 - (FMidDet[P] - FDetLevel) / Max(0.000001, Det[X] - FDetLevel);
        K := Kind * cBins + I;
        Inc(Cnt[K]);
        K := K * 201 + EnsureRange(Round(Clamp01(V) * 200), 0, 200);
        Inc(Hist[K]);
      end;
    end;
  SetLength(Prof, cBins);
  SetLength(Pos, cBins);
  N := 0;
  for I := 0 to cBins - 1 do
  begin
    S := 0.0;
    C := 0;
    for Kind := 0 to 1 do
    begin
      K := Kind * cBins + I;
      if Cnt[K] = 0 then Continue;
      Need := Round(Cnt[K] * 0.28);
      P := 0;
      X := 0;
      while (X < 200) and (P + Hist[K * 201 + X] <= Need) do
      begin
        P := P + Hist[K * 201 + X];
        Inc(X);
      end;
      S := S + X / 200;
      Inc(C);
    end;
    if C = 0 then Continue;
    Prof[N] := S / C;
    Pos[N] := (I + 0.5) * 0.005;
    Inc(N);
  end;
  FFitR := 0.05;
  FFitD := 0.03;
  if N >= 3 then
  begin
    SetLength(Avg, N);
    SetLength(W, N);
    Low := 1e9;
    for I := 0 to N - 1 do
    begin
      Avg[I] := (Prof[Max(0, I - 1)] + Prof[I] + Prof[Min(N - 1, I + 1)]) / 3.0;
      Low := Min(Low, Avg[I]);
      if Avg[I] <= Low + 0.025 then W[I] := 1.0;
    end;
    Best := 1e9;
    for Ri := 0 to 35 do
      for Oi := 0 to 48 do
      begin
        R := 0.025 + 0.003 * Ri;
        O := -0.02 + 0.0025 * Oi;
        S := 0.0;
        for I := 0 to N - 1 do
        begin
          V := DiscCover((Pos[I] - O) / R) - Avg[I];
          if V > 0 then
            S := S + W[I] * V
          else
            S := S - 0.25 * W[I] * V;
        end;
        if S < Best then
        begin
          Best := S;
          FFitR := R;
          FFitD := O;
        end;
      end;
  end;
  FMidA := nil;
  SetLength(FMidA, FMN);
  for I := 0 to FMN - 1 do
    FMidA[I] := DiscCover((FDist[I] / FML - FFitD) / FFitR);
end;

// Usrednianie wzdluz brzegu palca: kolumny przelozone tak, ze wiersz to stala
// odleglosc od rdzenia (FIsoLo + numer wiersza), potem zwykle rozmycie.
// Wynik zostaje w tym ukladzie; IsoBack wraca do obrazu.
function TFingerFixer.IsoSmooth(const AData: TArray<Single>; ASv,
  ASh: Double): TArray<Single>;
var
  Res: TArray<Single>;
  Planes, N, X, Y, R, C, P: Integer;
  T, D0, D1, F: Double;
  W: TArray<Single>;
begin
  Planes := Length(AData) div FMN;
  N := FIsoN * FMW;
  SetLength(Res, N * Planes);
  SetLength(W, N);
  for X := 0 to FMW - 1 do
  begin
    Y := FMH - 1;
    for R := 0 to FIsoN - 1 do
    begin
      T := FIsoLo + R;
      if FDist[(FMH - 1) * FMW + X] > T then Continue;
      while (Y > 0) and (FDist[(Y - 1) * FMW + X] < T) do Dec(Y);
      if Y = 0 then Break;
      P := Y * FMW + X;
      D0 := FDist[P];
      D1 := FDist[P - FMW];
      F := 0.0;
      if D1 > D0 + 0.0001 then F := Clamp01((T - D0) / (D1 - D0));
      W[R * FMW + X] := 1.0;
      for C := 0 to Planes - 1 do
        Res[C * N + R * FMW + X] := AData[C * FMN + P] * (1.0 - F) +
          AData[C * FMN + P - FMW] * F;
    end;
  end;
  Res := Blurred(Res, FMW, FIsoN, ASv, ASh);
  W := Blurred(W, FMW, FIsoN, ASv, ASh);
  for C := 0 to Planes - 1 do
    for P := 0 to N - 1 do
      Res[C * N + P] := Res[C * N + P] / (W[P] + 0.000001);
  Result := Res;
end;

function TFingerFixer.IsoBack(const AData: TArray<Single>): TArray<Single>;
var
  Res: TArray<Single>;
  Planes, N, X, Y, C, P, R: Integer;
  T: Double;
begin
  N := FIsoN * FMW;
  Planes := Length(AData) div N;
  SetLength(Res, FMN * Planes);
  for Y := 0 to FMH - 1 do
    for X := 0 to FMW - 1 do
    begin
      P := Y * FMW + X;
      T := Max(0.0, Min(FIsoN - 1.0, FDist[P] - FIsoLo));
      R := Min(FIsoN - 2, Trunc(T));
      T := T - R;
      for C := 0 to Planes - 1 do
        Res[C * FMN + P] := AData[C * N + R * FMW + X] * (1.0 - T) +
          AData[C * N + (R + 1) * FMW + X] * T;
    end;
  Result := Res;
end;

procedure TFingerFixer.SolveChannels(ALo, AHi: Integer);
var
  C, O, S, I, P, X, Y, N, W: Integer;
  V, D, K: Double;
begin
  W := FSolW1;
  N := FSolW1 * FSolH1;
  for C := ALo to AHi do
  begin
    O := C * N;
    for S := 1 to FSolSteps do
      for I := 0 to FSolCount - 1 do
      begin
        P := FSolIdx[I];
        X := P mod W;
        Y := P div W;
        V := 0.0;
        D := 0.000001;
        // wagi: w prawo, w dol, w dol-prawo, w dol-lewo
        if X < W - 1 then
        begin
          K := FSolW[P];
          V := V + K * FSolV[O + P + 1];
          D := D + K;
        end;
        if X > 0 then
        begin
          K := FSolW[P - 1];
          V := V + K * FSolV[O + P - 1];
          D := D + K;
        end;
        if Y < FSolH1 - 1 then
        begin
          K := FSolW[N + P];
          V := V + K * FSolV[O + P + W];
          D := D + K;
          if X < W - 1 then
          begin
            K := FSolW[2 * N + P];
            V := V + K * FSolV[O + P + W + 1];
            D := D + K;
          end;
          if X > 0 then
          begin
            K := FSolW[3 * N + P];
            V := V + K * FSolV[O + P + W - 1];
            D := D + K;
          end;
        end;
        if Y > 0 then
        begin
          K := FSolW[N + P - W];
          V := V + K * FSolV[O + P - W];
          D := D + K;
          if X > 0 then
          begin
            K := FSolW[2 * N + P - W - 1];
            V := V + K * FSolV[O + P - W - 1];
            D := D + K;
          end;
          if X < W - 1 then
          begin
            K := FSolW[3 * N + P - W + 1];
            V := V + K * FSolV[O + P - W + 1];
            D := D + K;
          end;
        end;
        FSolV[O + P] := FSolV[O + P] + 1.93 * (V / D - FSolV[O + P]);
      end;
  end;
end;

// Wypelnienie dziury barwa z jej brzegu; dyfuzja idzie latwiej wzdluz
// struktur obrazu i w glab palca. AValue w dziurze to wartosci poczatkowe.
procedure TFingerFixer.Solve(AValue: TArray<Single>; const AHole: TArray<Boolean>;
  const ADistance: TArray<Single>; AWidth, AHeight, ASteps: Integer);
var
  G, M, T, Din, Q: TArray<Single>;
  Ok, Ok2: TArray<Boolean>;
  Kap, C2, S2, Nx, Ny: TArray<Single>;
  N, I, X, Y, X0, X1, Y0, Y1, K, J, Dx, Dy: Integer;
  Gx, Gy, A, B, C, R, L: Double;

  function Way(APos: Integer): Double;
  var
    Sn, Sq2: Double;
  begin
    Sq2 := 1.0;
    if (Dx <> 0) and (Dy <> 0) then Sq2 := 0.5;
    Sn := 0.85 * (1.0 - Kap[APos]);
    Result := ((1.0 - Kap[APos] - Sn) +
      Kap[APos] * Sq2 * (Dx * Dx * (1.0 - C2[APos]) * 0.5 - Dx * Dy * S2[APos] +
      Dy * Dy * (1.0 + C2[APos]) * 0.5) +
      Sn * Sq2 * Sqr(Dx * Nx[APos] + Dy * Ny[APos])) * Sq2;
  end;

begin
  N := AWidth * AHeight;
  SetLength(G, N);
  for I := 0 to N - 1 do
    G[I] := Luma(AValue[I], AValue[N + I], AValue[2 * N + I]);
  G := Blurred(G, AWidth, AHeight, 1.0, 1.0);
  // kierunek struktur mierzony tylko poza dziura, dwa piksele od niej
  SetLength(Ok, N);
  for I := 0 to N - 1 do
    Ok[I] := not AHole[I];
  for K := 1 to 2 do
  begin
    Ok2 := Copy(Ok);
    for Y := 0 to AHeight - 1 do
      for X := 0 to AWidth - 1 do
      begin
        I := Y * AWidth + X;
        if X > 0 then Ok[I] := Ok[I] and Ok2[I - 1];
        if X < AWidth - 1 then Ok[I] := Ok[I] and Ok2[I + 1];
        if Y > 0 then Ok[I] := Ok[I] and Ok2[I - AWidth];
        if Y < AHeight - 1 then Ok[I] := Ok[I] and Ok2[I + AWidth];
      end;
  end;
  SetLength(M, N);
  SetLength(T, N * 3);
  for Y := 0 to AHeight - 1 do
    for X := 0 to AWidth - 1 do
    begin
      I := Y * AWidth + X;
      if not Ok[I] then Continue;
      X0 := Max(0, X - 1);
      X1 := Min(AWidth - 1, X + 1);
      Y0 := Max(0, Y - 1);
      Y1 := Min(AHeight - 1, Y + 1);
      Gx := (G[Y0 * AWidth + X1] + 2.0 * G[Y * AWidth + X1] + G[Y1 * AWidth + X1] -
        G[Y0 * AWidth + X0] - 2.0 * G[Y * AWidth + X0] - G[Y1 * AWidth + X0]) / 8.0;
      Gy := (G[Y1 * AWidth + X0] + 2.0 * G[Y1 * AWidth + X] + G[Y1 * AWidth + X1] -
        G[Y0 * AWidth + X0] - 2.0 * G[Y0 * AWidth + X] - G[Y0 * AWidth + X1]) / 8.0;
      M[I] := 1.0;
      T[I] := Gx * Gx;
      T[N + I] := Gy * Gy;
      T[2 * N + I] := Gx * Gy;
    end;
  L := 0.04 * Max(AWidth, AHeight);
  M := Blurred(M, AWidth, AHeight, L, L);
  T := Blurred(T, AWidth, AHeight, L, L);
  Din := DistanceTo(AHole, False, AWidth, AHeight);
  SetLength(Kap, N);
  SetLength(C2, N);
  SetLength(S2, N);
  SetLength(Nx, N);
  SetLength(Ny, N);
  for Y := 0 to AHeight - 1 do
    for X := 0 to AWidth - 1 do
    begin
      I := Y * AWidth + X;
      A := T[I] / (M[I] + 0.000001);
      B := T[N + I] / (M[I] + 0.000001);
      C := T[2 * N + I] / (M[I] + 0.000001);
      R := Sqrt(Sqr(A - B) + 4.0 * C * C);
      Kap[I] := 0.8 * R / (A + B + 0.0000001) *
        Exp(-Din[I] / (0.06 * Max(AWidth, AHeight)));
      C2[I] := 1.0;
      if R > 0.000000000001 then
      begin
        C2[I] := (A - B) / R;
        S2[I] := 2.0 * C / R;
      end;
      X0 := Max(0, X - 1);
      X1 := Min(AWidth - 1, X + 1);
      Y0 := Max(0, Y - 1);
      Y1 := Min(AHeight - 1, Y + 1);
      Gx := (ADistance[Y * AWidth + X1] - ADistance[Y * AWidth + X0]) / (X1 - X0);
      Gy := (ADistance[Y1 * AWidth + X] - ADistance[Y0 * AWidth + X]) / (Y1 - Y0);
      R := Sqrt(Gx * Gx + Gy * Gy) + 0.000001;
      Nx[I] := Gx / R;
      Ny[I] := Gy / R;
    end;
  SetLength(Q, N * 4);
  for K := 0 to 3 do
  begin
    Dx := 1;
    Dy := 1;
    if K = 0 then Dy := 0;
    if K = 1 then Dx := 0;
    if K = 3 then Dx := -1;
    for Y := 0 to AHeight - 1 - Dy do
      for X := Max(0, -Dx) to AWidth - 1 - Max(0, Dx) do
      begin
        I := Y * AWidth + X;
        J := I + Dy * AWidth + Dx;
        Q[K * N + I] := 0.5 * (Way(I) + Way(J));
      end;
  end;
  FSolIdx := nil;
  SetLength(FSolIdx, N);
  FSolCount := 0;
  for I := 0 to N - 1 do
    if AHole[I] then
    begin
      FSolIdx[FSolCount] := I;
      Inc(FSolCount);
    end;
  FSolV := AValue;
  FSolW := Q;
  FSolW1 := AWidth;
  FSolH1 := AHeight;
  FSolSteps := ASteps;
  ParFor(3, 1, SolveChannels);
  FSolV := nil;
  FSolW := nil;
  FSolIdx := nil;
end;

// Okolica przedluzona pod palec i barwa palca usredniona wzdluz brzegu
// Przy linii granicznej: przepalona biel nad palcem (smietnik) nie nadaje barwy
// zaslonietej czesci, chyba ze bialo jest prawie wszedzie (niebo).
procedure TFingerFixer.SkipWhite(const AValue, ADist: TArray<Single>;
  AHole: TArray<Boolean>; AWidth, AHeight: Integer);
var
  W: TArray<Single>;
  I, N, All, Cnt: Integer;
  Near: Double;
begin
  if not FLineOn then Exit;
  N := AWidth * AHeight;
  Near := 0.25 * Max(FW, FH);
  SetLength(W, N);
  All := 0;
  Cnt := 0;
  for I := 0 to N - 1 do
  begin
    if Min(AValue[I], Min(AValue[I + N], AValue[I + 2 * N])) > 0.88 then W[I] := 1.0;
    if AHole[I] or (ADist[I] > Near) then Continue;
    Inc(All);
    if W[I] > 0.5 then Inc(Cnt);
  end;
  if Cnt > 0.5 * All then Exit;
  W := SquareMax(W, AWidth, AHeight, 2, 1.0);
  for I := 0 to N - 1 do
    if W[I] > 0.5 then AHole[I] := True;
end;

procedure TFingerFixer.FingerColour;
var
  Pw, Ph, N, Wn, I, X, C, R, Best: Integer;
  V, D, A, T, Den, Num, Wa, Edge, F: TArray<Single>;
  Hole: TArray<Boolean>;
  Have: TArray<Boolean>;
  K, W, Lo, Hi, Mid: Double;
  Sum: array[0..2] of Double;
begin
  K := Min(1.0, cSolve / Max(FMW, FMH));
  Pw := Max(8, Round(FMW * K));
  Ph := Max(8, Round(FMH * K));
  N := Pw * Ph;
  V := Resized(FMid, FMW, FMH, Pw, Ph);
  D := Resized(FDist, FMW, FMH, Pw, Ph);
  A := Resized(FMidA, FMW, FMH, Pw, Ph);
  SetLength(Hole, N);
  for C := 0 to 2 do
    Sum[C] := 0.0;
  Best := 0;
  for I := 0 to N - 1 do
    Hole[I] := A[I] > 0.05;
  T := Copy(D);
  for I := 0 to N - 1 do
    T[I] := T[I] * Max(FW, FH) / FML;
  SkipWhite(V, T, Hole, Pw, Ph);
  for I := 0 to N - 1 do
  begin
    if not Hole[I] then
    begin
      Inc(Best);
      for C := 0 to 2 do
        Sum[C] := Sum[C] + V[C * N + I];
    end;
  end;
  for I := 0 to N - 1 do
    if Hole[I] then
      for C := 0 to 2 do
        V[C * N + I] := Sum[C] / Max(1, Best);
  Solve(V, Hole, D, Pw, Ph, 350);
  FMidMu := Resized(V, Pw, Ph, FMW, FMH);

  FIsoLo := Round(-0.04 * FML);
  FIsoN := Round(0.16 * FML) - FIsoLo + 1;
  SetLength(T, FMN * 3);
  SetLength(Den, FMN);
  SetLength(Wa, FMN);
  SetLength(Num, FMN * 3);
  for I := 0 to FMN - 1 do
  begin
    K := FMidA[I];
    W := K * Ramp(0.40, 0.55, K) * (1.0 - Ramp(0.80, 0.92, K));
    Den[I] := K * K;
    Wa[I] := W * K;
    for C := 0 to 2 do
    begin
      Mid := FMid[C * FMN + I] - (1.0 - K) * FMidMu[C * FMN + I];
      T[C * FMN + I] := K * Mid;
      Num[C * FMN + I] := W * Mid;
    end;
  end;
  T := IsoSmooth(T, 0.012 * FML, 0.045 * FML);
  Num := IsoSmooth(Num, 0.012 * FML, 0.045 * FML);
  Den := IsoSmooth(Den, 0.012 * FML, 0.045 * FML);
  Wa := IsoSmooth(Wa, 0.012 * FML, 0.045 * FML);
  // odleglosc, w ktorej krycie wynosi 0,65
  Lo := -1.0;
  Hi := 1.0;
  for I := 1 to 30 do
  begin
    Mid := (Lo + Hi) / 2.0;
    if DiscCover(Mid) > 0.65 then Lo := Mid else Hi := Mid;
  end;
  R := EnsureRange(Round((FFitD + Lo * FFitR) * FML) - FIsoLo, 0, FIsoN - 1);
  Wn := FIsoN * FMW;
  SetLength(Edge, FMW * 3);
  SetLength(Have, FMW);
  for X := 0 to FMW - 1 do
  begin
    Have[X] := Wa[R * FMW + X] > 0.02;
    if Have[X] then
      for C := 0 to 2 do
        Edge[C * FMW + X] := Num[C * Wn + R * FMW + X] / Wa[R * FMW + X];
  end;
  for X := 0 to FMW - 1 do
    if not Have[X] then
    begin
      Best := -1;
      for I := 0 to FMW - 1 do
        if Have[I] and ((Best < 0) or (Abs(I - X) < Abs(Best - X))) then Best := I;
      for C := 0 to 2 do
        if Best >= 0 then
          Edge[C * FMW + X] := Edge[C * FMW + Best]
        else
          Edge[C * FMW + X] := FFc[C];
    end;
  SetLength(F, Wn * 3);
  for I := 0 to Wn - 1 do
    for C := 0 to 2 do
      F[C * Wn + I] := Clamp01((T[C * Wn + I] + 0.15 * Edge[C * FMW + I mod FMW]) /
        (Den[I] + 0.15));
  FMidF := IsoBack(F);
end;

// Zakres barw czystej okolicy (FMin, FMax): poza niego wynik nie wychodzi
procedure TFingerFixer.ColourRange;
var
  Q, A, T, Lo, Hi: TArray<Single>;
  Rw, Rh, N, I, C, X, Y, J, Dx, Dy, Left, Pass: Integer;
  K, Bl, Bh: Double;
begin
  K := Min(1.0, cRange / Max(FW, FH));
  Rw := Max(8, Round(FW * K));
  Rh := Max(8, Round(FH * K));
  N := Rw * Rh;
  Q := Resized(Blurred(FImg, FW, FH, 2.0 * FU, 2.0 * FU), FW, FH, Rw, Rh);
  A := Resized(FA, FW, FH, Rw, Rh);
  Lo := Copy(Q);
  Hi := Copy(Q);
  for I := 0 to N - 1 do
    if A[I] >= 0.12 then
      for C := 0 to 2 do
      begin
        Lo[C * N + I] := 9.0;
        Hi[C * N + I] := -9.0;
      end;
  Lo := SquareMax(Lo, Rw, Rh, 16, -1.0);
  Hi := SquareMax(Hi, Rw, Rh, 16, 1.0);
  // miejsca bez czystej okolicy: wartosc od najblizszych
  Left := 1;
  Pass := 0;
  while (Left > 0) and (Pass < 200) do
  begin
    Left := 0;
    T := Copy(Hi);
    for Y := 0 to Rh - 1 do
      for X := 0 to Rw - 1 do
      begin
        I := Y * Rw + X;
        if T[I] > -1.0 then Continue;
        J := -1;
        for Dy := Max(0, Y - 1) to Min(Rh - 1, Y + 1) do
          for Dx := Max(0, X - 1) to Min(Rw - 1, X + 1) do
            if (J < 0) and (T[Dy * Rw + Dx] > -1.0) then J := Dy * Rw + Dx;
        if J < 0 then
          Inc(Left)
        else
          for C := 0 to 2 do
          begin
            Bl := Lo[C * N + J];
            Bh := Hi[C * N + J];
            Lo[C * N + I] := Bl;
            Hi[C * N + I] := Bh;
          end;
      end;
    Inc(Pass);
  end;
  FMin := Resized(Blurred(Lo, Rw, Rh, 6.0, 6.0), Rw, Rh, FW, FH);
  FMax := Resized(Blurred(Hi, Rw, Rh, 6.0, 6.0), Rw, Rh, FW, FH);
end;

// Krycie nie moze byc wieksze, niz pozwala zakres barw okolicy. Bez tego
// ciemny przedmiot wychodzi czarna plama, a jasny wybielony.
procedure TFingerFixer.LimitCover(const ADist, AColour: TArray<Single>);
var
  B, Cut, Lum, Eps, Bound: TArray<Single>;
  I, C, R: Integer;
  K, F, V, Lo, Hi: Double;
begin
  B := Blurred(FImg, FW, FH, 1.2 * FU, 1.2 * FU);
  SetLength(Bound, FN);
  SetLength(Cut, FN);
  SetLength(Lum, FN);
  SetLength(Eps, FN);
  for I := 0 to FN - 1 do
  begin
    K := 1.0;
    for C := 0 to 2 do
    begin
      F := AColour[C * FN + I];
      V := B[C * FN + I];
      Lo := FMin[C * FN + I];
      Hi := FMax[C * FN + I];
      if F > Lo + 0.12 then K := Min(K, (V - Lo + 0.02) / (F - Lo));
      if F < Hi - 0.12 then K := Min(K, (Hi + 0.02 - V) / (Hi - F));
    end;
    Bound[I] := Min(1.0 * FA[I], Clamp01(K));
    Cut[I] := Bound[I] - FA[I];
    Lum[I] := Luma(FImg[I], FImg[I + FN], FImg[I + 2 * FN]);
    Eps[I] := 0.0001;
  end;
  R := Max(1, Round(4.0 * FU));
  Cut := SquareMax(Cut, FW, FH, R, -1.0);
  Cut := GuidedMean(Cut, Lum, Eps, FW, FH, Max(1, Round(6.0 * FU)));
  for I := 0 to FN - 1 do
  begin
    V := Max(0.0, Min(1.0 * Bound[I], FA[I] + Min(0.0, 1.0 * Cut[I])));
    // w srodku palca nic nie widac, tam ograniczenie nie ma sensu
    K := Ramp(-0.012, 0.010, ADist[I] / Max(FW, FH));
    FA[I] := FA[I] + (V - FA[I]) * K;
  end;
end;

// Biale juz tam, gdzie palec ledwo siega, jest biale naprawde: to przedmiot, a
// nie poswiata palca (przepalony smietnik przy jezdni). Od takiego miejsca w
// strone palca krycie zerowe, dopoki jest bialo: do linii granicznej, a bez niej
// do miejsca, w ktorym nic juz nie widac. ASide: odleglosc od linii.
procedure TFingerFixer.KeepWhite(const ASide: TArray<Single>);
var
  Keep: TArray<Single>;
  X, Y, I, Gap: Integer;
  On: Boolean;
  K: Double;
begin
  SetLength(Keep, FN);
  for X := 0 to FW - 1 do
  begin
    On := False;
    Gap := 0;
    for Y := 0 to FH - 1 do
    begin
      I := Y * FW + X;
      if Min(FImg[I], Min(FImg[I + FN], FImg[I + 2 * FN])) > 0.88 then
      begin
        Gap := 0;
        if (FA[I] > 0.005) and (FA[I] < 0.55) then On := True;
      end
      else
      begin
        Inc(Gap);
        if Gap > 3.0 * FU then On := False;
      end;
      if On then Keep[I] := 1.0;
    end;
  end;
  Keep := Blurred(Keep, FW, FH, 2.0 * FU, 5.0 * FU);
  for I := 0 to FN - 1 do
  begin
    if FLineOn then
      K := 1.0 - Ramp(-6.0 * FU, 6.0 * FU, ASide[I])
    else
      K := 1.0 - Ramp(0.70, 0.90, FA[I]);
    FA[I] := FA[I] * (1.0 - K * Clamp01(1.6 * Keep[I] - 0.3));
  end;
end;

// Wszystkie mapy potrzebne do Apply; liczone od nowa po przesunieciu linii
procedure TFingerFixer.BuildMaps;
var
  Dist, Fin, Mu, Mur, Lum, Eps, Low, T, G, E, Vis, Wg, M, V, D, A: TArray<Single>;
  Hole, Use: TArray<Boolean>;
  I, C, X, Y, X0, X1, Pw, Ph, N, R: Integer;
  K, Q, S, Len, Level, Dv, Dy, Gy, Gc, Hy, Lim, Bm, O, Z: Double;
begin
  FA := Resized(FMidA, FMW, FMH, FW, FH);
  Dist := Resized(FDist, FMW, FMH, FW, FH);
  Fin := Resized(FMidF, FMW, FMH, FW, FH);
  Mu := Resized(FMidMu, FMW, FMH, FW, FH);
  Q := Max(FW, FH) / FML;
  // odleglosc od linii granicznej, dodatnia po stronie palca
  SetLength(E, FN);
  if FLineOn then
    for X := 0 to FW - 1 do
    begin
      X0 := Max(0, X - 2);
      X1 := Min(FW - 1, X + 2);
      Len := Sqrt(1.0 + Sqr((FLine[X1] - FLine[X0]) / (X1 - X0)));
      for Y := 0 to FH - 1 do
        E[Y * FW + X] := (Y - FLine[X]) / Len;
    end;
  SetLength(Lum, FN);
  SetLength(Eps, FN);
  for I := 0 to FN - 1 do
  begin
    Dist[I] := Dist[I] * Q;
    FA[I] := Min(cMaxCover, 1.0 * FA[I]);
    Lum[I] := Luma(FImg[I], FImg[I + FN], FImg[I + 2 * FN]);
  end;
  KeepWhite(E);
  ColourRange;
  LimitCover(Dist, Fin);

  // ile widac: szczegol silniejszy od szumu w srodku palca
  FIsoLo := -20;
  FIsoN := 91;
  Vis := Blurred(Lum, FW, FH, 5.0 * FU, 5.0 * FU);
  for I := 0 to FN - 1 do
    Vis[I] := Lum[I] - Vis[I];
  G := Resized(IsoBack(IsoSmooth(Resized(Vis, FW, FH, FMW, FMH), 3.0, 40.0)),
    FMW, FMH, FW, FH);
  for I := 0 to FN - 1 do
    Vis[I] := Vis[I] - G[I] * Ramp(0.30, 0.60, FA[I]);
  Vis := Blurred(Vis, FW, FH, 1.2 * FU, 1.2 * FU);
  for I := 0 to FN - 1 do
    Vis[I] := Vis[I] * Vis[I];
  Vis := Blurred(Vis, FW, FH, 4.0 * FU, 4.0 * FU);
  SetLength(Use, FN);
  N := 0;
  for I := 0 to FN - 1 do
  begin
    Vis[I] := Sqrt(Max(0.0, 1.0 * Vis[I]));
    Use[I] := Dist[I] < -0.03 * Max(FW, FH);
    if Use[I] then Inc(N);
  end;
  Level := 0.004;
  if N > 50 then Level := PartOf(Vis, Use, 0, FN, 0.90, 0.1);
  Level := Max(0.0045, 1.4 * Level);
  for I := 0 to FN - 1 do
    Vis[I] := Ramp(0.8 * Level, 1.4 * Level, Vis[I]);
  R := Max(1, Round(7.0 * FU));
  T := SquareMax(SquareMax(Vis, FW, FH, R, 1.0), FW, FH, R, -1.0);
  for I := 0 to FN - 1 do
    Vis[I] := Max(Vis[I], T[I]);
  FVis := Blurred(Vis, FW, FH, 3.0 * FU, 3.0 * FU);
  // za linia wypelniane jest tylko to, czego na pewno nie widac
  if FLineOn then
    for I := 0 to FN - 1 do
      FVis[I] := Max(1.0 * FVis[I], 1.0 - Ramp(-6.0 * FU, 10.0 * FU, E[I]));

  // obraz bez drobnych szczegolow, z zachowanymi konturami
  for I := 0 to FN - 1 do
    Eps[I] := Sqr(0.022 * (1.0 - 0.75 * FA[I]));
  Low := GuidedMean(FImg, Lum, Eps, FW, FH, Max(2, Round(8.0 * FU)));
  SetLength(T, FN * 3);
  for I := 0 to FN * 3 - 1 do
    T[I] := FImg[I] - Low[I];
  // to, co stale wzdluz brzegu, jest poswiata palca, nie szczegolem
  G := Resized(IsoBack(IsoSmooth(Resized(T, FW, FH, FMW, FMH), 3.0, 40.0)),
    FMW, FMH, FW, FH);
  FLow := nil;
  SetLength(FLow, FN * 3);
  for I := 0 to FN * 3 - 1 do
    FLow[I] := Low[I] + G[I] * Ramp(0.30, 0.60, FA[I mod FN]);

  // odjecie palca od tego obrazu
  Mur := Blurred(Mu, FW, FH, 12.0 * FU, 12.0 * FU);
  FBase := nil;
  SetLength(FBase, FN * 3);
  SetLength(Wg, FN);
  for I := 0 to FN - 1 do
  begin
    Q := Max(1.0 - FA[I], 0.22);
    for C := 0 to 2 do
      FBase[C * FN + I] := Max(-0.2, Min(1.2, (Low[C * FN + I] - FA[I] *
        Fin[C * FN + I]) / Q + (1.0 - (1.0 - FA[I]) / Q) * Mu[C * FN + I]));
    S := Luma(FBase[I], FBase[I + FN], FBase[I + 2 * FN]) -
      Luma(Mur[I], Mur[I + FN], Mur[I + 2 * FN]);
    Wg[I] := Exp(-Sqr(S / 0.20));
    for C := 0 to 2 do
      T[C * FN + I] := (FBase[C * FN + I] - Mur[C * FN + I]) * Wg[I];
  end;
  // smuga rownolegla do brzegu to blad krycia: srednia wzdluz niego ma sie
  // zgadzac z okolica
  G := IsoSmooth(Resized(T, FW, FH, FMW, FMH), 2.0, 45.0);
  V := IsoSmooth(Resized(Wg, FW, FH, FMW, FMH), 2.0, 45.0);
  N := FIsoN * FMW;
  for I := 0 to N * 3 - 1 do
    G[I] := G[I] / (V[I mod N] + 0.05);
  G := Resized(IsoBack(G), FMW, FMH, FW, FH);
  for I := 0 to FN - 1 do
  begin
    K := Ramp(0.03, 0.15, FA[I]);
    for C := 0 to 2 do
    begin
      FBase[C * FN + I] := FBase[C * FN + I] - K * G[C * FN + I];
      T[C * FN + I] := (FBase[C * FN + I] - Mur[C * FN + I]) * Wg[I];
    end;
  end;
  T := Blurred(T, FW, FH, 18.0 * FU, 18.0 * FU);
  Wg := Blurred(Wg, FW, FH, 18.0 * FU, 18.0 * FU);
  SetLength(M, FN);
  SetLength(V, FN * 3);
  for I := 0 to FN - 1 do
  begin
    K := Ramp(0.40, 0.80, FA[I]) / (Wg[I] + 0.05);
    for C := 0 to 2 do
      FBase[C * FN + I] := FBase[C * FN + I] - K * T[C * FN + I];
    Dy := Luma(FBase[I] - Mur[I], FBase[I + FN] - Mur[I + FN],
      FBase[I + 2 * FN] - Mur[I + 2 * FN]);
    K := 1.0 - 0.85 * Ramp(0.45, 0.85, FA[I]);
    for C := 0 to 2 do
    begin
      Dv := FBase[C * FN + I] - Mur[C * FN + I];
      FBase[C * FN + I] := Mur[C * FN + I] + Dy + (Dv - Dy) * K;
    end;
    // wynik przy zwyklych ustawieniach: z niego bierze barwe wypelnienie
    Gy := Min(1.0 / (1.0 - FA[I]), 1.0 + 3.5 * FVis[I]);
    Gc := Min(Gy, 1.8) * (1.0 - Ramp(0.60, 0.85, FA[I]));
    Hy := Luma(FImg[I] - FLow[I], FImg[I + FN] - FLow[I + FN],
      FImg[I + 2 * FN] - FLow[I + 2 * FN]);
    Lim := Ramp(0.05, 0.25, FA[I]);
    for C := 0 to 2 do
    begin
      O := FBase[C * FN + I] + Gy * Hy +
        Gc * (FImg[C * FN + I] - FLow[C * FN + I] - Hy);
      Z := Max(FMin[C * FN + I] - 0.03, Min(FMax[C * FN + I] + 0.03, O));
      V[C * FN + I] := O + (Z - O) * Lim;
    end;
    M[I] := FillPart(FA[I], FVis[I], 0.5);
  end;
  T := Blurred(V, FW, FH, 4.0 * FU, 4.0 * FU);
  for I := 0 to FN - 1 do
  begin
    Bm := Ramp(0.20, 0.45, FA[I]);
    // tuz przy linii granicznej wypelnienie zaczyna sie od tego, co tam jest
    K := 0.10;
    if FLineOn and (E[I] < 14.0 * FU) then K := 1.0;
    for C := 0 to 2 do
    begin
      Q := Mur[C * FN + I] + Max(-K, Min(K, T[C * FN + I] - Mur[C * FN + I]));
      V[C * FN + I] := Clamp01(V[C * FN + I] * (1.0 - Bm) + Q * Bm);
    end;
  end;
  K := Min(1.0, cSolve / Max(FW, FH));
  Pw := Max(8, Round(FW * K));
  Ph := Max(8, Round(FH * K));
  N := Pw * Ph;
  V := Resized(V, FW, FH, Pw, Ph);
  D := Resized(Dist, FW, FH, Pw, Ph);
  A := Resized(FA, FW, FH, Pw, Ph);
  T := Resized(M, FW, FH, Pw, Ph);
  G := Resized(Mur, FW, FH, Pw, Ph);
  SetLength(Hole, N);
  for I := 0 to N - 1 do
    Hole[I] := (T[I] > 0.35) or (A[I] > 0.85);
  SkipWhite(V, D, Hole, Pw, Ph);
  for I := 0 to N - 1 do
  begin
    if Hole[I] then
      for C := 0 to 2 do
        V[C * N + I] := G[C * N + I];
  end;
  Solve(V, Hole, D, Pw, Ph, 250);
  FFill := Blurred(Resized(V, Pw, Ph, FW, FH), FW, FH, 4.0 * FU, 4.0 * FU);
  FShade := Blurred(M, FW, FH, 0.03 * Max(FW, FH), 0.03 * Max(FW, FH));

  // ziarno zdjecia obok palca
  T := Blurred(Lum, FW, FH, 1.5 * FU, 1.5 * FU);
  for I := 0 to FN - 1 do
  begin
    T[I] := Abs(Lum[I] - T[I]);
    Use[I] := (FA[I] <= 0.01) and (Dist[I] < 0.3 * Max(FW, FH));
  end;
  FGrain := Max(0.006, Min(0.016, 1.4826 * PartOf(T, Use, 0, FN, 0.5, 0.1)));
end;

// Kafelek ziarna o odchyleniu 1. Zawsze ten sam.
procedure TFingerFixer.BuildNoise;
var
  T: TArray<Single>;
  I, K: Integer;
  Seed: Int64;
  S: Double;
begin
  if Length(FNoise) > 0 then Exit;
  SetLength(T, cNoise * cNoise);
  Seed := 20261225;
  for I := 0 to cNoise * cNoise - 1 do
  begin
    // suma szesciu liczb losowych: w przyblizeniu rozklad normalny
    S := 0.0;
    for K := 1 to 6 do
    begin
      Seed := (Seed * 16807) mod 2147483647;
      S := S + Seed / 2147483647.0;
    end;
    T[I] := S - 3.0;
  end;
  FNoise := Blurred(T, cNoise, cNoise, 0.7, 0.7);
  S := 0.0;
  for I := 0 to cNoise * cNoise - 1 do
    S := S + FNoise[I] * FNoise[I];
  S := Sqrt(S / (cNoise * cNoise));
  for I := 0 to cNoise * cNoise - 1 do
    FNoise[I] := FNoise[I] / S;
end;

function TFingerFixer.Analyse(Bmp: TBitmap; AClickX, AClickY: Double): Boolean;
var
  S: Integer;
begin
  FFound := False;
  Result := False;
  FLineOn := False;
  if (Bmp.Width < 32) or (Bmp.Height < 32) then Exit;
  LoadCopy(Bmp);
  Orient(0);
  FClickX := Clamp01(AClickX);
  FClickY := Clamp01(AClickY);
  BuildMid;
  if not FindCore then Exit;
  S := CoreSide;
  if S < 0 then Exit;
  if S > 0 then
  begin
    Orient(S);
    if S <> 2 then
    begin
      FClickX := Clamp01(AClickY);
      FClickY := Clamp01(AClickX);
    end;
    if S >= 2 then FClickY := 1.0 - FClickY;
    BuildMid;
    if not FindCore then Exit;
  end;
  if not BuildEdge then Exit;
  FitCover;
  FingerColour;
  BuildMaps;
  BuildNoise;
  FFound := True;
  Result := True;
end;

// Punkty linii (ulamki obrazu) -> jej wiersz w kazdej kolumnie obroconej kopii
procedure TFingerFixer.BuildLine(const AX, AY: TArray<Double>);
var
  Px, Py: TArray<Double>;
  N, I, J, X, K0, K1: Integer;
  U, V: Double;
begin
  FLineOn := False;
  N := Min(Length(AX), Length(AY));
  SetLength(Px, N + 1);
  SetLength(Py, N + 1);
  // punkty po kolei wzdluz krawedzi z palcem
  for I := 0 to N - 1 do
  begin
    U := AX[I];
    V := AY[I];
    if (FSide = 1) or (FSide = 3) then
    begin
      U := AY[I];
      V := AX[I];
    end;
    if FSide >= 2 then V := 1.0 - V;
    J := I;
    while (J > 0) and (Px[Max(0, J - 1)] > U * FW) do
    begin
      Px[J] := Px[J - 1];
      Py[J] := Py[J - 1];
      Dec(J);
    end;
    Px[J] := U * FW;
    Py[J] := V * FH;
  end;
  J := Min(1, N);
  for I := 1 to N - 1 do
    if Px[I] - Px[J - 1] >= 4.0 then
    begin
      Px[J] := Px[I];
      Py[J] := Py[I];
      Inc(J);
    end;
  if J >= 2 then
  begin
    FLine := nil;
    SetLength(FLine, FW);
    // przedluzenie nie z dwoch bliskich klikniec: ich kierunek jest przypadkowy
    K0 := 1;
    while (K0 < J - 1) and (Px[K0] - Px[0] < 0.05 * FW) do Inc(K0);
    K1 := J - 2;
    while (K1 > 0) and (Px[J - 1] - Px[K1] < 0.05 * FW) do Dec(K1);
    I := 0;
    for X := 0 to FW - 1 do
    begin
      while (I < J - 2) and (X > Px[I + 1]) do Inc(I);
      if X < Px[0] then
        FLine[X] := Py[0] + (Py[K0] - Py[0]) * (X - Px[0]) / (Px[K0] - Px[0])
      else if X > Px[J - 1] then
        FLine[X] := Py[J - 1] + (Py[J - 1] - Py[K1]) * (X - Px[J - 1]) /
          (Px[J - 1] - Px[K1])
      else
        FLine[X] := Py[I] + (Py[I + 1] - Py[I]) * (X - Px[I]) / (Px[I + 1] - Px[I]);
    end;
    // zaokraglone zalamania, zeby linia szla jak brzeg palca
    if J > 2 then Smooth(FLine, 0.012 * FW);
    FLineOn := True;
  end;
end;

// Wzdluz ktorej krawedzi biegnie linia: 0 = poziomo, 1 = pionowo
function TFingerFixer.LineAxis(const AX, AY: TArray<Double>; AWidth,
  AHeight: Integer): Integer;
var
  I: Integer;
  X0, X1, Y0, Y1: Double;
begin
  Result := 0;
  if Length(AX) = 0 then Exit;
  X0 := AX[0];
  X1 := AX[0];
  Y0 := AY[0];
  Y1 := AY[0];
  for I := 1 to High(AX) do
  begin
    X0 := Min(X0, AX[I]);
    X1 := Max(X1, AX[I]);
    Y0 := Min(Y0, AY[I]);
    Y1 := Max(Y1, AY[I]);
  end;
  if (X1 - X0) * AWidth < (Y1 - Y0) * AHeight then Result := 1;
end;

procedure TFingerFixer.GuideLine(AWidth, AHeight: Integer;
  const AX, AY: TArray<Double>);
begin
  FSide := LineAxis(AX, AY, AWidth, AHeight);
  FW := AWidth;
  FH := AHeight;
  if FSide = 1 then
  begin
    FW := AHeight;
    FH := AWidth;
  end;
  BuildLine(AX, AY);
end;

function TFingerFixer.SetLine(Bmp: TBitmap; const AX, AY: TArray<Double>): Boolean;
var
  X, S, N, Deep: Integer;
  Area, K, Low: Double;
begin
  FFound := False;
  Result := False;
  FLineOn := False;
  N := Min(Length(AX), Length(AY));
  if (N < 2) or (Bmp.Width < 32) or (Bmp.Height < 32) then Exit;
  S := LineAxis(AX, AY, Bmp.Width, Bmp.Height);
  LoadCopy(Bmp);
  Orient(S);
  BuildLine(AX, AY);
  if not FLineOn then Exit;
  // palec po tej stronie, gdzie zdjecia jest mniej
  Area := 0.0;
  for X := 0 to FW - 1 do
    Area := Area + Max(0.0, Min(1.0 * FH, FLine[X]));
  if Area < 0.5 * FW * FH then
  begin
    Orient(S + 2);
    BuildLine(AX, AY);
  end;
  // barwa palca z miejsca, w ktorym jest go najwiecej
  Deep := 0;
  for X := 1 to FW - 1 do
    if FLine[X] < FLine[Deep] then Deep := X;
  Low := Max(0.0, FLine[Deep]);
  if Low > FH - 3.0 then Exit;
  FClickX := (Deep + 0.5) / FW;
  FClickY := 0.5 * (Low / FH + 1.0);
  BuildMid;
  FEdge := nil;
  SetLength(FEdge, FMW);
  K := FMH / FH;
  for X := 0 to FMW - 1 do
    FEdge[X] := Max(0.0, Min(1.0 * FMH, FLine[Min(FW - 1, X * FW div FMW)] * K));
  if not EdgeDistance then Exit;
  FitCover;
  FingerColour;
  BuildMaps;
  BuildNoise;
  FFound := True;
  Result := True;
end;

procedure TFingerFixer.LinePoint(T: Double; out AX, AY: Double);
var
  X: Integer;
  U: Double;
begin
  AX := 0.0;
  AY := 0.0;
  if not FLineOn then Exit;
  X := EnsureRange(Round(T * (FW - 1)), 0, FW - 1);
  AX := (X + 0.5) / FW;
  AY := (FLine[X] + 0.5) / FH;
  if FSide >= 2 then AY := 1.0 - AY;
  if (FSide = 1) or (FSide = 3) then
  begin
    U := AX;
    AX := AY;
    AY := U;
  end;
end;

// Od jakiego krycia i widocznosci szczegolow jest wypelnienie (0..1)
function TFingerFixer.FillPart(ACover, AVisible, ARecover: Double): Double;
var
  Rs: Double;
begin
  Rs := 2.0 * ARecover - 1.0;
  Result := Max((1.0 - Clamp01(AVisible * (1.0 + 0.6 * Rs))) *
    Ramp(0.60 + 0.2 * Rs, 0.88 + 0.08 * Rs, ACover), Ramp(0.93, 0.98, ACover));
end;

// Miejsce w mapach odpowiadajace pikselowi obrazu o podanej wielkosci
function TFingerFixer.MapIndex(AX, AY, AWidth, AHeight: Integer): Integer;
var
  Ox, Oy: Integer;
begin
  if FSide = 0 then
  begin
    Ox := AX * FW div AWidth;
    Oy := AY * FH div AHeight;
  end
  else if FSide = 1 then
  begin
    Ox := AY * FW div AHeight;
    Oy := AX * FH div AWidth;
  end
  else if FSide = 2 then
  begin
    Ox := AX * FW div AWidth;
    Oy := (AHeight - 1 - AY) * FH div AHeight;
  end
  else
  begin
    Ox := AY * FW div AHeight;
    Oy := (AWidth - 1 - AX) * FH div AWidth;
  end;
  Result := Oy * FW + Ox;
end;

function TFingerFixer.CutLevel(ARecover: Integer): Double;
var
  X, Y, Cnt: Integer;
begin
  Result := 1.0;
  if not FFound then Exit;
  for Y := 0 to FH - 1 do
  begin
    Cnt := 0;
    for X := 0 to FW - 1 do
      if FillPart(FA[Y * FW + X], FVis[Y * FW + X], ARecover / 100.0) > 0.5 then
        Inc(Cnt);
    // pojedyncze piksele nie decyduja o cieciu
    if Cnt > 0.01 * FW then
    begin
      Result := Max(0.05, Y / FH);
      Exit;
    end;
  end;
end;

// Obszar jednolitej faktury wokol punktu: podobna barwa, polaczony, nie za
// blisko palca. AHole = miejsca do wypelnienia. False = za maly.
function TFingerFixer.FindSource(const AHole: TArray<Boolean>;
  APx, APy: Integer): Boolean;
var
  Img, G, Away, D: TArray<Single>;
  Ok, Part: TArray<Boolean>;
  Stack: TArray<Integer>;
  Ref, Sum, Sq: TArray<Double>;
  Row: PFingerRow;
  X, Y, X0, X1, Y0, Y1, C, I, K, N, L, Top, Cnt: Integer;
  Lim, V: Double;
begin
  Result := False;
  N := FTexW * FTexH;
  L := Max(FTexW, FTexH);
  Away := DistanceTo(AHole, True, FTexW, FTexH);
  if (APx < 0) or (APy < 0) or (APx >= FTexW) or (APy >= FTexH) then Exit;
  if Away[APy * FTexW + APx] < 0.02 * L then Exit;

  SetLength(Img, N * 3);
  for Y := 0 to FTexH - 1 do
  begin
    Row := FRows[Y];
    for X := 0 to FTexW - 1 do
    begin
      I := Y * FTexW + X;
      Img[I] := Row[X].R / 255.0;
      Img[N + I] := Row[X].G / 255.0;
      Img[2 * N + I] := Row[X].B / 255.0;
    end;
  end;
  G := Blurred(Img, FTexW, FTexH, 0.007 * L, 0.007 * L);
  Img := nil;

  // barwa i jej zmiennosc w miejscu wskazanym
  K := Max(2, Round(0.007 * L));
  X0 := Max(0, APx - K);
  X1 := Min(FTexW - 1, APx + K);
  Y0 := Max(0, APy - K);
  Y1 := Min(FTexH - 1, APy + K);
  SetLength(Ref, 3);
  SetLength(Sum, 3);
  SetLength(Sq, 3);
  Lim := 0.10;
  for C := 0 to 2 do
  begin
    for Y := Y0 to Y1 do
      for X := X0 to X1 do
      begin
        V := G[C * N + Y * FTexW + X];
        Sum[C] := Sum[C] + V;
        Sq[C] := Sq[C] + V * V;
      end;
    Cnt := (X1 - X0 + 1) * (Y1 - Y0 + 1);
    Ref[C] := Sum[C] / Cnt;
    Lim := Max(Lim, 2.5 * Sqrt(Max(0.0, Sq[C] / Cnt - Ref[C] * Ref[C])));
  end;

  SetLength(Ok, N);
  for Y := 0 to FTexH - 1 do
    for X := 0 to FTexW - 1 do
    begin
      I := Y * FTexW + X;
      V := 0.0;
      for C := 0 to 2 do
        V := Max(V, Abs(G[C * N + I] - Ref[C]));
      Ok[I] := (V < Lim) and (Away[I] > 0.035 * L) and
        (Sqr(1.0 * (X - APx)) + Sqr(1.0 * (Y - APy)) < Sqr(0.22 * L));
    end;
  G := nil;

  // bez waskich wypustek
  D := DistanceTo(Ok, False, FTexW, FTexH);
  for I := 0 to N - 1 do
    Ok[I] := D[I] > 0.003 * L;
  D := DistanceTo(Ok, True, FTexW, FTexH);
  for I := 0 to N - 1 do
    Ok[I] := D[I] <= 0.003 * L;

  // tylko czesc polaczona ze wskazanym miejscem (punkt moze wypasc tuz obok)
  Top := -1;
  V := Sqr(0.04 * L);
  for Y := 0 to FTexH - 1 do
    for X := 0 to FTexW - 1 do
      if Ok[Y * FTexW + X] and
         (Sqr(1.0 * (X - APx)) + Sqr(1.0 * (Y - APy)) < V) then
      begin
        V := Sqr(1.0 * (X - APx)) + Sqr(1.0 * (Y - APy));
        Top := Y * FTexW + X;
      end;
  if Top < 0 then Exit;
  SetLength(Part, N);
  SetLength(Stack, N);
  Stack[0] := Top;
  Part[Top] := True;
  Cnt := 1;
  while Cnt > 0 do
  begin
    Dec(Cnt);
    I := Stack[Cnt];
    X := I mod FTexW;
    for K := 0 to 3 do
    begin
      Top := -1;
      if (K = 0) and (X > 0) then Top := I - 1;
      if (K = 1) and (X < FTexW - 1) then Top := I + 1;
      if (K = 2) and (I >= FTexW) then Top := I - FTexW;
      if (K = 3) and (I < N - FTexW) then Top := I + FTexW;
      if Top >= 0 then
        if Ok[Top] and (not Part[Top]) then
        begin
          Part[Top] := True;
          Stack[Cnt] := Top;
          Inc(Cnt);
        end;
    end;
  end;

  // drobne dziury (kreski, papierki) naleza do faktury
  D := DistanceTo(Part, True, FTexW, FTexH);
  for I := 0 to N - 1 do
    Ok[I] := D[I] <= 0.007 * L;
  D := DistanceTo(Ok, False, FTexW, FTexH);
  Cnt := 0;
  for I := 0 to N - 1 do
  begin
    Part[I] := Part[I] or ((D[I] > 0.007 * L) and (Away[I] > 0.03 * L));
    if Part[I] then Inc(Cnt);
  end;
  FTexOk := Part;
  Result := Cnt > 0.0035 * N;
end;

// Polozenia kwadratow o boku FTexB, ktore w calosci leza w zrodle
procedure TFingerFixer.ListPieces;
var
  Acc: TArray<Integer>;
  X, Y, W1, S, P: Integer;
begin
  W1 := FTexW + 1;
  SetLength(Acc, W1 * (FTexH + 1));
  for Y := 0 to FTexH - 1 do
  begin
    S := 0;
    for X := 0 to FTexW - 1 do
    begin
      if FTexOk[Y * FTexW + X] then Inc(S);
      Acc[(Y + 1) * W1 + X + 1] := Acc[Y * W1 + X + 1] + S;
    end;
  end;
  FPieces := nil;
  SetLength(FPieces, FTexW * FTexH);
  FPieceCount := 0;
  for Y := 0 to FTexH - FTexB do
    for X := 0 to FTexW - FTexB do
    begin
      P := (Y + FTexB) * W1 + X;
      S := Acc[P + FTexB] - Acc[P] - Acc[Y * W1 + X + FTexB] + Acc[Y * W1 + X];
      if S = FTexB * FTexB then
      begin
        FPieces[FPieceCount] := Y * FTexW + X;
        Inc(FPieceCount);
      end;
    end;
end;

function TFingerFixer.PlanTexture(Bmp: TBitmap; APicked: Boolean;
  AX, AY: Double): Boolean;
var
  Hole: TArray<Boolean>;
  X, Y, I, L, U, V, Lu, Lv, U0, U1, X0, X1, Y0, Y1, Px, Py: Integer;
  SideA, SideB, Gap, Half, Pu: Double;
begin
  Result := False;
  FHasTex := False;
  FTexOk := nil;
  if not FFound then Exit;
  FTexW := Bmp.Width;
  FTexH := Bmp.Height;
  L := Max(FTexW, FTexH);
  if Min(FTexW, FTexH) < 64 then Exit;

  // najwieksza dziura, jaka moze wyjsc z suwaka: wybor kawalkow od niego nie zalezy
  SetLength(Hole, FTexW * FTexH);
  X0 := FTexW;
  X1 := -1;
  Y0 := FTexH;
  Y1 := -1;
  for Y := 0 to FTexH - 1 do
    for X := 0 to FTexW - 1 do
    begin
      I := MapIndex(X, Y, FTexW, FTexH);
      if FillPart(FA[I], FVis[I], 0.0) > 0.5 then
      begin
        // zrodla szuka sie wedlug zwyklego ustawienia suwaka
        Hole[Y * FTexW + X] := FillPart(FA[I], FVis[I], 0.5) > 0.5;
        X0 := Min(X0, X);
        X1 := Max(X1, X);
        Y0 := Min(Y0, Y);
        Y1 := Max(Y1, Y);
      end;
    end;
  if X1 < X0 then Exit;

  Px := Trunc(AX * FTexW);
  Py := Trunc(AY * FTexH);
  if not APicked then
  begin
    // przy tej samej krawedzi zdjecia, obok palca, po szerszej stronie
    Lu := FTexW;
    Lv := FTexH;
    if (FSide = 1) or (FSide = 3) then
    begin
      Lu := FTexH;
      Lv := FTexW;
    end;
    U0 := Lu;
    U1 := -1;
    for U := 0 to Lu - 1 do
      for V := 0 to Round(0.03 * Lv) do
      begin
        if FSide = 0 then
          I := (FTexH - 1 - V) * FTexW + U
        else if FSide = 1 then
          I := U * FTexW + FTexW - 1 - V
        else if FSide = 2 then
          I := V * FTexW + U
        else
          I := U * FTexW + V;
        if Hole[I] then
        begin
          U0 := Min(U0, U);
          U1 := Max(U1, U);
        end;
      end;
    if U1 < 0 then Exit;
    Gap := 0.045 * L;
    SideA := U0 - Gap;
    SideB := Lu - 1 - U1 - Gap;
    if Max(SideA, SideB) < 0.0 then Exit;
    Half := Min(Max(SideA, SideB), 0.2 * L) / 2;
    if SideA >= SideB then
      Pu := U0 - Gap - Half
    else
      Pu := U1 + Gap + Half;
    U := EnsureRange(Round(Pu), 0, Lu - 1);
    V := Round(0.035 * Lv);
    if FSide = 0 then
    begin
      Px := U;
      Py := FTexH - 1 - V;
    end
    else if FSide = 1 then
    begin
      Px := FTexW - 1 - V;
      Py := U;
    end
    else if FSide = 2 then
    begin
      Px := U;
      Py := V;
    end
    else
    begin
      Px := V;
      Py := U;
    end;
  end;

  SetLength(FRows, FTexH);
  for Y := 0 to FTexH - 1 do
    FRows[Y] := Bmp.ScanLine[Y];
  if FindSource(Hole, Px, Py) then
  begin
    // im wiekszy kawalek, tym prawdziwsza faktura, byle bylo z czego wybierac
    I := 6;
    FPieceCount := 0;
    while (I >= 2) and (FPieceCount <= 250) do
    begin
      FTexB := Max(8, Round(I * 8 * L / 1280));
      ListPieces;
      Dec(I);
    end;
    if FPieceCount >= 20 then
    begin
      V := FTexB div 3;
      FTexX := X0 - V;
      FTexY := Y0 - V;
      FTexStep := FTexB - V;
      FTexCols := (X1 - FTexX) div FTexStep + 1;
      FTexRows := (Y1 - FTexY) div FTexStep + 1;
      FPick := nil;
      SetLength(FPick, FTexCols * FTexRows);
      FHasTex := True;
      Quilt(FTexW, FTexH, True);
    end;
  end;
  FRows := nil;
  FPieces := nil;
  FLayer := nil;
  Result := FHasTex;
end;

function TFingerFixer.SourceAt(AX, AY: Double): Boolean;
begin
  Result := False;
  if not FHasTex then Exit;
  Result := FTexOk[EnsureRange(Trunc(AY * FTexH), 0, FTexH - 1) * FTexW +
    EnsureRange(Trunc(AX * FTexW), 0, FTexW - 1)];
end;

// Najtanszy szew miedzy ulozonymi juz kawalkami a nowym. ACost: ALen wierszy
// po AWide kolumn; wynik = kolumna szwu w kazdym wierszu.
function SeamThrough(ACost: TArray<Single>; ALen, AWide: Integer): TArray<Integer>;
var
  Res: TArray<Integer>;
  T, S, K, Best: Integer;
  V: Double;
begin
  SetLength(Res, ALen);
  for T := 1 to ALen - 1 do
    for S := 0 to AWide - 1 do
    begin
      V := 1E30;
      for K := Max(0, S - 1) to Min(AWide - 1, S + 1) do
        V := Min(V, 1.0 * ACost[(T - 1) * AWide + K]);
      ACost[T * AWide + S] := ACost[T * AWide + S] + V;
    end;
  Best := 0;
  for S := 1 to AWide - 1 do
    if ACost[(ALen - 1) * AWide + S] < ACost[(ALen - 1) * AWide + Best] then
      Best := S;
  Res[ALen - 1] := Best;
  for T := ALen - 2 downto 0 do
  begin
    K := Best;
    for S := Max(0, K - 1) to Min(AWide - 1, K + 1) do
      if ACost[T * AWide + S] < ACost[T * AWide + Best] then Best := S;
    Res[T] := Best;
  end;
  Result := Res;
end;

// Sklada fakture z nakladajacych sie kwadratow zrodla (FRows = obraz AWidth x
// AHeight). APlan = przy okazji wybiera kawalki; bez niego uklada wybrane
// wczesniej, wiec duzy obraz wyglada jak podglad.
procedure TFingerFixer.Quilt(AWidth, AHeight: Integer; APlan: Boolean);
var
  Row: PFingerRow;
  CostL, CostT: TArray<Single>;
  SeamL, SeamT, Best: TArray<Integer>;
  BestE: TArray<Double>;
  Cx, Cy, B, Ox, Oy, Lx, Ly, Sx, Sy, X, Y, O, K, Q, Seed, Piece: Integer;
  Kx, Ky, Soft, A, E, Dr, Dg, Db: Double;
begin
  Kx := AWidth / FTexW;
  Ky := AHeight / FTexH;
  B := FTexB;
  if not APlan then
    B := Min(Min(AWidth, AHeight), Ceil(FTexB * Max(Kx, Ky)) + 1);
  Soft := 2.0 * Max(1.0, Kx);
  FLayX := Floor(FTexX * Kx);
  FLayY := Floor(FTexY * Ky);
  FLayW := Floor((FTexX + (FTexCols - 1) * FTexStep) * Kx) - FLayX + B;
  FLayH := Floor((FTexY + (FTexRows - 1) * FTexStep) * Ky) - FLayY + B;
  FLayer := nil;
  SetLength(FLayer, FLayW * FLayH * 3);
  SetLength(Best, 6);
  SetLength(BestE, 6);
  Seed := 4711;
  for Cy := 0 to FTexRows - 1 do
    for Cx := 0 to FTexCols - 1 do
    begin
      Lx := Floor((FTexX + Cx * FTexStep) * Kx) - FLayX;
      Ly := Floor((FTexY + Cy * FTexStep) * Ky) - FLayY;
      Ox := 0;
      Oy := 0;
      if Cx > 0 then
        Ox := Floor((FTexX + (Cx - 1) * FTexStep) * Kx) - FLayX + B - Lx;
      if Cy > 0 then
        Oy := Floor((FTexY + (Cy - 1) * FTexStep) * Ky) - FLayY + B - Ly;

      if APlan then
      begin
        // z losowych kawalkow jeden z szesciu najlepiej pasujacych do sasiadow
        for K := 0 to 5 do
        begin
          Best[K] := 0;
          BestE[K] := 1E30;
        end;
        for Q := 1 to 160 do
        begin
          Seed := (Seed * 171 + 11213) mod 53125;
          Piece := FPieces[Trunc(Seed / 53125.0 * FPieceCount)];
          Sx := Piece mod FTexW;
          Sy := Piece div FTexW;
          E := 0.0;
          Y := 0;
          while Y < B do
          begin
            Row := FRows[Sy + Y];
            X := 0;
            while X < B do
            begin
              if (Y >= Oy) and (X >= Ox) then Break;
              O := ((Ly + Y) * FLayW + Lx + X) * 3;
              Dr := Row[Sx + X].R - 1.0 * FLayer[O];
              Dg := Row[Sx + X].G - 1.0 * FLayer[O + 1];
              Db := Row[Sx + X].B - 1.0 * FLayer[O + 2];
              E := E + Dr * Dr + Dg * Dg + Db * Db;
              X := X + 2;
            end;
            Y := Y + 2;
          end;
          if E < BestE[5] then
          begin
            K := 5;
            while (K > 0) and (BestE[Max(0, K - 1)] > E) do
            begin
              BestE[K] := BestE[K - 1];
              Best[K] := Best[K - 1];
              Dec(K);
            end;
            BestE[K] := E;
            Best[K] := Piece;
          end;
        end;
        Seed := (Seed * 171 + 11213) mod 53125;
        FPick[Cy * FTexCols + Cx] := Best[Seed mod 6];
      end;

      Piece := FPick[Cy * FTexCols + Cx];
      Sx := EnsureRange(Round((Piece mod FTexW) * Kx), 0, AWidth - B);
      Sy := EnsureRange(Round((Piece div FTexW) * Ky), 0, AHeight - B);
      SetLength(CostL, B * Ox);
      SetLength(CostT, B * Oy);
      for Y := 0 to B - 1 do
      begin
        Row := FRows[Sy + Y];
        for X := 0 to B - 1 do
        begin
          if (Y >= Oy) and (X >= Ox) then Break;
          O := ((Ly + Y) * FLayW + Lx + X) * 3;
          Dr := Row[Sx + X].R - 1.0 * FLayer[O];
          Dg := Row[Sx + X].G - 1.0 * FLayer[O + 1];
          Db := Row[Sx + X].B - 1.0 * FLayer[O + 2];
          E := Dr * Dr + Dg * Dg + Db * Db;
          if X < Ox then CostL[Y * Ox + X] := E;
          if Y < Oy then CostT[X * Oy + Y] := E;
        end;
      end;
      if Ox > 0 then SeamL := SeamThrough(CostL, B, Ox);
      if Oy > 0 then SeamT := SeamThrough(CostT, B, Oy);

      for Y := 0 to B - 1 do
      begin
        Row := FRows[Sy + Y];
        for X := 0 to B - 1 do
        begin
          A := 1.0;
          if X < Ox then
            A := Min(A, Clamp01((X - SeamL[Y]) / Soft + 0.5));
          if Y < Oy then
            A := Min(A, Clamp01((Y - SeamT[X]) / Soft + 0.5));
          if A <= 0.0 then Continue;
          O := ((Ly + Y) * FLayW + Lx + X) * 3;
          FLayer[O] := Round(FLayer[O] * (1.0 - A) + Row[Sx + X].R * A);
          FLayer[O + 1] := Round(FLayer[O + 1] * (1.0 - A) + Row[Sx + X].G * A);
          FLayer[O + 2] := Round(FLayer[O + 2] * (1.0 - A) + Row[Sx + X].B * A);
        end;
      end;
    end;
end;

procedure TFingerFixer.FillTexture(Bmp: TBitmap);
var
  Row: PFingerRow;
  Mask: TArray<Single>;
  X, Y, I, O, X0, X1, Y0, Y1, Wm: Integer;
  A, Dk: Double;
begin
  if not (FFound and FHasTex) then Exit;
  if (Bmp.Width < 64) or (Bmp.Height < 64) then Exit;
  SetLength(FRows, Bmp.Height);
  for Y := 0 to Bmp.Height - 1 do
    FRows[Y] := Bmp.ScanLine[Y];
  Quilt(Bmp.Width, Bmp.Height, False);
  X0 := Max(0, FLayX);
  Y0 := Max(0, FLayY);
  X1 := Min(Bmp.Width, FLayX + FLayW) - 1;
  Y1 := Min(Bmp.Height, FLayY + FLayH) - 1;
  if (X1 > X0) and (Y1 > Y0) then
  begin
    Wm := X1 - X0 + 1;
    SetLength(Mask, Wm * (Y1 - Y0 + 1));
    for Y := Y0 to Y1 do
      for X := X0 to X1 do
      begin
        I := MapIndex(X, Y, Bmp.Width, Bmp.Height);
        if FillPart(FA[I], FVis[I], FRecover) > 0.5 then
          Mask[(Y - Y0) * Wm + X - X0] := 1.0;
      end;
    A := 2.0 * Max(1.0, Bmp.Width / FTexW);
    Mask := Blurred(Mask, Wm, Y1 - Y0 + 1, A, A);
    for Y := Y0 to Y1 do
    begin
      Row := FRows[Y];
      for X := X0 to X1 do
      begin
        A := Mask[(Y - Y0) * Wm + X - X0];
        if A <= 0.002 then Continue;
        I := MapIndex(X, Y, Bmp.Width, Bmp.Height);
        Dk := A * (1.0 - 0.75 * FDarken * Power(Clamp01(FShade[I]), 1.4));
        O := ((Y - FLayY) * FLayW + X - FLayX) * 3;
        Row[X].R := EnsureRange(Round(Row[X].R * (1.0 - A) + FLayer[O] * Dk), 0, 255);
        Row[X].G := EnsureRange(Round(Row[X].G * (1.0 - A) + FLayer[O + 1] * Dk), 0, 255);
        Row[X].B := EnsureRange(Round(Row[X].B * (1.0 - A) + FLayer[O + 2] * Dk), 0, 255);
      end;
    end;
  end;
  FRows := nil;
  FLayer := nil;
end;

// Pelny obraz: na kazdy piksel mapy z kopii (interpolacja dwuliniowa)
procedure TFingerFixer.ApplyRows(ALo, AHi: Integer);
var
  Row: PFingerRow;
  X, Y, C, Ix, Iy, I00, I01, I10, I11, O, Q: Integer;
  Ox, Oy, Sx, Sy, Tx, Ty, W00, W01, W10, W11, A, V, Un, M, Gr, Hy, Gy, Gc, Lim,
    Lo, Hi, Dk, Rs: Double;
  Src, Low: array[0..2] of Double;
begin
  if (FSide = 0) or (FSide = 2) then
  begin
    Sx := FW / FBW;
    Sy := FH / FBH;
  end
  else
  begin
    Sx := FW / FBH;
    Sy := FH / FBW;
  end;
  Rs := 2.0 * FRecover - 1.0;
  for Y := ALo to AHi do
  begin
    Row := FRows[Y];
    for X := 0 to FBW - 1 do
    begin
      if FSide = 0 then
      begin
        Ox := X;
        Oy := Y;
      end
      else if FSide = 1 then
      begin
        Ox := Y;
        Oy := X;
      end
      else if FSide = 2 then
      begin
        Ox := X;
        Oy := FBH - 1 - Y;
      end
      else
      begin
        Ox := Y;
        Oy := FBW - 1 - X;
      end;
      Ox := Max(0.0, Min(FW - 1.0, (Ox + 0.5) * Sx - 0.5));
      Oy := Max(0.0, Min(FH - 1.0, (Oy + 0.5) * Sy - 0.5));
      Ix := Min(FW - 2, Trunc(Ox));
      Iy := Min(FH - 2, Trunc(Oy));
      Tx := Ox - Ix;
      Ty := Oy - Iy;
      I00 := Iy * FW + Ix;
      I01 := I00 + 1;
      I10 := I00 + FW;
      I11 := I10 + 1;
      W00 := (1.0 - Tx) * (1.0 - Ty);
      W01 := Tx * (1.0 - Ty);
      W10 := (1.0 - Tx) * Ty;
      W11 := Tx * Ty;
      A := FA[I00] * W00 + FA[I01] * W01 + FA[I10] * W10 + FA[I11] * W11;
      if A <= 0.0005 then Continue;      // poza palcem zdjecie bez zmian
      Un := Ramp(0.0, 0.05, A);
      V := FVis[I00] * W00 + FVis[I01] * W01 + FVis[I10] * W10 + FVis[I11] * W11;
      Dk := FShade[I00] * W00 + FShade[I01] * W01 + FShade[I10] * W10 +
        FShade[I11] * W11;
      Dk := 1.0 - 0.75 * FDarken * Power(Clamp01(Dk), 1.4);
      Src[0] := Row[X].R / 255.0;
      Src[1] := Row[X].G / 255.0;
      Src[2] := Row[X].B / 255.0;
      for C := 0 to 2 do
      begin
        O := C * FN;
        Low[C] := FLow[O + I00] * W00 + FLow[O + I01] * W01 + FLow[O + I10] * W10 +
          FLow[O + I11] * W11;
      end;
      Hy := Luma(Src[0] - Low[0], Src[1] - Low[1], Src[2] - Low[2]);
      // suwak: wzmocnienie szczegolow i miejsce, od ktorego jest wypelnienie
      Gy := Min(1.0 / (1.0 - A), 1.0 + 3.5 * V * (1.0 + Rs));
      Gc := Min(Gy, 1.8) * (1.0 - Ramp(0.60, 0.85, A));
      M := FillPart(A, V, FRecover);
      Lim := Ramp(0.05, 0.25, A);
      Gr := FGrain * FNoise[(Y and (cNoise - 1)) * cNoise + (X and (cNoise - 1))];
      for C := 0 to 2 do
      begin
        O := C * FN;
        V := FBase[O + I00] * W00 + FBase[O + I01] * W01 + FBase[O + I10] * W10 +
          FBase[O + I11] * W11 + Gy * Hy + Gc * (Src[C] - Low[C] - Hy);
        Lo := FMin[O + I00] * W00 + FMin[O + I01] * W01 + FMin[O + I10] * W10 +
          FMin[O + I11] * W11 - 0.03;
        Hi := FMax[O + I00] * W00 + FMax[O + I01] * W01 + FMax[O + I10] * W10 +
          FMax[O + I11] * W11 + 0.03;
        V := V + (Max(Lo, Min(Hi, V)) - V) * Lim;
        if M > 0 then
          V := V * (1.0 - M) + M * (Gr + FFill[O + I00] * W00 + FFill[O + I01] * W01 +
            FFill[O + I10] * W10 + FFill[O + I11] * W11);
        V := Clamp01(Src[C] * (1.0 - Un) + V * Un) * Dk;
        Q := EnsureRange(Round(255.0 * V), 0, 255);
        if C = 0 then
          Row[X].R := Q
        else if C = 1 then
          Row[X].G := Q
        else
          Row[X].B := Q;
      end;
    end;
  end;
end;

procedure TFingerFixer.Apply(Bmp: TBitmap; ARecover, ADarken: Integer);
var
  I: Integer;
begin
  if not FFound then Exit;
  if (Bmp.Width < 2) or (Bmp.Height < 2) then Exit;
  FRecover := Clamp01(ARecover / 100.0);
  FDarken := Clamp01(ADarken / 100.0);
  FBW := Bmp.Width;
  FBH := Bmp.Height;
  SetLength(FRows, FBH);
  for I := 0 to FBH - 1 do
    FRows[I] := Bmp.ScanLine[I];
  ParFor(FBH, 16, ApplyRows);
  FRows := nil;
end;

end.
