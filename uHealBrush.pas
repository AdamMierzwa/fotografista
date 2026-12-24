unit uHealBrush;

// Usuwanie skaz (panel Retusz, bmHeal). Plamy niczego nie kopiuja z sasiedztwa.
// Rysy (2026-12-23): kolor z wypelnienia harmonicznego, faktura (tapeta, tkanina,
// ziarno) z okolicy przez FillDefect z uObjectRemoval; samo wypelnienie
// harmoniczne zostawialo rozmyta smuge.
// Kod wedlug Neona, 2026-12-22. Zmiany wzgledem jego tekstu:
// - rysy: prog MinT zalezny od Sily jak w poprzedniej, sprawdzonej wersji
//   (w ostatnim tekscie wypadl, zostalo stale 6.0),
// - plamy: gdy pedzel zakrywa caly obraz, brak brzegu = brak zmian.

interface

uses
  Winapi.Windows, System.Types, System.SysUtils, System.Math, Vcl.Graphics;

// Zwraca promien obszaru roboczego pedzla (dla FStrokeDirtyRect).
function HealBrushOuterRadius(Radius: Integer): Integer;

// Usuwanie skaz:
// SpotMode = True  -> "Plamy i pryszcze" (separacja czestotliwosci + DetectSingleClick dla malych klikniec)
// SpotMode = False -> "Rysy i pekniecia" (morfologia r = 3 + wypelnienie harmoniczne z faktura okolicy)
// Strength (1..100): plamy - jak mocno skaza znika (100 = calkiem, 50 = blednie
// o polowe; wykrywanie zawsze w pelnej czulosci), rysy - czulosc wykrywania.
procedure HealBrushStroke(SrcBmp, DstBmp: TBitmap; const Pts: TArray<TPoint>;
  Radius, Strength: Integer; SpotMode: Boolean = True;
  ProtMask: TBitmap = nil; AlphaMask: TBitmap = nil);
// ProtMask (<> 0) i AlphaMask (= 0): stad faktura rys nie jest brana.

// Kwadrat odleglosci punktu od odcinka (takze miekka krawedz pedzli, fMain).
function DistToSegmentSq(Px, Py, Ax, Ay, Bx, By: Double): Double; inline;

implementation

uses
  uObjectRemoval;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  cSolverMaxIter   = 250;
  cSolverStopEps   = 0.15;
  cSorOmega        = 1.85;
  cMaxChunkArea    = 1500000;
  cSpotGridMax     = 96;
  cSpotSolverIter  = 400;
  cSpotSolverEps   = 0.05;
  cClickThresh     = 2.0;   // prog skazy, klikniecie malym pedzlem
  cSpotThresh      = 3.0;   // prog skazy, wiekszy pedzel i zamalowanie
  cScratchPad      = 96;    // okolica rysy, z ktorej brana jest faktura
  cScratchMinPart  = 8;     // krotsze kawalki to wzor, nie rysa
  cScratchBlur     = 3.0;   // granica miedzy kolorem a faktura

function HealBrushOuterRadius(Radius: Integer): Integer;
begin
  Result := Max(1, Radius) + 2;
end;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

// Deterministyczny szum o przyblizonym rozkladzie Gaussa (srednia 0, sigma ~ 1).
// Bez inline i z wylaczonymi kontrolami $Q/$R (bezpieczne w Debug).
{$IFOPT Q+}{$DEFINE HAD_Q_ON}{$Q-}{$ENDIF}
{$IFOPT R+}{$DEFINE HAD_R_ON}{$R-}{$ENDIF}
function PixelNoise(X, Y: Integer): Double;
var
  H1, H2, H3: Cardinal;
begin
  H1 := Cardinal(X) * Cardinal(374761393) + Cardinal(Y) * Cardinal(668265263);
  H1 := (H1 xor (H1 shr 13)) * Cardinal(1274126177);
  H1 := H1 xor (H1 shr 16);

  H2 := (H1 * Cardinal(2246822519)) xor (H1 shr 15);
  H3 := (H2 * Cardinal(3266489917)) xor (H2 shr 13);

  Result := (((H1 and $FFFF) / 65535.0) +
             ((H2 and $FFFF) / 65535.0) +
             ((H3 and $FFFF) / 65535.0) - 1.5) * 2.0;
end;
{$IFDEF HAD_Q_ON}{$Q+}{$UNDEF HAD_Q_ON}{$ENDIF}
{$IFDEF HAD_R_ON}{$R+}{$UNDEF HAD_R_ON}{$ENDIF}

function DistToSegmentSq(Px, Py, Ax, Ay, Bx, By: Double): Double; inline;
var
  Dx, Dy, LenSq, T, ProjX, ProjY: Double;
begin
  Dx := Bx - Ax;
  Dy := By - Ay;
  LenSq := Dx * Dx + Dy * Dy;
  if LenSq <= 1E-6 then
    Exit(Sqr(Px - Ax) + Sqr(Py - Ay));
  T := ((Px - Ax) * Dx + (Py - Ay) * Dy) / LenSq;
  if T < 0.0 then T := 0.0
  else if T > 1.0 then T := 1.0;
  ProjX := Ax + T * Dx;
  ProjY := Ay + T * Dy;
  Result := Sqr(Px - ProjX) + Sqr(Py - ProjY);
end;

function SimplifyPoints(const Pts: TArray<TPoint>; MinDist: Double): TArray<TPoint>;
var
  I, Cnt: Integer;
  MinDistSq: Double;
  Last: TPoint;
begin
  if Length(Pts) <= 1 then
  begin
    Result := Copy(Pts);
    Exit;
  end;
  MinDistSq := Sqr(Max(1.0, MinDist));
  SetLength(Result, Length(Pts));
  Result[0] := Pts[0];
  Last := Pts[0];
  Cnt := 1;
  for I := 1 to High(Pts) - 1 do
  begin
    if Sqr(Pts[I].X - Last.X) + Sqr(Pts[I].Y - Last.Y) >= MinDistSq then
    begin
      Result[Cnt] := Pts[I];
      Last := Pts[I];
      Inc(Cnt);
    end;
  end;
  if (Pts[High(Pts)].X <> Last.X) or (Pts[High(Pts)].Y <> Last.Y) then
  begin
    Result[Cnt] := Pts[High(Pts)];
    Inc(Cnt);
  end;
  SetLength(Result, Cnt);
end;

// Sprawdza, czy pociagniecie jest kliknieciem (lub drobnym drgnieciem reki).
function IsSingleClickStroke(const Pts: TArray<TPoint>; Radius: Integer): Boolean;
var
  I, MinX, MaxX, MinY, MaxY, Lim: Integer;
begin
  if Length(Pts) <= 1 then Exit(True);
  MinX := Pts[0].X; MaxX := MinX;
  MinY := Pts[0].Y; MaxY := MinY;
  for I := 1 to High(Pts) do
  begin
    if Pts[I].X < MinX then MinX := Pts[I].X;
    if Pts[I].X > MaxX then MaxX := Pts[I].X;
    if Pts[I].Y < MinY then MinY := Pts[I].Y;
    if Pts[I].Y > MaxY then MaxY := Pts[I].Y;
  end;
  Lim := Max(2, Radius div 4);
  Result := (MaxX - MinX <= Lim) and (MaxY - MinY <= Lim);
end;

// 1D filtr min/max (algorytm van Herka) z powieleniem skrajnych pikseli na brzegu.
procedure Filter1DMinMax(const Src: TBytes; Len, Radius: Integer;
  IsMax: Boolean; var Buf, Prefix, Suffix, Dst: TBytes);
var
  K, PadLen, I, BlockEnd: Integer;
  V: Byte;
