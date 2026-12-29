unit uDateMask;

// Usuwanie obiektow, pole "Tylko data": z zamalowanego miejsca znikaja same
// znaki (cyfry, litery, kropki, kreski), a tlo pod nimi i miedzy nimi zostaje.
// Rozpoznawanie: znaki jednego napisu stoja w rzedzie, maja podobna wysokosc,
// grubosc kreski i jednakowa sile sladu. Szukane sa jasne na ciemnym (barwa
// R - B i jasnosc) oraz ciemne na jasnym. Gdy takiego rzedu nie ma, wynik to
// False i zdjecie zostaje bez zmian.
// Wypelnianie: na gladkim tle (tablica, szyld, niebo) FillPlain - kolor splywa
// z brzegu znaku; na tle z faktura uObjectRemoval.
// Modul nie zna okien. Wszystkie progi sprawdzone na zdjeciach, tools/tmp/data.

interface

uses
  System.SysUtils, System.Types, System.Math, Vcl.Graphics;

// AHole: zamalowanie (0 = nie ruszac) wielkosci HoleRect, wiersz po wierszu.
// AMarks, AMarkRect: maska znalezionych znakow, w tym samym ukladzie; znak
// zamalowany w wiekszej czesci wchodzi caly. APlain: tlo gladkie.
function FindMarks(Bmp: TBitmap; const AHole: TBytes; const HoleRect: TRect;
  out AMarks: TBytes; out AMarkRect: TRect; out APlain: Boolean): Boolean;

// Wypelnia maske (1) kolorem z jej brzegu, z ziarnem otoczenia; punkty 2
// zostaja i nie daja koloru. ProtMask (<> 0)
// i AlphaMask (= 0): miejsca niezmieniane; moga byc nil.
procedure FillPlain(Bmp: TBitmap; const AMarks: TBytes; const AMarkRect: TRect;
  ProtMask, AlphaMask: TBitmap);

implementation

{$R-}{$Q-}

const
  cWorkSide  = 160;     // krotszy bok zamalowania po zmniejszeniu, najwyzej
  cMinLevel  = 14.0;    // slabszy slad to szum
  cLevelStep = 0.78;
  cMinMarks  = 4;       // tyle znakow w rzedzie
  cMinScore  = 2.4;
  cMaxParts  = 600;
  cMaxMarks  = 250;
  cThickWin  = 4.5;     // FillThick: okno i zasieg w grubosciach kreski
  cThickReach = 4.0;
  cMaxThick  = 2.0;     // FillThick: tyle razy grubsza kreska, najwyzej
  cSameTint  = 45.0;    // FillThick: roznica od koloru znakow, na kanal
  cTopBins   = 2048;    // histogram sladu co 0,25

type
  TBgr = packed record
    B, G, R: Byte;
  end;
  PBgrRow = ^TBgrRow;
  TBgrRow = array[0..MaxInt div 3 - 1] of TBgr;
  PMaskRow = ^TMaskRow;
  TMaskRow = array[0..MaxInt div 2] of Byte;

  // obszar albo znak zlozony z kilku obszarow; X1, Y1 poza obszarem
  TPart = record
    X0, Y0, X1, Y1, Area, Border, Painted: Integer;
    Peak: Single;
  end;

  TFound = record
    Score, Above, Thick: Double;
    Mask: TBytes;
    Trace: TArray<Single>;
  end;

// Najmniejsza wartosc w oknie 2 * Radius + 1 wzdluz ALines linii po ALen
// punktow; koszt nie zalezy od promienia (kolejka kandydatow).
procedure MinLines(const ASrc: TArray<Single>; ALines, ALen, ALineStep, AStep,
  Radius: Integer; out ADst: TArray<Single>);
var
  Res: TArray<Single>;
  Queue: TArray<Integer>;
  Line, Start, I, Next, First, Last: Integer;
begin
  SetLength(Res, Length(ASrc));
  SetLength(Queue, ALen);
  for Line := 0 to ALines - 1 do
  begin
    Start := Line * ALineStep;
    First := 0;
    Last := -1;
    Next := 0;
    for I := 0 to ALen - 1 do
    begin
      while (Next < ALen) and (Next <= I + Radius) do
      begin
        while (Last >= First) and
              (ASrc[Start + Queue[Last] * AStep] >= ASrc[Start + Next * AStep]) do
          Dec(Last);
        Inc(Last);
        Queue[Last] := Next;
        Inc(Next);
      end;
      while Queue[First] < I - Radius do
        Inc(First);
      Res[Start + I * AStep] := ASrc[Start + Queue[First] * AStep];
    end;
  end;
  ADst := Res;
end;

// AData minus otwarcie kwadratem: zostaja jasne kreski wezsze niz okno
procedure TopHat(const AData: TArray<Single>; W, H, Radius: Integer;
  out ADst: TArray<Single>);
var
  A, B: TArray<Single>;
  I: Integer;
begin
  MinLines(AData, H, W, W, 1, Radius, A);
  MinLines(A, W, H, 1, W, Radius, B);
  for I := 0 to W * H - 1 do
    B[I] := -B[I];
  MinLines(B, H, W, W, 1, Radius, A);
  MinLines(A, W, H, 1, W, Radius, B);
  for I := 0 to W * H - 1 do
    B[I] := AData[I] + B[I];
  ADst := B;
end;

// lekkie wygladzenie w obu kierunkach, przeciw ziarnu i JPEG
procedure Smooth(const ASrc: TArray<Single>; W, H, APasses: Integer;
  out ADst: TArray<Single>);
var
  Pass, X, Y, I: Integer;
  Prev, Cur: Single;
  Res: TArray<Single>;
begin
  Res := Copy(ASrc);
  for Pass := 1 to APasses do
  begin
    for Y := 0 to H - 1 do
    begin
      Prev := Res[Y * W];
      for X := 0 to W - 1 do
      begin
        I := Y * W + X;
        Cur := Res[I];
        Res[I] := (Prev + 5 * Cur + Res[Y * W + Min(X + 1, W - 1)]) / 7;
        Prev := Cur;
      end;
    end;
    for X := 0 to W - 1 do
    begin
      Prev := Res[X];
      for Y := 0 to H - 1 do
      begin
        I := Y * W + X;
        Cur := Res[I];
        Res[I] := (Prev + 5 * Cur + Res[Min(Y + 1, H - 1) * W + X]) / 7;
        Prev := Cur;
      end;
    end;
  end;
  ADst := Res;
end;

procedure GrowDisk(const ASrc: TBytes; W, H, Radius: Integer; out ADst: TBytes);
var
  Res: TBytes;
  X, Y, I, Dx, Dy, Nx, Ny: Integer;
begin
  Res := Copy(ASrc);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      if ASrc[I] = 0 then Continue;
      if (X > 0) and (Y > 0) and (X < W - 1) and (Y < H - 1) and
         (ASrc[I - 1] <> 0) and (ASrc[I + 1] <> 0) and
         (ASrc[I - W] <> 0) and (ASrc[I + W] <> 0) then Continue;
      for Dy := -Radius to Radius do
      begin
        Ny := Y + Dy;
        if (Ny < 0) or (Ny >= H) then Continue;
        for Dx := -Radius to Radius do
        begin
          Nx := X + Dx;
          if (Nx >= 0) and (Nx < W) and (Dx * Dx + Dy * Dy <= Radius * Radius) then
            Res[Ny * W + Nx] := 1;
        end;
      end;
    end;
  ADst := Res;
