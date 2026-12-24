unit frmCurvesDlg;

// Krzywe (2026-12-15): krzywa tonalna dla RGB i osobno dla kanalow R, G, B
// (jak Krzywe w Photoshopie / GIMP). Klikniecie dodaje punkt, przeciaganie
// go przesuwa, przeciagniecie poza pole albo dwuklik usuwa (konce zostaja).
// Krzywa przez punkty: interpolacja monotoniczna Fritscha-Carlsona - gladka,
// bez petli i przestrzeliwania miedzy punktami. Na obrazie najpierw krzywa
// RGB, potem krzywa kanalu; razem jedna tablica 256 wartosci na kanal.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

const
  cCurveMaxPts = 16;   // punkty na kanal razem z dwoma koncowymi

type
  TCurvePts = TArray<TPoint>;            // X = wejscie, Y = wyjscie (0..255), X rosnaco
  TCurveSet = array[0..3] of TCurvePts;  // 0 RGB, 1 czerwony, 2 zielony, 3 niebieski
  TCurveLUT = array[0..255] of Byte;

  TCurvesDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxCurve: TPaintBox;
    lblInOut: TLabel;
    rbRGB: TRadioButton;
    rbRed: TRadioButton;
    rbGreen: TRadioButton;
    rbBlue: TRadioButton;
    btnReset: TButton;
    chkClip: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxCurvePaint(Sender: TObject);
    procedure pboxCurveMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxCurveMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxCurveMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure rbChannelClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure chkClipClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FCurves: TCurveSet;
    FChan: Integer;          // edytowany kanal (indeks FCurves)
    FDrag: Integer;          // przeciagany punkt, -1 = brak
    FHist: array[0..3, 0..255] of Integer;   // histogram podgladu w tle krzywej
    procedure BuildHistogram;
    function GraphSize: Integer;
    function ValToPx(V: Integer): Integer;
    function PxToVal(P: Integer): Integer;
    function HitPoint(X, Y: Integer): Integer;
    procedure ShowReadout(X: Integer);
    procedure CurveChanged;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

function ShowCurvesDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoCurves(Bitmap: TBitmap; const C: TCurveSet);
function IdentityCurve: TCurvePts;
function IsIdentityCurve(const Pts: TCurvePts): Boolean;
procedure CurveLUT(const Pts: TCurvePts; out LUT: TCurveLUT);
// Parametry makra: kanaly RGB|R|G|B, w kanale punkty "x:y" po przecinku.
function CurvesParams(const C: TCurveSet): string;
function CurvesFromParams(const Params: string): TCurveSet;
// Wiersze panelu szczegolow kroku makra: tylko kanaly zmienione.
function CurvesMacroDetails(const Params: string): TArray<string>;

implementation

uses
  Winapi.GDIPAPI, Winapi.GDIPOBJ, Vcl.Themes, uI18n, uMacros, uEffectScale,
  uPrefs;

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

var
  // krzywe z ostatniego OK - okno otwiera sie z nimi do zamkniecia programu
  // (Anuluj ich nie zmienia; Resetuj z Shift zeruje wszystkie kanaly)
  gLastCurves: TCurveSet;
  gHaveLastCurves: Boolean = False;

function IdentityCurve: TCurvePts;
begin
  Result := [Point(0, 0), Point(255, 255)];
end;

function IsIdentityCurve(const Pts: TCurvePts): Boolean;
begin
  Result := (Length(Pts) = 2) and (Pts[0].X = 0) and (Pts[0].Y = 0) and
    (Pts[1].X = 255) and (Pts[1].Y = 255);
end;

// Interpolacja monotoniczna (Fritsch-Carlson, krzywa Hermite'a): miedzy
// punktami krzywa nie wychodzi poza ich wartosci; poza skrajnymi punktami
// wartosc skrajnego punktu (jak w Photoshopie).
procedure CurveLUT(const Pts: TCurvePts; out LUT: TCurveLUT);
var
  N, K, X: Integer;
  D, M: array of Double;
  A, B, S, Tt, H, T2, T3, V: Double;