begin
  if Len <= 0 then Exit;
  if Radius <= 0 then
  begin
    Move(Src[0], Dst[0], Len);
    Exit;
  end;
  K := 2 * Radius + 1;
  PadLen := Len + 2 * Radius;
  if Length(Buf) < PadLen then
  begin
    SetLength(Buf, PadLen);
    SetLength(Prefix, PadLen);
    SetLength(Suffix, PadLen);
  end;
  FillChar(Buf[0], Radius, Src[0]);
  Move(Src[0], Buf[Radius], Len);
  FillChar(Buf[Radius + Len], Radius, Src[Len - 1]);

  if IsMax then
  begin
    for I := 0 to PadLen - 1 do
      if (I mod K) = 0 then
        Prefix[I] := Buf[I]
      else
      begin
        V := Prefix[I - 1];
        if Buf[I] > V then Prefix[I] := Buf[I] else Prefix[I] := V;
      end;
    for I := PadLen - 1 downto 0 do
      if (I = PadLen - 1) or (((I + 1) mod K) = 0) then
        Suffix[I] := Buf[I]
      else
      begin
        V := Suffix[I + 1];
        if Buf[I] > V then Suffix[I] := Buf[I] else Suffix[I] := V;
      end;
    for I := 0 to Len - 1 do
    begin
      BlockEnd := I + K - 1;
      if Suffix[I] > Prefix[BlockEnd] then
        Dst[I] := Suffix[I]
      else
        Dst[I] := Prefix[BlockEnd];
    end;
  end
  else
  begin
    for I := 0 to PadLen - 1 do
      if (I mod K) = 0 then
        Prefix[I] := Buf[I]
      else
      begin
        V := Prefix[I - 1];
        if Buf[I] < V then Prefix[I] := Buf[I] else Prefix[I] := V;
      end;
    for I := PadLen - 1 downto 0 do
      if (I = PadLen - 1) or (((I + 1) mod K) = 0) then
        Suffix[I] := Buf[I]
      else
      begin
        V := Suffix[I + 1];
        if Buf[I] < V then Suffix[I] := Buf[I] else Suffix[I] := V;
      end;
    for I := 0 to Len - 1 do
    begin
      BlockEnd := I + K - 1;
      if Suffix[I] < Prefix[BlockEnd] then
        Dst[I] := Suffix[I]
      else
        Dst[I] := Prefix[BlockEnd];
    end;
  end;
end;

procedure Morph2D(const Src: TBytes; W, H, Radius: Integer; IsMax: Boolean;
  var Tmp, Dst: TBytes);
var
  X, Y: Integer;
  LineIn, LineOut, Buf, Prefix, Suffix: TBytes;
begin
  SetLength(LineIn, Max(W, H));
  SetLength(LineOut, Max(W, H));
  for Y := 0 to H - 1 do
  begin
    Move(Src[Y * W], LineIn[0], W);
    Filter1DMinMax(LineIn, W, Radius, IsMax, Buf, Prefix, Suffix, LineOut);
    Move(LineOut[0], Tmp[Y * W], W);
  end;
  for X := 0 to W - 1 do
  begin
    for Y := 0 to H - 1 do
      LineIn[Y] := Tmp[Y * W + X];
    Filter1DMinMax(LineIn, H, Radius, IsMax, Buf, Prefix, Suffix, LineOut);
    for Y := 0 to H - 1 do
      Dst[Y * W + X] := LineOut[Y];
  end;
end;

// Szybkie rozmycie Gaussa na tablicy Single (3 przebiegi box blur 1D, O(W*H)).
procedure BoxBlur1DSingle(const Src: TArray<Single>; Len, Radius: Integer;
  var Dst: TArray<Single>);
var
  I, LeftIdx, RightIdx, Win: Integer;
  Sum: Double;
begin
  if (Len <= 0) or (Radius <= 0) then
  begin
    if Len > 0 then Move(Src[0], Dst[0], Len * SizeOf(Single));
    Exit;
  end;
  Win := 2 * Radius + 1;
  Sum := Src[0] * (Radius + 1);
  for I := 1 to Radius do
    Sum := Sum + Src[Min(Len - 1, I)];
  Dst[0] := Sum / Win;
  for I := 1 to Len - 1 do
  begin
    LeftIdx := Max(0, I - Radius - 1);
    RightIdx := Min(Len - 1, I + Radius);
    Sum := Sum + Src[RightIdx] - Src[LeftIdx];
    Dst[I] := Sum / Win;
  end;
end;

procedure GaussBlurSingle(const Src: TArray<Single>; W, H: Integer;
  Sigma: Double; var Dst: TArray<Single>);
var
  Tmp, LineIn, LineOut: TArray<Single>;
  R, Pass, X, Y: Integer;
begin
  SetLength(Dst, W * H);
  if Sigma < 0.4 then
  begin
    Move(Src[0], Dst[0], W * H * SizeOf(Single));
    Exit;
  end;
  // Dla 3 przebiegow box blur: 3 * (2*R + 1)^2 / 12 ~ Sigma^2 -> R ~ Round(Sigma)
  R := Max(1, Round(Sqrt((4.0 * Sigma * Sigma + 1.0) / 3.0) * 0.5));
  SetLength(Tmp, W * H);
  SetLength(LineIn, Max(W, H));
  SetLength(LineOut, Max(W, H));
  Move(Src[0], Dst[0], W * H * SizeOf(Single));

  for Pass := 1 to 3 do
  begin
    for Y := 0 to H - 1 do
    begin
      Move(Dst[Y * W], LineIn[0], W * SizeOf(Single));
      BoxBlur1DSingle(LineIn, W, R, LineOut);
      Move(LineOut[0], Tmp[Y * W], W * SizeOf(Single));
    end;
    for X := 0 to W - 1 do
    begin
      for Y := 0 to H - 1 do
        LineIn[Y] := Tmp[Y * W + X];
      BoxBlur1DSingle(LineIn, H, R, LineOut);
      for Y := 0 to H - 1 do
        Dst[Y * W + X] := LineOut[Y];
    end;
  end;
end;

// Szybka mediana i MAD z tablicy bajtow w masce.
procedure ByteMedianAndMad(const Data, Mask: TBytes; Len: Integer;
  out Med, Mad: Double);
var
  Hist: array[0..255] of Integer;
  I, Total, Acc, MedInt: Integer;
begin
  FillChar(Hist, SizeOf(Hist), 0);
  Total := 0;
  for I := 0 to Len - 1 do
    if Mask[I] <> 0 then
    begin
      Inc(Hist[Data[I]]);
      Inc(Total);
    end;
  if Total = 0 then
  begin
    Med := 0.0;
    Mad := 0.0;
    Exit;
  end;
  Acc := 0;
  MedInt := 0;
  for I := 0 to 255 do
  begin
    Inc(Acc, Hist[I]);
    if Acc * 2 >= Total then
    begin
      MedInt := I;
      Break;
    end;
  end;
  Med := MedInt;

  FillChar(Hist, SizeOf(Hist), 0);
  for I := 0 to Len - 1 do
    if Mask[I] <> 0 then
      Inc(Hist[Abs(Integer(Data[I]) - MedInt)]);
  Acc := 0;
  Mad := 0.0;
  for I := 0 to 255 do
  begin
    Inc(Acc, Hist[I]);
    if Acc * 2 >= Total then
    begin
      Mad := I * 1.4826;
      Break;
    end;
  end;
end;

// Mediana z tablicy wartosci nieujemnych Single (histogram w kroku 0.25, zakres 0..255).
function NonNegMedianSingle(const Data: TArray<Single>; const Mask: TBytes;
  Len: Integer): Double;
var
  Hist: array[0..1020] of Integer;
  I, Total, Acc, Bin: Integer;
begin
  FillChar(Hist, SizeOf(Hist), 0);
  Total := 0;
  for I := 0 to Len - 1 do
    if Mask[I] <> 0 then
    begin
      Bin := EnsureRange(Round(Abs(Data[I]) * 4.0), 0, 1020);
      Inc(Hist[Bin]);
      Inc(Total);
    end;
  if Total = 0 then Exit(0.0);
  Acc := 0;
  for I := 0 to 1020 do
  begin
    Inc(Acc, Hist[I]);
    if Acc * 2 >= Total then
      Exit(I * 0.25);
  end;
  Result := 255.0;
end;

// Rasteryzuje pociagniecie Pts[I0..I1] o promieniu Radius do maski BrushMask.
procedure RasterizeStrokeMask(const Pts: TArray<TPoint>; I0, I1, Radius: Integer;
  const Roi: TRect; RW, RH: Integer; var BrushMask: TBytes);
var
  I, X, Y, IY, BX0, BY0, BX1, BY1: Integer;
  RadSq: Double;
