unit uPrintRestore;

// Odnawianie starej odbitki (2026-12-23): wyblakle barwniki i zagieta czesc
// w innym kolorze. Sposob sprawdzony w Pythonie (tools/tmp/odbitka).
//   1. pomniejszona kopia (dluzszy bok najwyzej cWorkLong) w gestosci optycznej
//   2. zagiecie: linia z kilku klikniec dociagnieta do zalamania, mniejsza
//      strona dostaje poprawke gestosci zmierzona wzdluz linii
//   3. czern i biel kazdego kanalu z koncow rozkladu gestosci; barwnik wyblakly
//      liniowo, wiec kanal wraca przez rozciagniecie gestosci
//   4. miejsca o tym samym kolorze: wskazane punkty dostaja wspolny kolor;
//      poprawka rozlewa sie po podobnym tle i zatrzymuje na krawedziach
// Modul nie zna okien. Podglad i caly obraz licza sie z tej samej analizy.

interface

uses
  System.SysUtils, System.Types, System.Math, System.Threading, Vcl.Graphics;

type
  TPrintBgr = packed record
    B, G, R: Byte;
  end;
  PPrintRow = ^TPrintRow;
  TPrintRow = array[0..MaxInt div 3 - 1] of TPrintBgr;

  TRestoreRange = procedure(ALo, AHi: Integer) of object;

  TPrintRestorer = class
  private
    FW, FH, FN: Integer;          // pomniejszona kopia
    FD: TArray<Single>;           // gestosc: R, potem G, potem B
    FE: TArray<Single>;           // jak FD, po poprawce zagiecia
    FBlack, FWhite: TArray<Double>;
    FUse: TArray<Boolean>;        // piksele zaznaczenia; pusta = cala kopia
    FHasFold, FHoriz, FBefore: Boolean;
    FMain, FCross: Integer;       // dlugosc wzdluz i w poprzek linii
    FT0, FT1: Integer;            // poczatek i koniec linii (wzdluz)
    FLocal: Boolean;              // linia konczy sie w obrazie: poprawka zanika
    FTintX, FTintY: TArray<Double>;
    FTint: TArray<Single>;        // poprawka gestosci: 3 x FTW x FTH
    FTW, FTH: Integer;
    FHasTint: Boolean;
    FNodes: TArray<Double>;       // klikniete punkty (wzdluz)
    FLine: TArray<Double>;        // polozenie linii dla kazdego punktu wzdluz
    FOff: TArray<Double>;         // poprawka gestosci: 3 x FMain
    FDens: TArray<Single>;        // bajt -> gestosc
    FLut: TArray<Single>;         // 3 x cLutSize
    // dane dla watkow
    FSrc: TBytes;
    FDst: TArray<PPrintRow>;
    FBW, FBH, FRad: Integer;
    FKernel: TArray<Single>;
    FMix: Single;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TRestoreRange);
    function PixelAt(AMain, ACross: Integer): Integer;
    function FoldWeight(AMainPos, ACross, ALine, AFeather: Double): Double;
    function PatchMedian(AChan, AX, AY, ARad: Integer): Double;
    procedure SpreadTint(const ACondX, ACondY, ADiag, ARhs: TArray<Double>;
      AChan: Integer);
    procedure SpreadChannels(const ACondX, ACondY, ADiag, ARhs: TArray<Double>);
    procedure BuildTint;
    function NearEdge(AMainPos, ACross: Double): Boolean;
    procedure SnapLine;
    function BandMedian(AChan, APos, AFrom, ATo: Integer; out AMed: Double): Boolean;
    procedure MeasureOffsets;
    procedure CorrectFold;
    procedure FindEnds;
    procedure BuildLut(AStrength, ATemp, ABright: Integer);
    procedure ApplyRows(ALo, AHi: Integer);
  public
    // AMask (AMaskW x AMaskH, krycie 0..255) = zaznaczenie w Bmp: czern i biel
    // tylko z niego. Pusta = z calego obrazu.
    procedure Analyse(Bmp: TBitmap; const AMask: TArray<Byte>;
      AMaskW, AMaskH: Integer);
    // Punkty zagiecia jako ulamki szerokosci i wysokosci (0..1); mniej niz dwa
    // rozne = bez zagiecia.
    procedure SetFold(const AX, AY: TArray<Double>);
    // Miejsca, ktore powinny miec ten sam kolor (ulamki obrazu); mniej niz dwa
    // = bez wyrownania odcieni.
    procedure SetSameColour(const AX, AY: TArray<Double>);
    procedure Apply(Bmp: TBitmap; AStrength, ATemp, ABright: Integer);
    // Punkt dociagnietej linii: T = 0..1 wzdluz, wynik w ulamkach obrazu
    procedure FoldPoint(T: Double; out AX, AY: Double);
    property HasFold: Boolean read FHasFold;
  end;

// Dla makr: bez zagiecia, analiza z calego obrazu. Strength 0-100,
// Temp -100..100, Bright 0-200 (100 = bez zmian).
procedure DoPrintRestore(Bitmap: TBitmap; Strength, Temp, Bright: Integer);

implementation

const
  cWorkLong = 1000;
  cBins = 2048;
  cDMin = -0.6;                // zakres gestosci w histogramie i tablicy
  cDMax = 4.0;
  cLutSize = 2048;
  cFineTab = 4080;             // srednia bajtow x 16
  cMinSpan = 0.25;             // najmniejsza rozpietosc kanalu
  cTargetBlack = 1.8;
  cTargetWhite = 0.05;
  cFoldPos = 50;               // punkty pomiaru wzdluz zagiecia
  cEdgeNear = 0.04;            // klik tak blisko brzegu = linia do brzegu
  cLocalReach = 0.2;           // zasieg poprawki krotkiej linii (dluzszy bok)
  cEndFade = 0.05;             // zanikanie za koncem krotkiej linii
  cEndRun = 0.05;              // najkrotszy odcinek, ktory wyznacza przedluzenie
  cTintLong = 250;             // siatka poprawki koloru (dluzszy bok)
  cTintRad = 0.014;            // promien probki wokol punktu (dluzszy bok)
  cTintEdge = 0.1;             // roznica gestosci, ktora zatrzymuje poprawke
  cTintRest = 0.001;           // z dala od punktow poprawka zanika
  cTintHold = 1.0;             // jak mocno punkt trzyma swoj kolor (0.1 dawalo 70%)
  cOpen = 3;                   // jasne drobiazgi (rozdarcia) nie sa biela

function ByteDensity(AValue: Double): Double;
var
  V: Double;