end;

// wartosc, ponizej ktorej lezy czesc APart punktow AMask
function Percentile(const AData: TArray<Single>; const AMask: TBytes;
  ACount: Integer; APart: Double): Double;
var
  Hist: TArray<Integer>;
  I, Total, Sum: Integer;
begin
  SetLength(Hist, cTopBins);
  Total := 0;
  for I := 0 to ACount - 1 do
    if AMask[I] <> 0 then
    begin
      Inc(Hist[EnsureRange(Round(AData[I] * 4), 0, cTopBins - 1)]);
      Inc(Total);
    end;
  Sum := 0;
  Result := 0;
  for I := 0 to cTopBins - 1 do
  begin
    Inc(Sum, Hist[I]);
    if Sum >= Total * APart then
    begin
      Result := I / 4;
      Break;
    end;
  end;
end;

// Obszary punktow o sladzie powyzej ALevel (osiem sasiadow), numery od 1
function LabelParts(const ATrace: TArray<Single>; const AInside: TBytes;
  W, H: Integer; ALevel: Double; out ALabel: TArray<Integer>;
  out AParts: TArray<TPart>): Integer;
var
  Lab, Stack: TArray<Integer>;
  Parts: TArray<TPart>;
  Count, Start, SP, I, J, X, Y, Dx, Dy, Nx, Ny: Integer;
begin
  Count := 0;
  SetLength(Lab, W * H);
  SetLength(Stack, W * H);
  SetLength(Parts, 256);
  for Start := 0 to W * H - 1 do
  begin
    if (Lab[Start] <> 0) or (ATrace[Start] <= ALevel) then Continue;
    Inc(Count);
    if Count >= Length(Parts) then SetLength(Parts, Count * 2);
    Parts[Count].X0 := W;
    Parts[Count].Y0 := H;
    Lab[Start] := Count;
    Stack[0] := Start;
    SP := 1;
    while SP > 0 do
    begin
      Dec(SP);
      I := Stack[SP];
      X := I mod W;
      Y := I div W;
      Inc(Parts[Count].Area);
      if AInside[I] <> 0 then Inc(Parts[Count].Painted);
      if ATrace[I] > Parts[Count].Peak then Parts[Count].Peak := ATrace[I];
      if X < Parts[Count].X0 then Parts[Count].X0 := X;
      if Y < Parts[Count].Y0 then Parts[Count].Y0 := Y;
      if X + 1 > Parts[Count].X1 then Parts[Count].X1 := X + 1;
      if Y + 1 > Parts[Count].Y1 then Parts[Count].Y1 := Y + 1;
      for Dy := -1 to 1 do
        for Dx := -1 to 1 do
        begin
          Nx := X + Dx;
          Ny := Y + Dy;
          J := Ny * W + Nx;
          if (Nx < 0) or (Ny < 0) or (Nx >= W) or (Ny >= H) then
          begin
            if (Dx = 0) or (Dy = 0) then Inc(Parts[Count].Border);
            Continue;
          end;
          if ATrace[J] <= ALevel then
          begin
            if (Dx = 0) or (Dy = 0) then Inc(Parts[Count].Border);
            Continue;
          end;
          if Lab[J] <> 0 then Continue;
          Lab[J] := Count;
          Stack[SP] := J;
          Inc(SP);
        end;
    end;
  end;
  ALabel := Lab;
  AParts := Parts;
  Result := Count;
end;

// mediana wiersza AData od X0 do X1 - 1
function RowMedian(const AData: TArray<Single>; ARow, X0, X1: Integer): Double;
var
  Buf: TArray<Single>;
  I, J, N: Integer;
  V: Single;
begin
  N := X1 - X0;
  SetLength(Buf, N);
  for I := 0 to N - 1 do
  begin
    V := AData[ARow + X0 + I];
    J := I;
    while (J > 0) and (Buf[Max(J - 1, 0)] > V) do
    begin
      Buf[J] := Buf[J - 1];
      Dec(J);
    end;
    Buf[J] := V;
  end;
  Result := Buf[N div 2];
end;

// Szuka rzedu znakow przy jednym progu; lepszy od ABest[AIdx] zastepuje go.
// AMerge: czesci lezace nad soba (cyfry z kresek) skladane w jeden znak.
procedure TryRow(const ATrace, AData: TArray<Single>; W, H: Integer;
  ALevel: Double; const ALabel: TArray<Integer>; const AParts: TArray<TPart>;
  ACount: Integer; AMerge: Boolean; var ABest: TArray<TFound>; AIdx: Integer);
var
  Order, Owner, Row, Sel, KeyA, KeyB, KeyN: TArray<Integer>;
  Marks: TArray<TPart>;
  Flag, Mask: TBytes;
  N, M, I, J, K, G, S, X, Y, T, NRow, NSel, RunStart, BestStart, BestLen: Integer;
  Keys, XA, XB, Hit, All, Ok, YT, Mh, Mw, D2, Area, Border: Integer;
  Hh, Xc, Yc, Slope, Off, V, Sum, Sum2, SumD, SumD2, Dev, DevD, Clean: Double;
  Thick, Score, Core, Up, Down: Double;
  Known: Boolean;
