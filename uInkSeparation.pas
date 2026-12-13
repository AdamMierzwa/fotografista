unit uInkSeparation;

// Rozdzielanie zdjecia na szare oryginaly dla wybranych farb (bichromia,
// trichromia, cztery farby) - sekcja „Przygotowanie plikow do druku”
// w oknie Risografii, farby z bebnow przebiegow (2026-12-06).
// Model farby ten sam co w uDuplicator: farby polprzezroczyste mnozone na
// bialym papierze; krycie c (0..1) farby o kolorze t przepuszcza 1 - c*(1 - t)
// w kazdym kanale. Dla kazdego koloru szukamy krycia farb, ktore nalozone
// daja ten kolor (najmniejsze kwadraty, krycie 0..1, kara za ilosc farby -
// czarna tansza od kolorowych). Tabela 17x17x17 kolorow liczona raz dla zestawu
// farb, piksele odczytuja ja interpolacja trojliniowa.
// Oryginal: bialy = brak farby, czarny = pelne krycie (tak czyta go skaner).

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Graphics;

const
  cSepMaxInks = 4;

// Szare oryginaly, po jednym na farbe (pf24bit); zwolnic wywolujacy.
function SepSeparate(Src: TBitmap; const Inks: array of TColor): TArray<TBitmap>;
// Krycie farb (0..255 = 0..1) dla kazdego piksela: Cov[(Y * W + X) * N + k],
// N = liczba farb (najwyzej cSepMaxInks). Uzywa tez Sitodruk wielobarwny, tryb
// „Wedlug kolorow” (uRiso.DoRisoV4Cell, 2026-12-07). Bajt, nie Single:
// 4 razy mniej pamieci, przy 12000 x 8000 i 4 farbach 384 MB zamiast 1,5 GB
// w jednym kawalku (przeglad Neona, porcja 5).
function PixelCoverage(Src: TBitmap; const Inks: array of TColor): TArray<Byte>;

implementation

const
  cGrid = 17;   // wezly tabeli na kanal

type
  TSepVec = array[0..cSepMaxInks - 1] of Double;
  TSepTable = record
    Inks: array of TColor;
    N: Integer;
    Cov: TArray<Single>;   // cGrid^3 * N, indeks ((R*cGrid + G)*cGrid + B)*N + k
  end;

var
  gTable: TSepTable;   // ostatnio liczona tabela (podglad i zapis tych samych farb)

// Uklad n x n (n <= 4) metoda Gaussa; False przy osobliwej macierzy.
function SolveSmall(var A: array of Double; var B: TSepVec; N: Integer): Boolean;
var
  I, J, K, P: Integer;
  F, Mx: Double;
begin
  Result := False;
  for K := 0 to N - 1 do
  begin
    P := K;
    Mx := Abs(A[K * N + K]);
    for I := K + 1 to N - 1 do
      if Abs(A[I * N + K]) > Mx then
      begin
        Mx := Abs(A[I * N + K]);
        P := I;
      end;
    if Mx < 1e-12 then Exit;
    if P <> K then
    begin
      for J := 0 to N - 1 do
      begin
        F := A[K * N + J]; A[K * N + J] := A[P * N + J]; A[P * N + J] := F;
      end;
      F := B[K]; B[K] := B[P]; B[P] := F;
    end;
    for I := K + 1 to N - 1 do
    begin
      F := A[I * N + K] / A[K * N + K];
      for J := K to N - 1 do
        A[I * N + J] := A[I * N + J] - F * A[K * N + J];
      B[I] := B[I] - F * B[K];
    end;
  end;
  for K := N - 1 downto 0 do
  begin
    F := B[K];
    for J := K + 1 to N - 1 do
      F := F - A[K * N + J] * B[J];
    B[K] := F / A[K * N + K];
  end;
  Result := True;
end;

// Krycie farb dla jednego koloru docelowego Tgt (0..1): Levenberg-Marquardt
// z rzutowaniem na przedzial 0..1.
procedure SolveColor(const Tgt: array of Double; N: Integer;
  const Absb: array of Double; const Lam: TSepVec; var C: TSepVec);
