unit uPcdPcx;

// Odczyt Kodak Photo CD (*.pcd) i PCX (*.pcx, *.pcc) - wlasne czytniki,
// 2026-12-19 (wczesniej przez GraphicEx, usunieta).
//
// PCX (ZSoft): naglowek 128 bajtow, kompresja RLE (bajt >= $C0 to licznik
// w 6 dolnych bitach, nastepny bajt to wartosc). Wiersz = NPlanes * BytesPerLine
// bajtow, wymiary z okna Xmin/Ymin/Xmax/Ymax. Obslugiwane: 1 bit x 1-4 plaszczyzny
// (czern-biel albo 16 kolorow EGA), 4 bity x 1, 8 bitow x 1 (paleta 256 kolorow
// za bajtem $0C na koncu pliku) oraz 8 bitow x 3 lub 4 (RGB, czwarta pomijana).
//
// Photo CD: obraz BASE 768x512 (bez kompresji) i dwa wieksze poziomy, 1536x1024
// oraz 3072x2048, zapisane jako roznice wzgledem powiekszonego mniejszego obrazu
// (kod Huffmana, opis przy PcdAddDeltas). Czytany jest najwiekszy poziom, ktory
// jest w pliku w calosci. 6144x4096 (Pro Photo CD) lezy na plycie w osobnych
// plikach i nie jest czytane.
// "PCD" pod $800, obrot w bajcie $0E02 (bity 0-1: 1 = 90 st. w lewo, 3 = 90 st.
// w prawo, 0 i 2 bez obrotu). Dane od $30000: grupy po dwa wiersze Y (768 B),
// wiersz C1 i wiersz C2 (po 384 B) - chrominancja co druga kolumna i co drugi
// wiersz, w wierszach i kolumnach nieparzystych usredniana jak w ImageMagick.
// Photo YCC -> RGB stalymi Kodaka (Y * 1.3584, C1 - 156, C2 - 137), potem
// krzywa jasnosci Kodaka (PcdToBgr). Bez profilu ICC.

interface

uses
  Vcl.Graphics;

type
  // Naglowek PCX albo Photo CD dla okna informacji, bez dekodowania obrazu.
  TPcdPcxHeader = record
    IsPcd: Boolean;
    Width, Height: Integer;  // Photo CD: po obrocie
    BitDepth: Integer;       // bity na piksel w pliku
    Colors: Integer;         // liczba kolorow palety, 0 - pelny kolor
    Gray: Boolean;           // odcienie szarosci (paleta albo jej brak)
    RLE: Boolean;
    Huffman: Boolean;        // Photo CD: jest obraz wiekszy niz 768x512
    Dpi: Integer;            // PCX z naglowka; 0 - brak, rozne osie albo poza 50..2400
  end;

// nil, gdy pliku nie da sie odczytac. Wynik pf24bit, zwalnia wolajacy.
// APreview: z Photo CD tylko obraz 768x512, do miniatury.
function LoadPcdPcx(const APath: string; APreview: Boolean = False): TBitmap;

// False, gdy plik nie jest PCX ani Photo CD (rozszerzenie i naglowek).
function ReadPcdPcxHeader(const APath: string; out AHdr: TPcdPcxHeader): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils;

type
  TPcdTable = TArray<Integer>;

const
  cPcdSigOfs  = $800;
  cPcdRotOfs  = $0E02;
  cPcdBaseOfs = $30000;
  cPcdW       = 768;
  cPcdH       = 512;
  cPcdHalfW   = cPcdW div 2;
  cPcdHalfH   = cPcdH div 2;
  cPcdBaseLen = cPcdW * cPcdH + 2 * cPcdHalfW * cPcdHalfH;
  cPcdSector  = 2048;
  cPcdTable1  = 388;   // 1536x1024: sektor tablicy kodow i poczatek danych
  cPcdData1   = 389;
  cPcdTable2  = 12;    // 3072x2048: to samo, liczone od konca poziomu 1536x1024
  cPcdData2   = 14;
  cPcdMaxFile = 64 * 1024 * 1024;

  // Krzywa jasnosci Kodaka, ta sama dla R, G i B: jasnosc z pliku (255 = biel,
  // swiatla do 346) i wynik * 10; miedzy punktami liniowo. Wyznaczona 2026-12-26
  // z 12 zdjec zapisanych w PaintShop Pro 2020 (biblioteka Kodaka PCDLIB32 3.0),
  // zgodnosc do 4 poziomow z 255.
  cPcdCurveN = 26;
  cPcdCurveIn: array[0..cPcdCurveN - 1] of Integer = (
    0, 20, 40, 60, 80, 100, 120, 140, 160, 180, 200, 220, 240,
    250, 260, 265, 270, 275, 280, 285, 290, 295, 300, 310, 320, 330);
  cPcdCurveOut: array[0..cPcdCurveN - 1] of Integer = (
    20, 222, 416, 598, 779, 959, 1133, 1308, 1477, 1649, 1822, 1998, 2166,
    2247, 2326, 2358, 2391, 2420, 2447, 2467, 2487, 2500, 2510, 2530, 2540, 2550);

  // domyslna paleta EGA dla 16-kolorowych PCX bez palety w naglowku
  cPcxEgaPal: array[0..15] of Cardinal = (
    $000000, $0000AA, $00AA00, $00AAAA, $AA0000, $AA00AA, $AA5500, $AAAAAA,
    $555555, $5555FF, $55FF55, $55FFFF, $FF5555, $FF55FF, $FFFF55, $FFFFFF);

