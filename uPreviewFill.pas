unit uPreviewFill;

// Uzupelnianie brakujacej czesci uszkodzonego zdjecia JPEG (2026-12-26).
// Zdjecie uciete albo nadpisane otwiera sie z jednolita koncowka (GDI+: szara).
// W jej miejsce wchodzi powiekszona miniatura z tego samego pliku.
//   1. Koncowka liczona od konca calymi blokami JPEG, w kolejnosci zapisu:
//      granica jest schodkiem, a szarosci w zdrowej czesci zostaja.
//   2. Miniatura porownana z ocalala czescia pasami. Pasy tuz nad koncowka,
//      ktore do niej nie pasuja, to zle rozkodowane dane - tez do uzupelnienia.
//      Miniatura innego zdjecia odpada w calosci.
//   3. Kolory miniatury dopasowane do ocalalej czesci, powiekszenie dwuszescienne,
//      wtopienie na szerokosc bloku.
// Modul dziala na obrazie sprzed obrotu z EXIF: bloki leza wtedy w kolejnosci zapisu.

interface

uses
  System.SysUtils, System.Math, Vcl.Graphics;

type
  // Uzupelniona czesc: od X w wierszach Top..Top+StepH-1, nizej cala szerokosc
  TFilledPart = record
    X, Top, StepH: Integer;
  end;

// ABmp, ASmall: pf24bit. ABlockW, ABlockH: blok JPEG (8 albo 16 pikseli).
// False: nie ma czego uzupelnic albo miniatura nie pasuje; ABmp bez zmian.
function FillMissingPart(ABmp, ASmall: TBitmap; ABlockW, ABlockH: Integer;
  out APart: TFilledPart): Boolean;
// True: w ktoryms rogu jest szarosc, ktora dekoder zostawia zamiast brakujacych
// danych. Tylko podejrzenie, rozstrzyga FillMissingPart.
function HasGrayCorner(ABmp: TBitmap): Boolean;

implementation

const
  cCols = 32;                    // kolumn przy porownaniu z miniatura
  cMinBands = 4;                 // tyle pasow musi ocalec
  cBadBand = 30;                 // srednia roznica: pas nie pasuje do miniatury
  cMaxDiff = 20;                 // srednia roznica calej ocalalej czesci
  cMinLoss = 10;                 // tyle miniatura musi sie roznic od koncowki

type
  TRowPtrs = TArray<PByte>;
  TBand = array[0..cCols - 1, 0..2] of Double;

function RowsOf(ABmp: TBitmap): TRowPtrs;
var
  Y: Integer;
begin
  SetLength(Result, ABmp.Height);
  for Y := 0 to ABmp.Height - 1 do
    Result[Y] := ABmp.ScanLine[Y];
end;

// Liczba ocalalych blokow, liczac od poczatku zdjecia.
function CountGoodBlocks(const ARows: TRowPtrs; AW, AH, ABlockW, ABlockH,
  ANx, ANy: Integer): Integer;
var
  Last: array[0..2] of Integer;
  C, BX, BY: Integer;

  // brzeg bloku pominiety: dekoder zabarwia go kolorem sasiada
  function IsFlat: Boolean;
  var
    X, Y, X0, X1, Y0, Y1, K: Integer;
    P: PByte;
  begin
    X0 := BX * ABlockW;
    X1 := Min(AW, X0 + ABlockW) - 1;
    Y0 := BY * ABlockH;
    Y1 := Min(AH, Y0 + ABlockH) - 1;
    if X1 - X0 >= 6 then
    begin
      Inc(X0, 2);
      Dec(X1, 2);
    end;
    if Y1 - Y0 >= 6 then
    begin
      Inc(Y0, 2);
      Dec(Y1, 2);
    end;
    for Y := Y0 to Y1 do
    begin
      P := ARows[Y];
      Inc(P, X0 * 3);
      for X := X0 to X1 do
        for K := 0 to 2 do
        begin
          if Abs(P^ - Last[K]) > 2 then Exit(False);
          Inc(P);
        end;
    end;
    Result := True;
  end;

var
  P: PByte;