begin
  SetLength(Order, cMaxParts);
  N := 0;
  for I := 1 to ACount do
  begin
    if (AParts[I].Peak < ALevel * 1.25) or (AParts[I].Area < 4) then Continue;
    if AParts[I].Painted < 0.4 * AParts[I].Area then Continue;
    if (AParts[I].X0 = 0) or (AParts[I].Y0 = 0) or (AParts[I].X1 = W) or
       (AParts[I].Y1 = H) then Continue;
    if N >= cMaxParts then Exit;
    J := N;
    while (J > 0) and (AParts[Order[Max(J - 1, 0)]].X0 > AParts[I].X0) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
    Inc(N);
  end;
  if N < cMinMarks then Exit;

  SetLength(Marks, N);
  SetLength(Owner, ACount + 1);
  for I := 0 to ACount do
    Owner[I] := -1;
  M := 0;
  for K := 0 to N - 1 do
  begin
    I := Order[K];
    Known := False;
    if AMerge and (M > 0) then
    begin
      G := M - 1;
      Known := (Max(Marks[G].Y0, AParts[I].Y0) - Min(Marks[G].Y1, AParts[I].Y1) <=
          0.2 * (Max(Marks[G].Y1, AParts[I].Y1) - Min(Marks[G].Y0, AParts[I].Y0))) and
        (Min(Marks[G].X1, AParts[I].X1) - Max(Marks[G].X0, AParts[I].X0) >=
          0.35 * Min(Marks[G].X1 - Marks[G].X0, AParts[I].X1 - AParts[I].X0));
    end;
    if Known then
    begin
      G := M - 1;
      Marks[G].X0 := Min(Marks[G].X0, AParts[I].X0);
      Marks[G].Y0 := Min(Marks[G].Y0, AParts[I].Y0);
      Marks[G].X1 := Max(Marks[G].X1, AParts[I].X1);
      Marks[G].Y1 := Max(Marks[G].Y1, AParts[I].Y1);
      Marks[G].Area := Marks[G].Area + AParts[I].Area;
      Marks[G].Border := Marks[G].Border + AParts[I].Border;
      if AParts[I].Peak > Marks[G].Peak then Marks[G].Peak := AParts[I].Peak;
    end
    else
    begin
      Marks[M] := AParts[I];
      Inc(M);
    end;
    Owner[I] := M - 1;
  end;
  if (M < cMinMarks) or (M > cMaxMarks) then Exit;

  SetLength(Row, M);
  SetLength(Sel, M);
  SetLength(KeyA, M * 7);
  SetLength(KeyB, M * 7);
  SetLength(KeyN, M * 7);
  Keys := 0;
  for G := 0 to M - 1 do
  begin
    Hh := Marks[G].Y1 - Marks[G].Y0;
    if Hh < 8 then Continue;
    Xc := (Marks[G].X0 + Marks[G].X1) / 2;
    Yc := (Marks[G].Y0 + Marks[G].Y1) / 2;
    for S := -3 to 3 do
    begin
      Slope := S * 0.08;
      NRow := 0;
      for K := 0 to M - 1 do
      begin
        Mh := Marks[K].Y1 - Marks[K].Y0;
        Mw := Marks[K].X1 - Marks[K].X0;
        Off := (Marks[K].Y0 + Marks[K].Y1) / 2 - Yc -
          Slope * ((Marks[K].X0 + Marks[K].X1) / 2 - Xc);
        if (Abs(Mh - Hh) < 0.2 * Hh) and (Abs(Off) < 0.13 * Hh) and
           (Mw < 1.25 * Hh) then
        begin
          Row[NRow] := K;
          Inc(NRow);
        end;
      end;
      if NRow < cMinMarks then Continue;
      // najdluzszy ciag z przerwami do 2,2 wysokosci
      RunStart := 0;
      BestStart := 0;
      BestLen := 0;
      for K := 0 to NRow - 1 do
      begin
        if (K > 0) and
           (Marks[Row[K]].X0 - Marks[Row[Max(K - 1, 0)]].X1 > 2.2 * Hh) then
          RunStart := K;
        if K - RunStart + 1 > BestLen then
        begin
          BestLen := K - RunStart + 1;
          BestStart := RunStart;
        end;
      end;
      if BestLen < cMinMarks then Continue;
      Known := False;
      for K := 0 to Keys - 1 do
        if (KeyA[K] = Row[BestStart]) and (KeyN[K] = BestLen) and
           (KeyB[K] = Row[BestStart + BestLen - 1] * 8 + S + 3) then Known := True;
      if Known then Continue;
      KeyA[Keys] := Row[BestStart];
      KeyB[Keys] := Row[BestStart + BestLen - 1] * 8 + S + 3;
      KeyN[Keys] := BestLen;
      Inc(Keys);

      // jednakowa sila i podobna gestosc znakow
      Sum := 0; Sum2 := 0; SumD := 0; SumD2 := 0;
      Flag := nil;
      SetLength(Flag, M);
      NSel := BestLen;
      Area := 0;
      Border := 0;
      for K := 0 to BestLen - 1 do
      begin
        I := Row[BestStart + K];
        Sel[K] := I;
        Flag[I] := 1;
        V := Marks[I].Peak;
        Sum := Sum + V;
        Sum2 := Sum2 + V * V;
        V := Marks[I].Area / (Marks[I].X1 - Marks[I].X0 + Marks[I].Y1 - Marks[I].Y0);
        SumD := SumD + V;
        SumD2 := SumD2 + V * V;
        Area := Area + Marks[I].Area;
        Border := Border + Marks[I].Border;
      end;
      Dev := Sqrt(Max(0.0, Sum2 / NSel - Sqr(Sum / NSel))) / (Sum / NSel);
      DevD := Sqrt(Max(0.0, SumD2 / NSel - Sqr(SumD / NSel))) / (SumD / NSel);
      if (Dev > 0.3) or (DevD > 0.45) then Continue;
      if NSel * (1 - Dev) * (1 - DevD) <= ABest[AIdx].Score then Continue;

      // kropki, kreski i ukosniki w tym samym rzedzie
      XA := Marks[Sel[0]].X0;
      XB := Marks[Sel[NSel - 1]].X1;
      for K := 0 to M - 1 do
      begin
        if Flag[K] <> 0 then Continue;
        Mh := Marks[K].Y1 - Marks[K].Y0;
        Mw := Marks[K].X1 - Marks[K].X0;
        // cienki i rozlegly: naroznik ramki, nie znak
        if (Mw > 0.5 * Hh) and (Marks[K].Area < 0.16 * Mw * Mh) then Continue;
        Off := (Marks[K].Y0 + Marks[K].Y1) / 2 - Yc -
          Slope * ((Marks[K].X0 + Marks[K].X1) / 2 - Xc);
        if (Mh < 1.45 * Hh) and (Mw < 0.8 * Hh) and (Abs(Off) < 0.65 * Hh) and
           (Marks[K].X0 > XA - 0.8 * Hh) and (Marks[K].X1 < XB + 0.8 * Hh) then
        begin
          Flag[K] := 1;
          Area := Area + Marks[K].Area;
          Border := Border + Marks[K].Border;
        end;
      end;
      Thick := 2 * Area / Max(1, Border);
      if (Thick < 0.05 * Hh) or (Thick > 0.32 * Hh) then Continue;

      // czystosc rzedu: ile sladu w pasie napisu nalezy do znakow
      Hit := 0;
      All := 0;
      for X := XA to XB - 1 do
      begin
        V := Yc + Slope * (X - Xc);
        for Y := Max(0, Round(V - 0.5 * Hh)) to Min(H - 1, Round(V + 0.5 * Hh)) do
        begin
          T := ALabel[Y * W + X];
          if T = 0 then Continue;
          Inc(All);
          if (Owner[T] >= 0) and (Flag[Max(Owner[T], 0)] <> 0) then Inc(Hit);
        end;
      end;
      Clean := Hit / Max(1, All);

      // nad i pod znakiem jest tlo; przerwy miedzy literami tego nie maja
      Ok := 0;
      D2 := Max(3, Round(0.2 * Hh));
      for K := 0 to NSel - 1 do
      begin
        I := Sel[K];
        Core := 0;
        T := 0;
        for Y := Marks[I].Y0 to Marks[I].Y1 - 1 do
          for X := Marks[I].X0 to Marks[I].X1 - 1 do
          begin
            J := ALabel[Y * W + X];
            if J = 0 then Continue;
            if Owner[J] <> I then Continue;
            Core := Core + AData[Y * W + X];
            Inc(T);
          end;
        Core := Core / Max(1, T);
        Up := 1000;
        for YT := Max(0, Marks[I].Y0 - D2) to Max(0, Marks[I].Y0 - 1) do
          Up := Min(Up, RowMedian(AData, YT * W, Marks[I].X0, Marks[I].X1));
        Down := 1000;
        for YT := Min(H - 1, Marks[I].Y1 + 1) to Min(H - 1, Marks[I].Y1 + D2) do
          Down := Min(Down, RowMedian(AData, YT * W, Marks[I].X0, Marks[I].X1));
        if Core - Max(Up, Down) > 0.35 * Marks[I].Peak then Inc(Ok);
      end;

      Score := NSel * Clean * Clean * (1 - Dev) * (1 - DevD) *
        (0.55 + 0.45 * Ok / NSel);
      if Score <= ABest[AIdx].Score then Continue;
      Mask := nil;
      SetLength(Mask, W * H);
      for I := 0 to W * H - 1 do
      begin
        T := ALabel[I];
        if T = 0 then Continue;
        if (Owner[T] >= 0) and (Flag[Max(Owner[T], 0)] <> 0) then Mask[I] := 1;
      end;
      ABest[AIdx].Score := Score;
      ABest[AIdx].Above := Ok / NSel;
      ABest[AIdx].Thick := Thick;
      ABest[AIdx].Mask := Mask;
      ABest[AIdx].Trace := ATrace;
    end;
  end;
