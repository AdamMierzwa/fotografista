unit uObjectRemoval;

// Usuwanie obiektow (BR-24): zamalowane miejsce wypelniane tlem z okolicy.
// Projekt i parametry: Neon (tools/tmp/neon_obiekty_2_odpowiedz.md), sprawdzone
// najpierw w Pythonie na zdjeciach. Kolejnosc krokow:
//   1. maska poszerzona dyskiem, wycinek obrazu wokol niej
//   2. piramida; na szczycie wypelnianie od brzegu do srodka
//   3. na kazdym poziomie PatchMatch (latki 7 x 7) z kara za odleglosc zrodla
//   4. rownanie Poissona na calej dziurze - bez szwow i obwodek
// Modul nie zna okien. Obraz zmienia sie dopiero po calym obliczeniu, wiec
// przerwanie albo wyjatek zostawia go bez zmian. Wynik nie zalezy od liczby
// watkow: propagacja czyta ze starych tablic, liczby losowe z numeru piksela,
// sumy w fragmentach o stalej wielkosci.

interface

uses
  System.SysUtils, System.Types, System.Math, System.Threading, Vcl.Graphics;

type
  TObjectRemovalResult = (orrOk, orrCancelled, orrTooLittleBg,
    orrNothingPainted, orrTooLarge);

  // True = przerwac; wolane tylko w watku glownym
  TObjectRemovalCancel = function: Boolean of object;

// AHole: maska (0 = nie ruszac) wielkosci HoleRect, wiersz po wierszu.
// ProtMask (<> 0) i AlphaMask (= 0): miejsca niezmieniane i nie do kopiowania;
// moga byc nil.
function RemoveObject(Bmp: TBitmap; const AHole: TBytes; const HoleRect: TRect;
  ProtMask, AlphaMask: TBitmap; const ACancel: TObjectRemovalCancel): TObjectRemovalResult;

// Dla rys (uHealBrush): waska maska wielkosci calego obrazu, bez poszerzania.
// AAvoid (<> 0): miejsca, z ktorych nie wolno kopiowac.
function FillDefect(Bmp: TBitmap; const AHole, AAvoid: TBytes): TObjectRemovalResult;

implementation

// Wylaczone kontrole zakresow i przepelnien: petle po milionach latek,
// a Hash32 mnozy modulo 2^32.
{$R-}{$Q-}

const
  cPR = 3;                     // latka 7 x 7
  cPatchArea = 49;
  cPMIter = 4;
  cLam = 60.0;                 // kara za odleglosc zrodla
  cSharp = 0.15;               // ostrosc glosowania
  cEdgeProg = 60;              // zgodnosc brzegu: |dR| + |dG| + |dB|
  // Dwie kopie obok siebie w dziurze: gdy kazda przewiduje w miejscu drugiej
  // zupelnie inny kolor (suma roznic R, G, B), jest tam prawdziwa krawedz.
  // Wyrownanie kolorow rozmazywalo ja w jasna plame (metka na ciemnym tle).
  cSeamProg = 120;
  cSeed = 1;
  // Szczyt piramidy przeszukiwany jest w calosci. Dopiero przy bardzo dlugich
  // obiektach (kabel przez cale zdjecie) co ktores zrodlo: sztywny limit 3000
  // zrodel psul zwykle zdjecia (drugi autobus na ulicy).
  cTopMaxPairs = 150000000;
  cMaxWorkPixels32 = 7500000;  // najwiekszy wycinek w wersji 32-bitowej
  cReg = 1e-4;
  cDX: array[0..3] of Integer = (-1, 1, 0, 0);
  cDY: array[0..3] of Integer = (0, 0, -1, 1);

type
  TBgr = packed record
    B, G, R: Byte;
  end;
  PBgrRow = ^TBgrRow;
  TBgrRow = array[0..MaxInt div 3 - 1] of TBgr;
  PMaskRow = ^TMaskRow;
  TMaskRow = array[0..MaxInt div 2] of Byte;

  // cechy piksela x 2: kolor 0..510, polowa roznicy jasnosci sasiadow
  TFeat = packed record
    R, G, B, Gx, Gy: SmallInt;
  end;
  PFeat = ^TFeat;

  TLevel = record
    W, H: Integer;
    RGB: TBytes;               // R, G, B
    Hole, Forbid: TBytes;      // 0/1
  end;

  TRangeProc = procedure(ALo, AHi: Integer) of object;

  TObjectRemover = class
  private
    FCancel: TObjectRemovalCancel;
    FDefect: Boolean;          // maska rysy: bez poszerzania, bliskie zrodla
    FAvoid: TBytes;            // zakaz kopiowania, wielkosci HoleRect
    FPyr: array of TLevel;
    FLv, FW, FH: Integer;      // biezacy poziom
    FMaxDim: Single;
    FRGB: TBytes;              // to samo co FPyr[FLv].RGB
    FHole, FForbid: TBytes;
    FValid: TBytes;            // srodki latek, ktore wolno kopiowac
    FID: TArray<Integer>;      // numer latki albo -1
    FN, FM, FVCount: Integer;  // latki, piksele dziury, wazne zrodla
    FPx, FPy, FHx, FHy: TArray<SmallInt>;
    FSx, FSy, FNextSx, FNextSy: TArray<SmallInt>;
    FCost, FNextCost: TArray<Single>;
    FPrevSx, FPrevSy: TArray<SmallInt>;
    FPrevW, FPrevH: Integer;
    FNearX, FNearY: TArray<SmallInt>;
    FFeat: TArray<TFeat>;
    FFeatX0, FFeatX1: Integer; // kolumny przeliczane przez FeatRows
    FFeatY0: Integer;
    FUniform: Boolean;         // glosowanie z rownymi wagami
    FSig: Double;
    FKey: Cardinal;            // ziarno: poziom, iteracje
    FRad: Integer;
    // szczyt piramidy
    FCandX, FCandY: TArray<SmallInt>;
    FKnown: TBytes;
    FLayer, FBest: TArray<Integer>;
    // rownanie Poissona
    FBx, FBy: TArray<SmallInt>;
    FHI, FUp, FDn: TArray<Integer>;
    FLink, FDeg: TBytes;
    FX, FR, FP, FAp: TArray<Double>;
    FDotA, FDotB, FDotPart: TArray<Double>;
    FAlpha, FBeta: Double;
    FChan: Integer;
    function IsCancelled: Boolean;
    function IsAvoided(X, Y, W, H: Integer): Boolean;
    procedure ParFor(ACount, AChunk: Integer; const ABody: TRangeProc);
    procedure BuildPyramid;
    procedure SelectLevel(ALv: Integer);
    function PrepareLevel: Boolean;
    procedure BuildNearest;
    procedure ComputeFeatures(AWhole: Boolean);
    function PatchCost(APx, APy, ASx, ASy: Integer; ALimit: Single): Single;
    function RandOffset(AIdx, AStep: Cardinal): Integer;
    function BestSource(ACx, ACy: Integer): Integer;
    function InitTop: Boolean;
    procedure Vote(AUniform: Boolean);
    function RunLevel(AEmCount: Integer): Boolean;
    procedure KeepNNF;
    function DetDot(const A, B: TArray<Double>): Double;
    function SeamFits(A, B: Integer): Boolean;
    function SolvePoisson: Boolean;
    // czesci rownolegle
    procedure FeatRows(ALo, AHi: Integer);
    procedure CostRange(ALo, AHi: Integer);
    procedure PropagateRange(ALo, AHi: Integer);
    procedure SearchRange(ALo, AHi: Integer);
    procedure VoteRange(ALo, AHi: Integer);
    procedure LayerRange(ALo, AHi: Integer);
    procedure InitNNFRange(ALo, AHi: Integer);
    procedure UpsampleRange(ALo, AHi: Integer);
    procedure PickBestRange(ALo, AHi: Integer);
    procedure LinkRange(ALo, AHi: Integer);
    procedure RhsRange(ALo, AHi: Integer);
    procedure ApplyRange(ALo, AHi: Integer);
    procedure ResidualRange(ALo, AHi: Integer);
    procedure StepXRRange(ALo, AHi: Integer);
    procedure StepPRange(ALo, AHi: Integer);
    procedure DotRange(ALo, AHi: Integer);
  public
    function Execute(Bmp: TBitmap; const AHole: TBytes; const HoleRect: TRect;
      ProtMask, AlphaMask: TBitmap): TObjectRemovalResult;
  end;