var
  It, I, J, Ch: Integer;
  Mu, Cost, NewCost: Double;
  Tr: array[0..cSepMaxInks - 1, 0..2] of Double;   // przepuszczanie farb
  Jac: array[0..2, 0..cSepMaxInks - 1] of Double;
  R: array[0..2] of Double;
  A: array[0..cSepMaxInks * cSepMaxInks - 1] of Double;
  G, D, Tst: TSepVec;

  function CostOf(const X: TSepVec): Double;
  var
    K, Q: Integer;
    P: Double;
  begin
    Result := 0;
    for Q := 0 to 2 do
    begin
      P := 1;
      for K := 0 to N - 1 do
        P := P * (1 - X[K] * Absb[K * 3 + Q]);
      Result := Result + Sqr(P - Tgt[Q]);
    end;
    for K := 0 to N - 1 do
      Result := Result + Lam[K] * Sqr(X[K]);
  end;

begin
  Mu := 1e-3;
  Cost := CostOf(C);
  Tst := C;
  for It := 1 to 60 do
  begin
    // reszty i jakobian czesci kolorowej
    for I := 0 to N - 1 do
      for Ch := 0 to 2 do
        Tr[I, Ch] := 1 - C[I] * Absb[I * 3 + Ch];
    for Ch := 0 to 2 do
    begin
      R[Ch] := 1;
      for I := 0 to N - 1 do
        R[Ch] := R[Ch] * Tr[I, Ch];
      for I := 0 to N - 1 do
      begin
        Jac[Ch, I] := -Absb[I * 3 + Ch];
        for J := 0 to N - 1 do
          if J <> I then Jac[Ch, I] := Jac[Ch, I] * Tr[J, Ch];
      end;
      R[Ch] := R[Ch] - Tgt[Ch];
    end;
    // J^T J + kara, gradient J^T r + kara * c
    for I := 0 to N - 1 do
    begin
      G[I] := Lam[I] * C[I];
      for Ch := 0 to 2 do
        G[I] := G[I] + Jac[Ch, I] * R[Ch];
    end;
    repeat
      for I := 0 to N - 1 do
        for J := 0 to N - 1 do
        begin
          A[I * N + J] := 0;
          for Ch := 0 to 2 do
            A[I * N + J] := A[I * N + J] + Jac[Ch, I] * Jac[Ch, J];
          if I = J then
            A[I * N + J] := (A[I * N + J] + Lam[I]) * (1 + Mu) + 1e-9;
        end;
      for I := 0 to N - 1 do
        D[I] := -G[I];
      if not SolveSmall(A, D, N) then Exit;
      for I := 0 to N - 1 do
        Tst[I] := EnsureRange(C[I] + D[I], 0, 1);
      NewCost := CostOf(Tst);
      if NewCost < Cost then
      begin
        Mu := Max(Mu / 3, 1e-7);
        Break;
      end;
      Mu := Mu * 4;
    until Mu > 1e6;
    if Mu > 1e6 then Exit;
    if Cost - NewCost < 1e-12 then
    begin
      C := Tst;
      Exit;
    end;
    C := Tst;
    Cost := NewCost;
  end;
end;

procedure BuildTable(const Inks: array of TColor);
var
  N, I, K, Ri, Gi, Bi, Idx: Integer;
  Absb: array[0..cSepMaxInks * 3 - 1] of Double;
  Lam, C: TSepVec;
  Tgt: array[0..2] of Double;
  Same: Boolean;
begin
  N := Min(Length(Inks), cSepMaxInks);
  Same := (gTable.N = N) and (Length(gTable.Cov) > 0);
  if Same then
    for I := 0 to N - 1 do
      if gTable.Inks[I] <> Inks[I] then Same := False;
  if Same then Exit;

  gTable.N := N;
  SetLength(gTable.Inks, N);
  for I := 0 to cSepMaxInks - 1 do
    Lam[I] := 0;
  for I := 0 to N - 1 do
  begin
    gTable.Inks[I] := Inks[I];
    Absb[I * 3 + 0] := 1 - GetRValue(Inks[I]) / 255;
    Absb[I * 3 + 1] := 1 - GetGValue(Inks[I]) / 255;
    Absb[I * 3 + 2] := 1 - GetBValue(Inks[I]) / 255;
    // ciemna farba (czarna) tansza: ona bierze wspolna ciemnosc
    if Max(GetRValue(Inks[I]), Max(GetGValue(Inks[I]), GetBValue(Inks[I]))) < 26 then
      Lam[I] := 0.02
    else
      Lam[I] := 0.05;
  end;
  SetLength(gTable.Cov, cGrid * cGrid * cGrid * N);
  for Ri := 0 to cGrid - 1 do
    for Gi := 0 to cGrid - 1 do
      for Bi := 0 to cGrid - 1 do
      begin
        Tgt[0] := Ri / (cGrid - 1);
        Tgt[1] := Gi / (cGrid - 1);
        Tgt[2] := Bi / (cGrid - 1);
        for K := 0 to cSepMaxInks - 1 do
          C[K] := 0.3;
        SolveColor(Tgt, N, Absb, Lam, C);
        Idx := ((Ri * cGrid + Gi) * cGrid + Bi) * N;
        for K := 0 to N - 1 do
          gTable.Cov[Idx + K] := C[K];
      end;
