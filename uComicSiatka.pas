unit uComicSiatka;

// Komiks - plaskie plamy koloru, gruby kontur i kropki przyciemniajace
// kolor (styl "Komiks - kropki"). Osobny efekt: laczy go z innymi stylami
// tylko okno frmComicDlg. Wzorzec i pomiary: tools\tmp\komiks_siatka.
//
// Inaczej niz w pozostalych stylach siatka robocza jest zakotwiczona w rogu
// CALEGO zdjecia (EffectOrgX/Y) i pomniejszenie liczy ComicSiatkaShrink, a nie
// ImageResize - dzieki temu wynik w zaznaczeniu jest co do piksela taki sam
// jak wynik na calym zdjeciu.

interface

uses
  Vcl.Graphics;

procedure DoComicKropki(Bitmap: TBitmap; Colors, EdgePct, ThickPct: Integer);

implementation

uses
  System.Math, uQuantize, uComicTools, uEffectScale;

const
  // skala robocza: pierwiastek z powierzchni calego zdjecia; dlugosci nizej
  // podane w pikselach tej skali
  cRefSize = 900.0;
  // 1. baza
  cBilatSigma = 3.0;
  cBilatRange = 16.0;
  cBilatIter = 2;
  cUpRange = 12.0;     // powrot do pelnej rozdzielczosci: tolerancja barwy
  cSatBoost = 1.4;
  cBlackPt = 0.0;      // jasnosc wejsciowa sprowadzana do 0
  cWhitePt = 0.98;     // jasnosc wejsciowa sprowadzana do 1 (gorne 2% = biel)
  cCurveMix = 0.25;    // udzial krzywej S (reszta: prosta)
  cLevelsPerColor = 0.75;  // suwak Kolory 8 -> 6 poziomow w kazdym kanale
  cLevelSoft = 0.10;   // miekki brzeg plamy, czesc odstepu poziomow
  // 2. siatka. Proby z rombami i liniami odrzucone: przy oczku 5 px romb ma
  // 5 pikseli i wychodzi krzyzyk, wieksze oczko daje ciezka krate.
  // kropki: kat zmierzony we wzorcu (odstep tam 0.015)
  cDotPeriod = 0.018;  // odstep / krotszy bok calego zdjecia
  cDotCos = 0.965925826289068;   // 15 stopni
  cDotSin = 0.258819045102521;
  cDotMaxRad = 0.42;   // najwiekszy promien / odstep
  cDotFrom = 0.08;     // ciemnosc, od ktorej pojawiaja sie kropki
  cDotMul = 0.50;      // mnoznik koloru w kropce
  // 3. tusz
  cEdgeSigma = 1.2;
  cEdgeEps = 1.6;
  cWhiteSigma = 2.5;   // kontur bieli (chmury): miekkie brzegi, wieksza skala
  cMinLine = 28.0;     // krotsze grupy kreski (faktura) odpadaja
  cInkSmooth = 0.7;    // wygladzenie maski, w pikselach roboczych
  cShadowLo = 0.12;    // cienie: ponizej czern, do cShadowHi miekkie przejscie
  cShadowHi = 0.18;

// Pomniejszenie do siatki roboczej (srednia powierzchniowa). Komorka (I, J)
// obejmuje piksele zdjecia od (CX0 + I) * Scale do (CX0 + I + 1) * Scale -
// liczone od rogu calego zdjecia, wiec ta sama w wycinku i w calosci.
procedure ComicSiatkaShrink(Bitmap: TBitmap; Scale: Double; OX, OY, CX0, CY0,
  Ww, Hw: Integer; var PY, PCb, PCr: TArray<Single>);
var
  X, Y, K, I, J, Cx, Cy: Integer;
  Row: PRGBTripleArray;
  Wx, Wy, Wt, Rv, Gv, Bv: Double;
  SumR, SumG, SumB, SumW, Fx: TArray<Double>;
  Ix: TArray<Integer>;
