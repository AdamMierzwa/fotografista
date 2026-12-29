unit uQuantize;

interface

uses
  Vcl.Graphics, System.SysUtils;

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

// Kwantyzacja median cut. Zgodne z Hollywood QuantizeBrush({Colors = N}).
procedure DoQuantize(Bitmap: TBitmap; Colors: Integer; Dither: Boolean);

// Mapowanie pikseli na najbliższe kolory gotowej palety (najwyżej 64 kolory).
procedure MapToPalette(Bitmap: TBitmap; const Palette: TArray<TColor>; Dither: Boolean);

// Zwraca paletę `Colors` kolorów wyliczoną median cut (bez modyfikowania Bitmap
// i bez mapowania pikseli). Wykorzystywana do domyślnych kolorów DuoTone.
function QuantizePalette(Bitmap: TBitmap; Colors: Integer): TArray<TColor>;

type
  PColorCount = ^TColorCount;
  TColorCount = packed record
    B, G, R, Rest: Byte;   // skladowe w kolejnosci bajtow klucza $00RRGGBB
    C: Integer;            // liczba pikseli
  end;

  // pudelko = ciagly odcinek tablicy kolorow
  TColorBox = record
    First, Cnt: Integer;
  end;

  // Palety median cut jednego obrazu. Paleta N + 1 kolorów powstaje z palety N
  // przez podział jednego pudełka, więc kolejne liczby kolorów (suwak w oknie
  // Posteryzacja) nie wymagają liczenia od początku.
  TMedianCut = class
  private
    FCols: array of TColorCount;
    FBoxes: array of TColorBox;
    FPals: array of TArray<TColor>;   // FPals[I] = paleta I + 1 kolorów
    function BoxColor(const Box: TColorBox): TColor;
    function SplitBox: Boolean;
  public
    constructor Create(Bitmap: TBitmap);   // obraz niepusty
    function Palette(Colors: Integer): TArray<TColor>;
  end;

implementation

uses
  System.Generics.Collections, System.Math;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

procedure QSortColors(Cols: PColorCount; Lo, Hi, Ofs: Integer); forward;

constructor TMedianCut.Create(Bitmap: TBitmap);
// Histogram unikalnych kolorów. Liczniki w stronach po 4096 kolorów, zakładanych
// przy pierwszym użyciu: słownik dostaje każdy kolor raz, a nie raz na ciąg
// pikseli. Słownik zostaje, bo od kolejności jego kluczy (kolejność wystąpienia
// w obrazie) zależy wynik median cut.
var
  X, Y, I, N: Integer;
  Row: PRGBTripleArray;
  Key: Cardinal;
  Hist: TDictionary<Cardinal, Integer>;
  Pages: array of array of Integer;
begin
  inherited Create;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;

  SetLength(Pages, 4096);
  Hist := TDictionary<Cardinal, Integer>.Create;
  try
    for Y := 0 to Bitmap.Height - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to Bitmap.Width - 1 do
      begin
        Key := (Cardinal(Row[X].R) shl 16) or (Cardinal(Row[X].G) shl 8) or Cardinal(Row[X].B);
        if Pages[Key shr 12] = nil then
          SetLength(Pages[Key shr 12], 4096);
        if Pages[Key shr 12][Key and $FFF] = 0 then
          Hist.Add(Key, 0);
        Inc(Pages[Key shr 12][Key and $FFF]);
      end;
    end;

    N := Hist.Count;
    SetLength(FCols, N);
    I := 0;
    for Key in Hist.Keys do
    begin
      PCardinal(@FCols[I])^ := Key;
      FCols[I].C := Pages[Key shr 12][Key and $FFF];
      Inc(I);
    end;
  finally
    Hist.Free;
  end;

  SetLength(FBoxes, 1);
  FBoxes[0].First := 0;
  FBoxes[0].Cnt := N;
  SetLength(FPals, 1);
  FPals[0] := [BoxColor(FBoxes[0])];
end;

function TMedianCut.BoxColor(const Box: TColorBox): TColor;
// średnia ważona kolorów w pudełku
var
  J, CntSum: Integer;
  SumR, SumG, SumB: Int64;