begin
  N := Length(Pts);
  if N < 2 then
  begin
    for X := 0 to 255 do
      LUT[X] := X;
    Exit;
  end;
  SetLength(D, N - 1);
  SetLength(M, N);
  for K := 0 to N - 2 do
    D[K] := (Pts[K + 1].Y - Pts[K].Y) / (Pts[K + 1].X - Pts[K].X);
  M[0] := D[0];
  M[N - 1] := D[N - 2];
  for K := 1 to N - 2 do
    if D[K - 1] * D[K] <= 0 then
      M[K] := 0
    else
      M[K] := (D[K - 1] + D[K]) / 2;
  for K := 0 to N - 2 do
    if D[K] = 0 then
    begin
      M[K] := 0;
      M[K + 1] := 0;
    end
    else
    begin
      A := M[K] / D[K];
      B := M[K + 1] / D[K];
      S := A * A + B * B;
      if S > 9 then
      begin
        Tt := 3 / Sqrt(S);
        M[K] := Tt * A * D[K];
        M[K + 1] := Tt * B * D[K];
      end;
    end;
  K := 0;
  for X := 0 to 255 do
  begin
    if X <= Pts[0].X then
      V := Pts[0].Y
    else if X >= Pts[N - 1].X then
      V := Pts[N - 1].Y
    else
    begin
      while Pts[K + 1].X <= X do
        Inc(K);
      H := Pts[K + 1].X - Pts[K].X;
      Tt := (X - Pts[K].X) / H;
      T2 := Tt * Tt;
      T3 := T2 * Tt;
      V := (2 * T3 - 3 * T2 + 1) * Pts[K].Y + (T3 - 2 * T2 + Tt) * H * M[K] +
        (-2 * T3 + 3 * T2) * Pts[K + 1].Y + (T3 - T2) * H * M[K + 1];
    end;
    LUT[X] := EnsureRange(Round(V), 0, 255);
  end;
end;

procedure DoCurves(Bitmap: TBitmap; const C: TCurveSet);
var
  LM, L: TCurveLUT;
  LR, LG, LB: TCurveLUT;
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  // najpierw krzywa RGB, potem krzywa kanalu - zlozone w jedna tablice
  CurveLUT(C[0], LM);
  CurveLUT(C[1], L);
  for X := 0 to 255 do LR[X] := L[LM[X]];
  CurveLUT(C[2], L);
  for X := 0 to 255 do LG[X] := L[LM[X]];
  CurveLUT(C[3], L);
  for X := 0 to 255 do LB[X] := L[LM[X]];
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Row[X].R := LR[Row[X].R];
      Row[X].G := LG[Row[X].G];
      Row[X].B := LB[Row[X].B];
    end;
  end;
end;

function CurvesParams(const C: TCurveSet): string;
var
  I, K: Integer;
  S: string;
begin
  Result := '';
  for I := 0 to 3 do
  begin
    S := '';
    for K := 0 to High(C[I]) do
    begin
      if S <> '' then S := S + ',';
      S := S + IntToStr(C[I][K].X) + ':' + IntToStr(C[I][K].Y);
    end;
    if I > 0 then Result := Result + '|';
    Result := Result + S;
  end;
end;

// Kanal z tekstu "x:y,x:y,..."; bledny (za malo punktow, X nie rosnace,
// wartosci poza 0..255) - krzywa bez zmian.
function ParseCurve(const S: string): TCurvePts;
var
  Parts, XY: TArray<string>;
  K, Px, Py: Integer;
begin
  Result := nil;
  Parts := S.Split([',']);
  if (Length(Parts) < 2) or (Length(Parts) > cCurveMaxPts) then Exit(IdentityCurve);
  for K := 0 to High(Parts) do
  begin
    XY := Parts[K].Split([':']);
    if Length(XY) <> 2 then Exit(IdentityCurve);
    Px := StrToIntDef(Trim(XY[0]), -1);
    Py := StrToIntDef(Trim(XY[1]), -1);
    if (Px < 0) or (Px > 255) or (Py < 0) or (Py > 255) then Exit(IdentityCurve);
    if (K > 0) and (Px <= Result[K - 1].X) then Exit(IdentityCurve);
    Result := Result + [Point(Px, Py)];
  end;