begin
  SetLength(SumR, Ww * Hw);
  SetLength(SumG, Ww * Hw);
  SetLength(SumB, Ww * Hw);
  SetLength(SumW, Ww * Hw);
  // kolumna -> komorka i czesc piksela, ktora w niej lezy
  SetLength(Ix, Bitmap.Width);
  SetLength(Fx, Bitmap.Width);
  for X := 0 to Bitmap.Width - 1 do
  begin
    Cx := Floor((OX + X) / Scale);
    Ix[X] := Cx - CX0;
    Fx[X] := Min(1.0, (Cx + 1) * Scale - (OX + X));
  end;
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    Cy := Floor((OY + Y) / Scale);
    for J := 0 to 1 do
    begin
      Wy := Min(1.0, (Cy + 1) * Scale - (OY + Y));
      if J = 1 then Wy := 1.0 - Wy;
      if (Wy <= 1E-9) or (Cy - CY0 + J >= Hw) then Continue;
      for X := 0 to Bitmap.Width - 1 do
      begin
        Rv := Row[X].R;
        Gv := Row[X].G;
        Bv := Row[X].B;
        for I := 0 to 1 do
        begin
          Wx := Fx[X];
          if I = 1 then Wx := 1.0 - Wx;
          if (Wx <= 1E-9) or (Ix[X] + I >= Ww) then Continue;
          Wt := Wx * Wy;
          K := (Cy - CY0 + J) * Ww + Ix[X] + I;
          SumR[K] := SumR[K] + Rv * Wt;
          SumG[K] := SumG[K] + Gv * Wt;
          SumB[K] := SumB[K] + Bv * Wt;
          SumW[K] := SumW[K] + Wt;
        end;
      end;
    end;
  end;
  SetLength(PY, Ww * Hw);
  SetLength(PCb, Ww * Hw);
  SetLength(PCr, Ww * Hw);
  for K := 0 to Ww * Hw - 1 do
  begin
    Rv := SumR[K] / SumW[K];
    Gv := SumG[K] / SumW[K];
    Bv := SumB[K] / SumW[K];
    Wt := 0.299 * Rv + 0.587 * Gv + 0.114 * Bv;
    PY[K] := Wt;
    PCb[K] := (Bv - Wt) * 0.564;
    PCr[K] := (Rv - Wt) * 0.713;
  end;
end;

// Maska kreski 0..1 w skali roboczej: XDoG na wygladzonej jasnosci, bez
// krotkich grup, pogrubiona kolem i lekko wygladzona. Grupa dotykajaca brzegu
// zostaje zawsze (w wycinku nie wiadomo, jak dluga jest dalej).
procedure ComicSiatkaInk(const PY, PCb, PCr: TArray<Single>; Ww, Hw: Integer;
  WS: Double; EdgePct, ThickPct: Integer; var Ink: TArray<Single>);
var
  G1, G2, Wh: TArray<Single>;
  LineB: TArray<Boolean>;
  Stack, Comp: TArray<Integer>;
  N, K, P, Q, I, Top, Cn, Kx, Ky, Nx, Ny, Ix, Iy: Integer;
  MinX, MaxX, MinY, MaxY, MinLn, Ri: Integer;
  Vis: TArray<Boolean>;
  SigmaE, Tau, Rt, Limit, Cov: Double;