begin
  // sumy w Int64: 255 * liczba pikseli przekracza Integer juz przy
  // ok. 8,5 mln jasnych pikseli w pudelku (przeglad Neona, porcja 11)
  CntSum := 0; SumR := 0; SumG := 0; SumB := 0;
  for J := Box.First to Box.First + Box.Cnt - 1 do
  begin
    SumR := SumR + Int64(FCols[J].R) * FCols[J].C;
    SumG := SumG + Int64(FCols[J].G) * FCols[J].C;
    SumB := SumB + Int64(FCols[J].B) * FCols[J].C;
    CntSum := CntSum + FCols[J].C;
  end;
  Result := (Integer(SumB div CntSum) shl 16) or (Integer(SumG div CntSum) shl 8) or
    Integer(SumR div CntSum);
end;

function TMedianCut.SplitBox: Boolean;
// Dzieli pudełko o największej liczbie kolorów wzdłuż najdłuższej osi i dopisuje
// paletę o jeden kolor większą. False = nie ma już czego dzielić.
var
  I, J, First, BoxIdx, BestBox, BestCnt, SplitAt, Mid, CntSum: Integer;
  Ofs, Rmin, Gmin, Bmin, Rmax, Gmax, Bmax: Integer;
  Pal: TArray<TColor>;
begin
  // pudełko do podziału = o największej liczbie kolorów
  BestBox := 0; BestCnt := -1;
  for I := 0 to Length(FBoxes) - 1 do
    if FBoxes[I].Cnt > BestCnt then
    begin
      BestCnt := FBoxes[I].Cnt;
      BestBox := I;
    end;
  if BestCnt < 2 then Exit(False);

  Rmin := 255; Gmin := 255; Bmin := 255;
  Rmax := 0; Gmax := 0; Bmax := 0;
  First := FBoxes[BestBox].First;
  for I := First to First + BestCnt - 1 do
  begin
    if FCols[I].R < Rmin then Rmin := FCols[I].R;
    if FCols[I].G < Gmin then Gmin := FCols[I].G;
    if FCols[I].B < Bmin then Bmin := FCols[I].B;
    if FCols[I].R > Rmax then Rmax := FCols[I].R;
    if FCols[I].G > Gmax then Gmax := FCols[I].G;
    if FCols[I].B > Bmax then Bmax := FCols[I].B;
  end;
  // najdłuższa oś; Ofs = bajt składowej w TColorCount (2=R, 1=G, 0=B)
  Ofs := 2;
  if (Gmax - Gmin) > (Rmax - Rmin) then Ofs := 1;
  if (Bmax - Bmin) > (Gmax - Gmin) then Ofs := 0;

  QSortColors(@FCols[First], 0, BestCnt - 1, Ofs);

  // punkt podziału — mediana ważona licznikami
  CntSum := 0;
  for J := 0 to BestCnt - 1 do
    CntSum := CntSum + FCols[First + J].C;
  Mid := CntSum div 2;
  SplitAt := 0; CntSum := 0;
  for J := 0 to BestCnt - 2 do
  begin
    CntSum := CntSum + FCols[First + J].C;
    if CntSum >= Mid then
    begin
      SplitAt := J + 1;
      Break;
    end;
  end;
  if SplitAt <= 0 then SplitAt := BestCnt div 2;
  if SplitAt <= 0 then SplitAt := 1;
  if SplitAt >= BestCnt then SplitAt := BestCnt div 2;
  if SplitAt <= 0 then Exit(False);

  // nowe pudełko = prawa część
  BoxIdx := Length(FBoxes);
  SetLength(FBoxes, BoxIdx + 1);
  FBoxes[BoxIdx].First := First + SplitAt;
  FBoxes[BoxIdx].Cnt := BestCnt - SplitAt;
  FBoxes[BestBox].Cnt := SplitAt;

  Pal := Copy(FPals[High(FPals)]);
  SetLength(Pal, BoxIdx + 1);
  Pal[BestBox] := BoxColor(FBoxes[BestBox]);
  Pal[BoxIdx] := BoxColor(FBoxes[BoxIdx]);
  SetLength(FPals, BoxIdx + 1);
  FPals[BoxIdx] := Pal;
  Result := True;