end;

function CurvesFromParams(const Params: string): TCurveSet;
var
  P: TArray<string>;
  I: Integer;
begin
  P := Params.Split(['|']);
  for I := 0 to 3 do
    if I < Length(P) then
      Result[I] := ParseCurve(P[I])
    else
      Result[I] := IdentityCurve;
end;

function ChannelName(I: Integer): string;
begin
  case I of
    1: Result := T('Red');
    2: Result := T('Green');
    3: Result := T('Blue');
  else
    Result := 'RGB';
  end;
end;

function CurvesMacroDetails(const Params: string): TArray<string>;
var
  C: TCurveSet;
  I, K: Integer;
  S: string;
begin
  Result := nil;
  C := CurvesFromParams(Params);
  for I := 0 to 3 do
    if not IsIdentityCurve(C[I]) then
    begin
      S := '';
      for K := 0 to High(C[I]) do
      begin
        if S <> '' then S := S + ' ';
        S := S + '(' + IntToStr(C[I][K].X) + ', ' + IntToStr(C[I][K].Y) + ')';
      end;
      Result := Result + [ChannelName(I) + LabelColon + S];
    end;
end;

function ShowCurvesDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TCurvesDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
  I: Integer;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TCurvesDlg.Create(Application);
  try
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

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.BuildHistogram;
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      DoCurves(Bitmap, Dlg.FCurves);
      for I := 0 to 3 do
        gLastCurves[I] := Copy(Dlg.FCurves[I]);
      gHaveLastCurves := True;
      gMacroPending.Code := 'CURVES';
      gMacroPending.Params := CurvesParams(Dlg.FCurves);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TCurvesDlg }

procedure TCurvesDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to 3 do
    if gHaveLastCurves then
      FCurves[I] := Copy(gLastCurves[I])
    else
      FCurves[I] := IdentityCurve;
  FChan := 0;
  FDrag := -1;
  rbRGB.Caption := ChannelName(0);
  rbRGB.Checked := True;
  chkClip.Checked := Prefs.ShowClipping;
  pboxCurve.Cursor := crCross;
  pboxCurve.ControlStyle := pboxCurve.ControlStyle + [csOpaque];
  ShowReadout(-1);
end;

procedure TCurvesDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

// Histogram miniatury (RGB = srednia kanalow), tlo pola krzywej.
procedure TCurvesDlg.BuildHistogram;
var
  X, Y: Integer;
  Row: PRGBTripleArray;
begin
  FillChar(FHist, SizeOf(FHist), 0);
  if FOriginalPreview = nil then Exit;
  for Y := 0 to FOriginalPreview.Height - 1 do
  begin
    Row := FOriginalPreview.ScanLine[Y];
    for X := 0 to FOriginalPreview.Width - 1 do
    begin
      Inc(FHist[0, (Row[X].R + Row[X].G + Row[X].B) div 3]);
      Inc(FHist[1, Row[X].R]);
      Inc(FHist[2, Row[X].G]);
      Inc(FHist[3, Row[X].B]);
    end;
  end;
end;

function TCurvesDlg.GraphSize: Integer;
begin
  Result := Max(2, Min(pboxCurve.Width, pboxCurve.Height));
end;

function TCurvesDlg.ValToPx(V: Integer): Integer;
begin
  Result := Round(V * (GraphSize - 1) / 255);
end;

function TCurvesDlg.PxToVal(P: Integer): Integer;
begin
  Result := EnsureRange(Round(P * 255 / (GraphSize - 1)), 0, 255);
end;

// Punkt kanalu pod kursorem (w promieniu kilku pikseli), -1 = brak.
function TCurvesDlg.HitPoint(X, Y: Integer): Integer;
var
  K, R, Best, Dist, G: Integer;
begin
  Result := -1;
  G := GraphSize;
  R := Max(5, CtrlGap * 2);
  Best := MaxInt;
  for K := 0 to High(FCurves[FChan]) do
  begin
    Dist := Abs(X - ValToPx(FCurves[FChan][K].X)) +
      Abs(Y - (G - 1 - ValToPx(FCurves[FChan][K].Y)));
    if (Dist <= R * 2) and (Abs(X - ValToPx(FCurves[FChan][K].X)) <= R) and
      (Dist < Best) then
    begin
      Best := Dist;
      Result := K;
    end;
  end;