function Hash32(A, B, C: Cardinal): Cardinal;
begin
  Result := A xor (B * $9E3779B9) xor (C * $85EBCA6B) xor $5BD1E995;
  Result := (Result xor (Result shr 16)) * $85EBCA6B;
  Result := (Result xor (Result shr 13)) * $C2B2AE35;
  Result := Result xor (Result shr 16);
end;

// Dysk stawiany tylko na pikselach brzegowych maski: wynik ten sam, a duza
// dziura nie kosztuje 600 zapisow na piksel.
procedure DilateDisk(const ASrc: TBytes; W, H, Radius: Integer; out ADst: TBytes);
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
      if ((X = 0) or (ASrc[I - 1] <> 0)) and ((X = W - 1) or (ASrc[I + 1] <> 0)) and
         ((Y = 0) or (ASrc[I - W] <> 0)) and ((Y = H - 1) or (ASrc[I + W] <> 0)) then
        Continue;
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

procedure DilateSquare(const ASrc: TBytes; W, H, Radius: Integer; out ADst: TBytes);
var
  Tmp, Res: TBytes;
  X, Y, K, Sum: Integer;
begin
  SetLength(Tmp, W * H);
  SetLength(Res, W * H);
  for Y := 0 to H - 1 do
  begin
    Sum := 0;
    for K := 0 to Min(Radius, W - 1) do
      Inc(Sum, ASrc[Y * W + K]);
    for X := 0 to W - 1 do
    begin
      Tmp[Y * W + X] := Ord(Sum > 0);
      if X - Radius >= 0 then Dec(Sum, ASrc[Y * W + X - Radius]);
      if X + Radius + 1 < W then Inc(Sum, ASrc[Y * W + X + Radius + 1]);
    end;
  end;
  for X := 0 to W - 1 do
  begin
    Sum := 0;
    for K := 0 to Min(Radius, H - 1) do
      Inc(Sum, Tmp[K * W + X]);
    for Y := 0 to H - 1 do
    begin
      Res[Y * W + X] := Ord(Sum > 0);
      if Y - Radius >= 0 then Dec(Sum, Tmp[(Y - Radius) * W + X]);
      if Y + Radius + 1 < H then Inc(Sum, Tmp[(Y + Radius + 1) * W + X]);
    end;
  end;
  ADst := Res;
end;

// krotszy bok prostokata wokol dziury
function MinHoleDim(const L: TLevel): Integer;
var
  X, Y, X0, X1, Y0, Y1: Integer;
begin
  X0 := L.W; X1 := -1; Y0 := L.H; Y1 := -1;
  for Y := 0 to L.H - 1 do
    for X := 0 to L.W - 1 do
      if L.Hole[Y * L.W + X] <> 0 then
      begin
        if X < X0 then X0 := X;
        if X > X1 then X1 := X;
        if Y < Y0 then Y0 := Y;
        if Y > Y1 then Y1 := Y;
      end;
  if X1 < X0 then
    Result := 0
  else
    Result := Min(X1 - X0 + 1, Y1 - Y0 + 1);
end;

{ TObjectRemover }

function TObjectRemover.IsCancelled: Boolean;
begin
  Result := Assigned(FCancel) and FCancel();
end;

function TObjectRemover.IsAvoided(X, Y, W, H: Integer): Boolean;
begin
  Result := (Length(FAvoid) = W * H) and (X >= 0) and (Y >= 0) and
    (X < W) and (Y < H);
  if Result then Result := FAvoid[Y * W + X] <> 0;
end;

// Praca w fragmentach o stalej wielkosci, niezaleznej od liczby watkow.
procedure TObjectRemover.ParFor(ACount, AChunk: Integer; const ABody: TRangeProc);
var
  Body: TRangeProc;
  Total, Chunk, Chunks: Integer;
begin
  if ACount <= 0 then Exit;
  Body := ABody;
  Total := ACount;
  Chunk := AChunk;
  Chunks := (Total + Chunk - 1) div Chunk;
  if Chunks = 1 then
    Body(0, Total - 1)
  else
    TParallel.For(0, Chunks - 1,
      procedure(C: Integer)
      begin
        Body(C * Chunk, Min(Total, (C + 1) * Chunk) - 1);
      end);
end;

procedure TObjectRemover.BuildPyramid;
var
  Src, Dst: TLevel;
  X, Y, Sx, Sy, I, WSum, RSum, GSum, BSum: Integer;
  AnyHole, AnyForb: Byte;