end;

// Srednia barwa (R - G, G - B) tla w prostokacie znaku z zapasem 2 punktow
procedure BackTint(const ATrace, ARGB: TArray<Single>; W, H: Integer;
  const APart: TPart; ALevel: Double; out ARG, AGB: Double);
var
  X, Y, I, N: Integer;
  SumRG, SumGB: Double;
begin
  SumRG := 0;
  SumGB := 0;
  N := 0;
  for Y := Max(0, APart.Y0 - 2) to Min(H - 1, APart.Y1 + 1) do
    for X := Max(0, APart.X0 - 2) to Min(W - 1, APart.X1 + 1) do
    begin
      I := Y * W + X;
      if ATrace[I] > ALevel then Continue;
      SumRG := SumRG + ARGB[I * 3] - ARGB[I * 3 + 1];
      SumGB := SumGB + ARGB[I * 3 + 1] - ARGB[I * 3 + 2];
      Inc(N);
    end;
  ARG := SumRG / Max(1, N);
  AGB := SumGB / Max(1, N);
end;

// Dobiera pominiete znaki tego samego rzedu (jasniejsze miejsce, poswiata):
// ta sama wysokosc i sila sladu, dowolny prog. ASameBack: tylko na takim
// samym tle, zeby nie wyjsc poza tablice. Zmienia AMask.
procedure ExtendRow(const ATrace, AData, ARGB: TArray<Single>; const AInside: TBytes;
  var AMask: TBytes; W, H: Integer; ASameBack: Boolean);
var
  Lab, Heights: TArray<Integer>;
  Parts: TArray<TPart>;
  Fake: TArray<Single>;
  N, I, J, K, X, Y, Step, Pass, A, B, V, Used, Ph, Pw: Integer;
  RowA, RowB: Integer;
  Peak, Hh, Sx, Sy, Sxx, Sxy, A0, A1, Px, Py, Gap, Reach, Lim: Double;
  Back, Own, RowRG, RowGB, RG, GB: Double;
  Small, Touch, Changed, Beyond: Boolean;
begin
  Peak := Percentile(ATrace, AMask, W * H, 0.8);
  Back := 0;
  Used := 0;
  for I := 0 to W * H - 1 do
    if AMask[I] <> 0 then
    begin
      Back := Back + AData[I] - ATrace[I];
      Inc(Used);
    end;
  Back := Back / Max(1, Used);
  SetLength(Fake, W * H);
  for I := 0 to W * H - 1 do
    Fake[I] := AMask[I];
  N := LabelParts(Fake, AInside, W, H, 0.5, Lab, Parts);
  if N = 0 then Exit;
  SetLength(Heights, N);
  for I := 1 to N do
  begin
    V := Parts[I].Y1 - Parts[I].Y0;
    J := I - 1;
    while (J > 0) and (Heights[Max(J - 1, 0)] > V) do
    begin
      Heights[J] := Heights[J - 1];
      Dec(J);
    end;
    Heights[J] := V;
  end;
  Hh := Heights[Min(N - 1, (N * 3) div 4)];
  // linia przez srodki wysokich znakow
  Used := 0;
  Sx := 0; Sy := 0; Sxx := 0; Sxy := 0;
  for I := 1 to N do
    if Parts[I].Y1 - Parts[I].Y0 > 0.75 * Hh then
    begin
      Px := (Parts[I].X0 + Parts[I].X1) / 2;
      Py := (Parts[I].Y0 + Parts[I].Y1) / 2;
      Sx := Sx + Px;
      Sy := Sy + Py;
      Sxx := Sxx + Px * Px;
      Sxy := Sxy + Px * Py;
      Inc(Used);
    end;
  if Used = 0 then Exit;
  RowRG := 0;
  RowGB := 0;
  RowA := W;
  RowB := 0;
  for I := 1 to N do
    if Parts[I].Y1 - Parts[I].Y0 > 0.75 * Hh then
    begin
      BackTint(ATrace, ARGB, W, H, Parts[I], Peak * 0.2, RG, GB);
      RowRG := RowRG + RG / Used;
      RowGB := RowGB + GB / Used;
      RowA := Min(RowA, Parts[I].X0);
      RowB := Max(RowB, Parts[I].X1);
    end;
  // drobiazgi na innym tle: ramka albo otoczenie tablicy, nie kropka napisu
  if ASameBack then
    for K := 1 to N do
    begin
      if Parts[K].Y1 - Parts[K].Y0 > 0.75 * Hh then Continue;
      if (Parts[K].X0 >= RowA) and (Parts[K].X1 <= RowB) then Continue;
      BackTint(ATrace, ARGB, W, H, Parts[K], Peak * 0.2, RG, GB);
      if Max(Abs(RG - RowRG), Abs(GB - RowGB)) > 30 then
        for I := 0 to W * H - 1 do
          if Lab[I] = K then AMask[I] := 0;
    end;
  A1 := 0;
  if (Used >= 3) and (Used * Sxx - Sx * Sx > 1) then
    A1 := (Used * Sxy - Sx * Sy) / (Used * Sxx - Sx * Sx);
  if Abs(A1) > 0.35 then A1 := 0;
  A0 := (Sy - A1 * Sx) / Used;

  for Step := 0 to 6 do
  begin
    N := LabelParts(ATrace, AInside, W, H, Peak * (0.75 - 0.062 * Step), Lab, Parts);
    for Pass := 1 to 4 do
    begin
      A := W;
      B := 0;
      for I := 0 to W * H - 1 do
        if AMask[I] <> 0 then
        begin
          X := I mod W;
          if X < A then A := X;
          if X >= B then B := X + 1;
        end;
      Changed := False;
      for K := 1 to N do
      begin
        Ph := Parts[K].Y1 - Parts[K].Y0;
        Pw := Parts[K].X1 - Parts[K].X0;
        // cienki i rozlegly: naroznik ramki, nie znak
        if (Pw > 0.5 * Hh) and (Parts[K].Area < 0.16 * Pw * Ph) then Continue;
        Small := Ph < 0.4 * Hh;
        Reach := 1.5 * Hh;
        Lim := 0.35 * Hh;
        if Small then
        begin
          Reach := 0.6 * Hh;
          Lim := 0.6 * Hh;
        end;
        if (Parts[K].Area < 4) or (Ph > 1.55 * Hh) or (Ph < 0.1 * Hh) or
           (Pw > 1.35 * Hh) or (Parts[K].Painted < 0.4 * Parts[K].Area) or
           (Parts[K].X0 > B + Reach) or (Parts[K].X1 < A - Reach) then Continue;
        Gap := A0 + A1 * (Parts[K].X0 + Parts[K].X1) / 2;
        if Small and ((Pw > 0.6 * Hh) or (Parts[K].Y0 < Gap - 0.62 * Hh) or
           (Parts[K].Y1 > Gap + 0.7 * Hh)) then Continue;
        if Abs((Parts[K].Y0 + Parts[K].Y1) / 2 - Gap) > Lim then Continue;
        Touch := False;
        Own := 0;
        for Y := Parts[K].Y0 to Parts[K].Y1 - 1 do
          for X := Parts[K].X0 to Parts[K].X1 - 1 do
          begin
            I := Y * W + X;
            if Lab[I] <> K then Continue;
            if AMask[I] <> 0 then Touch := True;
            Own := Own + AData[I] - ATrace[I];
          end;
        if Touch then Continue;
        // miedzy znakami rzedu tlo jest na pewno to samo
        Beyond := (Parts[K].X0 < RowA) or (Parts[K].X1 > RowB);
        if ASameBack and Beyond and (Abs(Own / Parts[K].Area - Back) > 0.35 * Peak) then Continue;
        if ASameBack and Beyond then
        begin
          BackTint(ATrace, ARGB, W, H, Parts[K], Peak * 0.2, RG, GB);
          if Max(Abs(RG - RowRG), Abs(GB - RowGB)) > 30 then Continue;
        end;
        for Y := Parts[K].Y0 to Parts[K].Y1 - 1 do
          for X := Parts[K].X0 to Parts[K].X1 - 1 do
            if Lab[Y * W + X] = K then AMask[Y * W + X] := 1;
        Changed := True;
      end;
      if not Changed then Break;
    end;
  end;