begin
  N := Ww * Hw;
  SetLength(G1, N);
  SetLength(G2, N);
  SigmaE := Max(0.5, cEdgeSigma * WS);
  Tau := 0.95 + 0.04 * (EdgePct / 100.0);   // jak w pozostalych stylach
  ComicGauss(PY, G1, Ww, Hw, SigmaE);
  ComicGauss(PY, G2, Ww, Hw, SigmaE * 1.6);
  SetLength(LineB, N);
  for K := 0 to N - 1 do
    LineB[K] := G1[K] - Tau * G2[K] < -cEdgeEps;

  // Kontur bieli: brzeg chmury jest miekki i jasny, wiec wyzej prawie nie
  // wychodzi. Mierzona jest "bialosc" = najmniejszy z kanalow R, G, B (biel 255,
  // niebo malo) w wiekszej skali; kreska lezy po ciemniejszej stronie.
  SetLength(Wh, N);
  for K := 0 to N - 1 do
    Wh[K] := EnsureRange(Min(PY[K] + PCr[K] / 0.713, Min(PY[K] + PCb[K] / 0.564,
      PY[K] - 0.344 * PCb[K] - 0.714 * PCr[K])), 0.0, 255.0);
  SigmaE := Max(0.7, cWhiteSigma * WS);
  ComicGauss(Wh, G1, Ww, Hw, SigmaE);
  ComicGauss(Wh, G2, Ww, Hw, SigmaE * 1.6);
  Limit := 9.5 - 0.08 * EdgePct;   // 50 -> 5.5
  for K := 0 to N - 1 do
    if G1[K] - G2[K] < -Limit then
      LineB[K] := True;

  MinLn := Max(2, Round(cMinLine * WS));
  SetLength(Vis, N);
  SetLength(Stack, N);
  SetLength(Comp, N);
  for K := 0 to N - 1 do
    if LineB[K] and not Vis[K] then
    begin
      Cn := 0;
      MinX := K mod Ww;
      MaxX := MinX;
      MinY := K div Ww;
      MaxY := MinY;
      Stack[0] := K;
      Top := 1;
      Vis[K] := True;
      while Top > 0 do
      begin
        Dec(Top);
        P := Stack[Top];
        Comp[Cn] := P;
        Inc(Cn);
        Kx := P mod Ww;
        Ky := P div Ww;
        MinX := Min(MinX, Kx);
        MaxX := Max(MaxX, Kx);
        MinY := Min(MinY, Ky);
        MaxY := Max(MaxY, Ky);
        for Iy := -1 to 1 do
          for Ix := -1 to 1 do
          begin
            Nx := Kx + Ix;
            Ny := Ky + Iy;
            if (Nx < 0) or (Ny < 0) or (Nx >= Ww) or (Ny >= Hw) then Continue;
            Q := Ny * Ww + Nx;
            if LineB[Q] and not Vis[Q] then
            begin
              Vis[Q] := True;
              Stack[Top] := Q;
              Inc(Top);
            end;
          end;
      end;
      if (MinX > 0) and (MinY > 0) and (MaxX < Ww - 1) and (MaxY < Hw - 1) and
         (Max(MaxX - MinX, MaxY - MinY) + 1 < MinLn) then
        for I := 0 to Cn - 1 do
          LineB[Comp[I]] := False;
    end;

  // pogrubienie kolem: suwak Grubosc 50 -> 1.25 px, 100 -> 3.25 px skali
  // roboczej; brzeg kola ulamkowy, zeby na malych zdjeciach grubosc nie skakala o caly piksel
  Rt := (0.25 + ThickPct * 0.01 + ThickPct * ThickPct * 0.0002) * WS;
  Ri := Ceil(Rt);
  for K := 0 to N - 1 do
    G1[K] := 0;
  for Ky := 0 to Hw - 1 do
    for Kx := 0 to Ww - 1 do
      if LineB[Ky * Ww + Kx] then
        for Iy := -Ri to Ri do
        begin
          if (Ky + Iy < 0) or (Ky + Iy >= Hw) then Continue;
          for Ix := -Ri to Ri do
          begin
            if (Kx + Ix < 0) or (Kx + Ix >= Ww) then Continue;
            Cov := Min(1.0, Rt + 1.0 - Sqrt(Ix * Ix + Iy * Iy));
            P := (Ky + Iy) * Ww + Kx + Ix;
            if Cov > G1[P] then
              G1[P] := Cov;
          end;
        end;
  SetLength(Ink, N);
  ComicGauss(G1, Ink, Ww, Hw, cInkSmooth);
end;

// Ciemnosc kropki 0..1: kolo w wezle siatki obroconej o 15 stopni.
function DotCover(Gx, Gy: Integer; Period, Dark: Double): Double;
var
  U, V, Rad: Double;
