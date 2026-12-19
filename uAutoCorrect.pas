unit uAutoCorrect;

// Automatyczna korekta (2026-12-16, BR-23): Automatyczne tony, Automatyczny
// kontrast, Automatyczne kolory - jedno klikniecie, bez okna; menu, makra
// (AUTOTONE, AUTOCONTRAST, AUTOCOLOR) i przetwarzanie wsadowe.
// Wersja ostrozna: z histogramu pomijane skrajne 0,1% pikseli z kazdej
// strony; zdjecie z pelnym zakresem zostaje prawie bez zmian; kanal prawie
// jednolity (zakres < cMinSpan) nie jest rozciagany.

interface

uses
  Vcl.Graphics;

procedure DoAutoTone(Bitmap: TBitmap);
procedure DoAutoContrast(Bitmap: TBitmap);
procedure DoAutoColor(Bitmap: TBitmap);

implementation

uses
  System.SysUtils, System.Math;

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  THist = array[0..255] of Int64;
  TLut = array[0..255] of Byte;

const
  cClip = 0.001;      // 0,1% pikseli z kazdej strony
  cMinSpan = 8;       // mniejszy zakres - kanal bez zmian
  // Automatyczne kolory: piksele prawie szare w polcieniach
  cNeutralChroma = 40;
  cNeutralLo = 40;
  cNeutralHi = 215;
  cNeutralMinShare = 0.005;
  cGammaMin = 0.7;
  cGammaMax = 1.4;

procedure Histograms(Bitmap: TBitmap; out HR, HG, HB: THist);
var
  X, Y: Integer;
  Row: PRGBTripleArray;
begin
  FillChar(HR, SizeOf(HR), 0);
  FillChar(HG, SizeOf(HG), 0);
  FillChar(HB, SizeOf(HB), 0);
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      Inc(HR[Row[X].R]);
      Inc(HG[Row[X].G]);
      Inc(HB[Row[X].B]);
    end;
  end;
end;

// Granice po pominieciu cClip z kazdej strony.
procedure ClipRange(const H: THist; out Lo, Hi: Integer);
var
  Total, Lim, Acc: Int64;
  I: Integer;
begin
  Total := 0;
  for I := 0 to 255 do Inc(Total, H[I]);
  Lim := Trunc(Total * cClip);
  Acc := 0;
  Lo := 0;
  for I := 0 to 255 do
  begin
    Inc(Acc, H[I]);
    if Acc > Lim then begin Lo := I; Break; end;
  end;
  Acc := 0;
  Hi := 255;
  for I := 255 downto 0 do
  begin
    Inc(Acc, H[I]);
    if Acc > Lim then begin Hi := I; Break; end;
  end;
end;

procedure StretchLut(Lo, Hi: Integer; out L: TLut);
var
  I: Integer;
begin
  if Hi - Lo < cMinSpan then
  begin
    for I := 0 to 255 do L[I] := I;
    Exit;
  end;
  for I := 0 to 255 do
    L[I] := EnsureRange(Round((I - Lo) * 255 / (Hi - Lo)), 0, 255);
end;

procedure ApplyLuts(Bitmap: TBitmap; const LR, LG, LB: TLut);
var
  X, Y: Integer;
  Row: PRGBTripleArray;
begin
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      Row[X].R := LR[Row[X].R];
      Row[X].G := LG[Row[X].G];
      Row[X].B := LB[Row[X].B];
    end;
  end;
end;

function Prepare(Bitmap: TBitmap): Boolean;
begin
  // obraz w programie jest 24-bitowy (jak DoGray); inny format - bez zmian
  Result := (Bitmap <> nil) and (Bitmap.Width > 0) and (Bitmap.Height > 0) and
    (Bitmap.PixelFormat = pf24bit);
end;

procedure ToneLuts(Bitmap: TBitmap; out LR, LG, LB: TLut);
var
  HR, HG, HB: THist;
  Lo, Hi: Integer;
begin
  Histograms(Bitmap, HR, HG, HB);
  ClipRange(HR, Lo, Hi); StretchLut(Lo, Hi, LR);
  ClipRange(HG, Lo, Hi); StretchLut(Lo, Hi, LG);
  ClipRange(HB, Lo, Hi); StretchLut(Lo, Hi, LB);
end;

// Kazdy kanal osobno od czerni do bieli (Auto Tone).
procedure DoAutoTone(Bitmap: TBitmap);
var
  LR, LG, LB: TLut;
begin
  if not Prepare(Bitmap) then Exit;
  ToneLuts(Bitmap, LR, LG, LB);
  ApplyLuts(Bitmap, LR, LG, LB);
end;

// Wspolny histogram trzech kanalow, to samo rozciagniecie dla kazdego -
// barwy bez zmian (Auto Contrast).
procedure DoAutoContrast(Bitmap: TBitmap);
var
  HR, HG, HB, HS: THist;
  I, Lo, Hi: Integer;
  L: TLut;
begin
  if not Prepare(Bitmap) then Exit;
  Histograms(Bitmap, HR, HG, HB);
  for I := 0 to 255 do HS[I] := HR[I] + HG[I] + HB[I];
  ClipRange(HS, Lo, Hi);
  StretchLut(Lo, Hi, L);
  ApplyLuts(Bitmap, L, L, L);
end;

// Jak tony, potem polcienie prawie szarych pikseli sprowadzone do szarosci
// gamma kazdego kanalu (Auto Color); bez dosc szarych pikseli - same tony.
procedure DoAutoColor(Bitmap: TBitmap);
var
  LR, LG, LB: TLut;
  X, Y, R, G, B, Mx, Mn, Lum: Integer;
  Row: PRGBTripleArray;
  SR, SG, SB, Cnt: Int64;
  M, MR, MG, MB: Double;

  procedure GammaLut(var L: TLut; Mc: Double);
  var
    I: Integer;
    Gm: Double;
  begin
    if (Mc <= 1) or (Mc >= 254) or (M <= 1) or (M >= 254) then Exit;
    Gm := EnsureRange(Ln(M / 255) / Ln(Mc / 255), cGammaMin, cGammaMax);
    for I := 0 to 255 do
      L[I] := EnsureRange(Round(255 * Power(L[I] / 255, Gm)), 0, 255);
  end;

begin
  if not Prepare(Bitmap) then Exit;
  ToneLuts(Bitmap, LR, LG, LB);
  SR := 0; SG := 0; SB := 0; Cnt := 0;
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      R := LR[Row[X].R];
      G := LG[Row[X].G];
      B := LB[Row[X].B];
      Mx := Max(R, Max(G, B));
      Mn := Min(R, Min(G, B));
      Lum := (R * 299 + G * 587 + B * 114) div 1000;
      if (Mx - Mn < cNeutralChroma) and (Lum >= cNeutralLo) and
        (Lum <= cNeutralHi) then
      begin
        Inc(SR, R); Inc(SG, G); Inc(SB, B); Inc(Cnt);
      end;
    end;
  end;
  if Cnt >= Int64(Bitmap.Width) * Bitmap.Height * cNeutralMinShare then
  begin
    MR := SR / Cnt; MG := SG / Cnt; MB := SB / Cnt;
    M := (MR + MG + MB) / 3;
    GammaLut(LR, MR);
    GammaLut(LG, MG);
    GammaLut(LB, MB);
  end;
  ApplyLuts(Bitmap, LR, LG, LB);
end;

end.