end;

// Poszerza maske punkt po punkcie tylko tam, gdzie slad slabnie: nie przeskoczy
// jasnej przerwy na ramke tablicy.
procedure GrowDown(const AMask: TBytes; const ATrace: TArray<Single>;
  W, H, ASteps: Integer; ALevel: Double; out ADst: TBytes);
var
  Res, Prev: TBytes;
  Step, X, Y, I: Integer;
  V: Double;
  Take: Boolean;
begin
  Res := Copy(AMask);
  for Step := 1 to ASteps do
  begin
    Prev := Copy(Res);
    for Y := 1 to H - 2 do
      for X := 1 to W - 2 do
      begin
        I := Y * W + X;
        if (Prev[I] <> 0) or (ATrace[I] <= ALevel) then Continue;
        V := ATrace[I] - 1;
        Take := False;
        if (Prev[I - 1] <> 0) and (ATrace[I - 1] >= V) then Take := True;
        if (Prev[I + 1] <> 0) and (ATrace[I + 1] >= V) then Take := True;
        if (Prev[I - W] <> 0) and (ATrace[I - W] >= V) then Take := True;
        if (Prev[I + W] <> 0) and (ATrace[I + W] >= V) then Take := True;
        if Take then Res[I] := 1;
      end;
  end;
  ADst := Res;
end;

// Punkty ciemniejsze od tla tablicy, ktore nie sa znakami (ramka, otoczenie),
// dostaja w AWide wartosc 2: zostaja na zdjeciu i nie daja koloru.
procedure KeepFrame(const AMask, ABody: TBytes; const AData, ATrace: TArray<Single>;
  W, H, ASpan: Integer; ALimit: Double; var AWide: TBytes);
var
  Sum: TArray<Double>;
  Cnt: TArray<Integer>;
  Dark, Inner: TArray<Single>;
  Lab: TArray<Integer>;
  Parts: TArray<TPart>;
  Letter, Outside: TBytes;
  X, Y, I, N: Integer;
  V: Double;
begin
  SetLength(Dark, W * H);
  SetLength(Sum, W + 1);
  SetLength(Cnt, W + 1);
  for X := 0 to W - 1 do
  begin
    Sum[X + 1] := Sum[X];
    Cnt[X + 1] := Cnt[X];
    for Y := 0 to H - 1 do
    begin
      I := Y * W + X;
      if AMask[I] = 0 then Continue;
      Sum[X + 1] := Sum[X + 1] + AData[I] - ATrace[I];
      Inc(Cnt[X + 1]);
    end;
  end;
  for X := 0 to W - 1 do
  begin
    N := Cnt[Min(W, X + ASpan + 1)] - Cnt[Max(0, X - ASpan)];
    if N = 0 then Continue;
    V := (Sum[Min(W, X + ASpan + 1)] - Sum[Max(0, X - ASpan)]) / N + ALimit;
    for Y := 0 to H - 1 do
    begin
      I := Y * W + X;
      if (ABody[I] = 0) and (AData[I] > V) then Dark[I] := 1;
    end;
  end;
  // W masce ramka to tylko ciemny obszar, ktory wychodzi poza nia i jest
  // oddzielony od liter jasnym tlem; reszta to brzegi liter.
  SetLength(Inner, W * H);
  for I := 0 to W * H - 1 do
    if (AWide[I] <> 0) and ((Dark[I] > 0) or (ABody[I] <> 0)) then Inner[I] := 1;
  N := LabelParts(Inner, AMask, W, H, 0.5, Lab, Parts);
  SetLength(Letter, N + 1);
  SetLength(Outside, N + 1);
  for Y := 1 to H - 2 do
    for X := 1 to W - 2 do
    begin
      I := Y * W + X;
      if Lab[I] = 0 then Continue;
      if ABody[I] <> 0 then Letter[Lab[I]] := 1;
      if ((AWide[I - 1] = 0) and (Dark[I - 1] > 0)) or
         ((AWide[I + 1] = 0) and (Dark[I + 1] > 0)) or
         ((AWide[I - W] = 0) and (Dark[I - W] > 0)) or
         ((AWide[I + W] = 0) and (Dark[I + W] > 0)) then Outside[Lab[I]] := 1;
    end;
  for I := 0 to W * H - 1 do
    if AWide[I] = 0 then
    begin
      if Dark[I] > 0 then AWide[I] := 2;
    end
    else if (Lab[I] > 0) and (Letter[Lab[I]] = 0) and (Outside[Lab[I]] <> 0) then
      AWide[I] := 2;
end;

// Grubosc kreski: dwa pola przez obwod
function MarkThick(const AMask: TBytes; W, H: Integer): Double;
var
  X, Y, I, Area, Border: Integer;