begin
  while (Length(FPyr) < 6) and (MinHoleDim(FPyr[High(FPyr)]) > 16) do
  begin
    Src := FPyr[High(FPyr)];
    Dst.W := (Src.W + 1) div 2;
    Dst.H := (Src.H + 1) div 2;
    Dst.RGB := nil;
    Dst.Hole := nil;
    Dst.Forbid := nil;
    SetLength(Dst.RGB, Dst.W * Dst.H * 3);
    SetLength(Dst.Hole, Dst.W * Dst.H);
    SetLength(Dst.Forbid, Dst.W * Dst.H);
    for Y := 0 to Dst.H - 1 do
      for X := 0 to Dst.W - 1 do
      begin
        WSum := 0; RSum := 0; GSum := 0; BSum := 0;
        AnyHole := 0; AnyForb := 0;
        for Sy := 0 to 1 do
          for Sx := 0 to 1 do
          begin
            I := Min(Y * 2 + Sy, Src.H - 1) * Src.W + Min(X * 2 + Sx, Src.W - 1);
            AnyForb := AnyForb or Src.Forbid[I];
            if Src.Hole[I] <> 0 then
              AnyHole := 1
            else
            begin
              Inc(WSum);
              Inc(RSum, Src.RGB[I * 3]);
              Inc(GSum, Src.RGB[I * 3 + 1]);
              Inc(BSum, Src.RGB[I * 3 + 2]);
            end;
          end;
        I := Y * Dst.W + X;
        Dst.Hole[I] := AnyHole;
        Dst.Forbid[I] := AnyForb;
        if WSum > 0 then
        begin
          Dst.RGB[I * 3] := (RSum + WSum div 2) div WSum;
          Dst.RGB[I * 3 + 1] := (GSum + WSum div 2) div WSum;
          Dst.RGB[I * 3 + 2] := (BSum + WSum div 2) div WSum;
        end;
      end;
    SetLength(FPyr, Length(FPyr) + 1);
    FPyr[High(FPyr)] := Dst;
  end;
end;

procedure TObjectRemover.SelectLevel(ALv: Integer);
begin
  FLv := ALv;
  FW := FPyr[ALv].W;
  FH := FPyr[ALv].H;
  FMaxDim := Max(FW, FH);
  FRGB := FPyr[ALv].RGB;
  FHole := FPyr[ALv].Hole;
  FForbid := FPyr[ALv].Forbid;
end;

// Listy latek i pikseli dziury; False = na tym poziomie nie ma skad kopiowac.
function TObjectRemover.PrepareLevel: Boolean;
var
  Dil: TBytes;
  X, Y, I: Integer;
begin
  Result := False;
  FFeat := nil;   // zwolnione przed tablicami tego poziomu
  FID := nil;
  DilateSquare(FForbid, FW, FH, cPR, Dil);
  FValid := nil;
  SetLength(FValid, FW * FH);
  FVCount := 0;
  for Y := cPR to FH - 1 - cPR do
    for X := cPR to FW - 1 - cPR do
      if Dil[Y * FW + X] = 0 then
      begin
        FValid[Y * FW + X] := 1;
        Inc(FVCount);
      end;
  if FVCount = 0 then Exit;

  // latki licza sie takze tuz za brzegiem dziury
  DilateSquare(FHole, FW, FH, cPR, Dil);
  SetLength(FID, FW * FH);
  FN := 0;
  FM := 0;
  for I := 0 to FW * FH - 1 do
  begin
    FID[I] := -1;
    if Dil[I] <> 0 then
    begin
      FID[I] := FN;
      Inc(FN);
    end;
    if FHole[I] <> 0 then Inc(FM);
  end;
  if FM = 0 then Exit;
  SetLength(FPx, FN); SetLength(FPy, FN);
  SetLength(FHx, FM); SetLength(FHy, FM);
  FM := 0;
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      I := Y * FW + X;
      if FID[I] >= 0 then
      begin
        FPx[FID[I]] := X;
        FPy[FID[I]] := Y;
      end;
      if FHole[I] <> 0 then
      begin
        FHx[FM] := X;
        FHy[FM] := Y;
        Inc(FM);
      end;
    end;
  SetLength(FSx, FN); SetLength(FSy, FN);
  SetLength(FNextSx, FN); SetLength(FNextSy, FN);
  SetLength(FCost, FN); SetLength(FNextCost, FN);
  Result := True;
end;

// Najblizsze wazne zrodlo dla kazdego piksela (dwa przebiegi).
procedure TObjectRemover.BuildNearest;
var
  Dist: TArray<Integer>;
  X, Y, I: Integer;

  procedure Relax(ACx, ACy, AIdx, AOx, AOy: Integer);
  var
    O, Nd: Integer;
  begin
    if (AOx < 0) or (AOx >= FW) or (AOy < 0) or (AOy >= FH) then Exit;
    O := AOy * FW + AOx;
    if FNearX[O] < 0 then Exit;
    Nd := Sqr(ACx - FNearX[O]) + Sqr(ACy - FNearY[O]);
    if Nd < Dist[AIdx] then
    begin
      Dist[AIdx] := Nd;
      FNearX[AIdx] := FNearX[O];
      FNearY[AIdx] := FNearY[O];
    end;
  end;

begin
  SetLength(FNearX, FW * FH);
  SetLength(FNearY, FW * FH);
  SetLength(Dist, FW * FH);
  for Y := 0 to FH - 1 do
    for X := 0 to FW - 1 do
    begin
      I := Y * FW + X;
      if FValid[I] <> 0 then
      begin
        FNearX[I] := X;
        FNearY[I] := Y;
        Dist[I] := 0;
      end
      else
      begin
        FNearX[I] := -1;
        FNearY[I] := -1;
        Dist[I] := MaxInt;
      end;
    end;
  for Y := 0 to FH - 1 do
  begin
    for X := 0 to FW - 1 do
    begin
      I := Y * FW + X;
      if Dist[I] = 0 then Continue;
      Relax(X, Y, I, X - 1, Y);
      Relax(X, Y, I, X, Y - 1);
      Relax(X, Y, I, X - 1, Y - 1);
      Relax(X, Y, I, X + 1, Y - 1);
    end;
    // takze w lewo: bez tego poczatek wiersza zostawal bez zrodla
    for X := FW - 2 downto 0 do
      if Dist[Y * FW + X] <> 0 then
        Relax(X, Y, Y * FW + X, X + 1, Y);
  end;
  for Y := FH - 1 downto 0 do
  begin
    for X := FW - 1 downto 0 do
    begin
      I := Y * FW + X;
      if Dist[I] = 0 then Continue;
      Relax(X, Y, I, X + 1, Y);
      Relax(X, Y, I, X, Y + 1);
      Relax(X, Y, I, X + 1, Y + 1);
      Relax(X, Y, I, X - 1, Y + 1);
    end;
    for X := 1 to FW - 1 do
      if Dist[Y * FW + X] <> 0 then
        Relax(X, Y, Y * FW + X, X - 1, Y);
  end;
end;

procedure TObjectRemover.FeatRows(ALo, AHi: Integer);
var
  X, Y, I: Integer;

  function Lum(AX, AY: Integer): Integer;
  var
    K: Integer;
  begin
    K := (EnsureRange(AY, 0, FH - 1) * FW + EnsureRange(AX, 0, FW - 1)) * 3;
    Result := (77 * FRGB[K] + 150 * FRGB[K + 1] + 29 * FRGB[K + 2]) shr 8;
  end;