end;

// Krycie farb dla kazdego piksela (Cov[piksel * N + k]).
function PixelCoverage(Src: TBitmap; const Inks: array of TColor): TArray<Byte>;
var
  W, H, X, Y, K, N, Base, O000, SR, SG, SB: Integer;
  Line: PByte;
  Fr, Fg, Fb, V: Single;
  GIdx: array[0..255] of Integer;
  GFrac: array[0..255] of Single;
  P: Single;
  Cv: TArray<Single>;
  Work: TBitmap;
begin
  BuildTable(Inks);
  N := gTable.N;
  Cv := gTable.Cov;
  W := Src.Width;
  H := Src.Height;
  SetLength(Result, W * H * N);
  for X := 0 to 255 do
  begin
    P := X / 255 * (cGrid - 1);
    GIdx[X] := Min(Floor(P), cGrid - 2);
    GFrac[X] := P - GIdx[X];
  end;
  // kroki w tabeli dla sasiednich wezlow R, G, B
  SR := cGrid * cGrid * N;
  SG := cGrid * N;
  SB := N;
  // obraz zrodlowy nietkniety (np. pf32bit z alfa) - odczyt z kopii 24-bit
  Work := nil;
  if Src.PixelFormat <> pf24bit then
  begin
    Work := TBitmap.Create;
    Work.Assign(Src);
    Work.PixelFormat := pf24bit;
  end;
  try
    for Y := 0 to H - 1 do
    begin
      if Work <> nil then Line := Work.ScanLine[Y] else Line := Src.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        // BGR
        Fb := GFrac[Line[0]];
        Fg := GFrac[Line[1]];
        Fr := GFrac[Line[2]];
        O000 := ((GIdx[Line[2]] * cGrid + GIdx[Line[1]]) * cGrid + GIdx[Line[0]]) * N;
        Base := (Y * W + X) * N;
        for K := 0 to N - 1 do
        begin
          V :=
            (1 - Fr) * ((1 - Fg) * ((1 - Fb) * Cv[O000 + K] + Fb * Cv[O000 + SB + K]) +
                        Fg * ((1 - Fb) * Cv[O000 + SG + K] + Fb * Cv[O000 + SG + SB + K])) +
            Fr * ((1 - Fg) * ((1 - Fb) * Cv[O000 + SR + K] + Fb * Cv[O000 + SR + SB + K]) +
                  Fg * ((1 - Fb) * Cv[O000 + SR + SG + K] + Fb * Cv[O000 + SR + SG + SB + K]));
          Result[Base + K] := Round(EnsureRange(V, 0, 1) * 255);
        end;
        Inc(Line, 3);
      end;
    end;
  finally
    Work.Free;
  end;
end;

function SepSeparate(Src: TBitmap; const Inks: array of TColor): TArray<TBitmap>;
var
  Cov: TArray<Byte>;
  N, K, X, Y, W, H: Integer;
  Line: PByte;
  V: Byte;
begin
  Result := nil;
  N := Min(Length(Inks), cSepMaxInks);
  if (Src = nil) or (Src.Width = 0) or (Src.Height = 0) or (N = 0) then Exit;
  Cov := PixelCoverage(Src, Inks);
  W := Src.Width;
  H := Src.Height;
  SetLength(Result, N);
  for K := 0 to N - 1 do
  begin
    Result[K] := TBitmap.Create;
    Result[K].PixelFormat := pf24bit;
    Result[K].SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      Line := Result[K].ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        V := 255 - Cov[(Y * W + X) * N + K];
        Line[0] := V; Line[1] := V; Line[2] := V;
        Inc(Line, 3);
      end;
    end;
  end;
end;

end.