end;

function TMedianCut.Palette(Colors: Integer): TArray<TColor>;
begin
  Colors := Max(2, Min(64, Colors));
  while (Length(FPals) < Colors) and SplitBox do ;
  Result := FPals[Min(Colors, Length(FPals)) - 1];
end;

function QuantizePalette(Bitmap: TBitmap; Colors: Integer): TArray<TColor>;
var
  Cut: TMedianCut;
begin
  SetLength(Result, 0);
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Cut := TMedianCut.Create(Bitmap);
  try
    Result := Cut.Palette(Colors);
  finally
    Cut.Free;
  end;
end;

procedure QSortColors(Cols: PColorCount; Lo, Hi, Ofs: Integer);
// QuickSort wg składowej Ofs — sortowanie w miejscu (median cut wymaga O(n log n),
// insertion sort był O(n²) i zamulał przy dużych zdjęciach). Kolejność zamian
// wpływa na wynik median cut (równe wartości), więc jej nie zmieniać.
{$POINTERMATH ON}
var
  I, J: Integer;
  Pivot: Byte;
  Tmp: TColorCount;
  V: PByte;   // V[I * 8] = składowa koloru I
begin
  V := PByte(Cols) + Ofs;
  while Lo < Hi do
  begin
    I := Lo;
    J := Hi;
    Pivot := V[((Lo + Hi) div 2) * SizeOf(TColorCount)];
    while I <= J do
    begin
      while V[I * SizeOf(TColorCount)] < Pivot do Inc(I);
      while V[J * SizeOf(TColorCount)] > Pivot do Dec(J);
      if I <= J then
      begin
        Tmp := Cols[I];
        Cols[I] := Cols[J];
        Cols[J] := Tmp;
        Inc(I);
        Dec(J);
      end;
    end;
    // mniejszą część rekurencyjnie, większą iteracyjnie
    if (J - Lo) < (Hi - I) then
    begin
      QSortColors(Cols, Lo, J, Ofs);
      Lo := I;
    end
    else
    begin
      QSortColors(Cols, I, Hi, Ofs);
      Hi := J;
    end;
  end;
end;
{$POINTERMATH OFF}

procedure DoQuantize(Bitmap: TBitmap; Colors: Integer; Dither: Boolean);
// Posteryzacja — kwantyzacja całego obrazu do `Colors` kolorów (łącznie),
// algorytm median cut. Zgodne z Hollywood QuantizeBrush({Colors = N}).
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  MapToPalette(Bitmap, QuantizePalette(Bitmap, Colors), Dither);
end;

