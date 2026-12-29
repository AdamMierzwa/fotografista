unit frmReliefDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TReliefDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblMaterial: TLabel;
    cbMaterial: TComboBox;
    lblDepth: TLabel;
    tbDepth: TTrackBar;
    lblDepthValue: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure cbMaterialChange(Sender: TObject);
    procedure tbDepthChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  public
    procedure RefitButtons; override;
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    // Podglad 100% (2026-10-23): fragment wyniku liczony na pelnej
    // rozdzielczosci - miniatura 400 px pokazuje relief w innej skali.
    FZoomBmp: TBitmap;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    FNavW, FNavH: Integer;
    procedure ApplyPreview;
    procedure ApplyFull;
    procedure FitMaterialList;
    function CursorRect: TRect;
    procedure RebuildZoom(X, Y: Integer);
    procedure RenderFragment;
  end;

function ShowReliefDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoRelief(Bitmap: TBitmap; DepthPct, Material: Integer);
// Nazwa materialu (pozycja listy Material w oknie); '' poza zakresem.
function ReliefMaterialName(Index: Integer): string;

implementation

uses
  uMacros, uI18n, uEffectScale;

{$R *.dfm}

const
  // pozycje listy Material (jedno zrodlo dla okna i opisu kroku makra) -
  // klucze EN dla T() (i18n ID 601-605, tlumaczenia we wszystkich 9 jezykach).
  // Do 2026-10-22 nazwy byly wpisane w kod po polsku, bez T(), wiec w kazdym
  // jezyku byly po polsku, choc klucze juz istnialy.
  // Kolejnosc = numer w makrach (RELIEF, P[1]): nowe tylko na koncu.
  cReliefMaterials: array[0..7] of string = (
    'Plaster / white stone',
    'White marble',
    'Grey stone',
    'Bronze / medal',
    'Sandstone',
    'Old silver',
    'Silver',
    'Gold');

function ReliefMaterialName(Index: Integer): string;
begin
  if (Index < Low(cReliefMaterials)) or (Index > High(cReliefMaterials)) then
    Exit('');
  Result := T(cReliefMaterials[Index]);
end;

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  PByteArray = ^TByteArray;
  TByteArray = array[0..MaxInt div SizeOf(Byte) - 1] of Byte;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

function ClampTone(V: Double): Double; inline;
begin
  if V < 0.18 then Result := 0.18
  else if V > 1.35 then Result := 1.35
  else Result := V;
end;

// Suma poziomych trojek wiersza Y (brzegi: dwa piksele) do slotu Y mod 3.
procedure ReliefRowSum(const Src: array of Byte; var Dst: array of Integer;
  W, Y: Integer);
var
  X, S, Base, D: Integer;
begin
  Base := Y * W;
  D := (Y mod 3) * W;
  for X := 0 to W - 1 do
  begin
    S := Src[Base + X];
    if X > 0 then Inc(S, Src[Base + X - 1]);
    if X < W - 1 then Inc(S, Src[Base + X + 1]);
    Dst[D + X] := S;
  end;
end;

{ Metale: braz (3), stare srebro (5), srebro (6), zloto (7) - 2026-12-29.
  Kamien to rysunek krawedzi z jednym odcieniem; metal ma bryle (trzy
  wygladzenia zdjecia: drobny rysunek, ksztalt, duzy ksztalt), waski blysk
  po stronie swiatla, ciemne sciany z drugiej i ciemniejsze zaglebienia.
  Promienie licza sie z krotszego boku calego zdjecia (RefSide). Liczby
  calkowite, wiec fragment 1:1 wychodzi taki sam jak w calym zdjeciu. }

const
  cMetalOne = 4096;                      // jeden stopien jasnosci
  cMetalFull = 255.0 * cMetalOne;
  cMetalBandPixels = 20 * 1000 * 1000;   // tyle pikseli naraz w pamieci

type
  TMetalInts = TArray<Integer>;

  TMetalLook = record
    Base, Shine, Shade: array[0..2] of Double;   // R, G, B
    Cavity, Tarnish, Gloss: Double;
  end;

function IsMetal(Material: Integer): Boolean;
begin
  Result := (Material = 3) or (Material >= 5);
end;