begin
  P := ARows[AH - 1];
  Inc(P, (AW - 1) * 3);
  for C := 0 to 2 do
  begin
    Last[C] := P^;
    Inc(P);
  end;
  Result := ANx * ANy;
  while Result > 0 do
  begin
    BY := (Result - 1) div ANx;
    BX := (Result - 1) mod ANx;
    if not IsFlat then Break;
    Dec(Result);
  end;
end;

// Srednia w prostokacie [AX0, AX1) x [AY0, AY1), co najmniej jeden piksel.
procedure MeanOf(const ARows: TRowPtrs; AW, AH, AX0, AX1, AY0, AY1: Integer;
  out AB, AG, AR: Double);
var
  X, Y: Integer;
  SB, SG, SR: Int64;
  N: Double;
  P: PByte;
begin
  AX0 := EnsureRange(AX0, 0, AW - 1);
  AX1 := EnsureRange(AX1, AX0 + 1, AW);
  AY0 := EnsureRange(AY0, 0, AH - 1);
  AY1 := EnsureRange(AY1, AY0 + 1, AH);
  SB := 0;
  SG := 0;
  SR := 0;
  for Y := AY0 to AY1 - 1 do
  begin
    P := ARows[Y];
    Inc(P, AX0 * 3);
    for X := AX0 to AX1 - 1 do
    begin
      Inc(SB, P^);
      Inc(P);
      Inc(SG, P^);
      Inc(P);
      Inc(SR, P^);
      Inc(P);
    end;
  end;
  N := (AX1 - AX0) * (AY1 - AY0);
  AB := SB / N;
  AG := SG / N;
  AR := SR / N;
end;

// Srednia roznica pikseli prostokata od koloru AColor (trzy bajty).
procedure MeanDiff(const ARows: TRowPtrs; AW, AH, AX0, AX1, AY0, AY1: Integer;
  AColor: PByte; out ADiff: Double);
var
  X, Y, C: Integer;
  Color: array[0..2] of Integer;
  Sum: Int64;
  P: PByte;
begin
  for C := 0 to 2 do
  begin
    Color[C] := AColor^;
    Inc(AColor);
  end;
  AX0 := EnsureRange(AX0, 0, AW - 1);
  AX1 := EnsureRange(AX1, AX0 + 1, AW);
  AY0 := EnsureRange(AY0, 0, AH - 1);
  AY1 := EnsureRange(AY1, AY0 + 1, AH);
  Sum := 0;
  for Y := AY0 to AY1 - 1 do
  begin
    P := ARows[Y];
    Inc(P, AX0 * 3);
    for X := AX0 to AX1 - 1 do
      for C := 0 to 2 do
      begin
        Inc(Sum, Abs(P^ - Color[C]));
        Inc(P);
      end;
  end;
  ADiff := Sum / ((AX1 - AX0) * (AY1 - AY0) * 3);
end;

function HasGrayCorner(ABmp: TBitmap): Boolean;

  // wycinek 12 x 4 piksele, dwa piksele od brzegu
  function IsGray(ALeft, ATop: Integer): Boolean;
  var
    X, Y: Integer;
    P: PByte;
  begin
    for Y := ATop to ATop + 3 do
    begin
      P := ABmp.ScanLine[Y];
      Inc(P, ALeft * 3);
      for X := 0 to 12 * 3 - 1 do
      begin
        if Abs(P^ - 128) > 2 then Exit(False);
        Inc(P);
      end;
    end;
    Result := True;
  end;

begin
  Result := False;
  if (ABmp.PixelFormat <> pf24bit) or (Min(ABmp.Width, ABmp.Height) < 32) then Exit;
  Result := IsGray(ABmp.Width - 14, ABmp.Height - 6) or IsGray(2, ABmp.Height - 6) or
    IsGray(ABmp.Width - 14, 2) or IsGray(2, 2);
end;

// Waga interpolacji dwuszesciennej (Catmull-Rom).
function Cubic(T: Double): Double;
begin
  T := Abs(T);
  if T < 1 then
    Result := (1.5 * T - 2.5) * T * T + 1
  else if T < 2 then
    Result := ((-0.5 * T + 2.5) * T - 4) * T + 2
  else
    Result := 0;
