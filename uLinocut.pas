unit uLinocut;

// Linoryt (2026-10-25): prog liczony na mocno zmniejszonym obrazie (decyzja,
// co jest istotne), obrys plam jako krzywe z ostrymi naroznikami (jak obrys
// skanu szkicu w programie wektorowym) i narysowanie ich w pelnej
// rozdzielczosci. Przebieg z prototypu tools\tmp\linoryt\wektor.py:
//   zmniejszenie (HALFTONE) -> szarosc -> CLAHE 6x6 -> rozmycie 3 +
//   wyostrzenie 6 + prog (jak Prog, DoLinocut) -> usuniecie plam i dziurek
//   mniejszych niz MinArea (suwak, jak w Tworzeniu nadruku) ->
//   obrys petli po krawedziach pikseli -> wygladzenie z naroznikami ->
//   wypelnienie (Graphics32, parzysto-nieparzyste) -> czysta czern/biel.
// Ksztalty nie zaleza od rozdzielczosci wyjscia, wiec podglad i fragment 1:1
// rysuja sie z tych samych ksztaltow co pelny obraz.
//
// Autorstwo (2026-10-25): procedure - zmniejszenie zdjecia, prog na
// zmniejszonym obrazie, normalizacja oswietlenia przed progiem, obrys plam
// jak przy wektoryzacji skanu szkicu, usuwanie wysepek jak w Tworzeniu
// nadruku - ulozyl autor programu, Adam Bogumił Mierzwa. Wykonanie (dobor
// CLAHE, obrys z naroznikami, kod) wedlug jego wskazowek, z jego akceptacja
// kazdego etapu na zdjeciach testowych. Kod napisany od zera, bez cudzych
// zrodel; Potrace (GPL) celowo nie uzyty. Przebieg prob i decyzji:
// ZADANIA.md, sekcja "Linoryt / drzeworyt / staloryt".

interface

uses
  Winapi.Windows, Vcl.Graphics, GR32;   // Windows przed Graphics: TBitmap = Vcl.Graphics.TBitmap

type
  TLinocutShapes = record
    SmallW, SmallH: Integer;              // siatka, na ktorej liczono obrys
    Loops: TArrayOfArrayOfFloatPoint;     // petle w jednostkach siatki
    Removed: Integer;                     // usuniete wysepki i dziurki
  end;

const
  cLinocutThresholdDefault = 50;
  cLinocutSimplifyDefault = 6;
  // min. powierzchnia plamy (px obrazu roboczego) - jak w Tworzeniu nadruku
  cLinocutMinAreaDefault = 3;
  cLinocutMinAreaMax = 50;

// Dluzszy bok obrazu roboczego dla suwaka Uproszczenie 1..10 (640..100 px).
function LinocutWorkSize(Simplify: Integer): Integer;
procedure BuildLinocutShapes(Src: TBitmap; Threshold, Simplify, MinArea: Integer;
  out Shapes: TLinocutShapes);
// Rysuje fragment (OffX, OffY, Dst.Width x Dst.Height) obrazu o rozmiarze
// FullW x FullH; Dst musi miec ustawiony rozmiar.
procedure RenderLinocutShapes(const Shapes: TLinocutShapes; Dst: TBitmap;
  FullW, FullH, OffX, OffY: Integer);
procedure DoLinocut2(Bitmap: TBitmap; Threshold, Simplify, MinArea: Integer);

// Zapis SVG obrazu czarno-bialego (2026-12-15): gotowa praca po Linorycie
// albo Progu i poprawkach pedzlem. Zwykle zdjecia nie sa wektoryzowane.
type
  TSVGCheck = (svgOK, svgNotBlackWhite, svgTooDetailed);

// Jeden przebieg po pikselach, bez dodatkowej pamieci:
//  - svgNotBlackWhite: kolor ponad 0,5% pikseli albo szarosci ponad 3%
//    (wygladzone krawedzie pedzla dopuszczalne);
//  - svgTooDetailed: raster / roztrzasanie / szum - dlugosc krawedzi
//    plam wzgledem obrazu (kappa = krawedzie / sqrt(W*H)) ponad
//    cSVGMaxKappa albo krawedzi ponad cSVGMaxEdges (pamiec w 32 bitach).
function CheckSVGImage(Bmp: TBitmap): TSVGCheck;
// Komunikat dla wyniku CheckSVGImage (pusty dla svgOK).
function SVGCheckMessage(ACheck: TSVGCheck): string;
// Czarne plamy jako sciezki SVG: jedna <path> na plame z jej dziurkami
// (parzysto-nieparzyste), bez tla - ploter tnie tylko ksztalty; rozmiar w mm
// z ADpi. Wyjatek z SVGCheckMessage, gdy obraz sie nie nadaje albo ksztaltow
// jest ponad cSVGMaxShapes.
procedure SaveBlackWhiteSVG(Bmp: TBitmap; const APath: string; ADpi: Integer);

implementation

uses
  System.SysUtils, System.Classes, System.Types, System.Math, GR32_Polygons,
  uConvolution, frmLinocutDlg, uEffectScale, uI18n;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  // wiersz TBitmap32 - GR32 TColor32Array to array[0..0] (GR32.pas:81),
  // przy $R+ indeks > 0 daje Range check error
  PColor32Row = ^TColor32Row;
  TColor32Row = array[0..MaxInt div SizeOf(TColor32) - 1] of TColor32;