// Chrominancja w punkcie (X, Y) obrazu pelnej rozdzielczosci: probki lezace
// na parzystych kolumnach i wierszach, posrednie usredniane (jak ImageMagick).
function PcdChroma(const C: TBytes; X, Y, AHalfW, AHalfH: Integer): Integer; inline;
var
  X0, X1, Y0, Y1: Integer;
begin
  X0 := X shr 1;
  Y0 := Y shr 1;
  if Odd(X) and (X0 + 1 < AHalfW) then X1 := X0 + 1 else X1 := X0;
  if Odd(Y) and (Y0 + 1 < AHalfH) then Y1 := Y0 + 1 else Y1 := Y0;
  Result := (C[Y0 * AHalfW + X0] + C[Y0 * AHalfW + X1] +
             C[Y1 * AHalfW + X0] + C[Y1 * AHalfW + X1] + 2) shr 2;
end;

// Najwieksza rozdzielczosc zapisana w calosci: 0 = 768x512, 1 = 1536x1024,
// 2 = 3072x2048. Bajt $0E02, bity 2-3: najwieksza rozdzielczosc; $0E03 i $0E05:
// sektor, na ktorym konczy sie poziom 1 i 2. Plik uciety - nizszy poziom.
function PcdLevel(const AHdr: array of Byte; ASize: Int64): Integer;
var
  Lev, Stop1, Stop2: Integer;
begin
  Result := 0;
  Lev := (AHdr[cPcdRotOfs] shr 2) and 3;
  Stop1 := (AHdr[cPcdRotOfs + 1] shl 8) or AHdr[cPcdRotOfs + 2];
  Stop2 := (AHdr[cPcdRotOfs + 3] shl 8) or AHdr[cPcdRotOfs + 4];
  if (Lev < 1) or (Stop1 <= cPcdData1) or
     (ASize <= Int64(Stop1 - 1) * cPcdSector) then Exit;
  Result := 1;
  if (Lev < 2) or (Stop2 <= Stop1 + cPcdData2) or
     (ASize <= Int64(Stop2 - 1) * cPcdSector) then Exit;
  Result := 2;
end;

// PCD-CORE-BEGIN
// Tablica kodow Huffmana spod APos (liczba kodow - 1, potem po 4 bajty: dlugosc
// - 1, kod do lewej w 16 bitach, roznica) rozwinieta na 65536 wejsc: dlugosc
// * 256 + roznica, 0 - kod nieznany. APos przechodzi za tablice.
function PcdReadTable(const ABuf: TBytes; var APos: Integer; out ATab: TPcdTable): Boolean;
var
  I, N, Len, Code, First, Cnt: Integer;
begin
  Result := False;
  SetLength(ATab, 65536);
  for I := 0 to 65535 do
    ATab[I] := 0;
  if APos + 1025 > Length(ABuf) then Exit;
  N := ABuf[APos] + 1;
  Inc(APos);
  for I := 1 to N do
  begin
    Len := ABuf[APos] + 1;
    Code := ABuf[APos + 1] * 256 + ABuf[APos + 2];
    if Len > 16 then Exit;
    Cnt := 1 shl (16 - Len);
    First := (Code div Cnt) * Cnt;
    for Code := First to First + Cnt - 1 do
      ATab[Code] := Len * 256 + ABuf[APos + 3];
    Inc(APos, 4);
  end;
  Result := True;