begin
  SetLength(BrushMask, RW * RH);
  FillChar(BrushMask[0], RW * RH, 0);
  RadSq := Sqr(Double(Radius));
  if I0 = I1 then
  begin
    BX0 := Max(0, Pts[I0].X - Radius - Roi.Left);
    BY0 := Max(0, Pts[I0].Y - Radius - Roi.Top);
    BX1 := Min(RW - 1, Pts[I0].X + Radius - Roi.Left);
    BY1 := Min(RH - 1, Pts[I0].Y + Radius - Roi.Top);
    for Y := BY0 to BY1 do
      for X := BX0 to BX1 do
        if Sqr(Double(Roi.Left + X - Pts[I0].X)) +
           Sqr(Double(Roi.Top + Y - Pts[I0].Y)) <= RadSq then
          BrushMask[Y * RW + X] := 1;
  end
  else
  begin
    for I := I0 to I1 - 1 do
    begin
      BX0 := Max(0, Min(Pts[I].X, Pts[I + 1].X) - Radius - Roi.Left);
      BY0 := Max(0, Min(Pts[I].Y, Pts[I + 1].Y) - Radius - Roi.Top);
      BX1 := Min(RW - 1, Max(Pts[I].X, Pts[I + 1].X) + Radius - Roi.Left);
      BY1 := Min(RH - 1, Max(Pts[I].Y, Pts[I + 1].Y) + Radius - Roi.Top);
      for Y := BY0 to BY1 do
      begin
        IY := Roi.Top + Y;
        for X := BX0 to BX1 do
        begin
          if BrushMask[Y * RW + X] <> 0 then Continue;
          if DistToSegmentSq(Roi.Left + X, IY,
             Pts[I].X, Pts[I].Y, Pts[I + 1].X, Pts[I + 1].Y) <= RadSq then
            BrushMask[Y * RW + X] := 1;
        end;
      end;
    end;
  end;
end;

// --- CZESC 1: RYSY I PEKNIECIA (bez zmian wzgledem sprawdzonej wersji z czesci 5) ---

procedure DetectFromResponse(const Resp, BrushMask: TBytes; RW, RH, Strength: Integer;
  var OutDefect: TBytes);
var
  Med, Mad, KStroke, MinT, TVal, MedCore, TLow: Double;
  Core, CleanCore: TBytes;
  CoreHist: array[0..255] of Integer;
  X, Y, Idx, OffX, OffY, CoreCnt, Acc, I, NbrCore: Integer;
begin
  ByteMedianAndMad(Resp, BrushMask, RW * RH, Med, Mad);
  KStroke := 2.0 * (1.6 - 0.6 * EnsureRange(Strength, 1, 100) / 100.0);
  MinT := 14.0 - 0.06 * EnsureRange(Strength, 1, 100);
  TVal := Max(MinT, Med + KStroke * Max(Mad, 0.5));

  SetLength(Core, RW * RH);
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
    begin
      Idx := Y * RW + X;
      if (BrushMask[Idx] <> 0) and (Resp[Idx] >= TVal) then
        Core[Idx] := 1;
    end;

  SetLength(CleanCore, RW * RH);
  FillChar(CoreHist, SizeOf(CoreHist), 0);
  CoreCnt := 0;
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
    begin
      Idx := Y * RW + X;
      if Core[Idx] = 0 then Continue;
      NbrCore := 0;
      for OffY := -1 to 1 do
        for OffX := -1 to 1 do
          if ((OffX <> 0) or (OffY <> 0)) and
             (Core[(Y + OffY) * RW + (X + OffX)] <> 0) then
            Inc(NbrCore);
      if (NbrCore > 0) or (Resp[Idx] >= TVal * 1.5) then
      begin
        CleanCore[Idx] := 1;
        Inc(CoreHist[Resp[Idx]]);
        Inc(CoreCnt);
      end;
    end;
  if CoreCnt = 0 then Exit;

  Acc := 0;
  MedCore := TVal;
  for I := 0 to 255 do
  begin
    Inc(Acc, CoreHist[I]);
    if Acc * 2 >= CoreCnt then
    begin
      MedCore := I;
      Break;
    end;
  end;
  TLow := Max(3.0, 0.45 * MedCore);

  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
    begin
      Idx := Y * RW + X;
      if CleanCore[Idx] <> 0 then
        OutDefect[Idx] := 1
      else if (BrushMask[Idx] <> 0) and (Resp[Idx] >= TLow) then
      begin
        for OffY := -1 to 1 do
        begin
          for OffX := -1 to 1 do
            if CleanCore[(Y + OffY) * RW + (X + OffX)] <> 0 then
            begin
              OutDefect[Idx] := 1;
              Break;
            end;
          if OutDefect[Idx] <> 0 then Break;
        end;
      end;
    end;
end;

procedure DetectSingleClick(const SrcRows: array of PRGBTripleArray;
  const Roi: TRect; RW, RH, Cx, Cy, Radius: Integer;
  const BrushMask: TBytes; var OutDefect: TBytes);
var
  RingMinSq, RingMaxSq, DistSq, Dx, Dy, Det, V, SumV: Double;
  RingCnt, X, Y, IX, IY, Idx, Ch, I, Cnt, DilR: Integer;
  SumC, MeanC, Gx, Gy, SumCX, SumCY, MadCh: array[0..2] of Double;
  SumDX, SumDY, SumX2, SumY2, SumXY: Double;
  RingX, RingY: TArray<Integer>;
  ResHist: array[0..255] of Integer;
  NormMap: TArray<Single>;
  Cand, Visited, TmpMorph: TBytes;
  Stack: TArray<Integer>;
  SP, Cur, CurX, CurY, NX, NY, OffX, OffY, CntN: Integer;
  HalfRSq: Double;
  PixVal: Integer;