function MetalRadius(Size, RefSide: Double): Integer;
begin
  Result := Max(1, Floor(Size * RefSide / 1000.0 + 0.5));
end;

// Tyle pikseli dookola potrzebuje kazdy piksel wyniku
function MetalMargin(RefSide: Double): Integer;
begin
  Result := 3 * MetalRadius(20.0, RefSide) + 2;
end;

procedure SetRGB(out Dst: array of Double; R, G, B: Integer);
begin
  Dst[0] := R;
  Dst[1] := G;
  Dst[2] := B;
end;

function MetalLook(Material: Integer): TMetalLook;
begin
  Result.Tarnish := 0.0;
  Result.Cavity := 0.40;
  Result.Gloss := 0.78;
  case Material of
    3:
      begin
        SetRGB(Result.Base, 190, 122, 66);
        SetRGB(Result.Shine, 255, 226, 178);
        SetRGB(Result.Shade, 40, 20, 10);
        Result.Cavity := 0.42;
        Result.Gloss := 0.62;
      end;
    5:
      begin
        SetRGB(Result.Base, 204, 203, 198);
        SetRGB(Result.Shine, 255, 255, 250);
        SetRGB(Result.Shade, 26, 25, 23);
        Result.Cavity := 0.78;
        Result.Tarnish := 0.9;
        Result.Gloss := 0.62;
      end;
    6:
      begin
        SetRGB(Result.Base, 210, 212, 216);
        SetRGB(Result.Shine, 255, 255, 255);
        SetRGB(Result.Shade, 44, 47, 54);
      end;
  else
    SetRGB(Result.Base, 234, 180, 72);
    SetRGB(Result.Shine, 255, 244, 196);
    SetRGB(Result.Shade, 66, 33, 6);
  end;
end;

// Odbicie otoczenia: R od -1 (sciana do swiatla) do 1 (sciana od swiatla)
function MetalReflection(R: Double): Double;
const
  cPos: array[0..6] of Double = (-1.0, -0.55, -0.25, 0.0, 0.25, 0.55, 1.0);
  cVal: array[0..6] of Double = (0.95, 1.0, 0.74, 0.50, 0.24, 0.11, 0.28);
var
  I: Integer;
begin
  if R <= cPos[0] then Exit(cVal[0]);
  for I := 1 to 6 do
    if R <= cPos[I] then
      Exit(cVal[I - 1] + (cVal[I] - cVal[I - 1]) * (R - cPos[I - 1]) /
        (cPos[I] - cPos[I - 1]));
  Result := cVal[6];
end;

// Trzykrotna srednia ruchoma (prawie rozmycie Gaussa), brzeg powielony.
// Suma do 2 * Rad + 1 wartosci miesci sie w Integer przy boku do 50 tys. px.
procedure MetalBlur(var A, T: TMetalInts; W, H, Rad: Integer);
var
  Pass, X, Y, N, Sum, P, Q, D: Integer;
  Sums: TMetalInts;
begin
  N := 2 * Rad + 1;
  SetLength(Sums, W);
  for Pass := 1 to 3 do
  begin
    for Y := 0 to H - 1 do
    begin
      P := Y * W;
      Sum := A[P] * Rad;
      for X := 0 to Rad do
        Inc(Sum, A[P + Min(X, W - 1)]);
      for X := 0 to W - 1 do
      begin
        T[P + X] := (Sum + Rad) div N;
        Inc(Sum, A[P + Min(X + Rad + 1, W - 1)] - A[P + Max(X - Rad, 0)]);
      end;
    end;
    for X := 0 to W - 1 do
      Sums[X] := T[X] * Rad;
    for Y := 0 to Rad do
    begin
      P := Min(Y, H - 1) * W;
      for X := 0 to W - 1 do
        Inc(Sums[X], T[P + X]);
    end;
    for Y := 0 to H - 1 do
    begin
      D := Y * W;
      P := Min(Y + Rad + 1, H - 1) * W;
      Q := Max(Y - Rad, 0) * W;
      for X := 0 to W - 1 do
      begin
        A[D + X] := (Sums[X] + Rad) div N;
        Inc(Sums[X], T[P + X] - T[Q + X]);
      end;
    end;
  end;
end;