end;

// 25 lub wiecej bitow od pozycji APos (w bitach), dosunietych do lewej.
// Bufor ma na koncu zapas zer.
function PcdPeek(const ABuf: TBytes; APos: Integer): Cardinal; inline;
var
  B: Integer;
begin
  B := APos shr 3;
  Result := ((Cardinal(ABuf[B]) shl 24) or (Cardinal(ABuf[B + 1]) shl 16) or
             (Cardinal(ABuf[B + 2]) shl 8) or Cardinal(ABuf[B + 3])) shl (APos and 7);
end;

// Dodaje do wiersza roznice zapisane od pozycji APos.
procedure PcdAddRow(const ABuf: TBytes; const ATab: TPcdTable; var APos: Integer;
  AEnd: Integer; const APlane: TBytes; AOfs, ACount: Integer);
var
  I, E, V: Integer;
begin
  for I := AOfs to AOfs + ACount - 1 do
  begin
    if APos >= AEnd then Exit;
    E := ATab[PcdPeek(ABuf, APos) shr 16];
    if E = 0 then Exit;   // znacznik nastepnego wiersza albo uszkodzenie
    Inc(APos, E shr 8);
    V := E and 255;
    if V > 127 then V := V - 256;
    V := APlane[I] + V;
    if V < 0 then V := 0;
    if V > 255 then V := 255;
    APlane[I] := V;
  end;
end;

// Roznice jednego poziomu: wiersze poprzedzone znacznikiem $FFFFFE (24 bity)
// i naglowkiem 16 bitow: plan (2 bity: 0 = Y, 2 = C1, 3 = C2), numer wiersza
// w pelnej rozdzielczosci (13 bitow), 1 bit wolny. Numer wiersza rowny
// wysokosci konczy dane.
// Wiersz uszkodzony zostaje wygladzony z mniejszego obrazu.
procedure PcdAddDeltas(const ABuf: TBytes; AFrom, AEnd, AW, AH: Integer;
  const ATabY, ATabC1, ATabC2: TPcdTable; AChroma: Boolean;
  const AY, AC1, AC2: TBytes);
var
  Pos, EndBit, Plane, Row: Integer;
  H: Cardinal;
begin
  Pos := AFrom * 8;
  EndBit := AEnd * 8;
  while Pos < EndBit do
  begin
    H := PcdPeek(ABuf, Pos);
    if (H shr 8) <> $FFFFFE then
    begin
      if H = 0 then
        Inc(Pos, 8)   // zera miedzy wierszami
      else
        Inc(Pos);
      Continue;
    end;
    Inc(Pos, 24);
    H := PcdPeek(ABuf, Pos);
    Inc(Pos, 16);
    Plane := Integer(H shr 30);
    Row := Integer((H shr 17) and $1FFF);
    if Row = AH then Exit;
    if Row > AH then Continue;
    if Plane = 0 then
      PcdAddRow(ABuf, ATabY, Pos, EndBit, AY, Row * AW, AW)
    else if AChroma and (Plane = 2) then
      PcdAddRow(ABuf, ATabC1, Pos, EndBit, AC1, (Row div 2) * (AW div 2), AW div 2)
    else if AChroma and (Plane = 3) then
      PcdAddRow(ABuf, ATabC2, Pos, EndBit, AC2, (Row div 2) * (AW div 2), AW div 2);
  end;
end;

// Dwa razy wiekszy obraz: probki na parzystych kolumnach i wierszach,
// posrednie usredniane, jak w ImageMagick; do tego obrazu dodaje sie roznice.
function PcdUpsample(const ASrc: TBytes; AW, AH: Integer): TBytes;
var
  X, Y, S, S2, D, X1, DW: Integer;
begin
  DW := 2 * AW;
  SetLength(Result, 4 * AW * AH);
  for Y := 0 to AH - 1 do
  begin
    S := Y * AW;
    S2 := S;
    if Y < AH - 1 then S2 := S + AW;
    D := 2 * Y * DW;
    for X := 0 to AW - 1 do
    begin
      X1 := X;
      if X < AW - 1 then X1 := X + 1;
      Result[D] := ASrc[S + X];
      Result[D + 1] := (ASrc[S + X] + ASrc[S + X1] + 1) shr 1;
      Result[D + DW] := (ASrc[S + X] + ASrc[S2 + X] + 1) shr 1;
      Result[D + DW + 1] := (ASrc[S + X] + ASrc[S + X1] +
                             ASrc[S2 + X] + ASrc[S2 + X1] + 2) shr 2;
      Inc(D, 2);
    end;
  end;