begin
  for Y := FFeatY0 + ALo to FFeatY0 + AHi do
    for X := FFeatX0 to FFeatX1 do
    begin
      I := Y * FW + X;
      FFeat[I].R := FRGB[I * 3] * 2;
      FFeat[I].G := FRGB[I * 3 + 1] * 2;
      FFeat[I].B := FRGB[I * 3 + 2] * 2;
      FFeat[I].Gx := (Lum(X + 1, Y) - Lum(X - 1, Y)) div 2;
      FFeat[I].Gy := (Lum(X, Y + 1) - Lum(X, Y - 1)) div 2;
    end;
end;

// Po glosowaniu zmienia sie tylko dziura, wiec przeliczany jest jej prostokat
// (i piksel dookola, bo gradient siega do sasiada).
procedure TObjectRemover.ComputeFeatures(AWhole: Boolean);
var
  K, Y1: Integer;
begin
  if AWhole then
  begin
    SetLength(FFeat, FW * FH);
    FFeatX0 := 0;
    FFeatX1 := FW - 1;
    FFeatY0 := 0;
    Y1 := FH - 1;
  end
  else
  begin
    FFeatX0 := FW - 1;
    FFeatX1 := 0;
    for K := 0 to FM - 1 do
    begin
      if FHx[K] < FFeatX0 then FFeatX0 := FHx[K];
      if FHx[K] > FFeatX1 then FFeatX1 := FHx[K];
    end;
    FFeatX0 := Max(0, FFeatX0 - 1);
    FFeatX1 := Min(FW - 1, FFeatX1 + 1);
    FFeatY0 := Max(0, FHy[0] - 1);
    Y1 := Min(FH - 1, FHy[FM - 1] + 1);
  end;
  ParFor(Y1 - FFeatY0 + 1, 16, FeatRows);
end;

// Koszt latki; gdy na pewno >= ALimit, liczenie konczy sie wczesniej
// (wynik i tak zostalby odrzucony).
function TObjectRemover.PatchCost(APx, APy, ASx, ASy: Integer; ALimit: Single): Single;
var
  X0, X1, Y0, Y1, X, Y, Sum: Integer;
  Penalty, K, SumMax: Single;
  A, B: PFeat;
begin
  Penalty := cLam * cPatchArea *
    Sqrt(Sqr(ASy - APy) + Sqr(ASx - APx)) / FMaxDim;
  Result := 1e30;
  if Penalty >= ALimit then Exit;
  X0 := Max(-cPR, -APx);
  X1 := Min(cPR, FW - 1 - APx);
  Y0 := Max(-cPR, -APy);
  Y1 := Min(cPR, FH - 1 - APy);
  // 0,5: cechy sa podwojone; okno uciete brzegiem przeliczane na pelne
  K := 0.5 * cPatchArea / ((X1 - X0 + 1) * (Y1 - Y0 + 1));
  SumMax := (ALimit - Penalty) / K;
  Sum := 0;
  for Y := Y0 to Y1 do
  begin
    A := @FFeat[(APy + Y) * FW + APx + X0];
    B := @FFeat[(ASy + Y) * FW + ASx + X0];
    for X := X0 to X1 do
    begin
      Inc(Sum, Abs(A^.R - B^.R) + Abs(A^.G - B^.G) + Abs(A^.B - B^.B) +
        Abs(A^.Gx - B^.Gx) + Abs(A^.Gy - B^.Gy));
      Inc(A);
      Inc(B);
    end;
    if Sum > SumMax then Exit;
  end;
  Result := Sum * K + Penalty;
end;

procedure TObjectRemover.CostRange(ALo, AHi: Integer);
var
  K: Integer;
begin
  for K := ALo to AHi do
    FCost[K] := PatchCost(FPx[K], FPy[K], FSx[K], FSy[K], 1e30);
end;

procedure TObjectRemover.PropagateRange(ALo, AHi: Integer);
var
  K, D, X, Y, Q, Cx, Cy, Bx, By: Integer;
  C, Bc: Single;
begin
  for K := ALo to AHi do
  begin
    Bx := FSx[K];
    By := FSy[K];
    Bc := FCost[K];
    for D := 0 to 3 do
    begin
      X := FPx[K] + cDX[D];
      Y := FPy[K] + cDY[D];
      if (X < 0) or (X >= FW) or (Y < 0) or (Y >= FH) then Continue;
      Q := FID[Y * FW + X];
      if Q < 0 then Continue;
      Cx := FSx[Q] - cDX[D];
      Cy := FSy[Q] - cDY[D];
      if (Cx < 0) or (Cx >= FW) or (Cy < 0) or (Cy >= FH) then Continue;
      if FValid[Cy * FW + Cx] = 0 then Continue;
      if (Cx = Bx) and (Cy = By) then Continue;
      C := PatchCost(FPx[K], FPy[K], Cx, Cy, Bc);
      if C < Bc then
      begin
        Bc := C;
        Bx := Cx;
        By := Cy;
      end;
    end;
    FNextSx[K] := Bx;
    FNextSy[K] := By;
    FNextCost[K] := Bc;
  end;
end;

function TObjectRemover.RandOffset(AIdx, AStep: Cardinal): Integer;
begin
  Result := Integer(Hash32(FKey, AIdx, AStep) mod Cardinal(2 * FRad + 1)) - FRad;
end;

procedure TObjectRemover.SearchRange(ALo, AHi: Integer);
var
  K, Cx, Cy: Integer;
  C: Single;
begin
  for K := ALo to AHi do
  begin
    Cx := FSx[K] + RandOffset(K, FRad * 2);
    Cy := FSy[K] + RandOffset(K, FRad * 2 + 1);
    if (Cx < 0) or (Cx >= FW) or (Cy < 0) or (Cy >= FH) then Continue;
    if FValid[Cy * FW + Cx] = 0 then Continue;
    C := PatchCost(FPx[K], FPy[K], Cx, Cy, FCost[K]);
    if C < FCost[K] then
    begin
      FCost[K] := C;
      FSx[K] := Cx;
      FSy[K] := Cy;
    end;
  end;
end;

// Kolor piksela dziury ze wszystkich latek, ktore go zakrywaja. Zapis wprost
// do FRGB: glosy czytaja tylko zrodla, a w zrodlach nie ma pikseli dziury.
procedure TObjectRemover.VoteRange(ALo, AHi: Integer);
var
  K, Dx, Dy, X, Y, Q, I, Cnt: Integer;
  Ids, Srcs: array[0..cPatchArea - 1] of Integer;
  MinC, Wgt, Ws, AccR, AccG, AccB: Double;
