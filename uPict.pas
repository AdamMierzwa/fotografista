unit uPict;

// Odczyt obrazow PICT z Macintosha (*.pct, *.pict, *.pic i pliki bez
// rozszerzenia) - wlasny czytnik, 2026-12-26.
//
// PICT to zapis polecen rysowania QuickDraw: 512 bajtow na uzytek programu
// (zwykle zera, czasem ich brak), rozmiar, ramka i ciag polecen; wersja 1 ma
// polecenia jednobajtowe, wersja 2 dwubajtowe, wyrownane do parzystego adresu.
// Czytane sa polecenia z obrazem: rastry 1, 2, 4 i 8 bitow z paleta, 16 bitow
// (po 5 bitow na kolor), 24 i 32 bity, bez kompresji albo PackBits, oraz JPEG
// zapisany przez QuickTime. Obraz bywa pociety na pasy - sa skladane.
// Rysunek wektorowy (linie, figury, tekst) nie jest odtwarzany: taki plik
// zglasza EPictUnsupported zamiast pokazac czesc obrazu.
// Uklad pol: Inside Macintosh, Imaging With QuickDraw, dodatek A.

interface

uses
  System.SysUtils, Vcl.Graphics;

type
  // Prawidlowy PICT, ale z rysunkiem wektorowym albo nieznana kompresja.
  EPictUnsupported = class(Exception);

  // Dane z naglowka dla okna informacji i okna otwierania.
  TPictHeader = record
    Width, Height: Integer;
    BitDepth: Integer;   // bity na piksel w pliku
    Colors: Integer;     // liczba kolorow palety, 0 - pelny kolor
    Gray: Boolean;
    Jpeg: Boolean;
    PackBits: Boolean;
    Dpi: Integer;        // 0 - brak albo poza 50..2400
  end;

// Sygnatura PICT w pliku, bez patrzenia na rozszerzenie.
function IsPictFile(const APath: string): Boolean;

// nil, gdy pliku nie da sie odczytac. Wynik pf24bit, zwalnia wolajacy.
// EPictUnsupported (z komunikatem) - rysunek wektorowy albo nieznany zapis.
function LoadPict(const APath: string): TBitmap;

// False, gdy plik nie jest PICT albo nie ma w nim obrazu, ktory da sie wczytac.
function ReadPictHeader(const APath: string; out AHdr: TPictHeader): Boolean;

implementation

uses
  System.Classes, System.Math, Vcl.Imaging.jpeg, uI18n;

const
  cPictMaxFile = 512 * 1024 * 1024;
  cPictMaxPixels = 300 * 1000 * 1000;

// PICT-CORE-BEGIN
type
  TPictInts = TArray<Integer>;

  TPictImage = record
    Jpeg: Boolean;
    DataPos, DataEnd: Integer;
    RowBytes, W, H: Integer;
    PixSize, CmpCount, PackType: Integer;   // PackType 1 - bez kompresji
    Res: Integer;                           // punkty na cal, 0 - brak
    SrcL, SrcT, SrcR, SrcB: Integer;        // wycinek obrazu
    DstL, DstT, DstR, DstB: Integer;        // miejsce na rysunku
    Colors: Integer;
    Pal: TPictInts;                         // $RRGGBB
  end;

  TPictImages = TArray<TPictImage>;

  TPictScan = record
    Valid: Boolean;    // jest sygnatura PICT
    Vector: Boolean;   // rysunek, ktorego nie przykrywa zaden raster
    Unknown: Boolean;  // obraz w nieobslugiwanym zapisie
    FrmL, FrmT, FrmR, FrmB: Integer;
    Count: Integer;
    Img: TPictImages;
  end;

function PictU8(const B: TBytes; P: Integer): Integer;
begin
  Result := 0;
  if (P >= 0) and (P < Length(B)) then
    Result := B[P];
end;

function PictU16(const B: TBytes; P: Integer): Integer;
begin
  Result := PictU8(B, P) * 256 + PictU8(B, P + 1);
end;

function PictS16(const B: TBytes; P: Integer): Integer;
begin
  Result := PictU16(B, P);
  if Result > 32767 then
    Result := Result - 65536;
end;

// Dlugosc 32-bitowa; wartosc wieksza niz plik oznacza uszkodzenie: -1.
function PictLen32(const B: TBytes; P: Integer): Integer;
begin
  Result := -1;
  if PictU8(B, P) < 128 then
    Result := PictU16(B, P) * 65536 + PictU16(B, P + 2);
  if Result > Length(B) then
    Result := -1;
end;