begin
  RingMinSq := Sqr(Double(Radius) + 1.0);
  RingMaxSq := Sqr(Double(Radius) + 3.5);
  RingCnt := 0;
  SumDX := 0; SumDY := 0; SumX2 := 0; SumY2 := 0; SumXY := 0;
  for Ch := 0 to 2 do
  begin
    SumC[Ch] := 0; SumCX[Ch] := 0; SumCY[Ch] := 0;
  end;

  SetLength(RingX, RW * RH);
  SetLength(RingY, RW * RH);
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    Dy := IY - Cy;
    for X := 0 to RW - 1 do
    begin
      IX := Roi.Left + X;
      Dx := IX - Cx;
      DistSq := Dx * Dx + Dy * Dy;
      if (DistSq >= RingMinSq) and (DistSq <= RingMaxSq) then
      begin
        RingX[RingCnt] := X;
        RingY[RingCnt] := Y;
        Inc(RingCnt);
        SumDX := SumDX + Dx;
        SumDY := SumDY + Dy;
        SumX2 := SumX2 + Dx * Dx;
        SumY2 := SumY2 + Dy * Dy;
        SumXY := SumXY + Dx * Dy;
        SumC[0] := SumC[0] + SrcRows[IY][IX].rgbtRed;
        SumC[1] := SumC[1] + SrcRows[IY][IX].rgbtGreen;
        SumC[2] := SumC[2] + SrcRows[IY][IX].rgbtBlue;
        SumCX[0] := SumCX[0] + SrcRows[IY][IX].rgbtRed   * Dx;
        SumCX[1] := SumCX[1] + SrcRows[IY][IX].rgbtGreen * Dx;
        SumCX[2] := SumCX[2] + SrcRows[IY][IX].rgbtBlue  * Dx;
        SumCY[0] := SumCY[0] + SrcRows[IY][IX].rgbtRed   * Dy;
        SumCY[1] := SumCY[1] + SrcRows[IY][IX].rgbtGreen * Dy;
        SumCY[2] := SumCY[2] + SrcRows[IY][IX].rgbtBlue  * Dy;
      end;
    end;
  end;
  if RingCnt < 8 then Exit;

  SumX2 := SumX2 - (SumDX * SumDX) / RingCnt;
  SumY2 := SumY2 - (SumDY * SumDY) / RingCnt;
  SumXY := SumXY - (SumDX * SumDY) / RingCnt;
  Det := SumX2 * SumY2 - SumXY * SumXY;

  for Ch := 0 to 2 do
  begin
    MeanC[Ch] := SumC[Ch] / RingCnt;
    SumCX[Ch] := SumCX[Ch] - (SumC[Ch] * SumDX) / RingCnt;
    SumCY[Ch] := SumCY[Ch] - (SumC[Ch] * SumDY) / RingCnt;
    if Abs(Det) > 1E-3 then
    begin
      Gx[Ch] := (SumCX[Ch] * SumY2 - SumCY[Ch] * SumXY) / Det;
      Gy[Ch] := (SumCY[Ch] * SumX2 - SumCX[Ch] * SumXY) / Det;
    end
    else
    begin
      Gx[Ch] := 0.0;
      Gy[Ch] := 0.0;
    end;
  end;

  for Ch := 0 to 2 do
  begin
    FillChar(ResHist, SizeOf(ResHist), 0);
    for I := 0 to RingCnt - 1 do
    begin
      IX := Roi.Left + RingX[I];
      IY := Roi.Top + RingY[I];
      Dx := IX - Cx;
      Dy := IY - Cy;
      case Ch of
        0: PixVal := SrcRows[IY][IX].rgbtRed;
        1: PixVal := SrcRows[IY][IX].rgbtGreen;
      else
        PixVal := SrcRows[IY][IX].rgbtBlue;
      end;
      V := Abs(PixVal - (MeanC[Ch] + Gx[Ch] * Dx + Gy[Ch] * Dy));
      Inc(ResHist[ClampByte(Round(V))]);
    end;
    Cnt := 0;
    MadCh[Ch] := 2.0;
    for I := 0 to 255 do
    begin
      Inc(Cnt, ResHist[I]);
      if Cnt * 2 >= RingCnt then
      begin
        MadCh[Ch] := Max(2.0, I * 1.4826);
        Break;
      end;
    end;
  end;

  SetLength(NormMap, RW * RH);
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    Dy := IY - Cy;
    for X := 0 to RW - 1 do
    begin
      Idx := Y * RW + X;
      if BrushMask[Idx] = 0 then Continue;
      IX := Roi.Left + X;
      Dx := IX - Cx;
      V := Abs(SrcRows[IY][IX].rgbtRed   - (MeanC[0] + Gx[0] * Dx + Gy[0] * Dy)) / MadCh[0];
      V := Max(V, Abs(SrcRows[IY][IX].rgbtGreen - (MeanC[1] + Gx[1] * Dx + Gy[1] * Dy)) / MadCh[1]);
      V := Max(V, Abs(SrcRows[IY][IX].rgbtBlue  - (MeanC[2] + Gx[2] * Dx + Gy[2] * Dy)) / MadCh[2]);
      NormMap[Idx] := V;
    end;
  end;

  SetLength(Cand, RW * RH);
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
    begin
      Idx := Y * RW + X;
      if BrushMask[Idx] = 0 then Continue;
      SumV := 0.0;
      CntN := 0;
      for OffY := -1 to 1 do
        for OffX := -1 to 1 do
          if BrushMask[(Y + OffY) * RW + (X + OffX)] <> 0 then
          begin
            SumV := SumV + NormMap[(Y + OffY) * RW + (X + OffX)];
            Inc(CntN);
          end;
      if (CntN > 0) and ((SumV / CntN) >= cClickThresh) then
        Cand[Idx] := 1;
    end;

  SetLength(Visited, RW * RH);
  SetLength(Stack, RW * RH);
  SP := 0;
  HalfRSq := Sqr(Double(Radius) * 0.5);
  for Y := 1 to RH - 2 do
  begin
    IY := Roi.Top + Y;
    for X := 1 to RW - 2 do
    begin
      Idx := Y * RW + X;
      if (Cand[Idx] <> 0) and (Visited[Idx] = 0) then
      begin
        IX := Roi.Left + X;
        if Sqr(Double(IX - Cx)) + Sqr(Double(IY - Cy)) <= HalfRSq then
        begin
          Visited[Idx] := 1;
          Stack[SP] := Idx;
          Inc(SP);
        end;
      end;
    end;
  end;

  while SP > 0 do
  begin
    Dec(SP);
    Cur := Stack[SP];
    CurY := Cur div RW;
    CurX := Cur - CurY * RW;
    for OffY := -1 to 1 do
      for OffX := -1 to 1 do
      begin
        if (OffX = 0) and (OffY = 0) then Continue;
        NX := CurX + OffX;
        NY := CurY + OffY;
        if (NX < 1) or (NX > RW - 2) or (NY < 1) or (NY > RH - 2) then Continue;
        Idx := NY * RW + NX;
        if (Cand[Idx] <> 0) and (Visited[Idx] = 0) then
        begin
          Visited[Idx] := 1;
          Stack[SP] := Idx;
          Inc(SP);
        end;
      end;
  end;

  DilR := Max(1, Radius div 8);
  SetLength(TmpMorph, RW * RH);
  Morph2D(Visited, RW, RH, DilR, True, TmpMorph, OutDefect);
  for Idx := 0 to RW * RH - 1 do
    if (OutDefect[Idx] <> 0) and (BrushMask[Idx] <> 0) then
      OutDefect[Idx] := 1
    else
      OutDefect[Idx] := 0;
end;

// Usuwa z maski kawalki krotsze niz MinPart (kropki wzoru wziete za ryse).
// Gdy wszystkie sa krotsze, zostaja najdluzsze.
procedure DropSmallParts(var Mask: TBytes; W, H, MinPart: Integer);
var
  Stack, Ext: TArray<Integer>;
  Lab: TArray<Integer>;
  I, J, Cnt, N, X, Y, NX, NY, X0, X1, Y0, Y1, Best: Integer;
begin
  SetLength(Lab, W * H);
  SetLength(Stack, W * H);
  SetLength(Ext, 1);
  N := 0;
  Best := 0;
  for I := 0 to W * H - 1 do
  begin
    if (Mask[I] = 0) or (Lab[I] <> 0) then Continue;
    N := N + 1;
    if N >= Length(Ext) then SetLength(Ext, 2 * N + 64);
    Lab[I] := N;
    Stack[0] := I;
    Cnt := 1;
    X0 := W; X1 := 0; Y0 := H; Y1 := 0;
    while Cnt > 0 do
    begin
      Cnt := Cnt - 1;
      J := Stack[Cnt];
      Y := J div W;
      X := J - Y * W;
      X0 := Min(X0, X);
      X1 := Max(X1, X);
      Y0 := Min(Y0, Y);
      Y1 := Max(Y1, Y);
      for NY := Max(0, Y - 1) to Min(H - 1, Y + 1) do
        for NX := Max(0, X - 1) to Min(W - 1, X + 1) do
        begin
          J := NY * W + NX;
          if (Mask[J] <> 0) and (Lab[J] = 0) then
          begin
            Lab[J] := N;
            Stack[Cnt] := J;
            Cnt := Cnt + 1;
          end;
        end;
    end;
    Ext[N] := Max(X1 - X0, Y1 - Y0) + 1;
    Best := Max(Best, Ext[N]);
  end;
  for I := 0 to W * H - 1 do
    if (Mask[I] <> 0) and (Ext[Lab[I]] < Min(MinPart, Best)) then
      Mask[I] := 0;
end;

// Oczyszcza maske rysy i poszerza ja o 1 px w granicach pedzla (rozmyty brzeg
// rysy). Avoid = dalszy ciag rysy poza maska (zamalowana tylko czesc pekniecia):
// stamtad faktura nie jest brana. Zakaz dla wszystkich podobnych miejsc zostawial
// same gladkie zrodla.
procedure PrepareScratch(const Resp, BrushMask: TBytes; RW, RH: Integer;
  var Defect, Avoid: TBytes);
var
  Hist: array[0..255] of Integer;
  Grown, Marks: TBytes;
  Stack: TArray<Integer>;
  I, J, X, Y, NX, NY, Cnt, Total, Acc, Med: Integer;