procedure MetalCore(Bitmap: TBitmap; DepthPct, Material: Integer; RefSide: Double);
var
  W, H, X, Y, I, M, Rows, Band, Top, Bottom, BH, P, PL, PR, PU, PD: Integer;
  Lum: array of Byte;
  Fine, Form, Big, T: TMetalInts;
  Look: TMetalLook;
  Lx, Ly, Lz, Hx, Hy, Hz, Len, K, KA, KB, KC: Double;
  D, Sx, Sy, Nx, Ny, Nz, R, Tone, Shine, S2, S4, S8, Cav, A, V: Double;
  C: array[0..2] of Byte;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  DepthPct := Max(1, Min(100, DepthPct));
  Look := MetalLook(Material);

  // swiatlo to samo co w kamieniach; H: kierunek najmocniejszego blysku
  Lx := -0.55; Ly := -0.65; Lz := 0.52;
  Len := Sqrt(Lx * Lx + Ly * Ly + Lz * Lz);
  Lx := Lx / Len; Ly := Ly / Len; Lz := Lz / Len;
  Len := Sqrt(Lx * Lx + Ly * Ly + (Lz + 1.0) * (Lz + 1.0));
  Hx := Lx / Len; Hy := Ly / Len; Hz := (Lz + 1.0) / Len;

  // polowa roznicy sasiadow razy waga danego wygladzenia
  K := (2.0 + DepthPct / 100.0 * 12.0) * RefSide / 1000.0 * 0.5 / cMetalFull;
  KA := 3.0 * K; KB := 3.5 * K; KC := 4.5 * K;

  SetLength(Lum, W * H);
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    P := Y * W;
    for X := 0 to W - 1 do
      Lum[P + X] := (299 * Row[X].R + 587 * Row[X].G + 114 * Row[X].B) div 1000;
  end;

  // Pasami, zeby duze zdjecie zmiescilo sie w pamieci wersji 32-bitowej
  M := MetalMargin(RefSide);
  Rows := Max(M, cMetalBandPixels div W - 2 * M);
  Band := 0;
  while Band < H do
  begin
    Top := Max(0, Band - M);
    Bottom := Min(H, Min(H, Band + Rows) + M);
    BH := Bottom - Top;
    SetLength(Fine, W * BH);
    SetLength(Form, W * BH);
    SetLength(Big, W * BH);
    SetLength(T, W * BH);
    for I := 0 to W * BH - 1 do
    begin
      P := Lum[Top * W + I] * cMetalOne;
      Fine[I] := P;
      Form[I] := P;
      Big[I] := P;
    end;
    // drobny rysunek prawie bez wygladzania (0 = wcale), inaczej metal
    // jest miekki, najbardziej w malym podgladzie
    MetalBlur(Fine, T, W, BH, Floor(0.5 * RefSide / 1000.0 + 0.5));
    MetalBlur(Form, T, W, BH, MetalRadius(6.0, RefSide));
    MetalBlur(Big, T, W, BH, MetalRadius(20.0, RefSide));
    // slabe drobne roznice (szum, slady JPEG) gasna, mocne zostaja
    for I := 0 to W * BH - 1 do
    begin
      D := (Fine[I] - Form[I]) / cMetalFull;
      Fine[I] := Form[I] + Round(D * D * D / (D * D + 0.0004) * cMetalFull);
    end;

    for Y := Band to Min(H, Band + Rows) - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      P := (Y - Top) * W;
      PU := Max(0, Y - Top - 1) * W;
      PD := Min(BH - 1, Y - Top + 1) * W;
      for X := 0 to W - 1 do
      begin
        PL := P + Max(0, X - 1);
        PR := P + Min(W - 1, X + 1);
        Sx := (Fine[PL] - Fine[PR]) * KA + (Form[PL] - Form[PR]) * KB +
          (Big[PL] - Big[PR]) * KC;
        Sy := (Fine[PU + X] - Fine[PD + X]) * KA + (Form[PU + X] - Form[PD + X]) * KB +
          (Big[PU + X] - Big[PD + X]) * KC;
        Nz := 1.0 / Sqrt(1.0 + Sx * Sx + Sy * Sy);
        Nx := Sx * Nz;
        Ny := Sy * Nz;
        R := 0.65 * Nx + 0.75 * Ny;
        A := Fine[P + X] / cMetalFull;

        D := Nx * Lx + Ny * Ly + Nz * Lz;
        if D < 0.0 then D := 0.0;
        Tone := 0.30 * D + 0.75 * MetalReflection(R) + (A - 0.5) * 0.22;

        // blysk: (N * H) do potegi 28, tylko na scianach do swiatla
        Shine := 0.0;
        if R < 0.0 then
        begin
          D := Nx * Hx + Ny * Hy + Nz * Hz;
          if D > 0.0 then
          begin
            S2 := D * D;
            S4 := S2 * S2;
            S8 := S4 * S4;
            Shine := S8 * S8 * S8 * S4 * Min(1.0, -3.0 * R) * Look.Gloss;
          end;
        end;

        Cav := (Big[P + X] / cMetalFull - A) * 3.2 + (0.45 - A) * Look.Tarnish;
        if Cav < 0.0 then Cav := 0.0
        else if Cav > 1.0 then Cav := 1.0;
        Tone := Tone * (1.0 - Look.Cavity * Cav);
        if Tone < 0.0 then Tone := 0.0
        else if Tone > 1.15 then Tone := 1.15;
        Shine := Shine * (1.0 - Cav);
        for I := 0 to 2 do
        begin
          V := Look.Shade[I] * (1.0 - Min(Tone, 1.0)) + Look.Base[I] * Tone * 1.05;
          V := V + (Look.Shine[I] - V) * Shine;
          C[I] := ClampByte(Trunc(V + 0.5));
        end;
        Row[X].R := C[0];
        Row[X].G := C[1];
        Row[X].B := C[2];
      end;
    end;
    Inc(Band, Rows);
  end;
