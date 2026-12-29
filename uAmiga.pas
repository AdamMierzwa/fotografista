unit uAmiga;

interface

uses
  Winapi.Windows, System.Types, System.Math,
  Vcl.Graphics;

procedure ApplyHAM(Bitmap: TBitmap; Bits: Integer);
procedure ApplyWorkbench1(Bitmap: TBitmap);
procedure ApplyWorkbench2(Bitmap: TBitmap);
procedure ApplyMagicWB(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyOCS32(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyEHB(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyAGA256(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyWB256(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyAmigaGradient(Bitmap: TBitmap; Pct: Integer);
procedure ApplyAmigaGradientAgony(Bitmap: TBitmap; HueTop, HueBot, Bars: Integer);
procedure ApplyAmigaBackground(Bitmap: TBitmap; TargetW, TargetH: Integer; FillColor: TColor);
procedure ApplyAmigaBackgroundStretch(Bitmap: TBitmap; TargetW, TargetH: Integer);
procedure ApplyC64(Bitmap: TBitmap; PalType, DitherMode: Integer);
procedure ApplyZXSpectrum(Bitmap: TBitmap; Dither: Boolean);
// Ekran komputera (uRetroScreen): piksele i pola kolorow prawdziwej maszyny.
// Dst = Src albo mniejsza bitmapa podgladu.
procedure ApplyC64Screen(Src, Dst: TBitmap; PalType, DitherMode: Integer);
procedure ApplyZXScreen(Src, Dst: TBitmap; Dither: Boolean);
procedure ApplyGameBoy(Bitmap: TBitmap; PalType: Integer; Dither: Boolean);
procedure ApplyNES(Bitmap: TBitmap; Dither: Boolean);
procedure ApplyMacintosh(Bitmap: TBitmap; PalType: Integer; Dither: Boolean);
// 160 x 144 i 256 x 240 (uRetroScreen.ApplyFixedScreen); bez ekranu na Dst
procedure ApplyGameBoyScreen(Src, Dst: TBitmap; PalType: Integer; Dither, UseScreen: Boolean);
procedure ApplyNESScreen(Src, Dst: TBitmap; Dither, UseScreen: Boolean);
// z ekranem komputera (uRetroScreen.ApplyMacScreen); ScreenNo 0 = bez, na Dst
procedure ApplyMacintoshScreen(Src, Dst: TBitmap; PalType: Integer; Dither: Boolean;
  ScreenNo: Integer);

implementation

uses
  uEffectScale, uRetroScreen;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  // Standard palettes dumped from Hollywood 11 (CreatePalette(#PALETTE_OCS/AGA/WORKBENCH))
  OCS32_R: array[0..31] of Byte = ($00, $A0, $EE, $AA, $DD, $FF, $88, $00, $00, $00, $00, $00, $00, $77, $CC, $CC, $66, $EE, $AA, $FF, $33, $44, $55, $66, $77, $88, $99, $AA, $CC, $DD, $EE, $FF);
  OCS32_G: array[0..31] of Byte = ($00, $A0, $00, $00, $88, $EE, $FF, $88, $BB, $DD, $AA, $77, $00, $00, $00, $00, $22, $55, $55, $CC, $33, $44, $55, $66, $77, $88, $99, $AA, $CC, $DD, $EE, $FF);
  OCS32_B: array[0..31] of Byte = ($00, $A0, $00, $00, $00, $00, $00, $00, $66, $DD, $FF, $CC, $FF, $FF, $EE, $88, $00, $22, $22, $AA, $33, $44, $55, $66, $77, $88, $99, $AA, $CC, $DD, $EE, $FF);

  AGA256_R: array[0..255] of Byte = (
    $00, $A0, $FF, $FF, $80, $02, $00, $00,
    $00, $00, $7A, $CD, $FF, $FF, $FF, $FF,
    $CA, $96, $63, $FF, $C2, $80, $80, $80,
    $80, $80, $A7, $CE, $F8, $FF, $FF, $FF,
    $80, $80, $80, $80, $80, $80, $43, $01,
    $00, $00, $00, $00, $28, $4F, $79, $80,
    $00, $11, $22, $33, $44, $55, $66, $77,
    $87, $98, $A9, $BA, $CB, $DC, $ED, $FF,
    $4D, $58, $70, $87, $9E, $B6, $CE, $E6,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $4E, $57, $6F, $86, $9E, $B6, $CE, $E6,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $4D, $58, $70, $87, $9E, $B6, $CE, $E6,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $00, $00, $00, $01, $01, $01, $01, $01,
    $00, $1E, $39, $54, $72, $8B, $A5, $C0,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $58, $76, $88, $9E, $B9, $CB, $DA,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6E, $88, $A3, $BE,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6E, $88, $A3, $BE,
    $27, $33, $40, $4D, $59, $66, $73, $80,
    $7A, $8D, $96, $A4, $AF, $BD, $CA, $D9,
    $4B, $5E, $75, $89, $9E, $B5, $CA, $E0,
    $F1, $F3, $F9, $FA, $FB, $FC, $FF, $FF,
    $21, $2E, $3B, $48, $55, $63, $70, $7D,
    $87, $98, $A9, $BA, $CB, $DC, $ED, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF);
  AGA256_G: array[0..255] of Byte = (
    $00, $A0, $FF, $FB, $FF, $FF, $FF, $FF,
    $81, $00, $00, $00, $00, $00, $00, $7E,
    $98, $3F, $00, $F7, $FF, $FF, $FF, $FF,
    $C0, $81, $80, $80, $80, $80, $80, $9D,
    $00, $1E, $3F, $51, $66, $7B, $80, $80,
    $80, $80, $41, $02, $00, $00, $00, $00,
    $00, $11, $22, $33, $44, $55, $66, $77,
    $87, $98, $A9, $BA, $CB, $DC, $ED, $FF,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6E, $88, $A3, $BE,
    $24, $28, $34, $3F, $4A, $5A, $65, $71,
    $7E, $8C, $99, $A7, $B1, $BF, $CD, $DC,
    $48, $52, $69, $81, $97, $AE, $C5, $E2,
    $FF, $FC, $F8, $F9, $F6, $F8, $F8, $FB,
    $4D, $63, $79, $8F, $A5, $BB, $D1, $E8,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $40, $58, $70, $87, $9E, $B6, $CE, $E6,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $20, $2C, $38, $45, $51, $5C, $69, $75,
    $81, $8F, $9D, $AA, $BB, $C8, $D4, $E1,
    $03, $03, $04, $05, $06, $02, $03, $03,
    $00, $25, $3F, $5D, $78, $93, $AB, $C6,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6C, $86, $A1, $BC,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6D, $87, $A2, $BE,
    $00, $03, $07, $0E, $17, $21, $2B, $38,
    $46, $59, $6D, $82, $99, $B2, $CC, $E9,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF);
  AGA256_B: array[0..255] of Byte = (
    $00, $A0, $FF, $00, $00, $00, $7C, $FF,
    $FF, $FF, $FF, $FF, $D7, $83, $00, $00,
    $44, $19, $00, $80, $80, $80, $BD, $FF,
    $FF, $FF, $FF, $FF, $FF, $C1, $80, $80,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $3E, $80, $80, $80, $80, $80, $80, $42,
    $00, $11, $22, $33, $44, $55, $66, $77,
    $87, $98, $A9, $BA, $CB, $DC, $ED, $FF,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6E, $88, $A3, $BE,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $36, $51, $6C, $86, $A0, $BF,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6D, $87, $A2, $BE,
    $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $1C, $37, $52, $6D, $87, $A2, $BF,
    $40, $58, $70, $87, $9E, $B6, $CE, $E6,
    $FF, $F8, $F9, $FD, $FB, $FC, $FD, $FF,
    $40, $58, $70, $87, $9F, $B6, $CE, $E6,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $4E, $64, $7A, $8F, $A5, $BC, $D2, $E8,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $4E, $67, $80, $99, $B2, $CB, $E5, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $4C, $62, $79, $8E, $A4, $BB, $D1, $E8,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $00, $02, $06, $0B, $12, $1A, $24, $2E,
    $3B, $4C, $5E, $74, $8A, $A3, $BE, $DE,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF,
    $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF);

  WB256_R: array[0..255] of Byte = (
    $C0, $00, $F0, $20, $00, $F0, $00, $F0,
    $60, $E0, $90, $E0, $50, $90, $00, $C0,
    $00, $E0, $00, $E0, $40, $50, $60, $70,
    $80, $90, $A0, $B0, $C0, $D0, $E0, $F0,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $80,
    $40, $C0, $60, $20, $A0, $E0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $40, $20, $60,
    $30, $10, $50, $70, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $80, $40, $C0, $60, $20,
    $A0, $E0, $C0, $60, $F0, $90, $30, $F0,
    $F0, $40, $20, $60, $30, $10, $50, $70,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $80,
    $40, $C0, $60, $20, $A0, $E0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $40, $20, $60,
    $30, $10, $50, $70, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $80, $40, $C0, $60, $20,
    $A0, $E0, $C0, $60, $F0, $90, $30, $F0,
    $F0, $40, $20, $60, $30, $10, $50, $70,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $80,
    $40, $C0, $60, $20, $A0, $E0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $40, $20, $60,
    $30, $10, $50, $70, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $80, $40, $C0, $60, $20,
    $A0, $E0, $C0, $60, $F0, $90, $30, $F0,
    $F0, $40, $20, $60, $30, $10, $50, $70,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $80,
    $40, $C0, $60, $20, $A0, $E0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $40, $20, $60,
    $30, $10, $50, $70, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $80, $40, $C0, $60, $20,
    $A0, $E0, $C0, $60, $F0, $90, $30, $F0,
    $F0, $40, $20, $60, $E0, $50, $00, $E0);
  WB256_G: array[0..255] of Byte = (
    $C0, $00, $F0, $C0, $00, $00, $F0, $F0,
    $20, $50, $F0, $B0, $50, $20, $F0, $C0,
    $00, $40, $00, $E0, $40, $50, $60, $70,
    $80, $90, $A0, $B0, $C0, $D0, $E0, $F0,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $F0,
    $80, $F0, $C0, $40, $F0, $F0, $F0, $80,
    $F0, $C0, $40, $F0, $F0, $F0, $80, $F0,
    $C0, $40, $F0, $F0, $80, $40, $C0, $60,
    $20, $A0, $E0, $80, $40, $C0, $60, $20,
    $A0, $E0, $80, $40, $C0, $60, $20, $A0,
    $E0, $80, $40, $C0, $60, $20, $A0, $E0,
    $C0, $60, $F0, $90, $30, $F0, $F0, $C0,
    $60, $F0, $90, $30, $F0, $F0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $C0, $60, $F0,
    $90, $30, $F0, $F0, $40, $20, $60, $30,
    $10, $50, $70, $40, $20, $60, $30, $10,
    $50, $70, $40, $20, $60, $30, $10, $50,
    $70, $40, $20, $60, $30, $10, $50, $70,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $F0,
    $80, $F0, $C0, $40, $F0, $F0, $F0, $80,
    $F0, $C0, $40, $F0, $F0, $F0, $80, $F0,
    $C0, $40, $F0, $F0, $80, $40, $C0, $60,
    $20, $A0, $E0, $80, $40, $C0, $60, $20,
    $A0, $E0, $80, $40, $C0, $60, $20, $A0,
    $E0, $80, $40, $C0, $60, $20, $A0, $E0,
    $C0, $60, $F0, $90, $30, $F0, $F0, $C0,
    $60, $F0, $90, $30, $F0, $F0, $C0, $60,
    $F0, $90, $30, $F0, $F0, $C0, $60, $F0,
    $90, $30, $F0, $F0, $40, $20, $60, $30,
    $10, $50, $70, $40, $20, $60, $30, $10,
    $50, $70, $40, $20, $60, $30, $10, $50,
    $70, $40, $20, $60, $40, $D0, $40, $90);
  WB256_B: array[0..255] of Byte = (
    $C0, $00, $F0, $D0, $F0, $F0, $F0, $F0,
    $00, $00, $10, $00, $F0, $F0, $80, $C0,
    $00, $40, $00, $C0, $40, $50, $60, $70,
    $80, $90, $A0, $B0, $C0, $D0, $E0, $F0,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $F0,
    $80, $F0, $C0, $40, $F0, $F0, $F0, $80,
    $F0, $C0, $40, $F0, $F0, $F0, $80, $F0,
    $C0, $40, $F0, $F0, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $F0, $80, $F0, $C0, $40,
    $F0, $F0, $F0, $80, $F0, $C0, $40, $F0,
    $F0, $F0, $80, $F0, $C0, $40, $F0, $F0,
    $F0, $80, $F0, $C0, $40, $F0, $F0, $F0,
    $80, $F0, $C0, $40, $F0, $F0, $F0, $80,
    $F0, $C0, $40, $F0, $F0, $F0, $80, $F0,
    $C0, $40, $F0, $F0, $F0, $80, $F0, $C0,
    $40, $F0, $F0, $F0, $80, $F0, $C0, $40,
    $F0, $F0, $F0, $80, $F0, $C0, $40, $F0,
    $F0, $F0, $80, $F0, $C0, $40, $F0, $F0,
    $80, $40, $C0, $60, $20, $A0, $E0, $80,
    $40, $C0, $60, $20, $A0, $E0, $80, $40,
    $C0, $60, $20, $A0, $E0, $80, $40, $C0,
    $60, $20, $A0, $E0, $80, $40, $C0, $60,
    $20, $A0, $E0, $80, $40, $C0, $60, $20,
    $A0, $E0, $80, $40, $C0, $60, $20, $A0,
    $E0, $80, $40, $C0, $60, $20, $A0, $E0,
    $80, $40, $C0, $60, $20, $A0, $E0, $80,
    $40, $C0, $60, $20, $A0, $E0, $80, $40,
    $C0, $60, $20, $A0, $E0, $80, $40, $C0,
    $60, $20, $A0, $E0, $80, $40, $C0, $60,
    $20, $A0, $E0, $80, $40, $C0, $60, $20,
    $A0, $E0, $80, $40, $C0, $60, $20, $A0,
    $E0, $80, $40, $C0, $40, $50, $D0, $00);

function HamLut(I: Integer; Bits: Integer): Byte; inline;
var
  BitMask, ShiftBits, ExpandMask: Integer;
begin
  if Bits = 4 then
  begin
    BitMask := $F0;  ShiftBits := 4;  ExpandMask := $0F;
  end
  else
  begin
    BitMask := $FC;  ShiftBits := 2;  ExpandMask := $03;
  end;
  Result := (I and BitMask) or ((I shr ShiftBits) and ExpandMask);
end;

procedure ApplyHAM(Bitmap: TBitmap; Bits: Integer);
// 2026-12-14 przyspieszenie przy wyniku identycznym co do bajtu: odleglosci
// Integer (max 3 * 255^2), paleta z histogramu jednym przejsciem, tryby
// z przytrzymaniem skladowych liczone przed paleta (paleta szukana tylko
// wsrod kolorow nie gorszych od nich), pamiec ostatnich kolorow wejsciowych.
const
  cHamCacheSize = 1024;
var
  W, H, X, Y, I, NColors, PalCount, TopCnt: Integer;
  Row: PRGBTripleArray;
  PalR, PalG, PalB: array[0..63] of Byte;
  HamTab: array[0..255] of Byte;
  BestDist, MinHold: Integer;
  Dr1, Dg1, Db1, ErrR, ErrG, ErrB: Integer;
  BestJ: Integer;
  Qr, Qg, Qb: Byte;
  CurR, CurG, CurB: Byte;
  Pr, Pg, Pb: Byte;
  Freq: array of Integer;
  TopCount, TopKey: array[0..63] of Integer;
  Key, RIdx, GIdx, BIdx, ShiftBits, K, C, Slot: Integer;
  CacheKey: array[0..cHamCacheSize - 1] of Integer;
  CacheJ: array[0..cHamCacheSize - 1] of Byte;
  CacheDist: array[0..cHamCacheSize - 1] of Integer;

  // Najblizszy kolor palety dla (Pr, Pg, Pb) sposrod odleglosci < Bound.
  // Remis: nizszy indeks (jak dawne pelne przeszukiwanie z ostrym <).
  // Bound = MaxInt daje dokladnie dawne pelne przeszukiwanie.
  procedure SearchPal(Bound: Integer);
  var
    JJ, DD, Ds: Integer;
  begin
    BestDist := Bound;
    BestJ := 0;
    for JJ := 0 to NColors - 1 do
    begin
      DD := Pr - PalR[JJ];
      Ds := DD * DD;
      if Ds >= BestDist then Continue;
      DD := Pg - PalG[JJ];
      Inc(Ds, DD * DD);
      if Ds >= BestDist then Continue;
      DD := Pb - PalB[JJ];
      Inc(Ds, DD * DD);
      if Ds < BestDist then
      begin
        BestDist := Ds;
        BestJ := JJ;
        if Ds = 0 then Break;
      end;
    end;
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  NColors := 16;
  if Bits = 6 then NColors := 64;
  if Bits = 4 then ShiftBits := 4 else ShiftBits := 2;

  for I := 0 to 255 do
    HamTab[I] := HamLut(I, Bits);

  // --- Step 1: Baza palety = NColors NAJCZESTSZYCH kwantyzowanych kolorow
  // (histogram), nie pierwsze napotkane w kolejnosci skanowania - to drugie
  // marnowalo sloty na warianty tla zanim dotarlo do wazniejszych partii obrazu.
  SetLength(Freq, NColors * NColors * NColors);
  for I := 0 to High(Freq) do Freq[I] := 0;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      RIdx := Row[X].rgbtRed shr ShiftBits;
      GIdx := Row[X].rgbtGreen shr ShiftBits;
      BIdx := Row[X].rgbtBlue shr ShiftBits;
      Key := (RIdx * NColors + GIdx) * NColors + BIdx;
      Inc(Freq[Key]);
    end;
  end;

  // NColors najczestszych w jednym przejsciu: lista malejaco wg liczby,
  // przy rownej liczbie nizszy klucz pierwszy (jak dawne wielokrotne
  // szukanie maksimum z ostrym >). Zera pomijane: mniej niz NColors
  // unikalnych kolorow w obrazie = krotsza lista.
  TopCnt := 0;
  for K := 0 to High(Freq) do
  begin
    C := Freq[K];
    if C = 0 then Continue;
    if (TopCnt = NColors) and (C <= TopCount[NColors - 1]) then Continue;
    if TopCnt < NColors then Inc(TopCnt);
    I := TopCnt - 1;
    while (I > 0) and (TopCount[I - 1] < C) do
    begin
      TopCount[I] := TopCount[I - 1];
      TopKey[I] := TopKey[I - 1];
      Dec(I);
    end;
    TopCount[I] := C;
    TopKey[I] := K;
  end;

  for PalCount := 0 to TopCnt - 1 do
  begin
    K := TopKey[PalCount];
    RIdx := K div (NColors * NColors);
    GIdx := (K div NColors) mod NColors;
    BIdx := K mod NColors;
    PalR[PalCount] := HamTab[RIdx shl ShiftBits];
    PalG[PalCount] := HamTab[GIdx shl ShiftBits];
    PalB[PalCount] := HamTab[BIdx shl ShiftBits];
  end;
  PalCount := TopCnt;

  // Fill remaining with black
  while PalCount < NColors do
  begin
    PalR[PalCount] := 0; PalG[PalCount] := 0; PalB[PalCount] := 0;
    Inc(PalCount);
  end;

  // --- Step 2: HAM encoding ---
  // Pamiec kolorow: wejsciowe (Pr, Pg, Pb) -> najblizszy kolor palety
  // (pelny wynik przeszukiwania, ten sam indeks przy remisie). Klucz -1 = pusto.
  for I := 0 to cHamCacheSize - 1 do
    CacheKey[I] := -1;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];

    // First pixel: nearest palette color
    Pr := Row[0].rgbtRed; Pg := Row[0].rgbtGreen; Pb := Row[0].rgbtBlue;
    Key := (Pr shl 16) or (Pg shl 8) or Pb;
    Slot := ((Pr * 31 + Pg) * 31 + Pb) and (cHamCacheSize - 1);
    if CacheKey[Slot] = Key then
      BestJ := CacheJ[Slot]
    else
    begin
      SearchPal(MaxInt);
      CacheKey[Slot] := Key; CacheJ[Slot] := BestJ; CacheDist[Slot] := BestDist;
    end;
    CurR := PalR[BestJ]; CurG := PalG[BestJ]; CurB := PalB[BestJ];
    Row[0].rgbtRed := CurR; Row[0].rgbtGreen := CurG; Row[0].rgbtBlue := CurB;

    // Remaining pixels: HAM decision
    for X := 1 to W - 1 do
    begin
      Pr := Row[X].rgbtRed; Pg := Row[X].rgbtGreen; Pb := Row[X].rgbtBlue;

      // Modes 1-3: modify one component, hold the other two
      Qr := HamTab[Pr];
      Qg := HamTab[Pg];
      Qb := HamTab[Pb];
      ErrR := (CurR - Pr) * (CurR - Pr);
      ErrG := (CurG - Pg) * (CurG - Pg);
      ErrB := (CurB - Pb) * (CurB - Pb);
      Dr1 := (Qr - Pr) * (Qr - Pr) + ErrG + ErrB;
      Dg1 := ErrR + (Qg - Pg) * (Qg - Pg) + ErrB;
      Db1 := ErrR + ErrG + (Qb - Pb) * (Qb - Pb);
      MinHold := Dr1;
      if Dg1 < MinHold then MinHold := Dg1;
      if Db1 < MinHold then MinHold := Db1;

      if MinHold = 0 then
      begin
        // Wynik dokladny bez wzgledu na tryb (paleta z zerem tez daje ten kolor).
        CurR := Pr; CurG := Pg; CurB := Pb;
      end
      else
      begin
        // Mode 0: nearest base palette color. Przy remisie z trybem 1-3
        // wygrywa paleta, wiec szukane sa tylko odleglosci <= MinHold.
        Key := (Pr shl 16) or (Pg shl 8) or Pb;
        Slot := ((Pr * 31 + Pg) * 31 + Pb) and (cHamCacheSize - 1);
        if CacheKey[Slot] = Key then
        begin
          BestJ := CacheJ[Slot]; BestDist := CacheDist[Slot];
        end
        else
        begin
          SearchPal(MinHold + 1);
          // znaleziony kolor jest prawdziwym minimum tylko, gdy miesci sie w granicy
          if BestDist <= MinHold then
          begin
            CacheKey[Slot] := Key; CacheJ[Slot] := BestJ; CacheDist[Slot] := BestDist;
          end;
        end;

        if BestDist <= MinHold then
        begin
          CurR := PalR[BestJ]; CurG := PalG[BestJ]; CurB := PalB[BestJ];
        end
        else if Dr1 = MinHold then
          CurR := Qr
        else if Dg1 = MinHold then
          CurG := Qg
        else
          CurB := Qb;
      end;

      Row[X].rgbtRed := CurR;
      Row[X].rgbtGreen := CurG;
      Row[X].rgbtBlue := CurB;
    end;
  end;
end;

procedure ApplyWorkbenchPalette(Bitmap: TBitmap; const PalR, PalG, PalB: array of Byte);
var
  W, H, X, Y, RR, GG, BB, Idx, C, Best, BestD, D, Pr, Pg, Pb, N: Integer;
  Row: PRGBTripleArray;
  LutR, LutG, LutB: array[0..511] of Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  N := High(PalR);

  // Precompute 8x8x8 LUT (nearest palette colour per quantized RGB cell)
  for RR := 0 to 7 do
  begin
    Pr := RR * 32 + 16;
    for GG := 0 to 7 do
    begin
      Pg := GG * 32 + 16;
      for BB := 0 to 7 do
      begin
        Pb := BB * 32 + 16;
        Best := 0;
        BestD := MaxInt;
        for C := 0 to N do
        begin
          D := (Pr - PalR[C]) * (Pr - PalR[C]) +
               (Pg - PalG[C]) * (Pg - PalG[C]) +
               (Pb - PalB[C]) * (Pb - PalB[C]);
          if D < BestD then
          begin
            BestD := D;
            Best := C;
          end;
        end;
        Idx := (RR shl 6) or (GG shl 3) or BB;
        LutR[Idx] := PalR[Best];
        LutG[Idx] := PalG[Best];
        LutB[Idx] := PalB[Best];
      end;
    end;
  end;

  // Map each pixel via top 3 bits of each channel
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Idx := ((Row[X].rgbtRed shr 5) shl 6) or
             ((Row[X].rgbtGreen shr 5) shl 3) or
             (Row[X].rgbtBlue shr 5);
      Row[X].rgbtRed := LutR[Idx];
      Row[X].rgbtGreen := LutG[Idx];
      Row[X].rgbtBlue := LutB[Idx];
    end;
  end;
end;

procedure ApplyWorkbench1(Bitmap: TBitmap);
begin
  // OCS ROM palette: $055, $022, $FFF, $F80
  ApplyWorkbenchPalette(Bitmap,
    [0, 0, 255, 255],
    [85, 0, 255, 136],
    [170, 34, 255, 0]);
end;

procedure ApplyWorkbench2(Bitmap: TBitmap);
begin
  // OCS ROM palette: $AAA, $000, $FFF, $68B
  ApplyWorkbenchPalette(Bitmap,
    [170, 0, 255, 102],
    [170, 0, 255, 136],
    [170, 0, 255, 187]);
end;

procedure RemapToPalette(Bitmap: TBitmap; const PalR, PalG, PalB: array of Byte;
  Dither: Boolean);
// Mapowanie do palety (odpowiednik Hollywood RemapBrush({Dither = dither})).
// Efekty amigowe: Hollywood jest wzorcem wygladu (RemapBrush z biblioteki,
// jedyny tryb roztrzasania Hollywood to Floyd-Steinberg - docs\06_Hollywood_
// lib_object_string.txt:2852-2855). Od 2026-10-25 Floyd-Steinberg (7/16, 3/16,
// 5/16, 1/16, raster L->R) zamiast Atkinsona. Blad kazdego kanalu obciety do
// +-MaxErr: dobrane porownaniem z wynikiem RemapBrush (MagicWB na zdjeciu
// testowym) - przy 32 udzialy 8 kolorow roznia sie lacznie o 1,4 pp, pelny
// blad rozjasnial cienie (szarosc zamiast czerni i niebieskiego). Dobor
// najblizszego koloru wazony percepcyjnie (ITU-R BT.601) w obu sciezkach.
const
  WR = 299; WG = 587; WB = 114;
  MaxErr = 32;
// 2026-12-15 przyspieszenie przy wyniku identycznym co do bajtu: najblizszy
// kolor zalezy tylko od (R, G, B), wiec przy wiekszym obrazie trafia do
// tablicy 2^24 (liczony raz na kolor); przeszukiwanie palety przerywane, gdy
// czesciowa suma juz nie jest mniejsza (remis: nizszy indeks, jak dotad).
const
  cCacheMinPixels = 256 * 1024;  // ponizej (podglad) tablica 32 MB sie nie oplaca
var
  W, H, X, Y, I, N, Best, PrR, PrG, PrB, ErrR, ErrG, ErrB, Idx: Integer;
  Row: PRGBTripleArray;
  Er, Eg, Eb, ErN, EgN, EbN: array of Integer;
  Cache: array of Word;  // $FFFF = jeszcze nie liczone

  function Nearest(R, G, B: Integer): Integer;
  var
    J, DJ, D, BD: Integer;
  begin
    Result := 0;
    BD := MaxInt;
    for J := 0 to N do
    begin
      D := R - PalR[J];
      DJ := WR * D * D;
      if DJ >= BD then Continue;
      D := G - PalG[J];
      Inc(DJ, WG * D * D);
      if DJ >= BD then Continue;
      D := B - PalB[J];
      Inc(DJ, WB * D * D);
      if DJ < BD then
      begin
        BD := DJ;
        Result := J;
      end;
    end;
  end;

  function NearestC(R, G, B: Integer): Integer;
  var
    K: Integer;
  begin
    if Cache = nil then Exit(Nearest(R, G, B));
    K := (R shl 16) or (G shl 8) or B;
    if Cache[K] = $FFFF then
      Cache[K] := Nearest(R, G, B);
    Result := Cache[K];
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
  N := High(PalR);
  if W * H >= cCacheMinPixels then
  begin
    SetLength(Cache, 1 shl 24);
    FillChar(Cache[0], Length(Cache) * SizeOf(Word), $FF);
  end;

  if not Dither then
  begin
    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Best := NearestC(Row[X].rgbtRed, Row[X].rgbtGreen, Row[X].rgbtBlue);
        Row[X].rgbtRed := PalR[Best];
        Row[X].rgbtGreen := PalG[Best];
        Row[X].rgbtBlue := PalB[Best];
      end;
    end;
    Exit;
  end;

  // Bledy w szesnastkach: wiersz biezacy (Er) i nastepny (ErN), z marginesem
  // 1 piksela po obu stronach (Idx = X + 1).
  SetLength(Er, W + 2); SetLength(Eg, W + 2); SetLength(Eb, W + 2);
  SetLength(ErN, W + 2); SetLength(EgN, W + 2); SetLength(EbN, W + 2);
  for I := 0 to W + 1 do
  begin
    Er[I] := 0; Eg[I] := 0; Eb[I] := 0;
    ErN[I] := 0; EgN[I] := 0; EbN[I] := 0;
  end;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Idx := X + 1;
      PrR := Row[X].rgbtRed + Er[Idx] div 16;
      PrG := Row[X].rgbtGreen + Eg[Idx] div 16;
      PrB := Row[X].rgbtBlue + Eb[Idx] div 16;
      if PrR < 0 then PrR := 0 else if PrR > 255 then PrR := 255;
      if PrG < 0 then PrG := 0 else if PrG > 255 then PrG := 255;
      if PrB < 0 then PrB := 0 else if PrB > 255 then PrB := 255;

      Best := NearestC(PrR, PrG, PrB);
      ErrR := PrR - PalR[Best];
      ErrG := PrG - PalG[Best];
      ErrB := PrB - PalB[Best];
      if ErrR > MaxErr then ErrR := MaxErr else if ErrR < -MaxErr then ErrR := -MaxErr;
      if ErrG > MaxErr then ErrG := MaxErr else if ErrG < -MaxErr then ErrG := -MaxErr;
      if ErrB > MaxErr then ErrB := MaxErr else if ErrB < -MaxErr then ErrB := -MaxErr;

      // Floyd-Steinberg: prawo 7/16, lewo-dol 3/16, dol 5/16, prawo-dol 1/16
      Inc(Er[Idx + 1], ErrR * 7);  Inc(Eg[Idx + 1], ErrG * 7);  Inc(Eb[Idx + 1], ErrB * 7);
      Inc(ErN[Idx - 1], ErrR * 3); Inc(EgN[Idx - 1], ErrG * 3); Inc(EbN[Idx - 1], ErrB * 3);
      Inc(ErN[Idx], ErrR * 5);     Inc(EgN[Idx], ErrG * 5);     Inc(EbN[Idx], ErrB * 5);
      Inc(ErN[Idx + 1], ErrR);     Inc(EgN[Idx + 1], ErrG);     Inc(EbN[Idx + 1], ErrB);

      Row[X].rgbtRed := PalR[Best];
      Row[X].rgbtGreen := PalG[Best];
      Row[X].rgbtBlue := PalB[Best];
    end;
    for I := 0 to W + 1 do
    begin
      Er[I] := ErN[I]; ErN[I] := 0;
      Eg[I] := EgN[I]; EgN[I] := 0;
      Eb[I] := EbN[I]; EbN[I] := 0;
    end;
  end;
end;

procedure ApplyMagicWB(Bitmap: TBitmap; Dither: Boolean);
const
  PalR: array[0..7] of Byte = ($95, $00, $FF, $3B, $7B, $AF, $AA, $FF);
  PalG: array[0..7] of Byte = ($95, $00, $FF, $67, $7B, $AF, $90, $A9);
  PalB: array[0..7] of Byte = ($95, $00, $FF, $A2, $7B, $AF, $7C, $97);
begin
  // jak p_FxMagicWB: paleta 8 kolorow + RemapBrush({Dither = dither})
  RemapToPalette(Bitmap, PalR, PalG, PalB, Dither);
end;

procedure ApplyOCS32(Bitmap: TBitmap; Dither: Boolean);
begin
  // jak p_FxOCS32: CreatePalette(#PALETTE_OCS) + RemapBrush({Dither = dither})
  RemapToPalette(Bitmap, OCS32_R, OCS32_G, OCS32_B, Dither);
end;

procedure ApplyEHB(Bitmap: TBitmap; Dither: Boolean);
// EHB: 32 kolory OCS + 32 half-brite (r>>1, g>>1, b>>1) — 1:1 z p_FxEHB.
var
  PalR, PalG, PalB: array[0..63] of Byte;
  I: Integer;
begin
  for I := 0 to 31 do
  begin
    PalR[I] := OCS32_R[I];
    PalG[I] := OCS32_G[I];
    PalB[I] := OCS32_B[I];
    PalR[I + 32] := OCS32_R[I] shr 1;
    PalG[I + 32] := OCS32_G[I] shr 1;
    PalB[I + 32] := OCS32_B[I] shr 1;
  end;
  RemapToPalette(Bitmap, PalR, PalG, PalB, Dither);
end;

procedure ApplyAGA256(Bitmap: TBitmap; Dither: Boolean);
begin
  RemapToPalette(Bitmap, AGA256_R, AGA256_G, AGA256_B, Dither);
end;

procedure ApplyWB256(Bitmap: TBitmap; Dither: Boolean);
begin
  RemapToPalette(Bitmap, WB256_R, WB256_G, WB256_B, Dither);
end;

procedure HsvToRgb(H, S, V: Double; out R, G, B: Byte);
// 1:1 z p_HsvToRgb (image_fx_effects.hws:1898) — Int() = Trunc dla dodatnich.
var
  Hi: Integer;
  F, P, Q, T, Vi: Double;
begin
  Hi := (Trunc(H / 60)) mod 6;
  F := H / 60 - Trunc(H / 60);
  P := Int(V * (1 - S) * 255);
  Q := Int(V * (1 - F * S) * 255);
  T := Int(V * (1 - (1 - F) * S) * 255);
  Vi := Int(V * 255);
  case Hi of
    0: begin R := Byte(Trunc(Vi)); G := Byte(Trunc(T));  B := Byte(Trunc(P)); end;
    1: begin R := Byte(Trunc(Q));  G := Byte(Trunc(Vi)); B := Byte(Trunc(P)); end;
    2: begin R := Byte(Trunc(P));  G := Byte(Trunc(Vi)); B := Byte(Trunc(T)); end;
    3: begin R := Byte(Trunc(P));  G := Byte(Trunc(Q));  B := Byte(Trunc(Vi)); end;
    4: begin R := Byte(Trunc(T));  G := Byte(Trunc(P));  B := Byte(Trunc(Vi)); end;
  else
       begin R := Byte(Trunc(Vi)); G := Byte(Trunc(P));  B := Byte(Trunc(Q)); end;
  end;
end;

procedure ApplyAmigaGradient(Bitmap: TBitmap; Pct: Integer);
// Klasyczna paleta copper 16 kolorów — 1:1 z p_FxAmigaGradient (image_fx_effects.hws:1852).
const
  GrR: array[0..15] of Byte = ($00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$44,$88,$CC,$FF,$FF,$FF);
  GrG: array[0..15] of Byte = ($00,$00,$22,$44,$66,$88,$AA,$CC,$EE,$FF,$FF,$FF,$FF,$EE,$AA,$66);
  GrB: array[0..15] of Byte = ($88,$AA,$CC,$EE,$FF,$FF,$FF,$EE,$CC,$AA,$88,$44,$00,$00,$00,$00);
var
  W, H, X, Y, Bar, Cr, Cg, Cb, Pr, Pg, Pb: Integer;
  T: Double;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
  T := Pct / 100.0;
  for Y := 0 to H - 1 do
  begin
    Bar := Y * 16 div H;
    if Bar > 15 then Bar := 15;
    Cr := GrR[Bar]; Cg := GrG[Bar]; Cb := GrB[Bar];
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Pr := Row[X].rgbtRed; Pg := Row[X].rgbtGreen; Pb := Row[X].rgbtBlue;
      Row[X].rgbtRed   := Byte(Trunc(Pr + (Cr - Pr) * T));
      Row[X].rgbtGreen := Byte(Trunc(Pg + (Cg - Pg) * T));
      Row[X].rgbtBlue  := Byte(Trunc(Pb + (Cb - Pb) * T));
    end;
  end;
end;

procedure ApplyAmigaGradientAgony(Bitmap: TBitmap; HueTop, HueBot, Bars: Integer);
// Tęczowe pasy w stylu Agony — 1:1 z p_FxAmigaGradientAgony (image_fx_effects.hws:2016).
var
  W, H, X, Y, Bar, Pr, Pg, Pb: Integer;
  Cr, Cg, Cb: Byte;
  T, Hue: Double;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
  if Bars < 2 then Bars := 2;
  for Y := 0 to H - 1 do
  begin
    Bar := Y * Bars div H;
    if Bar > Bars - 1 then Bar := Bars - 1;
    T := Bar / (Bars - 1);
    Hue := HueTop + (HueBot - HueTop) * T;
    while Hue < 0 do Hue := Hue + 360;
    while Hue >= 360 do Hue := Hue - 360;
    HsvToRgb(Hue, 0.6, 0.7, Cr, Cg, Cb);
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Pr := Row[X].rgbtRed; Pg := Row[X].rgbtGreen; Pb := Row[X].rgbtBlue;
      Row[X].rgbtRed   := Byte(Trunc(Pr * 0.55 + Cr * 0.45));
      Row[X].rgbtGreen := Byte(Trunc(Pg * 0.55 + Cg * 0.45));
      Row[X].rgbtBlue  := Byte(Trunc(Pb * 0.55 + Cb * 0.45));
    end;
  end;
end;

procedure ApplyAmigaBackground(Bitmap: TBitmap; TargetW, TargetH: Integer; FillColor: TColor);
// 1:1 z p_AmigaBackground (image_fx.hws:619) — skala min (proporcje zachowane),
// wypełnienie tła kolorem, obraz wyśrodkowany.
var
  SrcW, SrcH, ScaleX, ScaleY, Scale, NewW, NewH, PosX, PosY: Integer;
  Scaled, OutBmp: TBitmap;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  if (TargetW < 1) or (TargetH < 1) then Exit;

  SrcW := Bitmap.Width;
  SrcH := Bitmap.Height;

  ScaleX := TargetW * 10000 div SrcW;
  ScaleY := TargetH * 10000 div SrcH;
  if ScaleX < ScaleY then Scale := ScaleX else Scale := ScaleY;
  NewW := Max(1, SrcW * Scale div 10000);
  NewH := Max(1, SrcH * Scale div 10000);

  PosX := (TargetW - NewW) div 2;
  PosY := (TargetH - NewH) div 2;

  Scaled := TBitmap.Create;
  try
    Scaled.PixelFormat := pf24bit;
    Scaled.SetSize(NewW, NewH);
    SetStretchBltMode(Scaled.Canvas.Handle, HALFTONE);
    Scaled.Canvas.StretchDraw(Rect(0, 0, NewW, NewH), Bitmap);

    OutBmp := TBitmap.Create;
    try
      OutBmp.PixelFormat := pf24bit;
      OutBmp.SetSize(TargetW, TargetH);
      OutBmp.Canvas.Brush.Color := FillColor;
      OutBmp.Canvas.FillRect(Rect(0, 0, TargetW, TargetH));
      OutBmp.Canvas.Draw(PosX, PosY, Scaled);
      Bitmap.Assign(OutBmp);
    finally
      OutBmp.Free;
    end;
  finally
    Scaled.Free;
  end;
end;

procedure ApplyAmigaBackgroundStretch(Bitmap: TBitmap; TargetW, TargetH: Integer);
// 1:1 z p_AmigaBackgroundStretch (image_fx.hws:672) — skala min, obraz wyśrodkowany,
// krawędzie (paski) rozciągnięte od brzegów obrazu, na końcu remap do palety MagicWB
// z ditheringiem (jak RemapBrush {Dither = True}).
var
  SrcW, SrcH, ScaleX, ScaleY, Scale, NewW, NewH, PosX, PosY: Integer;
  Scaled, OutBmp, Strip: TBitmap;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  if (TargetW < 1) or (TargetH < 1) then Exit;

  SrcW := Bitmap.Width;
  SrcH := Bitmap.Height;

  ScaleX := TargetW * 10000 div SrcW;
  ScaleY := TargetH * 10000 div SrcH;
  if ScaleX < ScaleY then Scale := ScaleX else Scale := ScaleY;
  NewW := Max(1, SrcW * Scale div 10000);
  NewH := Max(1, SrcH * Scale div 10000);

  PosX := (TargetW - NewW) div 2;
  PosY := (TargetH - NewH) div 2;

  Scaled := TBitmap.Create;
  try
    Scaled.PixelFormat := pf24bit;
    Scaled.SetSize(NewW, NewH);
    SetStretchBltMode(Scaled.Canvas.Handle, HALFTONE);
    Scaled.Canvas.StretchDraw(Rect(0, 0, NewW, NewH), Bitmap);

    OutBmp := TBitmap.Create;
    try
      OutBmp.PixelFormat := pf24bit;
      OutBmp.SetSize(TargetW, TargetH);
      SetStretchBltMode(OutBmp.Canvas.Handle, HALFTONE);

      // Pasek lewy — 1px kolumna od lewej krawędzi, rozciągnięta w lewo
      if PosX > 0 then
      begin
        Strip := TBitmap.Create;
        try
          Strip.PixelFormat := pf24bit;
          Strip.SetSize(1, NewH);
          BitBlt(Strip.Canvas.Handle, 0, 0, 1, NewH, Scaled.Canvas.Handle, 0, 0, SRCCOPY);
          OutBmp.Canvas.StretchDraw(Rect(0, PosY, PosX, PosY + NewH), Strip);
        finally
          Strip.Free;
        end;
      end;

      // Pasek prawy — 1px kolumna od prawej krawędzi, rozciągnięta w prawo
      if PosX > 0 then
      begin
        Strip := TBitmap.Create;
        try
          Strip.PixelFormat := pf24bit;
          Strip.SetSize(1, NewH);
          BitBlt(Strip.Canvas.Handle, 0, 0, 1, NewH, Scaled.Canvas.Handle, NewW - 1, 0, SRCCOPY);
          OutBmp.Canvas.StretchDraw(Rect(PosX + NewW, PosY, TargetW, PosY + NewH), Strip);
        finally
          Strip.Free;
        end;
      end;

      // Pasek górny — 1px wiersz od górnej krawędzi, rozciągnięty w górę
      if PosY > 0 then
      begin
        Strip := TBitmap.Create;
        try
          Strip.PixelFormat := pf24bit;
          Strip.SetSize(NewW, 1);
          BitBlt(Strip.Canvas.Handle, 0, 0, NewW, 1, Scaled.Canvas.Handle, 0, 0, SRCCOPY);
          OutBmp.Canvas.StretchDraw(Rect(PosX, 0, PosX + NewW, PosY), Strip);
        finally
          Strip.Free;
        end;
      end;

      // Pasek dolny — 1px wiersz od dolnej krawędzi, rozciągnięty w dół
      if PosY > 0 then
      begin
        Strip := TBitmap.Create;
        try
          Strip.PixelFormat := pf24bit;
          Strip.SetSize(NewW, 1);
          BitBlt(Strip.Canvas.Handle, 0, 0, NewW, 1, Scaled.Canvas.Handle, 0, NewH - 1, SRCCOPY);
          OutBmp.Canvas.StretchDraw(Rect(PosX, PosY + NewH, PosX + NewW, TargetH), Strip);
        finally
          Strip.Free;
        end;
      end;

      // Wklej główny obraz
      OutBmp.Canvas.Draw(PosX, PosY, Scaled);
      Bitmap.Assign(OutBmp);
    finally
      OutBmp.Free;
    end;
  finally
    Scaled.Free;
  end;

  // Konwersja całego wyniku do palety MagicWB (Hollywood: RemapBrush {Dither = True})
  ApplyMagicWB(Bitmap, True);
end;

{ ------------------------------------------------------------------ }
{  INNE RETROKOMPUTERY                                              }
{ ------------------------------------------------------------------ }

const
  // C64 — Pepto (pal_type = 0), 16 kolorów
  C64Pepto_R: array[0..15] of Byte = ($00,$FF,$68,$70,$6F,$58,$35,$B8,$6F,$43,$9A,$44,$6C,$9A,$6C,$95);
  C64Pepto_G: array[0..15] of Byte = ($00,$FF,$37,$A4,$3D,$8D,$28,$C7,$4F,$39,$67,$44,$6C,$D2,$5E,$95);
  C64Pepto_B: array[0..15] of Byte = ($00,$FF,$2B,$B2,$86,$43,$79,$6F,$25,$00,$59,$44,$6C,$84,$B5,$95);

  // C64 — Colodore (pal_type = 1)
  C64Colo_R: array[0..15] of Byte = ($00,$FF,$81,$75,$8E,$56,$2E,$ED,$8E,$55,$C4,$4A,$7B,$A9,$70,$B2);
  C64Colo_G: array[0..15] of Byte = ($00,$FF,$33,$CE,$3C,$AC,$2C,$F1,$50,$38,$6C,$4A,$7B,$FF,$6D,$B2);
  C64Colo_B: array[0..15] of Byte = ($00,$FF,$38,$C8,$97,$4D,$9B,$71,$29,$00,$71,$4A,$7B,$9F,$EB,$B2);

  // ZX Spectrum — 8 normalnych + 8 bright (bright black = czarny)
  ZX_R: array[0..15] of Byte = ($00,$00,$D7,$D7,$00,$00,$D7,$D7,$00,$00,$FF,$FF,$00,$00,$FF,$FF);
  ZX_G: array[0..15] of Byte = ($00,$00,$00,$00,$D7,$D7,$D7,$D7,$00,$00,$00,$00,$FF,$FF,$FF,$FF);
  ZX_B: array[0..15] of Byte = ($00,$D7,$00,$D7,$00,$D7,$00,$D7,$00,$FF,$00,$FF,$00,$FF,$00,$FF);

  // Game Boy — DMG zielony (pal_type = 0)
  GBDMG_R: array[0..3] of Byte = ($9B,$8B,$30,$0F);
  GBDMG_G: array[0..3] of Byte = ($BC,$AC,$62,$38);
  GBDMG_B: array[0..3] of Byte = ($0F,$0F,$30,$0F);

  // Game Boy — Pocket szary (pal_type = 1)
  GBPocket_R: array[0..3] of Byte = ($AA,$66,$33,$00);
  GBPocket_G: array[0..3] of Byte = ($AA,$66,$33,$00);
  GBPocket_B: array[0..3] of Byte = ($AA,$66,$33,$00);

  // NES Nestopia — pc10Palette z source/core/NstVideoRenderer.cpp
  // (github.com/0ldsk00l/nestopia): 64 wpisy w kolejności PPU, 4 wiersze po 16
  NES_R: array[0..63] of Byte = (
    $6D,$00,$00,$6D,$92,$B6,$B6,$92,$6D,$24,$00,$00,$00,$00,$00,$00,
    $B6,$00,$00,$92,$B6,$FF,$FF,$DB,$92,$24,$00,$00,$00,$24,$00,$00,
    $FF,$6D,$92,$DB,$FF,$FF,$FF,$FF,$DB,$6D,$00,$49,$00,$49,$00,$00,
    $FF,$B6,$DB,$FF,$FF,$FF,$FF,$FF,$FF,$B6,$92,$49,$92,$92,$00,$00);
  NES_G: array[0..63] of Byte = (
    $6D,$24,$00,$49,$00,$00,$24,$49,$49,$49,$6D,$92,$49,$00,$00,$00,
    $B6,$6D,$49,$00,$00,$00,$00,$6D,$6D,$92,$92,$B6,$92,$24,$00,$00,
    $FF,$B6,$92,$6D,$00,$6D,$92,$B6,$DB,$DB,$FF,$FF,$FF,$49,$00,$00,
    $FF,$DB,$B6,$B6,$92,$B6,$DB,$FF,$FF,$FF,$FF,$FF,$DB,$92,$00,$00);
  NES_B: array[0..63] of Byte = (
    $6D,$92,$DB,$DB,$6D,$6D,$00,$00,$00,$00,$24,$00,$49,$00,$00,$00,
    $B6,$DB,$FF,$FF,$FF,$92,$00,$00,$00,$00,$00,$6D,$92,$24,$00,$00,
    $FF,$FF,$FF,$FF,$FF,$FF,$00,$00,$00,$00,$00,$DB,$FF,$49,$00,$00,
    $FF,$FF,$FF,$FF,$FF,$B6,$92,$49,$6D,$49,$6D,$DB,$FF,$92,$00,$00);

procedure ApplyC64(Bitmap: TBitmap; PalType, DitherMode: Integer);
// 1:1 z p_FxC64 (image_fx_effects.hws:1123).
// PalType: 0 = Pepto, 1 = Colodore.
// DitherMode: 0 = Floyd-Steinberg, 1 = bez roztrząsania, 2 = wzór 2x2 (retro).
var
  GOX, GOY: Integer;
  W, H, X, Y, I, Dr, Dg, Db, D: Integer;
  R, G, B: Byte;
  Lum: Double;
  NearestDark, NearestLight: Integer;
  MDark, MLight: Integer;
  PL: Double;
  Bayer: array[0..3] of Integer;
  Row: PRGBTripleArray;
  PalR, PalG, PalB: array[0..15] of Byte;
  Threshold: Integer;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
  W := Bitmap.Width;
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  GOX := EffectOrgX(Bitmap.Width);
  GOY := EffectOrgY(Bitmap.Height);
  H := Bitmap.Height;

  if PalType = 1 then
  begin
    Move(C64Colo_R, PalR, SizeOf(PalR));
    Move(C64Colo_G, PalG, SizeOf(PalG));
    Move(C64Colo_B, PalB, SizeOf(PalB));
  end
  else
  begin
    Move(C64Pepto_R, PalR, SizeOf(PalR));
    Move(C64Pepto_G, PalG, SizeOf(PalG));
    Move(C64Pepto_B, PalB, SizeOf(PalB));
  end;

  if DitherMode = 2 then
  begin
    // Pattern dither 2x2 — czyta ORYGINALNE piksele (Hollywood: p_C64PreviewUpdate / p_FxC64)
    Bayer[0] := 0; Bayer[1] := 128; Bayer[2] := 192; Bayer[3] := 64;
    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        R := Row[X].rgbtRed;
        G := Row[X].rgbtGreen;
        B := Row[X].rgbtBlue;
        Lum := 0.299 * R + 0.587 * G + 0.114 * B;
        NearestDark := 0;
        NearestLight := 0;
        MDark := MaxInt;
        MLight := MaxInt;
        for I := 0 to 15 do
        begin
          PL := 0.299 * PalR[I] + 0.587 * PalG[I] + 0.114 * PalB[I];
          Dr := R - PalR[I];
          Dg := G - PalG[I];
          Db := B - PalB[I];
          D := Dr * Dr + Dg * Dg + Db * Db;
          if (PL <= Lum) and (D < MDark) then
          begin
            MDark := D;
            NearestDark := I;
          end;
          if (PL > Lum) and (D < MLight) then
          begin
            MLight := D;
            NearestLight := I;
          end;
        end;
        if MLight = MaxInt then NearestLight := NearestDark;
        if MDark = MaxInt then NearestDark := NearestLight;
        Threshold := Bayer[((X + GOX) mod 2) * 2 + ((Y + GOY) mod 2)];
        if Lum > Threshold then I := NearestLight else I := NearestDark;
        Row[X].rgbtRed := PalR[I];
        Row[X].rgbtGreen := PalG[I];
        Row[X].rgbtBlue := PalB[I];
      end;
    end;
  end
  else
    RemapToPalette(Bitmap, PalR, PalG, PalB, DitherMode = 0);
end;

procedure ApplyZXSpectrum(Bitmap: TBitmap; Dither: Boolean);
// 1:1 z p_FxZXSpectrum (image_fx_effects.hws:1194).
begin
  RemapToPalette(Bitmap, ZX_R, ZX_G, ZX_B, Dither);
end;

procedure ApplyC64Screen(Src, Dst: TBitmap; PalType, DitherMode: Integer);
// tryb wielobarwny: 160 x 200 szerokich pikseli, pole 4 x 8, kolor wspolny + 3
const
  cSpec: TRetroSpec = (ScreenW: 320; ScreenH: 200; PixelW: 2; BlockW: 4;
    Shared: True; ChromaW: 1.5; Grain: 0.2; Sat: 1.2; Contrast: 1.05);
begin
  if PalType = 1 then
    ApplyRetroScreen(Src, Dst, C64Colo_R, C64Colo_G, C64Colo_B, cSpec, DitherMode)
  else
    ApplyRetroScreen(Src, Dst, C64Pepto_R, C64Pepto_G, C64Pepto_B, cSpec, DitherMode);
end;

procedure ApplyZXScreen(Src, Dst: TBitmap; Dither: Boolean);
// 256 x 192, pole 8 x 8, dwa kolory tej samej jaskrawosci; roztrzasanie wzorem
const
  cSpec: TRetroSpec = (ScreenW: 256; ScreenH: 192; PixelW: 1; BlockW: 8;
    Shared: False; ChromaW: 2.0; Grain: 0.3; Sat: 1.6; Contrast: 1.1);
begin
  if Dither then
    ApplyRetroScreen(Src, Dst, ZX_R, ZX_G, ZX_B, cSpec, 2)
  else
    ApplyRetroScreen(Src, Dst, ZX_R, ZX_G, ZX_B, cSpec, 1);
end;

procedure ApplyGameBoy(Bitmap: TBitmap; PalType: Integer; Dither: Boolean);
// 1:1 z p_FxGameBoy (image_fx_effects.hws:1206).
// PalType: 0 = DMG (zielony), 1 = Pocket (szary).
begin
  if PalType = 1 then
    RemapToPalette(Bitmap, GBPocket_R, GBPocket_G, GBPocket_B, Dither)
  else
    RemapToPalette(Bitmap, GBDMG_R, GBDMG_G, GBDMG_B, Dither);
end;

procedure ApplyNES(Bitmap: TBitmap; Dither: Boolean);
// Paleta jak w p_FxNESNestopia (Hollywood, poprawiona 2026-11-07).
begin
  RemapToPalette(Bitmap, NES_R, NES_G, NES_B, Dither);
end;

procedure ApplyGameBoyScreen(Src, Dst: TBitmap; PalType: Integer; Dither, UseScreen: Boolean);
begin
  ApplyFixedScreen(Src, Dst, 160, 144, UseScreen,
    procedure(B: TBitmap)
    begin
      ApplyGameBoy(B, PalType, Dither);
    end);
end;

procedure ApplyNESScreen(Src, Dst: TBitmap; Dither, UseScreen: Boolean);
begin
  ApplyFixedScreen(Src, Dst, 256, 240, UseScreen,
    procedure(B: TBitmap)
    begin
      ApplyNES(B, Dither);
    end);
end;

procedure ApplyMacBlackWhite(Bitmap: TBitmap; Dither: Boolean);
// Czern i biel pierwszych Macintoshy. Roztrzasanie Atkinsona (autor MacPainta):
// szesciu sasiadow dostaje po 1/8 bledu, 2/8 przepada, stad czyste biele,
// glebokie czernie i mocny kontrast. Jasnosc wedlug ITU-R BT.601.
var
  W, H, X, Y, V, Err, Idx: Integer;
  Row: PRGBTripleArray;
  E0, E1, E2, Tmp: TArray<Integer>;   // bledy: wiersz biezacy i dwa nastepne
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
  // margines: 1 piksel z lewej, 2 z prawej (Idx = X + 1)
  SetLength(E0, W + 3);
  SetLength(E1, W + 3);
  SetLength(E2, W + 3);
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Idx := X + 1;
      V := (299 * Row[X].rgbtRed + 587 * Row[X].rgbtGreen +
        114 * Row[X].rgbtBlue + 500) div 1000;
      if Dither then V := V + E0[Idx] div 8;
      if V >= 128 then C := 255 else C := 0;
      if Dither then
      begin
        Err := V - C;
        Inc(E0[Idx + 1], Err);
        Inc(E0[Idx + 2], Err);
        Inc(E1[Idx - 1], Err);
        Inc(E1[Idx], Err);
        Inc(E1[Idx + 1], Err);
        Inc(E2[Idx], Err);
      end;
      Row[X].rgbtRed := C;
      Row[X].rgbtGreen := C;
      Row[X].rgbtBlue := C;
    end;
    if Dither then
    begin
      Tmp := E0;
      E0 := E1;
      E1 := E2;
      E2 := Tmp;
      FillChar(E2[0], Length(E2) * SizeOf(Integer), 0);
    end;
  end;
end;

procedure ApplyMacintosh(Bitmap: TBitmap; PalType: Integer; Dither: Boolean);
// PalType: 0 = czarno-biala, 1 = 16 kolorow, 2 = 256 kolorow.
// Palety systemowe Macintosha: 16 kolorow z zasobu clut 4 pliku System,
// 256 kolorow (clut 8) zgodne z plikiem z plyty z Macintosha (2026-12-27).
const
  Mac16_R: array[0..15] of Byte = ($FF, $FC, $FF, $DD, $F2, $46, $00, $02,
    $1F, $00, $56, $90, $C0, $80, $40, $00);
  Mac16_G: array[0..15] of Byte = ($FF, $F3, $64, $08, $08, $00, $00, $AB,
    $B7, $64, $2C, $71, $C0, $80, $40, $00);
  Mac16_B: array[0..15] of Byte = ($FF, $05, $02, $06, $84, $A5, $D4, $EA,
    $14, $11, $05, $3A, $C0, $80, $40, $00);
  Ramp: array[0..9] of Byte = ($EE, $DD, $BB, $AA, $88, $77, $55, $44, $22, $11);
var
  PalR, PalG, PalB: array[0..255] of Byte;
  I: Integer;
begin
  case PalType of
    1: RemapToPalette(Bitmap, Mac16_R, Mac16_G, Mac16_B, Dither);
    2:
      begin
        FillChar(PalR, SizeOf(PalR), 0);
        FillChar(PalG, SizeOf(PalG), 0);
        FillChar(PalB, SizeOf(PalB), 0);
        // 6 x 6 x 6 od bieli, bez czerni
        for I := 0 to 214 do
        begin
          PalR[I] := 255 - 51 * (I div 36);
          PalG[I] := 255 - 51 * (I div 6 mod 6);
          PalB[I] := 255 - 51 * (I mod 6);
        end;
        // po 10 stopni czerwieni, zieleni, niebieskiego i szarosci; 255 = czern
        for I := 0 to 9 do
        begin
          PalR[215 + I] := Ramp[I];
          PalG[225 + I] := Ramp[I];
          PalB[235 + I] := Ramp[I];
          PalR[245 + I] := Ramp[I];
          PalG[245 + I] := Ramp[I];
          PalB[245 + I] := Ramp[I];
        end;
        RemapToPalette(Bitmap, PalR, PalG, PalB, Dither);
      end;
  else
    ApplyMacBlackWhite(Bitmap, Dither);
  end;
end;

procedure ApplyMacintoshScreen(Src, Dst: TBitmap; PalType: Integer; Dither: Boolean;
  ScreenNo: Integer);
begin
  ApplyMacScreen(Src, Dst, ScreenNo,
    procedure(B: TBitmap)
    begin
      ApplyMacintosh(B, PalType, Dither);
    end);
end;

end.