begin
  FillChar(Hist, SizeOf(Hist), 0);
  Total := 0;
  for I := 0 to RW * RH - 1 do
    if Defect[I] <> 0 then
    begin
      Inc(Hist[Resp[I]]);
      Inc(Total);
    end;
  if Total = 0 then Exit;
  Med := 255;
  Acc := 0;
  for I := 0 to 255 do
  begin
    Acc := Acc + Hist[I];
    if Acc * 2 >= Total then
    begin
      Med := I;
      Break;
    end;
  end;

  DropSmallParts(Defect, RW, RH, cScratchMinPart);
  SetLength(Grown, RW * RH);
  SetLength(Marks, RW * RH);
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
    begin
      I := Y * RW + X;
      if BrushMask[I] = 0 then Continue;
      if (Defect[I] <> 0) or (Defect[I - 1] <> 0) or (Defect[I + 1] <> 0) or
         (Defect[I - RW] <> 0) or (Defect[I + RW] <> 0) then
        Grown[I] := 1;
    end;
  Defect := Grown;

  // od rysy na zewnatrz po miejscach rownie wyraznych, z przerwami do 1 px
  SetLength(Stack, RW * RH);
  Cnt := 0;
  for I := 0 to RW * RH - 1 do
    if Defect[I] <> 0 then
    begin
      Marks[I] := 1;
      Stack[Cnt] := I;
      Cnt := Cnt + 1;
    end;
  while Cnt > 0 do
  begin
    Cnt := Cnt - 1;
    I := Stack[Cnt];
    Y := I div RW;
    X := I - Y * RW;
    for NY := Max(0, Y - 2) to Min(RH - 1, Y + 2) do
      for NX := Max(0, X - 2) to Min(RW - 1, X + 2) do
      begin
        J := NY * RW + NX;
        if Abs(NX - X) + Abs(NY - Y) <= 1 then Avoid[J] := 1;
        if (Marks[J] = 0) and (Resp[J] * 10 >= Med * 6) then
        begin
          Marks[J] := 1;
          Stack[Cnt] := J;
          Cnt := Cnt + 1;
        end;
      end;
  end;
end;

// Faktura dla rysy: wypelnienie kawalkami okolicy bez wolnych zmian koloru.
// False = za malo tla albo pamieci, zostaje samo ziarno.
function ScratchTexture(const DstRows: array of PRGBTripleArray;
  const Roi: TRect; RW, RH: Integer; const Defect, Avoid: TBytes;
  var TR, TG, TB: TArray<Single>): Boolean;
var
  Crop: TBitmap;
  Row: PRGBTripleArray;
  Blur: TArray<Single>;
  X, Y, I: Integer;
begin
  Result := False;
  Crop := TBitmap.Create;
  try
    try
      Crop.PixelFormat := pf24bit;
      Crop.SetSize(RW, RH);
      for Y := 0 to RH - 1 do
        Move(DstRows[Roi.Top + Y][Roi.Left], Crop.ScanLine[Y]^,
          RW * SizeOf(TRGBTriple));
      if FillDefect(Crop, Defect, Avoid) <> orrOk then Exit;
      SetLength(TR, RW * RH);
      SetLength(TG, RW * RH);
      SetLength(TB, RW * RH);
      for Y := 0 to RH - 1 do
      begin
        Row := Crop.ScanLine[Y];
        for X := 0 to RW - 1 do
        begin
          I := Y * RW + X;
          TR[I] := Row[X].rgbtRed;
          TG[I] := Row[X].rgbtGreen;
          TB[I] := Row[X].rgbtBlue;
        end;
      end;
      GaussBlurSingle(TR, RW, RH, cScratchBlur, Blur);
      for I := 0 to RW * RH - 1 do TR[I] := TR[I] - Blur[I];
      GaussBlurSingle(TG, RW, RH, cScratchBlur, Blur);
      for I := 0 to RW * RH - 1 do TG[I] := TG[I] - Blur[I];
      GaussBlurSingle(TB, RW, RH, cScratchBlur, Blur);
      for I := 0 to RW * RH - 1 do TB[I] := TB[I] - Blur[I];
      Result := True;
    except
      on EOutOfMemory do
        Result := False;
    end;
  finally
    Crop.Free;
  end;
end;

procedure HealScratchChunk(const SrcRows, DstRows: array of PRGBTripleArray;
  ImgW, ImgH: Integer; const Pts: TArray<TPoint>;
  I0, I1, Radius, Strength: Integer; UseSingleClick: Boolean;
  ProtMask, AlphaMask: TBitmap);
var
  MinX, MinY, MaxX, MaxY, I, Pad, RW, RH, X, Y, IX, IY, Idx: Integer;
  Roi: TRect;
  BrushMask, YMap, Tmp1, Tmp2, MorphA, MorphB, RespDark, RespLight, Defect: TBytes;
  MaskIdx: TArray<Integer>;
  MaskCnt, Iter, K, NbrCnt, CleanCnt, NX, NY, OffX, OffY: Integer;
  HR, HG, HB: TArray<Single>;
  MeanR, MeanG, MeanB, NewR, NewG, NewB, MaxDelta, Delta: Single;
  CleanSum, CleanSigma, Noise, Amount: Double;
  IsCleanNbr, HasTexture: Boolean;
  Avoid, Resp: TBytes;
  TexR, TexG, TexB: TArray<Single>;
  MaskRow: PByte;