begin
  Result := 0.0;
  if Dark <= cDotFrom then Exit;
  U := (Gx * cDotCos + Gy * cDotSin) / Period;
  V := (Gy * cDotCos - Gx * cDotSin) / Period;
  U := (U - Floor(U + 0.5)) * Period;
  V := (V - Floor(V + 0.5)) * Period;
  Rad := cDotMaxRad * Period * Sqrt((Dark - cDotFrom) / (1.0 - cDotFrom));
  Result := EnsureRange(Rad - Sqrt(U * U + V * V) + 0.5, 0.0, 1.0) * Min(1.0, Rad);
end;

// Ciecie kanalu 0..1 na Steps + 1 rownych poziomow; skok miedzy poziomami
// zmiekczony na ulamku odstepu, zeby brzeg plamy nie mial schodkow.
function CutLevel(Value: Double; Steps: Integer): Double;
var
  Base: Integer;
  Part: Double;
begin
  Base := Floor(Value * Steps);
  Part := EnsureRange((Value * Steps - Base - 0.5) / cLevelSoft + 0.5, 0.0, 1.0);
  Result := Min(1.0, (Base + Part) / Steps);
end;

procedure DoComicKropki(Bitmap: TBitmap; Colors, EdgePct, ThickPct: Integer);
var
  W, H, Ww, Hw, X, Y, I, K, OX, OY, CX0, CY0, Steps: Integer;
  X0, X1, Y0, Y1: Integer;
  Side, Scale, WS, Fx, Fy, Ax, Ay, Yv, Cb, Cr, Dy, Db, Dr: Double;
  Wt, Sw, Sy, Sb, Sr, Rv, Gv, Bv, Hi, Lo, Lum, Sat, NewL, NewC, Tn, InkA, Mul, DotStep: Double;
  Row: PRGBTripleArray;
  PY, PCb, PCr, Ink: TArray<Single>;
  RangeW: array[0..511] of Double;
  Idx: array[0..3] of Integer;
  Wb: array[0..3] of Double;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;

  // Wymiary calego zdjecia; Round usuwa bledy dzielenia, wiec wycinek dostaje
  // dokladnie te sama skale i ten sam okres co cale zdjecie.
  Side := Sqrt(Round(Int64(W) * H * Sqr(EffectAreaScale)));
  Scale := Max(1.0, Side / cRefSize);
  WS := Min(1.0, Side / cRefSize);
  DotStep := Max(4.0, Round(EffectMinSide(W, H)) * cDotPeriod);
  Steps := Max(2, Round(Colors * cLevelsPerColor)) - 1;
  OX := EffectOrgX(W);
  OY := EffectOrgY(H);
  CX0 := Floor(OX / Scale);
  CY0 := Floor(OY / Scale);
  Ww := Floor((OX + W - 1) / Scale) - CX0 + 1;
  Hw := Floor((OY + H - 1) / Scale) - CY0 + 1;

  // 1. wygladzona baza i 3. maska kreski w skali roboczej
  ComicSiatkaShrink(Bitmap, Scale, OX, OY, CX0, CY0, Ww, Hw, PY, PCb, PCr);
  ComicBilateral(PY, PCb, PCr, Ww, Hw, Max(0.75, cBilatSigma * WS), cBilatRange,
    cBilatIter);
  ComicSiatkaInk(PY, PCb, PCr, Ww, Hw, WS, EdgePct, ThickPct, Ink);

  for I := 0 to 511 do
    RangeW[I] := Exp(-(I * I) / (2 * cUpRange * cUpRange)) + 1E-6;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    Fy := (OY + Y + 0.5) / Scale - 0.5 - CY0;
    Y0 := Floor(Fy);
    Ay := Fy - Y0;
    Y1 := Min(Y0 + 1, Hw - 1);
    Y0 := Max(Y0, 0);
    for X := 0 to W - 1 do
    begin
      Fx := (OX + X + 0.5) / Scale - 0.5 - CX0;
      X0 := Floor(Fx);
      Ax := Fx - X0;
      X1 := Min(X0 + 1, Ww - 1);
      X0 := Max(X0, 0);
      Idx[0] := Y0 * Ww + X0;
      Wb[0] := (1 - Ax) * (1 - Ay);
      Idx[1] := Y0 * Ww + X1;
      Wb[1] := Ax * (1 - Ay);
      Idx[2] := Y1 * Ww + X0;
      Wb[2] := (1 - Ax) * Ay;
      Idx[3] := Y1 * Ww + X1;
      Wb[3] := Ax * Ay;

      // baza w pelnej rozdzielczosci: z 4 komorek licza sie glownie te o barwie
      // zblizonej do piksela zdjecia - krawedzie zostaja ostre
      Rv := Row[X].R;
      Gv := Row[X].G;
      Bv := Row[X].B;
      Yv := 0.299 * Rv + 0.587 * Gv + 0.114 * Bv;
      Cb := (Bv - Yv) * 0.564;
      Cr := (Rv - Yv) * 0.713;
      Sw := 0;
      Sy := 0;
      Sb := 0;
      Sr := 0;
      InkA := 0;
      for I := 0 to 3 do
      begin
        K := Idx[I];
        InkA := InkA + Wb[I] * Ink[K];
        Dy := PY[K] - Yv;
        Db := PCb[K] - Cb;
        Dr := PCr[K] - Cr;
        Wt := Wb[I] * RangeW[Min(511, Round(Sqrt(Dy * Dy + Db * Db + Dr * Dr)))];
        Sw := Sw + Wt;
        Sy := Sy + Wt * PY[K];
        Sb := Sb + Wt * PCb[K];
        Sr := Sr + Wt * PCr[K];
      end;
      Yv := Sy / Sw;
      Cb := Sb / Sw;
      Cr := Sr / Sw;
      Rv := EnsureRange((Yv + Cr / 0.713) / 255.0, 0.0, 1.0);
      Gv := EnsureRange((Yv - 0.344 * Cb - 0.714 * Cr) / 255.0, 0.0, 1.0);
      Bv := EnsureRange((Yv + Cb / 0.564) / 255.0, 0.0, 1.0);

      // nasycenie i krzywa S w HSL (barwa bez zmian, kanaly nie wychodza
      // poza 0..1, bo nasycenie ograniczone do 1)
      Hi := Max(Rv, Max(Gv, Bv));
      Lo := Min(Rv, Min(Gv, Bv));
      Lum := (Hi + Lo) * 0.5;
      Tn := EnsureRange((Lum - cBlackPt) / (cWhitePt - cBlackPt), 0.0, 1.0);
      NewL := Tn + cCurveMix * (Tn * Tn * (3 - 2 * Tn) - Tn);
      if Hi - Lo > 1E-6 then
      begin
        Sat := Min(1.0, (Hi - Lo) / Max(1E-6, 1 - Abs(2 * Lum - 1)) * cSatBoost);
        NewC := Sat * (1 - Abs(2 * NewL - 1)) / (Hi - Lo);
      end
      else
        NewC := 0;
      // plaskie plamy: kazdy kanal ciety osobno (stad turkus i lila na niebie)
      Rv := CutLevel(NewL + (Rv - Lum) * NewC, Steps);
      Gv := CutLevel(NewL + (Gv - Lum) * NewC, Steps);
      Bv := CutLevel(NewL + (Bv - Lum) * NewC, Steps);

      // 2. kropki przyciemniaja kolor; 3. na wierzchu czern: kreska i cienie
      Mul := 1.0 - (1.0 - cDotMul) * DotCover(OX + X, OY + Y, DotStep, 1.0 - NewL);
      // brzeg kreski ok. 1 px przy kazdej skali
      InkA := EnsureRange((InkA - 0.5) * Scale * 1.75 + 0.5, 0.0, 1.0);
      Tn := EnsureRange((cShadowHi - NewL) / (cShadowHi - cShadowLo), 0.0, 1.0);
      InkA := Max(InkA, Tn * Tn * (3 - 2 * Tn));
      Mul := Mul * (1.0 - InkA) * 255.0;
      Row[X].R := Byte(EnsureRange(Round(Rv * Mul), 0, 255));
      Row[X].G := Byte(EnsureRange(Round(Gv * Mul), 0, 255));
      Row[X].B := Byte(EnsureRange(Round(Bv * Mul), 0, 255));
    end;
  end;
end;

end.