begin
  V := AValue / 255.0;
  if V <= 0.04045 then
    V := V / 12.92
  else
    V := Power((V + 0.055) / 1.055, 2.4);
  Result := -Ln(Max(V, 0.0008)) / 2.302585093;
end;

function BinOf(AValue: Double): Integer;
begin
  Result := EnsureRange(Round((AValue - cDMin) / (cDMax - cDMin) * (cBins - 1)),
    0, cBins - 1);
end;

function BinValue(ABin: Integer): Double;
begin
  Result := cDMin + ABin * (cDMax - cDMin) / (cBins - 1);
end;

// Srednia gestosc pikseli od ulamka AFrom do ATo rozkladu (rosnaco)
function RangeMean(const AHist: TArray<Integer>; ATotal: Integer;
  AFrom, ATo: Double): Double;
var
  I: Integer;
  Lo, Hi, Cum, Take, Sum, Cnt: Double;
begin
  Lo := AFrom * ATotal;
  Hi := Max(ATo * ATotal, Lo + 1.0);
  Cum := 0.0;
  Sum := 0.0;
  Cnt := 0.0;
  for I := 0 to cBins - 1 do
  begin
    Take := Min(Hi, Cum + AHist[I]) - Max(Lo, Cum);
    if Take > 0.0 then
    begin
      Sum := Sum + Take * BinValue(I);
      Cnt := Cnt + Take;
    end;
    Cum := Cum + AHist[I];
  end;
  if Cnt > 0.0 then
    Result := Sum / Cnt
  else
    Result := 0.0;
end;

// Srednia z okna 3 x 3, brzegi powielone
procedure Box3(const ASrc: TArray<Single>; AFirst, W, H: Integer;
  out ADst: TArray<Single>);
var
  Res: TArray<Single>;
  X, Y, Dx, Dy, Yy: Integer;
  Sum: Double;
