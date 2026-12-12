unit uDuplicator;

// Symulator wydruku z duplikatora cyfrowego (2026-12, wzorzec: maszyna 600 dpi
// z rastrem 53/106 lpi; ustalenia w ZADANIA.md, prototyp w Pythonie:
// tools/tmp/duplikator/duplikator.py). W menu: Risografia (od 2026-12-07).
// Osobny kod - Sitodruk wielobarwny i Paleta farb (uRiso) bez zmian.
//
// Panel operatora (2026-12-05, po uwagach wlasciciela): program nie rozdziela
// kolorow zdjecia na farby - to praca grafika przed maszyna. Kazde przejscie
// to jeden beben (jedna farba) i jeden oryginal w odcieniach szarosci, tak jak
// skaner widzi kartke na szybie: biezacy obraz albo plik z dysku. Ustawienia
// to tylko przyciski maszyny (instrukcja serii RZ):
//  - matryca: tryb Kreska / Zdjecie / Duo / Olowek (s. 32-33), poziom
//    skanowania 1..5 albo Auto - tylko Kreska (s. 32, 37), raster gruby 53 lpi
//    albo drobny 106 lpi - tylko Zdjecie i Duo (s. 34), oszczedzanie farby -
//    slabsza farba (s. 44), skala odwzorowania 50-200% (s. 101);
//  - druk: farba bebna, gestosc 1..5 (s. 47), polozenie druku pion +-15 mm,
//    poziom +-10 mm (s. 48).
// Wyglad odbitki to model w srodku, bez dodatkowych pokretel:
//  - odcien bez rastra = wlasne ziarno maszyny 600 dpi (karta farb: odcienie
//    posrednie sa ziarniste, nie gladkie);
//  - farby polprzezroczyste: papier mnozony przez kolejne farby;
//  - pelne pola plaskie, rzadkie drobinki brakow farby tylko w pelnych polach,
//    rowne krycie, lekko rozlana krawedz (farba wsiaka w papier);
//  - rozjazd: maly, inny w kazdym egzemplarzu i w roznych miejscach arkusza.
// Wszystkie pola losowe licza sie we wspolrzednych arkusza (calego zdjecia),
// wiec podglad, podglad 100%, wycinek zaznaczenia i pelny obraz sie zgadzaja.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Math, Vcl.Graphics;

const
  cDupMaxPasses = 4;
  cDupDefaultFormatMm = 297.0;   // A4, dluzszy bok
  cDupPosMaxXMm = 10.0;          // polozenie druku w poziomie +-10 mm
  cDupPosMaxYMm = 15.0;          // polozenie druku w pionie +-15 mm
  // skale odwzorowania: typowe przejscia miedzy formatami ISO
  cDupScaleCount = 10;
  cDupScales: array[0..cDupScaleCount - 1] of Integer =
    (50, 70, 81, 86, 94, 100, 115, 122, 141, 200);

  // Karta farb (wartosci kolorow z tabeli tools/tmp/farby_riso_78.tsv;
  // nazwy opisowe w oknie, bez nazw handlowych). TColor = $00BBGGRR.
  cDupInkCount = 20;
  cDupInkColors: array[0..cDupInkCount - 1] of TColor = (
    $00000000,   //  0 czarna              #000000
    $00BF7800,   //  1 niebieska           #0078BF
    $00A45532,   //  2 kobaltowa           #3255A4
    $0088553D,   //  3 granatowa           #3D5588
    $006050F1,   //  4 jasnoczerwona       #F15060
    $005E66FF,   //  5 ciepla czerwien     #FF665E
    $005E51D2,   //  6 ciemnoczerwona      #D2515E
    $00724E91,   //  7 bordowa             #914E72
    $00B048FF,   //  8 fluo rozowa         #FF48B0
    $007774FF,   //  9 fluo pomaranczowa   #FF7477
    $002F6CFF,   // 10 pomaranczowa        #FF6C2F
    $0000E8FF,   // 11 zolta               #FFE800
    $002CD644,   // 12 fluo zielona        #44D62C
    $005CA900,   // 13 zielona             #00A95C
    $00607040,   // 14 ciemnozielona       #407060
    $008A8300,   // 15 morska              #00838A
    $00A75B76,   // 16 fioletowa           #765BA7
    $00525F92,   // 17 brazowa             #925F52
    $008A8988,   // 18 szara               #88898A
    $006E93AC    // 19 zlota               #AC936E
  );

type
  TDupSource = (dsImage, dsFile);
  TDupMode = (dmLine, dmPhoto, dmDuo, dmPencil);
  TDupScreen = (dscNone, dscCoarse, dscFine);

  TDupPass = record
    Ink: TColor;
    Source: TDupSource;
    FileName: string;     // oryginal z dysku (Source = dsFile)
    Mode: TDupMode;
    ScanLevel: Integer;   // 1..5 (3 = srodek), 0 = Auto (tylko Kreska)
    Screen: TDupScreen;   // tylko Zdjecie i Duo
    InkSaving: Boolean;
    ScalePct: Integer;    // 50..200
    Density: Integer;     // 1..5 (3 = srodek)
    PosXMm, PosYMm: Double;   // polozenie druku: + w prawo / w dol
  end;

  TDupSettings = record
    Passes: array of TDupPass;
    Paper: TColor;
    FormatMm: Double;     // dluzszy bok wydruku w mm
    CopyNo: Integer;      // numer egzemplarza = ziarno losowania
  end;

function DupDefaultPass(Ink: TColor): TDupPass;
// Cala bitmapa (albo wycinek zaznaczenia - uEffectScale); oryginal "biezacy
// obraz" = sama bitmapa.
procedure DoDuplicator(Bitmap: TBitmap; const S: TDupSettings);
// Fragment arkusza: Bitmap = obszar arkusza SheetW x SheetH (piksele) od
// (OrgX, OrgY); ImageSrc = biezacy obraz polozony na arkuszu w ImgRect.
// Podglad 100% w oknie.
procedure DoDuplicatorView(Bitmap: TBitmap; const S: TDupSettings;
  SheetW, SheetH: Double; OrgX, OrgY: Integer; ImageSrc: TBitmap;
  const ImgRect: TRectF);