// Poczatek PICT: 512 albo 0 (plik bez naglowka programu); -1 - nie PICT.
// Po rozmiarze (2 bajty) i ramce (8) stoi numer wersji.
function PictStart(const B: TBytes): Integer;
var
  I, P: Integer;
begin
  Result := -1;
  for I := 1 downto 0 do
  begin
    P := I * 512;
    if (PictU16(B, P + 6) <> PictU16(B, P + 2)) and
       (PictU16(B, P + 8) <> PictU16(B, P + 4)) then
      if ((PictU16(B, P + 10) = $0011) and (PictU16(B, P + 12) = $02FF)) or
         (PictU16(B, P + 10) = $1101) then
      begin
        Result := P;
        Exit;
      end;
  end;
end;

// Dlugosc danych polecenia (P - za kodem polecenia), -1 - uszkodzone.
// Bez rastrow, wzorow kolorowych ($12-$14) i QuickTime ($8200, $8201).
function PictOpLen(const B: TBytes; Op, P: Integer): Integer;
var
  N: Integer;
begin
  Result := 0;
  if Op >= $8100 then
  begin
    N := PictLen32(B, P);
    Result := N;
    if N >= 0 then Result := N + 4;
  end
  else if Op >= $8000 then
    Result := 0
  else if Op >= $0100 then
    Result := (Op div 256) * 2
  else if Op >= $D0 then
  begin
    N := PictLen32(B, P);
    Result := N;
    if N >= 0 then Result := N + 4;
  end
  else if Op >= $B0 then
    Result := 0
  else if Op = $A0 then
    Result := 2
  else if Op = $A1 then
    Result := 4 + PictU16(B, P + 2)
  else if Op >= $90 then
    Result := 2 + PictU16(B, P)
  else if Op >= $70 then
  begin
    // wielokaty i regiony: dlugosc liczona razem z soba
    if (Op and 15) < 8 then
    begin
      Result := PictU16(B, P);
      if Result < 2 then Result := -1;
    end;
  end
  else if Op >= $60 then
  begin
    if Op < $68 then Result := 12 else Result := 4;
  end
  else if Op >= $30 then
  begin
    if (Op and 15) < 8 then Result := 8;
  end
  else
    case Op of
      $01:
        begin
          Result := PictU16(B, P);
          if Result < 2 then Result := -1;
        end;
      $02: Result := 8;
      $03: Result := 2;
      $04: Result := 1;
      $05: Result := 2;
      $06: Result := 4;
      $07: Result := 4;
      $08: Result := 2;
      $09: Result := 8;
      $0A: Result := 8;
      $0B: Result := 4;
      $0C: Result := 4;
      $0D: Result := 2;
      $0E: Result := 4;
      $0F: Result := 4;
      $10: Result := 8;
      $11: Result := 1;
      $15: Result := 2;
      $16: Result := 2;
      $1A: Result := 6;
      $1B: Result := 6;
      $1D: Result := 6;
      $1F: Result := 6;
      $20: Result := 8;
      $21: Result := 4;
      $22: Result := 6;
      $23: Result := 2;
      $24: Result := 2 + PictU16(B, P);
      $25: Result := 2 + PictU16(B, P);
      $26: Result := 2 + PictU16(B, P);
      $27: Result := 2 + PictU16(B, P);
      $28: Result := 5 + PictU8(B, P + 4);
      $29: Result := 2 + PictU8(B, P + 1);
      $2A: Result := 2 + PictU8(B, P + 1);
      $2B: Result := 3 + PictU8(B, P + 2);
      $2C: Result := 2 + PictU16(B, P);
      $2D: Result := 2 + PictU16(B, P);
      $2E: Result := 2 + PictU16(B, P);
      $2F: Result := 2 + PictU16(B, P);
    else
      Result := 0;
    end;
end;

// Polecenie zostawiajace slad na obrazie. Wymazywanie (biale na bialym) nie.
function PictDraws(Op: Integer): Boolean;
var
  K: Integer;
begin
  Result := (Op >= $20) and (Op <= $23);
  if (Op >= $28) and (Op <= $2B) then
    Result := True;
  if (Op >= $30) and (Op <= $8F) then
  begin
    K := Op and 7;
    Result := (K <= 4) and (K <> 2);
  end;
end;

// Raster od pozycji P (za kodem polecenia, w $9A i $9B za polem baseAddr).
// APattern: wzor kolorowy - bez prostokatow, tylko do pominiecia.
// P przechodzi za dane, -1 - uszkodzone.
procedure PictReadRaster(const B: TBytes; Op: Integer; APattern: Boolean;
  AFore, ABack: Integer; var P: Integer; var AImg: TPictImage);