begin
  MinX := Pts[I0].X; MaxX := MinX;
  MinY := Pts[I0].Y; MaxY := MinY;
  for I := I0 + 1 to I1 do
  begin
    if Pts[I].X < MinX then MinX := Pts[I].X;
    if Pts[I].X > MaxX then MaxX := Pts[I].X;
    if Pts[I].Y < MinY then MinY := Pts[I].Y;
    if Pts[I].Y > MaxY then MaxY := Pts[I].Y;
  end;

  Pad := 8;
  if not UseSingleClick then Pad := cScratchPad;
  Roi.Left   := Max(0, MinX - Radius - Pad);
  Roi.Top    := Max(0, MinY - Radius - Pad);
  Roi.Right  := Min(ImgW - 1, MaxX + Radius + Pad);
  Roi.Bottom := Min(ImgH - 1, MaxY + Radius + Pad);
  RW := Roi.Right - Roi.Left + 1;
  RH := Roi.Bottom - Roi.Top + 1;
  if (RW < 5) or (RH < 5) then Exit;

  RasterizeStrokeMask(Pts, I0, I1, Radius, Roi, RW, RH, BrushMask);

  SetLength(YMap, RW * RH);
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    for X := 0 to RW - 1 do
    begin
      IX := Roi.Left + X;
      YMap[Y * RW + X] := ClampByte(Round(
        0.2126 * SrcRows[IY][IX].rgbtRed +
        0.7152 * SrcRows[IY][IX].rgbtGreen +
        0.0722 * SrcRows[IY][IX].rgbtBlue));
    end;
  end;

  SetLength(Defect, RW * RH);
  if UseSingleClick then
  begin
    DetectSingleClick(SrcRows, Roi, RW, RH, Pts[I0].X, Pts[I0].Y,
      Radius, BrushMask, Defect);
  end
  else
  begin
    SetLength(Tmp1, RW * RH);
    SetLength(Tmp2, RW * RH);
    SetLength(MorphA, RW * RH);
    SetLength(MorphB, RW * RH);
    SetLength(RespDark, RW * RH);
    SetLength(RespLight, RW * RH);

    Morph2D(YMap, RW, RH, 3, True, Tmp1, MorphA);
    Morph2D(MorphA, RW, RH, 3, False, Tmp1, MorphB);
    Morph2D(YMap, RW, RH, 3, False, Tmp1, MorphA);
    Morph2D(MorphA, RW, RH, 3, True, Tmp1, Tmp2);

    for Idx := 0 to RW * RH - 1 do
      begin
        RespDark[Idx]  := Byte(Max(0, Integer(MorphB[Idx]) - Integer(YMap[Idx])));
        RespLight[Idx] := Byte(Max(0, Integer(YMap[Idx]) - Integer(Tmp2[Idx])));
      end;

    DetectFromResponse(RespDark, BrushMask, RW, RH, Strength, Defect);
    DetectFromResponse(RespLight, BrushMask, RW, RH, Strength, Defect);

    SetLength(Resp, RW * RH);
    for Idx := 0 to RW * RH - 1 do
      Resp[Idx] := Max(RespDark[Idx], RespLight[Idx]);
    SetLength(Avoid, RW * RH);
    PrepareScratch(Resp, BrushMask, RW, RH, Defect, Avoid);
    for Y := 0 to RH - 1 do
    begin
      if ProtMask <> nil then
      begin
        MaskRow := ProtMask.ScanLine[Roi.Top + Y];
        Inc(MaskRow, Roi.Left);
        for X := 0 to RW - 1 do
        begin
          if MaskRow^ <> 0 then Avoid[Y * RW + X] := 1;
          Inc(MaskRow);
        end;
      end;
      if AlphaMask <> nil then
      begin
        MaskRow := AlphaMask.ScanLine[Roi.Top + Y];
        Inc(MaskRow, Roi.Left);
        for X := 0 to RW - 1 do
        begin
          if MaskRow^ = 0 then Avoid[Y * RW + X] := 1;
          Inc(MaskRow);
        end;
      end;
    end;
  end;

  MaskCnt := 0;
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
      if Defect[Y * RW + X] <> 0 then
        Inc(MaskCnt);
  if MaskCnt = 0 then Exit;

  SetLength(MaskIdx, MaskCnt);
  K := 0;
  for Y := 1 to RH - 2 do
    for X := 1 to RW - 2 do
      if Defect[Y * RW + X] <> 0 then
      begin
        MaskIdx[K] := Y * RW + X;
        Inc(K);
      end;

  SetLength(HR, RW * RH);
  SetLength(HG, RW * RH);
  SetLength(HB, RW * RH);
  MeanR := 0; MeanG := 0; MeanB := 0;
  NbrCnt := 0;
  CleanSum := 0.0;
  CleanCnt := 0;

  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    for X := 0 to RW - 1 do
    begin
      IX := Roi.Left + X;
      Idx := Y * RW + X;
      HR[Idx] := DstRows[IY][IX].rgbtRed;
      HG[Idx] := DstRows[IY][IX].rgbtGreen;
      HB[Idx] := DstRows[IY][IX].rgbtBlue;
      if (BrushMask[Idx] <> 0) and (Defect[Idx] = 0) then
      begin
        MeanR := MeanR + HR[Idx];
        MeanG := MeanG + HG[Idx];
        MeanB := MeanB + HB[Idx];
        Inc(NbrCnt);
        if (X > 0) and (X < RW - 1) and (Y > 0) and (Y < RH - 1) then
        begin
          IsCleanNbr := True;
          for OffY := -1 to 1 do
          begin
            for OffX := -1 to 1 do
              if Defect[(Y + OffY) * RW + (X + OffX)] <> 0 then
              begin
                IsCleanNbr := False;
                Break;
              end;
            if not IsCleanNbr then Break;
          end;
          if IsCleanNbr then
          begin
            CleanSum := CleanSum + Abs(YMap[Idx] -
              0.25 * (YMap[Idx - 1] + YMap[Idx + 1] + YMap[Idx - RW] + YMap[Idx + RW]));
            Inc(CleanCnt);
          end;
        end;
      end;
    end;
  end;

  if NbrCnt > 0 then
  begin
    MeanR := MeanR / NbrCnt;
    MeanG := MeanG / NbrCnt;
    MeanB := MeanB / NbrCnt;
  end;
  if CleanCnt > 10 then
    CleanSigma := Min(12.0, (CleanSum / CleanCnt) * 1.15)
  else
    CleanSigma := 1.5;

  for K := 0 to MaskCnt - 1 do
  begin
    Idx := MaskIdx[K];
    HR[Idx] := MeanR;
    HG[Idx] := MeanG;
    HB[Idx] := MeanB;
  end;

  for Iter := 1 to cSolverMaxIter do
  begin
    MaxDelta := 0.0;
    for K := 0 to MaskCnt - 1 do
    begin
      Idx := MaskIdx[K];
      NewR := 0.25 * (HR[Idx - 1] + HR[Idx + 1] + HR[Idx - RW] + HR[Idx + RW]);
      NewG := 0.25 * (HG[Idx - 1] + HG[Idx + 1] + HG[Idx - RW] + HG[Idx + RW]);
      NewB := 0.25 * (HB[Idx - 1] + HB[Idx + 1] + HB[Idx - RW] + HB[Idx + RW]);

      Delta := cSorOmega * (NewR - HR[Idx]);
      HR[Idx] := HR[Idx] + Delta;
      if Abs(Delta) > MaxDelta then MaxDelta := Abs(Delta);

      Delta := cSorOmega * (NewG - HG[Idx]);
      HG[Idx] := HG[Idx] + Delta;
      if Abs(Delta) > MaxDelta then MaxDelta := Abs(Delta);

      Delta := cSorOmega * (NewB - HB[Idx]);
      HB[Idx] := HB[Idx] + Delta;
      if Abs(Delta) > MaxDelta then MaxDelta := Abs(Delta);
    end;
    if MaxDelta < cSolverStopEps then Break;
  end;

  HasTexture := (not UseSingleClick) and
    ScratchTexture(DstRows, Roi, RW, RH, Defect, Avoid, TexR, TexG, TexB);
  if HasTexture then
  begin
    for K := 0 to MaskCnt - 1 do
    begin
      Idx := MaskIdx[K];
      IY := Roi.Top + Idx div RW;
      IX := Roi.Left + Idx mod RW;
      DstRows[IY][IX].rgbtRed   := ClampByte(Round(HR[Idx] + TexR[Idx]));
      DstRows[IY][IX].rgbtGreen := ClampByte(Round(HG[Idx] + TexG[Idx]));
      DstRows[IY][IX].rgbtBlue  := ClampByte(Round(HB[Idx] + TexB[Idx]));
    end;
    Exit;
  end;

  // Klikniecie plamki: Sila = krycie poprawki; rysy zawsze w calosci
  if UseSingleClick then
    Amount := EnsureRange(Strength, 1, 100) / 100.0
  else
    Amount := 1.0;
  for K := 0 to MaskCnt - 1 do
  begin
    Idx := MaskIdx[K];
    NY := Idx div RW;
    NX := Idx - NY * RW;
    IX := Roi.Left + NX;
    IY := Roi.Top + NY;
    Noise := PixelNoise(IX, IY) * CleanSigma;
    DstRows[IY][IX].rgbtRed   := ClampByte(Round(
      DstRows[IY][IX].rgbtRed   * (1.0 - Amount) + (HR[Idx] + Noise) * Amount));
    DstRows[IY][IX].rgbtGreen := ClampByte(Round(
      DstRows[IY][IX].rgbtGreen * (1.0 - Amount) + (HG[Idx] + Noise) * Amount));
    DstRows[IY][IX].rgbtBlue  := ClampByte(Round(
      DstRows[IY][IX].rgbtBlue  * (1.0 - Amount) + (HB[Idx] + Noise) * Amount));
  end;
end;

// --- CZESC 2: PLAMY I PRYSZCZE (separacja czestotliwosci + harmoniczne base) ---

procedure HealSpotFreqSep(const SrcRows, DstRows: array of PRGBTripleArray;
  ImgW, ImgH: Integer; const Pts: TArray<TPoint>; Radius, Strength: Integer);
var
  MinX, MinY, MaxX, MaxY, I, RingW, Pad, RW, RH, X, Y, IX, IY, Idx, Ch: Integer;
  Roi: TRect;
  Sg, Amount, ZVal, CoreZ, U, V, WVal, CVal, GrainVal: Double;
  BrushMask, OuterMask, RingMask, TmpB, SMask, CoreMask, CoreTmp: TBytes;
  ImgCh, LowCh, Lo2Ch, BaseCh, HiCh: array[0..2] of TArray<Single>;
  DiffBuf, WMap, CoreWMap, GrainBuf, GrainBlur, BrushFade: TArray<Single>;
  Sd, Ms, Hs: array[0..2] of Double;
  // Solver harmoniczny na zmniejszonej siatce (max 96) z ramka Neumanna
  GW, GH, Stride, GX, GY, Iter, BndCnt, G00, G10, G01, G11: Integer;
  GridMask: TBytes;
  GridVal: array[0..2] of TArray<Single>;
  ScaleX, ScaleY: Double;
  MeanG: array[0..2] of Single;
  NewV, MaxDelta, Delta, BaseV, HiV, OutV: Single;
  DilS, DilCore: Integer;