end;

// Photo YCC -> BGR. Kodak zapisuje swiatla jasniejsze niz biel (do 346 przy
// bieli 255); krzywa miesci je w 0..255, zamiast obcinac.
function PcdToBgr(const AY, AC1, AC2: TBytes; AW, AH: Integer): TBytes;
var
  X, Y, I, D, K, L, C1, C2, M: Integer;
  TabL, TabB, TabG1, TabG2, TabR: TArray<Integer>;
  Lut: TBytes;
begin
  SetLength(TabL, 256);
  SetLength(TabB, 256);
  SetLength(TabG1, 256);
  SetLength(TabG2, 256);
  SetLength(TabR, 256);
  for I := 0 to 255 do
  begin
    // staly przecinek 20 bitow; przesuniecie o 1024, zeby suma byla dodatnia
    TabL[I] := Round(1.3584 * I * 1048576) + 1024 * 1048576 + 524288;
    TabB[I] := Round(2.2179 * (I - 156) * 1048576);
    TabG1[I] := Round(0.4302726 * (I - 156) * 1048576);
    TabG2[I] := Round(0.9271435 * (I - 137) * 1048576);
    TabR[I] := Round(1.8215 * (I - 137) * 1048576);
  end;

  SetLength(Lut, 2048);
  K := 0;
  for I := 0 to 2047 do
  begin
    M := I - 1024;
    if M < 0 then M := 0;
    if M > cPcdCurveIn[cPcdCurveN - 1] then M := cPcdCurveIn[cPcdCurveN - 1];
    while (K < cPcdCurveN - 2) and (M > cPcdCurveIn[K + 1]) do
      Inc(K);
    Lut[I] := Round((cPcdCurveOut[K] + (cPcdCurveOut[K + 1] - cPcdCurveOut[K]) *
      (M - cPcdCurveIn[K]) / (cPcdCurveIn[K + 1] - cPcdCurveIn[K])) / 10);
  end;

  SetLength(Result, AW * AH * 3);
  I := 0;
  D := 0;
  for Y := 0 to AH - 1 do
    for X := 0 to AW - 1 do
    begin
      L := TabL[AY[I]];
      C1 := PcdChroma(AC1, X, Y, AW div 2, AH div 2);
      C2 := PcdChroma(AC2, X, Y, AW div 2, AH div 2);
      Result[D] := Lut[(L + TabB[C1]) shr 20];                   // B
      Result[D + 1] := Lut[(L - TabG1[C1] - TabG2[C2]) shr 20];  // G
      Result[D + 2] := Lut[(L + TabR[C2]) shr 20];               // R
      Inc(D, 3);
      Inc(I);
    end;
end;

// Caly plik ABuf (z zapasem 8 zer) -> BGR bez obrotu; ALevel jak w PcdLevel.
function PcdDecode(const ABuf: TBytes; ALevel, AStop1, AStop2: Integer;
  out AW, AH: Integer): TBytes;
var
  I, J, Y: Integer;
  Lum, C1, C2: TBytes;
  TabY, TabC1, TabC2: TPcdTable;