end;

// Rdzen DoRelief. OffX/OffY = polozenie Bitmap w pelnym obrazie (podglad 100%
// liczy wycinek): ziarno materialu zalezy od wspolrzednych piksela, wiec
// wycinek dostaje te same wspolrzedne co w calym obrazie. Przy 0, 0 = DoRelief.
// RefSide = krotszy bok calego zdjecia, potrzebny tylko metalom.
procedure ReliefCore(Bitmap: TBitmap; DepthPct, Material, OffX, OffY: Integer;
  RefSide: Double);
// Płaskorzeźba materiałowa — algorytm wg Hollywood (p_RenderRelief).
// Luminancja -> smooth 3x3 -> wektor normalny z gradientu,
// oświetlenie lx=-0.55, ly=-0.65, lz=0.52 (znormalizowane),
// light = 0.58 + dot*0.52, plane = (smooth-128)/255*0.18,
// ziarno zależne od materiału, ton w zakresie 0.18..1.35,
// kolor bazowy materiału * ton.
var
  W, H, X, Y, Sum, Cnt, S: Integer;
  Depth, lx, ly, lz, lLen, sx, sy, nz, len, dot, light, plane, grain, tone: Double;
  Br, Bg, Bb: Integer;
  // luminancja i jej srednia 3x3 to 0..255: bajt zamiast 4 bajtow na piksel
  // (przy 12000 x 8000 192 MB zamiast 768 MB)
  HeightArr, SmoothArr: array of Byte;
  Lines: array of PRGBTripleArray;
  HSum: array of Integer;     // sumy poziome 3 wierszy (slot = Y mod 3)
  HCnt: array of Integer;     // liczba pikseli w poziomej trojce (brzegi: 2)
  LightTab: array of Double;  // 511 x 511, -1 = jeszcze nie liczone
  PlaneTab: array[0..255] of Double;
  Dxi, Dyi, LIdx: Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  if Material < 0 then Material := 0;
  if Material > High(cReliefMaterials) then Material := High(cReliefMaterials);
  if IsMetal(Material) then
  begin
    MetalCore(Bitmap, DepthPct, Material, RefSide);
    Exit;
  end;

  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;

  DepthPct := Max(1, Min(100, DepthPct));

  Br := 224; Bg := 222; Bb := 214;
  case Material of
    1: begin Br := 238; Bg := 238; Bb := 232; end;
    2: begin Br := 158; Bg := 154; Bb := 145; end;
    4: begin Br := 203; Bg := 174; Bb := 124; end;
  end;

  Depth := 1.0 + DepthPct / 100.0 * 7.0;
  lx := -0.55; ly := -0.65; lz := 0.52;
  lLen := Sqrt(lx * lx + ly * ly + lz * lz);
  lx := lx / lLen; ly := ly / lLen; lz := lz / lLen;

  SetLength(HeightArr, W * H);
  SetLength(SmoothArr, W * H);
  SetLength(Lines, H);
  for Y := 0 to H - 1 do
    Lines[Y] := Bitmap.ScanLine[Y];

  // Luminancja (299/587/114)
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      HeightArr[Y * W + X] :=
        (299 * Lines[Y][X].R + 587 * Lines[Y][X].G + 114 * Lines[Y][X].B) div 1000;

  // Smooth 3x3 (średnia, brzegi pomijane). 2026-12-14: rozdzielnie - sumy
  // poziome 3 pikseli na wiersz, potem suma 3 wierszy; Sum i Cnt te same
  // liczby calkowite co w dawnej petli 3x3, wiec wynik co do bajtu ten sam.
  SetLength(HSum, 3 * W);
  SetLength(HCnt, W);
  for X := 0 to W - 1 do
  begin
    Cnt := 1;
    if X > 0 then Inc(Cnt);
    if X < W - 1 then Inc(Cnt);
    HCnt[X] := Cnt;
  end;
  ReliefRowSum(HeightArr, HSum, W, 0);
  for Y := 0 to H - 1 do
  begin
    if Y + 1 < H then
      ReliefRowSum(HeightArr, HSum, W, Y + 1);
    Cnt := 1;
    if Y > 0 then Inc(Cnt);
    if Y < H - 1 then Inc(Cnt);
    for X := 0 to W - 1 do
    begin
      Sum := HSum[(Y mod 3) * W + X];
      if Y > 0 then Inc(Sum, HSum[((Y - 1) mod 3) * W + X]);
      if Y < H - 1 then Inc(Sum, HSum[((Y + 1) mod 3) * W + X]);
      SmoothArr[Y * W + X] := Sum div (Cnt * HCnt[X]);
    end;
  end;

  SetLength(LightTab, 511 * 511);
  for LIdx := 0 to High(LightTab) do
    LightTab[LIdx] := -1.0;
  for S := 0 to 255 do
    PlaneTab[S] := (S - 128) / 255.0 * 0.18;

  // Normalne + oświetlenie + materiał
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      S := SmoothArr[Y * W + X];
      // swiatlo zalezy tylko od dwoch calkowitych roznic -255..255: tablica
      // wypelniana przy pierwszej potrzebie tym samym wyrazeniem (-1 = pusto)
      Dxi := SmoothArr[Y * W + Max(0, X - 1)] - SmoothArr[Y * W + Min(W - 1, X + 1)];
      Dyi := SmoothArr[Max(0, Y - 1) * W + X] - SmoothArr[Min(H - 1, Y + 1) * W + X];
      LIdx := (Dxi + 255) * 511 + (Dyi + 255);
      light := LightTab[LIdx];
      if light < 0 then
      begin
        sx := Dxi * Depth;
        sy := Dyi * Depth;
        nz := 96.0;
        len := Sqrt(sx * sx + sy * sy + nz * nz);
        dot := (sx * lx + sy * ly + nz * lz) / len;
        if dot < -1.0 then dot := -1.0;
        if dot > 1.0 then dot := 1.0;
        light := 0.58 + dot * 0.52;
        LightTab[LIdx] := light;
      end;
      plane := PlaneTab[S];
      grain := 0.0;
      if Material = 1 then
      begin
        if (((X + OffX) * 13 + (Y + OffY) * 7 + S) mod 41) < 2 then grain := -0.10;
      end
      else if (Material = 2) or (Material = 4) then
        grain := ((((X + OffX) * 17 + (Y + OffY) * 31) mod 23) - 11) / 255.0;

      tone := ClampTone(light + plane + grain);
      Lines[Y][X].R := ClampByte(Round(Br * tone));
      Lines[Y][X].G := ClampByte(Round(Bg * tone));
      Lines[Y][X].B := ClampByte(Round(Bb * tone));
    end;