begin
  Area := 0;
  Border := 0;
  for Y := 1 to H - 2 do
    for X := 1 to W - 2 do
    begin
      I := Y * W + X;
      if AMask[I] = 0 then Continue;
      Inc(Area);
      if AMask[I - 1] = 0 then Inc(Border);
      if AMask[I + 1] = 0 then Inc(Border);
      if AMask[I - W] = 0 then Inc(Border);
      if AMask[I + W] = 0 then Inc(Border);
    end;
  Result := 2 * Area / Max(1, Border);
end;

// Jasna cyfra bywa miejscami szersza od okna sladu (zlane kreski czcionki
// datownika) i jej srodek nie ma sladu. Dobiera punkty tuz przy znakach, ktore
// maja kolor znakow i sa jasniejsze od szerszego otoczenia. Slad z dziurami
// zaniza tez grubosc kreski, od ktorej zalezy zasieg, wiec do trzech razy.
// Zmienia AMask i AThick.
procedure FillThick(const AData, ATrace, ARGB: TArray<Single>; W, H: Integer;
  var AThick: Double; var AMask: TBytes);
var
  Wide: TArray<Single>;
  Near: TBytes;
  Tint: TArray<Double>;
  I, C, N, Pass: Integer;
  Peak, Thin, Start: Double;
  Same, Changed: Boolean;
begin
  Peak := Percentile(ATrace, AMask, W * H, 0.8);
  SetLength(Tint, 3);
  N := 0;
  for I := 0 to W * H - 1 do
    if (AMask[I] <> 0) and (ATrace[I] > 0.8 * Peak) then
    begin
      for C := 0 to 2 do
        Tint[C] := Tint[C] + ARGB[I * 3 + C];
      Inc(N);
    end;
  if N = 0 then Exit;
  Thin := Max(0.1, MarkThick(AMask, W, H));
  Start := AThick;
  for Pass := 1 to 3 do
  begin
    TopHat(AData, W, H, Max(3, Round(AThick * cThickWin)), Wide);
    GrowDisk(AMask, W, H, Max(2, Round(AThick * cThickReach)), Near);
    Changed := False;
    for I := 0 to W * H - 1 do
    begin
      if (AMask[I] <> 0) or (Near[I] = 0) or (Wide[I] < 0.5 * Peak) then Continue;
      Same := True;
      for C := 0 to 2 do
        if Abs(ARGB[I * 3 + C] - Tint[C] / N) > cSameTint then Same := False;
      if not Same then Continue;
      AMask[I] := 1;
      Changed := True;
    end;
    if not Changed then Break;
    AThick := Start * EnsureRange(MarkThick(AMask, W, H) / Thin, 1.0, cMaxThick);
  end;
end;

// Cale rozpoznawanie dla napisu biegnacego w poziomie. ARGB: po trzy na punkt.
function FindLine(const ARGB: TArray<Single>; const AInside: TBytes;
  W, H, ASide: Integer; out AMask: TBytes; out APlain: Boolean): Double;
var
  Best: TArray<TFound>;
  Data, Raw, Trace: TArray<Single>;
  Lab, Hist: TArray<Integer>;
  Parts: TArray<TPart>;
  Mask, Body, Wide, Rim: TBytes;
  Ch, Win, R, LastR, I, X, Y, N, Pick, Reach, Grow, C, Total, Off, V, Sum: Integer;
  X0, X1, Y0, Y1: Integer;
  Level, Peak, Bright: Double;
  Med: TArray<Integer>;
  Odd: Boolean;
begin
  Result := 0;
  AMask := nil;
  APlain := False;
  SetLength(Best, 3);
  SetLength(Raw, W * H);
  for Ch := 0 to 2 do
  begin
    for I := 0 to W * H - 1 do
      if Ch = 0 then
        Raw[I] := ARGB[I * 3] - ARGB[I * 3 + 2]
      else if Ch = 1 then
        Raw[I] := (ARGB[I * 3] + ARGB[I * 3 + 1] + ARGB[I * 3 + 2]) / 3
      else
        Raw[I] := -(ARGB[I * 3] + ARGB[I * 3 + 1] + ARGB[I * 3 + 2]) / 3;
    Smooth(Raw, W, H, EnsureRange(Round(ASide * 0.0002 * ASide), 1, 5), Data);
    LastR := 0;
    for Win := 0 to 2 do
    begin
      if Win = 0 then
        R := Max(3, Round(ASide * 0.045))
      else if Win = 1 then
        R := Max(3, Round(ASide * 0.08))
      else
        R := Max(3, Round(ASide * 0.15));
      if R = LastR then Continue;
      LastR := R;
      TopHat(Data, W, H, R, Trace);
      Level := Percentile(Trace, AInside, W * H, 0.99) * 0.75;
      while Level > cMinLevel do
      begin
        N := LabelParts(Trace, AInside, W, H, Level, Lab, Parts);
        TryRow(Trace, Data, W, H, Level, Lab, Parts, N, True, Best, Ch);
        TryRow(Trace, Data, W, H, Level, Lab, Parts, N, False, Best, Ch);
        Level := Level * cLevelStep;
      end;
    end;
  end;

  // Data z ciemna obwodka pasuje dwa razy: lepiej wziac jasne cyfry
  Pick := 0;
  if Best[1].Score > Best[0].Score then Pick := 1;
  Bright := Best[Pick].Score;
  if (Best[2].Score > Bright) and
     ((Bright < 0.65 * Best[2].Score) or (Best[Pick].Above < 0.05)) then Pick := 2;
  Result := Best[Pick].Score;
  if Result < cMinScore then Exit;

  Mask := Best[Pick].Mask;
  Trace := Best[Pick].Trace;
  // Data: po petli zostaly w niej wartosci dla ciemnych znakow (Ch = 2)
  ExtendRow(Trace, Data, ARGB, AInside, Mask, W, H, Pick = 2);

  if Pick < 2 then
  begin
    for I := 0 to W * H - 1 do
      if Pick = 0 then
        Raw[I] := ARGB[I * 3] - ARGB[I * 3 + 2]
      else
        Raw[I] := (ARGB[I * 3] + ARGB[I * 3 + 1] + ARGB[I * 3 + 2]) / 3;
    Smooth(Raw, W, H, EnsureRange(Round(ASide * 0.0002 * ASide), 1, 5), Data);
    FillThick(Data, Trace, ARGB, W, H, Best[Pick].Thick, Mask);
  end;

  // caly slad znaku, potem obwodka: poswiata daty jest szersza
  Peak := Percentile(Trace, Mask, W * H, 0.8);
  if Pick < 2 then
  begin
    Reach := Max(2, Round(Best[Pick].Thick * 1.2));
    Level := Peak * 0.2;
  end
  else
  begin
    Reach := Max(2, Round(Best[Pick].Thick * 0.6));
    Level := Peak * 0.3;
  end;
  if Pick = 0 then
    Grow := Max(2, Round(Best[Pick].Thick * 1.6))
  else
    Grow := Max(2, Round(Best[Pick].Thick * 0.75));
  if Pick < 2 then
  begin
    GrowDisk(Mask, W, H, Reach, Body);
    for I := 0 to W * H - 1 do
      if (Body[I] <> 0) and (Mask[I] = 0) and (Trace[I] <= Level) then Body[I] := 0;
  end
  else
    GrowDown(Mask, Trace, W, H, Reach, Level, Body);
  GrowDisk(Body, W, H, Grow, Wide);
  if Pick = 2 then
    KeepFrame(Mask, Body, Data, Trace, W, H, Round(Best[Pick].Thick * 6),
      Peak * 0.45, Wide);
  AMask := Wide;

  // tlo miedzy znakami jednolite: tablica, szyld, niebo
  APlain := Pick = 2;
  if APlain then Exit;
  X0 := W; X1 := -1; Y0 := H; Y1 := -1;
  for I := 0 to W * H - 1 do
    if Mask[I] <> 0 then
    begin
      X := I mod W;
      Y := I div W;
      if X < X0 then X0 := X;
      if X > X1 then X1 := X;
      if Y < Y0 then Y0 := Y;
      if Y > Y1 then Y1 := Y;
    end;
  GrowDisk(Wide, W, H, 1, Body);
  GrowDisk(Wide, W, H, Max(3, Round(2 * Best[Pick].Thick)), Rim);
  Total := 0;
  for Y := Y0 to Y1 do
    for X := X0 to X1 do
      if (Rim[Y * W + X] <> 0) and (Body[Y * W + X] = 0) then Inc(Total);
  if Total <= 20 then Exit;
  SetLength(Med, 3);
  for C := 0 to 2 do
  begin
    Hist := nil;
    SetLength(Hist, 256);
    for Y := Y0 to Y1 do
      for X := X0 to X1 do
        if (Rim[Y * W + X] <> 0) and (Body[Y * W + X] = 0) then
          Inc(Hist[EnsureRange(Round(ARGB[(Y * W + X) * 3 + C]), 0, 255)]);
    Sum := 0;
    Med[C] := -1;
    for V := 0 to 255 do
    begin
      Inc(Sum, Hist[V]);
      if (Med[C] < 0) and (Sum * 2 >= Total) then Med[C] := V;
    end;
  end;
  Off := 0;
  for Y := Y0 to Y1 do
    for X := X0 to X1 do
      if (Rim[Y * W + X] <> 0) and (Body[Y * W + X] = 0) then
      begin
        Odd := False;
        for C := 0 to 2 do
          if Abs(ARGB[(Y * W + X) * 3 + C] - Med[C]) > 8 then Odd := True;
        if Odd then Inc(Off);
      end;
  APlain := Off < 0.1 * Total;