begin
  // obraz Base: grupy Y, Y, C1 (pol szerokosci), C2 (pol szerokosci)
  SetLength(Lum, cPcdW * cPcdH);
  SetLength(C1, cPcdHalfW * cPcdHalfH);
  SetLength(C2, cPcdHalfW * cPcdHalfH);
  I := cPcdBaseOfs;
  for Y := 0 to cPcdHalfH - 1 do
  begin
    for J := 0 to 2 * cPcdW - 1 do
      Lum[2 * Y * cPcdW + J] := ABuf[I + J];
    Inc(I, 2 * cPcdW);
    for J := 0 to cPcdHalfW - 1 do
    begin
      C1[Y * cPcdHalfW + J] := ABuf[I + J];
      C2[Y * cPcdHalfW + J] := ABuf[I + cPcdHalfW + J];
    end;
    Inc(I, cPcdW);
  end;
  AW := cPcdW;
  AH := cPcdH;

  if ALevel >= 1 then
  begin
    I := cPcdTable1 * cPcdSector;
    if PcdReadTable(ABuf, I, TabY) then
    begin
      Lum := PcdUpsample(Lum, AW, AH);
      C1 := PcdUpsample(C1, AW div 2, AH div 2);
      C2 := PcdUpsample(C2, AW div 2, AH div 2);
      AW := AW * 2;
      AH := AH * 2;
      // ten poziom ma roznice tylko dla jasnosci
      PcdAddDeltas(ABuf, cPcdData1 * cPcdSector, AStop1 * cPcdSector, AW, AH,
        TabY, TabY, TabY, False, Lum, C1, C2);
    end
    else
      ALevel := 0;
  end;

  if ALevel >= 2 then
  begin
    I := (AStop1 + cPcdTable2) * cPcdSector;
    if PcdReadTable(ABuf, I, TabY) and PcdReadTable(ABuf, I, TabC1) and
       PcdReadTable(ABuf, I, TabC2) then
    begin
      Lum := PcdUpsample(Lum, AW, AH);
      C1 := PcdUpsample(C1, AW div 2, AH div 2);
      C2 := PcdUpsample(C2, AW div 2, AH div 2);
      AW := AW * 2;
      AH := AH * 2;
      PcdAddDeltas(ABuf, (AStop1 + cPcdData2) * cPcdSector, AStop2 * cPcdSector,
        AW, AH, TabY, TabC1, TabC2, True, Lum, C1, C2);
    end;
  end;

  Result := PcdToBgr(Lum, C1, C2, AW, AH);
end;
// PCD-CORE-END

function LoadPcd(const APath: string; APreview: Boolean): TBitmap;
var
  FS: TFileStream;
  Buf, Bgr: TBytes;
  Size: Int64;
  Rot, Level, Stop1, Stop2, X, Y, DX, DY, W, H: Integer;
  Rows: array of PByte;
  P, Q: PByte;
  Bmp: TBitmap;
begin
  Result := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    Size := FS.Size;
    if (Size < cPcdBaseOfs + cPcdBaseLen) or (Size > cPcdMaxFile) then Exit;
    // podglad: wystarczy poczatek pliku z obrazem 768x512
    if APreview then Size := cPcdBaseOfs + cPcdBaseLen;
    SetLength(Buf, Size + 8);   // SetLength zeruje nowa tablice
    FS.ReadBuffer(Buf[0], Integer(Size));
  finally
    FS.Free;
  end;
  if (Buf[cPcdSigOfs] <> Ord('P')) or (Buf[cPcdSigOfs + 1] <> Ord('C')) or
     (Buf[cPcdSigOfs + 2] <> Ord('D')) then Exit;
  Rot := Buf[cPcdRotOfs] and 3;
  Level := PcdLevel(Buf, Size);
  Stop1 := (Buf[cPcdRotOfs + 1] shl 8) or Buf[cPcdRotOfs + 2];
  Stop2 := (Buf[cPcdRotOfs + 3] shl 8) or Buf[cPcdRotOfs + 4];
  // ostatni sektor bywa niepelny
  if Int64(Stop1) * cPcdSector > Size then Stop1 := Integer(Size div cPcdSector);
  if Int64(Stop2) * cPcdSector > Size then Stop2 := Integer(Size div cPcdSector);
  Bgr := PcdDecode(Buf, Level, Stop1, Stop2, W, H);

  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    if (Rot = 1) or (Rot = 3) then
      Bmp.SetSize(H, W)
    else
      Bmp.SetSize(W, H);
    SetLength(Rows, Bmp.Height);
    for Y := 0 to Bmp.Height - 1 do
      Rows[Y] := PByte(Bmp.ScanLine[Y]);
    Q := @Bgr[0];
    for Y := 0 to H - 1 do
      if (Rot = 1) or (Rot = 3) then
        for X := 0 to W - 1 do
        begin
          if Rot = 1 then
          begin
            DX := Y;           // 90 st. w lewo
            DY := W - 1 - X;
          end
          else
          begin
            DX := H - 1 - Y;   // 90 st. w prawo
            DY := X;
          end;
          P := Rows[DY] + DX * 3;
          P[0] := Q[0];
          P[1] := Q[1];
          P[2] := Q[2];
          Inc(Q, 3);
        end
      else
      begin
        Move(Q^, Rows[Y]^, W * 3);
        Inc(Q, W * 3);
      end;
  except
    Bmp.Free;
    raise;
  end;
  Result := Bmp;
end;