end;

procedure DoRelief(Bitmap: TBitmap; DepthPct: Integer; Material: Integer);
begin
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  ReliefCore(Bitmap, DepthPct, Material, EffectOrgX(Bitmap.Width),
    EffectOrgY(Bitmap.Height), EffectMinSide(Bitmap.Width, Bitmap.Height));
end;

function ShowReliefDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TReliefDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := nil;
  try
    Dlg := TReliefDlg.Create(Application);
    Dlg.FSourceBmp := Bitmap;

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Scaled := TBitmap.Create;
    try
      Scaled.PixelFormat := pf24bit;
      Scaled.SetSize(pw, ph);
      Scaled.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

      Dlg.FOriginalPreview := TBitmap.Create;
      Dlg.FOriginalPreview.PixelFormat := pf24bit;
      Dlg.FOriginalPreview.SetSize(pw, ph);
      Dlg.FOriginalPreview.Canvas.Draw(0, 0, Scaled);

      Dlg.FWorkingPreview := TBitmap.Create;
      Dlg.FWorkingPreview.PixelFormat := pf24bit;
      Dlg.FWorkingPreview.SetSize(pw, ph);
    finally
      Scaled.Free;
    end;

    // Podglad 100%: wymiary jak nawigator, fragment 1:1 pikseli wyniku.
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;
    Dlg.FZoomW := Min(pw, Bitmap.Width);
    Dlg.FZoomH := Min(ph, Bitmap.Height);
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(Dlg.FZoomW, Dlg.FZoomH);
    Dlg.FZoomX := (Bitmap.Width - Dlg.FZoomW) div 2;
    Dlg.FZoomY := (Bitmap.Height - Dlg.FZoomH) div 2;
    // Tylko wymiary podgladow; polozenie wszystkiego liczy RefitButtons
    // (LayoutDualPreview) przy pokazaniu okna, zmianie czcionki i jezyka.
    Dlg.pboxPreview.Width := Dlg.FNavW;
    Dlg.pboxPreview.Height := Dlg.FNavH;
    Dlg.pboxZoom.Width := Dlg.FZoomW;
    Dlg.pboxZoom.Height := Dlg.FZoomH;

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'RELIEF';
      gMacroPending.Params := IntToStr(Dlg.tbDepth.Position) + '|'
        + IntToStr(Dlg.cbMaterial.ItemIndex);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TReliefDlg }