// Oryginal z dysku (24-bit), w pamieci podrecznej - nie zwalniac. nil, gdy
// pliku nie da sie wczytac.
function DupLoadOriginal(const FileName: string): TBitmap;
// Czysci pamiec wczytanych oryginalow - po nadpisaniu plikow (zapis w tej samej
// sekundzie nie zmienia klucza z data pliku).
procedure DupForgetOriginals;

// Krok makra 'DUPLICATOR': 2|papier|format_mm|egzemplarz|liczba_przejsc|
// przejscie_1|...; przejscie = farba;zrodlo;tryb;poziom;raster;oszczedzanie;
// skala;gestosc;poziomo_mm;pionowo_mm;plik (liczby w formacie niezaleznym od
// jezyka, w nazwie pliku %, | i ; zakodowane jako %25, %7C, %3B).
function DupSettingsToStr(const S: TDupSettings): string;
function DupSettingsFromStr(const Str: string; out S: TDupSettings): Boolean;

implementation

uses
  System.Generics.Collections, System.Threading, uPixelEngine, uEffectScale, uImageIO;

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

  // xorshift32 - powtarzalny dla danego ziarna (podglad i pelny obraz)
  TDupRng = record
    S: UInt32;
    procedure Init(Seed: Int64);
    function Next: UInt32;
    function Float: Double;          // 0..1
    function Gauss: Double;          // N(0, 1)
  end;

  // gladki szum na siatce arkusza (interpolacja dwuliniowa z wygladzeniem)
  TDupField = record
    GW, GH: Integer;
    StepPx: Double;
    V: TArray<Single>;
    procedure Init(W, H: Double; AStepPx: Double; var Rng: TDupRng);
    function At(X, Y: Double): Single;
    // At rozlozone na os (raz na kolumne / wiersz) i komorke - ten sam wynik
    procedure Axis(C: Double; GN: Integer; out Ic: Integer; out Fc: Double);
    function AtCell(Ix, Iy: Integer; Fx, Fy: Double): Single; inline;
  end;

const
  cDensityCover: array[1..5] of Single = (0.80, 0.87, 0.93, 0.97, 1.00);
  cDensityGain: array[1..5] of Single = (-0.10, -0.05, 0.0, 0.06, 0.12);
  cLpiCoarse = 53.0;
  cLpiFine = 106.0;
  cMachineDotsPerMm = 600 / 25.4;
  // poziom skanowania: wyzej = ciemniej (wiecej farby)
  cLineThr: array[1..5] of Single = (0.70, 0.60, 0.50, 0.40, 0.30);
  cPencilThr: array[1..5] of Single = (0.40, 0.34, 0.28, 0.22, 0.16);
  cPhotoGamma: array[1..5] of Single = (1.50, 1.22, 1.00, 0.82, 0.67);
  cInkSavingCover = 0.82;

{ TDupRng }

procedure TDupRng.Init(Seed: Int64);
begin
  // bez mnozenia - kompilacja z kontrola przepelnien ($Q+)
  S := UInt32(Seed and $FFFFFFFF) xor UInt32((Seed shr 32) and $FFFFFFFF) xor $9E3779B9;
  if S = 0 then S := 1;
  Next; Next;
end;

function TDupRng.Next: UInt32;
begin
  S := S xor (S shl 13);
  S := S xor (S shr 17);
  S := S xor (S shl 5);
  Result := S;
end;

function TDupRng.Float: Double;
begin
  Result := Next / 4294967296.0;
end;

function TDupRng.Gauss: Double;
var
  U1, U2: Double;
begin
  U1 := Max(Float, 1e-12);
  U2 := Float;
  Result := Sqrt(-2 * Ln(U1)) * Cos(2 * Pi * U2);
end;

{ TDupField }

procedure TDupField.Init(W, H: Double; AStepPx: Double; var Rng: TDupRng);
var
  I: Integer;
begin
  StepPx := Max(AStepPx, 1.0);
  GW := Ceil(W / StepPx) + 2;
  GH := Ceil(H / StepPx) + 2;
  SetLength(V, GW * GH);
  for I := 0 to High(V) do
    V[I] := Rng.Gauss;
end;

function TDupField.At(X, Y: Double): Single;
var
  Gx, Gy, Fx, Fy: Double;
  Ix, Iy: Integer;
begin
  Gx := X / StepPx;
  Gy := Y / StepPx;
  Ix := EnsureRange(Floor(Gx), 0, GW - 2);
  Iy := EnsureRange(Floor(Gy), 0, GH - 2);
  Fx := EnsureRange(Gx - Ix, 0, 1);
  Fy := EnsureRange(Gy - Iy, 0, 1);
  Fx := Fx * Fx * (3 - 2 * Fx);
  Fy := Fy * Fy * (3 - 2 * Fy);
  Result := (V[Iy * GW + Ix] * (1 - Fx) + V[Iy * GW + Ix + 1] * Fx) * (1 - Fy) +
            (V[(Iy + 1) * GW + Ix] * (1 - Fx) + V[(Iy + 1) * GW + Ix + 1] * Fx) * Fy;
end;

procedure TDupField.Axis(C: Double; GN: Integer; out Ic: Integer; out Fc: Double);
var
  G: Double;
begin
  G := C / StepPx;
  Ic := EnsureRange(Floor(G), 0, GN - 2);
  Fc := EnsureRange(G - Ic, 0, 1);
  Fc := Fc * Fc * (3 - 2 * Fc);
end;

function TDupField.AtCell(Ix, Iy: Integer; Fx, Fy: Double): Single;
begin
  Result := (V[Iy * GW + Ix] * (1 - Fx) + V[Iy * GW + Ix + 1] * Fx) * (1 - Fy) +
            (V[(Iy + 1) * GW + Ix] * (1 - Fx) + V[(Iy + 1) * GW + Ix + 1] * Fx) * Fy;