begin
  for K := ALo to AHi do
  begin
    Cnt := 0;
    MinC := 1e30;
    for Dy := -cPR to cPR do
    begin
      Y := FHy[K] - Dy;
      if (Y < 0) or (Y >= FH) then Continue;
      for Dx := -cPR to cPR do
      begin
        X := FHx[K] - Dx;
        if (X < 0) or (X >= FW) then Continue;
        Q := FID[Y * FW + X];
        if Q < 0 then Continue;
        Ids[Cnt] := Q;
        Srcs[Cnt] := ((FSy[Q] + Dy) * FW + FSx[Q] + Dx) * 3;
        Inc(Cnt);
        if (not FUniform) and (FCost[Q] < MinC) then MinC := FCost[Q];
      end;
    end;
    Ws := 0; AccR := 0; AccG := 0; AccB := 0;
    for I := 0 to Cnt - 1 do
    begin
      if FUniform then
        Wgt := 1
      else
        Wgt := Exp((MinC - FCost[Ids[I]]) / FSig);
      Ws := Ws + Wgt;
      AccR := AccR + Wgt * FRGB[Srcs[I]];
      AccG := AccG + Wgt * FRGB[Srcs[I] + 1];
      AccB := AccB + Wgt * FRGB[Srcs[I] + 2];
    end;
    if Ws < 1e-12 then Continue;
    I := (FHy[K] * FW + FHx[K]) * 3;
    FRGB[I] := EnsureRange(Round(AccR / Ws), 0, 255);
    FRGB[I + 1] := EnsureRange(Round(AccG / Ws), 0, 255);
    FRGB[I + 2] := EnsureRange(Round(AccB / Ws), 0, 255);
  end;
end;

procedure TObjectRemover.Vote(AUniform: Boolean);
var
  K: Integer;
  Sum: Double;
begin
  FUniform := AUniform;
  FSig := 1;
  if not AUniform then
  begin
    Sum := 0;
    for K := 0 to FN - 1 do
      Sum := Sum + FCost[K];
    FSig := Max(Sum / FN, 1e-3) * cSharp;
  end;
  ParFor(FM, 512, VoteRange);
end;

// Zrodlo najbardziej podobne po znanych pikselach okna (numer w FCandX/Y).
function TObjectRemover.BestSource(ACx, ACy: Integer): Integer;
var
  Offs, Vals: array[0..cPatchArea * 3 - 1] of Integer;
  X, Y, Dx, Dy, I, K, Cnt, Base, Sum: Integer;
  Penalty, Val, BestVal, SumMax: Single;
begin
  Cnt := 0;
  for Dy := -cPR to cPR do
  begin
    Y := ACy + Dy;
    if (Y < 0) or (Y >= FH) then Continue;
    for Dx := -cPR to cPR do
    begin
      X := ACx + Dx;
      if (X < 0) or (X >= FW) or (FKnown[Y * FW + X] = 0) then Continue;
      for I := 0 to 2 do
      begin
        Offs[Cnt] := (Dy * FW + Dx) * 3 + I;
        Vals[Cnt] := FRGB[(Y * FW + X) * 3 + I];
        Inc(Cnt);
      end;
    end;
  end;
  Result := 0;
  BestVal := 1e30;
  for K := 0 to High(FCandX) do
  begin
    Penalty := cLam * Sqrt(Sqr(FCandY[K] - ACy) + Sqr(FCandX[K] - ACx)) / FMaxDim;
    if Penalty >= BestVal then Continue;
    SumMax := (BestVal - Penalty) * Max(Cnt div 3, 1);
    Base := (FCandY[K] * FW + FCandX[K]) * 3;
    Sum := 0;
    for I := 0 to Cnt - 1 do
    begin
      Inc(Sum, Abs(Vals[I] - FRGB[Base + Offs[I]]));
      if Sum > SumMax then Break;
    end;
    if Sum > SumMax then Continue;
    Val := Sum / Max(Cnt div 3, 1) + Penalty;
    if Val < BestVal then
    begin
      BestVal := Val;
      Result := K;
    end;
  end;
end;

procedure TObjectRemover.LayerRange(ALo, AHi: Integer);
var
  K: Integer;
begin
  for K := ALo to AHi do
    FBest[K] := BestSource(FLayer[K] mod FW, FLayer[K] div FW);
end;

procedure TObjectRemover.InitNNFRange(ALo, AHi: Integer);
var
  K, B: Integer;
begin
  for K := ALo to AHi do
  begin
    B := BestSource(FPx[K], FPy[K]);
    FSx[K] := FCandX[B];
    FSy[K] := FCandY[B];
  end;
end;

// Szczyt piramidy: wypelnianie od brzegu do srodka, warstwa po warstwie.
function TObjectRemover.InitTop: Boolean;
var
  X, Y, I, K, Cnt, Remaining, Step, Pick, Src: Integer;

  function TouchesKnown: Boolean;
  var
    Nx, Ny: Integer;
  begin
    Result := False;
    for Ny := Max(0, Y - 1) to Min(FH - 1, Y + 1) do
      for Nx := Max(0, X - 1) to Min(FW - 1, X + 1) do
        if FKnown[Ny * FW + Nx] <> 0 then Exit(True);
  end;

begin
  Result := False;
  // zrodla: wszystkie albo po jednym (losowym) z kazdych Step kolejnych
  Step := Max(1, Integer(Int64(FVCount) * (FN + FM) div cTopMaxPairs));
  SetLength(FCandX, FVCount div Step);
  if Length(FCandX) = 0 then
  begin
    Step := 1;
    SetLength(FCandX, FVCount);
  end;
  SetLength(FCandY, Length(FCandX));
  I := 0;
  Cnt := 0;
  Pick := Hash32(cSeed, 0, 77) mod Cardinal(Step);
  for K := 0 to FW * FH - 1 do
  begin
    if FValid[K] = 0 then Continue;
    if (I = Cnt * Step + Pick) and (Cnt < Length(FCandX)) then
    begin
      FCandX[Cnt] := K mod FW;
      FCandY[Cnt] := K div FW;
      Inc(Cnt);
      Pick := Hash32(cSeed, Cnt, 77) mod Cardinal(Step);
    end;
    Inc(I);
  end;

  SetLength(FKnown, FW * FH);
  for K := 0 to FW * FH - 1 do
    FKnown[K] := 1 - FHole[K];
  Remaining := FM;
  SetLength(FLayer, FM);
  SetLength(FBest, FM);
  while Remaining > 0 do
  begin
    if IsCancelled then Exit;
    Cnt := 0;
    for K := 0 to FM - 1 do
    begin
      X := FHx[K];
      Y := FHy[K];
      if (FKnown[Y * FW + X] = 0) and TouchesKnown then
      begin
        FLayer[Cnt] := Y * FW + X;
        Inc(Cnt);
      end;
    end;
    if Cnt = 0 then Break;
    ParFor(Cnt, 4, LayerRange);
    for K := 0 to Cnt - 1 do
    begin
      Src := (FCandY[FBest[K]] * FW + FCandX[FBest[K]]) * 3;
      for I := 0 to 2 do
        FRGB[FLayer[K] * 3 + I] := FRGB[Src + I];
    end;
    for K := 0 to Cnt - 1 do
      FKnown[FLayer[K]] := 1;
    Dec(Remaining, Cnt);
  end;
  if IsCancelled then Exit;
  ParFor(FN, 16, InitNNFRange);
  FCandX := nil;
  FCandY := nil;
  FKnown := nil;
  FLayer := nil;
  FBest := nil;
  Result := True;
