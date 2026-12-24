unit uAffineBlur;

// Rozmycie wzdluz drogi probek (2026-12-20): Rozmycie ruchu, Wiatr,
// Rozmycie promieniste (najazd i obrot). Zamiast sumowac na kazdy piksel tyle
// probek, ile pikseli ma droga, kolejne przejscia biora po dwie probki, kazde
// z polowa przesuniecia poprzedniego (1/2, 1/4, 1/8 drogi...). Po n
// przejsciach wychodzi rowny rozklad 2^n probek na calej drodze, a koszt to
// 2n probek dwuliniowych na piksel - tak samo szybko dla smugi 10 i 1000 px.
// Przesuniecia (ruch), skale wokol punktu (najazd) i obroty wokol punktu
// sa przemienne, wiec kolejnosc przejsc nie zmienia wyniku.

{$Q-}{$R-}

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Graphics;

type
  TPathKind = (
    pkLine,          // odcinek Amount px w kierunku Angle, piksel w srodku
    pkLineOneSided,  // odcinek Amount px pod wiatr: tresc ciagnie sie w strone Angle
    pkZoom,          // skala wokol (CX, CY): Amount = rozpietosc skali (0,5 = +-25%)
    pkSpin);         // obrot wokol (CX, CY): Amount = kat calkowity w radianach

// Bitmapa 24-bit. Angle w stopniach: 0 = w prawo, 90 = do gory.
// CX, CY - srodek w pikselach bitmapy (najazd i obrot).
procedure PathBlur(Bitmap: TBitmap; Kind: TPathKind; Amount, Angle, CX, CY: Double);
// Liczba pseudolosowa 0..1 z liczby calkowitej, ta sama przy kazdym wywolaniu
// (podglad i pelny obraz, makro, wsad).
function Hash01(N: Integer): Double;

implementation

type
  TAffine = record
    A, B, C, D, E, F: Double;   // x' = A*x + B*y + C;  y' = D*x + E*y + F
  end;

function Hash01(N: Integer): Double;
var
  H: Cardinal;
begin
  H := Cardinal(N) * 2654435761;
  H := H xor (H shr 15);
  H := H * 2246822519;
  H := H xor (H shr 13);
  H := H * 3266489917;
  H := H xor (H shr 16);
  Result := (H and $FFFFFF) / $1000000;
end;

function AffineShift(T, CosA, SinA: Double): TAffine;
begin
  // os Y ekranu w dol: kat 90 stopni = do gory
  Result.A := 1; Result.B := 0; Result.C := T * CosA;
  Result.D := 0; Result.E := 1; Result.F := -T * SinA;
end;

function AffineScale(S, CX, CY: Double): TAffine;
begin
  Result.A := S; Result.B := 0; Result.C := CX * (1 - S);
  Result.D := 0; Result.E := S; Result.F := CY * (1 - S);
end;

function AffineRotate(T, CX, CY: Double): TAffine;
var
  C, S: Double;
begin
  C := Cos(T);
  S := Sin(T);
  Result.A := C; Result.B := -S; Result.C := CX - C * CX + S * CY;
  Result.D := S; Result.E := C;  Result.F := CY - S * CX - C * CY;
end;

// Probka dwuliniowa z bufora BGR (W x H, bez wyrownania wierszy); poza
// obrazem - piksel z krawedzi.
procedure Bilinear(const Src: TBytes; W, H: Integer; X, Y: Double;
  out B0, G0, R0: Integer); inline;
var
  XI, YI, X1, Y1, FX, FY, W00, W10, W01, W11, P00, P10, P01, P11: Integer;
begin
  if X < 0 then X := 0 else if X > W - 1 then X := W - 1;
  if Y < 0 then Y := 0 else if Y > H - 1 then Y := H - 1;
  XI := Trunc(X);
  YI := Trunc(Y);
  FX := Trunc((X - XI) * 256);
  FY := Trunc((Y - YI) * 256);
  X1 := XI + 1;
  if X1 >= W then X1 := W - 1;
  Y1 := YI + 1;
  if Y1 >= H then Y1 := H - 1;
  W11 := FX * FY;
  W10 := FX * (256 - FY);
  W01 := (256 - FX) * FY;
  W00 := (256 - FX) * (256 - FY);
  P00 := (YI * W + XI) * 3;
  P10 := (YI * W + X1) * 3;
  P01 := (Y1 * W + XI) * 3;
  P11 := (Y1 * W + X1) * 3;
  B0 := (Src[P00] * W00 + Src[P10] * W10 + Src[P01] * W01 + Src[P11] * W11 + 32768) shr 16;
  G0 := (Src[P00 + 1] * W00 + Src[P10 + 1] * W10 + Src[P01 + 1] * W01 +
    Src[P11 + 1] * W11 + 32768) shr 16;
  R0 := (Src[P00 + 2] * W00 + Src[P10 + 2] * W10 + Src[P01 + 2] * W01 +
    Src[P11 + 2] * W11 + 32768) shr 16;
