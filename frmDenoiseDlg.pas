unit frmDenoiseDlg;

// Redukcja szumu (2026-12-07). Cztery rodzaje szumu, kazdy osobnym suwakiem:
// - szum jasnosci: non-local means kanalu Y - piksel usredniany z pikselami
//   o podobnym otoczeniu, faktura i krawedzie zostaja;
// - szum kolorow: filtr prowadzony (guided filter) Cb/Cr z przewodnikiem Y,
//   wiekszy promien - kolorowe plamki znikaja, kolor nie wylewa sie poza
//   krawedzie jasnosci; zmiana koloru ograniczona do poziomu szumu, wiec
//   male nasycone szczegoly nie blakna;
// - szczegoly: czesc usunietej roznicy jasnosci wraca do obrazu;
// - bloki JPEG: wygladzanie tylko na granicach blokow 8x8 i tylko tam, gdzie
//   po obu stronach jest plasko (prawdziwa krawedz zostaje);
// - gorace piksele: pojedynczy piksel kanalu jasniejszy/ciemniejszy od
//   wszystkich 8 sasiadow o duzy prog -> mediana sasiadow.
// Filtry liczone pasami wierszy (malo pamieci przy duzych zdjeciach,
// wersja 32-bitowa).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar;

type
  TDenoiseParams = record
    Lum: Integer;       // szum jasnosci 0..100
    Chroma: Integer;    // szum kolorow 0..100
    Detail: Integer;    // szczegoly 0..100
    Jpeg: Integer;      // bloki JPEG 0..100
    HotPixels: Boolean; // usun gorace piksele
  end;

  TDenoiseDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    lblPreset: TLabel;
    cmbPreset: TComboBox;
    lblLum: TLabel;
    tbLum: TTrackBar;
    lblLumVal: TLabel;
    lblChroma: TLabel;
    tbChroma: TTrackBar;
    lblChromaVal: TLabel;
    lblDetail: TLabel;
    tbDetail: TTrackBar;
    lblDetailVal: TLabel;
    lblJpeg: TLabel;
    tbJpeg: TTrackBar;
    lblJpegVal: TLabel;
    chkHot: TCheckBox;
    chkZoom2: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure SliderChange(Sender: TObject);
    procedure chkHotClick(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure cmbPresetChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FNavW, FNavH: Integer;
    FZoomW, FZoomH: Integer;
    FZoomX, FZoomY: Integer;
    FZoomBmp: TBitmap;
    FZoomTimer: TTimer;
    FZoomDirty: Boolean;
    FUpdating: Boolean;
    FZoomFactor: Integer;   // 1 = podglad 100%, 2 = 200% (pole chkZoom2)
    function ZoomSrcW: Integer;
    function ZoomSrcH: Integer;
    function CurParams: TDenoiseParams;
    procedure ApplyPreset(Index: Integer);
    procedure UpdateReadouts;
    procedure LayoutControls;
    procedure ApplyPreview;
    procedure RenderFragment;
    procedure RebuildZoom(X, Y: Integer);
    procedure ZoomTimerTick(Sender: TObject);
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
  public
    procedure RefitButtons; override;
  end;

function ShowDenoiseDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoDenoise(Bitmap: TBitmap; const Prm: TDenoiseParams);
// Scale < 1 = podglad pomniejszony (promienie w skali, bez blokow JPEG);
// OffX/OffY = polozenie lewego gornego rogu Bitmap w calym zdjeciu (siatka 8x8).
procedure DoDenoiseEx(Bitmap: TBitmap; const Prm: TDenoiseParams;
  Scale: Double; OffX, OffY: Integer);
// odtwarzanie makra
procedure DoDenoiseValues(Bitmap: TBitmap; Lum, Chroma, Detail, Jpeg: Integer;
  HotPixels: Boolean);

implementation

uses
  uMacros, uEffectScale, uI18n, uPreviewFit;

{$R *.dfm}

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  PByteRow = ^TByteRow;
  TByteRow = array[0..MaxInt - 1] of Byte;

  TSingleArr = array of Single;

const
  // gotowe ustawienia (kolejnosc jak w cmbPreset; trzecia pozycja = Wlasne)
  cPresetNight = 0;
  cPresetPhone = 1;
  cPresetCustom = 2;
  cPresetValues: array[0..1, 0..3] of Integer = (
    // dobrane 2026-12-07 na nocnym zdjeciu uzytkownika (sylwetki za szyba):
    // przy 60/70 twarze i kolory znikaly, 20/30 zostawia je, a plamki
    // szumu usuwa
    (20, 30, 40, 0),    // zdjecie nocne
    (25, 30, 50, 50));  // stare zdjecie z telefonu
  cPresetHot: array[0..1] of Boolean = (True, False);

  cHotThreshold = 48;   // o ile piksel musi odstawac od wszystkich sasiadow
  cStripRows = 256;     // wysokosc pasa (filtry liczone pasami wierszy)
  cPatchR = 1;          // latka non-local means 3x3

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

// ---------------------------------------------------------------------------
// Gorace piksele: wiersz Y oceniany na kopii oryginalu (Prev/Cur/Next), zmiany
// zapisywane do bitmapy.
procedure HotPixelPass(Bitmap: TBitmap);
var
  W, H, X, Y, C, I, J, K, V, Mx, Mn, Tmp: Integer;
  RowLen: Integer;
  BufPrev, BufCur, BufNext, BufSwap: TBytes;
  Dst: PByteRow;
  Nb: array[0..7] of Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W < 3) or (H < 3) then Exit;
  RowLen := W * 3;
  SetLength(BufPrev, RowLen);
  SetLength(BufCur, RowLen);
  SetLength(BufNext, RowLen);
  Move(Bitmap.ScanLine[0]^, BufPrev[0], RowLen);
  Move(Bitmap.ScanLine[1]^, BufCur[0], RowLen);
  for Y := 1 to H - 2 do
  begin
    Move(Bitmap.ScanLine[Y + 1]^, BufNext[0], RowLen);
    Dst := Bitmap.ScanLine[Y];
    for X := 1 to W - 2 do
      for C := 0 to 2 do
      begin
        I := X * 3 + C;
        Nb[0] := BufPrev[I - 3]; Nb[1] := BufPrev[I]; Nb[2] := BufPrev[I + 3];
        Nb[3] := BufCur[I - 3];                       Nb[4] := BufCur[I + 3];
        Nb[5] := BufNext[I - 3]; Nb[6] := BufNext[I]; Nb[7] := BufNext[I + 3];
        Mx := Nb[0];
        Mn := Nb[0];
        for J := 1 to 7 do
        begin
          if Nb[J] > Mx then Mx := Nb[J];
          if Nb[J] < Mn then Mn := Nb[J];
        end;
        V := BufCur[I];
        if (V > Mx + cHotThreshold) or (V + cHotThreshold < Mn) then
        begin
          // mediana 8 sasiadow = srednia 4. i 5. po posortowaniu
          for J := 1 to 7 do
          begin
            Tmp := Nb[J];
            K := J - 1;
            while (K >= 0) and (Nb[K] > Tmp) do
            begin
              Nb[K + 1] := Nb[K];
              Dec(K);
            end;
            Nb[K + 1] := Tmp;
          end;
          Dst[I] := Byte((Nb[3] + Nb[4] + 1) div 2);
        end;
      end;
    BufSwap := BufPrev;
    BufPrev := BufCur;
    BufCur := BufNext;
    BufNext := BufSwap;
  end;