end;

// Odczyt pod polem: wejscie pod kursorem i wyjscie krzywej; X < 0 - zera.
procedure TCurvesDlg.ShowReadout(X: Integer);
var
  LUT: TCurveLUT;
  Vin, Vout: Integer;
begin
  Vin := 0;
  Vout := 0;
  if X >= 0 then
  begin
    Vin := PxToVal(X);
    CurveLUT(FCurves[FChan], LUT);
    Vout := LUT[Vin];
  end;
  lblInOut.Caption := T('Input') + LabelColon + IntToStr(Vin) + '    ' +
    T('Output') + LabelColon + IntToStr(Vout);
end;

procedure TCurvesDlg.CurveChanged;
begin
  pboxCurve.Invalidate;
  ApplyPreview;
end;

procedure TCurvesDlg.pboxCurveMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I, K, Vx, Vy: Integer;
  Pts: TCurvePts;
begin
  if Button <> mbLeft then Exit;
  I := HitPoint(X, Y);
  Pts := FCurves[FChan];
  if ssDouble in Shift then
  begin
    // dwuklik usuwa punkt; konce zostaja
    FDrag := -1;
    if (I > 0) and (I < High(Pts)) then
    begin
      Delete(FCurves[FChan], I, 1);
      CurveChanged;
    end;
    Exit;
  end;
  if I >= 0 then
  begin
    FDrag := I;
    Exit;
  end;
  if Length(Pts) >= cCurveMaxPts then Exit;
  Vx := PxToVal(X);
  Vy := 255 - PxToVal(Y);
  // nowy punkt tylko miedzy koncami i nie na X istniejacego punktu
  if (Vx <= Pts[0].X) or (Vx >= Pts[High(Pts)].X) then Exit;
  K := 1;
  while Pts[K].X < Vx do
    Inc(K);
  if Pts[K].X = Vx then Exit;
  Insert(Point(Vx, EnsureRange(Vy, 0, 255)), FCurves[FChan], K);
  FDrag := K;
  CurveChanged;
end;

procedure TCurvesDlg.pboxCurveMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  G, Mg, Vx, Vy, N: Integer;
begin
  G := GraphSize;
  if FDrag < 0 then
  begin
    if (X >= 0) and (X < G) then
      ShowReadout(X);
    Exit;
  end;
  N := Length(FCurves[FChan]);
  if FDrag >= N then
  begin
    FDrag := -1;
    Exit;
  end;
  // punkt wewnetrzny przeciagniety poza pole - usuniety
  Mg := Max(8, CtrlGap * 3);
  if (FDrag > 0) and (FDrag < N - 1) and
    ((X < -Mg) or (X > G - 1 + Mg) or (Y < -Mg) or (Y > G - 1 + Mg)) then
  begin
    Delete(FCurves[FChan], FDrag, 1);
    FDrag := -1;
    CurveChanged;
    Exit;
  end;
  Vx := PxToVal(EnsureRange(X, 0, G - 1));
  Vy := 255 - PxToVal(EnsureRange(Y, 0, G - 1));
  // X miedzy sasiadami (krzywa jest funkcja wejscia)
  if FDrag > 0 then
    Vx := Max(Vx, FCurves[FChan][FDrag - 1].X + 1);
  if FDrag < N - 1 then
    Vx := Min(Vx, FCurves[FChan][FDrag + 1].X - 1);
  if (FCurves[FChan][FDrag].X = Vx) and (FCurves[FChan][FDrag].Y = Vy) then Exit;
  FCurves[FChan][FDrag] := Point(Vx, Vy);
  ShowReadout(ValToPx(Vx));
  CurveChanged;
end;

procedure TCurvesDlg.pboxCurveMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDrag := -1;
end;

procedure TCurvesDlg.rbChannelClick(Sender: TObject);
begin
  FChan := EnsureRange(TRadioButton(Sender).Tag, 0, 3);
  FDrag := -1;
  pboxCurve.Invalidate;