const
  cClaheTiles = 6;
  cClaheClip = 2.0;
  cCornerDeg = 60.0;     // zalamanie wieksze = naroznik (zostaje ostry)
  cCornerSpan = 3;       // okno (punkty) do pomiaru kata
  cSmoothIters = 6;      // przejscia wygladzania miedzy naroznikami
  cBandRows = 512;       // rysowanie pelnego obrazu pasami
  // zapis SVG (2026-12-15): kappa = krawedzie plam / sqrt(W*H) - nie zalezy
  // od rozdzielczosci; krawedzie i petle - pamiec i rozmiar pliku
  cSVGMaxKappa = 250;
  cSVGMaxEdges = 3000000;
  cSVGMaxShapes = 12000;

function LinocutWorkSize(Simplify: Integer): Integer;
begin
  Simplify := EnsureRange(Simplify, 1, 10);
  Result := 700 - 60 * Simplify;
end;

// Wyrownanie histogramu w kafelkach z ograniczeniem kontrastu (CLAHE);
// mapy kafelkow laczone dwuliniowo miedzy srodkami kafelkow.
procedure Clahe(var G: TBytes; W, H: Integer);
var
  Tiles, I, J, X, Y, K, X0, X1, Y0, Y1, Cnt, V: Integer;
  TY, TX: array of Integer;
  CY, CX: array of Double;
  Maps: array of array of array[0..255] of Single;
  Hist: array[0..255] of Double;
  Lim, Excess, Sum, F, WY, WX, R: Double;
  RY0, RY1, RX0, RX1: array of Integer;
  RWY, RWX: array of Double;

  procedure Locate(P: Integer; const C: array of Double; out A, B: Integer; out Wt: Double);
  var
    N: Integer;
  begin
    N := Length(C);
    if P <= C[0] then begin A := 0; B := 0; Wt := 0; Exit; end;
    if P >= C[N - 1] then begin A := N - 1; B := N - 1; Wt := 0; Exit; end;
    A := 0;
    while (A < N - 2) and (C[A + 1] <= P) do Inc(A);
    B := A + 1;
    Wt := (P - C[A]) / (C[B] - C[A]);
  end;

begin
  // kafelki tej wielkosci co na calym zdjeciu - przy wycinku zaznaczenia mniej
  Tiles := Min(Max(1, Round(cClaheTiles / EffectAreaScale)), Min(W, H));
  if Tiles < 1 then Exit;
  SetLength(TY, Tiles + 1); SetLength(TX, Tiles + 1);
  for I := 0 to Tiles do
  begin
    TY[I] := I * H div Tiles;
    TX[I] := I * W div Tiles;
  end;
  SetLength(Maps, Tiles, Tiles);
  for I := 0 to Tiles - 1 do
    for J := 0 to Tiles - 1 do
    begin
      FillChar(Hist, SizeOf(Hist), 0);
      Cnt := 0;
      for Y := TY[I] to TY[I + 1] - 1 do
        for X := TX[J] to TX[J + 1] - 1 do
        begin
          Hist[G[Y * W + X]] := Hist[G[Y * W + X]] + 1;
          Inc(Cnt);
        end;
      Lim := cClaheClip * Max(1, Cnt) / 256;
      Excess := 0;
      for K := 0 to 255 do
        if Hist[K] > Lim then
        begin
          Excess := Excess + Hist[K] - Lim;
          Hist[K] := Lim;
        end;
      Sum := 0;
      for K := 0 to 255 do
        Sum := Sum + Hist[K] + Excess / 256;
      F := 0;
      for K := 0 to 255 do
      begin
        F := F + Hist[K] + Excess / 256;
        if Sum > 0 then
          Maps[I][J][K] := F / Sum * 255
        else
          Maps[I][J][K] := K;
      end;
    end;

  SetLength(CY, Tiles); SetLength(CX, Tiles);
  for I := 0 to Tiles - 1 do
  begin
    CY[I] := (TY[I] + TY[I + 1]) / 2;
    CX[I] := (TX[I] + TX[I + 1]) / 2;
  end;
  SetLength(RY0, H); SetLength(RY1, H); SetLength(RWY, H);
  for Y := 0 to H - 1 do
    Locate(Y, CY, RY0[Y], RY1[Y], RWY[Y]);
  SetLength(RX0, W); SetLength(RX1, W); SetLength(RWX, W);
  for X := 0 to W - 1 do
    Locate(X, CX, RX0[X], RX1[X], RWX[X]);

  for Y := 0 to H - 1 do
  begin
    Y0 := RY0[Y]; Y1 := RY1[Y]; WY := RWY[Y];
    for X := 0 to W - 1 do
    begin
      X0 := RX0[X]; X1 := RX1[X]; WX := RWX[X];
      V := G[Y * W + X];
      R := Maps[Y0][X0][V] * (1 - WY) * (1 - WX) + Maps[Y0][X1][V] * (1 - WY) * WX
         + Maps[Y1][X0][V] * WY * (1 - WX) + Maps[Y1][X1][V] * WY * WX;
      G[Y * W + X] := Byte(EnsureRange(Round(R), 0, 255));
    end;
  end;
end;

// Usuwa spojne obszary (sasiedztwo 4) o wartosci Value mniejsze niz MinArea,
// zamieniajac je na przeciwna wartosc. Wynik = liczba usunietych obszarow.
function DropSmall(var M: TArray<Boolean>; W, H: Integer; Value: Boolean; MinArea: Integer): Integer;
var
  Seen: TArray<Boolean>;
  Stack, Comp: TArray<Integer>;
  SP, CN, I, P, X, Y, Q: Integer;
