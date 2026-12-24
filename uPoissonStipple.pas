unit uPoissonStipple;

// Raster Poissona: czarne kropki jednej wielkosci, ton z ich gestosci.
// DoPoissonDots (2026-12-23) - sposob uzywany w oknie, krok makra POISSON2.
// DoPoissonStipple - dawny sposob, tylko dla nagranych makr z krokiem POISSON;
// nie zmieniac, makro ma dawac taki sam wynik po latach.
//
// Dawny sposob: Poisson o zmiennym promieniu (Bridson, dart throwing) z zasiewem siatkowym.
// Promien lokalny r(x,y) zalezy od tonu: ciemno -> rMin, jasno -> rMax = PoissonRatio * rMin.
// Srednica kropki = rMin, wiec kropki sie nie nakladaja (dwa punkty: odleglosc >= max(r(p), r(q))).
// Zasiew: jeden kandydat na komorke siatki, akceptacja wg lokalnego promienia (bez tego jasne obszary zostaja puste).
// PoissonRatio jest zalozeniem autora eksperymentu, nie wynika z dokumentacji.
// Ziarno losowania lokalne (LCG wg RTL), wynik powtarzalny, bez globalnego RandSeed.

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Graphics;

// Pelny obraz: srednica = SizeTenths/1000 * krotszy bok. GammaPct: 10..500 (100 = liniowa).
// ACancel: opcjonalne przerwanie (sprawdzane w petlach); nil = bez anulowania.
procedure DoPoissonStipple(Bitmap: TBitmap; SizeTenths, GammaPct: Integer; const ACancel: TFunc<Boolean> = nil);

// Srednica w pikselach (DiamPx), minimalna srednica MinDiamPx (0 = bez ograniczenia).
procedure DoPoissonStipplePx(Bitmap: TBitmap; DiamPx: Double; GammaPct: Integer; MinDiamPx: Double; const ACancel: TFunc<Boolean> = nil);

// Srednica = SizeTenths/1000 * krotszy bok. BrightPct: 100 = tony jak na zdjeciu,
// wiecej = jasniej, mniej = ciemniej; czern i biel zostaja.
procedure DoPoissonDots(Bitmap: TBitmap; SizeTenths, BrightPct: Integer; const ACancel: TFunc<Boolean> = nil);

// To samo ze srednica w pikselach (co najmniej 1).
procedure DoPoissonDotsPx(Bitmap: TBitmap; DiamPx: Double; BrightPct: Integer; const ACancel: TFunc<Boolean> = nil);

implementation

uses
  uEffectScale;

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  PoissonRatio = 6.0;  // ZALOZENIE eksperymentu: rMax = 6 * rMin
  Attempts = 8;        // liczba prob wokol aktywnego punktu (wczesniej 30; test: ~2x mniej sprawdzen, liczba punktow i korelacja tonu bez zmian)

procedure DoPoissonStipple(Bitmap: TBitmap; SizeTenths, GammaPct: Integer; const ACancel: TFunc<Boolean>);
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) or (SizeTenths < 1) then Exit;
  DoPoissonStipplePx(Bitmap, SizeTenths / 1000.0 * EffectMinSide(Bitmap.Width, Bitmap.Height), GammaPct, 0, ACancel);
end;