begin
  MinX := Pts[0].X; MaxX := MinX;
  MinY := Pts[0].Y; MaxY := MinY;
  for I := 1 to High(Pts) do
  begin
    if Pts[I].X < MinX then MinX := Pts[I].X;
    if Pts[I].X > MaxX then MaxX := Pts[I].X;
    if Pts[I].Y < MinY then MinY := Pts[I].Y;
    if Pts[I].Y > MaxY then MaxY := Pts[I].Y;
  end;

  Sg := EnsureRange(Radius / 15.0, 2.0, 6.0);
  RingW := Max(4, Round(Radius * 0.25));
  Pad := Max(RingW + 4, Round(Sg * 5.0));

  Roi.Left   := Max(0, MinX - Radius - Pad);
  Roi.Top    := Max(0, MinY - Radius - Pad);
  Roi.Right  := Min(ImgW - 1, MaxX + Radius + Pad);
  Roi.Bottom := Min(ImgH - 1, MaxY + Radius + Pad);
  RW := Roi.Right - Roi.Left + 1;
  RH := Roi.Bottom - Roi.Top + 1;
  if (RW < 5) or (RH < 5) then Exit;

  // 1. Maska zamalowanego obszaru B oraz obwodki (pas R .. R + RingW)
  RasterizeStrokeMask(Pts, 0, High(Pts), Radius, Roi, RW, RH, BrushMask);
  RasterizeStrokeMask(Pts, 0, High(Pts), Radius + RingW, Roi, RW, RH, OuterMask);
  SetLength(RingMask, RW * RH);
  for Idx := 0 to RW * RH - 1 do
    if (OuterMask[Idx] <> 0) and (BrushMask[Idx] = 0) then
      RingMask[Idx] := 1
    else
      RingMask[Idx] := 0;

  // 2. Separacja czestotliwosci: low (sigma = Sg), hi = img - low, lo2 (sigma = 4*Sg)
  for Ch := 0 to 2 do
    SetLength(ImgCh[Ch], RW * RH);
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    for X := 0 to RW - 1 do
    begin
      IX := Roi.Left + X;
      Idx := Y * RW + X;
      ImgCh[0][Idx] := SrcRows[IY][IX].rgbtRed;
      ImgCh[1][Idx] := SrcRows[IY][IX].rgbtGreen;
      ImgCh[2][Idx] := SrcRows[IY][IX].rgbtBlue;
    end;
  end;

  SetLength(DiffBuf, RW * RH);
  for Ch := 0 to 2 do
  begin
    GaussBlurSingle(ImgCh[Ch], RW, RH, Sg, LowCh[Ch]);
    GaussBlurSingle(ImgCh[Ch], RW, RH, Sg * 4.0, Lo2Ch[Ch]);
    SetLength(HiCh[Ch], RW * RH);
    for Idx := 0 to RW * RH - 1 do
    begin
      HiCh[Ch][Idx] := ImgCh[Ch][Idx] - LowCh[Ch][Idx];
      DiffBuf[Idx] := LowCh[Ch][Idx] - Lo2Ch[Ch][Idx];
    end;
    Ms[Ch] := Max(1.0, 1.4826 * NonNegMedianSingle(DiffBuf, RingMask, RW * RH));
    Sd[Ch] := Max(1.5, Ms[Ch]);
    Hs[Ch] := Max(1.0, 1.4826 * NonNegMedianSingle(HiCh[Ch], RingMask, RW * RH));
  end;

  // 3. Harmoniczne wypelnienie base na zmniejszonej siatce (max 96) z ramka Neumanna
  if Max(RW, RH) <= cSpotGridMax then
  begin
    GW := RW;
    GH := RH;
  end
  else if RW >= RH then
  begin
    GW := cSpotGridMax;
    GH := Max(3, Round(RH * cSpotGridMax / RW));
  end
  else
  begin
    GH := cSpotGridMax;
    GW := Max(3, Round(RW * cSpotGridMax / RH));
  end;

  Stride := GW + 2;
  SetLength(GridMask, Stride * (GH + 2));
  for Ch := 0 to 2 do
  begin
    SetLength(GridVal[Ch], Stride * (GH + 2));
    MeanG[Ch] := 0.0;
  end;

  ScaleX := (RW - 1) / Max(1, GW - 1);
  ScaleY := (RH - 1) / Max(1, GH - 1);
  BndCnt := 0;
  for GY := 1 to GH do
  begin
    Y := EnsureRange(Round((GY - 1) * ScaleY), 0, RH - 1);
    for GX := 1 to GW do
    begin
      X := EnsureRange(Round((GX - 1) * ScaleX), 0, RW - 1);
      Idx := GY * Stride + GX;
      if BrushMask[Y * RW + X] <> 0 then
        GridMask[Idx] := 1
      else
      begin
        GridMask[Idx] := 0;
        for Ch := 0 to 2 do
        begin
          GridVal[Ch][Idx] := LowCh[Ch][Y * RW + X];
          MeanG[Ch] := MeanG[Ch] + GridVal[Ch][Idx];
        end;
        Inc(BndCnt);
      end;
    end;
  end;

  if BndCnt = 0 then Exit;
  for Ch := 0 to 2 do MeanG[Ch] := MeanG[Ch] / BndCnt;

  for GY := 1 to GH do
    for GX := 1 to GW do
    begin
      Idx := GY * Stride + GX;
      if GridMask[Idx] = 1 then
        for Ch := 0 to 2 do GridVal[Ch][Idx] := MeanG[Ch];
    end;

  for Iter := 1 to cSpotSolverIter do
  begin
    for Ch := 0 to 2 do
    begin
      for GX := 1 to GW do
      begin
        GridVal[Ch][GX] := GridVal[Ch][Stride + GX];
        GridVal[Ch][(GH + 1) * Stride + GX] := GridVal[Ch][GH * Stride + GX];
      end;
      for GY := 1 to GH do
      begin
        GridVal[Ch][GY * Stride] := GridVal[Ch][GY * Stride + 1];
        GridVal[Ch][GY * Stride + GW + 1] := GridVal[Ch][GY * Stride + GW];
      end;
    end;

    MaxDelta := 0.0;
    for GY := 1 to GH do
      for GX := 1 to GW do
      begin
        Idx := GY * Stride + GX;
        if GridMask[Idx] = 0 then Continue;
        for Ch := 0 to 2 do
        begin
          NewV := 0.25 * (GridVal[Ch][Idx - 1] + GridVal[Ch][Idx + 1] +
                          GridVal[Ch][Idx - Stride] + GridVal[Ch][Idx + Stride]);
          Delta := cSorOmega * (NewV - GridVal[Ch][Idx]);
          GridVal[Ch][Idx] := GridVal[Ch][Idx] + Delta;
          if Abs(Delta) > MaxDelta then MaxDelta := Abs(Delta);
        end;
      end;
    if MaxDelta < cSpotSolverEps then Break;
  end;

  // Interpolacja dwuliniowa base z siatki do pelnego ROI
  for Ch := 0 to 2 do
    SetLength(BaseCh[Ch], RW * RH);
  for Y := 0 to RH - 1 do
  begin
    V := (Y / Max(1, RH - 1)) * (GH - 1);
    GY := EnsureRange(Trunc(V), 0, GH - 2);
    V := V - GY;
    for X := 0 to RW - 1 do
    begin
      Idx := Y * RW + X;
      if BrushMask[Idx] = 0 then
      begin
        for Ch := 0 to 2 do BaseCh[Ch][Idx] := LowCh[Ch][Idx];
        Continue;
      end;
      U := (X / Max(1, RW - 1)) * (GW - 1);
      GX := EnsureRange(Trunc(U), 0, GW - 2);
      U := U - GX;
      G00 := (GY + 1) * Stride + (GX + 1);
      G10 := G00 + 1;
      G01 := G00 + Stride;
      G11 := G01 + 1;
      for Ch := 0 to 2 do
        BaseCh[Ch][Idx] :=
          (1 - V) * ((1 - U) * GridVal[Ch][G00] + U * GridVal[Ch][G10]) +
          V       * ((1 - U) * GridVal[Ch][G01] + U * GridVal[Ch][G11]);
    end;
  end;

  // 4. Wykrycie maski plamy s oraz rdzenia skazy (zolty czubek / strupek)
  SetLength(SMask, RW * RH);
  SetLength(CoreMask, RW * RH);
  for Idx := 0 to RW * RH - 1 do
  begin
    if BrushMask[Idx] = 0 then Continue;
    ZVal := Sqrt((
      Sqr((LowCh[0][Idx] - BaseCh[0][Idx]) / Sd[0]) +
      Sqr((LowCh[1][Idx] - BaseCh[1][Idx]) / Sd[1]) +
      Sqr((LowCh[2][Idx] - BaseCh[2][Idx]) / Sd[2])) / 3.0);
    if ZVal >= cSpotThresh then
    begin
      SMask[Idx] := 255;
      CoreZ := Sqrt((
        Sqr((LowCh[0][Idx] - Lo2Ch[0][Idx]) / Ms[0]) +
        Sqr((LowCh[1][Idx] - Lo2Ch[1][Idx]) / Ms[1]) +
        Sqr((LowCh[2][Idx] - Lo2Ch[2][Idx]) / Ms[2])) / 3.0);
      if CoreZ >= 4.0 then
        CoreMask[Idx] := 255;
    end;
  end;

  // Poszerzenie s o 2*Sg, rozmycie (1.5*Sg) i wygaszenie przy brzegu B
  SetLength(TmpB, RW * RH);
  DilS := Max(1, Round(2.0 * Sg));
  Morph2D(SMask, RW, RH, DilS, True, TmpB, SMask);
  SetLength(DiffBuf, RW * RH);
  for Idx := 0 to RW * RH - 1 do
    DiffBuf[Idx] := SMask[Idx] / 255.0;
  GaussBlurSingle(DiffBuf, RW, RH, 1.5 * Sg, WMap);

  // Miekki brzeg B do wygaszania w przy granicy zamalowanego obszaru
  for Idx := 0 to RW * RH - 1 do
    DiffBuf[Idx] := BrushMask[Idx];
  GaussBlurSingle(DiffBuf, RW, RH, Max(1.5, Sg), BrushFade);
  for Idx := 0 to RW * RH - 1 do
    if BrushMask[Idx] = 0 then
      WMap[Idx] := 0.0
    else
      WMap[Idx] := EnsureRange(WMap[Idx] * BrushFade[Idx], 0.0, 1.0);

  // Rdzen: otwarcie 1 px, poszerzenie o 1.5*Sg, miekki brzeg
  SetLength(CoreTmp, RW * RH);
  Morph2D(CoreMask, RW, RH, 1, False, TmpB, CoreTmp);
  Morph2D(CoreTmp, RW, RH, 1, True, TmpB, CoreMask);
  DilCore := Max(1, Round(1.5 * Sg));
  Morph2D(CoreMask, RW, RH, DilCore, True, TmpB, CoreMask);
  for Idx := 0 to RW * RH - 1 do
    DiffBuf[Idx] := CoreMask[Idx] / 255.0;
  GaussBlurSingle(DiffBuf, RW, RH, Sg, CoreWMap);

  // Lekko rozmyte ziarno dla rdzenia skazy
  SetLength(GrainBuf, RW * RH);
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    for X := 0 to RW - 1 do
      GrainBuf[Y * RW + X] := PixelNoise(Roi.Left + X, IY);
  end;
  GaussBlurSingle(GrainBuf, RW, RH, 0.8, GrainBlur);

  // 5. Zlozenie wyniku: obraz * (1 - w) + (base + hc) * w; Sila = krycie
  Amount := EnsureRange(Strength, 1, 100) / 100.0;
  for Y := 0 to RH - 1 do
  begin
    IY := Roi.Top + Y;
    for X := 0 to RW - 1 do
    begin
      Idx := Y * RW + X;
      if WMap[Idx] <= 0.002 then Continue;
      WVal := WMap[Idx] * Amount;
      IX := Roi.Left + X;
      CVal := EnsureRange(CoreWMap[Idx], 0.0, 1.0);
      GrainVal := GrainBlur[Idx] * 0.8;

      for Ch := 0 to 2 do
      begin
        BaseV := BaseCh[Ch][Idx];
        HiV := EnsureRange(HiCh[Ch][Idx], -3.0 * Hs[Ch], 3.0 * Hs[Ch]);
        if CVal > 0.001 then
          HiV := HiV * (1.0 - CVal) + (GrainVal * Hs[Ch]) * CVal;
        OutV := ImgCh[Ch][Idx] * (1.0 - WVal) + (BaseV + HiV) * WVal;
        case Ch of
          0: DstRows[IY][IX].rgbtRed   := ClampByte(Round(OutV));
          1: DstRows[IY][IX].rgbtGreen := ClampByte(Round(OutV));
          2: DstRows[IY][IX].rgbtBlue  := ClampByte(Round(OutV));
        end;
      end;
    end;
  end;