begin
  Result := 0;
  SetLength(Seen, W * H);
  SetLength(Stack, W * H);
  SetLength(Comp, W * H);
  for I := 0 to W * H - 1 do
  begin
    if Seen[I] or (M[I] <> Value) then Continue;
    SP := 0; CN := 0;
    Stack[SP] := I; Inc(SP); Seen[I] := True;
    while SP > 0 do
    begin
      Dec(SP); P := Stack[SP];
      Comp[CN] := P; Inc(CN);
      X := P mod W; Y := P div W;
      if X > 0 then begin Q := P - 1; if (not Seen[Q]) and (M[Q] = Value) then begin Seen[Q] := True; Stack[SP] := Q; Inc(SP); end; end;
      if X < W - 1 then begin Q := P + 1; if (not Seen[Q]) and (M[Q] = Value) then begin Seen[Q] := True; Stack[SP] := Q; Inc(SP); end; end;
      if Y > 0 then begin Q := P - W; if (not Seen[Q]) and (M[Q] = Value) then begin Seen[Q] := True; Stack[SP] := Q; Inc(SP); end; end;
      if Y < H - 1 then begin Q := P + W; if (not Seen[Q]) and (M[Q] = Value) then begin Seen[Q] := True; Stack[SP] := Q; Inc(SP); end; end;
    end;
    if CN < MinArea then
    begin
      for P := 0 to CN - 1 do
        M[Comp[P]] := not Value;
      Inc(Result);
    end;
  end;
end;

// Petle po krawedziach pikseli, wnetrze (biel) po lewej. Wierzcholki w
// naroznikach siatki (W+1)x(H+1); przy styku po przekatnej wierzcholek ma
// dwie krawedzie wychodzace - wybierana ta jak w prototypie (najmniejszy
// iloczyn wektorowy z poprzednim kierunkiem).
function TraceLoops(const M: TArray<Boolean>; W, H: Integer): TArrayOfArrayOfFloatPoint;
var
  VW, NV, X, Y, V, Cur, Start, Nxt, PDX, PDY, DX, DY, N: Integer;
  Out1, Out2: TArray<Integer>;
  Loop: TArrayOfFloatPoint;
  Cnt: Integer;

  function Inside(AX, AY: Integer): Boolean;
  begin
    Result := (AX >= 0) and (AY >= 0) and (AX < W) and (AY < H) and M[AY * W + AX];
  end;

  procedure AddEdge(AX, AY, BX, BY: Integer);
  var
    A, B: Integer;
  begin
    A := AY * VW + AX; B := BY * VW + BX;
    if Out1[A] < 0 then Out1[A] := B else Out2[A] := B;
  end;

  function Cross(B: Integer): Integer;
  begin
    Result := PDX * ((B div VW) - (Cur div VW)) - PDY * ((B mod VW) - (Cur mod VW));
  end;

begin
  Result := nil;
  VW := W + 1;
  NV := VW * (H + 1);
  SetLength(Out1, NV); SetLength(Out2, NV);
  for V := 0 to NV - 1 do begin Out1[V] := -1; Out2[V] := -1; end;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if M[Y * W + X] then
      begin
        if not Inside(X, Y - 1) then AddEdge(X + 1, Y, X, Y);
        if not Inside(X, Y + 1) then AddEdge(X, Y + 1, X + 1, Y + 1);
        if not Inside(X - 1, Y) then AddEdge(X, Y, X, Y + 1);
        if not Inside(X + 1, Y) then AddEdge(X + 1, Y + 1, X + 1, Y);
      end;

  N := 0;
  for Start := 0 to NV - 1 do
    while Out1[Start] >= 0 do
    begin
      SetLength(Loop, 64); Cnt := 0;
      Cur := Start; PDX := 0; PDY := 0;
      repeat
        if Out1[Cur] < 0 then Break;
        if (Out2[Cur] >= 0) and ((PDX <> 0) or (PDY <> 0)) and
           (Cross(Out2[Cur]) < Cross(Out1[Cur])) then
        begin
          Nxt := Out2[Cur]; Out2[Cur] := -1;
        end
        else
        begin
          Nxt := Out1[Cur]; Out1[Cur] := Out2[Cur]; Out2[Cur] := -1;
        end;
        if Cnt = Length(Loop) then SetLength(Loop, Cnt * 2);
        Loop[Cnt] := FloatPoint(Cur mod VW, Cur div VW); Inc(Cnt);
        DX := (Nxt mod VW) - (Cur mod VW); DY := (Nxt div VW) - (Cur div VW);
        PDX := DX; PDY := DY;
        Cur := Nxt;
      until Cur = Start;
      if Cnt >= 4 then
      begin
        SetLength(Loop, Cnt);
        SetLength(Result, N + 1);
        Result[N] := Copy(Loop, 0, Cnt);
        Inc(N);
      end;
    end;
end;

// Schodki -> srodki krawedzi; narozniki (lokalne maksimum kata > cCornerDeg)
// zostaja na miejscu, reszta wygladzana (1-2-1).
function SmoothLoop(const P: TArrayOfFloatPoint): TArrayOfFloatPoint;
var
  N, I, It, IP, IN_: Integer;
  Q, Qs: TArrayOfFloatPoint;
  Ang: array of Double;
  Corner: array of Boolean;
  FX, FY, BX, BY, LF, LB, C: Double;