function LoadPcx(const APath: string): TBitmap;
var
  Buf, Raw: TBytes;
  Len, Bpp, NPlanes, Bpl, LineLen, W, H, Limit, Pos, I, Cnt, X, Y, Pl, Idx: Integer;
  Total: Int64;
  RLE: Boolean;
  B, V: Byte;
  Pal: array[0..255] of Cardinal;
  Line, P: PByte;
  Bmp: TBitmap;

  function W16(AOfs: Integer): Integer;
  begin
    Result := Buf[AOfs] or (Buf[AOfs + 1] shl 8);
  end;

begin
  Result := nil;
  Buf := TFile.ReadAllBytes(APath);
  Len := Length(Buf);
  if (Len < 128) or (Buf[0] <> $0A) or (Buf[2] > 1) then Exit;
  RLE := Buf[2] = 1;
  Bpp := Buf[3];
  NPlanes := Buf[65];
  Bpl := W16(66);
  W := W16(8) - W16(4) + 1;
  H := W16(10) - W16(6) + 1;
  if (W <= 0) or (H <= 0) or (NPlanes = 0) then Exit;
  if not (((Bpp = 1) and (NPlanes <= 4)) or ((Bpp = 4) and (NPlanes = 1)) or
          ((Bpp = 8) and (NPlanes in [1, 3, 4]))) then Exit;
  if Int64(Bpl) * 8 < Int64(W) * Bpp then Exit;
  LineLen := Bpl * NPlanes;
  Total := Int64(LineLen) * H;
  if Total > 1 shl 30 then Exit;

  // paleta
  Limit := Len;
  if (Bpp = 8) and (NPlanes = 1) then
  begin
    if (Len >= 128 + 769) and (Buf[Len - 769] = $0C) then
    begin
      Limit := Len - 769;
      for I := 0 to 255 do
        Pal[I] := (Cardinal(Buf[Limit + 1 + I * 3]) shl 16) or
                  (Cardinal(Buf[Limit + 2 + I * 3]) shl 8) or Buf[Limit + 3 + I * 3];
    end
    else
      for I := 0 to 255 do
        Pal[I] := Cardinal(I) * $010101;   // bez palety: odcienie szarosci
  end
  else if (Bpp = 1) and (NPlanes = 1) then
  begin
    Pal[0] := $000000;
    Pal[1] := $FFFFFF;
  end
  else if Bpp < 8 then
  begin
    // 16 kolorow: paleta z naglowka (bajty 16..63), w wersji 3 albo pusta - EGA
    V := 0;
    for I := 16 to 63 do
      V := V or Buf[I];
    for I := 0 to 15 do
      if (Buf[1] = 3) or (V = 0) then
        Pal[I] := cPcxEgaPal[I]
      else
        Pal[I] := (Cardinal(Buf[16 + I * 3]) shl 16) or
                  (Cardinal(Buf[17 + I * 3]) shl 8) or Buf[18 + I * 3];
  end;

  // dekompresja calego strumienia (serie moga przechodzic przez granice wierszy)
  SetLength(Raw, Total);
  Pos := 128;
  I := 0;
  while (I < Total) and (Pos < Limit) do
  begin
    B := Buf[Pos];
    Inc(Pos);
    if RLE and (B >= $C0) then
    begin
      if Pos >= Limit then Break;
      Cnt := B and $3F;
      V := Buf[Pos];
      Inc(Pos);
      if Cnt > Total - I then Cnt := Integer(Total - I);
      if Cnt > 0 then FillChar(Raw[I], Cnt, V);
      Inc(I, Cnt);
    end
    else
    begin
      Raw[I] := B;
      Inc(I);
    end;
  end;
  if I = 0 then Exit;

  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      Line := @Raw[Y * LineLen];
      P := PByte(Bmp.ScanLine[Y]);
      for X := 0 to W - 1 do
      begin
        if (Bpp = 8) and (NPlanes >= 3) then
        begin
          P[0] := Line[2 * Bpl + X];
          P[1] := Line[Bpl + X];
          P[2] := Line[X];
        end
        else
        begin
          if Bpp = 8 then
            Idx := Line[X]
          else if Bpp = 4 then
          begin
            if Odd(X) then Idx := Line[X shr 1] and $0F
            else Idx := Line[X shr 1] shr 4;
          end
          else
          begin
            Idx := 0;
            for Pl := 0 to NPlanes - 1 do
              Idx := Idx or (((Line[Pl * Bpl + X shr 3] shr (7 - X and 7)) and 1) shl Pl);
          end;
          P[0] := Byte(Pal[Idx]);
          P[1] := Byte(Pal[Idx] shr 8);
          P[2] := Byte(Pal[Idx] shr 16);
        end;
        Inc(P, 3);
      end;
    end;
  except
    Bmp.Free;
    raise;
  end;
  Result := Bmp;