var
  Raw, RB, L, T, N, I, K, V, Flags, Y, Cnt: Integer;
  Direct, PixMap, AllZero: Boolean;
begin
  Direct := (Op = $9A) or (Op = $9B);
  Raw := PictU16(B, P);
  RB := Raw and $7FFF;
  PixMap := Direct or (Raw > 32767);
  T := PictS16(B, P + 2);
  L := PictS16(B, P + 4);
  AImg.Jpeg := False;
  AImg.RowBytes := RB;
  AImg.H := PictS16(B, P + 6) - T;
  AImg.W := PictS16(B, P + 8) - L;
  AImg.PixSize := 1;
  AImg.CmpCount := 1;
  AImg.PackType := 0;
  AImg.Res := 0;
  AImg.Colors := 2;
  SetLength(AImg.Pal, 256);
  AImg.Pal[0] := ABack;
  AImg.Pal[1] := AFore;
  P := P + 10;
  if PixMap then
  begin
    AImg.PackType := PictU16(B, P + 2);
    AImg.Res := PictU16(B, P + 8);
    AImg.PixSize := PictU16(B, P + 18);
    AImg.CmpCount := PictU16(B, P + 20);
    P := P + 36;
  end;
  if PixMap and not Direct then
  begin
    Flags := PictU16(B, P + 4);
    N := PictU16(B, P + 6) + 1;
    P := P + 8;
    if (N > 256) or (P + N * 8 > Length(B)) then
    begin
      P := -1;
      Exit;
    end;
    // numer koloru stoi przy kolorze; w palecie urzadzenia ($8000) i gdy
    // wszystkie numery sa zerami liczy sie kolejnosc
    AllZero := True;
    for I := 0 to N - 1 do
      if PictU16(B, P + I * 8) <> 0 then
        AllZero := False;
    for I := 0 to 255 do
      AImg.Pal[I] := 0;
    for I := 0 to N - 1 do
    begin
      K := I;
      if (Flags < 32768) and not AllZero then
        K := PictU16(B, P + I * 8) and 255;
      V := PictU8(B, P + I * 8 + 2) * 65536 + PictU8(B, P + I * 8 + 4) * 256 +
        PictU8(B, P + I * 8 + 6);
      AImg.Pal[K] := V;
    end;
    AImg.Colors := N;
    P := P + N * 8;
  end;
  if Direct then
    AImg.Colors := 0;

  AImg.SrcL := 0;
  AImg.SrcT := 0;
  AImg.SrcR := AImg.W;
  AImg.SrcB := AImg.H;
  if not APattern then
  begin
    // wycinek w ukladzie obrazu; zly zostaje zastapiony calym obrazem
    Y := PictS16(B, P) - T;
    I := PictS16(B, P + 2) - L;
    K := PictS16(B, P + 4) - T;
    N := PictS16(B, P + 6) - L;
    if (I >= 0) and (Y >= 0) and (N > I) and (K > Y) and
       (N <= AImg.W) and (K <= AImg.H) then
    begin
      AImg.SrcL := I;
      AImg.SrcT := Y;
      AImg.SrcR := N;
      AImg.SrcB := K;
    end;
    AImg.DstT := PictS16(B, P + 8);
    AImg.DstL := PictS16(B, P + 10);
    AImg.DstB := PictS16(B, P + 12);
    AImg.DstR := PictS16(B, P + 14);
    P := P + 18;
    if (Op and 1) = 1 then
      P := P + PictU16(B, P);   // region maski
  end;

  if (AImg.W <= 0) or (AImg.H <= 0) or (RB = 0) then
  begin
    P := -1;
    Exit;
  end;

  if (RB < 8) or (Op = $90) or (Op = $91) then
    AImg.PackType := 1
  else if not Direct then
    AImg.PackType := 0
  else if (AImg.PackType <> 1) and (AImg.PackType <> 2) then
  begin
    AImg.PackType := 4;
    if AImg.PixSize = 16 then AImg.PackType := 3;
  end;

  AImg.DataPos := P;
  if (AImg.PackType = 1) or (AImg.PackType = 2) then
  begin
    // wiersze stalej dlugosci; typ 2: bez bajtu wypelnienia, 3 bajty na piksel
    if AImg.PackType = 2 then
      RB := (RB div 4) * 3;
    AImg.RowBytes := RB;
    if RB > (Length(B) - P) div AImg.H then
      P := Length(B)
    else
      P := P + RB * AImg.H;
  end
  else
    for Y := 1 to AImg.H do
    begin
      if P >= Length(B) then
        Break;
      if RB > 250 then
        Cnt := 2 + PictU16(B, P)
      else
        Cnt := 1 + PictU8(B, P);
      P := P + Cnt;
    end;
  if P > Length(B) then
    P := Length(B);
  AImg.DataEnd := P;