procedure TReliefDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := Low(cReliefMaterials) to High(cReliefMaterials) do
    cbMaterial.Items.Add(ReliefMaterialName(I));
  cbMaterial.ItemIndex := 0;
  tbDepth.Min := 1;
  tbDepth.Max := 100;
  tbDepth.Position := 35;
  lblDepthValue.Caption := IntToStr(tbDepth.Position);
end;

procedure TReliefDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

// Lista Material zaraz za napisem, szerokosc z najdluzszej nazwy materialu we
// wszystkich 9 jezykach (TAllLanguages) + strzalka - okno nie zmienia sie po
// przelaczeniu jezyka. Wolane z RefitButtons przed ukladem (po tlumaczeniu okna
// i zmianie czcionki - wtedy napis „Material:” ma juz docelowa szerokosc).
procedure TReliefDlg.FitMaterialList;
var
  I, MaxW: Integer;
  S: string;
begin
  Canvas.Font := cbMaterial.Font;
  MaxW := 0;
  for I := Low(cReliefMaterials) to High(cReliefMaterials) do
    for S in TAllLanguages(cReliefMaterials[I]) do
      MaxW := Max(MaxW, Canvas.TextWidth(S));
  cbMaterial.Left := lblMaterial.Left + lblMaterial.Width + CtrlGap;
  cbMaterial.Width := MaxW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 2;
end;

// Uklad wg reguly okien z dwoma podgladami (2026-12-19): Material (napis
// i lista) jako pierwsza komorka, nad suwakiem Glebokosc; przy zdjeciu
// poziomym obie pod podgladami, inaczej kolumna z lewej i podglady z prawej.
// Szerokosc listy z FitMaterialList (wszystkie jezyki). Przed pokazaniem
// okna podglady nie maja wymiarow - wtedy tylko para OK/Anuluj.
procedure TReliefDlg.RefitButtons;
begin
  inherited;
  FitMaterialList;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblDepth],
    [tbDepth],
    [lblDepthValue],
    btnOK, btnCancel, [DualCell(lblMaterial, cbMaterial)], 1);
