unit uRetro;

interface

uses
  System.SysUtils, System.Classes,
  Vcl.Graphics;

// Obrazy komputerów retro, których Windows nie zna: ZX Spectrum (.scr),
// C64 Koala (.koa), Atari ST DEGAS (.pi1) i NEOchrome (.neo).
// Tylko odczyt, bez skalowania: rozdzielczość ekranu źródłowego.
function LoadRetroImage(const APath: string): TBitmap;

implementation

uses
  uI18n;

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

// Rozmiar, przy którym plik może być danym formatem. Wygaszacze Windows
// (.scr) to pliki PE, więc ZX Spectrum rozpoznaje wyłącznie dokładny rozmiar.
function RetroSizeOk(const AExt: string; ASize: Int64): Boolean;
begin
  if AExt = '.scr' then
    Result := ASize = 6912
  else if AExt = '.koa' then
    Result := (ASize >= 10002) and (ASize <= 10240)
  else if AExt = '.pi1' then
    Result := (ASize >= 32034) and (ASize <= 32128)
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

// Paleta Atari ST: 16 słów 0000 0RRR 0GGG 0BBB. Degas Elite potrafi dopisać
// czwarty bit kanału (bity 11, 7, 3); rozpoznajemy go tylko na życzenie i gdy
// żadne słowo nie ma górnego półbajtu - mieszanie obu wariantów dawałoby
// przekłamane kolory. NEOchrome zawsze ma paletę 9-bitową (AAllowSTe = False),
// bo tam powtórzony bit wartości (np. 0x0AAA) nie znaczy 4-bitowego kanału.
procedure ReadAtariPalette(const B: TBytes; AOfs: Integer;
  AAllowSTe: Boolean; out AR, AG, AB: TPalette16);
var
  I, W: Integer;
  STe, AnyLow, AnyTop: Boolean;
begin
  AnyLow := False;
  AnyTop := False;
  for I := 0 to 15 do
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
      AR[I] := ((W shr 8) and $F) * 17;
      AG[I] := ((W shr 4) and $F) * 17;
      AB[I] := (W and $F) * 17;
    end
    else
    begin
      AR[I] := ((W shr 8) and 7) * 255 div 7;
      AG[I] := ((W shr 4) and 7) * 255 div 7;
      AB[I] := (W and 7) * 255 div 7;
    end;
  end;
end;

// Wspólny układ ST: 4 plany, w wierszu bloki po 16 pikseli. W bloku jedno
// słowo big-endian na plan (plan 0 pierwszy), najstarszy bit = lewy piksel.
function LoadAtari(const B: TBytes; APalOfs, APixelOfs: Integer;
  AAllowSTe: Boolean): TBitmap;
var
  X, Y, Blk, Bit, Idx, P, W: Integer;
  Row: PRGBTripleArray;
  PR, PG, PB: TPalette16;
begin
  ReadAtariPalette(B, APalOfs, AAllowSTe, PR, PG, PB);
  Result := MakeBitmap(320, 200);
  for Y := 0 to 199 do
  begin
    Row := Result.ScanLine[Y];
    for X := 0 to 319 do
    begin
      Blk := APixelOfs + Y * 160 + (X shr 4) * 8;
      Bit := 15 - (X and 15);
      Idx := 0;
      for P := 0 to 3 do
      begin
        W := BE16(B, Blk + P * 2);
        if (W and (1 shl Bit)) <> 0 then
          Idx := Idx or (1 shl P);
      end;
      PutPixel(Row, X, PR[Idx], PG[Idx], PB[Idx]);
    end;
  end;
end;

function LoadRetroImage(const APath: string): TBitmap;
var
  Ext: string;
  FS: TFileStream;
  Data: TBytes;
  Size: Int64;
  W: Integer;
begin
  Ext := LowerCase(ExtractFileExt(APath));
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
  else if Ext = '.pi1' then
  begin
    // Słowo formatu: bity 0-1 to tryb (0 = 320x200x16), bit 15 = kompresja.
    W := BE16(Data, 0);
    if ((W and 3) <> 0) or ((W and $8000) <> 0) then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    Result := LoadAtari(Data, 2, 34, True);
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