end;

// Wymiary JPEG z naglowka ramki (SOF).
function PictJpegSize(const B: TBytes; P, AEnd: Integer; var AW, AH: Integer): Boolean;
var
  M: Integer;
begin
  Result := False;
  P := P + 2;
  while P + 9 < AEnd do
  begin
    if PictU8(B, P) <> 255 then Exit;
    M := PictU8(B, P + 1);
    if M = 255 then
      P := P + 1
    else if (M >= $C0) and (M <= $CF) and (M <> $C4) and (M <> $C8) and (M <> $CC) then
    begin
      AH := PictU16(B, P + 5);
      AW := PictU16(B, P + 7);
      Result := (AW > 0) and (AH > 0);
      Exit;
    end
    else
      P := P + 2 + PictU16(B, P + 2);
  end;
end;

// Obraz QuickTime ($8200); P - za polem dlugosci, AEnd - koniec polecenia.
// Czytany tylko JPEG. Macierz i skala w zapisie 16.16.
function PictReadQuickTime(const B: TBytes; P, AEnd: Integer;
  var AImg: TPictImage): Boolean;
var
  D, N, Matte, Mask, W, H: Integer;
begin
  Result := False;
  Matte := PictLen32(B, P + 38);
  Mask := PictLen32(B, P + 64);
  if (Matte < 0) or (Mask < 0) then Exit;
  D := P + 68;
  if Matte > 0 then
  begin
    N := PictLen32(B, D);
    if N < 0 then Exit;
    D := D + N + Matte;
  end;
  if D > AEnd then Exit;
  D := D + Mask;
  if D + 86 > AEnd then Exit;
  // opis obrazu: dlugosc, 'jpeg', ..., liczba bitow (82)
  if (PictU16(B, D + 4) <> $6A70) or (PictU16(B, D + 6) <> $6567) then Exit;
  N := PictLen32(B, D);
  if N < 86 then Exit;
  AImg.Jpeg := True;
  AImg.PixSize := 24;
  AImg.Colors := 0;
  if PictU16(B, D + 82) = 40 then
    AImg.PixSize := 8;   // 40 = 8 bitow w odcieniach szarosci
  AImg.Res := PictU16(B, D + 36);
  D := D + N;
  while (D + 2 < AEnd) and ((PictU16(B, D) <> $FFD8) or (PictU8(B, D + 2) <> 255)) do
    D := D + 1;
  AImg.DataPos := D;
  AImg.DataEnd := AEnd;
  W := 0;
  H := 0;
  if not PictJpegSize(B, D, AEnd, W, H) then Exit;
  AImg.W := W;
  AImg.H := H;
  AImg.SrcL := 0;
  AImg.SrcT := 0;
  AImg.SrcR := W;
  AImg.SrcB := H;
  AImg.DstL := PictS16(B, P + 26);
  AImg.DstT := PictS16(B, P + 30);
  AImg.DstR := AImg.DstL + Round(W * (PictS16(B, P + 2) + PictU16(B, P + 4) / 65536));
  AImg.DstB := AImg.DstT + Round(H * (PictS16(B, P + 18) + PictU16(B, P + 20) / 65536));
  Result := True;
end;

function PictRgb(const B: TBytes; P: Integer): Integer;
begin
  Result := PictU8(B, P) * 65536 + PictU8(B, P + 2) * 256 + PictU8(B, P + 4);
end;

// Przeglad calego pliku bez dekodowania pikseli.
procedure PictScanFile(const B: TBytes; var S: TPictScan);
var
  P, Op, N, Start, Fore, Back: Integer;
  V1, QT, Done: Boolean;
  Im: TPictImage;