begin
  N := Length(P);
  SetLength(Q, N);
  for I := 0 to N - 1 do
  begin
    Q[I].X := (P[I].X + P[(I + 1) mod N].X) / 2;
    Q[I].Y := (P[I].Y + P[(I + 1) mod N].Y) / 2;
  end;
  if N < 6 then Exit(Q);
  SetLength(Ang, N);
  for I := 0 to N - 1 do
  begin
    FX := Q[(I + cCornerSpan) mod N].X - Q[I].X;
    FY := Q[(I + cCornerSpan) mod N].Y - Q[I].Y;
    BX := Q[I].X - Q[(I - cCornerSpan + N * 2) mod N].X;
    BY := Q[I].Y - Q[(I - cCornerSpan + N * 2) mod N].Y;
    LF := Sqrt(FX * FX + FY * FY); LB := Sqrt(BX * BX + BY * BY);
    C := (FX * BX + FY * BY) / (LF * LB + 1e-9);
    Ang[I] := RadToDeg(ArcCos(EnsureRange(C, -1.0, 1.0)));
  end;
  SetLength(Corner, N);
  for I := 0 to N - 1 do
    Corner[I] := (Ang[I] > cCornerDeg) and (Ang[I] >= Ang[(I - 1 + N) mod N]) and
                 (Ang[I] >= Ang[(I + 1) mod N]);
  SetLength(Qs, N);
  for It := 1 to cSmoothIters do
  begin
    for I := 0 to N - 1 do
      if Corner[I] then
        Qs[I] := Q[I]
      else
      begin
        IP := (I - 1 + N) mod N; IN_ := (I + 1) mod N;
        Qs[I].X := (Q[IP].X + 2 * Q[I].X + Q[IN_].X) / 4;
        Qs[I].Y := (Q[IP].Y + 2 * Q[I].Y + Q[IN_].Y) / 4;
      end;
    Q := Copy(Qs, 0, N);
  end;
  Result := Q;
end;

// Czern w zapisie SVG: jasnosc ponizej polowy.
function IsBlackPixel(const P: TRGBTriple): Boolean; inline;
begin
  Result := (P.rgbtRed * 299 + P.rgbtGreen * 587 + P.rgbtBlue * 114) div 1000 < 128;
end;

function CheckSVGImage(Bmp: TBitmap): TSVGCheck;
var
  W, H, X, Y, Lo, Hi: Integer;
  Mid, Colour, Edges, Total: Int64;
  Row: PRGBTripleArray;
  Prev, Cur, Tmp: TArray<Boolean>;
  Copy24: TBitmap;
begin
  Result := svgNotBlackWhite;
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if Bmp.PixelFormat <> pf24bit then
  begin
    // obraz glowny bez zmian - sprawdzana kopia 24-bitowa
    Copy24 := TBitmap.Create;
    try
      Copy24.Assign(Bmp);
      Copy24.PixelFormat := pf24bit;
      Exit(CheckSVGImage(Copy24));
    finally
      Copy24.Free;
    end;
  end;
  W := Bmp.Width;
  H := Bmp.Height;
  SetLength(Prev, W);
  SetLength(Cur, W);
  Mid := 0;
  Colour := 0;
  Edges := 0;
  for Y := 0 to H - 1 do
  begin
    Row := Bmp.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Lo := Min(Row[X].rgbtRed, Min(Row[X].rgbtGreen, Row[X].rgbtBlue));
      Hi := Max(Row[X].rgbtRed, Max(Row[X].rgbtGreen, Row[X].rgbtBlue));
      if Hi - Lo > 24 then Inc(Colour)
      else if (Hi > 32) and (Lo < 223) then Inc(Mid);
      Cur[X] := IsBlackPixel(Row[X]);
      // krawedzie plam: zmiana czern/biel z sasiadem z lewej i z gory
      if (X > 0) and (Cur[X] <> Cur[X - 1]) then Inc(Edges);
      if (Y > 0) and (Cur[X] <> Prev[X]) then Inc(Edges);
    end;
    Tmp := Prev; Prev := Cur; Cur := Tmp;
  end;
  // kolor: do 0,5% pikseli; posrednie szarosci (krawedzie pedzla): do 3%
  Total := Int64(W) * H;
  if (Colour * 200 > Total) or (Mid * 100 > Total * 3) then Exit;
  // pomiary 2026-12-15 (tools\tmp\svg_bw\miary.py, 4 zdjecia, 2 rozmiary):
  // linoryt kappa 6-35, prog na zdjeciu 15-118, raster 16 px 216-278,
  // raster 6 px 545-712, roztrzasanie 1190-3126
  if (Edges > cSVGMaxEdges) or (Edges > cSVGMaxKappa * Sqrt(Total)) then
    Exit(svgTooDetailed);
  Result := svgOK;
end;

function SVGCheckMessage(ACheck: TSVGCheck): string;
begin
  case ACheck of
    svgNotBlackWhite:
      Result := T('SVG saving works only for black-and-white images. Use Linocut or Threshold first.');
    svgTooDetailed:
      Result := T('The image has too many small dots (halftone, dithering or noise after Threshold). The SVG file would be too large for a plotter and vector programs. Use Linocut first.');
  else
    Result := '';
  end;
  // kazde zdanie w osobnym wierszu - okno komunikatu wezsze (2026-12-15);
  // w 9 jezykach obu komunikatow brak skrotow z kropka w srodku zdania
  Result := StringReplace(Result, '. ', '.' + sLineBreak, [rfReplaceAll]);