end;

// Jedno przejscie: srednia dwoch probek. Polowki zaokraglane na przemian
// w gore i w dol (szachownica), zeby kilkanascie przejsc nie rozjasnialo.
procedure RunPass(const Src: TBytes; var Dst: TBytes; W, H: Integer;
  const T1, T2: TAffine; Parity: Integer);
var
  X, Y, I, Rnd: Integer;
  X1, Y1, X2, Y2: Double;
  B1, G1, R1, B2, G2, R2: Integer;
begin
  I := 0;
  for Y := 0 to H - 1 do
  begin
    X1 := T1.B * Y + T1.C;
    Y1 := T1.E * Y + T1.F;
    X2 := T2.B * Y + T2.C;
    Y2 := T2.E * Y + T2.F;
    for X := 0 to W - 1 do
    begin
      Bilinear(Src, W, H, X1, Y1, B1, G1, R1);
      Bilinear(Src, W, H, X2, Y2, B2, G2, R2);
      Rnd := (X + Y + Parity) and 1;
      Dst[I] := (B1 + B2 + Rnd) shr 1;
      Dst[I + 1] := (G1 + G2 + Rnd) shr 1;
      Dst[I + 2] := (R1 + R2 + Rnd) shr 1;
      Inc(I, 3);
      X1 := X1 + T1.A;
      Y1 := Y1 + T1.D;
      X2 := X2 + T2.A;
      Y2 := Y2 + T2.D;
    end;
  end;
end;

procedure PathBlur(Bitmap: TBitmap; Kind: TPathKind; Amount, Angle, CX, CY: Double);
var
  W, H, Y, N, J: Integer;
  Src, Dst, Tmp: TBytes;
  RMax, Span, Hj, CosA, SinA: Double;
  T1, T2: TAffine;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Amount <= 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  // droga najdalszego piksela w pikselach - z niej liczba przejsc
  case Kind of
    pkZoom, pkSpin:
      begin
        RMax := Max(Max(Hypot(CX, CY), Hypot(W - CX, CY)),
          Max(Hypot(CX, H - CY), Hypot(W - CX, H - CY)));
        // skala: przesuniecie = Amount * promien; obrot: luk = kat * promien
        Span := Amount * RMax;
      end;
  else
    Span := Amount;
  end;
  if Span < 0.75 then Exit;
  // odstep probek po n przejsciach: Span / 2^n - najwyzej pol piksela
  N := EnsureRange(Ceil(Log2(Span)) + 1, 1, 16);
  CosA := Cos(DegToRad(Angle));
  SinA := Sin(DegToRad(Angle));

  SetLength(Src, W * H * 3);
  SetLength(Dst, W * H * 3);
  for Y := 0 to H - 1 do
    Move(Bitmap.ScanLine[Y]^, Src[Y * W * 3], W * 3);

  for J := 0 to N - 1 do
  begin
    // przesuniecie tego przejscia w jednostkach drogi (Amount)
    Hj := Amount / Power(2, J + 2);
    T1 := AffineShift(0, CosA, SinA);
    T2 := T1;
    case Kind of
      pkLine:
        begin
          T1 := AffineShift(Hj, CosA, SinA);
          T2 := AffineShift(-Hj, CosA, SinA);
        end;
      pkLineOneSided:
        begin
          // probka z miejsca (T1 bez przesuniecia) i spod wiatru: jasne
          // ciagnie sie w strone Angle
          T2 := AffineShift(-2 * Hj, CosA, SinA);
        end;
      pkZoom:
        begin
          T1 := AffineScale(1 + Hj, CX, CY);
          T2 := AffineScale(1 - Hj, CX, CY);
        end;
      pkSpin:
        begin
          T1 := AffineRotate(Hj, CX, CY);
          T2 := AffineRotate(-Hj, CX, CY);
        end;
    end;
    RunPass(Src, Dst, W, H, T1, T2, J);
    Tmp := Src;
    Src := Dst;
    Dst := Tmp;
  end;

  for Y := 0 to H - 1 do
    Move(Src[Y * W * 3], Bitmap.ScanLine[Y]^, W * 3);
end;

end.