procedure DoPoissonStipplePx(Bitmap: TBitmap; DiamPx: Double; GammaPct: Integer; MinDiamPx: Double; const ACancel: TFunc<Boolean>);
var
  W, H, NPts, NAct, RangeCells, GW, GH: Integer;
  rMin, rMax, cell, gam, twoPi, rd: Double;
  Grid: array of Integer;          // 0 = puste, i+1 = indeks punktu
  PX, PY, PR: array of Double;
  Active: array of Integer;
  Lines: array of PRGBTripleArray;
  x0, y0, gx, gy, ia, p, a, x, y, x1, x2, y1, y2: Integer;
  RState: UInt32;
  cx, cy, rc, ang, rad: Double;
  ok: Boolean;

  function Rand32: UInt32;
  begin
    RState := UInt32((UInt64(RState) * $08088405 + 1) and $FFFFFFFF);
    Result := RState;
  end;

  function RandReal: Extended;
  const
    two2neg32: Double = ((1.0 / $10000) / $10000);  // 2^-32
  var
    F: Extended;
  begin
    F := Int64(Rand32);
    Result := F * two2neg32;
  end;

  function RandRange(ARange: Integer): Integer;
  begin
    Result := (UInt64(UInt32(ARange)) * UInt64(Rand32)) shr 32;
  end;

  function Cancelled: Boolean;
  begin
    Result := Assigned(ACancel) and ACancel();
  end;

  function RadiusAt(x, y: Integer): Double;
  var
    px: TRGBTriple;
    g: Integer;
    ink: Double;
  begin
    px := Lines[y][x];
    g := (Integer(px.R) * 299 + Integer(px.G) * 587 + Integer(px.B) * 114) div 1000;
    ink := Power(1.0 - g / 255.0, gam);
    Result := rMin + (rMax - rMin) * (1.0 - ink);
  end;

  procedure GrowPoints;
  var
    n: Integer;
  begin
    if NPts < Length(PX) then Exit;
    n := Length(PX) * 2 + 1024;
    SetLength(PX, n);
    SetLength(PY, n);
    SetLength(PR, n);
    SetLength(Active, n);
  end;

  function Accept(cx, cy, rc: Double): Boolean;
  var
    jx, jy, q, gx, gy: Integer;
    dx, dy, lim: Double;
  begin
    Result := False;
    gx := Floor(cx / cell);
    gy := Floor(cy / cell);
    for jy := Max(0, gy - RangeCells) to Min(GH - 1, gy + RangeCells) do
      for jx := Max(0, gx - RangeCells) to Min(GW - 1, gx + RangeCells) do
      begin
        q := Grid[jy * GW + jx];
        if q = 0 then Continue;
        Dec(q);
        dx := cx - PX[q];
        dy := cy - PY[q];
        lim := Max(rc, PR[q]);
        if dx * dx + dy * dy < lim * lim then Exit;
      end;
    Result := True;
  end;

  procedure AddPoint(cx, cy, rc: Double);
  var
    gx, gy: Integer;
  begin
    GrowPoints;
    PX[NPts] := cx;
    PY[NPts] := cy;
    PR[NPts] := rc;
    gx := Floor(cx / cell);
    gy := Floor(cy / cell);
    Grid[gy * GW + gx] := NPts + 1;
    Active[NAct] := NPts;
    Inc(NAct);
    Inc(NPts);
  end;