end;

// ---------- szum zalezny od polozenia na arkuszu ----------
// Mieszanie z mnozeniem modulo 2^32 - przepelnienie zamierzone, wiec lokalnie
// bez kontroli przepelnien i zakresu (kompilacja z $Q+ $R+).
{$IFOPT Q+}{$DEFINE DUP_QON}{$ENDIF}
{$IFOPT R+}{$DEFINE DUP_RON}{$ENDIF}
{$Q-}{$R-}
const
  cHashK1: UInt32 = $27D4EB2D;
  cHashK2: UInt32 = $165667B1;
  cHashK3: UInt32 = $85EBCA6B;
  cHashK4: UInt32 = $C2B2AE35;
  cHashSeed: UInt32 = $9E3779B9;

function DupHash(X, Y: Integer; Seed: UInt32): UInt32;
var
  H: UInt32;
begin
  H := (UInt32(X) * cHashK1) xor (UInt32(Y) * cHashK2) xor Seed;
  H := H xor (H shr 16);
  H := H * cHashK3;
  H := H xor (H shr 13);
  H := H * cHashK4;
  H := H xor (H shr 16);
  Result := H;
end;

function DupSeed(CopyNo, Pass, Salt: Integer): UInt32;
begin
  Result := DupHash(CopyNo, Pass * 7919 + Salt, cHashSeed);
end;
{$IFDEF DUP_QON}{$Q+}{$ENDIF}
{$IFDEF DUP_RON}{$R+}{$ENDIF}

function DupNoise(X, Y: Integer; Seed: UInt32): Double; inline;
begin
  Result := DupHash(X, Y, Seed) / 4294967296.0;
end;

// Progi rastra 45 stopni dla probek 1/SubN piksela w okresie P = 2*ScrM*SubN
// probek. Kropka rosnie od srodka komorki jak dotad, ale kazda probka ma
// wlasny prog wedlug kolejnosci odleglosci od srodka: krycie rowne tonowi.
// Wczesniej prog = odleglosc: tylko ~27 roznych progow (pasy w przejsciach)
// i skok krycia, gdy kropki sie stykaja (ton 50% dawal 78% krycia).
// Rowne odleglosci rozstrzyga staly szum. ScrM * SubN <= 128 (indeks 16 bit).
function DupScreenThresholds(ScrM, SubN: Integer): TArray<Single>;
var
  P, N, Sx, Sy, I: Integer;
  Fu, Fv: Double;
  Keys: TArray<Int64>;
begin
  P := 2 * ScrM * SubN;
  N := P * P;
  SetLength(Keys, N);
  for Sy := 0 to P - 1 do
    for Sx := 0 to P - 1 do
    begin
      Fu := ((Sx + 0.5) + (Sy + 0.5)) / SubN / (2 * ScrM);
      Fv := ((Sy + 0.5) - (Sx + 0.5)) / SubN / (2 * ScrM);
      Fu := Fu - Floor(Fu);
      Fv := Fv - Floor(Fv);
      I := Sy * P + Sx;
      Keys[I] := (Int64(Round((Sqr(Fu - 0.5) + Sqr(Fv - 0.5)) * 2 * 1E7)) shl 32) or
        (Int64(DupHash(Sx, Sy, $5EED) and $FFFF) shl 16) or Int64(I);
    end;
  TArray.Sort<Int64>(Keys);
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[Keys[I] and $FFFF] := (I + 0.5) / N;
end;

function DupDefaultPass(Ink: TColor): TDupPass;
begin
  Result.Ink := Ink;
  Result.Source := dsImage;
  Result.FileName := '';
  Result.Mode := dmPhoto;
  Result.ScanLevel := 3;
  Result.Screen := dscNone;
  Result.InkSaving := False;
  Result.ScalePct := 100;
  Result.Density := 3;
  Result.PosXMm := 0;
  Result.PosYMm := 0;
end;

// ---------- zapis ustawien (makro) ----------

function EscapeName(const S: string): string;
begin
  Result := StringReplace(S, '%', '%25', [rfReplaceAll]);
  Result := StringReplace(Result, '|', '%7C', [rfReplaceAll]);
  Result := StringReplace(Result, ';', '%3B', [rfReplaceAll]);
end;