end;

procedure TObjectRemover.UpsampleRange(ALo, AHi: Integer);
var
  K, P, T: Integer;
begin
  for K := ALo to AHi do
  begin
    P := Min(FPy[K] div 2, FPrevH - 1) * FPrevW + Min(FPx[K] div 2, FPrevW - 1);
    T := EnsureRange(2 * FPrevSy[P] + (FPy[K] and 1), 0, FH - 1) * FW +
      EnsureRange(2 * FPrevSx[P] + (FPx[K] and 1), 0, FW - 1);
    FSx[K] := FNearX[T];
    FSy[K] := FNearY[T];
  end;
end;

procedure TObjectRemover.KeepNNF;
var
  K, I: Integer;
begin
  FPrevW := FW;
  FPrevH := FH;
  FPrevSx := nil;
  FPrevSy := nil;
  SetLength(FPrevSx, FW * FH);
  SetLength(FPrevSy, FW * FH);
  for K := 0 to FN - 1 do
  begin
    I := FPy[K] * FW + FPx[K];
    FPrevSx[I] := FSx[K];
    FPrevSy[I] := FSy[K];
  end;
end;

function TObjectRemover.RunLevel(AEmCount: Integer): Boolean;
var
  Em, Pm: Integer;
  TmpI: TArray<SmallInt>;
  TmpC: TArray<Single>;
begin
  Result := False;
  ComputeFeatures(True);
  ParFor(FN, 512, CostRange);
  for Em := 0 to AEmCount - 1 do
  begin
    for Pm := 0 to cPMIter - 1 do
    begin
      if IsCancelled then Exit;
      ParFor(FN, 512, PropagateRange);
      TmpI := FSx; FSx := FNextSx; FNextSx := TmpI;
      TmpI := FSy; FSy := FNextSy; FNextSy := TmpI;
      TmpC := FCost; FCost := FNextCost; FNextCost := TmpC;
      FKey := cSeed xor (Cardinal(FLv) shl 24) xor (Cardinal(Em) shl 16) xor
        (Cardinal(Pm) shl 8);
      FRad := Max(FW, FH);
      while FRad >= 1 do
      begin
        ParFor(FN, 512, SearchRange);
        FRad := FRad div 2;
      end;
    end;
    // ostatni krok pelnej wielkosci: bez usredniania, kopia najlepszych latek
    if (FLv = 0) and (Em = AEmCount - 1) then Break;
    Vote(False);
    ComputeFeatures(False);
    ParFor(FN, 512, CostRange);
  end;
  Result := True;
end;

// Dla kazdego piksela dziury zrodlo z najlepszej latki, ktora go zakrywa.
procedure TObjectRemover.PickBestRange(ALo, AHi: Integer);
var
  K, Dx, Dy, X, Y, Q: Integer;
  BestC: Single;
begin
  for K := ALo to AHi do
  begin
    BestC := 1e30;
    for Dy := -cPR to cPR do
    begin
      Y := FHy[K] - Dy;
      if (Y < 0) or (Y >= FH) then Continue;
      for Dx := -cPR to cPR do
      begin
        X := FHx[K] - Dx;
        if (X < 0) or (X >= FW) then Continue;
        Q := FID[Y * FW + X];
        if (Q >= 0) and (FCost[Q] < BestC) then
        begin
          BestC := FCost[Q];
          FBx[K] := FSx[Q] + Dx;
          FBy[K] := FSy[Q] + Dy;
        end;
      end;
    end;
  end;
end;

// Czy kolory pikseli A i B sa na tyle bliskie, ze wolno je wyrownac. Rysy
// (FDefect) bez zmian: zawsze wyrownane.
function TObjectRemover.SeamFits(A, B: Integer): Boolean;
begin
  Result := FDefect or (Abs(FRGB[A * 3] - FRGB[B * 3]) +
    Abs(FRGB[A * 3 + 1] - FRGB[B * 3 + 1]) +
    Abs(FRGB[A * 3 + 2] - FRGB[B * 3 + 2]) < cSeamProg);
end;

// Uklad rownan: FLink = z ktorymi sasiadami z dziury piksel jest zwiazany
// (bity 0..3), bity 4..7 = zwiazany z tlem; FDeg = liczba wiazan.
procedure TObjectRemover.LinkRange(ALo, AHi: Integer);
var
  K, D, X, Y, J, U, V, I: Integer;
  G1: Boolean;
begin
  for K := ALo to AHi do
  begin
    FLink[K] := 0;
    FDeg[K] := 0;
    FUp[K] := -1;
    FDn[K] := -1;
    for D := 0 to 3 do
    begin
      X := FHx[K] + cDX[D];
      Y := FHy[K] + cDY[D];
      if (X < 0) or (X >= FW) or (Y < 0) or (Y >= FH) then Continue;
      I := Y * FW + X;
      J := FHI[I];
      U := EnsureRange(FBy[K] + cDY[D], 0, FH - 1) * FW +
        EnsureRange(FBx[K] + cDX[D], 0, FW - 1);
      G1 := FForbid[U] = 0;
      if J >= 0 then
      begin
        if D = 2 then FUp[K] := J;
        if D = 3 then FDn[K] := J;
        V := EnsureRange(FBy[J] - cDY[D], 0, FH - 1) * FW +
          EnsureRange(FBx[J] - cDX[D], 0, FW - 1);
        if (G1 and SeamFits(U, FBy[J] * FW + FBx[J])) or
          ((FForbid[V] = 0) and SeamFits(V, FBy[K] * FW + FBx[K])) then
        begin
          FLink[K] := FLink[K] or (1 shl D);
          Inc(FDeg[K]);
        end;
      end
      // Tlo wiaze kolor tylko tam, gdzie kopia do niego pasuje; inaczej
      // niedomalowany skrawek obiektu zabarwilby wypelnienie.
      else if G1 and (Abs(FRGB[I * 3] - FRGB[U * 3]) +
        Abs(FRGB[I * 3 + 1] - FRGB[U * 3 + 1]) +
        Abs(FRGB[I * 3 + 2] - FRGB[U * 3 + 2]) < cEdgeProg) then
      begin
        FLink[K] := FLink[K] or (16 shl D);
        Inc(FDeg[K]);
      end;
    end;
  end;
end;

// Punkt startowy FX = skopiowany kolor, prawa strona w FR.
procedure TObjectRemover.RhsRange(ALo, AHi: Integer);
var
  K, D, J, U, V: Integer;
  F0, V1, V2, S: Double;
  G1, G2: Boolean;