end;

// ---------------------------------------------------------------------------
// Bloki JPEG: granica miedzy pikselami p0|q0, po dwa piksele z kazdej strony.
// Wygladzane tylko male skoki przy plaskich bokach (jak filtr H.264).
procedure DeblockFour(var P1, P0, Q0, Q1: Byte; Alpha, Beta, S: Double); inline;
var
  D, Dl: Double;
begin
  D := Q0 - P0;
  if (D = 0) or (Abs(D) >= Alpha) then Exit;
  if (Abs(P1 - P0) >= Beta) or (Abs(Q1 - Q0) >= Beta) then Exit;
  Dl := D * S;
  P1 := ClampByte(Round(P1 + Dl * 0.125));
  P0 := ClampByte(Round(P0 + Dl * 0.375));
  Q0 := ClampByte(Round(Q0 - Dl * 0.375));
  Q1 := ClampByte(Round(Q1 - Dl * 0.125));
end;

procedure JpegDeblockPass(Bitmap: TBitmap; Strength, OffX, OffY: Integer);
var
  W, H, X, Y, C, I: Integer;
  Alpha, Beta, S: Double;
  Row, R0, R1, R2, R3: PByteRow;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W < 4) or (H < 4) or (Strength <= 0) then Exit;
  S := Strength / 100.0;
  Alpha := 3.0 + Strength * 0.22;
  Beta := Alpha * 0.5 + 1.0;
  // granice pionowe: kolumna X zaczyna blok, gdy (X + OffX) mod 8 = 0
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 2 to W - 2 do
      if (X + OffX) mod 8 = 0 then
        for C := 0 to 2 do
        begin
          I := X * 3 + C;
          DeblockFour(Row[I - 6], Row[I - 3], Row[I], Row[I + 3], Alpha, Beta, S);
        end;
  end;
  // granice poziome
  for Y := 2 to H - 2 do
    if (Y + OffY) mod 8 = 0 then
    begin
      R0 := Bitmap.ScanLine[Y - 2];
      R1 := Bitmap.ScanLine[Y - 1];
      R2 := Bitmap.ScanLine[Y];
      R3 := Bitmap.ScanLine[Y + 1];
      for I := 0 to W * 3 - 1 do
        DeblockFour(R0[I], R1[I], R2[I], R3[I], Alpha, Beta, S);
    end;
end;

// ---------------------------------------------------------------------------
// Srednia w oknie (2R+1)^2, przy brzegach okno przyciete (dzielone przez
// faktyczna liczbe pikseli). Rozdzielnie: wiersze, potem kolumny sumami.
procedure BoxMean(const Src: TSingleArr; var Dst: TSingleArr; W, H, R: Integer;
  var Tmp: TSingleArr; var ColSum: TArray<Double>);