function UnescapeName(const S: string): string;
begin
  Result := StringReplace(S, '%7C', '|', [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '%3B', ';', [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '%25', '%', [rfReplaceAll]);
end;

function DupSettingsToStr(const S: TDupSettings): string;
var
  I: Integer;
  F: TFormatSettings;
begin
  F := TFormatSettings.Invariant;
  Result := Format('2|%d|%s|%d|%d',
    [Integer(S.Paper), FloatToStr(S.FormatMm, F), S.CopyNo, Length(S.Passes)]);
  for I := 0 to High(S.Passes) do
    with S.Passes[I] do
      Result := Result + Format('|%d;%d;%d;%d;%d;%d;%d;%d;%s;%s;%s',
        [Integer(Ink), Ord(Source), Ord(Mode), ScanLevel, Ord(Screen),
         Ord(InkSaving), ScalePct, Density, FloatToStr(PosXMm, F),
         FloatToStr(PosYMm, F), EscapeName(FileName)]);
end;

function DupSettingsFromStr(const Str: string; out S: TDupSettings): Boolean;
var
  P, Q: TArray<string>;
  I, N: Integer;
  F: TFormatSettings;
begin
  Result := False;
  F := TFormatSettings.Invariant;
  P := Str.Split(['|']);
  if (Length(P) < 5) or (P[0] <> '2') then Exit;
  N := StrToIntDef(P[4], 0);
  if (N < 1) or (N > cDupMaxPasses) or (Length(P) < 5 + N) then Exit;
  S.Paper := TColor(StrToIntDef(P[1], Integer(clWhite)));
  S.FormatMm := StrToFloatDef(P[2], cDupDefaultFormatMm, F);
  S.CopyNo := Max(1, StrToIntDef(P[3], 1));
  SetLength(S.Passes, N);
  for I := 0 to N - 1 do
  begin
    Q := P[5 + I].Split([';']);
    if Length(Q) < 11 then Exit;
    S.Passes[I].Ink := TColor(StrToIntDef(Q[0], 0));
    S.Passes[I].Source := TDupSource(EnsureRange(StrToIntDef(Q[1], 0),
      Ord(Low(TDupSource)), Ord(High(TDupSource))));
    S.Passes[I].Mode := TDupMode(EnsureRange(StrToIntDef(Q[2], 1),
      Ord(Low(TDupMode)), Ord(High(TDupMode))));
    S.Passes[I].ScanLevel := EnsureRange(StrToIntDef(Q[3], 3), 0, 5);
    S.Passes[I].Screen := TDupScreen(EnsureRange(StrToIntDef(Q[4], 0),
      Ord(Low(TDupScreen)), Ord(High(TDupScreen))));
    S.Passes[I].InkSaving := Q[5] = '1';
    S.Passes[I].ScalePct := EnsureRange(StrToIntDef(Q[6], 100), 50, 200);
    S.Passes[I].Density := EnsureRange(StrToIntDef(Q[7], 3), 1, 5);
    S.Passes[I].PosXMm := EnsureRange(StrToFloatDef(Q[8], 0, F), -cDupPosMaxXMm, cDupPosMaxXMm);
    S.Passes[I].PosYMm := EnsureRange(StrToFloatDef(Q[9], 0, F), -cDupPosMaxYMm, cDupPosMaxYMm);
    S.Passes[I].FileName := UnescapeName(Q[10]);
  end;
  Result := True;
end;

// ---------- oryginaly z dysku ----------

var
  gOriginals: TObjectDictionary<string, TBitmap> = nil;

function DupLoadOriginal(const FileName: string): TBitmap;
var
  Key: string;
  DT: TDateTime;
begin
  Result := nil;
  if (FileName = '') or not FileAge(FileName, DT) then Exit;
  // data zapisu w kluczu: plik poprawiony w Fotografiscie wczyta sie od nowa
  Key := AnsiUpperCase(FileName) + '|' + FloatToStr(DT);
  if gOriginals = nil then
    gOriginals := TObjectDictionary<string, TBitmap>.Create([doOwnsValues]);
  if gOriginals.TryGetValue(Key, Result) then Exit;
  try
    Result := LoadImageFile(FileName, False);
  except
    Result := nil;
  end;
  if Result = nil then Exit;
  Result.PixelFormat := pf24bit;
  if gOriginals.Count >= 8 then gOriginals.Clear;
  gOriginals.Add(Key, Result);
end;

procedure DupForgetOriginals;
begin
  if gOriginals <> nil then gOriginals.Clear;
end;

// ---------- pomocnicze ----------

procedure BoxBlur(var A: TArray<Single>; W, H, R: Integer);
var
  Tmp: TArray<Single>;
  X, Y, I: Integer;
  Sum: Double;
  N: Integer;
begin
  if R < 1 then Exit;
  SetLength(Tmp, W * H);
  for Y := 0 to H - 1 do
  begin
    Sum := 0; N := 0;
    for I := 0 to Min(R, W - 1) do begin Sum := Sum + A[Y * W + I]; Inc(N); end;
    for X := 0 to W - 1 do
    begin
      Tmp[Y * W + X] := Sum / N;
      if X + R + 1 < W then begin Sum := Sum + A[Y * W + X + R + 1]; Inc(N); end;
      if X - R >= 0 then begin Sum := Sum - A[Y * W + X - R]; Dec(N); end;
    end;
  end;
  for X := 0 to W - 1 do
  begin
    Sum := 0; N := 0;
    for I := 0 to Min(R, H - 1) do begin Sum := Sum + Tmp[I * W + X]; Inc(N); end;
    for Y := 0 to H - 1 do
    begin
      A[Y * W + X] := Sum / N;
      if Y + R + 1 < H then begin Sum := Sum + Tmp[(Y + R + 1) * W + X]; Inc(N); end;
      if Y - R >= 0 then begin Sum := Sum - Tmp[(Y - R) * W + X]; Dec(N); end;
    end;
  end;
end;

// Prog Otsu - poziom skanowania Auto (Kreska): oddziela tlo kartki od rysunku.
function OtsuThreshold(const O: TArray<Single>): Double;
var
  Hist: array[0..255] of Integer;
  I, T, Total: Integer;
  Sum, SumB, WB, WF, MB, MF, Between, Best: Double;
begin
  FillChar(Hist, SizeOf(Hist), 0);
  for I := 0 to High(O) do
    Inc(Hist[EnsureRange(Trunc(O[I] * 255), 0, 255)]);
  Total := Length(O);
  Result := 0.5;
  if Total = 0 then Exit;
  Sum := 0;
  for I := 0 to 255 do Sum := Sum + I * Hist[I];
  SumB := 0; WB := 0; Best := 0;
  for T := 0 to 255 do
  begin
    WB := WB + Hist[T];
    if WB = 0 then Continue;
    WF := Total - WB;
    if WF = 0 then Break;
    SumB := SumB + T * Hist[T];
    MB := SumB / WB;
    MF := (Sum - SumB) / WF;
    Between := WB * WF * Sqr(MB - MF);
    if Between > Best then
    begin
      Best := Between;
      Result := (T + 0.5) / 255;
    end;
  end;
end;

// Oryginal przejscia jako "ilosc czerni" 0..1 w pikselach Bitmap (W x H),
// tak jak skaner widzi kartke: odcienie szarosci, poza kartka bialo.
// Oryginal lezy na arkuszu w prostokacie (biezacy obraz: ImgRect; plik:
// dopasowany do arkusza z zachowaniem proporcji), skala wzgledem srodka.
procedure BuildOriginal(var O: TArray<Single>; W, H: Integer; const P: TDupPass;
  SheetW, SheetH: Double; OrgX, OrgY: Integer; ImageSrc: TBitmap;
  const ImgRect: TRectF);
var
  Src, Tmp: TBitmap;
  R: TRectF;
  Sc, Fw, Fh, Cx, Cy, SX0, SY0, SX1, SY1: Double;
  DL, DT, DR, DB, CL, CT, CR, CB, X, Y: Integer;
  Line: PRGBTripleArray;
begin
  SetLength(O, W * H);
  if W * H > 0 then
    FillChar(O[0], Length(O) * SizeOf(Single), 0);
  if P.Source = dsFile then
  begin
    Src := DupLoadOriginal(P.FileName);
    if (Src = nil) or (Src.Width = 0) or (Src.Height = 0) then Exit;
    Sc := Min(SheetW / Src.Width, SheetH / Src.Height);
    Fw := Src.Width * Sc;
    Fh := Src.Height * Sc;
    R := TRectF.Create((SheetW - Fw) / 2, (SheetH - Fh) / 2,
      (SheetW + Fw) / 2, (SheetH + Fh) / 2);
  end
  else
  begin
    Src := ImageSrc;
    R := ImgRect;
    if (Src = nil) or (Src.Width = 0) or (Src.Height = 0) then Exit;
  end;

  // skala odwzorowania wzgledem srodka arkusza, potem do pikseli Bitmap
  Sc := EnsureRange(P.ScalePct, 50, 200) / 100;
  Cx := SheetW / 2;
  Cy := SheetH / 2;
  R := TRectF.Create(Cx + (R.Left - Cx) * Sc - OrgX, Cy + (R.Top - Cy) * Sc - OrgY,
    Cx + (R.Right - Cx) * Sc - OrgX, Cy + (R.Bottom - Cy) * Sc - OrgY);
  DL := Round(R.Left); DT := Round(R.Top);
  DR := Round(R.Right); DB := Round(R.Bottom);
  if (DR <= DL) or (DB <= DT) or (DR <= 0) or (DB <= 0) or (DL >= W) or (DT >= H) then
    Exit;

  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(W, H);
    Tmp.Canvas.Brush.Color := clWhite;
    Tmp.Canvas.FillRect(Rect(0, 0, W, H));
    if (DR - DL = Src.Width) and (DB - DT = Src.Height) then
      // bez zmiany wielkosci (biezacy obraz 100%, podglad 100%)
      BitBlt(Tmp.Canvas.Handle, DL, DT, Src.Width, Src.Height,
        Src.Canvas.Handle, 0, 0, SRCCOPY)
    else
    begin
      // tylko widoczna czesc: przy podgladzie 100% nie skaluje calego pliku
      CL := Max(0, DL); CT := Max(0, DT);
      CR := Min(W, DR); CB := Min(H, DB);
      SX0 := (CL - R.Left) / R.Width * Src.Width;
      SY0 := (CT - R.Top) / R.Height * Src.Height;
      SX1 := (CR - R.Left) / R.Width * Src.Width;
      SY1 := (CB - R.Top) / R.Height * Src.Height;
      // zaokraglenie nie moze wyjsc poza obraz zrodlowy: kolumna spoza niego
      // dawala czarna kreske przez cala wysokosc (zrzut wlasciciela 2026-12-05)
      SX0 := EnsureRange(SX0, 0, Src.Width - 1);
      SY0 := EnsureRange(SY0, 0, Src.Height - 1);
      SX1 := EnsureRange(SX1, SX0 + 1, Src.Width);
      SY1 := EnsureRange(SY1, SY0 + 1, Src.Height);
      SetStretchBltMode(Tmp.Canvas.Handle, HALFTONE);
      SetBrushOrgEx(Tmp.Canvas.Handle, 0, 0, nil);
      StretchBlt(Tmp.Canvas.Handle, CL, CT, CR - CL, CB - CT, Src.Canvas.Handle,
        Trunc(SX0), Trunc(SY0), Max(1, Min(Src.Width - Trunc(SX0), Round(SX1 - SX0))),
        Max(1, Min(Src.Height - Trunc(SY0), Round(SY1 - SY0))),
        SRCCOPY);
    end;
    for Y := 0 to H - 1 do
    begin
      Line := Tmp.ScanLine[Y];
      for X := 0 to W - 1 do
        O[Y * W + X] := 1 - (0.299 * Line[X].R + 0.587 * Line[X].G +
          0.114 * Line[X].B) / 255;
    end;
  finally
    Tmp.Free;
  end;
end;

// Drobinki brakow farby: rzadkie, ok. 0,25 na mm^2, srednica ~0,1-0,3 mm.
// Losowane we wspolrzednych arkusza, rysowane tylko w obszarze Bitmap.
procedure PaintVoids(var Void: TArray<Single>; W, H: Integer; SheetW, SheetH,
  PxPerMm: Double; OrgX, OrgY: Integer; var Rng: TDupRng);
var
  N, I, X, Y, X0, X1, Y0, Y1: Integer;
  Cx, Cy, Rpx, D, V: Double;
begin
  N := Round(0.25 * (SheetW / PxPerMm) * (SheetH / PxPerMm));
  for I := 1 to N do
  begin
    Cx := Rng.Float * SheetW - OrgX;
    Cy := Rng.Float * SheetH - OrgY;
    Rpx := (0.05 + 0.10 * Rng.Float) * PxPerMm;
    if (Cx < -Rpx - 1) or (Cy < -Rpx - 1) or (Cx > W + Rpx + 1) or (Cy > H + Rpx + 1) then
      Continue;
    if Rpx < 0.5 then
    begin
      // drobinka mniejsza od piksela: ubytek proporcjonalny do pola
      X := Trunc(Cx); Y := Trunc(Cy);
      if (X >= 0) and (Y >= 0) and (X < W) and (Y < H) then
        Void[Y * W + X] := Min(1.0, Void[Y * W + X] + Pi * Rpx * Rpx);
      Continue;
    end;
    X0 := Max(0, Floor(Cx - Rpx - 1)); X1 := Min(W - 1, Ceil(Cx + Rpx + 1));
    Y0 := Max(0, Floor(Cy - Rpx - 1)); Y1 := Min(H - 1, Ceil(Cy + Rpx + 1));
    for Y := Y0 to Y1 do
      for X := X0 to X1 do
      begin
        D := Sqrt(Sqr(X + 0.5 - Cx) + Sqr(Y + 0.5 - Cy));
        V := EnsureRange(Rpx + 0.5 - D, 0, 1);
        if V > Void[Y * W + X] then Void[Y * W + X] := V;
      end;
  end;
end;

// Dane jednego przebiegu dla procedur wierszowych. Wiersze licza sie
// rownolegle (TParallel.For): kazdy piksel zalezy tylko od wlasnego polozenia
// na arkuszu i tablic przygotowanych przed petla, wiec wynik jest ten sam co
// w jednym watku. Losowanie (Rng) zostaje poza petlami rownoleglymi.
type
  PDupCtx = ^TDupCtx;
  TDupCtx = record
    W, H, OrgX, OrgY, Lvl, SubN, ScrP: Integer;
    Mode: TDupMode;
    Thr, Gain, Period, NGrain, Cover, Gx, Gy, Lok, MaxSx, MaxSy, Tr, Tg, Tb: Double;
    SeedN, SeedN2: UInt32;
    Orig, Mean, Cov, Void, OutR, OutG, OutB, ScrThr: TArray<Single>;
    ColIx: TArray<Integer>;
    ColFx: TArray<Double>;
    ShiftX, ShiftY: TDupField;
    Lines: TArray<PRGBTripleArray>;
  end;

// 2. matryca: tryb, poziom skanowania, raster - jeden wiersz
procedure DupMatrixRow(C: PDupCtx; Y: Integer);
var
  X, I, SubX, SubY, HitN, ScrX0, ScrY0, ScrRow, ScrCol: Integer;
  V, Hn, Hn2, Tone, E, ScrJit, ScrLhs: Double;
begin
  for X := 0 to C.W - 1 do
  begin
    I := Y * C.W + X;
    V := C.Orig[I];
    Hn := DupNoise(X + C.OrgX, Y + C.OrgY, C.SeedN);
    if C.Mode in [dmLine, dmPencil] then
    begin
      if V + (Hn - 0.5) * 0.06 > C.Thr then V := 1 else V := 0;
    end
    else
    begin
      Tone := Power(EnsureRange(V, 0, 1), cPhotoGamma[C.Lvl]);
      if C.Mode = dmDuo then
      begin
        // Duo: ostre krawedzie (tekst, kreska) jak w Kresce, reszta jak zdjecie
        E := EnsureRange((Abs(V - C.Mean[I]) - 0.12) / 0.12, 0, 1);
        if E > 0 then Tone := Tone * (1 - E) + Ord(V > 0.5) * E;
      end;
      Tone := EnsureRange(Tone + C.Gain * Sin(Pi * Tone), 0, 1);
      if C.Period > 0 then
      begin
        // SubN x SubN probek na piksel, raster od rogu arkusza; drzenie
        // tonu tylko w szarosciach - czysta biel bez farby, pelna plama
        // bez mikrodziurek (przedtem ok. 0,5% krycia na bieli)
        if (Tone <= 0) or (Tone >= 1) then ScrJit := 0 else ScrJit := (Hn - 0.5) * 0.04;
        ScrLhs := Tone + ScrJit;
        ScrX0 := (C.SubN * (X + C.OrgX)) mod C.ScrP;
        if ScrX0 < 0 then ScrX0 := ScrX0 + C.ScrP;
        ScrY0 := (C.SubN * (Y + C.OrgY)) mod C.ScrP;
        if ScrY0 < 0 then ScrY0 := ScrY0 + C.ScrP;
        // indeks progu bez dzielenia w petli probek (4 x mod/div na probke
        // kosztowaly najwiecej): ScrX0, ScrY0 < ScrP i SubN <= ScrP / 2,
        // wiec zawiniecie to jedno odejmowanie; wynik bez zmian
        HitN := 0;
        for SubY := 0 to C.SubN - 1 do
        begin
          ScrRow := ScrY0 + SubY;
          if ScrRow >= C.ScrP then Dec(ScrRow, C.ScrP);
          ScrRow := ScrRow * C.ScrP;
          for SubX := 0 to C.SubN - 1 do
          begin
            ScrCol := ScrX0 + SubX;
            if ScrCol >= C.ScrP then Dec(ScrCol, C.ScrP);
            if ScrLhs >= C.ScrThr[ScrRow + ScrCol] then Inc(HitN);
          end;
        end;
        V := HitN / (C.SubN * C.SubN);
      end
      else if C.NGrain <= 1.5 then
      begin
        // piksel nie wiekszy od kropki maszyny: kropka jest albo jej nie ma
        if Hn < Tone then V := 1 else V := 0;
      end
      else
      begin
        // srednia z NGrain kropek maszyny: ziarno odcieni posrednich
        Hn2 := DupNoise(X + C.OrgX, Y + C.OrgY, C.SeedN2);
        V := EnsureRange(Tone + Sqrt(Tone * (1 - Tone) / C.NGrain) *
          (Hn + Hn2 - 1) * Sqrt(6.0), 0, 1);
      end;
    end;
    C.Cov[I] := V;
  end;
end;

// 4. gestosc i drobinki brakow farby - jeden wiersz
procedure DupCoverRow(C: PDupCtx; Y: Integer);
var
  X, I: Integer;
begin
  for X := 0 to C.W - 1 do
  begin
    I := Y * C.W + X;
    C.Cov[I] := C.Cov[I] * EnsureRange(C.Cover, 0, 1) *
      (1 - C.Void[I] * EnsureRange((C.Cov[I] - 0.5) / 0.4, 0, 1));
  end;
end;

// 5. nalozenie farby na papier - jeden wiersz
procedure DupInkRow(C: PDupCtx; Y: Integer);
var
  X, I, X0i, Y0i, X1i, Y1i, RowIy: Integer;
  RowFy, Sx, Sy, Fx, Fy, V: Double;
begin
  C.ShiftX.Axis(Y + C.OrgY, C.ShiftX.GH, RowIy, RowFy);
  for X := 0 to C.W - 1 do
  begin
    Sx := X - C.Gx - C.Lok * C.ShiftX.AtCell(C.ColIx[X], RowIy, C.ColFx[X], RowFy);
    Sy := Y - C.Gy - C.Lok * C.ShiftY.AtCell(C.ColIx[X], RowIy, C.ColFx[X], RowFy);
    V := 0;
    if (Sx >= -C.OrgX) and (Sy >= -C.OrgY) and (Sx <= C.MaxSx) and (Sy <= C.MaxSy) then
    begin
      Sx := EnsureRange(Sx, 0, C.W - 1);
      Sy := EnsureRange(Sy, 0, C.H - 1);
      X0i := Floor(Sx); Y0i := Floor(Sy);
      X1i := Min(X0i + 1, C.W - 1); Y1i := Min(Y0i + 1, C.H - 1);
      Fx := Sx - X0i; Fy := Sy - Y0i;
      V := (C.Cov[Y0i * C.W + X0i] * (1 - Fx) + C.Cov[Y0i * C.W + X1i] * Fx) * (1 - Fy) +
           (C.Cov[Y1i * C.W + X0i] * (1 - Fx) + C.Cov[Y1i * C.W + X1i] * Fx) * Fy;
    end;
    I := Y * C.W + X;
    C.OutR[I] := C.OutR[I] * (1 - V * (1 - C.Tr));
    C.OutG[I] := C.OutG[I] * (1 - V * (1 - C.Tg));
    C.OutB[I] := C.OutB[I] * (1 - V * (1 - C.Tb));
  end;
end;

// wynik do bitmapy - jeden wiersz (wskazniki wierszy pobrane wczesniej,
// ScanLine nie jest wolany z watkow)
procedure DupOutRow(C: PDupCtx; Y: Integer);
var
  X, I: Integer;
begin
  for X := 0 to C.W - 1 do
  begin
    I := Y * C.W + X;
    C.Lines[Y][X].R := Round(EnsureRange(C.OutR[I], 0, 1) * 255);
    C.Lines[Y][X].G := Round(EnsureRange(C.OutG[I], 0, 1) * 255);
    C.Lines[Y][X].B := Round(EnsureRange(C.OutB[I], 0, 1) * 255);
  end;
end;

// ---------- glowna procedura ----------

procedure DupRender(Bitmap: TBitmap; const S: TDupSettings; SheetW, SheetH: Double;
  OrgX, OrgY: Integer; ImageSrc: TBitmap; const ImgRect: TRectF);
var
  W, H, X, Y, I, P, Spread, ScrM: Integer;
  PxPerMm, Cover: Double;
  Pass: TDupPass;
  Rng: TDupRng;
  Ctx: TDupCtx;
  CtxP: PDupCtx;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Length(S.Passes) = 0) then Exit;
  SheetW := Max(SheetW, W);
  SheetH := Max(SheetH, H);
  PxPerMm := Max(SheetW, SheetH) / IfThen(S.FormatMm > 0, S.FormatMm, cDupDefaultFormatMm);
  CtxP := @Ctx;
  Ctx.W := W;
  Ctx.H := H;
  Ctx.OrgX := OrgX;
  Ctx.OrgY := OrgY;
  // ile kropek maszyny 600 dpi przypada na piksel (ziarno odcieni bez rastra)
  Ctx.NGrain := Sqr(cMachineDotsPerMm / PxPerMm);

  SetLength(Ctx.OutR, W * H); SetLength(Ctx.OutG, W * H); SetLength(Ctx.OutB, W * H);
  for I := 0 to W * H - 1 do
  begin
    Ctx.OutR[I] := GetRValue(S.Paper) / 255;
    Ctx.OutG[I] := GetGValue(S.Paper) / 255;
    Ctx.OutB[I] := GetBValue(S.Paper) / 255;
  end;
  SetLength(Ctx.Cov, W * H);
  SetLength(Ctx.Void, W * H);
  Ctx.MaxSx := SheetW - 1 - OrgX;
  Ctx.MaxSy := SheetH - 1 - OrgY;

  for P := 0 to Min(High(S.Passes), cDupMaxPasses - 1) do
  begin
    Pass := S.Passes[P];
    Pass.Density := EnsureRange(Pass.Density, 1, 5);
    Ctx.Mode := Pass.Mode;
    Ctx.Lvl := EnsureRange(Pass.ScanLevel, 0, 5);
    if (Ctx.Lvl = 0) and (Pass.Mode <> dmLine) then Ctx.Lvl := 3;   // Auto tylko w Kresce
    // pola losowe w pikselach arkusza - te same w podgladzie i w pelnym obrazie
    Rng.Init(Int64(S.CopyNo) * 7919 + P * 104729 + 1);
    Ctx.Gx := (EnsureRange(Pass.PosXMm, -cDupPosMaxXMm, cDupPosMaxXMm) +
      (Rng.Float - 0.5) * 0.4) * PxPerMm;
    Ctx.Gy := (EnsureRange(Pass.PosYMm, -cDupPosMaxYMm, cDupPosMaxYMm) +
      (Rng.Float - 0.5) * 0.4) * PxPerMm;
    Ctx.ShiftX.Init(SheetW, SheetH, 80 * PxPerMm, Rng);
    Ctx.ShiftY.Init(SheetW, SheetH, 80 * PxPerMm, Rng);
    Ctx.Lok := 0.15 * PxPerMm;
    Ctx.SeedN := DupSeed(S.CopyNo, P, 11);
    Ctx.SeedN2 := DupSeed(S.CopyNo, P, 23);

    // 1. oryginal na szybie
    BuildOriginal(Ctx.Orig, W, H, Pass, SheetW, SheetH, OrgX, OrgY, ImageSrc, ImgRect);
    if Pass.Mode = dmDuo then
    begin
      Ctx.Mean := Copy(Ctx.Orig);
      BoxBlur(Ctx.Mean, W, H, Max(1, Round(0.6 * PxPerMm)));
    end;
    Ctx.Thr := 0.5;
    if Pass.Mode = dmLine then
    begin
      if Ctx.Lvl = 0 then Ctx.Thr := OtsuThreshold(Ctx.Orig)
      else Ctx.Thr := cLineThr[Ctx.Lvl];
    end
    else if Pass.Mode = dmPencil then
      Ctx.Thr := cPencilThr[Ctx.Lvl];

    // 2. matryca: tryb, poziom skanowania, raster
    Ctx.Gain := cDensityGain[Pass.Density];
    Ctx.Period := 0;
    Ctx.SubN := 2;
    Ctx.ScrP := 1;
    if (Pass.Mode in [dmPhoto, dmDuo]) and (Pass.Screen <> dscNone) then
    begin
      if Pass.Screen = dscCoarse then Ctx.Period := 25.4 / cLpiCoarse * PxPerMm
      else Ctx.Period := 25.4 / cLpiFine * PxPerMm;
      // raster liczony w rozdzielczosci maszyny (600 dpi), potem usredniany
      // do piksela: przy malym obrazie drobny raster daje gladki odcien,
      // a nie szum; przy obrazie >= 600 dpi zostaje siatka 2x2 jak dotad
      Ctx.SubN := EnsureRange(Ceil(cMachineDotsPerMm / PxPerMm), 2, 8);
      // raster 45 stopni o rozstawie dopasowanym do calych pikseli (kropki co
      // ScrM px w poziomie i pionie): okres w dowolnym ulamku piksela dudnil
      // z siatka pikseli i dawal romby (zrzut wlasciciela 2026-12-06)
      ScrM := EnsureRange(Round(Ctx.Period / Sqrt(2)), 1, 128 div Ctx.SubN);
      // progi wedlug kolejnosci: przejscia bez pasow (zrzut 2026-12-06)
      Ctx.ScrThr := DupScreenThresholds(ScrM, Ctx.SubN);
      Ctx.ScrP := 2 * ScrM * Ctx.SubN;
    end;
    TParallel.For(0, H - 1, procedure(AY: Integer) begin DupMatrixRow(CtxP, AY); end);

    // 3. farba lekko wsiaka w papier: krawedz rozlana o ~0,05 mm
    Spread := Round(0.05 * PxPerMm);
    if Spread >= 1 then BoxBlur(Ctx.Cov, W, H, Spread);

    // 4. gestosc i drobinki brakow farby (widac je tylko w pelnych polach);
    //    krycie rowne - plamy nierownego krycia (25 mm) usuniete 2026-12-06,
    //    na gladkich przejsciach dawaly "pecherze"
    FillChar(Ctx.Void[0], Length(Ctx.Void) * SizeOf(Single), 0);
    PaintVoids(Ctx.Void, W, H, SheetW, SheetH, PxPerMm, OrgX, OrgY, Rng);
    Cover := cDensityCover[Pass.Density];
    if Pass.InkSaving then Cover := Cover * cInkSavingCover;
    Ctx.Cover := Cover;
    TParallel.For(0, H - 1, procedure(AY: Integer) begin DupCoverRow(CtxP, AY); end);

    // 5. nalozenie farby na papier (mnozenie: farba polprzezroczysta), z
    //    polozeniem druku i rozjazdem; poza arkuszem brak farby, na brzegu
    //    fragmentu (wycinek, podglad 100%) - piksel brzegowy
    Ctx.Tr := GetRValue(Pass.Ink) / 255;
    Ctx.Tg := GetGValue(Pass.Ink) / 255;
    Ctx.Tb := GetBValue(Pass.Ink) / 255;
    // pole rozjazdu: czesc zalezna od kolumny raz na przebieg, od wiersza raz
    // na wiersz (ShiftX i ShiftY maja te sama siatke); wynik jak z At
    SetLength(Ctx.ColIx, W);
    SetLength(Ctx.ColFx, W);
    for X := 0 to W - 1 do
      Ctx.ShiftX.Axis(X + OrgX, Ctx.ShiftX.GW, Ctx.ColIx[X], Ctx.ColFx[X]);
    TParallel.For(0, H - 1, procedure(AY: Integer) begin DupInkRow(CtxP, AY); end);
  end;

  Bitmap.PixelFormat := pf24bit;
  SetLength(Ctx.Lines, H);
  for Y := 0 to H - 1 do
    Ctx.Lines[Y] := Bitmap.ScanLine[Y];
  TParallel.For(0, H - 1, procedure(AY: Integer) begin DupOutRow(CtxP, AY); end);
end;

procedure DoDuplicator(Bitmap: TBitmap; const S: TDupSettings);
var
  OX, OY: Integer;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  // arkusz = cale zdjecie; Bitmap = cale zdjecie albo wycinek zaznaczenia
  OX := EffectOrgX(Bitmap.Width);
  OY := EffectOrgY(Bitmap.Height);
  DupRender(Bitmap, S, Bitmap.Width * gEffectRefScale, Bitmap.Height * gEffectRefScaleY,
    OX, OY, Bitmap, TRectF.Create(OX, OY, OX + Bitmap.Width, OY + Bitmap.Height));
end;

procedure DoDuplicatorView(Bitmap: TBitmap; const S: TDupSettings;
  SheetW, SheetH: Double; OrgX, OrgY: Integer; ImageSrc: TBitmap;
  const ImgRect: TRectF);
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  DupRender(Bitmap, S, SheetW, SheetH, OrgX, OrgY, ImageSrc, ImgRect);
end;

initialization

finalization
  FreeAndNil(gOriginals);

end.