end;

function FillMissingPart(ABmp, ASmall: TBitmap; ABlockW, ABlockH: Integer;
  out APart: TFilledPart): Boolean;
var
  Img, Sm: TRowPtrs;
  W, H, SW, SH, Nx, Ny, Good, BandH, Bands, Kept: Integer;
  I, X, Y, C, F, N, Feather, SrcY, DX, DY: Integer;
  Ratio, CropX, CropY, CropW, CropH, Pos, Wgt, V, D, Total: Double;
  SumA, SumG, SumAA, SumAG, VarA: Double;
  Big, Small: TArray<TBand>;
  Diff, Line: TArray<Double>;
  Gain, Offs: array[0..2] of Double;
  IdxX: TArray<Integer>;
  WgtX: TArray<Double>;
  P: PByte;
begin
  Result := False;
  APart := Default(TFilledPart);
  W := ABmp.Width;
  H := ABmp.Height;
  SW := ASmall.Width;
  SH := ASmall.Height;
  if (Min(W, H) < 32) or (Min(SW, SH) < 16) or (Min(ABlockW, ABlockH) < 8) then Exit;
  Img := RowsOf(ABmp);
  Sm := RowsOf(ASmall);

  Nx := (W + ABlockW - 1) div ABlockW;
  Ny := (H + ABlockH - 1) div ABlockH;
  Good := CountGoodBlocks(Img, W, H, ABlockW, ABlockH, Nx, Ny);
  // mniej niz jeden wiersz pikseli: jednolity rog zdrowego zdjecia
  if (Good = 0) or (Int64(Nx * Ny - Good) * ABlockW * ABlockH < W) then Exit;

  // inne proporcje: miniatura ma czarne pasy, liczy sie jej srodek
  Ratio := (W / H) / (SW / SH);
  if (Ratio > 1.4) or (Ratio < 1 / 1.4) then Exit;
  CropX := 0;
  CropY := 0;
  CropW := SW;
  CropH := SH;
  if Ratio > 1.015 then
  begin
    CropH := SH / Ratio;
    CropY := (SH - CropH) / 2;
  end
  else if Ratio < 0.985 then
  begin
    CropW := SW * Ratio;
    CropX := (SW - CropW) / 2;
  end;

  // pas: co najmniej dwa wiersze miniatury, wielokrotnosc bloku
  BandH := Max(ABlockH, (2 * H div SH + ABlockH - 1) div ABlockH * ABlockH);
  Bands := (Good div Nx) * ABlockH div BandH;
  if Bands < cMinBands then Exit;
  SetLength(Big, Bands);
  SetLength(Small, Bands);
  SetLength(Diff, Bands);
  for I := 0 to Bands - 1 do
  begin
    Diff[I] := 0;
    for X := 0 to cCols - 1 do
    begin
      MeanOf(Img, W, H, Round(X * W / cCols), Round((X + 1) * W / cCols),
        I * BandH, (I + 1) * BandH, Big[I][X, 0], Big[I][X, 1], Big[I][X, 2]);
      MeanOf(Sm, SW, SH, Round(CropX + CropW * X / cCols),
        Round(CropX + CropW * (X + 1) / cCols),
        Round(CropY + CropH * I * BandH / H),
        Round(CropY + CropH * (I + 1) * BandH / H),
        Small[I][X, 0], Small[I][X, 1], Small[I][X, 2]);
      for C := 0 to 2 do
        Diff[I] := Diff[I] + Abs(Big[I][X, C] - Small[I][X, C]) / (cCols * 3);
    end;
  end;
  Kept := Bands;
  while (Kept > 0) and (Diff[Kept - 1] > cBadBand) do
    Dec(Kept);
  if Kept < cMinBands then Exit;
  Total := 0;
  for I := 0 to Kept - 1 do
    Total := Total + Diff[I];
  if Total / Kept > cMaxDiff then Exit;

  // ostatni ocalaly blok bywa juz zle rozkodowany: tez do uzupelnienia
  if Kept = Bands then
  begin
    APart.X := (Good - 1) mod Nx * ABlockW;
    APart.Top := (Good - 1) div Nx * ABlockH;
  end
  else
  begin
    APart.X := 0;
    APart.Top := Kept * BandH;
  end;
  APart.StepH := ABlockH;

  // koncowka zgodna z miniatura: zdjecie naprawde ma tam jednolity kolor
  P := Img[H - 1];
  Inc(P, (W - 1) * 3);
  MeanDiff(Sm, SW, SH, Round(CropX), Round(CropX + CropW),
    Round(CropY + CropH * (APart.Top + ABlockH) / H), Round(CropY + CropH), P, V);
  if V < cMinLoss then Exit;

  // kolor zdjecia = Gain * kolor miniatury + Offs, bez miejsc przeswietlonych
  for C := 0 to 2 do
  begin
    Gain[C] := 1;
    Offs[C] := 0;
    N := 0;
    SumA := 0;
    SumG := 0;
    SumAA := 0;
    SumAG := 0;
    for I := 0 to Kept - 1 do
      for X := 0 to cCols - 1 do
        if (Small[I][X, C] <= 250) and (Big[I][X, C] <= 250) then
        begin
          Inc(N);
          SumA := SumA + Small[I][X, C];
          SumG := SumG + Big[I][X, C];
          SumAA := SumAA + Small[I][X, C] * Small[I][X, C];
          SumAG := SumAG + Small[I][X, C] * Big[I][X, C];
        end;
    if N < 16 then Continue;
    VarA := SumAA / N - (SumA / N) * (SumA / N);
    if VarA > 100 then
      Gain[C] := EnsureRange((SumAG / N - (SumA / N) * (SumG / N)) / VarA, 0.7, 1.4);
    Offs[C] := (SumG - Gain[C] * SumA) / N;
  end;

  SetLength(IdxX, W * 4);
  SetLength(WgtX, W * 4);
  for X := 0 to W - 1 do
  begin
    Pos := CropX + (X + 0.5) * CropW / W - 0.5;
    F := Floor(Pos);
    for I := 0 to 3 do
    begin
      IdxX[X * 4 + I] := EnsureRange(F - 1 + I, 0, SW - 1) * 3;
      WgtX[X * 4 + I] := Cubic(Pos - (F - 1 + I));
    end;
  end;

  Feather := Max(ABlockW, ABlockH);
  SetLength(Line, SW * 3);
  for Y := Max(0, APart.Top - Feather) to H - 1 do
  begin
    for X := 0 to SW * 3 - 1 do
      Line[X] := 0;
    Pos := CropY + (Y + 0.5) * CropH / H - 0.5;
    F := Floor(Pos);
    for I := 0 to 3 do
    begin
      Wgt := Cubic(Pos - (F - 1 + I));
      SrcY := EnsureRange(F - 1 + I, 0, SH - 1);
      P := Sm[SrcY];
      for X := 0 to SW * 3 - 1 do
      begin
        Line[X] := Line[X] + Wgt * P^;
        Inc(P);
      end;
    end;
    for X := 0 to W - 1 do
    begin
      // odleglosc od uzupelnianej czesci: prawa strona schodka albo wiersze pod nim
      DX := Max(0, APart.X - X);
      DY := Max(0, APart.Top - Y);
      D := Sqrt(DX * DX + DY * DY);
      if APart.Top + APart.StepH - Y < D then
        D := Max(0, APart.Top + APart.StepH - Y);
      if D >= Feather then Continue;
      Wgt := 1 - D / Feather;
      P := Img[Y];
      Inc(P, X * 3);
      for C := 0 to 2 do
      begin
        V := 0;
        for I := X * 4 to X * 4 + 3 do
          V := V + WgtX[I] * Line[IdxX[I] + C];
        V := (V * Gain[C] + Offs[C]) * Wgt + P^ * (1 - Wgt);
        P^ := EnsureRange(Integer(Round(V)), 0, 255);
        Inc(P);
      end;
    end;
  end;
  Result := True;
end;

end.