begin
  for K := ALo to AHi do
  begin
    F0 := FRGB[(FBy[K] * FW + FBx[K]) * 3 + FChan];
    FX[K] := F0;
    S := cReg * F0;
    for D := 0 to 3 do
    begin
      if FLink[K] and ((1 shl D) or (16 shl D)) = 0 then Continue;
      U := EnsureRange(FBy[K] + cDY[D], 0, FH - 1) * FW +
        EnsureRange(FBx[K] + cDX[D], 0, FW - 1);
      G1 := FForbid[U] = 0;
      V1 := F0 - FRGB[U * 3 + FChan];
      if FLink[K] and (16 shl D) <> 0 then
      begin
        S := S + V1 +
          FRGB[((FHy[K] + cDY[D]) * FW + FHx[K] + cDX[D]) * 3 + FChan];
        Continue;
      end;
      case D of
        0: J := K - 1;
        1: J := K + 1;
        2: J := FUp[K];
      else
        J := FDn[K];
      end;
      V := EnsureRange(FBy[J] - cDY[D], 0, FH - 1) * FW +
        EnsureRange(FBx[J] - cDX[D], 0, FW - 1);
      G2 := FForbid[V] = 0;
      V2 := FRGB[V * 3 + FChan] - FRGB[(FBy[J] * FW + FBx[J]) * 3 + FChan];
      if G1 and G2 then
        S := S + 0.5 * (V1 + V2)
      else if G1 then
        S := S + V1
      else
        S := S + V2;
    end;
    FR[K] := S;
  end;
end;

// FAp = A * FP. Piksele dziury leza na liscie wierszami, wiec sasiad z lewej
// to K - 1, a z prawej K + 1.
procedure TObjectRemover.ApplyRange(ALo, AHi: Integer);
var
  K, L: Integer;
  S: Double;
begin
  for K := ALo to AHi do
  begin
    L := FLink[K];
    S := (FDeg[K] + cReg) * FP[K];
    if L and 1 <> 0 then S := S - FP[K - 1];
    if L and 2 <> 0 then S := S - FP[K + 1];
    if L and 4 <> 0 then S := S - FP[FUp[K]];
    if L and 8 <> 0 then S := S - FP[FDn[K]];
    FAp[K] := S;
  end;
end;

procedure TObjectRemover.ResidualRange(ALo, AHi: Integer);
var
  K: Integer;
begin
  for K := ALo to AHi do
  begin
    FR[K] := FR[K] - FAp[K];
    FP[K] := FR[K] / (FDeg[K] + cReg);
  end;
end;

procedure TObjectRemover.StepXRRange(ALo, AHi: Integer);
var
  K: Integer;
begin
  for K := ALo to AHi do
  begin
    FX[K] := FX[K] + FAlpha * FP[K];
    FR[K] := FR[K] - FAlpha * FAp[K];
    FAp[K] := FR[K] / (FDeg[K] + cReg);
  end;
end;

procedure TObjectRemover.StepPRange(ALo, AHi: Integer);
var
  K: Integer;
begin
  for K := ALo to AHi do
    FP[K] := FAp[K] + FBeta * FP[K];
end;

const
  cDotChunk = 8192;

procedure TObjectRemover.DotRange(ALo, AHi: Integer);
var
  K: Integer;
  S: Double;
begin
  S := 0;
  for K := ALo to AHi do
    S := S + FDotA[K] * FDotB[K];
  FDotPart[ALo div cDotChunk] := S;
end;

function TObjectRemover.DetDot(const A, B: TArray<Double>): Double;
var
  I: Integer;
begin
  FDotA := A;
  FDotB := B;
  ParFor(FM, cDotChunk, DotRange);
  Result := 0;
  for I := 0 to High(FDotPart) do
    Result := Result + FDotPart[I];
  FDotA := nil;
  FDotB := nil;
end;

// Kolory z kopii zostaja co do roznic miedzy sasiadami, a calosc dopasowuje
// sie do brzegu dziury (gradienty sprzezone, kanal po kanale).
function TObjectRemover.SolvePoisson: Boolean;
var
  K, Iter, Chan: Integer;
  RzOld, RzNew, Pap, Stop: Double;
begin
  Result := False;
  SetLength(FBx, FM); SetLength(FBy, FM);
  ParFor(FM, 512, PickBestRange);
  // zwolnione przed ukladem rownan (wersja 32-bitowa)
  FFeat := nil; FID := nil; FValid := nil;
  FPx := nil; FPy := nil; FSx := nil; FSy := nil; FCost := nil;
  FNextSx := nil; FNextSy := nil; FNextCost := nil;
  FPrevSx := nil; FPrevSy := nil;
  SetLength(FPyr, 1);

  SetLength(FHI, FW * FH);
  for K := 0 to FW * FH - 1 do
    FHI[K] := -1;
  for K := 0 to FM - 1 do
    FHI[FHy[K] * FW + FHx[K]] := K;
  SetLength(FLink, FM); SetLength(FDeg, FM);
  SetLength(FUp, FM); SetLength(FDn, FM);
  ParFor(FM, 1024, LinkRange);
  FHI := nil;

  SetLength(FX, FM); SetLength(FR, FM);
  SetLength(FP, FM); SetLength(FAp, FM);
  SetLength(FDotPart, (FM + cDotChunk - 1) div cDotChunk);
  for Chan := 0 to 2 do
  begin
    FChan := Chan;
    if IsCancelled then Exit;
    ParFor(FM, 1024, RhsRange);
    Stop := Max(1e-5 * Sqrt(DetDot(FR, FR)), 1e-9);
    for K := 0 to FM - 1 do
      FP[K] := FX[K];
    ParFor(FM, cDotChunk, ApplyRange);
    ParFor(FM, cDotChunk, ResidualRange);
    RzOld := DetDot(FR, FP);
    for Iter := 1 to 1500 do
    begin
      if (Iter and 7 = 0) or (Iter = 1) then
      begin
        if Sqrt(DetDot(FR, FR)) <= Stop then Break;
        if IsCancelled then Exit;
      end;
      ParFor(FM, cDotChunk, ApplyRange);
      Pap := DetDot(FP, FAp);
      if Pap < 1e-20 then Break;
      FAlpha := RzOld / Pap;
      ParFor(FM, cDotChunk, StepXRRange);
      RzNew := DetDot(FR, FAp);
      if RzOld < 1e-20 then Break;
      FBeta := RzNew / RzOld;
      RzOld := RzNew;
      ParFor(FM, cDotChunk, StepPRange);
    end;
    // kolejny kanal czyta tylko tlo, wiec zapis w dziurze mu nie przeszkadza
    for K := 0 to FM - 1 do
      FRGB[(FHy[K] * FW + FHx[K]) * 3 + FChan] := EnsureRange(Round(FX[K]), 0, 255);
  end;
  Result := True;