var
  X, Y, Base, Lo, Hi, Cnt: Integer;
  S, Inv: Double;
begin
  for Y := 0 to H - 1 do
  begin
    Base := Y * W;
    S := 0;
    for X := 0 to Min(R, W - 1) do
      S := S + Src[Base + X];
    for X := 0 to W - 1 do
    begin
      Lo := X - R;
      Hi := X + R;
      Cnt := Min(Hi, W - 1) - Max(Lo, 0) + 1;
      Tmp[Base + X] := S / Cnt;
      if Hi + 1 <= W - 1 then S := S + Src[Base + Hi + 1];
      if Lo >= 0 then S := S - Src[Base + Lo];
    end;
  end;
  for X := 0 to W - 1 do
    ColSum[X] := 0;
  for Y := 0 to Min(R, H - 1) do
  begin
    Base := Y * W;
    for X := 0 to W - 1 do
      ColSum[X] := ColSum[X] + Tmp[Base + X];
  end;
  for Y := 0 to H - 1 do
  begin
    Cnt := Min(Y + R, H - 1) - Max(Y - R, 0) + 1;
    Inv := 1.0 / Cnt;
    Base := Y * W;
    for X := 0 to W - 1 do
      Dst[Base + X] := ColSum[X] * Inv;
    if Y + R + 1 <= H - 1 then
    begin
      Base := (Y + R + 1) * W;
      for X := 0 to W - 1 do
        ColSum[X] := ColSum[X] + Tmp[Base + X];
    end;
    if Y - R >= 0 then
    begin
      Base := (Y - R) * W;
      for X := 0 to W - 1 do
        ColSum[X] := ColSum[X] - Tmp[Base + X];
    end;
  end;
end;

type
  // bufory jednego pasa (wspolne dla calego przebiegu)
  TDenoiseWork = record
    W, N: Integer;
    Yc, Cb, Cr, Yf: TSingleArr;
    MI, VarI, A, B, T1, T2, Tmp: TSingleArr;
    ColSum: TArray<Double>;
    Yi, AccW, AccV: TArray<Integer>;   // non-local means
    procedure Alloc(AW, AN: Integer);
  end;

procedure TDenoiseWork.Alloc(AW, AN: Integer);
var
  Cnt: Integer;
begin
  W := AW;
  N := AN;
  Cnt := AW * AN;
  if Length(Yc) < Cnt then
  begin
    SetLength(Yc, Cnt); SetLength(Cb, Cnt); SetLength(Cr, Cnt); SetLength(Yf, Cnt);
    SetLength(MI, Cnt); SetLength(VarI, Cnt); SetLength(A, Cnt); SetLength(B, Cnt);
    SetLength(T1, Cnt); SetLength(T2, Cnt); SetLength(Tmp, Cnt);
    SetLength(Yi, Cnt); SetLength(AccW, Cnt); SetLength(AccV, Cnt);
  end;
  if Length(ColSum) < AW then
    SetLength(ColSum, AW);
end;

// Szum jasnosci: non-local means (Buades i in. 2005). Piksel jest srednia
// pikseli z okna (2S+1)^2, a waga zalezy od podobienstwa ich otoczen (latki
// 3x3), nie od odleglosci - faktura i drobne krawedzie zostaja.
// Szybka wersja (Darbon i in. 2008): dla kazdego przesuniecia d kwadraty
// roznic, sumy w latce przez sumy wierszy (3 wiersze w buforze), waga pary
// (x, x+d) dodana obu pikselom naraz (para symetryczna - liczone pol okna).
// Wszystko na liczbach calkowitych: jasnosc 0..255, suma latki = indeks
// tablicy wag (waga 0..256), sumy wag i wartosci w Integer.
// Waga = exp(-max(P/9 - 2*Sigma^2, 0) / h^2), h = 0.5*Sigma.
procedure FilterLuma(var Wk: TDenoiseWork; S: Integer; Sigma, DetailK: Double);
const
  cWOne = 256;
var
  W, N, Cnt, DX, DY, X, Y, R, K, K2, Base, Base2, XLo, XHi, PCut, P, Wt, Li,
    Diff: Integer;
  TwoS2, InvH2, Xv, Q: Double;
  WLut: TArray<Integer>;
  H0, H1, H2, HT: TArray<Integer>;
  DRow: TArray<Integer>;