procedure MapToPalette(Bitmap: TBitmap; const Palette: TArray<TColor>; Dither: Boolean);
// Dithering: Floyd–Steinberg rozprasza błąd między kolorami palety.
var
  W, H, X, Y, I: Integer;
  Row: PRGBTripleArray;
  Pal: array of record R, G, B: Integer; end;
  ErrLineR, ErrNextR, ErrLineG, ErrNextG, ErrLineB, ErrNextB: array of Integer;
  R, G, B, QErrR, QErrG, QErrB: Integer;
  Bi, NewR, NewG, NewB: Integer;
  // najblizszy kolor palety z tablicy 2^24 (przy wiekszym obrazie)
  // i z przerywanym przeszukiwaniem; wynik bez zmian (2026-12-15)
  NearCache: array of Byte;  // $FF = jeszcze nie liczone (paleta <= 64)

  function NearestRaw(RR, GG, BB: Integer): Integer;
  var
    K, DD, DS, BD: Integer;
  begin
    Result := 0;
    BD := MaxInt;
    for K := 0 to Length(Pal) - 1 do
    begin
      DD := RR - Pal[K].R;
      DS := DD * DD;
      if DS >= BD then Continue;
      DD := GG - Pal[K].G;
      Inc(DS, DD * DD);
      if DS >= BD then Continue;
      DD := BB - Pal[K].B;
      Inc(DS, DD * DD);
      if DS < BD then
      begin
        BD := DS;
        Result := K;
      end;
    end;
  end;

  function Nearest(RR, GG, BB: Integer): Integer;
  var
    K: Integer;
  begin
    if NearCache = nil then Exit(NearestRaw(RR, GG, BB));
    K := (RR shl 16) or (GG shl 8) or BB;
    if NearCache[K] = $FF then
      NearCache[K] := NearestRaw(RR, GG, BB);
    Result := NearCache[K];
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Length(Palette) = 0) then Exit;

  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;

  SetLength(Pal, Length(Palette));
  for I := 0 to High(Palette) do
  begin
    Pal[I].R := Palette[I] and $FF;
    Pal[I].G := (Palette[I] shr 8) and $FF;
    Pal[I].B := (Palette[I] shr 16) and $FF;
  end;

  // Mapowanie pikseli do najbliższego koloru palety
  // (tablica 16 MB tylko przy wiekszym obrazie - przy podgladzie sie nie oplaca)
  if W * H >= 256 * 1024 then
  begin
    SetLength(NearCache, 1 shl 24);
    FillChar(NearCache[0], Length(NearCache), $FF);
  end;
  if Dither then
  begin
    SetLength(ErrLineR, W + 2); SetLength(ErrNextR, W + 2);
    SetLength(ErrLineG, W + 2); SetLength(ErrNextG, W + 2);
    SetLength(ErrLineB, W + 2); SetLength(ErrNextB, W + 2);
    for X := 0 to W + 1 do
    begin
      ErrLineR[X] := 0; ErrNextR[X] := 0;
      ErrLineG[X] := 0; ErrNextG[X] := 0;
      ErrLineB[X] := 0; ErrNextB[X] := 0;
    end;

    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        R := Row[X].R + ErrLineR[X] div 16;
        G := Row[X].G + ErrLineG[X] div 16;
        B := Row[X].B + ErrLineB[X] div 16;
        if R < 0 then R := 0 else if R > 255 then R := 255;
        if G < 0 then G := 0 else if G > 255 then G := 255;
        if B < 0 then B := 0 else if B > 255 then B := 255;

        // najbliższy kolor palety
        Bi := Nearest(R, G, B);
        NewR := Pal[Bi].R; NewG := Pal[Bi].G; NewB := Pal[Bi].B;
        QErrR := R - NewR; QErrG := G - NewG; QErrB := B - NewB;

        Row[X].R := ClampByte(NewR);
        Row[X].G := ClampByte(NewG);
        Row[X].B := ClampByte(NewB);

        ErrLineR[X + 1] := ErrLineR[X + 1] + QErrR * 7;
        if X > 0 then ErrNextR[X - 1] := ErrNextR[X - 1] + QErrR * 3;
        ErrNextR[X] := ErrNextR[X] + QErrR * 5;
        ErrNextR[X + 1] := ErrNextR[X + 1] + QErrR;

        ErrLineG[X + 1] := ErrLineG[X + 1] + QErrG * 7;
        if X > 0 then ErrNextG[X - 1] := ErrNextG[X - 1] + QErrG * 3;
        ErrNextG[X] := ErrNextG[X] + QErrG * 5;
        ErrNextG[X + 1] := ErrNextG[X + 1] + QErrG;

        ErrLineB[X + 1] := ErrLineB[X + 1] + QErrB * 7;
        if X > 0 then ErrNextB[X - 1] := ErrNextB[X - 1] + QErrB * 3;
        ErrNextB[X] := ErrNextB[X] + QErrB * 5;
        ErrNextB[X + 1] := ErrNextB[X + 1] + QErrB;
      end;
      for X := 0 to W + 1 do
      begin
        ErrLineR[X] := ErrNextR[X]; ErrNextR[X] := 0;
        ErrLineG[X] := ErrNextG[X]; ErrNextG[X] := 0;
        ErrLineB[X] := ErrNextB[X]; ErrNextB[X] := 0;
      end;
    end;
  end
  else
  begin
    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Bi := Nearest(Row[X].R, Row[X].G, Row[X].B);
        Row[X].R := ClampByte(Pal[Bi].R);
        Row[X].G := ClampByte(Pal[Bi].G);
        Row[X].B := ClampByte(Pal[Bi].B);
      end;
    end;
  end;
end;

end.