end;

type
  TIntLoop = TArray<TPoint>;

// Obrys czarnych plam po krawedziach pikseli dla zapisu SVG (2026-12-15).
// Ten sam kierunek i wybor przy styku po przekatnej co TraceLoops, ale bez
// tablic wierzcholkow (W+1)*(H+1): odwiedzone krawedzie jako bity, pamiec
// ok. W*H/4 bajtow zamiast 8*W*H. ASeeds[i] - czarny piksel przy petli i.
// False, gdy petli jest ponad cSVGMaxShapes (przerwane w trakcie).
function TraceBlackLoops(const M: TArray<Boolean>; W, H: Integer;
  out ALoops: TArray<TIntLoop>; out ASeeds: TArray<TPoint>): Boolean;
var
  HVis, VVis: TArray<Byte>;
  Loop: TIntLoop;
  N, X, Y, SX, SY, CX, CY, PDX, PDY, Cnt, NC, I, Pick: Integer;
  CandX, CandY: array[0..3] of Integer;
  Above, Below: Boolean;

  function Blk(AX, AY: Integer): Boolean;
  begin
    Result := (AX >= 0) and (AY >= 0) and (AX < W) and (AY < H) and M[AY * W + AX];
  end;

  function Seen(const V: TArray<Byte>; Idx: Integer): Boolean;
  begin
    Result := (V[Idx shr 3] and (1 shl (Idx and 7))) <> 0;
  end;

  procedure Mark(var V: TArray<Byte>; Idx: Integer);
  begin
    V[Idx shr 3] := V[Idx shr 3] or (1 shl (Idx and 7));
  end;

  // krawedz z (CX,CY) w kierunku (DX,DY): indeks i tablica bitow
  procedure MarkEdge(DX, DY: Integer);
  begin
    if DX < 0 then Mark(HVis, CY * W + CX - 1)
    else if DX > 0 then Mark(HVis, CY * W + CX)
    else if DY > 0 then Mark(VVis, CY * (W + 1) + CX)
    else Mark(VVis, (CY - 1) * (W + 1) + CX);
  end;

  procedure AddPoint(AX, AY: Integer);
  begin
    if Cnt = Length(Loop) then SetLength(Loop, Cnt * 2);
    Loop[Cnt] := Point(AX, AY);
    Inc(Cnt);
  end;

begin
  Result := True;
  ALoops := nil;
  ASeeds := nil;
  SetLength(HVis, (W * (H + 1) + 7) div 8);
  SetLength(VVis, ((W + 1) * H + 7) div 8);
  N := 0;
  for Y := 0 to H do
    for X := 0 to W - 1 do
    begin
      Above := Blk(X, Y - 1);
      Below := Blk(X, Y);
      if (Above = Below) or Seen(HVis, Y * W + X) then Continue;
      // poczatek petli: pozioma krawedz (gora piksela w lewo / dol w prawo)
      Mark(HVis, Y * W + X);
      SetLength(Loop, 64);
      Cnt := 0;
      if Below then
      begin
        SX := X + 1; SY := Y; PDX := -1;
        SetLength(ASeeds, N + 1); ASeeds[N] := Point(X, Y);
      end
      else
      begin
        SX := X; SY := Y; PDX := 1;
        SetLength(ASeeds, N + 1); ASeeds[N] := Point(X, Y - 1);
      end;
      PDY := 0;
      AddPoint(SX, SY);
      CX := SX + PDX; CY := SY;
      while (CX <> SX) or (CY <> SY) do
      begin
        NC := 0;
        if Blk(CX - 1, CY) and not Blk(CX - 1, CY - 1) and not Seen(HVis, CY * W + CX - 1) then
        begin CandX[NC] := -1; CandY[NC] := 0; Inc(NC); end;
        if Blk(CX, CY - 1) and not Blk(CX, CY) and not Seen(HVis, CY * W + CX) then
        begin CandX[NC] := 1; CandY[NC] := 0; Inc(NC); end;
        if Blk(CX, CY) and not Blk(CX - 1, CY) and not Seen(VVis, CY * (W + 1) + CX) then
        begin CandX[NC] := 0; CandY[NC] := 1; Inc(NC); end;
        if Blk(CX - 1, CY - 1) and not Blk(CX, CY - 1) and not Seen(VVis, (CY - 1) * (W + 1) + CX) then
        begin CandX[NC] := 0; CandY[NC] := -1; Inc(NC); end;
        if NC = 0 then Break;
        // styk po przekatnej: najmniejszy iloczyn wektorowy (jak TraceLoops)
        Pick := 0;
        for I := 1 to NC - 1 do
          if PDX * CandY[I] - PDY * CandX[I] < PDX * CandY[Pick] - PDY * CandX[Pick] then
            Pick := I;
        MarkEdge(CandX[Pick], CandY[Pick]);
        AddPoint(CX, CY);
        PDX := CandX[Pick]; PDY := CandY[Pick];
        Inc(CX, PDX); Inc(CY, PDY);
      end;
      if Cnt < 4 then
      begin
        SetLength(ASeeds, N);
        Continue;
      end;
      if N >= cSVGMaxShapes then Exit(False);
      SetLength(ALoops, N + 1);
      ALoops[N] := Copy(Loop, 0, Cnt);
      Inc(N);
    end;