begin
  S.Valid := False;
  S.Vector := False;
  S.Unknown := False;
  S.Count := 0;
  SetLength(S.Img, 0);
  Start := PictStart(B);
  if Start < 0 then Exit;
  S.Valid := True;
  S.FrmT := PictS16(B, Start + 2);
  S.FrmL := PictS16(B, Start + 4);
  S.FrmB := PictS16(B, Start + 6);
  S.FrmR := PictS16(B, Start + 8);
  V1 := PictU16(B, Start + 10) = $1101;
  P := Start + 14;
  if V1 then P := Start + 12;
  Fore := 0;
  Back := $FFFFFF;
  QT := False;
  Done := False;
  while (P < Length(B)) and not Done do
  begin
    if V1 then
    begin
      Op := PictU8(B, P);
      P := P + 1;
    end
    else
    begin
      if ((P - Start) and 1) = 1 then P := P + 1;
      Op := PictU16(B, P);
      P := P + 2;
    end;

    if Op = $FF then
      Done := True
    else if (Op = $90) or (Op = $91) or ((Op >= $98) and (Op <= $9B)) then
    begin
      if Op >= $9A then P := P + 4;
      PictReadRaster(B, Op, False, Fore, Back, P, Im);
      if P < 0 then
      begin
        S.Unknown := S.Count = 0;
        Done := True;
      end
      // po obrazie QuickTime stoi zastepczy rysunek dla Maca bez QuickTime
      else if not QT then
      begin
        if ((Op >= $9A) and (Im.PixSize <> 16) and (Im.PixSize <> 32)) or
           ((Op < $9A) and (Im.PixSize <> 1) and (Im.PixSize <> 2) and
            (Im.PixSize <> 4) and (Im.PixSize <> 8)) or
           ((Im.PackType = 2) and (Im.PixSize <> 32)) or
           ((Im.PackType <> 2) and (Im.RowBytes * 8 < Im.W * Im.PixSize)) then
          S.Unknown := True
        else
        begin
          // obraz na calej ramce zakrywa to, co narysowano wczesniej
          if (Im.DstL <= S.FrmL) and (Im.DstT <= S.FrmT) and
             (Im.DstR >= S.FrmR) and (Im.DstB >= S.FrmB) then
          begin
            S.Vector := False;
            S.Count := 0;
          end;
          S.Count := S.Count + 1;
          SetLength(S.Img, S.Count);
          S.Img[S.Count - 1] := Im;
          SetLength(Im.Pal, 0);
        end;
      end;
    end
    else if (Op >= $12) and (Op <= $14) then
    begin
      // wzor kolorowy: rodzaj 1 - maly raster, 2 - sam kolor
      N := PictU16(B, P);
      P := P + 10;
      if N = 1 then
      begin
        PictReadRaster(B, $98, True, 0, 0, P, Im);
        SetLength(Im.Pal, 0);
        if P < 0 then Done := True;
      end
      else
        P := P + 6;
    end
    else if Op = $8200 then
    begin
      N := PictLen32(B, P);
      if N < 0 then N := Length(B) - P - 4;   // plik uciety
      P := P + 4;
      if PictReadQuickTime(B, P, Min(P + N, Length(B)), Im) then
      begin
        if not QT then
        begin
          QT := True;
          S.Vector := False;
          S.Count := 0;
        end;
        S.Count := S.Count + 1;
        SetLength(S.Img, S.Count);
        S.Img[S.Count - 1] := Im;
        SetLength(Im.Pal, 0);
      end
      else
        S.Unknown := True;
      P := Min(P + N, Length(B));
    end
    else
    begin
      if Op = $8201 then S.Unknown := True;
      if Op = $1A then Fore := PictRgb(B, P);
      if Op = $1B then Back := PictRgb(B, P);
      if PictDraws(Op) and not QT then S.Vector := True;
      N := PictOpLen(B, Op, P);
      if N < 0 then
        Done := True
      else
        P := P + Min(N, Length(B) - Min(P, Length(B)) + 2);
    end;
  end;
end;

// PackBits: ALen bajtow od AFrom do ARow; jednostka AUnit bajtow (1, w obrazach
// 16-bitowych 2). Bajt 128 nic nie znaczy. Wynik: liczba bajtow w ARow.
function PictUnpack(const B: TBytes; AFrom, ALen, AUnit, ACap: Integer;
  const ARow: TBytes): Integer;
var
  P, E, F, I, K: Integer;
begin
  Result := 0;
  P := AFrom;
  E := Min(AFrom + ALen, Length(B));
  while P < E do
  begin
    F := B[P];
    P := P + 1;
    if F < 128 then
    begin
      K := Min((F + 1) * AUnit, Min(E - P, ACap - Result));
      for I := 0 to K - 1 do
        ARow[Result + I] := B[P + I];
      Result := Result + K;
      P := P + (F + 1) * AUnit;
    end
    else if F > 128 then
    begin
      if P + AUnit > E then Exit;
      K := Min((257 - F) * AUnit, ACap - Result);
      for I := 0 to K - 1 do
        ARow[Result + I] := B[P + (I mod AUnit)];
      Result := Result + K;
      P := P + AUnit;
    end;
  end;