end;

function LoadPcdPcx(const APath: string; APreview: Boolean): TBitmap;
begin
  try
    if SameText(ExtractFileExt(APath), '.pcd') then
      Result := LoadPcd(APath, APreview)
    else
      Result := LoadPcx(APath);
  except
    Result := nil;
  end;
end;

function ReadPcdPcxHeader(const APath: string; out AHdr: TPcdPcxHeader): Boolean;
var
  Ext: string;
  FS: TFileStream;
  Hdr: array[0..cPcdRotOfs + 4] of Byte;
  Tail: array[0..768] of Byte;   // $0C i paleta 256 kolorow z konca PCX
  N, Bpp, Planes, Rot, Level, I, DpiX, DpiY: Integer;
  Size: Int64;
begin
  Result := False;
  AHdr := Default(TPcdPcxHeader);
  Ext := LowerCase(ExtractFileExt(APath));
  if (Ext <> '.pcd') and (Ext <> '.pcx') and (Ext <> '.pcc') then Exit;
  FillChar(Tail, SizeOf(Tail), 0);
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      Size := FS.Size;
      N := FS.Read(Hdr, SizeOf(Hdr));
      if (Ext <> '.pcd') and (Size >= 128 + SizeOf(Tail)) then
      begin
        FS.Position := Size - SizeOf(Tail);
        FS.ReadBuffer(Tail, SizeOf(Tail));
      end;
    finally
      FS.Free;
    end;
  except
    Exit;
  end;

  if Ext = '.pcd' then
  begin
    if (N < SizeOf(Hdr)) or (Hdr[cPcdSigOfs] <> Ord('P')) or
       (Hdr[cPcdSigOfs + 1] <> Ord('C')) or (Hdr[cPcdSigOfs + 2] <> Ord('D')) then Exit;
    AHdr.IsPcd := True;
    Rot := Hdr[cPcdRotOfs] and 3;
    Level := PcdLevel(Hdr, Size);
    AHdr.Huffman := Level > 0;
    if (Rot = 1) or (Rot = 3) then
    begin
      AHdr.Width := cPcdH shl Level;
      AHdr.Height := cPcdW shl Level;
    end
    else
    begin
      AHdr.Width := cPcdW shl Level;
      AHdr.Height := cPcdH shl Level;
    end;
    AHdr.BitDepth := 24;
  end
  else
  begin
    if (N < 128) or (Hdr[0] <> $0A) then Exit;
    AHdr.Width := (Hdr[8] or (Hdr[9] shl 8)) - (Hdr[4] or (Hdr[5] shl 8)) + 1;
    AHdr.Height := (Hdr[10] or (Hdr[11] shl 8)) - (Hdr[6] or (Hdr[7] shl 8)) + 1;
    if (AHdr.Width <= 0) or (AHdr.Height <= 0) then Exit;
    Bpp := Hdr[3];
    Planes := Hdr[65];
    AHdr.RLE := Hdr[2] = 1;
    AHdr.BitDepth := Bpp * Planes;
    if (Bpp = 8) and (Planes = 1) then
    begin
      AHdr.Colors := 256;
      // bez palety na koncu czytnik daje odcienie szarosci; paleta-rampa tez
      AHdr.Gray := True;
      if Tail[0] = $0C then
        for I := 0 to 255 do
          if (Tail[1 + I * 3] <> I) or (Tail[2 + I * 3] <> I) or
             (Tail[3 + I * 3] <> I) then
          begin
            AHdr.Gray := False;
            Break;
          end;
    end
    else if (Bpp < 8) and (AHdr.BitDepth <= 8) then
      AHdr.Colors := 1 shl AHdr.BitDepth;
    DpiX := Hdr[12] or (Hdr[13] shl 8);
    DpiY := Hdr[14] or (Hdr[15] shl 8);
    if (DpiX = DpiY) and (DpiX >= 50) and (DpiX <= 2400) then
      AHdr.Dpi := DpiX;
  end;
  Result := True;
end;

end.