end;

// Pole ze znakiem (x2): plama czarna < 0, dziurka > 0 (osie ekranu).
function LoopArea2(const L: TIntLoop): Int64;
var
  I, J: Integer;
begin
  Result := 0;
  for I := 0 to High(L) do
  begin
    J := (I + 1) mod Length(L);
    Inc(Result, Int64(L[I].X) * L[J].Y - Int64(L[J].X) * L[I].Y);
  end;
end;

// Srodek piksela (PX, PY) wewnatrz petli: przeciecia pionowych krawedzi na
// prawo (srodek piksela nigdy nie lezy na krawedzi).
function PixelInLoop(const L: TIntLoop; PX, PY: Integer): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  for I := 0 to High(L) do
  begin
    J := (I + 1) mod Length(L);
    if (L[I].X = L[J].X) and (L[I].X > PX) and ((L[I].Y > PY) <> (L[J].Y > PY)) then
      Result := not Result;
  end;
end;

// Uproszczenie lamanej (Ramer-Douglas-Peucker) z tolerancja ATol: zostaja
// punkty odlegle od cieciwy o wiecej niz ATol - narozniki i krzywizny.
function SimplifyLoop(const P: TArrayOfFloatPoint; ATol: Double): TArrayOfFloatPoint;
var
  N, I, Far, Top, A, B, Cnt: Integer;
  Keep: array of Boolean;
  Stack: array of Integer;
  DX, DY, L, D, DMax: Double;
begin
  N := Length(P);
  if N < 8 then Exit(Copy(P, 0, N));
  SetLength(Keep, N);
  // petla zamknieta: punkt 0 i najdalszy od niego dziela ja na dwie lamane
  Far := 0;
  DMax := -1;
  for I := 1 to N - 1 do
  begin
    D := Sqr(P[I].X - P[0].X) + Sqr(P[I].Y - P[0].Y);
    if D > DMax then begin DMax := D; Far := I; end;
  end;
  Keep[0] := True;
  Keep[Far] := True;
  SetLength(Stack, 4 * N + 4);
  Top := 0;
  Stack[Top] := 0; Stack[Top + 1] := Far; Inc(Top, 2);
  Stack[Top] := Far; Stack[Top + 1] := N; Inc(Top, 2);   // N = punkt 0 od konca
  while Top > 0 do
  begin
    Dec(Top, 2);
    A := Stack[Top];
    B := Stack[Top + 1];
    if B - A < 2 then Continue;
    DX := P[B mod N].X - P[A].X;
    DY := P[B mod N].Y - P[A].Y;
    L := Sqrt(DX * DX + DY * DY);
    DMax := -1;
    Far := A;
    for I := A + 1 to B - 1 do
    begin
      if L < 1e-9 then
        D := Sqrt(Sqr(P[I].X - P[A].X) + Sqr(P[I].Y - P[A].Y))
      else
        D := Abs(DX * (P[A].Y - P[I].Y) - DY * (P[A].X - P[I].X)) / L;
      if D > DMax then begin DMax := D; Far := I; end;
    end;
    if DMax > ATol then
    begin
      Keep[Far] := True;
      Stack[Top] := A; Stack[Top + 1] := Far; Inc(Top, 2);
      Stack[Top] := Far; Stack[Top + 1] := B; Inc(Top, 2);
    end;
  end;
  SetLength(Result, N);
  Cnt := 0;
  for I := 0 to N - 1 do
    if Keep[I] then
    begin
      Result[Cnt] := P[I];
      Inc(Cnt);
    end;
  SetLength(Result, Cnt);
end;

procedure SaveBlackWhiteSVG(Bmp: TBitmap; const APath: string; ADpi: Integer);
const
  // px: krawedz SVG najwyzej tyle od wygladzonego obrysu. Pomiar 2026-12-15
  // (tools\tmp\svg_bw\tolerancja.py, FullHD): linoryt 55-70 KB, prog na
  // zdjeciu 0,4-0,6 MB; 0,85 i 1,5 px daja 2-3x wiecej roznych pikseli
  // przy zysku 40-50% rozmiaru - zostaje 0,35.
  cTol = 0.35;
var
  W, H, X, Y, I, J, K, N: Integer;
  Row: PRGBTripleArray;
  M: TArray<Boolean>;
  Raw: TArray<TIntLoop>;
  Seeds: TArray<TPoint>;
  Area: TArray<Int64>;
  Box: TArray<TRect>;
  Outers, FirstHole, NextHole: TArray<Integer>;
  Check: TSVGCheck;
  Copy24: TBitmap;
  FS: TFormatSettings;
  SB: TStringBuilder;
  Txt: TStringList;

  procedure AppendLoop(const L: TIntLoop);
  var
    F, P: TArrayOfFloatPoint;
    Q: Integer;
  begin
    SetLength(F, Length(L));
    for Q := 0 to High(L) do
      F[Q] := FloatPoint(L[Q].X, L[Q].Y);
    P := SimplifyLoop(SmoothLoop(F), cTol);
    if Length(P) < 3 then Exit;
    for Q := 0 to High(P) do
    begin
      if Q = 0 then SB.Append('M') else SB.Append('L');
      SB.Append(FormatFloat('0.##', P[Q].X, FS)).Append(' ')
        .Append(FormatFloat('0.##', P[Q].Y, FS));
    end;
    SB.Append('Z');
  end;

