unit uAutoCorrect;

// Automatyczna korekta (2026-12-16, BR-23): Automatyczne tony, Automatyczny
// kontrast, Automatyczne kolory - jedno klikniecie, bez okna; menu, makra
// (AUTOTONE, AUTOCONTRAST, AUTOCOLOR) i przetwarzanie wsadowe.
// Wersja ostrozna: z histogramu pomijane skrajne 0,1% pikseli z kazdej
// strony; zdjecie z pelnym zakresem zostaje prawie bez zmian; kanal prawie
// jednolity (zakres < cMinSpan) nie jest rozciagany.
// Automatyczna jasnosc (2026-12-21, AUTOBRIGHT): pozostale tryby tylko
// rozciagaja zakres, wiec zdjecie z pelnym zakresem i ciemnymi polcieniami
// (pochmurny dzien, jasne niebo) zostawalo bez zmian. Tu krzywa polcieni:
// mediana jasnosci L* (Lab) przesuwana w strone cBrTarget; czern i biel na
// miejscu. Zmienia sie samo L*, a* i b* prawie stoja (cBrChroma): pierwsza
// wersja mnozyla kanaly RGB i razem z jasnoscia rosla nasycenie - autobus
// jaskrawy, kamien rozowo-zolty, fasada plaska (test autora, DSC01067).

interface

uses
  Vcl.Graphics;

procedure DoAutoTone(Bitmap: TBitmap);
procedure DoAutoContrast(Bitmap: TBitmap);
procedure DoAutoColor(Bitmap: TBitmap);
procedure DoAutoBrightness(Bitmap: TBitmap);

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
  // Automatyczna jasnosc (prototyp: tools/tmp/autobright_lab.py)
  cBrTarget = 0.45;     // docelowa mediana L*/100
  cBrToe = 0.03;        // przesuniecie krzywej: ogranicza podnoszenie czerni
  cBrDeadLo = 0.15;     // |ln(mediana/cel)| ponizej - bez zmian
  cBrDeadSpan = 0.35;   // dalej pelna korekta (gladkie przejscie)
  cBrGammaMin = 0.6;    // najmocniejsze rozjasnienie (mocniej splaszcza)
  cBrGammaMax = 1.6;
  cBrChroma = 0.3;      // a*, b* razy (nowe L / stare L)^cBrChroma
  cBrSteps = 4096;      // tablice f(t) Lab i liniowe -> sRGB
  // sRGB (D65) <-> XYZ, biel odniesienia
  cXn = 0.95047;
  cZn = 1.08883;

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

// Krzywa polcieni: gamma z przesunieciem cBrToe (skonczone nachylenie przy
// czerni, cienie nie robia sie szare); f(0) = 0, f(1) = 1.
function BrCurve(X, G: Double): Double;
var
  C0: Double;
begin
  C0 := Power(cBrToe, G);
  Result := (Power(X + cBrToe, G) - C0) / (Power(1 + cBrToe, G) - C0);
end;

// Wartosc z tablicy o cBrSteps + 1 punktach na odcinku 0..1, z interpolacja.
function BrLut(const T: array of Double; V: Double): Double;
var
  P: Double;
  I: Integer;
begin
  if V <= 0 then Exit(T[0]);
  if V >= 1 then Exit(T[cBrSteps]);
  P := V * cBrSteps;
  I := Trunc(P);
  Result := T[I] + (T[I + 1] - T[I]) * (P - I);
end;

// f(t) z definicji Lab i odwrotna
function LabF(T: Double): Double;
begin
  if T > 216 / 24389 then
    Result := Power(T, 1 / 3)
  else
    Result := (24389 / 27 * T + 16) / 116;
end;

function LabFInv(T: Double): Double;
begin
  if T * T * T > 216 / 24389 then
    Result := T * T * T
  else
    Result := (116 * T - 16) / (24389 / 27);
end;

procedure DoAutoBrightness(Bitmap: TBitmap);
var
  H: array[0..1000] of Int64;
  LinLut: array[0..255] of Double;
  FLut, SrgbLut, CurveLut, ChromaLut: array[0..cBrSteps] of Double;
  X, Y, I: Integer;
  Row: PRGBTripleArray;
  Total, Acc: Int64;
  M, D, S, G, Lo, Hi, V, L, LNew, K: Double;
  RL, GL, BL, XX, YY, ZZ, FX, FY, FZ, A, B: Double;

  function LinOf(C: Byte): Double;
  begin
    Result := LinLut[C];
  end;