end;

function FindMarks(Bmp: TBitmap; const AHole: TBytes; const HoleRect: TRect;
  out AMarks: TBytes; out AMarkRect: TRect; out APlain: Boolean): Boolean;
var
  HW, HH, X0, X1, Y0, Y1, X, Y, C, I, J, Side, F, Mg, Rx, Ry, FW, FH, W, H: Integer;
  RGB, Turned: TArray<Single>;
  Paint: TArray<Integer>;
  Inside, InsideT, MaskA, MaskB, Res: TBytes;
  PlainA, PlainB: Boolean;
  ScoreA, ScoreB, Cells: Double;
  Row: PBgrRow;
  Box: TRect;
begin
  Result := False;
  AMarks := nil;
  APlain := False;
  AMarkRect := HoleRect;
  HW := HoleRect.Right - HoleRect.Left;
  HH := HoleRect.Bottom - HoleRect.Top;
  if (HW <= 0) or (HH <= 0) or (Length(AHole) < HW * HH) then Exit;
  if (HoleRect.Left < 0) or (HoleRect.Top < 0) or
     (HoleRect.Right > Bmp.Width) or (HoleRect.Bottom > Bmp.Height) then Exit;

  X0 := HW; X1 := -1; Y0 := HH; Y1 := -1;
  for Y := 0 to HH - 1 do
    for X := 0 to HW - 1 do
      if AHole[Y * HW + X] <> 0 then
      begin
        if X < X0 then X0 := X;
        if X > X1 then X1 := X;
        if Y < Y0 then Y0 := Y;
        if Y > Y1 then Y1 := Y;
      end;
  if X1 < X0 then Exit;

  // wycinek z zapasem, zmniejszony F razy przy duzym zamalowaniu
  Side := Min(X1 - X0 + 1, Y1 - Y0 + 1);
  F := Max(1, (Side + cWorkSide - 1) div cWorkSide);
  Mg := (Side * 3) div 5 + 4 * F;
  Rx := Max(0, HoleRect.Left + X0 - Mg);
  Ry := Max(0, HoleRect.Top + Y0 - Mg);
  FW := Min(Bmp.Width, HoleRect.Left + X1 + 1 + Mg) - Rx;
  FH := Min(Bmp.Height, HoleRect.Top + Y1 + 1 + Mg) - Ry;
  W := FW div F;
  H := FH div F;
  if (W < 16) or (H < 8) then Exit;
  FW := W * F;
  FH := H * F;
  SetLength(RGB, W * H * 3);
  SetLength(Paint, W * H);
  for Y := 0 to FH - 1 do
  begin
    Row := Bmp.ScanLine[Ry + Y];
    for X := 0 to FW - 1 do
    begin
      I := (Y div F) * W + X div F;
      RGB[I * 3] := RGB[I * 3] + Row^[Rx + X].R;
      RGB[I * 3 + 1] := RGB[I * 3 + 1] + Row^[Rx + X].G;
      RGB[I * 3 + 2] := RGB[I * 3 + 2] + Row^[Rx + X].B;
      J := (Ry + Y - HoleRect.Top) * HW + Rx + X - HoleRect.Left;
      if (Rx + X >= HoleRect.Left) and (Rx + X < HoleRect.Right) and
         (Ry + Y >= HoleRect.Top) and (Ry + Y < HoleRect.Bottom) then
        if AHole[J] <> 0 then Inc(Paint[I]);
    end;
  end;
  Cells := F * F;
  SetLength(Inside, W * H);
  for I := 0 to W * H - 1 do
  begin
    for C := 0 to 2 do
      RGB[I * 3 + C] := RGB[I * 3 + C] / Cells;
    if Paint[I] * 2 >= F * F then Inside[I] := 1;
  end;
  Side := Max(1, Side div F);

  // napis poziomy, pionowy (zdjecie obrocone) albo nie wiadomo
  ScoreA := 0;
  ScoreB := 0;
  PlainA := False;
  PlainB := False;
  MaskA := nil;
  MaskB := nil;
  if (Y1 - Y0) <= (X1 - X0) * 1.6 then
    ScoreA := FindLine(RGB, Inside, W, H, Side, MaskA, PlainA);
  if (X1 - X0) <= (Y1 - Y0) * 1.6 then
  begin
    SetLength(Turned, W * H * 3);
    SetLength(InsideT, W * H);
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        InsideT[X * H + Y] := Inside[Y * W + X];
        for C := 0 to 2 do
          Turned[(X * H + Y) * 3 + C] := RGB[(Y * W + X) * 3 + C];
      end;
    ScoreB := FindLine(Turned, InsideT, H, W, Side, MaskB, PlainB);
  end;
  if Max(ScoreA, ScoreB) < cMinScore then Exit;
  if ScoreB > ScoreA then
  begin
    SetLength(MaskA, W * H);
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
        MaskA[Y * W + X] := MaskB[X * H + Y];
    PlainA := PlainB;
  end;

  SetLength(Res, FW * FH);
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
      Res[Y * FW + X] := MaskA[(Y div F) * W + X div F];
  Box := HoleRect;
  Box.Left := Rx;
  Box.Top := Ry;
  Box.Right := Rx + FW;
  Box.Bottom := Ry + FH;
  AMarks := Res;
  AMarkRect := Box;
  APlain := PlainA;
  Result := True;