begin
  W := Wk.W;
  N := Wk.N;
  Cnt := W * N;
  if (W < 3) or (N < 3) then
  begin
    Move(Wk.Yc[0], Wk.Yf[0], Cnt * SizeOf(Single));
    Exit;
  end;
  TwoS2 := 2.0 * Sigma * Sigma;
  InvH2 := 1.0 / Max(0.25, Sqr(0.5 * Sigma));
  // tablica wag po sumie latki; dalej niz exp(-6.24) waga = 0
  PCut := Trunc(9.0 * (TwoS2 + 6.24 / InvH2));
  SetLength(WLut, PCut + 1);
  for Li := 0 to PCut do
  begin
    Xv := (Li / 9.0 - TwoS2) * InvH2;
    if Xv <= 0 then
      WLut[Li] := cWOne
    else
      WLut[Li] := Round(cWOne * Exp(-Xv));
  end;
  for K := 0 to Cnt - 1 do
  begin
    Wk.Yi[K] := EnsureRange(Round(Wk.Yc[K]), 0, 255);
    Wk.AccW[K] := cWOne;                 // wlasny piksel
    Wk.AccV[K] := cWOne * Wk.Yi[K];
  end;
  SetLength(H0, W);
  SetLength(H1, W);
  SetLength(H2, W);
  SetLength(DRow, W);
  for DY := 0 to S do
    for DX := -S to S do
    begin
      if (DY = 0) and (DX <= 0) then Continue;
      XLo := Max(0, -DX);              // x i x+d w pasie
      XHi := Min(W - 1, W - 1 - DX);
      if XHi - XLo < 2 then Continue;
      // wiersze R = 0..N-1-DY; latka liczona dla srodka Y = R-1
      for R := 0 to N - 1 - DY do
      begin
        Base := R * W;
        Base2 := (R + DY) * W + DX;
        for X := XLo to XHi do
        begin
          Diff := Wk.Yi[Base + X] - Wk.Yi[Base2 + X];
          DRow[X] := Diff * Diff;
        end;
        // H0 <- H1 <- H2 <- nowy wiersz sum poziomych
        HT := H0; H0 := H1; H1 := H2; H2 := HT;
        for X := XLo + 1 to XHi - 1 do
          H2[X] := DRow[X - 1] + DRow[X] + DRow[X + 1];
        if R < 2 then Continue;
        Y := R - 1;
        Base := Y * W;
        for X := XLo + 1 to XHi - 1 do
        begin
          P := H0[X] + H1[X] + H2[X];
          if P > PCut then Continue;
          Wt := WLut[P];
          if Wt = 0 then Continue;
          K := Base + X;
          K2 := K + DY * W + DX;
          Inc(Wk.AccW[K], Wt);
          Inc(Wk.AccV[K], Wt * Wk.Yi[K2]);
          Inc(Wk.AccW[K2], Wt);
          Inc(Wk.AccV[K2], Wt * Wk.Yi[K]);
        end;
      end;
    end;
  for K := 0 to Cnt - 1 do
  begin
    // wynik z ulamkiem oryginalu (Yi to zaokraglone Yc)
    Q := Wk.AccV[K] / Wk.AccW[K] + (Wk.Yc[K] - Wk.Yi[K]);
    Wk.Yf[K] := Q + (Wk.Yc[K] - Q) * DetailK;
  end;
end;

// Szum kolorow: filtr prowadzony kanalu Ch z przewodnikiem Yf (MI/VarI
// przewodnika liczone raz w PrepareGuide), wynik zmieszany z oryginalem (Mix).
procedure PrepareGuide(var Wk: TDenoiseWork; R: Integer);
var
  K, Cnt: Integer;
  M: Double;