end;

procedure HealBrushStroke(SrcBmp, DstBmp: TBitmap; const Pts: TArray<TPoint>;
  Radius, Strength: Integer; SpotMode: Boolean = True;
  ProtMask: TBitmap = nil; AlphaMask: TBitmap = nil);
var
  W, H, Y, I, SegStart, SegEnd: Integer;
  SrcRows, DstRows: array of PRGBTripleArray;
  SimplePts: TArray<TPoint>;
  MinX, MinY, MaxX, MaxY, EstW, EstH: Integer;
  SingleClick: Boolean;
begin
  if (SrcBmp = nil) or (DstBmp = nil) or (Length(Pts) = 0) or
     (Radius < 1) or (Strength <= 0) then Exit;
  if SrcBmp.PixelFormat <> pf24bit then SrcBmp.PixelFormat := pf24bit;
  if DstBmp.PixelFormat <> pf24bit then DstBmp.PixelFormat := pf24bit;
  W := DstBmp.Width;
  H := DstBmp.Height;
  if (W < 5) or (H < 5) or (SrcBmp.Width <> W) or (SrcBmp.Height <> H) then Exit;

  SingleClick := IsSingleClickStroke(Pts, Radius);
  if SingleClick then
  begin
    SetLength(SimplePts, 1);
    SimplePts[0] := Pts[0];
  end
  else
    SimplePts := SimplifyPoints(Pts, Max(2.0, Radius * 0.4));

  SetLength(SrcRows, H);
  SetLength(DstRows, H);
  for Y := 0 to H - 1 do
  begin
    SrcRows[Y] := SrcBmp.ScanLine[Y];
    DstRows[Y] := DstBmp.ScanLine[Y];
  end;

  if SpotMode then
  begin
    if SingleClick and (Radius <= 25) then
      HealScratchChunk(SrcRows, DstRows, W, H, SimplePts, 0, 0, Radius, Strength, True, nil, nil)
    else
      HealSpotFreqSep(SrcRows, DstRows, W, H, SimplePts, Radius, Strength);
    Exit;
  end;

  if (ProtMask <> nil) and ((ProtMask.Width <> W) or (ProtMask.Height <> H)) then
    ProtMask := nil;
  if (AlphaMask <> nil) and ((AlphaMask.Width <> W) or (AlphaMask.Height <> H)) then
    AlphaMask := nil;

  // Tryb "Rysy i pekniecia" (zawsze co najmniej jeden odcinek na fragment)
  SegStart := 0;
  while SegStart <= High(SimplePts) do
  begin
    SegEnd := SegStart;
    MinX := SimplePts[SegStart].X; MaxX := MinX;
    MinY := SimplePts[SegStart].Y; MaxY := MinY;
    for I := SegStart + 1 to High(SimplePts) do
    begin
      if SimplePts[I].X < MinX then MinX := SimplePts[I].X;
      if SimplePts[I].X > MaxX then MaxX := SimplePts[I].X;
      if SimplePts[I].Y < MinY then MinY := SimplePts[I].Y;
      if SimplePts[I].Y > MaxY then MaxY := SimplePts[I].Y;
      EstW := (MaxX - MinX) + 2 * (Radius + 10);
      EstH := (MaxY - MinY) + 2 * (Radius + 10);
      if (I > SegStart + 1) and (Int64(EstW) * Int64(EstH) > cMaxChunkArea) then Break;
      SegEnd := I;
    end;

    HealScratchChunk(SrcRows, DstRows, W, H, SimplePts, SegStart, SegEnd,
      Radius, Strength, False, ProtMask, AlphaMask);
    if SegEnd >= High(SimplePts) then Break;
    SegStart := SegEnd;
  end;
end;

end.