end;

procedure FillPlain(Bmp: TBitmap; const AMarks: TBytes; const AMarkRect: TRect;
  ProtMask, AlphaMask: TBitmap);
var
  RW, RH, X, Y, I, K, N, C, Iter, L, R, U, D, Count, Total, Sum: Integer;
  Cell, Hist: TArray<Integer>;
  Val: TArray<Single>;
  Hole, Skip, Ring: TBytes;
  Mean: TArray<Double>;
  Row: PBgrRow;
  Prot: PMaskRow;
  Delta, Worst, Grain, Noise: Double;
  Seed: Cardinal;
begin
  RW := AMarkRect.Right - AMarkRect.Left;
  RH := AMarkRect.Bottom - AMarkRect.Top;
  if (RW < 3) or (RH < 3) then Exit;
  Hole := Copy(AMarks);
  SetLength(Skip, RW * RH);
  for I := 0 to RW * RH - 1 do
    if AMarks[I] = 2 then
    begin
      Hole[I] := 0;
      Skip[I] := 1;
    end;
  if ProtMask <> nil then
    if (ProtMask.Width = Bmp.Width) and (ProtMask.Height = Bmp.Height) then
      for Y := 0 to RH - 1 do
      begin
        Prot := ProtMask.ScanLine[AMarkRect.Top + Y];
        for X := 0 to RW - 1 do
          if Prot^[AMarkRect.Left + X] <> 0 then Hole[Y * RW + X] := 0;
      end;
  if AlphaMask <> nil then
    if (AlphaMask.Width = Bmp.Width) and (AlphaMask.Height = Bmp.Height) then
      for Y := 0 to RH - 1 do
      begin
        Prot := AlphaMask.ScanLine[AMarkRect.Top + Y];
        for X := 0 to RW - 1 do
          if Prot^[AMarkRect.Left + X] = 0 then Hole[Y * RW + X] := 0;
      end;

  SetLength(Val, RW * RH * 3);
  N := 0;
  for Y := 0 to RH - 1 do
  begin
    Row := Bmp.ScanLine[AMarkRect.Top + Y];
    for X := 0 to RW - 1 do
    begin
      I := Y * RW + X;
      Val[I * 3] := Row^[AMarkRect.Left + X].R;
      Val[I * 3 + 1] := Row^[AMarkRect.Left + X].G;
      Val[I * 3 + 2] := Row^[AMarkRect.Left + X].B;
      if Hole[I] <> 0 then Inc(N);
    end;
  end;
  if (N = 0) or (N = RW * RH) then Exit;

  // ziarno: roznica jasnosci sasiadow w pasku tuz za maska
  GrowDisk(Hole, RW, RH, 3, Ring);
  SetLength(Hist, 256);
  SetLength(Mean, 3);
  Count := 0;
  Total := 0;
  for Y := 0 to RH - 1 do
    for X := 1 to RW - 2 do
    begin
      I := Y * RW + X;
      if (Ring[I] = 0) or (Hole[I] <> 0) or (Skip[I] <> 0) then Continue;
      for C := 0 to 2 do
        Mean[C] := Mean[C] + Val[I * 3 + C];
      Inc(Count);
      if (Hole[I - 1] <> 0) or (Hole[I + 1] <> 0) or (Skip[I - 1] <> 0) or
         (Skip[I + 1] <> 0) then Continue;
      Delta := 0;
      for C := 0 to 2 do
        Delta := Delta + Val[I * 3 + C] - (Val[(I - 1) * 3 + C] + Val[(I + 1) * 3 + C]) / 2;
      Inc(Hist[EnsureRange(Round(Abs(Delta) / 3 * 8), 0, 255)]);
      Inc(Total);
    end;
  Grain := 0;
  Sum := 0;
  for I := 0 to 255 do
  begin
    Inc(Sum, Hist[I]);
    if Sum * 2 >= Total then
    begin
      Grain := Min(10.0, I / 8 * 1.5);
      Break;
    end;
  end;
  for C := 0 to 2 do
    Mean[C] := Mean[C] / Max(1, Count);

  SetLength(Cell, N);
  K := 0;
  for I := 0 to RW * RH - 1 do
    if Hole[I] <> 0 then
    begin
      Cell[K] := I;
      Inc(K);
      for C := 0 to 2 do
        Val[I * 3 + C] := Mean[C];
    end;
  // kazdy punkt = srednia czterech sasiadow; na brzegu wycinka odbicie
  for Iter := 1 to 600 do
  begin
    Worst := 0;
    for K := 0 to N - 1 do
    begin
      I := Cell[K];
      X := I mod RW;
      L := I - 1;
      R := I + 1;
      U := I - RW;
      D := I + RW;
      if X = 0 then L := R;
      if X = RW - 1 then R := L;
      if U < 0 then U := D;
      if D >= RW * RH then D := U;
      if Skip[L] <> 0 then L := I;
      if Skip[R] <> 0 then R := I;
      if Skip[U] <> 0 then U := I;
      if Skip[D] <> 0 then D := I;
      for C := 0 to 2 do
      begin
        Delta := 1.85 * ((Val[L * 3 + C] + Val[R * 3 + C] + Val[U * 3 + C] +
          Val[D * 3 + C]) * 0.25 - Val[I * 3 + C]);
        Val[I * 3 + C] := Val[I * 3 + C] + Delta;
        if Abs(Delta) > Worst then Worst := Abs(Delta);
      end;
    end;
    if Worst < 0.05 then Break;
  end;

  for Y := 0 to RH - 1 do
  begin
    Row := Bmp.ScanLine[AMarkRect.Top + Y];
    for X := 0 to RW - 1 do
    begin
      I := Y * RW + X;
      if Hole[I] = 0 then Continue;
      Seed := Cardinal(I + 1) * $9E3779B1;
      Seed := (Seed xor (Seed shr 15)) * $85EBCA77;
      Seed := Seed xor (Seed shr 13);
      Noise := ((Seed and 1023) / 511.5 - 1) * Grain;
      Row^[AMarkRect.Left + X].R := EnsureRange(Round(Val[I * 3] + Noise), 0, 255);
      Row^[AMarkRect.Left + X].G := EnsureRange(Round(Val[I * 3 + 1] + Noise), 0, 255);
      Row^[AMarkRect.Left + X].B := EnsureRange(Round(Val[I * 3 + 2] + Noise), 0, 255);
    end;
  end;
end;

end.