begin
  Cnt := Wk.W * Wk.N;
  BoxMean(Wk.Yf, Wk.MI, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  for K := 0 to Cnt - 1 do
    Wk.T1[K] := Wk.Yf[K] * Wk.Yf[K];
  BoxMean(Wk.T1, Wk.VarI, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  for K := 0 to Cnt - 1 do
  begin
    M := Wk.MI[K];
    Wk.VarI[K] := Wk.VarI[K] - M * M;
    if Wk.VarI[K] < 0 then Wk.VarI[K] := 0;
  end;
end;

procedure FilterChroma(var Wk: TDenoiseWork; var Ch: TSingleArr; R: Integer;
  Eps, Mix, Lim: Double);
var
  K, Cnt: Integer;
  MP, Cov, Ak, Q, D: Double;
begin
  Cnt := Wk.W * Wk.N;
  // A = srednia kanalu, B = srednia (przewodnik * kanal)
  BoxMean(Ch, Wk.A, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  for K := 0 to Cnt - 1 do
    Wk.T1[K] := Wk.Yf[K] * Ch[K];
  BoxMean(Wk.T1, Wk.B, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  for K := 0 to Cnt - 1 do
  begin
    MP := Wk.A[K];
    Cov := Wk.B[K] - Wk.MI[K] * MP;
    Ak := Cov / (Wk.VarI[K] + Eps);
    Wk.A[K] := Ak;
    Wk.B[K] := MP - Ak * Wk.MI[K];
  end;
  BoxMean(Wk.A, Wk.T1, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  BoxMean(Wk.B, Wk.T2, Wk.W, Wk.N, R, Wk.Tmp, Wk.ColSum);
  for K := 0 to Cnt - 1 do
  begin
    Q := Wk.T1[K] * Wk.Yf[K] + Wk.T2[K];
    // zmiana koloru najwyzej o poziom szumu (Lim): plamki szumu sa slabsze
    // i znikaja, prawdziwy nasycony szczegol (swiatla, kwiaty, napisy)
    // odstaje bardziej i zostaje - bez tego male kolorowe miejsca bladly
    D := (Q - Ch[K]) * Mix;
    if D > Lim then D := Lim
    else if D < -Lim then D := -Lim;
    Ch[K] := Ch[K] + D;
  end;
end;

procedure DoDenoiseEx(Bitmap: TBitmap; const Prm: TDenoiseParams;
  Scale: Double; OffX, OffY: Integer);
var
  W, H, SL, RC, Mg, Y0, Y1, RA, RB, X, Y, K, PendY0, PendRows: Integer;
  EpsC, DetailK, TC, Sigma, LimC: Double;
  Rw: PRGBTripleArray;
  Wk: TDenoiseWork;
  Pend: TBytes;
  PendRow: PByteRow;
  Rv, Gv, Bv, Yv, CbV, CrV: Double;

  procedure FlushPending;
  var
    PY: Integer;
  begin
    for PY := 0 to PendRows - 1 do
      Move(Pend[PY * W * 3], Bitmap.ScanLine[PendY0 + PY]^, W * 3);
    PendRows := 0;
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;

  if Prm.HotPixels then
    HotPixelPass(Bitmap);
  // bloki JPEG widac tylko w skali 1:1 - na pomniejszonym podgladzie siatki
  // 8x8 nie ma, wygladzanie trafialoby w przypadkowe miejsca
  if (Prm.Jpeg > 0) and (Scale >= 0.999) then
    JpegDeblockPass(Bitmap, Prm.Jpeg, OffX, OffY);
  if (Prm.Lum <= 0) and (Prm.Chroma <= 0) then Exit;

  // non-local means: okno szukania (2S+1)^2, latka 3x3
  SL := 3 + Prm.Lum div 50;       // 3..5
  RC := 2 + Prm.Chroma div 16;    // 2..8
  if Scale < 0.999 then
  begin
    SL := Max(1, Round(SL * Scale));
    RC := Max(1, Round(RC * Scale));
  end;
  Sigma := 1.0 + Prm.Lum * 0.22;  // odchylenie szumu w skali 0..255
  DetailK := Prm.Detail / 100.0 * 0.7;
  EpsC := Sqr(2.0 + Prm.Chroma * 0.15);
  TC := Min(1.0, Prm.Chroma / 30.0);
  LimC := 3.0 + Prm.Chroma * 0.12; // najwieksza zmiana Cb/Cr (skala +-128)

  // zasieg filtru: luma SL + latka, chroma (przewodnik juz odszumiony) + 2*RC
  Mg := SL + cPatchR + 2 * RC + 2;
  SetLength(Pend, W * 3 * cStripRows);
  PendRows := 0;
  PendY0 := 0;
  Y0 := 0;
  while Y0 < H do
  begin
    Y1 := Min(H, Y0 + cStripRows);
    RA := Max(0, Y0 - Mg);
    RB := Min(H, Y1 + Mg);
    Wk.Alloc(W, RB - RA);

    // odczyt pasa (wiersze poprzedniego pasa jeszcze oryginalne - wynik czeka
    // w Pend), potem zapis poprzedniego wyniku
    for Y := RA to RB - 1 do
    begin
      Rw := Bitmap.ScanLine[Y];
      K := (Y - RA) * W;
      for X := 0 to W - 1 do
      begin
        Rv := Rw[X].R; Gv := Rw[X].G; Bv := Rw[X].B;
        Wk.Yc[K + X] := 0.299 * Rv + 0.587 * Gv + 0.114 * Bv;
        Wk.Cb[K + X] := -0.168736 * Rv - 0.331264 * Gv + 0.5 * Bv;
        Wk.Cr[K + X] := 0.5 * Rv - 0.418688 * Gv - 0.081312 * Bv;
      end;
    end;
    FlushPending;

    if Prm.Lum > 0 then
      FilterLuma(Wk, SL, Sigma, DetailK)
    else
      Move(Wk.Yc[0], Wk.Yf[0], W * Wk.N * SizeOf(Single));
    if Prm.Chroma > 0 then
    begin
      PrepareGuide(Wk, RC);
      FilterChroma(Wk, Wk.Cb, RC, EpsC, TC, LimC);
      FilterChroma(Wk, Wk.Cr, RC, EpsC, TC, LimC);
    end;

    PendY0 := Y0;
    PendRows := Y1 - Y0;
    for Y := Y0 to Y1 - 1 do
    begin
      PendRow := @Pend[(Y - Y0) * W * 3];
      K := (Y - RA) * W;
      for X := 0 to W - 1 do
      begin
        Yv := Wk.Yf[K + X];
        CbV := Wk.Cb[K + X];
        CrV := Wk.Cr[K + X];
        PendRow[X * 3] := ClampByte(Round(Yv + 1.772 * CbV));
        PendRow[X * 3 + 1] := ClampByte(Round(Yv - 0.344136 * CbV - 0.714136 * CrV));
        PendRow[X * 3 + 2] := ClampByte(Round(Yv + 1.402 * CrV));
      end;
    end;
    Y0 := Y1;
  end;
  FlushPending;
end;

procedure DoDenoise(Bitmap: TBitmap; const Prm: TDenoiseParams);
begin
  DoDenoiseEx(Bitmap, Prm, 1.0, EffectOrgX(Bitmap.Width), EffectOrgY(Bitmap.Height));
end;

procedure DoDenoiseValues(Bitmap: TBitmap; Lum, Chroma, Detail, Jpeg: Integer;
  HotPixels: Boolean);
var
  Prm: TDenoiseParams;
begin
  Prm.Lum := EnsureRange(Lum, 0, 100);
  Prm.Chroma := EnsureRange(Chroma, 0, 100);
  Prm.Detail := EnsureRange(Detail, 0, 100);
  Prm.Jpeg := EnsureRange(Jpeg, 0, 100);
  Prm.HotPixels := HotPixels;
  DoDenoise(Bitmap, Prm);
end;

// ---------------------------------------------------------------------------

function ShowDenoiseDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TDenoiseDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
  Prm: TDenoiseParams;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := nil;
  try
    Dlg := TDenoiseDlg.Create(Application);
    Dlg.FSourceBmp := Bitmap;

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(pw, ph);
    SetStretchBltMode(Dlg.FOriginalPreview.Canvas.Handle, HALFTONE);
    Dlg.FOriginalPreview.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(pw, ph);

    // podglad 100%: te same wymiary co nawigator, fragment 1:1 oryginalu
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomX := (Bitmap.Width - pw) div 2;
    Dlg.FZoomY := (Bitmap.Height - ph) div 2;

    Dlg.LayoutControls;
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Prm := Dlg.CurParams;
      DoDenoise(Bitmap, Prm);
      gMacroPending.Code := 'DENOISE';
      gMacroPending.Params := IntToStr(Prm.Lum) + '|' + IntToStr(Prm.Chroma) + '|' +
        IntToStr(Prm.Detail) + '|' + IntToStr(Prm.Jpeg) + '|' + IntToStr(Ord(Prm.HotPixels));
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TDenoiseDlg }

procedure TDenoiseDlg.FormCreate(Sender: TObject);
begin
  // bufor ekranu formy - bez tego podglady migocza przy kazdej zmianie
  DoubleBuffered := True;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  FZoomFactor := 1;
  FUpdating := True;
  try
    cmbPreset.Items.Clear;
    cmbPreset.Items.Add(T('Night photo'));
    cmbPreset.Items.Add(T('Old phone photo'));
    cmbPreset.Items.Add(T('Custom'));
  finally
    FUpdating := False;
  end;
  ApplyPreset(cPresetNight);
end;

procedure TDenoiseDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

function TDenoiseDlg.CurParams: TDenoiseParams;
begin
  Result.Lum := tbLum.Position;
  Result.Chroma := tbChroma.Position;
  Result.Detail := tbDetail.Position;
  Result.Jpeg := tbJpeg.Position;
  Result.HotPixels := chkHot.Checked;
end;

procedure TDenoiseDlg.ApplyPreset(Index: Integer);
begin
  FUpdating := True;
  try
    cmbPreset.ItemIndex := Index;
    if (Index >= 0) and (Index < cPresetCustom) then
    begin
      tbLum.Position := cPresetValues[Index, 0];
      tbChroma.Position := cPresetValues[Index, 1];
      tbDetail.Position := cPresetValues[Index, 2];
      tbJpeg.Position := cPresetValues[Index, 3];
      chkHot.Checked := cPresetHot[Index];
    end;
  finally
    FUpdating := False;
  end;
  UpdateReadouts;
end;

procedure TDenoiseDlg.UpdateReadouts;
begin
  lblLumVal.Caption := IntToStr(tbLum.Position);
  lblChromaVal.Caption := IntToStr(tbChroma.Position);
  lblDetailVal.Caption := IntToStr(tbDetail.Position);
  lblJpegVal.Caption := IntToStr(tbJpeg.Position);
  // Szczegoly dzialaja tylko z odszumianiem jasnosci (FilterLuma)
  lblDetail.Enabled := tbLum.Position > 0;
  tbDetail.Enabled := lblDetail.Enabled;
  lblDetailVal.Enabled := lblDetail.Enabled;
end;

procedure TDenoiseDlg.SliderChange(Sender: TObject);
begin
  if FUpdating then Exit;
  cmbPreset.ItemIndex := cPresetCustom;
  UpdateReadouts;
  ApplyPreview;
end;

procedure TDenoiseDlg.chkHotClick(Sender: TObject);
begin
  if FUpdating then Exit;
  cmbPreset.ItemIndex := cPresetCustom;
  ApplyPreview;
end;

procedure TDenoiseDlg.cmbPresetChange(Sender: TObject);
begin
  if FUpdating or (cmbPreset.ItemIndex < 0) or
     (cmbPreset.ItemIndex >= cPresetCustom) then Exit;
  ApplyPreset(cmbPreset.ItemIndex);
  ApplyPreview;
end;

procedure TDenoiseDlg.RefitButtons;
begin
  inherited;
  LayoutControls;
end;

// Uklad: dwa podglady obok siebie, pod kazdym kolumna kontrolek tej samej
// szerokosci (lewa: gotowe ustawienia, jasnosc, kolory; prawa: 200%,
// szczegoly, bloki JPEG, gorace piksele). Odstepy z fontu, rozmiar okna z zawartosci.
procedure TDenoiseDlg.LayoutControls;
var
  G, M, ColW, ColX1, ColX2, Y0, YL, YR, ValW, MaxW, I, ChkW, CmbW: Integer;

  function PlaceRow(Lbl: TLabel; Tb: TTrackBar; Val: TLabel; X, Y: Integer): Integer;
  begin
    Lbl.Left := X;
    Lbl.Top := Y;
    Tb.Left := X;
    Tb.Top := Y + Lbl.Height + G div 2;
    Tb.Width := ColW - ValW;
    Val.Width := ValW;
    Val.Left := Tb.Left + Tb.Width;
    Val.Top := Tb.Top + (Tb.Height - Val.Height) div 2;
    Result := Tb.Top + Tb.Height + RowGap;
  end;

begin
  if (FNavW = 0) or (FNavH = 0) then Exit;
  G := CtrlGap;
  M := G * 2;
  ValW := Canvas.TextWidth('100') + G * 2;
  ChkW := GetSystemMetrics(SM_CXMENUCHECK) + G * 2;
  MaxW := 0;
  for I := 0 to cmbPreset.Items.Count - 1 do
    MaxW := Max(MaxW, Canvas.TextWidth(cmbPreset.Items[I]));
  CmbW := MaxW + GetSystemMetrics(SM_CXVSCROLL) + G * 4;

  // szerokosc kolumny: podglad albo kontrolki, co szersze - przy malym
  // wycinku (podglad kilkadziesiat px) kontrolki nie moga sie scisnac
  ColW := Max(FNavW, ValW + Canvas.TextWidth('W') * 12);
  ColW := Max(ColW, lblPreset.Width + G + CmbW);
  ColW := Max(ColW, Max(lblLum.Width, lblChroma.Width));
  ColW := Max(ColW, Max(lblDetail.Width, lblJpeg.Width));
  ColW := Max(ColW, Canvas.TextWidth(chkHot.Caption) + ChkW);
  ColW := Max(ColW, Canvas.TextWidth(chkZoom2.Caption) + ChkW);
  ColX1 := M;
  ColX2 := M + ColW + G * 2;
  // podglady wysrodkowane w swoich kolumnach
  pboxPreview.SetBounds(ColX1 + (ColW - FNavW) div 2, TitleBarGap + G, FNavW, FNavH);
  pboxZoom.SetBounds(ColX2 + (ColW - FZoomW) div 2, pboxPreview.Top, FZoomW, FZoomH);
  // pole 200% pod podgladem 100% (jak w pozostalych oknach z podgladem 100%)
  PlaceZoom2Check(Self, chkZoom2, pboxZoom);
  chkZoom2.Left := Min(chkZoom2.Left, ColX2 + ColW - chkZoom2.Width);
  Y0 := Max(pboxPreview.Top + FNavH, chkZoom2.Top + chkZoom2.Height) + RowGap * 2;

  // lewa kolumna: gotowe ustawienia (etykieta obok listy), jasnosc, kolory
  cmbPreset.Width := Min(ColW - lblPreset.Width - G, CmbW);
  cmbPreset.Left := ColX1 + lblPreset.Width + G;
  cmbPreset.Top := Y0;
  lblPreset.Left := ColX1;
  lblPreset.Top := Y0 + (cmbPreset.Height - lblPreset.Height) div 2;
  YL := cmbPreset.Top + cmbPreset.Height + RowGap;
  YL := PlaceRow(lblLum, tbLum, lblLumVal, ColX1, YL);
  YL := PlaceRow(lblChroma, tbChroma, lblChromaVal, ColX1, YL);

  // prawa kolumna: szczegoly, bloki JPEG, gorace piksele
  YR := cmbPreset.Top + cmbPreset.Height + RowGap;
  YR := PlaceRow(lblDetail, tbDetail, lblDetailVal, ColX2, YR);
  YR := PlaceRow(lblJpeg, tbJpeg, lblJpegVal, ColX2, YR);
  chkHot.Left := ColX2;
  chkHot.Top := YR;
  chkHot.Width := Min(ColW, Canvas.TextWidth(chkHot.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + G * 2);
  chkHot.Height := Max(chkHot.Height, Canvas.TextHeight('Wy') + 4);
  YR := chkHot.Top + chkHot.Height + RowGap;

  btnOK.Top := Max(YL, YR) + RowGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(G * 2, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TDenoiseDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) or (FSourceBmp = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoDenoiseEx(FWorkingPreview, CurParams, FNavW / FSourceBmp.Width,
    EffectOrgX(FSourceBmp.Width), EffectOrgY(FSourceBmp.Height));
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TDenoiseDlg.pboxPreviewPaint(Sender: TObject);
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
      // ramka obszaru podgladu 100%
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

function TDenoiseDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FNavW / FSourceBmp.Width;
  Sy := FNavH / FSourceBmp.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FNavW, Round((FZoomX + ZoomSrcW) * Sx));
  Result.Bottom := Min(FNavH, Round((FZoomY + ZoomSrcH) * Sy));
end;

procedure TDenoiseDlg.InvalidateNavRect(aRect: TRect);
var
  P: TWinControl;
begin
  P := pboxPreview.Parent;
  if (P = nil) or (P.Handle = 0) then Exit;
  InflateRect(aRect, 1, 1);
  if aRect.Left < 0 then aRect.Left := 0;
  if aRect.Top < 0 then aRect.Top := 0;
  if aRect.Right > FNavW then aRect.Right := FNavW;
  if aRect.Bottom > FNavH then aRect.Bottom := FNavH;
  OffsetRect(aRect, pboxPreview.Left, pboxPreview.Top);
  InvalidateRect(P.Handle, @aRect, False);
end;

procedure TDenoiseDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
  R, C, UR: TRect;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  MaxX := FSourceBmp.Width - ZoomSrcW;
  MaxY := FSourceBmp.Height - ZoomSrcH;
  if MaxX < 0 then MaxX := 0;
  if MaxY < 0 then MaxY := 0;
  if X < 0 then X := 0;
  if Y < 0 then Y := 0;
  if X > MaxX then X := MaxX;
  if Y > MaxY then Y := MaxY;
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  R := CursorRect;
  FZoomX := X;
  FZoomY := Y;
  // ramka rusza sie od razu, ciezki render 100% przez FZoomTimer
  C := CursorRect;
  UR := Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom));
  InvalidateNavRect(UR);
  FZoomDirty := True;
  if (FZoomTimer <> nil) and (not FZoomTimer.Enabled) then
    FZoomTimer.Enabled := True;
end;

// Podglad 100%: filtr korzysta z sasiedztwa, wiec fragment liczony z
// marginesem (wiekszym niz zasieg filtru), do podgladu idzie srodek.
// Siatka blokow JPEG liczona od rogu zdjecia (OffX/OffY).
procedure TDenoiseDlg.RenderFragment;
const
  cMargin = 32;
var
  X0, Y0, X1, Y1, CW, CH, RW, RH: Integer;
  SrcRegion: TBitmap;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  CW := Min(ZoomSrcW, FSourceBmp.Width - FZoomX);
  CH := Min(ZoomSrcH, FSourceBmp.Height - FZoomY);
  if (CW <= 0) or (CH <= 0) then Exit;
  X0 := Max(0, FZoomX - cMargin);
  Y0 := Max(0, FZoomY - cMargin);
  X1 := Min(FSourceBmp.Width, FZoomX + CW + cMargin);
  Y1 := Min(FSourceBmp.Height, FZoomY + CH + cMargin);
  RW := X1 - X0;
  RH := Y1 - Y0;
  SrcRegion := TBitmap.Create;
  try
    SrcRegion.PixelFormat := pf24bit;
    SrcRegion.SetSize(RW, RH);
    SrcRegion.Canvas.CopyRect(Rect(0, 0, RW, RH), FSourceBmp.Canvas,
      Rect(X0, Y0, X1, Y1));
    DoDenoiseEx(SrcRegion, CurParams, 1.0,
      EffectOrgX(FSourceBmp.Width) + X0, EffectOrgY(FSourceBmp.Height) + Y0);
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, CW, CH), SrcRegion.Canvas,
      Rect(FZoomX - X0, FZoomY - Y0, FZoomX - X0 + CW, FZoomY - Y0 + CH));
  finally
    SrcRegion.Free;
  end;
  FZoomDirty := False;
end;

procedure TDenoiseDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty and (FZoomBmp <> nil) then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

procedure TDenoiseDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  RebuildZoom(ImgX - ZoomSrcW div 2, ImgY - ZoomSrcH div 2);
end;

procedure TDenoiseDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
    if Assigned(FZoomBmp) then
    begin
      if FZoomFactor = 1 then
        Draw(0, 0, BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY))
      else
      begin
        // piksel na 2x2 piksele, bez wygladzania - szum i bloki JPEG widac
        // takie, jakie sa
        SetStretchBltMode(Handle, COLORONCOLOR);
        StretchBlt(Handle, 0, 0, ZoomSrcW * FZoomFactor, ZoomSrcH * FZoomFactor,
          BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY).Canvas.Handle,
          0, 0, ZoomSrcW, ZoomSrcH, SRCCOPY);
      end;
    end;
  end;
end;

// Fragment oryginalu pokazywany w prawym podgladzie (przy 200% polowa).
function TDenoiseDlg.ZoomSrcW: Integer;
begin
  Result := Max(1, FZoomW div FZoomFactor);
end;

function TDenoiseDlg.ZoomSrcH: Integer;
begin
  Result := Max(1, FZoomH div FZoomFactor);
end;

// 100% <-> 200%: srodek fragmentu zostaje w tym samym miejscu zdjecia.
procedure TDenoiseDlg.chkZoom2Click(Sender: TObject);
var
  CX, CY, MaxX, MaxY: Integer;
begin
  if (FSourceBmp = nil) or (FZoomBmp = nil) then Exit;
  CX := FZoomX + ZoomSrcW div 2;
  CY := FZoomY + ZoomSrcH div 2;
  if chkZoom2.Checked then FZoomFactor := 2 else FZoomFactor := 1;
  MaxX := Max(0, FSourceBmp.Width - ZoomSrcW);
  MaxY := Max(0, FSourceBmp.Height - ZoomSrcH);
  FZoomX := EnsureRange(CX - ZoomSrcW div 2, 0, MaxX);
  FZoomY := EnsureRange(CY - ZoomSrcH div 2, 0, MaxY);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