end;

function TObjectRemover.Execute(Bmp: TBitmap; const AHole: TBytes;
  const HoleRect: TRect; ProtMask, AlphaMask: TBitmap): TObjectRemovalResult;
var
  X, Y, I, X0, X1, Y0, Y1, HW, HH, Mg, RoiX, RoiY, W, H, Bg, Changed, Top, Grow: Integer;
  Raw: TBytes;
  L: TLevel;
  Row: PBgrRow;
  Prot, Alpha: PMaskRow;
  HasPrev: Boolean;
  Em: Integer;
begin
  Result := orrNothingPainted;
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

  // wycinek roboczy: obiekt z zapasem 128..512 px
  Mg := EnsureRange(Round(Max(X1 - X0 + 1, Y1 - Y0 + 1) * 1.5), 128, 512);
  if FDefect then Mg := 96;
  RoiX := Max(0, HoleRect.Left + X0 - Mg);
  RoiY := Max(0, HoleRect.Top + Y0 - Mg);
  W := Min(Bmp.Width, HoleRect.Left + X1 + 1 + Mg) - RoiX;
  H := Min(Bmp.Height, HoleRect.Top + Y1 + 1 + Mg) - RoiY;
  // wspolrzedne w wycinku trzymane sa w 16 bitach
  if (W > High(SmallInt)) or (H > High(SmallInt)) then Exit(orrTooLarge);
  {$IFDEF WIN32}
  if Int64(W) * H > cMaxWorkPixels32 then Exit(orrTooLarge);
  {$ENDIF}
  if Int64(W) * H * 10 > MaxInt then Exit(orrTooLarge);

  SetLength(Raw, W * H);
  for Y := Y0 to Y1 do
    for X := X0 to X1 do
      if AHole[Y * HW + X] <> 0 then
        Raw[(HoleRect.Top + Y - RoiY) * W + HoleRect.Left + X - RoiX] := 1;
  L.W := W;
  L.H := H;
  Grow := 0;
  if not FDefect then
    Grow := EnsureRange(Round(Min(X1 - X0 + 1, Y1 - Y0 + 1) * 0.03), 3, 12);
  DilateDisk(Raw, W, H, Grow, L.Hole);
  Raw := nil;

  SetLength(L.RGB, W * H * 3);
  SetLength(L.Forbid, W * H);
  if (ProtMask <> nil) and
     ((ProtMask.Width <> Bmp.Width) or (ProtMask.Height <> Bmp.Height)) then
    ProtMask := nil;
  if (AlphaMask <> nil) and
     ((AlphaMask.Width <> Bmp.Width) or (AlphaMask.Height <> Bmp.Height)) then
    AlphaMask := nil;
  Prot := nil;
  Alpha := nil;
  Bg := 0;
  Changed := 0;
  for Y := 0 to H - 1 do
  begin
    Row := Bmp.ScanLine[RoiY + Y];
    if ProtMask <> nil then Prot := ProtMask.ScanLine[RoiY + Y];
    if AlphaMask <> nil then Alpha := AlphaMask.ScanLine[RoiY + Y];
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      L.RGB[I * 3] := Row^[RoiX + X].R;
      L.RGB[I * 3 + 1] := Row^[RoiX + X].G;
      L.RGB[I * 3 + 2] := Row^[RoiX + X].B;
      if ((Prot <> nil) and (Prot^[RoiX + X] <> 0)) or
         ((Alpha <> nil) and (Alpha^[RoiX + X] = 0)) then
      begin
        L.Hole[I] := 0;
        L.Forbid[I] := 1;
      end
      else if L.Hole[I] <> 0 then
      begin
        L.Forbid[I] := 1;
        Inc(Changed);
      end
      else if IsAvoided(RoiX + X - HoleRect.Left, RoiY + Y - HoleRect.Top, HW, HH) then
        L.Forbid[I] := 1
      else
        Inc(Bg);
    end;
  end;
  if Changed = 0 then Exit;
  if Bg < W * H div 20 then Exit(orrTooLittleBg);

  SetLength(FPyr, 1);
  FPyr[0] := L;
  SelectLevel(0);
  if not PrepareLevel then Exit(orrTooLittleBg);
  BuildPyramid;

  HasPrev := False;
  Top := High(FPyr);
  for I := Top downto 0 do
  begin
    SelectLevel(I);
    if not PrepareLevel then Continue;   // za malo tla na tym poziomie
    if HasPrev then
    begin
      BuildNearest;
      ParFor(FN, 2048, UpsampleRange);
      FNearX := nil;
      FNearY := nil;
      Vote(True);
    end
    else if not InitTop then
      Exit(orrCancelled);
    if I = Top then
      Em := 6
    else if I = 0 then
      Em := 2
    else if I = 1 then
      Em := 3
    else
      Em := 4;
    if not RunLevel(Em) then Exit(orrCancelled);
    if I > 0 then KeepNNF;
    HasPrev := True;
  end;
  if not SolvePoisson then Exit(orrCancelled);

  for Y := 0 to H - 1 do
  begin
    Row := Bmp.ScanLine[RoiY + Y];
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      if FHole[I] = 0 then Continue;
      Row^[RoiX + X].R := FRGB[I * 3];
      Row^[RoiX + X].G := FRGB[I * 3 + 1];
      Row^[RoiX + X].B := FRGB[I * 3 + 2];
    end;
  end;
  Result := orrOk;
end;

function RemoveObject(Bmp: TBitmap; const AHole: TBytes; const HoleRect: TRect;
  ProtMask, AlphaMask: TBitmap; const ACancel: TObjectRemovalCancel): TObjectRemovalResult;
var
  Remover: TObjectRemover;
begin
  if (Bmp = nil) or (Bmp.Width < 16) or (Bmp.Height < 16) then
    Exit(orrNothingPainted);
  if Bmp.PixelFormat <> pf24bit then Bmp.PixelFormat := pf24bit;
  Remover := TObjectRemover.Create;
  try
    Remover.FCancel := ACancel;
    Result := Remover.Execute(Bmp, AHole, HoleRect, ProtMask, AlphaMask);
  finally
    Remover.Free;
  end;
end;

function FillDefect(Bmp: TBitmap; const AHole, AAvoid: TBytes): TObjectRemovalResult;
var
  Remover: TObjectRemover;
begin
  if (Bmp = nil) or (Bmp.Width < 16) or (Bmp.Height < 16) then
    Exit(orrNothingPainted);
  if Bmp.PixelFormat <> pf24bit then Bmp.PixelFormat := pf24bit;
  Remover := TObjectRemover.Create;
  try
    Remover.FDefect := True;
    Remover.FAvoid := AAvoid;
    Result := Remover.Execute(Bmp, AHole,
      Rect(0, 0, Bmp.Width, Bmp.Height), nil, nil);
  finally
    Remover.Free;
  end;
end;

end.