end;

// Caly raster -> BGR od gory, W * 3 bajtow na wiersz. Czego brakuje w ucietym
// pliku, zostaje biale.
function PictDecode(const B: TBytes; const AImg: TPictImage): TBytes;
var
  X, Y, P, N, D, V, W, Cap, Got, Plane, First: Integer;
  Row: TBytes;
begin
  W := AImg.W;
  SetLength(Result, W * AImg.H * 3);
  for X := 0 to Length(Result) - 1 do
    Result[X] := 255;
  Cap := Max(AImg.RowBytes, W * 4) + 4;
  SetLength(Row, Cap);
  P := AImg.DataPos;
  for Y := 0 to AImg.H - 1 do
  begin
    if P >= AImg.DataEnd then Exit;
    if (AImg.PackType = 1) or (AImg.PackType = 2) then
    begin
      Got := Min(AImg.RowBytes, AImg.DataEnd - P);
      for X := 0 to Got - 1 do
        Row[X] := B[P + X];
      P := P + AImg.RowBytes;
    end
    else
    begin
      if AImg.RowBytes > 250 then
      begin
        N := PictU16(B, P);
        P := P + 2;
      end
      else
      begin
        N := PictU8(B, P);
        P := P + 1;
      end;
      if AImg.PackType = 3 then
        Got := PictUnpack(B, P, N, 2, Cap, Row)
      else
        Got := PictUnpack(B, P, N, 1, Cap, Row);
      P := P + N;
    end;

    D := Y * W * 3;
    if AImg.PixSize <= 8 then
    begin
      N := 8 div AImg.PixSize;   // pikseli w bajcie
      for X := 0 to Min(W, Got * N) - 1 do
      begin
        V := (Row[X div N] shr ((N - 1 - (X mod N)) * AImg.PixSize)) and
          ((1 shl AImg.PixSize) - 1);
        V := AImg.Pal[V];
        Result[D] := V and 255;
        Result[D + 1] := (V shr 8) and 255;
        Result[D + 2] := (V shr 16) and 255;
        D := D + 3;
      end;
    end
    else if AImg.PixSize = 16 then
    begin
      for X := 0 to Min(W, Got div 2) - 1 do
      begin
        V := Row[2 * X] * 256 + Row[2 * X + 1];
        N := V and 31;
        Result[D] := N * 8 + N div 4;
        N := (V shr 5) and 31;
        Result[D + 1] := N * 8 + N div 4;
        N := (V shr 10) and 31;
        Result[D + 2] := N * 8 + N div 4;
        D := D + 3;
      end;
    end
    else if AImg.PackType <= 2 then
    begin
      N := 5 - AImg.PackType;   // 4 albo 3 bajty na piksel
      First := N - 3;
      for X := 0 to Min(W, Got div N) - 1 do
      begin
        Result[D] := Row[N * X + First + 2];
        Result[D + 1] := Row[N * X + First + 1];
        Result[D + 2] := Row[N * X + First];
        D := D + 3;
      end;
    end
    else
    begin
      // wiersz to kolejno same R, same G i same B; przy czterech skladowych
      // pierwsza (alfa) jest pomijana
      N := 3;
      if AImg.CmpCount = 4 then N := 4;
      Plane := W;
      if Got >= N * (AImg.RowBytes div 4) then
        Plane := AImg.RowBytes div 4;
      First := (N - 3) * Plane;
      if Got >= First + 2 * Plane + W then
        for X := 0 to W - 1 do
        begin
          Result[D] := Row[First + 2 * Plane + X];
          Result[D + 1] := Row[First + Plane + X];
          Result[D + 2] := Row[First + X];
          D := D + 3;
        end;
    end;
  end;
end;

// Rozmiar wyniku i miejsce kazdego obrazu na nim (Dst* w pikselach wyniku).
// Ramka bywa podana w punktach (72 na cal), a obraz ma wiecej pikseli - wynik
// jest zawsze w pikselach obrazu.
procedure PictLayout(var S: TPictScan; var AW, AH: Integer);
var
  I, W, H, Best: Integer;
  Area, BestArea, SX, SY: Double;
  Strips: Boolean;