end;

// Pozycja ramki podgladu 100% w pikselach nawigatora.
function TReliefDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FNavW / FSourceBmp.Width;
  Sy := FNavH / FSourceBmp.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FNavW, Round((FZoomX + FZoomW) * Sx));
  Result.Bottom := Min(FNavH, Round((FZoomY + FZoomH) * Sy));
end;

procedure TReliefDlg.RebuildZoom(X, Y: Integer);
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  X := EnsureRange(X, 0, Max(0, FSourceBmp.Width - FZoomW));
  Y := EnsureRange(Y, 0, Max(0, FSourceBmp.Height - FZoomH));
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  FZoomX := X;
  FZoomY := Y;
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

// Fragment 1:1 wyniku: wycinek pelnego obrazu z marginesem 2 px (wygladzanie
// 3x3 i gradient siegaja po 1 px kazdy), przy metalach MetalMargin, ReliefCore z polozeniem wycinka,
// potem wnetrze bez marginesu do FZoomBmp. Wynik = ten sam fragment po OK.
procedure TReliefDlg.RenderFragment;
var
  R: TRect;
  Crop: TBitmap;
  M: Integer;
  RefSide: Double;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  RefSide := EffectMinSide(FSourceBmp.Width, FSourceBmp.Height);
  M := 2;
  if IsMetal(cbMaterial.ItemIndex) then
    M := MetalMargin(RefSide);
  R := Rect(Max(0, FZoomX - M), Max(0, FZoomY - M),
    Min(FSourceBmp.Width, FZoomX + FZoomW + M),
    Min(FSourceBmp.Height, FZoomY + FZoomH + M));
  Crop := TBitmap.Create;
  try
    Crop.PixelFormat := pf24bit;
    Crop.SetSize(R.Right - R.Left, R.Bottom - R.Top);
    Crop.Canvas.CopyRect(Rect(0, 0, Crop.Width, Crop.Height), FSourceBmp.Canvas, R);
    ReliefCore(Crop, tbDepth.Position, cbMaterial.ItemIndex,
      R.Left + EffectOrgX(FSourceBmp.Width), R.Top + EffectOrgY(FSourceBmp.Height),
      RefSide);
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, FZoomW, FZoomH), Crop.Canvas,
      Rect(FZoomX - R.Left, FZoomY - R.Top, FZoomX - R.Left + FZoomW,
        FZoomY - R.Top + FZoomH));
  finally
    Crop.Free;
  end;
end;

procedure TReliefDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if (FSourceBmp = nil) or (FNavW = 0) or (FNavH = 0) then Exit;
  RebuildZoom(Round(X * FSourceBmp.Width / FNavW) - FZoomW div 2,
    Round(Y * FSourceBmp.Height / FNavH) - FZoomH div 2);
end;

procedure TReliefDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
    if Assigned(FZoomBmp) then
      DrawZoomBitmap(pboxZoom.Canvas,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY),
        FZoomW, FZoomH, chkZoom2.Checked);
  end;
end;

procedure TReliefDlg.cbMaterialChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TReliefDlg.tbDepthChange(Sender: TObject);
begin
  lblDepthValue.Caption := IntToStr(tbDepth.Position);
  ApplyPreview;
end;

procedure TReliefDlg.ApplyPreview;
begin
  FWorkingPreview.Assign(FOriginalPreview);
  DoRelief(FWorkingPreview, tbDepth.Position, cbMaterial.ItemIndex);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TReliefDlg.ApplyFull;
begin
  DoRelief(FSourceBmp, tbDepth.Position, cbMaterial.ItemIndex);
end;

// Nawigator (pboxPreview ma wymiary miniatury) z ramka fragmentu podgladu 100%.
procedure TReliefDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
    if (FSourceBmp <> nil) and (FZoomW > 0) and (FZoomH > 0) then
    begin
      R := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(R);
      Pen.Color := clWhite;
      FrameRect(Rect(R.Left - 1, R.Top - 1, R.Right + 1, R.Bottom + 1));
      Brush.Style := bsSolid;
    end;
  end;
end;

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TReliefDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