end;

// Resetuj: krzywa wybranego kanalu; z Shift - wszystkie kanaly.
procedure TCurvesDlg.btnResetClick(Sender: TObject);
var
  I: Integer;
begin
  if GetKeyState(VK_SHIFT) < 0 then
    for I := 0 to 3 do
      FCurves[I] := IdentityCurve
  else
    FCurves[FChan] := IdentityCurve;
  FDrag := -1;
  CurveChanged;
end;

procedure TCurvesDlg.chkClipClick(Sender: TObject);
begin
  if Prefs.ShowClipping = chkClip.Checked then Exit;
  Prefs.ShowClipping := chkClip.Checked;
  SavePrefs;
  pboxPreview.Invalidate;
end;

procedure TCurvesDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoCurves(FWorkingPreview, FCurves);
  pboxPreview.Invalidate;
end;

// Kolor posredni A..B (Frac 0..1) - siatka i histogram w barwach motywu.
function MixColor(A, B: TColor; Frac: Double): TColor;
var
  CA, CB: Integer;
begin
  CA := ColorToRGB(A);
  CB := ColorToRGB(B);
  Result := RGB(
    Round(GetRValue(CA) + (GetRValue(CB) - GetRValue(CA)) * Frac),
    Round(GetGValue(CA) + (GetGValue(CB) - GetGValue(CA)) * Frac),
    Round(GetBValue(CA) + (GetBValue(CB) - GetBValue(CA)) * Frac));
end;

procedure TCurvesDlg.pboxCurvePaint(Sender: TObject);
const
  cChanColor: array[1..3] of TColor = ($002828DC, $0028A028, $00DC5A28);
var
  G, I, K, MaxH, Hs, Px, Py: Integer;
  Bg, Fg, CurveC: TColor;
  LUT: TCurveLUT;
  PtsF: array[0..255] of TGPPointF;
  CurveScale: Single;
  RGBc: Integer;
  Gfx: TGPGraphics;
  CurvePen: TGPPen;
begin
  G := GraphSize;
  Bg := StyleServices.GetSystemColor(clWindow);
  Fg := StyleServices.GetSystemColor(clWindowText);
  with pboxCurve.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := ThemeFace;
    FillRect(pboxCurve.ClientRect);
    Brush.Color := Bg;
    FillRect(Rect(0, 0, G, G));
    // histogram wybranego kanalu (blady)
    MaxH := 1;
    for I := 0 to 255 do
      MaxH := Max(MaxH, FHist[FChan, I]);
    Pen.Width := 1;
    Pen.Color := MixColor(Bg, Fg, 0.15);
    for Px := 0 to G - 1 do
    begin
      I := PxToVal(Px);
      Py := Round(FHist[FChan, I] / MaxH * (G - 1));
      if Py > 0 then
      begin
        MoveTo(Px, G - 1);
        LineTo(Px, G - 1 - Py);
      end;
    end;
    // siatka 4 x 4, przekatna, ramka
    Pen.Color := MixColor(Bg, Fg, 0.3);
    for I := 1 to 3 do
    begin
      MoveTo(ValToPx(I * 64), 0);
      LineTo(ValToPx(I * 64), G);
      MoveTo(0, G - 1 - ValToPx(I * 64));
      LineTo(G, G - 1 - ValToPx(I * 64));
    end;
    MoveTo(0, G - 1);
    LineTo(G - 1, 0);
    Pen.Color := MixColor(Bg, Fg, 0.5);
    Brush.Style := bsClear;
    Rectangle(0, 0, G, G);
    // krzywa
    if FChan = 0 then
      CurveC := Fg
    else
      CurveC := cChanColor[FChan];
    // GDI+ z wygladzaniem krawedzi i wspolrzedne ulamkowe: bez schodkow
    // na stromych odcinkach (GDI Polyline po zaokraglonych pikselach)
    CurveLUT(FCurves[FChan], LUT);
    CurveScale := (G - 1) / 255;
    for I := 0 to 255 do
    begin
      PtsF[I].X := I * CurveScale;
      PtsF[I].Y := (G - 1) - LUT[I] * CurveScale;
    end;
    RGBc := ColorToRGB(CurveC);
    Gfx := TGPGraphics.Create(Handle);
    try
      Gfx.SetSmoothingMode(SmoothingModeAntiAlias);
      CurvePen := TGPPen.Create(MakeColor(GetRValue(RGBc), GetGValue(RGBc),
        GetBValue(RGBc)), 2);
      try
        CurvePen.SetLineJoin(LineJoinRound);
        Gfx.DrawLines(CurvePen, PGPPointF(@PtsF[0]), Length(PtsF));
      finally
        CurvePen.Free;
      end;
    finally
      Gfx.Free;
    end;
    // punkty
    Pen.Width := 1;
    Hs := Max(3, G div 80);
    for K := 0 to High(FCurves[FChan]) do
    begin
      Px := ValToPx(FCurves[FChan][K].X);
      Py := G - 1 - ValToPx(FCurves[FChan][K].Y);
      Brush.Style := bsSolid;
      if K = FDrag then
        Brush.Color := CurveC
      else
        Brush.Color := Bg;
      Rectangle(Px - Hs, Py - Hs, Px + Hs + 1, Py + Hs + 1);
    end;
  end;