begin
  W := S.Img[0].SrcR - S.Img[0].SrcL;
  // jeden obraz albo pasy jeden pod drugim: piksele bez zadnego skalowania
  Strips := True;
  for I := 1 to S.Count - 1 do
    if (S.Img[I].DstL <> S.Img[0].DstL) or (S.Img[I].DstR <> S.Img[0].DstR) or
       (S.Img[I].SrcR - S.Img[I].SrcL <> W) or
       (Abs(S.Img[I].DstT - S.Img[I - 1].DstB) > 1) then
      Strips := False;
  if Strips then
  begin
    H := 0;
    for I := 0 to S.Count - 1 do
    begin
      S.Img[I].DstL := 0;
      S.Img[I].DstR := W;
      S.Img[I].DstT := H;
      H := H + S.Img[I].SrcB - S.Img[I].SrcT;
      S.Img[I].DstB := H;
    end;
    AW := W;
    AH := H;
    Exit;
  end;

  // kilka obrazow obok siebie: skala najwiekszego z nich
  Best := 0;
  BestArea := -1;
  for I := 0 to S.Count - 1 do
  begin
    Area := (S.Img[I].DstR - S.Img[I].DstL) * 1.0 * (S.Img[I].DstB - S.Img[I].DstT);
    if (S.Img[I].DstR > S.Img[I].DstL) and (S.Img[I].DstB > S.Img[I].DstT) and
       (Area > BestArea) then
    begin
      BestArea := Area;
      Best := I;
    end;
  end;
  SX := 1;
  SY := 1;
  if BestArea > 0 then
  begin
    SX := (S.Img[Best].SrcR - S.Img[Best].SrcL) / (S.Img[Best].DstR - S.Img[Best].DstL);
    SY := (S.Img[Best].SrcB - S.Img[Best].SrcT) / (S.Img[Best].DstB - S.Img[Best].DstT);
  end;
  AW := Round((S.FrmR - S.FrmL) * SX);
  AH := Round((S.FrmB - S.FrmT) * SY);
  for I := 0 to S.Count - 1 do
  begin
    S.Img[I].DstL := Round((S.Img[I].DstL - S.FrmL) * SX);
    S.Img[I].DstR := Round((S.Img[I].DstR - S.FrmL) * SX);
    S.Img[I].DstT := Round((S.Img[I].DstT - S.FrmT) * SY);
    S.Img[I].DstB := Round((S.Img[I].DstB - S.FrmT) * SY);
  end;
end;

// Obraz APix (BGR, AImg.W x AImg.H) na wynik AOut (AW x AH, BGR od gory).
procedure PictPlace(const APix: TBytes; const AImg: TPictImage;
  const AOut: TBytes; AW, AH: Integer);
var
  X, Y, SX, SY, SW, SH, DW, DH, P, D: Integer;
begin
  SW := AImg.SrcR - AImg.SrcL;
  SH := AImg.SrcB - AImg.SrcT;
  DW := AImg.DstR - AImg.DstL;
  DH := AImg.DstB - AImg.DstT;
  if (DW <= 0) or (DH <= 0) then Exit;
  for Y := Max(0, AImg.DstT) to Min(AH, AImg.DstB) - 1 do
  begin
    SY := Y - AImg.DstT;
    if DH <> SH then
      SY := Trunc((SY + 0.5) * SH / DH);
    D := (Y * AW + Max(0, AImg.DstL)) * 3;
    for X := Max(0, AImg.DstL) to Min(AW, AImg.DstR) - 1 do
    begin
      SX := X - AImg.DstL;
      if DW <> SW then
        SX := Trunc((SX + 0.5) * SW / DW);
      P := ((AImg.SrcT + SY) * AImg.W + AImg.SrcL + SX) * 3;
      AOut[D] := APix[P];
      AOut[D + 1] := APix[P + 1];
      AOut[D + 2] := APix[P + 2];
      D := D + 3;
    end;
  end;
end;
// PICT-CORE-END

function IsPictFile(const APath: string): Boolean;
var
  FS: TFileStream;
  B: TBytes;
begin
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      SetLength(B, 526);
      SetLength(B, FS.Read(B[0], 526));
    finally
      FS.Free;
    end;
    Result := PictStart(B) >= 0;
  except
    on EStreamError do
      Result := False;   // brak dostepu zglosi samo wczytanie
  end;
end;

function ReadPictBytes(const APath: string): TBytes;
var
  FS: TFileStream;
begin
  Result := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    if (FS.Size < 16) or (FS.Size > cPictMaxFile) then Exit;
    SetLength(Result, FS.Size);
    FS.ReadBuffer(Result[0], Length(Result));
  finally
    FS.Free;
  end;
end;