begin
  if not Prepare(Bitmap) then Exit;
  for I := 0 to 255 do
  begin
    V := I / 255;
    if V <= 0.04045 then
      LinLut[I] := V / 12.92
    else
      LinLut[I] := Power((V + 0.055) / 1.055, 2.4);
  end;
  for I := 0 to cBrSteps do
  begin
    V := I / cBrSteps;
    FLut[I] := LabF(V);
    if V <= 0.0031308 then
      SrgbLut[I] := V * 12.92 * 255
    else
      SrgbLut[I] := (1.055 * Power(V, 1 / 2.4) - 0.055) * 255;
  end;

  // mediana L* (nie srednia: jasne niebo jej nie zawyza)
  FillChar(H, SizeOf(H), 0);
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      YY := 0.2126729 * LinOf(Row[X].R) + 0.7151522 * LinOf(Row[X].G) +
        0.0721750 * LinOf(Row[X].B);
      L := 116 * BrLut(FLut, YY) - 16;
      Inc(H[EnsureRange(Round(L * 10), 0, 1000)]);
    end;
  end;
  Total := Int64(Bitmap.Width) * Bitmap.Height;
  Acc := 0;
  I := 0;
  while I < 1000 do
  begin
    Inc(Acc, H[I]);
    if Acc * 2 >= Total then Break;
    Inc(I);
  end;
  M := EnsureRange(I / 1000, 0.005, 0.995);
  // poprawnie naswietlone zostaje bez zmian, dalej korekta narasta gladko
  D := Abs(Ln(M / cBrTarget));
  S := EnsureRange((D - cBrDeadLo) / cBrDeadSpan, 0, 1);
  S := S * S * (3 - 2 * S);
  if S <= 0 then Exit;
  // gamma, przy ktorej krzywa przenosi mediane na cel (polowienie)
  Lo := cBrGammaMin * 0.5;
  Hi := cBrGammaMax * 2;
  for I := 1 to 60 do
  begin
    G := (Lo + Hi) / 2;
    if BrCurve(M, G) > cBrTarget then Lo := G else Hi := G;
  end;
  G := EnsureRange(1 + ((Lo + Hi) / 2 - 1) * S, cBrGammaMin, cBrGammaMax);
  if Abs(G - 1) < 0.01 then Exit;
  // nowe L*/100 i mnoznik a*, b* jako funkcje starego L*/100
  for I := 0 to cBrSteps do
  begin
    V := I / cBrSteps;
    CurveLut[I] := BrCurve(V, G);
    ChromaLut[I] := Power(EnsureRange((CurveLut[I] + 0.01) / (V + 0.01),
      0.5, 2), cBrChroma);
  end;

  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      RL := LinOf(Row[X].R);
      GL := LinOf(Row[X].G);
      BL := LinOf(Row[X].B);
      XX := (0.4124564 * RL + 0.3575761 * GL + 0.1804375 * BL) / cXn;
      YY := 0.2126729 * RL + 0.7151522 * GL + 0.0721750 * BL;
      ZZ := (0.0193339 * RL + 0.1191920 * GL + 0.9503041 * BL) / cZn;
      FX := BrLut(FLut, XX);
      FY := BrLut(FLut, YY);
      FZ := BrLut(FLut, ZZ);
      L := EnsureRange((116 * FY - 16) / 100, 0, 1);
      A := 500 * (FX - FY);
      B := 200 * (FY - FZ);
      // samo L* wedlug krzywej, a* i b* prawie bez zmian
      LNew := BrLut(CurveLut, L);
      K := BrLut(ChromaLut, L);
      FY := (LNew * 100 + 16) / 116;
      FX := FY + A * K / 500;
      FZ := FY - B * K / 200;
      XX := LabFInv(FX) * cXn;
      YY := LabFInv(FY);
      ZZ := LabFInv(FZ) * cZn;
      RL := 3.2404542 * XX - 1.5371385 * YY - 0.4985314 * ZZ;
      GL := -0.9692660 * XX + 1.8760108 * YY + 0.0415560 * ZZ;
      BL := 0.0556434 * XX - 0.2040259 * YY + 1.0572252 * ZZ;
      Row[X].R := EnsureRange(Round(BrLut(SrgbLut, RL)), 0, 255);
      Row[X].G := EnsureRange(Round(BrLut(SrgbLut, GL)), 0, 255);
      Row[X].B := EnsureRange(Round(BrLut(SrgbLut, BL)), 0, 255);
    end;
  end;
end;

end.