begin
  if Bitmap = nil then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  // kropka co najmniej 1 px: mniejsza nic nie rysuje, a przy pasku 1 x 5000
  // i najmniejszej kropce (0,001 px) siatka miala miliardy pol - przepelnienie
  // GW * GH (przeglad Neona, porcja 6)
  rMin := Max(1.0, Max(DiamPx, MinDiamPx));
  if (W = 0) or (H = 0) or (rMin <= 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  rMax := rMin * PoissonRatio;
  gam := GammaPct / 100.0;
  twoPi := 2.0 * Pi;
  rd := rMin / 2.0;

  // Siatka: bok komorki = rMin/1.5, dwa punkty nie trafiaja do tej samej komorki.
  cell := rMin / 1.5;
  GW := Ceil(W / cell) + 1;
  GH := Ceil(H / cell) + 1;
  RangeCells := Ceil(rMax / cell) + 1;
  SetLength(Grid, GW * GH);
  FillChar(Grid[0], Length(Grid) * SizeOf(Integer), 0);

  SetLength(Lines, H);
  for y := 0 to H - 1 do
    Lines[y] := PRGBTripleArray(Bitmap.ScanLine[y]);

  RState := 20261010;
  try
    NPts := 0;
    NAct := 0;
    GrowPoints;

    // Zasiew: po jednym kandydacie na komorke siatki.
    for gy := 0 to GH - 1 do
    begin
      if Cancelled then Exit;
      for gx := 0 to GW - 1 do
      begin
        x0 := Trunc((gx + RandReal) * cell);
        y0 := Trunc((gy + RandReal) * cell);
        if (x0 >= W) or (y0 >= H) then Continue;
        rc := RadiusAt(x0, y0);
        if Accept(x0 + 0.5, y0 + 0.5, rc) then
          AddPoint(x0 + 0.5, y0 + 0.5, rc);
      end;
    end;

    // Rozrastanie.
    while NAct > 0 do
    begin
      if Cancelled then Exit;
      ia := RandRange(NAct);
      p := Active[ia];
      ok := False;
      for a := 1 to Attempts do
      begin
        ang := RandReal * twoPi;
        rad := PR[p] * (1.0 + RandReal);
        cx := PX[p] + rad * Cos(ang);
        cy := PY[p] + rad * Sin(ang);
        if (cx < 0) or (cy < 0) or (cx >= W) or (cy >= H) then Continue;
        rc := RadiusAt(Trunc(cx), Trunc(cy));
        if Accept(cx, cy, rc) then
        begin
          AddPoint(cx, cy, rc);
          ok := True;
          Break;
        end;
      end;
      if not ok then
      begin
        Active[ia] := Active[NAct - 1];
        Dec(NAct);
      end;
    end;

    // Rysowanie: biale tlo, czarne kropki o srednicy rMin.
    for y := 0 to H - 1 do
    begin
      if Cancelled then Exit;
      for x := 0 to W - 1 do
      begin
        Lines[y][x].R := 255;
        Lines[y][x].G := 255;
        Lines[y][x].B := 255;
      end;
    end;

    for p := 0 to NPts - 1 do
    begin
      if Cancelled then Exit;
      x1 := Max(0, Floor(PX[p] - rd) - 1);
      x2 := Min(W - 1, Ceil(PX[p] + rd) + 1);
      y1 := Max(0, Floor(PY[p] - rd) - 1);
      y2 := Min(H - 1, Ceil(PY[p] + rd) + 1);
      for y := y1 to y2 do
        for x := x1 to x2 do
          if Sqr(x + 0.5 - PX[p]) + Sqr(y + 0.5 - PY[p]) <= rd * rd then
          begin
            Lines[y][x].R := 0;
            Lines[y][x].G := 0;
            Lines[y][x].B := 0;
          end;
    end;
  finally
  end;
end;

// Odstep kropek (wielokrotnosc srednicy), ktory daje potrzebne pokrycie czernia.
// Tabela zmierzona dla tego sposobu rozrzucania; ponizej 1,0 kropki zachodza na
// siebie - bez tego czern pokrywala tylko polowe papieru.
function DotSpacing(ACover: Double): Double;
const
  cCover: array[0..9] of Double =
    (1.0, 0.998, 0.956, 0.851, 0.719, 0.592, 0.483, 0.337, 0.218, 0.123);
  cStep: array[0..9] of Double =
    (0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.2, 1.5, 2.0);
var
  i: Integer;
begin
  if ACover >= cCover[1] then Exit(cStep[1]);
  for i := 1 to High(cCover) - 1 do
    if ACover >= cCover[i + 1] then
      Exit(cStep[i + 1] + (ACover - cCover[i + 1]) / (cCover[i] - cCover[i + 1])
        * (cStep[i] - cStep[i + 1]));
  Result := Min(10.0, Sqrt(0.489 / Max(ACover, 0.0001)));
end;

procedure DoPoissonDots(Bitmap: TBitmap; SizeTenths, BrightPct: Integer; const ACancel: TFunc<Boolean>);
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) or (SizeTenths < 1) then Exit;
  DoPoissonDotsPx(Bitmap, SizeTenths / 1000.0 * EffectMinSide(Bitmap.Width, Bitmap.Height), BrightPct, ACancel);
end;

procedure DoPoissonDotsPx(Bitmap: TBitmap; DiamPx: Double; BrightPct: Integer; const ACancel: TFunc<Boolean>);
const
  cWhite = 252.0;      // od tej jasnosci czysty papier, bez kropek
  cTries = 8;          // prob wokol kazdej kropki
var
  W, H, GW, GH, NX, NY, NPts, NAct: Integer;
  Lines: array of PRGBTripleArray;
  Space: array[0..255] of Double;      // odstep dla jasnosci; 0 = bez kropki
  Head, Next, Active: array of Integer; // Head: kropki w polu siatki, -1 = brak
  PX, PY, PR: array of Single;
  Diam, Seed, Rad, Lum, Ang, Dist, cx, cy: Double;
  RState: UInt32;
  g, i, j, k, p, x, y, x1, x2, y1, y2: Integer;
  Added: Boolean;

  function Rnd: Double;
  const
    cInv = 1.0 / 4294967296.0;   // 2^-32
  begin
    RState := UInt32((UInt64(RState) * $08088405 + 1) and $FFFFFFFF);
    Result := RState * cInv;
  end;

  function Cancelled: Boolean;
  begin
    Result := Assigned(ACancel) and ACancel();
  end;

  // Stawia kropke, jesli zadna sasiednia nie jest za blisko. Granica to srednia
  // odstepow obu miejsc: wiekszy z dwoch robil jasna obwodke przy krawedziach.
  function TryAdd(ax, ay: Double): Boolean;
  var
    c: TRGBTriple;
    r, dx, dy, lim: Double;
    n, gx, gy, ix, iy, q: Integer;
  begin
    Result := False;
    c := Lines[Trunc(ay)][Trunc(ax)];
    r := Space[(Integer(c.R) * 299 + Integer(c.G) * 587 + Integer(c.B) * 114) div 1000];
    if r <= 0 then Exit;
    n := Trunc(r / Diam) + 1;
    gx := Trunc(ax / Diam);
    gy := Trunc(ay / Diam);
    for iy := Max(0, gy - n) to Min(GH - 1, gy + n) do
      for ix := Max(0, gx - n) to Min(GW - 1, gx + n) do
      begin
        q := Head[iy * GW + ix];
        while q >= 0 do
        begin
          dx := PX[q] - ax;
          dy := PY[q] - ay;
          lim := (r + PR[q]) * 0.5;
          if dx * dx + dy * dy < lim * lim then Exit;
          q := Next[q];
        end;
      end;
    if NPts >= Length(PX) then
    begin
      n := Length(PX) * 2 + 65536;
      SetLength(PX, n);
      SetLength(PY, n);
      SetLength(PR, n);
      SetLength(Next, n);
      SetLength(Active, n);
    end;
    PX[NPts] := ax;
    PY[NPts] := ay;
    PR[NPts] := r;
    q := gy * GW + gx;
    Next[NPts] := Head[q];
    Head[q] := NPts;
    Active[NAct] := NPts;
    Inc(NAct);
    Inc(NPts);
    Result := True;
  end;