end;

// Uklad zwarty: pole krzywej, odczyt, kanaly, Resetuj i czysta biel z lewej,
// podglad z prawej. Bok pola co najmniej 256 px, rosnie z napisami (12 pt).
procedure TCurvesDlg.RefitButtons;
var
  M, Y, X, G, TH, I, ChkW, RowW: Integer;
  Rbs: array[0..3] of TRadioButton;
  RbW: array[0..3] of Integer;
begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  Rbs[0] := rbRGB; Rbs[1] := rbRed; Rbs[2] := rbGreen; Rbs[3] := rbBlue;
  RowW := 0;
  for I := 0 to 3 do
  begin
    RbW[I] := Canvas.TextWidth(Rbs[I].Caption) + GetSystemMetrics(SM_CXMENUCHECK) +
      CtrlGap * 3;
    RowW := RowW + RbW[I];
  end;
  RowW := RowW + CtrlGap * 2 * 3;
  FitButton(btnReset);
  ChkW := Canvas.TextWidth(chkClip.Caption) + GetSystemMetrics(SM_CXMENUCHECK) +
    CtrlGap * 3;
  G := Max(256, Max(RowW, ChkW));
  G := Max(G, Canvas.TextWidth(T('Input') + LabelColon + '255    ' +
    T('Output') + LabelColon + '255') + CtrlGap * 2);

  pboxCurve.SetBounds(M, M, G, G);
  Y := StackBelow(pboxCurve, RowGap);
  lblInOut.AutoSize := False;
  lblInOut.SetBounds(M, Y, G, TH + 2);
  Y := StackBelow(lblInOut, SectionGap);
  X := M;
  for I := 0 to 3 do
  begin
    Rbs[I].SetBounds(X, Y, RbW[I], TH + CtrlGap);
    X := X + RbW[I] + CtrlGap * 2;
  end;
  Y := StackBelow(rbRGB, CtrlGap * 2);
  btnReset.Left := M + G - btnReset.Width;
  btnReset.Top := Y;
  Y := StackBelow(btnReset, SectionGap);
  chkClip.SetBounds(M, Y, ChkW, TH + CtrlGap);
  Y := StackBelow(chkClip, SectionGap);

  pboxPreview.Left := M + G + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TCurvesDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
    begin
      SrcW := FWorkingPreview.Width;
      SrcH := FWorkingPreview.Height;
      if (SrcW = 0) or (SrcH = 0) then Exit;
      TargetW := pboxPreview.ClientWidth;
      TargetH := pboxPreview.ClientHeight;
      Scale := Min(TargetW / SrcW, TargetH / SrcH);
      NewW := Round(SrcW * Scale);
      NewH := Round(SrcH * Scale);
      DestRect := Rect((TargetW - NewW) div 2, (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH);
      StretchDraw(DestRect, ClipMarkedPreview(BeforeView(FWorkingPreview, FOriginalPreview)));
    end;
  end;
end;

end.