begin
  SetLength(Res, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      Sum := 0.0;
      for Dy := -1 to 1 do
      begin
        Yy := EnsureRange(Y + Dy, 0, H - 1) * W;
        for Dx := -1 to 1 do
          Sum := Sum + ASrc[AFirst + Yy + EnsureRange(X + Dx, 0, W - 1)];
      end;
      Res[Y * W + X] := Sum / 9.0;
    end;
  ADst := Res;
end;

// Najciemniejszy piksel (najwieksza gestosc) w kwadracie o promieniu ARad
procedure MaxFilter(const ASrc: TArray<Single>; W, H, ARad: Integer;
  out ADst: TArray<Single>);
var
  Tmp, Res: TArray<Single>;
  X, Y, K: Integer;
  V: Single;
begin
  SetLength(Tmp, W * H);
  SetLength(Res, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      V := ASrc[Y * W + X];
      for K := Max(0, X - ARad) to Min(W - 1, X + ARad) do
        if ASrc[Y * W + K] > V then V := ASrc[Y * W + K];
      Tmp[Y * W + X] := V;
    end;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      V := Tmp[Y * W + X];
      for K := Max(0, Y - ARad) to Min(H - 1, Y + ARad) do
        if Tmp[K * W + X] > V then V := Tmp[K * W + X];
      Res[Y * W + X] := V;
    end;
  ADst := Res;
end;

procedure TPrintRestorer.ParFor(ACount, AChunk: Integer; const ABody: TRestoreRange);
var
  Body: TRestoreRange;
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

procedure TPrintRestorer.Analyse(Bmp: TBitmap; const AMask: TArray<Byte>;
  AMaskW, AMaskH: Integer);
var
  X, Y, Sx, Sy, X0, X1, Y0, Y1, Long, SumR, SumG, SumB, Cnt, I: Integer;
  Row: PPrintRow;
  Fine: TArray<Single>;
  AccR, AccG, AccB: TArray<Integer>;
  InSel: TArray<Boolean>;
begin
  SetLength(FDens, 256);
  for I := 0 to 255 do
    FDens[I] := ByteDensity(I);
  SetLength(Fine, cFineTab + 1);
  for I := 0 to cFineTab do
    Fine[I] := ByteDensity(I / 16.0);

  Long := Max(Bmp.Width, Bmp.Height);
  FW := Bmp.Width;
  FH := Bmp.Height;
  if Long > cWorkLong then
  begin
    FW := Max(1, Round(Bmp.Width * (cWorkLong / Long)));
    FH := Max(1, Round(Bmp.Height * (cWorkLong / Long)));
  end;
  FN := FW * FH;
  SetLength(FD, 3 * FN);
  SetLength(AccR, FW);
  SetLength(AccG, FW);
  SetLength(AccB, FW);

  for Y := 0 to FH - 1 do
  begin
    Y0 := Round(Y * (Bmp.Height / FH));
    Y1 := Min(Bmp.Height, Max(Y0 + 1, Round((Y + 1) * (Bmp.Height / FH))));
    Y0 := Min(Y0, Y1 - 1);
    for X := 0 to FW - 1 do
    begin
      AccR[X] := 0;
      AccG[X] := 0;
      AccB[X] := 0;
    end;
    for Sy := Y0 to Y1 - 1 do
    begin
      Row := Bmp.ScanLine[Sy];
      for X := 0 to FW - 1 do
      begin
        X0 := Round(X * (Bmp.Width / FW));
        X1 := Min(Bmp.Width, Max(X0 + 1, Round((X + 1) * (Bmp.Width / FW))));
        X0 := Min(X0, X1 - 1);
        SumR := 0;
        SumG := 0;
        SumB := 0;
        for Sx := X0 to X1 - 1 do
        begin
          SumR := SumR + Row^[Sx].R;
          SumG := SumG + Row^[Sx].G;
          SumB := SumB + Row^[Sx].B;
        end;
        // srednia wiersza x 16, zeby suma miescila sie w 32 bitach
        Cnt := X1 - X0;
        AccR[X] := AccR[X] + SumR * 16 div Cnt;
        AccG[X] := AccG[X] + SumG * 16 div Cnt;
        AccB[X] := AccB[X] + SumB * 16 div Cnt;
      end;
    end;
    Cnt := Y1 - Y0;
    for X := 0 to FW - 1 do
    begin
      I := Y * FW + X;
      FD[I] := Fine[AccR[X] div Cnt];
      FD[FN + I] := Fine[AccG[X] div Cnt];
      FD[2 * FN + I] := Fine[AccB[X] div Cnt];
    end;
  end;

  FUse := nil;
  if (Length(AMask) > 0) and (Length(AMask) = AMaskW * AMaskH) then
  begin
    SetLength(FUse, FN);
    SetLength(InSel, FN);
    for Y := 0 to FH - 1 do
    begin
      Sy := Min(AMaskH - 1, Trunc((Y + 0.5) * AMaskH / FH));
      for X := 0 to FW - 1 do
      begin
        Sx := Min(AMaskW - 1, Trunc((X + 0.5) * AMaskW / FW));
        InSel[Y * FW + X] := AMask[Sy * AMaskW + Sx] >= 128;
      end;
    end;
    // skrajny piksel zaznaczenia odpada: Box3 usrednia go z otoczeniem
    for Y := 0 to FH - 1 do
      for X := 0 to FW - 1 do
      begin
        I := Y * FW + X;
        FUse[I] := InSel[I];
        for Sy := Max(0, Y - 1) to Min(FH - 1, Y + 1) do
          for Sx := Max(0, X - 1) to Min(FW - 1, X + 1) do
            if not InSel[Sy * FW + Sx] then FUse[I] := False;
      end;
  end;

  FHasFold := False;
  FHasTint := False;
  FTintX := nil;
  FTintY := nil;
  FE := Copy(FD);
  FindEnds;
end;

function TPrintRestorer.PixelAt(AMain, ACross: Integer): Integer;
begin
  if FHoriz then
    Result := ACross * FW + AMain
  else
    Result := AMain * FW + ACross;
end;

// Czesc poprawki gestosci dla punktu. Zagiecie od brzegu do brzegu: 1 po
// zagietej stronie, 0 po drugiej, na linii lagodne przejscie. Linia konczaca
// sie w obrazie: po polowie z obu stron, zanika z odlegloscia i za koncem,
// a przejscie robi sie tam coraz lagodniejsze (bez szwu za koncem linii).
function TPrintRestorer.FoldWeight(AMainPos, ACross, ALine, AFeather: Double): Double;
var
  D, Past, Size, Soft: Double;
begin
  Past := 0.0;
  if FLocal then
    Past := Max(0.0, Max(FT0 - AMainPos, AMainPos - FT1));
  Soft := AFeather + 0.5 * Past;
  D := (ALine - ACross) / Soft;
  if not FBefore then D := -D;
  if D > 8.0 then
    Result := 1.0
  else if D < -8.0 then
    Result := 0.0
  else
    Result := 1.0 / (1.0 + Exp(-D));
  if not FLocal then Exit;
  Size := Max(FW, FH);
  D := Sqr((ALine - ACross) / (cLocalReach * Size)) + Sqr(Past / (cEndFade * Size));
  if D > 12.0 then
    Result := 0.0
  else
    Result := (Result - 0.5) * Exp(-D);
end;

// Linia z klikniec jest niedokladna. Najtansza sciezka w pasie wokol niej
// trafia w zalamanie: cienki pasek jasniejszy albo ciemniejszy od sasiedztwa.
procedure TPrintRestorer.SnapLine;
var
  Gray, Plane: TArray<Single>;
  Cost, Prev, Cur: TArray<Double>;
  Back: TArray<Integer>;
  R, N, M, O, C, S, P, Best, D0, Dy, Step: Integer;
  Ridge, V, BestV, Shift0, Shift1, Room: Double;
begin
  SetLength(Plane, FN);
  for M := 0 to FN - 1 do
    Plane[M] := (FD[M] + FD[FN + M] + FD[2 * FN + M]) / 3.0;
  Box3(Plane, 0, FW, FH, Gray);

  R := Max(3, Round(0.011 * Max(FW, FH)));
  Step := Max(1, Round(0.002 * Max(FW, FH)));
  N := 2 * R + 1;
  if FCross < 2 * Step + 3 then Exit;
  SetLength(Cost, FMain * N);
  for M := FT0 to FT1 do
  begin
    // przy kliknietym punkcie korytarz jest wezszy: gestsze klikanie trzyma
    // linie, gdy obok biegnie inna krawedz (drzwi, druga rysa)
    Room := R;
    for P := 0 to High(FNodes) do
      Room := Min(Room, Max(3.0, 0.4 * R) + 0.25 * Abs(M - FNodes[P]));
    for O := 0 to N - 1 do
    begin
      C := EnsureRange(Round(FLine[M]) + O - R, Step, FCross - 1 - Step);
      Ridge := Abs(Gray[PixelAt(M, C)] -
        0.5 * (Gray[PixelAt(M, C - Step)] + Gray[PixelAt(M, C + Step)]));
      Cost[M * N + O] := 0.0012 * Abs(O - R) - Min(Ridge, 0.15);
      if Abs(O - R) > Room then
        Cost[M * N + O] := 0.1 * (Abs(O - R) - Room);
    end;
  end;

  SetLength(Prev, N);
  SetLength(Cur, N);
  SetLength(Back, FMain * N);
  for O := 0 to N - 1 do
    Prev[O] := Cost[FT0 * N + O];
  for M := FT0 + 1 to FT1 do
  begin
    // odcinek stromszy niz 45 stopni: nachylenie ponad 1 bierze sama linia,
    // inaczej sciezka nie nadaza i konczy na brzegu korytarza
    D0 := EnsureRange(Round(FLine[M]) - Round(FLine[M - 1]), -1, 1);
    for O := 0 to N - 1 do
    begin
      BestV := 1E9;
      Best := EnsureRange(O + D0, 0, N - 1);
      for S := -1 to 1 do
      begin
        P := O + D0 + S;
        if (P < 0) or (P >= N) then Continue;
        V := Prev[P] + 0.01 * Abs(S);
        if V < BestV then
        begin
          BestV := V;
          Best := P;
        end;
      end;
      if BestV > 1E8 then BestV := Prev[Best] + 1.0;
      Cur[O] := BestV + Cost[M * N + O];
      Back[M * N + O] := Best;
    end;
    for O := 0 to N - 1 do
      Prev[O] := Cur[O];
  end;

  Best := 0;
  for O := 1 to N - 1 do
    if Prev[O] < Prev[Best] then Best := O;
  Shift0 := 0.0;
  Shift1 := 0.0;
  for M := FT1 downto FT0 do
  begin
    Dy := Best - R;
    if M = FT1 then Shift1 := Dy;
    if M = FT0 then Shift0 := Dy;
    if M > FT0 then Best := Back[M * N + Best];
    // linia poza obrazem (zagiety rog) zostaje na swoim miejscu
    if (FLine[M] >= 0.0) and (FLine[M] <= FCross - 1) then
      FLine[M] := Round(FLine[M]) + Dy;
  end;
  for M := 0 to FT0 - 1 do
    FLine[M] := FLine[M] + Shift0;
  for M := FT1 + 1 to FMain - 1 do
    FLine[M] := FLine[M] + Shift1;
end;

// Mediana gestosci w okienku przy linii; AFrom..ATo = odleglosc od linii
// (ujemna przed nia). False = za malo pikseli.
function TPrintRestorer.BandMedian(AChan, APos, AFrom, ATo: Integer;
  out AMed: Double): Boolean;
var
  Hist: TArray<Integer>;
  M, C, L, Cnt, Cum, I, Half: Integer;
begin
  AMed := 0.0;
  SetLength(Hist, cBins);
  Cnt := 0;
  Half := Max(2, Round(0.03 * FMain));
  for M := Max(0, APos - Half) to Min(FMain - 1, APos + Half) do
  begin
    L := Round(FLine[M]);
    for C := Max(0, L + AFrom) to Min(FCross - 1, L + ATo) do
    begin
      I := BinOf(FD[AChan * FN + PixelAt(M, C)]);
      Hist[I] := Hist[I] + 1;
      Cnt := Cnt + 1;
    end;
  end;
  Result := Cnt >= 40;
  if not Result then Exit;
  Cum := 0;
  I := 0;
  while (I < cBins - 1) and (Cum + Hist[I] < Cnt div 2) do
  begin
    Cum := Cum + Hist[I];
    I := I + 1;
  end;
  AMed := BinValue(I);
end;

// Roznica gestosci miedzy stronami wzdluz linii. Tam, gdzie po obu stronach
// jest co innego (drzwi pod tapeta), roznica odstaje od reszty i nie liczy sie.
procedure TPrintRestorer.MeasureOffsets;
var
  Diff, Smooth, Sorted: TArray<Double>;
  Weight, Med: TArray<Double>;
  P, Q, K, Pos, NearD, FarD, Cnt, I: Integer;
  A, B, T, G, SumW, Sum: Double;
  Ok: Boolean;
begin
  SetLength(Diff, 3 * cFoldPos);
  SetLength(Smooth, 3 * cFoldPos);
  SetLength(Weight, cFoldPos);
  SetLength(Med, 3);
  NearD := Max(2, Round(0.009 * Max(FW, FH)));
  FarD := Max(NearD + 3, Round(0.055 * Max(FW, FH)));
  for P := 0 to cFoldPos - 1 do
  begin
    Pos := FT0 + Round((P + 0.5) * (FT1 - FT0 + 1) / cFoldPos);
    Ok := True;
    for K := 0 to 2 do
      if BandMedian(K, Pos, -FarD, -NearD, A) and
         BandMedian(K, Pos, NearD, FarD, B) then
      begin
        if FBefore then
          Diff[K * cFoldPos + P] := B - A
        else
          Diff[K * cFoldPos + P] := A - B;
      end
      else
        Ok := False;
    if Ok then
      Weight[P] := 1.0
    else
      Weight[P] := 0.0;
  end;

  for K := 0 to 2 do
  begin
    SetLength(Sorted, cFoldPos);
    Cnt := 0;
    for P := 0 to cFoldPos - 1 do
      if Weight[P] > 0.0 then
      begin
        T := Diff[K * cFoldPos + P];
        I := Cnt;
        while (I > 0) and (Sorted[Max(0, I - 1)] > T) do
        begin
          Sorted[I] := Sorted[I - 1];
          I := I - 1;
        end;
        Sorted[I] := T;
        Cnt := Cnt + 1;
      end;
    if Cnt > 0 then
      Med[K] := Sorted[Cnt div 2]
    else
      Med[K] := 0.0;
  end;
  for P := 0 to cFoldPos - 1 do
    if Weight[P] > 0.0 then
    begin
      T := 0.0;
      for K := 0 to 2 do
        T := Max(T, Abs(Diff[K * cFoldPos + P] - Med[K]));
      Weight[P] := 1.0 / (1.0 + Sqr(Sqr(T / 0.09)));
    end;

  // sasiedzi z waga; z daleka tylko tyle, zeby wypelnic luki
  for K := 0 to 2 do
    for P := 0 to cFoldPos - 1 do
    begin
      SumW := 0.0;
      Sum := 0.0;
      for Q := 0 to cFoldPos - 1 do
      begin
        T := Sqr(P - Q);
        G := Weight[Q] * (Exp(-T / 4.5) + 0.03 * Exp(-T / 72.0));
        SumW := SumW + G;
        Sum := Sum + G * Diff[K * cFoldPos + Q];
      end;
      if SumW > 0.000001 then
        Smooth[K * cFoldPos + P] := Sum / SumW
      else
        Smooth[K * cFoldPos + P] := Med[K];
    end;

  SetLength(FOff, 3 * FMain);
  for K := 0 to 2 do
    for P := 0 to FMain - 1 do
    begin
      T := EnsureRange((P - FT0 + 0.5) * cFoldPos / (FT1 - FT0 + 1) - 0.5, 0.0, cFoldPos - 1.0);
      I := Min(cFoldPos - 2, Trunc(T));
      T := T - I;
      FOff[K * FMain + P] := Smooth[K * cFoldPos + I] * (1.0 - T) +
        Smooth[K * cFoldPos + I + 1] * T;
    end;
end;

procedure TPrintRestorer.CorrectFold;
var
  M, C, K, I: Integer;
  Wt, Feather: Double;
begin
  FE := Copy(FD);
  if not FHasFold then Exit;
  Feather := Max(0.3, 0.00125 * Max(FW, FH));
  for M := 0 to FMain - 1 do
    for C := 0 to FCross - 1 do
    begin
      Wt := FoldWeight(M, C, FLine[M], Feather);
      if Wt = 0.0 then Continue;
      I := PixelAt(M, C);
      for K := 0 to 2 do
        FE[K * FN + I] := FD[K * FN + I] + Wt * FOff[K * FMain + M];
    end;
end;

procedure TPrintRestorer.FindEnds;
const
  cMinUse = 64;                // mniej pikseli zaznaczenia = z calej kopii
var
  Hist, HistW: TArray<Integer>;
  Soft, Dark: TArray<Single>;
  K, M, C, I, J, Cnt, Skip: Integer;
  OnlySel, Again: Boolean;
begin
  SetLength(FBlack, 3);
  SetLength(FWhite, 3);
  Skip := Max(2, Round(0.012 * Max(FW, FH)));
  if not FHasFold then
  begin
    FHoriz := True;
    FMain := FW;
    FCross := FH;
  end;
  for K := 0 to 2 do
  begin
    Box3(FE, K * FN, FW, FH, Soft);
    MaxFilter(Soft, FW, FH, Min(cOpen, Min(FW, FH) div 8), Dark);
    OnlySel := Length(FUse) > 0;
    repeat
      Hist := nil;
      HistW := nil;
      SetLength(Hist, cBins);
      SetLength(HistW, cBins);
      Cnt := 0;
      for M := 0 to FMain - 1 do
        for C := 0 to FCross - 1 do
        begin
          if FHasFold and (M >= FT0) and (M <= FT1) and (Abs(C - FLine[M]) < Skip) then Continue;
          I := PixelAt(M, C);
          if OnlySel and not FUse[I] then Continue;
          J := BinOf(Soft[I]);
          Hist[J] := Hist[J] + 1;
          J := BinOf(Dark[I]);
          HistW[J] := HistW[J] + 1;
          Cnt := Cnt + 1;
        end;
      Again := OnlySel and (Cnt < cMinUse);
      OnlySel := False;
    until not Again;
    FWhite[K] := RangeMean(HistW, Cnt, 0.002, 0.02);
    FBlack[K] := RangeMean(Hist, Cnt, 0.97, 0.995);
  end;
end;

// Punkt (wzdluz, w poprzek) tuz przy ktoryms brzegu obrazu
function TPrintRestorer.NearEdge(AMainPos, ACross: Double): Boolean;
begin
  Result := (Min(AMainPos, FMain - AMainPos) <= cEdgeNear * FMain) or
    (Min(ACross, FCross - ACross) <= cEdgeNear * FCross);
end;

procedure TPrintRestorer.SetFold(const AX, AY: TArray<Double>);
var
  Pm, Pc: TArray<Double>;
  N, I, J, M, K0, K1: Integer;
  MinX, MaxX, MinY, MaxY, U, V, Area, T: Double;
begin
  FHasFold := False;
  N := Min(Length(AX), Length(AY));
  if (N >= 2) and (FW >= 32) and (FH >= 32) then
  begin
    MinX := AX[0]; MaxX := AX[0]; MinY := AY[0]; MaxY := AY[0];
    for I := 1 to N - 1 do
    begin
      MinX := Min(MinX, AX[I]);
      MaxX := Max(MaxX, AX[I]);
      MinY := Min(MinY, AY[I]);
      MaxY := Max(MaxY, AY[I]);
    end;
    FHoriz := (MaxX - MinX) * FW >= (MaxY - MinY) * FH;
    if FHoriz then
    begin
      FMain := FW;
      FCross := FH;
    end
    else
    begin
      FMain := FH;
      FCross := FW;
    end;

    // punkty po kolei wzdluz linii; zbyt bliskie poprzedniemu pominiete
    SetLength(Pm, N);
    SetLength(Pc, N);
    for I := 0 to N - 1 do
    begin
      if FHoriz then
      begin
        U := AX[I] * FMain;
        V := AY[I] * FCross;
      end
      else
      begin
        U := AY[I] * FMain;
        V := AX[I] * FCross;
      end;
      J := I;
      while (J > 0) and (Pm[Max(0, J - 1)] > U) do
      begin
        Pm[J] := Pm[J - 1];
        Pc[J] := Pc[J - 1];
        J := J - 1;
      end;
      Pm[J] := U;
      Pc[J] := V;
    end;
    J := 1;
    for I := 1 to N - 1 do
      if Pm[I] - Pm[J - 1] >= 4.0 then
      begin
        Pm[J] := Pm[I];
        Pc[J] := Pc[I];
        J := J + 1;
      end;

    if J >= 2 then
    begin
      SetLength(FLine, FMain);
      // przedluzenie nie z dwoch bliskich klikniec - ich kierunek jest przypadkowy
      K0 := 1;
      while (K0 < J - 1) and (Pm[K0] - Pm[0] < cEndRun * FMain) do
        K0 := K0 + 1;
      K1 := J - 2;
      while (K1 > 0) and (Pm[J - 1] - Pm[K1] < cEndRun * FMain) do
        K1 := K1 - 1;
      I := 0;
      for M := 0 to FMain - 1 do
      begin
        while (I < J - 2) and (M > Pm[I + 1]) do
          I := I + 1;
        // poza skrajnymi punktami linia biegnie dalej prosto (K0, K1)
        if M < Pm[0] then
          FLine[M] := Pc[0] + (Pc[K0] - Pc[0]) * (M - Pm[0]) / (Pm[K0] - Pm[0])
        else if M > Pm[J - 1] then
          FLine[M] := Pc[J - 1] + (Pc[J - 1] - Pc[K1]) * (M - Pm[J - 1]) /
            (Pm[J - 1] - Pm[K1])
        else
        begin
          T := (M - Pm[I]) / (Pm[I + 1] - Pm[I]);
          FLine[M] := Pc[I] + (Pc[I + 1] - Pc[I]) * T;
        end;
      end;
      FT0 := 0;
      FT1 := FMain - 1;
      if not NearEdge(Pm[0], Pc[0]) then
        FT0 := EnsureRange(Round(Pm[0]), 0, FMain - 1);
      if not NearEdge(Pm[J - 1], Pc[J - 1]) then
        FT1 := EnsureRange(Round(Pm[J - 1]), FT0, FMain - 1);
      FLocal := (FT0 > 0) or (FT1 < FMain - 1);
      FNodes := Copy(Pm);
      SetLength(FNodes, J);
      SnapLine;
      Area := 0.0;
      for M := 0 to FMain - 1 do
        Area := Area + EnsureRange(FLine[M], 0.0, FCross);
      FBefore := Area * 2.0 < 1.0 * FMain * FCross;
      MeasureOffsets;
      FHasFold := True;
    end;
  end;
  CorrectFold;
  FindEnds;
  BuildTint;
end;

procedure TPrintRestorer.FoldPoint(T: Double; out AX, AY: Double);
var
  M: Integer;
begin
  AX := 0.0;
  AY := 0.0;
  if not FHasFold then Exit;
  M := EnsureRange(FT0 + Round(T * (FT1 - FT0)), 0, FMain - 1);
  if FHoriz then
  begin
    AX := (M + 0.5) / FMain;
    AY := (FLine[M] + 0.5) / FCross;
  end
  else
  begin
    AY := (M + 0.5) / FMain;
    AX := (FLine[M] + 0.5) / FCross;
  end;
end;

procedure TPrintRestorer.SetSameColour(const AX, AY: TArray<Double>);
begin
  FTintX := Copy(AX);
  FTintY := Copy(AY);
  BuildTint;
end;

function TPrintRestorer.PatchMedian(AChan, AX, AY, ARad: Integer): Double;
var
  Hist: TArray<Integer>;
  X, Y, I, Cnt, Cum: Integer;
begin
  SetLength(Hist, cBins);
  Cnt := 0;
  for Y := Max(0, AY - ARad) to Min(FH - 1, AY + ARad) do
    for X := Max(0, AX - ARad) to Min(FW - 1, AX + ARad) do
    begin
      I := BinOf(FE[AChan * FN + Y * FW + X]);
      Hist[I] := Hist[I] + 1;
      Cnt := Cnt + 1;
    end;
  Cum := 0;
  I := 0;
  while (I < cBins - 1) and (Cum + Hist[I] <= Cnt div 2) do
  begin
    Cum := Cum + Hist[I];
    I := I + 1;
  end;
  Result := BinValue(I);
end;

// Rozlanie poprawki jednego kanalu po siatce: uklad rownan z przewodnosciami
// ACondX/ACondY (do sasiada z prawej i z dolu), metoda gradientow sprzezonych.
// ARhs: 3 kanaly po kolei. Pisze tylko do swojej czesci FTint (watki).
procedure TPrintRestorer.SpreadTint(const ACondX, ACondY, ADiag, ARhs: TArray<Double>;
  AChan: Integer);
var
  Sol, Res, Dir, Img: TArray<Double>;
  N, I, X, Y, Step: Integer;
  Rz, RzNew, Stop, Alpha, Beta, V: Double;
begin
  N := FTW * FTH;
  SetLength(Sol, N);
  SetLength(Res, N);
  SetLength(Dir, N);
  SetLength(Img, N);
  Rz := 0.0;
  for I := 0 to N - 1 do
  begin
    Sol[I] := 0.0;
    Res[I] := ARhs[AChan * N + I];
    Dir[I] := Res[I] / ADiag[I];
    Rz := Rz + Res[I] * Dir[I];
  end;
  Stop := Rz * 1.0E-8;
  Step := 0;
  while (Rz > Stop) and (Rz > 1.0E-20) and (Step < 800) do
  begin
    Step := Step + 1;
    for I := 0 to N - 1 do
      Img[I] := ADiag[I] * Dir[I];
    for Y := 0 to FTH - 1 do
      for X := 0 to FTW - 1 do
      begin
        I := Y * FTW + X;
        if X < FTW - 1 then
        begin
          Img[I] := Img[I] - ACondX[I] * Dir[I + 1];
          Img[I + 1] := Img[I + 1] - ACondX[I] * Dir[I];
        end;
        if Y < FTH - 1 then
        begin
          Img[I] := Img[I] - ACondY[I] * Dir[I + FTW];
          Img[I + FTW] := Img[I + FTW] - ACondY[I] * Dir[I];
        end;
      end;
    V := 0.0;
    for I := 0 to N - 1 do
      V := V + Dir[I] * Img[I];
    Alpha := Rz / V;
    RzNew := 0.0;
    for I := 0 to N - 1 do
    begin
      Sol[I] := Sol[I] + Alpha * Dir[I];
      Res[I] := Res[I] - Alpha * Img[I];
      RzNew := RzNew + Res[I] * Res[I] / ADiag[I];
    end;
    Beta := RzNew / Rz;
    for I := 0 to N - 1 do
      Dir[I] := Res[I] / ADiag[I] + Beta * Dir[I];
    Rz := RzNew;
  end;
  for I := 0 to N - 1 do
    FTint[AChan * N + I] := Sol[I];
end;

// Trzy kanaly sa od siebie niezalezne, wiec licza sie rownolegle.
procedure TPrintRestorer.SpreadChannels(const ACondX, ACondY, ADiag, ARhs: TArray<Double>);
var
  Cx, Cy, Dg, Rh: TArray<Double>;
begin
  Cx := ACondX;
  Cy := ACondY;
  Dg := ADiag;
  Rh := ARhs;
  TParallel.For(0, 2,
    procedure(K: Integer)
    begin
      SpreadTint(Cx, Cy, Dg, Rh, K);
    end);
end;

// Kolor punktu = mediana gestosci wokol niego, wspolny kolor = mediana
// punktow, zeby jeden zle klikniety jej nie przesunal. Poprawka jest dodawana
// przed odnowieniem, wiec nie zalezy od suwakow.
procedure TPrintRestorer.BuildTint;
var
  Cell, CondX, CondY, Diag, Rhs, Tone, Sorted: TArray<Double>;
  N, P, K, Q, X, Y, Sx, Sy, X0, X1, Y0, Y1, I, NC, Rad: Integer;
  V, Diff, Gain, Common, R2: Double;
begin
  N := Min(Length(FTintX), Length(FTintY));
  FHasTint := N >= 2;
  if not FHasTint then Exit;
  V := Min(1.0, cTintLong / Max(FW, FH));
  FTW := Max(1, Round(FW * V));
  FTH := Max(1, Round(FH * V));
  NC := FTW * FTH;
  SetLength(FTint, 3 * NC);

  // srednia gestosc pol siatki w skali po odnowieniu
  SetLength(Cell, 3 * NC);
  for K := 0 to 2 do
  begin
    Gain := (cTargetBlack - cTargetWhite) / Max(cMinSpan, FBlack[K] - FWhite[K]);
    for Y := 0 to FTH - 1 do
    begin
      Y0 := Y * FH div FTH;
      Y1 := Max(Y0 + 1, (Y + 1) * FH div FTH);
      for X := 0 to FTW - 1 do
      begin
        X0 := X * FW div FTW;
        X1 := Max(X0 + 1, (X + 1) * FW div FTW);
        V := 0.0;
        for Sy := Y0 to Y1 - 1 do
          for Sx := X0 to X1 - 1 do
            V := V + FE[K * FN + Sy * FW + Sx];
        Cell[K * NC + Y * FTW + X] := V * Gain / ((Y1 - Y0) * (X1 - X0));
      end;
    end;
  end;

  // sasiednie pola o roznym kolorze (zagiecie, postac) prawie nie przewodza
  SetLength(CondX, NC);
  SetLength(CondY, NC);
  SetLength(Diag, NC);
  SetLength(Rhs, 3 * NC);
  for I := 0 to NC - 1 do
  begin
    CondX[I] := 0.0;
    CondY[I] := 0.0;
    Diag[I] := cTintRest;
  end;
  for Y := 0 to FTH - 1 do
    for X := 0 to FTW - 1 do
    begin
      I := Y * FTW + X;
      if X < FTW - 1 then
      begin
        V := 0.0;
        for K := 0 to 2 do
        begin
          Diff := (Cell[K * NC + I + 1] - Cell[K * NC + I]) / cTintEdge;
          V := V + Diff * Diff / 3.0;
        end;
        CondX[I] := 1.0 / (1.0 + V * V) + 0.0001;
        Diag[I] := Diag[I] + CondX[I];
        Diag[I + 1] := Diag[I + 1] + CondX[I];
      end;
      if Y < FTH - 1 then
      begin
        V := 0.0;
        for K := 0 to 2 do
        begin
          Diff := (Cell[K * NC + I + FTW] - Cell[K * NC + I]) / cTintEdge;
          V := V + Diff * Diff / 3.0;
        end;
        CondY[I] := 1.0 / (1.0 + V * V) + 0.0001;
        Diag[I] := Diag[I] + CondY[I];
        Diag[I + FTW] := Diag[I + FTW] + CondY[I];
      end;
    end;

  R2 := Sqr(Max(0.8, cTintRad * Max(FTW, FTH)));
  for P := 0 to N - 1 do
    for I := 0 to NC - 1 do
      if Sqr(I mod FTW + 0.5 - FTintX[P] * FTW) +
         Sqr(I div FTW + 0.5 - FTintY[P] * FTH) <= R2 then
        Diag[I] := Diag[I] + cTintHold;

  Rad := Max(1, Round(cTintRad * Max(FW, FH)));
  SetLength(Tone, N);
  SetLength(Sorted, N);
  for K := 0 to 2 do
  begin
    for P := 0 to N - 1 do
    begin
      V := PatchMedian(K, EnsureRange(Trunc(FTintX[P] * FW), 0, FW - 1),
        EnsureRange(Trunc(FTintY[P] * FH), 0, FH - 1), Rad);
      Tone[P] := V;
      Q := P;
      while (Q > 0) and (Sorted[Max(0, Q - 1)] > V) do
      begin
        Sorted[Q] := Sorted[Q - 1];
        Q := Q - 1;
      end;
      Sorted[Q] := V;
    end;
    Common := 0.5 * (Sorted[(N - 1) div 2] + Sorted[N div 2]);
    for I := 0 to NC - 1 do
      Rhs[K * NC + I] := 0.0;
    for P := 0 to N - 1 do
      for I := 0 to NC - 1 do
        if Sqr(I mod FTW + 0.5 - FTintX[P] * FTW) +
           Sqr(I div FTW + 0.5 - FTintY[P] * FTH) <= R2 then
          Rhs[K * NC + I] := Rhs[K * NC + I] + cTintHold * (Common - Tone[P]);
  end;
  SpreadChannels(CondX, CondY, Diag, Rhs);
end;

procedure TPrintRestorer.BuildLut(AStrength, ATemp, ABright: Integer);
var
  K, I: Integer;
  Tb, Tw, Gain, D, N, S, Span, Lin, Warm, Bright: Double;
begin
  SetLength(FLut, 3 * cLutSize);
  Tb := Max(cTargetBlack, Max(FBlack[0], Max(FBlack[1], FBlack[2])));
  Tw := Min(cTargetWhite, Min(FWhite[0], Min(FWhite[1], FWhite[2])));
  // obraz prawie jednolity (sama czern, sama biel) nie ma czego odnawiac
  Span := Max(FBlack[0] - FWhite[0],
    Max(FBlack[1] - FWhite[1], FBlack[2] - FWhite[2]));
  S := AStrength / 100.0 * EnsureRange((Span - 0.1) / 0.3, 0.0, 1.0);
  Bright := Power(2.0, (100 - ABright) / 100.0);
  for K := 0 to 2 do
  begin
    Gain := (Tb - Tw) / Max(cMinSpan, FBlack[K] - FWhite[K]);
    Warm := 0.0;
    if K = 0 then Warm := -0.06 * ATemp / 100.0;
    if K = 2 then Warm := 0.084 * ATemp / 100.0;
    for I := 0 to cLutSize - 1 do
    begin
      D := cDMin + I * (cDMax - cDMin) / (cLutSize - 1);
      N := D + S * ((D - FWhite[K]) * Gain + Tw - D);
      // biel zostaje biala: ocieplenie rosnie z gestoscia
      N := N * Bright + Warm * EnsureRange(N / 0.4, 0.0, 1.0);
      Lin := EnsureRange(Exp(-N * 2.302585093), 0.0, 1.0);
      if Lin <= 0.0031308 then
        FLut[K * cLutSize + I] := Lin * 12.92
      else
        FLut[K * cLutSize + I] := 1.055 * Power(Lin, 1.0 / 2.4) - 0.055;
    end;
  end;
end;

// Pas wierszy ALo..AHi. Rozciagniecie wzmacnia tez szum koloru, dlatego sama
// barwa jest lekko wygladzona, a jasnosc zostaje ostra.
procedure TPrintRestorer.ApplyRows(ALo, AHi: Integer);
var
  Y0, Y1, Rows, X, Y, K, I, J, M, Sx: Integer;
  Lum, Cr, Cb, Tr, Tb: TArray<Single>;
  Rgb, Off: TArray<Single>;
  Row: PPrintRow;
  Wt, LineAt, CrossAt, Pos, F, ScaleM, ScaleC, Feather: Double;
  R, B, Sr, Sb, Kw: Single;
  TintRow: TArray<Single>;
  Gx, Gx2, Gy, Gy2: Integer;
  Gf, GridY: Double;
begin
  Y0 := Max(0, ALo - FRad);
  Y1 := Min(FBH - 1, AHi + FRad);
  Rows := Y1 - Y0 + 1;
  SetLength(Lum, Rows * FBW);
  SetLength(Cr, Rows * FBW);
  SetLength(Cb, Rows * FBW);
  SetLength(Rgb, 3);
  SetLength(Off, 3);
  if FHoriz then
  begin
    ScaleM := FMain / FBW;
    ScaleC := FCross / FBH;
  end
  else
  begin
    ScaleM := FMain / FBH;
    ScaleC := FCross / FBW;
  end;
  Feather := Max(0.3, 0.00125 * Max(FW, FH));

  Gx2 := 0;
  if FHasTint then SetLength(TintRow, 3 * FTW);
  Gx := 0;
  Gf := 0.0;
  for Y := Y0 to Y1 do
  begin
    if FHasTint then
    begin
      GridY := EnsureRange((Y + 0.5) / FBH * FTH - 0.5, 0.0, FTH - 1.0);
      Gy := Trunc(GridY);
      Gy2 := Min(FTH - 1, Gy + 1);
      GridY := GridY - Gy;
      for I := 0 to 3 * FTW - 1 do
      begin
        J := (I div FTW) * FTH * FTW + I mod FTW;
        TintRow[I] := FTint[J + Gy * FTW] * (1.0 - GridY) +
          FTint[J + Gy2 * FTW] * GridY;
      end;
    end;
    for X := 0 to FBW - 1 do
    begin
      if FHasTint then
      begin
        Gf := EnsureRange((X + 0.5) / FBW * FTW - 0.5, 0.0, FTW - 1.0);
        Gx := Trunc(Gf);
        Gx2 := Min(FTW - 1, Gx + 1);
        Gf := Gf - Gx;
      end;
      Wt := 0.0;
      if FHasFold then
      begin
        if FHoriz then
        begin
          Pos := (X + 0.5) * ScaleM - 0.5;
          CrossAt := (Y + 0.5) * ScaleC - 0.5;
        end
        else
        begin
          Pos := (Y + 0.5) * ScaleM - 0.5;
          CrossAt := (X + 0.5) * ScaleC - 0.5;
        end;
        Pos := EnsureRange(Pos, 0.0, FMain - 1.0);
        M := Min(FMain - 2, Trunc(Pos));
        F := Pos - M;
        LineAt := FLine[M] * (1.0 - F) + FLine[M + 1] * F;
        Wt := FoldWeight(Pos, CrossAt, LineAt, Feather);
        if Wt <> 0.0 then
          for K := 0 to 2 do
            Off[K] := Wt * (FOff[K * FMain + M] * (1.0 - F) +
              FOff[K * FMain + M + 1] * F);
      end;
      I := (Y * FBW + X) * 3;
      for K := 0 to 2 do
      begin
        Pos := FDens[FSrc[I + K]];
        if Wt <> 0.0 then Pos := Pos + Off[K];
        if FHasTint then
          Pos := Pos + TintRow[K * FTW + Gx] * (1.0 - Gf) +
            TintRow[K * FTW + Gx2] * Gf;
        Pos := EnsureRange((Pos - cDMin) / (cDMax - cDMin) * (cLutSize - 1),
          0.0, cLutSize - 1.001);
        J := Trunc(Pos);
        F := Pos - J;
        J := J + K * cLutSize;
        Rgb[K] := FLut[J] * (1.0 - F) + FLut[J + 1] * F;
      end;
      I := (Y - Y0) * FBW + X;
      Lum[I] := 0.299 * Rgb[0] + 0.587 * Rgb[1] + 0.114 * Rgb[2];
      Cr[I] := Rgb[0] - Lum[I];
      Cb[I] := Rgb[2] - Lum[I];
    end;
  end;

  if FRad > 0 then
  begin
    SetLength(Tr, Rows * FBW);
    SetLength(Tb, Rows * FBW);
    for Y := 0 to Rows - 1 do
      for X := 0 to FBW - 1 do
      begin
        Sr := 0.0;
        Sb := 0.0;
        for K := -FRad to FRad do
        begin
          Sx := Y * FBW + Min(FBW - 1, Max(0, X + K));
          Kw := FKernel[K + FRad];
          Sr := Sr + Kw * Cr[Sx];
          Sb := Sb + Kw * Cb[Sx];
        end;
        Tr[Y * FBW + X] := Sr;
        Tb[Y * FBW + X] := Sb;
      end;
  end;

  for Y := ALo to AHi do
  begin
    Row := FDst[Y];
    for X := 0 to FBW - 1 do
    begin
      I := (Y - Y0) * FBW + X;
      Sr := Cr[I];
      Sb := Cb[I];
      if FRad > 0 then
      begin
        R := 0.0;
        B := 0.0;
        for K := -FRad to FRad do
        begin
          J := (Min(Y1, Max(Y0, Y + K)) - Y0) * FBW + X;
          R := R + FKernel[K + FRad] * Tr[J];
          B := B + FKernel[K + FRad] * Tb[J];
        end;
        Sr := Sr + FMix * (R - Sr);
        Sb := Sb + FMix * (B - Sb);
      end;
      Row^[X].R := EnsureRange(Round((Lum[I] + Sr) * 255.0), 0, 255);
      Row^[X].G := EnsureRange(Round((Lum[I] - (0.299 * Sr + 0.114 * Sb) / 0.587) *
        255.0), 0, 255);
      Row^[X].B := EnsureRange(Round((Lum[I] + Sb) * 255.0), 0, 255);
    end;
  end;
end;

procedure TPrintRestorer.Apply(Bmp: TBitmap; AStrength, ATemp, ABright: Integer);
var
  X, Y, I: Integer;
  Row: PPrintRow;
  Sigma, Sum: Double;
begin
  FBW := Bmp.Width;
  FBH := Bmp.Height;
  if (FBW = 0) or (FBH = 0) or (FN = 0) then Exit;
  AStrength := EnsureRange(AStrength, 0, 100);
  ATemp := EnsureRange(ATemp, -100, 100);
  ABright := EnsureRange(ABright, 0, 200);
  if (AStrength = 0) and (ATemp = 0) and (ABright = 100) and
     (not FHasFold) and (not FHasTint) then Exit;
  BuildLut(AStrength, ATemp, ABright);

  SetLength(FSrc, FBW * FBH * 3);
  SetLength(FDst, FBH);
  for Y := 0 to FBH - 1 do
  begin
    Row := Bmp.ScanLine[Y];
    FDst[Y] := Row;
    for X := 0 to FBW - 1 do
    begin
      I := (Y * FBW + X) * 3;
      FSrc[I] := Row^[X].R;
      FSrc[I + 1] := Row^[X].G;
      FSrc[I + 2] := Row^[X].B;
    end;
  end;

  FMix := AStrength / 100.0;
  Sigma := Min(4.0, 1.6 * Max(FBW, FBH) / 2000.0);
  FRad := 0;
  if (Sigma >= 0.5) and (AStrength > 0) then
  begin
    FRad := Round(Sigma * 2.5 + 0.5);
    SetLength(FKernel, 2 * FRad + 1);
    Sum := 0.0;
    for I := 0 to 2 * FRad do
    begin
      FKernel[I] := Exp(-Sqr(I - FRad) / (2.0 * Sigma * Sigma));
      Sum := Sum + FKernel[I];
    end;
    for I := 0 to 2 * FRad do
      FKernel[I] := FKernel[I] / Sum;
  end;
  ParFor(FBH, 32, ApplyRows);
  FSrc := nil;
  FDst := nil;
end;

procedure DoPrintRestore(Bitmap: TBitmap; Strength, Temp, Bright: Integer);
var
  Restorer: TPrintRestorer;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Restorer := TPrintRestorer.Create;
  try
    Restorer.Analyse(Bitmap, nil, 0, 0);
    Restorer.Apply(Bitmap, Strength, Temp, Bright);
  finally
    Restorer.Free;
  end;
end;

end.