// JPEG -> BGR od gory; wymiary i wycinek w AImg z samego obrazu.
function PictDecodeJpeg(const B: TBytes; const AImg: TPictImage): TBytes;
var
  Mem: TMemoryStream;
  Jpg: TJPEGImage;
  Bmp: TBitmap;
  Y: Integer;
begin
  Bmp := nil;
  Jpg := nil;
  Mem := TMemoryStream.Create;
  try
    Mem.WriteBuffer(B[AImg.DataPos], AImg.DataEnd - AImg.DataPos);
    Mem.Position := 0;
    Jpg := TJPEGImage.Create;
    Jpg.LoadFromStream(Mem);
    Bmp := TBitmap.Create;
    Bmp.Assign(Jpg);
    Bmp.PixelFormat := pf24bit;
    if (Bmp.Width <> AImg.W) or (Bmp.Height <> AImg.H) then
      raise EInvalidGraphic.Create('PICT JPEG');
    SetLength(Result, AImg.W * AImg.H * 3);
    for Y := 0 to AImg.H - 1 do
      Move(Bmp.ScanLine[Y]^, Result[Y * AImg.W * 3], AImg.W * 3);
  finally
    Bmp.Free;
    Jpg.Free;
    Mem.Free;
  end;
end;

function LoadPict(const APath: string): TBitmap;
var
  B, Pix, Canvas: TBytes;
  S: TPictScan;
  I, W, H, Y: Integer;
  Bmp: TBitmap;
begin
  Result := nil;
  try
    B := ReadPictBytes(APath);
    PictScanFile(B, S);
    if not S.Valid then Exit;
    if S.Vector or S.Unknown or (S.Count = 0) then
      raise EPictUnsupported.Create(
        T('This PICT file cannot be opened because it contains a vector drawing or an unsupported type of image.'));
    PictLayout(S, W, H);
    if (W <= 0) or (H <= 0) or (Int64(W) * H > cPictMaxPixels) then Exit;
    SetLength(Canvas, W * H * 3);
    FillChar(Canvas[0], Length(Canvas), 255);
    for I := 0 to S.Count - 1 do
    begin
      if Int64(S.Img[I].W) * S.Img[I].H > cPictMaxPixels then Exit;
      if S.Img[I].Jpeg then
        Pix := PictDecodeJpeg(B, S.Img[I])
      else
        Pix := PictDecode(B, S.Img[I]);
      PictPlace(Pix, S.Img[I], Canvas, W, H);
    end;

    Bmp := TBitmap.Create;
    try
      Bmp.PixelFormat := pf24bit;
      Bmp.SetSize(W, H);
      for Y := 0 to H - 1 do
        Move(Canvas[Y * W * 3], Bmp.ScanLine[Y]^, W * 3);
    except
      Bmp.Free;
      raise;
    end;
    Result := Bmp;
  except
    on EPictUnsupported do
      raise;
    on Exception do
      Result := nil;
  end;
end;

function ReadPictHeader(const APath: string; out AHdr: TPictHeader): Boolean;
var
  B: TBytes;
  S: TPictScan;
  I, W, H, C: Integer;
begin
  Result := False;
  AHdr := Default(TPictHeader);
  if not IsPictFile(APath) then Exit;
  try
    B := ReadPictBytes(APath);
    PictScanFile(B, S);
    if not S.Valid or S.Vector or S.Unknown or (S.Count = 0) then Exit;
    AHdr.Jpeg := S.Img[0].Jpeg;
    AHdr.PackBits := not AHdr.Jpeg and (S.Img[0].PackType <> 1) and
      (S.Img[0].PackType <> 2);
    AHdr.BitDepth := S.Img[0].PixSize;
    if (AHdr.BitDepth = 32) and (S.Img[0].CmpCount <> 4) then
      AHdr.BitDepth := 24;
    AHdr.Colors := S.Img[0].Colors;
    AHdr.Gray := AHdr.Jpeg and (AHdr.BitDepth = 8);
    if AHdr.Colors > 0 then
    begin
      AHdr.Gray := True;
      for I := 0 to Length(S.Img[0].Pal) - 1 do
      begin
        C := S.Img[0].Pal[I];
        if ((C and 255) <> ((C shr 8) and 255)) or ((C and 255) <> (C shr 16)) then
          AHdr.Gray := False;
      end;
    end;
    if (S.Img[0].Res >= 50) and (S.Img[0].Res <= 2400) then
      AHdr.Dpi := S.Img[0].Res;
    PictLayout(S, W, H);
    AHdr.Width := W;
    AHdr.Height := H;
    Result := (W > 0) and (H > 0);
  except
    Result := False;
  end;
end;

end.
