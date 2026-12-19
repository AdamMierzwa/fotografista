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
// Photo CD: tylko obraz BASE 768x512 (bez kompresji), wg ImageMagick coders/pcd.c.
// "PCD" pod $800, obrot w bajcie $0E02 (bity 0-1: 1 = 90 st. w lewo, 3 = 90 st.
// w prawo, 0 i 2 bez obrotu). Dane od $30000: grupy po dwa wiersze Y (768 B),
// wiersz C1 i wiersz C2 (po 384 B) - chrominancja co druga kolumna i co drugi
// wiersz, w wierszach i kolumnach nieparzystych usredniana jak w ImageMagick.
// Photo YCC -> RGB stalymi Kodaka (Y * 1.3584, C1 - 156, C2 - 137), wynik
// przycinany do 0..255. Bez profilu ICC.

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
    Dpi: Integer;            // PCX z naglowka; 0 - brak, rozne osie albo poza 50..2400
  end;

// nil, gdy pliku nie da sie odczytac. Wynik pf24bit, zwalnia wolajacy.
function LoadPcdPcx(const APath: string): TBitmap;

// False, gdy plik nie jest PCX ani Photo CD (rozszerzenie i naglowek).
function ReadPcdPcxHeader(const APath: string; out AHdr: TPcdPcxHeader): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils;

const
  cPcdSigOfs  = $800;
  cPcdRotOfs  = $0E02;
  cPcdBaseOfs = $30000;
  cPcdW       = 768;
  cPcdH       = 512;
  cPcdHalfW   = cPcdW div 2;
  cPcdHalfH   = cPcdH div 2;
  cPcdBaseLen = cPcdW * cPcdH + 2 * cPcdHalfW * cPcdHalfH;

  // domyslna paleta EGA dla 16-kolorowych PCX bez palety w naglowku
  cPcxEgaPal: array[0..15] of Cardinal = (
    $000000, $0000AA, $00AA00, $00AAAA, $AA0000, $AA00AA, $AA5500, $AAAAAA,
    $555555, $5555FF, $55FF55, $55FFFF, $FF5555, $FF55FF, $FFFF55, $FFFFFF);

function PcdClamp(V: Integer): Byte; inline;
begin
  if V < 0 then
    Result := 0
  else if V > 255 then
    Result := 255
  else
    Result := Byte(V);
end;

// Chrominancja w punkcie (X, Y) obrazu pelnej rozdzielczosci: probki lezace
// na parzystych kolumnach i wierszach, posrednie usredniane (jak ImageMagick).
function PcdChroma(const C: TBytes; X, Y: Integer): Integer;
var
  X0, X1, Y0, Y1: Integer;
begin
  X0 := X shr 1;
  Y0 := Y shr 1;
  if Odd(X) and (X0 + 1 < cPcdHalfW) then X1 := X0 + 1 else X1 := X0;
  if Odd(Y) and (Y0 + 1 < cPcdHalfH) then Y1 := Y0 + 1 else Y1 := Y0;
  Result := (C[Y0 * cPcdHalfW + X0] + C[Y0 * cPcdHalfW + X1] +
             C[Y1 * cPcdHalfW + X0] + C[Y1 * cPcdHalfW + X1] + 2) shr 2;
end;

function LoadPcd(const APath: string): TBitmap;
var
  FS: TFileStream;
  Hdr: array[0..cPcdRotOfs] of Byte;
  Data, Lum, Cb, Cr: TBytes;
  Rot, I, X, Y, DX, DY, DW, DH: Integer;
  L, C1, C2: Double;
  Rows: array of PByte;
  P: PByte;
  Bmp: TBitmap;
begin
  Result := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    if FS.Size < cPcdBaseOfs + cPcdBaseLen then Exit;
    FS.ReadBuffer(Hdr, SizeOf(Hdr));
    if (Hdr[cPcdSigOfs] <> Ord('P')) or (Hdr[cPcdSigOfs + 1] <> Ord('C')) or
       (Hdr[cPcdSigOfs + 2] <> Ord('D')) then Exit;
    SetLength(Data, cPcdBaseLen);
    FS.Position := cPcdBaseOfs;
    FS.ReadBuffer(Data[0], cPcdBaseLen);
  finally
    FS.Free;
  end;
  Rot := Hdr[cPcdRotOfs] and 3;

  // rozdzielenie grup: Y, Y, C1 (pol szerokosci), C2 (pol szerokosci)
  SetLength(Lum, cPcdW * cPcdH);
  SetLength(Cb, cPcdHalfW * cPcdHalfH);
  SetLength(Cr, cPcdHalfW * cPcdHalfH);
  I := 0;
  for Y := 0 to cPcdHalfH - 1 do
  begin
    Move(Data[I], Lum[2 * Y * cPcdW], 2 * cPcdW);
    Inc(I, 2 * cPcdW);
    Move(Data[I], Cb[Y * cPcdHalfW], cPcdHalfW);
    Inc(I, cPcdHalfW);
    Move(Data[I], Cr[Y * cPcdHalfW], cPcdHalfW);
    Inc(I, cPcdHalfW);
  end;

  if (Rot = 1) or (Rot = 3) then
  begin
    DW := cPcdH;
    DH := cPcdW;
  end
  else
  begin
    DW := cPcdW;
    DH := cPcdH;
  end;

  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(DW, DH);
    SetLength(Rows, DH);
    for Y := 0 to DH - 1 do
      Rows[Y] := PByte(Bmp.ScanLine[Y]);
    for Y := 0 to cPcdH - 1 do
      for X := 0 to cPcdW - 1 do
      begin
        L := 1.3584 * Lum[Y * cPcdW + X];
        C1 := PcdChroma(Cb, X, Y) - 156;
        C2 := PcdChroma(Cr, X, Y) - 137;
        case Rot of
          1: begin DX := Y; DY := cPcdW - 1 - X; end;   // 90 st. w lewo
          3: begin DX := cPcdH - 1 - Y; DY := X; end;   // 90 st. w prawo
        else
          DX := X;
          DY := Y;
        end;
        P := Rows[DY] + DX * 3;
        P[0] := PcdClamp(Round(L + 2.2179 * C1));                       // B
        P[1] := PcdClamp(Round(L - 0.4302726 * C1 - 0.9271435 * C2));   // G
        P[2] := PcdClamp(Round(L + 1.8215 * C2));                       // R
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

function LoadPcdPcx(const APath: string): TBitmap;
begin
  try
    if SameText(ExtractFileExt(APath), '.pcd') then
      Result := LoadPcd(APath)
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
  Hdr: array[0..cPcdRotOfs] of Byte;
  Tail: array[0..768] of Byte;   // $0C i paleta 256 kolorow z konca PCX
  N, Bpp, Planes, Rot, I, DpiX, DpiY: Integer;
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
    if (Rot = 1) or (Rot = 3) then
    begin
      AHdr.Width := cPcdH;
      AHdr.Height := cPcdW;
    end
    else
    begin
      AHdr.Width := cPcdW;
      AHdr.Height := cPcdH;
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