begin
  if Bitmap = nil then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  Diam := Max(1.0, DiamPx);

  // Potega zamiast mnozenia: czern i biel zostaja, zmieniaja sie szarosci.
  for g := 0 to 255 do
  begin
    Lum := 255.0 * Power(g / 255.0, 100.0 / EnsureRange(BrightPct, 10, 1000));
    if Lum >= cWhite then
      Space[g] := 0
    else
      Space[g] := Diam * DotSpacing(1.0 - Lum / 255.0);
  end;

  SetLength(Lines, H);
  for y := 0 to H - 1 do
    Lines[y] := PRGBTripleArray(Bitmap.ScanLine[y]);

  GW := Trunc(W / Diam) + 1;
  GH := Trunc(H / Diam) + 1;
  SetLength(Head, GW * GH);
  for i := 0 to High(Head) do
    Head[i] := -1;
  NPts := 0;
  NAct := 0;
  RState := 20261010;   // stale: to samo zdjecie i ustawienia = te same kropki

  // Zasiew: jedna proba na pole siatki, zeby zadne miejsce nie zostalo puste.
  Seed := Diam / 1.5;
  NX := Trunc(W / Seed) + 1;
  NY := Trunc(H / Seed) + 1;
  for j := 0 to NY - 1 do
  begin
    if Cancelled then Exit;
    for i := 0 to NX - 1 do
    begin
      cx := (i + Rnd) * Seed;
      cy := (j + Rnd) * Seed;
      if (cx < W) and (cy < H) then
        TryAdd(cx, cy);
    end;
  end;

  // Zageszczanie: nowe kropki wokol juz postawionych, az zabraknie miejsca.
  i := 0;
  while NAct > 0 do
  begin
    Inc(i);
    if (i and $3FF = 0) and Cancelled then Exit;
    k := Trunc(Rnd * NAct);
    p := Active[k];
    Added := False;
    for j := 1 to cTries do
    begin
      Ang := Rnd * 2.0 * Pi;
      Dist := PR[p] * (1.0 + Rnd);
      cx := PX[p] + Dist * Cos(Ang);
      cy := PY[p] + Dist * Sin(Ang);
      if (cx < 0) or (cy < 0) or (cx >= W) or (cy >= H) then Continue;
      Added := TryAdd(cx, cy);
      if Added then Break;
    end;
    if not Added then
    begin
      Dec(NAct);
      Active[k] := Active[NAct];
    end;
  end;

  // Rysowanie: bialy papier, czarne kropki.
  if Cancelled then Exit;
  for y := 0 to H - 1 do
    FillChar(Lines[y][0], W * SizeOf(TRGBTriple), 255);
  Rad := Diam / 2.0;
  for p := 0 to NPts - 1 do
  begin
    if (p and $3FFF = 0) and Cancelled then Exit;
    x1 := Max(0, Trunc(PX[p] - Rad) - 1);
    x2 := Min(W - 1, Trunc(PX[p] + Rad) + 1);
    y1 := Max(0, Trunc(PY[p] - Rad) - 1);
    y2 := Min(H - 1, Trunc(PY[p] + Rad) + 1);
    for y := y1 to y2 do
      for x := x1 to x2 do
        if Sqr(x + 0.5 - PX[p]) + Sqr(y + 0.5 - PY[p]) <= Rad * Rad then
        begin
          Lines[y][x].R := 0;
          Lines[y][x].G := 0;
          Lines[y][x].B := 0;
        end;
  end;
end;

end.
