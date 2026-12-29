unit uRetro;

interface

uses
  System.SysUtils, System.Classes,
  Vcl.Graphics;

// Obrazy komputerów retro, których Windows nie zna: ZX Spectrum (.scr),
// C64 Koala (.koa), Atari ST DEGAS (.pi1-.pi3, skompresowane .pc1-.pc3)
// i NEOchrome (.neo) oraz MacPaint
// z Macintosha (.pntg, .mac, .pnt).
// Tylko odczyt, bez skalowania: rozdzielczość ekranu źródłowego.
function LoadRetroImage(const APath: string): TBitmap;

// MacPaint po zawartości, bez patrzenia na rozszerzenie (pliki z płyt
// Macintosha zwykle go nie mają). Tylko pliki kompletne.
function IsMacPaintFile(const APath: string): Boolean;

// .pntg, .mac albo .pnt; AExt małymi literami.
function IsMacPaintExt(const AExt: string): Boolean;

// .pi1-.pi3 albo .pc1-.pc3; AExt małymi literami.
function IsDegasExt(const AExt: string): Boolean;

implementation

uses
  System.Math, uI18n;

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  TPalette16 = array[0..15] of Byte;

const
  // ZX Spectrum: 8 kolorów normalnych i 8 jasnych (bit BRIGHT atrybutu).
  ZX_R: TPalette16 = ($00, $00, $D7, $D7, $00, $00, $D7, $D7,
    $00, $00, $FF, $FF, $00, $00, $FF, $FF);
  ZX_G: TPalette16 = ($00, $00, $00, $00, $D7, $D7, $D7, $D7,
    $00, $00, $00, $00, $FF, $FF, $FF, $FF);
  ZX_B: TPalette16 = ($00, $D7, $00, $D7, $00, $D7, $00, $D7,
    $00, $FF, $00, $FF, $00, $FF, $00, $FF);

  // C64: paleta Pepto, ta sama co w uAmiga (ApplyC64, PalType = 0).
  C64_R: TPalette16 = ($00, $FF, $68, $70, $6F, $58, $35, $B8,
    $6F, $43, $9A, $44, $6C, $9A, $6C, $95);
  C64_G: TPalette16 = ($00, $FF, $37, $A4, $3D, $8D, $28, $C7,
    $4F, $39, $67, $44, $6C, $D2, $5E, $95);
  C64_B: TPalette16 = ($00, $FF, $2B, $B2, $86, $43, $79, $6F,
    $25, $00, $59, $44, $6C, $84, $B5, $95);

function BE16(const B: TBytes; AOfs: Integer): Integer;
begin
  Result := (B[AOfs] shl 8) or B[AOfs + 1];
end;