begin
  Check := CheckSVGImage(Bmp);
  if Check <> svgOK then
    raise Exception.Create(SVGCheckMessage(Check));
  if Bmp.PixelFormat <> pf24bit then
  begin
    Copy24 := TBitmap.Create;
    try
      Copy24.Assign(Bmp);
      Copy24.PixelFormat := pf24bit;
      SaveBlackWhiteSVG(Copy24, APath, ADpi);
    finally
      Copy24.Free;
    end;
    Exit;
  end;
  W := Bmp.Width;
  H := Bmp.Height;
  SetLength(M, W * H);
  for Y := 0 to H - 1 do
  begin
    Row := Bmp.ScanLine[Y];
    for X := 0 to W - 1 do
      M[Y * W + X] := IsBlackPixel(Row[X]);
  end;
  if not TraceBlackLoops(M, W, H, Raw, Seeds) then
    raise Exception.Create(SVGCheckMessage(svgTooDetailed));
  M := nil;
  N := Length(Raw);

  // plama (pole < 0) dostaje swoje dziurki: najmniejsza plama, ktora
  // zawiera czarny piksel przy dziurce - jedna <path> na plame, zeby w
  // programie wektorowym dalo sie ja chwycic osobno
  SetLength(Area, N);
  SetLength(Box, N);
  for I := 0 to N - 1 do
  begin
    Area[I] := LoopArea2(Raw[I]);
    Box[I] := Rect(MaxInt, MaxInt, -MaxInt, -MaxInt);
    for J := 0 to High(Raw[I]) do
    begin
      Box[I].Left := Min(Box[I].Left, Raw[I][J].X);
      Box[I].Top := Min(Box[I].Top, Raw[I][J].Y);
      Box[I].Right := Max(Box[I].Right, Raw[I][J].X);
      Box[I].Bottom := Max(Box[I].Bottom, Raw[I][J].Y);
    end;
  end;
  Outers := nil;
  for I := 0 to N - 1 do
    if Area[I] < 0 then
    begin
      SetLength(Outers, Length(Outers) + 1);
      Outers[High(Outers)] := I;
    end;
  // od najmniejszej: pierwsza zawierajaca jest rodzicem
  for I := 1 to High(Outers) do
  begin
    K := Outers[I];
    J := I - 1;
    while (J >= 0) and (Area[Outers[J]] < Area[K]) do
    begin
      Outers[J + 1] := Outers[J];
      Dec(J);
    end;
    Outers[J + 1] := K;
  end;
  SetLength(FirstHole, N);
  SetLength(NextHole, N);
  for I := 0 to N - 1 do
  begin
    FirstHole[I] := -1;
    NextHole[I] := -1;
  end;
  for I := 0 to N - 1 do
    if Area[I] > 0 then
      for J := 0 to High(Outers) do
      begin
        K := Outers[J];
        if (Seeds[I].X >= Box[K].Left) and (Seeds[I].X < Box[K].Right) and
           (Seeds[I].Y >= Box[K].Top) and (Seeds[I].Y < Box[K].Bottom) and
           PixelInLoop(Raw[K], Seeds[I].X, Seeds[I].Y) then
        begin
          NextHole[I] := FirstHole[K];
          FirstHole[K] := I;
          Break;
        end;
      end;

  if ADpi < 1 then ADpi := 96;
  FS := TFormatSettings.Invariant;
  SB := TStringBuilder.Create;
  try
    SB.Append('<?xml version="1.0" encoding="UTF-8"?>'#13#10);
    SB.Append('<svg xmlns="http://www.w3.org/2000/svg" version="1.1" width="')
      .Append(FormatFloat('0.###', W * 25.4 / ADpi, FS)).Append('mm" height="')
      .Append(FormatFloat('0.###', H * 25.4 / ADpi, FS)).Append('mm" viewBox="0 0 ')
      .Append(W).Append(' ').Append(H).Append('">'#13#10);
    SB.Append('<g fill="#000000" fill-rule="evenodd">'#13#10);
    for I := 0 to N - 1 do
      if Area[I] < 0 then
      begin
        SB.Append('<path d="');
        AppendLoop(Raw[I]);
        K := FirstHole[I];
        while K >= 0 do
        begin
          AppendLoop(Raw[K]);
          K := NextHole[K];
        end;
        SB.Append('"/>'#13#10);
      end;
    SB.Append('</g>'#13#10'</svg>'#13#10);
    Txt := TStringList.Create;
    try
      Txt.Text := SB.ToString;
      Txt.WriteBOM := False;
      Txt.SaveToFile(APath, TEncoding.UTF8);
    finally
      Txt.Free;
    end;
  finally
    SB.Free;
  end;
end;

procedure BuildLinocutShapes(Src: TBitmap; Threshold, Simplify, MinArea: Integer;
  out Shapes: TLinocutShapes);
var
  L, W, H, X, Y, Cut, I: Integer;
  S: Double;
  Small: TBitmap;
  Row: PRGBTripleArray;
  G: TBytes;
  M: TArray<Boolean>;
  Raw: TArrayOfArrayOfFloatPoint;
begin
  Shapes.SmallW := 0; Shapes.SmallH := 0; Shapes.Loops := nil; Shapes.Removed := 0;
  if (Src = nil) or (Src.Width = 0) or (Src.Height = 0) then Exit;
  L := LinocutWorkSize(Simplify);
  // zmniejszenie wzgledem calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  S := Min(1.0, L / Max(Src.Width * gEffectRefScale, Src.Height * gEffectRefScaleY));
  W := Max(8, Round(Src.Width * S));
  H := Max(8, Round(Src.Height * S));

  Small := TBitmap.Create;
  try
    Small.PixelFormat := pf24bit;
    Small.SetSize(W, H);
    // HALFTONE bezposrednio (Canvas.StretchDraw przestawia tryb na
    // STRETCH_DELETESCANS - Vcl.Graphics.pas:8459-8461)
    SetStretchBltMode(Small.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Small.Canvas.Handle, 0, 0, nil);
    Winapi.Windows.StretchBlt(Small.Canvas.Handle, 0, 0, W, H,
      Src.Canvas.Handle, 0, 0, Src.Width, Src.Height, SRCCOPY);

    SetLength(G, W * H);
    for Y := 0 to H - 1 do
    begin
      Row := Small.ScanLine[Y];
      for X := 0 to W - 1 do
        G[Y * W + X] := (Row[X].rgbtRed * 299 + Row[X].rgbtGreen * 587 +
          Row[X].rgbtBlue * 114) div 1000;
    end;
    Clahe(G, W, H);
    for Y := 0 to H - 1 do
    begin
      Row := Small.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Row[X].rgbtRed := G[Y * W + X];
        Row[X].rgbtGreen := G[Y * W + X];
        Row[X].rgbtBlue := G[Y * W + X];
      end;
    end;

    // kroki Progu (DoLinocut): rozmycie 3, wyostrzenie 6, prog Threshold*2
    BoxBlur(Small, Small, 3);
    SharpenFixedRadius(Small, 6);
    Cut := Threshold * 2;
    SetLength(M, W * H);
    for Y := 0 to H - 1 do
    begin
      Row := Small.ScanLine[Y];
      for X := 0 to W - 1 do
        M[Y * W + X] := Row[X].rgbtRed > Cut;
    end;
  finally
    Small.Free;
  end;

  MinArea := EnsureRange(MinArea, 0, cLinocutMinAreaMax);
  Shapes.Removed := DropSmall(M, W, H, True, MinArea) +
    DropSmall(M, W, H, False, MinArea);

  Raw := TraceLoops(M, W, H);
  SetLength(Shapes.Loops, Length(Raw));
  for I := 0 to High(Raw) do
    Shapes.Loops[I] := SmoothLoop(Raw[I]);
  Shapes.SmallW := W;
  Shapes.SmallH := H;
end;

procedure RenderLinocutShapes(const Shapes: TLinocutShapes; Dst: TBitmap;
  FullW, FullH, OffX, OffY: Integer);
var
  B32: TBitmap32;
  Pts: TArrayOfArrayOfFloatPoint;
  I, J, X, Y: Integer;
  FX, FY: Double;
  Src: PColor32Row;
  Row: PRGBTripleArray;
  V: Byte;
begin
  if (Dst.Width = 0) or (Dst.Height = 0) then Exit;
  Dst.PixelFormat := pf24bit;
  B32 := TBitmap32.Create;
  try
    B32.SetSize(Dst.Width, Dst.Height);
    B32.Clear(clBlack32);
    if (Shapes.SmallW > 0) and (Length(Shapes.Loops) > 0) then
    begin
      FX := FullW / Shapes.SmallW;
      FY := FullH / Shapes.SmallH;
      SetLength(Pts, Length(Shapes.Loops));
      for I := 0 to High(Shapes.Loops) do
      begin
        SetLength(Pts[I], Length(Shapes.Loops[I]));
        for J := 0 to High(Shapes.Loops[I]) do
          Pts[I][J] := FloatPoint(Shapes.Loops[I][J].X * FX - OffX,
            Shapes.Loops[I][J].Y * FY - OffY);
      end;
      PolyPolygonFS(B32, Pts, clWhite32, pfAlternate);
    end;
    // wygladzona krawedz -> czysta czern/biel (prog w polowie)
    for Y := 0 to Dst.Height - 1 do
    begin
      Src := PColor32Row(B32.ScanLine[Y]);
      Row := Dst.ScanLine[Y];
      for X := 0 to Dst.Width - 1 do
      begin
        if ((Src[X] shr 8) and $FF) > 127 then V := 255 else V := 0;
        Row[X].rgbtRed := V; Row[X].rgbtGreen := V; Row[X].rgbtBlue := V;
      end;
    end;
  finally
    B32.Free;
  end;
end;

procedure DoLinocut2(Bitmap: TBitmap; Threshold, Simplify, MinArea: Integer);
var
  Shapes: TLinocutShapes;
  Band: TBitmap;
  W, H, Y0, BH, Y: Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  BuildLinocutShapes(Bitmap, Threshold, Simplify, MinArea, Shapes);
  Band := TBitmap.Create;
  try
    Band.PixelFormat := pf24bit;
    Y0 := 0;
    while Y0 < H do
    begin
      BH := Min(cBandRows, H - Y0);
      Band.SetSize(W, BH);
      RenderLinocutShapes(Shapes, Band, W, H, 0, Y0);
      for Y := 0 to BH - 1 do
        Move(Band.ScanLine[Y]^, Bitmap.ScanLine[Y0 + Y]^, W * SizeOf(TRGBTriple));
      Inc(Y0, BH);
    end;
  finally
    Band.Free;
  end;
end;

end.