function MakeBitmap(AW, AH: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.Width := AW;
    Result.Height := AH;
  except
    Result.Free;
    raise;
  end;
end;

procedure PutPixel(ARow: PRGBTripleArray; AX: Integer;
  AR, AG, AB: Byte);
begin
  ARow[AX].R := AR;
  ARow[AX].G := AG;
  ARow[AX].B := AB;
end;

function IsDegasExt(const AExt: string): Boolean;
begin
  Result := (AExt = '.pi1') or (AExt = '.pi2') or (AExt = '.pi3') or
    (AExt = '.pc1') or (AExt = '.pc2') or (AExt = '.pc3');
end;

// Rozmiar, przy którym plik może być danym formatem. Wygaszacze Windows
// (.scr) to pliki PE, więc ZX Spectrum rozpoznaje wyłącznie dokładny rozmiar.
function RetroSizeOk(const AExt: string; ASize: Int64): Boolean;
begin
  if AExt = '.scr' then
    Result := ASize = 6912
  else if AExt = '.koa' then
    Result := (ASize >= 10002) and (ASize <= 10240)
  else if IsDegasExt(AExt) then
    // bez kompresji 32034-32128, sprawdza DegasUnpack; skompresowany dowolny
    Result := (ASize > 34) and (ASize <= 65536)
  else if AExt = '.neo' then
    Result := (ASize >= 32128) and (ASize <= 32140)
  else
    Result := False;
end;

// .scr: 6144 B bitmapy + 768 B atrybutów. Bitmapa jest dzielona na trzy
// trzecie ekranu, a w każdej z nich wiersze znaków są przeplatane co 32 B.
function LoadZXScr(const B: TBytes): TBitmap;
var
  X, Y, Attr, Ink, Paper, Bright, Ofs: Integer;
  Row: PRGBTripleArray;
begin
  Result := MakeBitmap(256, 192);
  for Y := 0 to 191 do
  begin
    Row := Result.ScanLine[Y];
    Ofs := ((Y and $C0) shl 5) + ((Y and 7) shl 8) + ((Y and $38) shl 2);
    for X := 0 to 255 do
    begin
      Attr := B[6144 + (Y shr 3) * 32 + (X shr 3)];
      Ink := Attr and 7;
      Paper := (Attr shr 3) and 7;
      Bright := (Attr shr 6) and 1;
      if ((B[Ofs + (X shr 3)] shr (7 - (X and 7))) and 1) <> 0 then
        PutPixel(Row, X, ZX_R[Ink + Bright * 8], ZX_G[Ink + Bright * 8],
          ZX_B[Ink + Bright * 8])
      else
        PutPixel(Row, X, ZX_R[Paper + Bright * 8], ZX_G[Paper + Bright * 8],
          ZX_B[Paper + Bright * 8]);
    end;
  end;
end;

// .koa: 2 B adresu, 8000 B bitmapy (komórki 8x8 po 8 bajtów, wiersz po wierszu),
// 1000 B pamięci ekranu, 1000 B pamięci kolorów i 1 B koloru tła (starsze pliki
// bez tego bajtu). Tryb multikolor: para bitów 00 = tło, 01/10 = kolory z pamięci
// ekranu, 11 = kolor z pamięci kolorów. Piksel logiczny ma dwa piksele ekranu.
function LoadKoala(const B: TBytes): TBitmap;
var
  X, Y, Bg, Ofs, Bits, Scr, C: Integer;
  Row: PRGBTripleArray;
begin
  Bg := 0;
  if Length(B) >= 10003 then
    Bg := B[10002] and $0F;
  Result := MakeBitmap(320, 200);
  for Y := 0 to 199 do
  begin
    Row := Result.ScanLine[Y];
    for X := 0 to 159 do
    begin
      Ofs := 2 + (Y shr 3) * 320 + (X shr 2) * 8 + (Y and 7);
      Bits := (B[Ofs] shr (6 - (X and 3) * 2)) and 3;
      if Bits = 0 then
        C := Bg
      else
      begin
        Scr := B[8002 + (Y shr 3) * 40 + (X shr 2)];
        if Bits = 1 then
          C := (Scr shr 4) and $0F
        else if Bits = 2 then
          C := Scr and $0F
        else
          C := B[9002 + (Y shr 3) * 40 + (X shr 2)] and $0F;
      end;
      PutPixel(Row, X * 2, C64_R[C], C64_G[C], C64_B[C]);
      PutPixel(Row, X * 2 + 1, C64_R[C], C64_G[C], C64_B[C]);
    end;
  end;
end;

// Paleta Atari ST: 16 słów 0000 0RRR 0GGG 0BBB. Atari STe dokłada czwarty bit
// kanału, najmłodszy, choć leży najwyżej (bity 11, 7, 3), żeby stare programy
// widziały te same kolory; rozpoznajemy go tylko na życzenie i gdy
// żadne słowo nie ma górnego półbajtu - mieszanie obu wariantów dawałoby
// przekłamane kolory. NEOchrome zawsze ma paletę 9-bitową (AAllowSTe = False),
// bo tam powtórzony bit wartości (np. 0x0AAA) nie znaczy 4-bitowego kanału.
// ACount: tylu kolorów używa tryb; w dalszych słowach bywa cokolwiek.
procedure ReadAtariPalette(const B: TBytes; AOfs, ACount: Integer;
  AAllowSTe: Boolean; out AR, AG, AB: TPalette16);
var
  I, W: Integer;
  STe, AnyLow, AnyTop: Boolean;

  function Nibble(AValue: Integer): Byte;
  begin
    Result := (((AValue and 7) shl 1) or ((AValue shr 3) and 1)) * 17;
  end;

begin
  AnyLow := False;
  AnyTop := False;
  for I := 0 to ACount - 1 do
  begin
    W := BE16(B, AOfs + I * 2);
    if (W and $0888) <> 0 then AnyLow := True;
    if (W and $F000) <> 0 then AnyTop := True;
  end;
  STe := AAllowSTe and AnyLow and not AnyTop;
  for I := 0 to 15 do
  begin
    W := BE16(B, AOfs + I * 2);
    if STe then
    begin
      AR[I] := Nibble(W shr 8);
      AG[I] := Nibble(W shr 4);
      AB[I] := Nibble(W);
    end
    else
    begin
      AR[I] := ((W shr 8) and 7) * 255 div 7;
      AG[I] := ((W shr 4) and 7) * 255 div 7;
      AB[I] := (W and 7) * 255 div 7;
    end;
  end;
end;

// DEGAS: słowo trybu (0 = 320x200x16, 1 = 640x200x4, 2 = 640x400x2, bit 15 =
// kompresja), 16 słów palety, obraz; za nim bywa 32 B animacji kolorów. Tryb
// i kompresję podaje plik, rozszerzenie bywa inne. Układ sprawdzony 2026-12-26
// na 110 plikach.
// DEGAS-CORE-BEGIN
// Jedna płaszczyzna wiersza (ALen bajtów) od AP do L. False, gdy paczka nie
// kończy się równo z płaszczyzną albo z końcem danych; AP wtedy bez zmian.
function DegasPlane(const B: TBytes; var AP: Integer; ALen: Integer;
  var L: TBytes): Boolean;
var
  P, O, C, N, I: Integer;
begin
  Result := False;
  P := AP;
  O := 0;
  while O < ALen do
  begin
    if P + 1 >= Length(B) then
      Exit;
    C := B[P];
    P := P + 1;
    if C < 128 then
      N := C + 1
    else
      N := 257 - C;
    if O + N > ALen then
      Exit;
    if C < 128 then
    begin
      if P + N > Length(B) then
        Exit;
      for I := 0 to N - 1 do
        L[O + I] := B[P + I];
      P := P + N;
    end
    else
    begin
      for I := 0 to N - 1 do
        L[O + I] := B[P];
      P := P + 1;
    end;
    O := O + N;
  end;
  AP := P;
  Result := True;
end;

// Od AP zaczyna się zdrowy ciąg: 12 płaszczyzn z rzędu albo co najmniej 4 do
// końca pliku (z 32 B animacji lub bez). Dwie dosłowne paczki z rzędu w jednej
// płaszczyźnie zdradzają ciąg przesunięty o bajt: koder zawsze je łączy.
function DegasHealthy(const B: TBytes; AP, ALen: Integer; var L: TBytes): Boolean;
var
  P, Q, N: Integer;
  Literal: Boolean;
begin
  Result := False;
  P := AP;
  N := 0;
  Q := AP;
  while (N < 12) and DegasPlane(B, P, ALen, L) do
  begin
    Literal := False;
    while Q < P do
      if B[Q] < 128 then
      begin
        if Literal then
          Exit;
        Literal := True;
        Q := Q + B[Q] + 2;
      end
      else
      begin
        Literal := False;
        Q := Q + 2;
      end;
    N := N + 1;
  end;
  Result := (N = 12) or
    ((N >= 4) and ((P = Length(B)) or (P + 32 = Length(B))));
end;

// Uszkodzony strumień: brak kilku bajtów w środku przesuwał całą resztę
// obrazu. Koder DEGAS kończy paczki równo z każdą płaszczyzną wiersza, więc
// za uszkodzeniem można znaleźć następny zdrowy ciąg. Ostatni ciąg liczy się
// od końca obrazu, środkowe dostają plan najbardziej podobny do wiersza wyżej.
// Brakujące płaszczyzny powtarzają wiersz wyżej. R: 32000 B, plan po planie.
// False - początek nie trzyma tej reguły, zostaje zwykły odczyt.
function DegasRepair(const B: TBytes; APlanes, ALen: Integer;
  var R: TBytes): Boolean;
var
  Raw, L: TBytes;
  SegFrom, SegCount: TArray<Integer>;
  P, Q, I, J, K, N, Total, All, Segs, Missing, Shift, Best, Diff, Src, Dst, Last: Integer;
  Whole: Boolean;
begin
  Result := False;
  All := 32000 div ALen;
  SetLength(R, 0);
  SetLength(R, 32000);
  SetLength(Raw, 32000);
  SetLength(L, ALen);
  SetLength(SegFrom, All + 1);
  SetLength(SegCount, All + 1);
  Segs := 0;
  Total := 0;
  Last := 34;
  P := 34;
  while (Total < All) and (P < Length(B)) do
  begin
    SegFrom[Segs] := Total;
    N := 0;
    while (Total < All) and DegasPlane(B, P, ALen, L) do
    begin
      for I := 0 to ALen - 1 do
        Raw[Total * ALen + I] := L[I];
      Total := Total + 1;
      N := N + 1;
    end;
    SegCount[Segs] := N;
    if (Segs = 0) and (N < 16) then
      Exit;
    Segs := Segs + 1;
    Last := P;
    Q := P + 1;
    while (Q < Length(B)) and not DegasHealthy(B, Q, ALen, L) do
      Q := Q + 1;
    P := Q;
  end;
  if Segs = 0 then
    Exit;
  // reszta krótsza niż płaszczyzna (poza 32 B animacji) to urwany koniec
  N := Length(B) - Last;
  Whole := (N = 0) or (N = 32) or (N > ALen + 2);
  Missing := All - Total;
  Dst := 0;
  for K := 0 to Segs - 1 do
  begin
    Shift := 0;
    if (K > 0) and (K = Segs - 1) and Whole then
      Shift := Missing
    else if (K > 0) and (Missing > 0) then
    begin
      // plan (0..APlanes-1), przy którym początek ciągu najmniej się różni od
      // wiersza nad nim
      Best := MaxInt;
      for J := 0 to Min(APlanes - 1, Missing) do
      begin
        Diff := 0;
        for I := 0 to Min(APlanes, SegCount[K]) * ALen - 1 do
        begin
          Src := (Dst + J - APlanes) * ALen + I;
          // wiersz wyżej sięga w lukę: tam powtórzony jest jeszcze wyższy
          while Src >= Dst * ALen do
            Src := Src - APlanes * ALen;
          if (Src >= 0) and (Raw[SegFrom[K] * ALen + I] <> R[Src]) then
            Diff := Diff + 1;
        end;
        if Diff < Best then
        begin
          Best := Diff;
          Shift := J;
        end;
      end;
    end;
    Missing := Missing - Shift;
    for J := 0 to Shift - 1 do
    begin
      if Dst >= APlanes then
        for I := 0 to ALen - 1 do
          R[Dst * ALen + I] := R[(Dst - APlanes) * ALen + I];
      Dst := Dst + 1;
    end;
    for I := 0 to SegCount[K] * ALen - 1 do
      R[Dst * ALen + I] := Raw[SegFrom[K] * ALen + I];
    Dst := Dst + SegCount[K];
  end;
  // urwany w połowie wiersza: domknięcie, dalej kolor 0
  while (Dst < All) and (Dst mod APlanes <> 0) and (Dst >= APlanes) do
  begin
    for I := 0 to ALen - 1 do
      R[Dst * ALen + I] := R[(Dst - APlanes) * ALen + I];
    Dst := Dst + 1;
  end;
  Result := True;
end;

// Skompresowany plik na układ zwykłego (32034 B) w D. W pliku skompresowanym
// PackBits plany wiersza leżą po kolei, na ekranie ST przeplatają się słowami.
// Urwany plik: brakujący dół zostaje w kolorze 0; uszkodzony w środku składa
// DegasRepair. False - to nie DEGAS.
function DegasUnpack(const B: TBytes; var D: TBytes; var AMode: Integer): Boolean;
var
  W, P, O, C, N, I, Len, Planes, Line, PlaneLen, Y, R, Sum: Integer;
  V: Byte;
  Fixed: TBytes;
begin
  Result := False;
  AMode := 0;
  Len := Length(B);
  if Len <= 34 then
    Exit;
  W := B[0] * 256 + B[1];
  AMode := W and 3;
  if AMode = 3 then
    Exit;
  SetLength(D, 0);
  SetLength(D, 32034);
  if W < 32768 then
  begin
    if (Len < 32034) or (Len > 32128) then
      Exit;
    for I := 0 to 32033 do
      D[I] := B[I];
    Result := True;
    Exit;
  end;
  if (W and $7FFC) <> 0 then
    Exit;
  for I := 0 to 33 do
    D[I] := B[I];
  if AMode = 0 then
    Planes := 4
  else if AMode = 1 then
    Planes := 2
  else
    Planes := 1;
  if AMode = 2 then
    Line := 80
  else
    Line := 160;
  PlaneLen := Line div Planes;
  P := 34;
  O := 0;
  Sum := 0;
  while (O < 32000) and (P < Len) do
  begin
    C := B[P];
    P := P + 1;
    if C < 128 then
      N := C + 1
    else
      N := 257 - C;
    if (C >= 128) and (P >= Len) then
      Break;
    Sum := Sum + N;
    for I := 0 to N - 1 do
    begin
      if (O >= 32000) or (P >= Len) then
        Break;
      V := B[P];
      if C < 128 then
        P := P + 1;
      Y := O div Line;
      R := O - Y * Line;
      // R = plan * PlaneLen + bajt w planie
      D[34 + Y * Line + ((R mod PlaneLen) div 2) * 2 * Planes +
        (R div PlaneLen) * 2 + ((R mod PlaneLen) and 1)] := V;
      O := O + 1;
    end;
    if C >= 128 then
      P := P + 1;
  end;
  Result := O >= 2560;
  // zdrowy plik kończy ostatnią paczkę równo z obrazem - wtedy bez zmian
  if ((O < 32000) or (Sum <> 32000)) and DegasRepair(B, Planes, PlaneLen, Fixed) then
    for O := 0 to 31999 do
    begin
      Y := O div Line;
      R := O - Y * Line;
      D[34 + Y * Line + ((R mod PlaneLen) div 2) * 2 * Planes +
        (R div PlaneLen) * 2 + ((R mod PlaneLen) and 1)] := Fixed[O];
    end;
end;
// DEGAS-CORE-END

// Wspólny układ ST: w wierszu bloki po 16 pikseli, w bloku jedno słowo
// big-endian na plan (plan 0 pierwszy), najstarszy bit = lewy piksel.
// AMode: 0 = 320x200, 4 plany; 1 = 640x200, 2 plany; 2 = 640x400, 1 plan.
function LoadAtari(const B: TBytes; APalOfs, APixelOfs: Integer;
  AAllowSTe: Boolean; AMode: Integer = 0): TBitmap;
const
  cW: array[0..2] of Integer = (320, 640, 640);
  cH: array[0..2] of Integer = (200, 200, 400);
  cPlanes: array[0..2] of Integer = (4, 2, 1);
  cLine: array[0..2] of Integer = (160, 160, 80);
var
  X, Y, Blk, Bit, Idx, P, W, V: Integer;
  Row: PRGBTripleArray;
  PR, PG, PB: TPalette16;
begin
  ReadAtariPalette(B, APalOfs, 1 shl cPlanes[AMode], AAllowSTe, PR, PG, PB);
  if AMode = 2 then
    // monitor mono: najniższy bit koloru 0 decyduje tylko, czy tło jest białe
    for P := 0 to 1 do
    begin
      if Odd(B[APalOfs + 1]) = (P = 0) then
        V := 255
      else
        V := 0;
      PR[P] := V;
      PG[P] := V;
      PB[P] := V;
    end;
  Result := MakeBitmap(cW[AMode], cH[AMode]);
  for Y := 0 to cH[AMode] - 1 do
  begin
    Row := Result.ScanLine[Y];
    for X := 0 to cW[AMode] - 1 do
    begin
      Blk := APixelOfs + Y * cLine[AMode] + (X shr 4) * 2 * cPlanes[AMode];
      Bit := 15 - (X and 15);
      Idx := 0;
      for P := 0 to cPlanes[AMode] - 1 do
      begin
        W := BE16(B, Blk + P * 2);
        if (W and (1 shl Bit)) <> 0 then
          Idx := Idx or (1 shl P);
      end;
      PutPixel(Row, X, PR[Idx], PG[Idx], PB[Idx]);
    end;
  end;
end;

// MacPaint (1984): 512 B nagłówka (numer wersji i wzory, bywa w nim cokolwiek),
// potem zawsze 720 wierszy po 72 bajty (576 pikseli, 1 = czarny) w PackBits.
// Plik przeniesiony na inny komputer może mieć przed tym 128 B MacBinary
// z typem PNTG. Znaku formatu nie ma: bez MacBinary rozpoznanie polega na tym,
// że paczki PackBits kończą się równo z każdym z 720 wierszy, a plik zaraz za
// nimi. Układ sprawdzony 2026-12-26 na 29 plikach z lat 80. i 90.
const
  cMacPaintW = 576;
  cMacPaintH = 720;
  cMacPaintRow = 72;
  cMacPaintMax = 54 * 1024;          // nagłówek i najgorszy przypadek PackBits
  cMacPaintBinMax = 4 * 1024 * 1024; // z MacBinary także zasoby za obrazem

// MACPAINT-CORE-BEGIN
type
  TMacPaintScan = record
    Rows: Integer;      // pełne rozpakowane wiersze
    Aligned: Boolean;   // żadna paczka nie przechodzi do następnego wiersza
    Exact: Boolean;     // ostatnia paczka kończy się równo z obrazem
    Tail: Integer;      // bajty za obrazem
  end;

// Rozpakowanie od AStart do D (72 x 720 bajtów, zera = biel).
procedure MacPaintUnpack(const B: TBytes; AStart: Integer; var D: TBytes;
  var S: TMacPaintScan);
var
  P, O, C, N, I, Total, Len: Integer;
  V: Byte;
begin
  Total := 72 * 720;
  SetLength(D, 0);
  SetLength(D, Total);
  S.Aligned := True;
  S.Exact := False;
  P := AStart;
  O := 0;
  Len := Length(B);
  while (O < Total) and (P < Len) do
  begin
    C := B[P];
    P := P + 1;
    // $80: według Apple nic nie znaczy, ale spotykane pliki używają go jako
    // powtórzenia 129 razy, jak pozostałe wartości od $81
    if C < 128 then
      N := C + 1
    else
      N := 257 - C;
    if (O mod 72) + N > 72 then
      S.Aligned := False;
    if C < 128 then
    begin
      for I := 0 to N - 1 do
        if (O + I < Total) and (P + I < Len) then
          D[O + I] := B[P + I];
      P := P + N;
      if P > Len then
      begin
        // urwane w środku paczki: liczy się to, co jest
        N := N - (P - Len);
        P := Len;
      end;
    end
    else
    begin
      if P >= Len then
        Break;
      V := B[P];
      P := P + 1;
      for I := 0 to N - 1 do
        if O + I < Total then
          D[O + I] := V;
    end;
    O := O + N;
  end;
  S.Exact := O = Total;
  if O > Total then
    O := Total;
  S.Rows := O div 72;
  S.Tail := Len - P;
end;

// Nagłówek MacBinary z typem pliku MacPaint
function MacPaintBinary(const B: TBytes): Boolean;
begin
  Result := (Length(B) > 640) and (B[0] = 0) and (B[1] >= 1) and (B[1] <= 63) and
    (B[65] = $50) and (B[66] = $4E) and (B[67] = $54) and (B[68] = $47);
end;

// Plik na pewno jest kompletnym obrazem MacPaint. D - rozpakowany obraz.
function MacPaintSure(const B: TBytes; var D: TBytes;
  var S: TMacPaintScan): Boolean;
begin
  Result := False;
  if Length(B) <= 640 then
    Exit;
  if MacPaintBinary(B) then
  begin
    MacPaintUnpack(B, 640, D, S);
    Result := S.Rows = 720;
    Exit;
  end;
  if Length(B) > 54 * 1024 then
    Exit;
  MacPaintUnpack(B, 512, D, S);
  Result := S.Aligned and S.Exact and (S.Tail < 1024);
end;

// Plik nazwany .mac, .pntg albo .pnt: także urwany (brakujący dół zostaje
// biały) i zapisany paczkami przechodzącymi przez wiersze. Tekst i inne pliki
// z tym rozszerzeniem (np. makra asemblera) odpadają.
function MacPaintNamed(const B: TBytes; var D: TBytes): Boolean;
var
  S: TMacPaintScan;
begin
  Result := MacPaintSure(B, D, S);
  if Result or (Length(B) <= 640) then
    Exit;
  if MacPaintBinary(B) then
    MacPaintUnpack(B, 640, D, S)
  else
    MacPaintUnpack(B, 512, D, S);
  Result := (S.Aligned and (S.Rows >= 16)) or (S.Exact and (S.Tail < 512));
end;
// MACPAINT-CORE-END

// Zawartość pliku; False, gdy rozmiar wyklucza MacPaint.
function ReadMacPaintBytes(const APath: string; out B: TBytes): Boolean;
var
  FS: TFileStream;
  Size: Int64;
begin
  B := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    Size := FS.Size;
    if (Size <= 640) or (Size > cMacPaintBinMax) then Exit(False);
    // większy tylko z MacBinary: najpierw sam początek
    if Size > cMacPaintMax then
    begin
      SetLength(B, 641);
      FS.ReadBuffer(B[0], Length(B));
      if not MacPaintBinary(B) then Exit(False);
      FS.Position := 0;
    end;
    SetLength(B, Integer(Size));
    FS.ReadBuffer(B[0], Length(B));
    Result := True;
  finally
    FS.Free;
  end;
end;

function IsMacPaintExt(const AExt: string): Boolean;
begin
  Result := (AExt = '.pntg') or (AExt = '.mac') or (AExt = '.pnt');
end;

function IsMacPaintFile(const APath: string): Boolean;
var
  B, D: TBytes;
  S: TMacPaintScan;
begin
  try
    Result := ReadMacPaintBytes(APath, B) and MacPaintSure(B, D, S);
  except
    Result := False;   // brak dostępu zgłosi samo wczytanie
  end;
end;

function LoadMacPaint(const APath: string): TBitmap;
var
  B, D: TBytes;
  X, Y: Integer;
  V: Byte;
  Row: PRGBTripleArray;
begin
  if not ReadMacPaintBytes(APath, B) or not MacPaintNamed(B, D) then
    raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
  Result := MakeBitmap(cMacPaintW, cMacPaintH);
  for Y := 0 to cMacPaintH - 1 do
  begin
    Row := Result.ScanLine[Y];
    for X := 0 to cMacPaintW - 1 do
    begin
      if ((D[Y * cMacPaintRow + (X shr 3)] shr (7 - (X and 7))) and 1) <> 0 then
        V := 0
      else
        V := 255;
      PutPixel(Row, X, V, V, V);
    end;
  end;
end;

function LoadRetroImage(const APath: string): TBitmap;
var
  Ext: string;
  FS: TFileStream;
  Data, Pix: TBytes;
  Size: Int64;
  Mode: Integer;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  // pozostałe formaty tylko po rozszerzeniu, MacPaint bywa bez niego
  if (Ext <> '.scr') and (Ext <> '.koa') and not IsDegasExt(Ext) and (Ext <> '.neo') then
    Exit(LoadMacPaint(APath));
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    Size := FS.Size;
    if not RetroSizeOk(Ext, Size) then
    begin
      if Ext = '.scr' then
        raise Exception.Create(
          T('This is not a ZX Spectrum screen (expected 6912 bytes).'));
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    end;
    SetLength(Data, Integer(Size));
    if Size > 0 then
      FS.ReadBuffer(Data[0], Integer(Size));
  finally
    FS.Free;
  end;

  if Ext = '.scr' then
    Result := LoadZXScr(Data)
  else if Ext = '.koa' then
    Result := LoadKoala(Data)
  else if IsDegasExt(Ext) then
  begin
    if not DegasUnpack(Data, Pix, Mode) then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    Result := LoadAtari(Pix, 2, 34, True, Mode);
  end
  else
  begin
    // NEOchrome: nagłówek 128 B, tryb 0 = 320x200x16; paleta jest zawsze
    // 9-bitowa, więc bez wykrywania wariantu STe.
    if BE16(Data, 2) <> 0 then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    Result := LoadAtari(Data, 4, 128, False);
  end;
end;

end.
