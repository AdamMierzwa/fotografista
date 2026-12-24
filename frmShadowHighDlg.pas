unit frmShadowHighDlg;

// Cienie i swiatla (2026-12-15) - odtworzenie okna PhotoImpact 12
// "Highlight Midtone Shadow" (podrecznik PI 12, s. 82-83): kanal (RGB albo
// czerwony, zielony, niebieski), Swiatla, Poltony, Cienie od -100 do +100
// (w lewo ciemniej, w prawo jasniej, na koncach czern albo biel), Resetuj,
// Automatycznie wedlug histogramu, histogram z linia krzywej i skala 1-16.
// Kazdy piksel wedlug wlasnej jasnosci, bez oceniania otoczenia.
// Krzywa kanalu jak w Poziomach:
//   Cienie > 0 podnosza czern wyjscia, < 0 przycinaja czern wejscia;
//   Swiatla > 0 przycinaja biel wejscia, < 0 obnizaja biel wyjscia;
//   Poltony - gamma (1 - a) / (1 + a), a = Poltony / 100.
// Kanal RGB dziala najpierw, potem kanal barwy (jak w Krzywych).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  // [kanal 0 RGB, 1 czerwony, 2 zielony, 3 niebieski][0 Swiatla, 1 Poltony, 2 Cienie]
  TShadHighSet = array[0..3, 0..2] of Integer;
  TShadHighLUT = array[0..255] of Byte;

  TShadowHighDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxHist: TPaintBox;
    lblScale: TLabel;
    cmbScale: TComboBox;
    rbRGB: TRadioButton;
    rbRed: TRadioButton;
    rbGreen: TRadioButton;
    rbBlue: TRadioButton;
    lblHighlights: TLabel;
    tbHighlights: TTrackBar;
    lblHighlightsVal: TLabel;
    lblMidtones: TLabel;
    tbMidtones: TTrackBar;
    lblMidtonesVal: TLabel;
    lblShadows: TLabel;
    tbShadows: TTrackBar;
    lblShadowsVal: TLabel;
    btnReset: TButton;
    btnAuto: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxHistPaint(Sender: TObject);
    procedure tbSliderChange(Sender: TObject);
    procedure rbChannelClick(Sender: TObject);
    procedure cmbScaleChange(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure btnAutoClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FVals: TShadHighSet;
    FChan: Integer;
    FLoading: Boolean;
    FHist: array[0..3, 0..255] of Integer;
    procedure BuildHistogram;
    procedure LoadSliders;
    procedure UpdateReadouts;
    procedure ValuesChanged;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

function ShowShadowHighDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoShadowHigh(Bitmap: TBitmap; const V: TShadHighSet);
// Krzywa jednego kanalu: Swiatla, Poltony, Cienie -100..100.
procedure ShadHighLUT(Highlights, Midtones, Shadows: Integer; out LUT: TShadHighLUT);
function IsZeroShadHigh(const V: TShadHighSet): Boolean;
// Parametry makra: 12 liczb "s|p|c" dla RGB, R, G, B, rozdzielone "|".
function ShadHighParams(const V: TShadHighSet): string;
function ShadHighFromParams(const Params: string): TShadHighSet;
// Wiersze panelu szczegolow kroku makra: tylko kanaly zmienione.
function ShadHighMacroDetails(const Params: string): TArray<string>;

implementation

uses
  Winapi.GDIPAPI, Winapi.GDIPOBJ, System.Types, Vcl.Themes, uI18n, uMacros,
  uEffectScale;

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

const
  cScales: array[0..4] of Integer = (1, 2, 4, 8, 16);

var
  // ustawienia z ostatniego OK do zamkniecia programu (Anuluj ich nie zmienia)
  gLastShadHigh: TShadHighSet;
  gLastScale: Integer = 0;

procedure ShadHighLUT(Highlights, Midtones, Shadows: Integer; out LUT: TShadHighLUT);
var
  V: Integer;
  InB, InW, OutB, OutW, A, Gm, T: Double;
begin
  Highlights := EnsureRange(Highlights, -100, 100);
  Midtones := EnsureRange(Midtones, -100, 100);
  Shadows := EnsureRange(Shadows, -100, 100);
  // wejscie: czern przycinaja Cienie < 0, biel przycinaja Swiatla > 0
  InB := 0;
  if Shadows < 0 then InB := -Shadows * 2.55;
  InW := 255;
  if Highlights > 0 then InW := 255 * (1 - Highlights / 100);
  // wyjscie: czern podnosza Cienie > 0, biel obnizaja Swiatla < 0
  OutB := 0;
  if Shadows > 0 then OutB := Shadows * 2.55;
  OutW := 255;
  if Highlights < 0 then OutW := 255 * (1 + Highlights / 100);
  if OutW < OutB then
  begin
    OutB := (OutB + OutW) / 2;
    OutW := OutB;
  end;
  // Poltony: gamma, +100 - biel, -100 - czern (poza skrajnymi wartosciami)
  A := Midtones / 100;
  if A >= 1 then Gm := 0.001
  else if A <= -1 then Gm := 1000
  else Gm := EnsureRange((1 - A) / (1 + A), 0.001, 1000);
  for V := 0 to 255 do
  begin
    if InW - InB < 1 then
    begin
      if V > InB then T := 1 else T := 0;
    end
    else
      T := EnsureRange((V - InB) / (InW - InB), 0, 1);
    if (T > 0) and (T < 1) then
      T := Power(T, Gm);
    LUT[V] := EnsureRange(Round(OutB + T * (OutW - OutB)), 0, 255);
  end;
end;

function IsZeroShadHigh(const V: TShadHighSet): Boolean;
var
  C, K: Integer;
begin
  Result := True;
  for C := 0 to 3 do
    for K := 0 to 2 do
      if V[C, K] <> 0 then Exit(False);
end;

procedure DoShadowHigh(Bitmap: TBitmap; const V: TShadHighSet);
var
  LM, L, LR, LG, LB: TShadHighLUT;
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or IsZeroShadHigh(V) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  // najpierw kanal RGB, potem kanal barwy - zlozone w jedna tablice
  ShadHighLUT(V[0, 0], V[0, 1], V[0, 2], LM);
  ShadHighLUT(V[1, 0], V[1, 1], V[1, 2], L);
  for X := 0 to 255 do LR[X] := L[LM[X]];
  ShadHighLUT(V[2, 0], V[2, 1], V[2, 2], L);
  for X := 0 to 255 do LG[X] := L[LM[X]];
  ShadHighLUT(V[3, 0], V[3, 1], V[3, 2], L);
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

function ShadHighParams(const V: TShadHighSet): string;
var
  C, K: Integer;
begin
  Result := '';
  for C := 0 to 3 do
    for K := 0 to 2 do
    begin
      if Result <> '' then Result := Result + '|';
      Result := Result + IntToStr(V[C, K]);
    end;
end;

function ShadHighFromParams(const Params: string): TShadHighSet;
var
  P: TArray<string>;
  C, K, I: Integer;
begin
  P := Params.Split(['|']);
  for C := 0 to 3 do
    for K := 0 to 2 do
    begin
      I := C * 3 + K;
      if I <= High(P) then
        Result[C, K] := EnsureRange(StrToIntDef(Trim(P[I]), 0), -100, 100)
      else
        Result[C, K] := 0;
    end;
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

function ShadHighMacroDetails(const Params: string): TArray<string>;
var
  V: TShadHighSet;
  C: Integer;
begin
  Result := nil;
  V := ShadHighFromParams(Params);
  for C := 0 to 3 do
    if (V[C, 0] <> 0) or (V[C, 1] <> 0) or (V[C, 2] <> 0) then
      Result := Result + [ChannelName(C) + LabelColon +
        T('Highlights') + ' ' + IntToStr(V[C, 0]) + ', ' +
        T('Midtones') + ' ' + IntToStr(V[C, 1]) + ', ' +
        T('Shadows') + ' ' + IntToStr(V[C, 2])];
end;

function ShowShadowHighDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TShadowHighDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TShadowHighDlg.Create(Application);
  try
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
      DoShadowHigh(Bitmap, Dlg.FVals);
      gLastShadHigh := Dlg.FVals;
      gLastScale := Max(0, Dlg.cmbScale.ItemIndex);
      gMacroPending.Code := 'SHADHIGH';
      gMacroPending.Params := ShadHighParams(Dlg.FVals);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TShadowHighDlg }

procedure TShadowHighDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  FVals := gLastShadHigh;
  FChan := 0;
  rbRGB.Caption := ChannelName(0);
  rbRGB.Checked := True;
  for I := Low(cScales) to High(cScales) do
    cmbScale.Items.Add(IntToStr(cScales[I]));
  cmbScale.ItemIndex := EnsureRange(gLastScale, 0, High(cScales));
  pboxHist.ControlStyle := pboxHist.ControlStyle + [csOpaque];
  LoadSliders;
end;

procedure TShadowHighDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

// Histogram miniatury (RGB = srednia kanalow), jak w Krzywych.
procedure TShadowHighDlg.BuildHistogram;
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

// Suwaki pokazuja ustawienia wybranego kanalu (kazdy kanal pamieta swoje).
procedure TShadowHighDlg.LoadSliders;
begin
  FLoading := True;
  try
    tbHighlights.Position := FVals[FChan, 0];
    tbMidtones.Position := FVals[FChan, 1];
    tbShadows.Position := FVals[FChan, 2];
  finally
    FLoading := False;
  end;
  UpdateReadouts;
end;

procedure TShadowHighDlg.UpdateReadouts;
begin
  lblHighlightsVal.Caption := IntToStr(tbHighlights.Position);
  lblMidtonesVal.Caption := IntToStr(tbMidtones.Position);
  lblShadowsVal.Caption := IntToStr(tbShadows.Position);
end;

procedure TShadowHighDlg.ValuesChanged;
begin
  UpdateReadouts;
  pboxHist.Invalidate;
  ApplyPreview;
end;

procedure TShadowHighDlg.tbSliderChange(Sender: TObject);
begin
  if FLoading then Exit;
  FVals[FChan, 0] := tbHighlights.Position;
  FVals[FChan, 1] := tbMidtones.Position;
  FVals[FChan, 2] := tbShadows.Position;
  ValuesChanged;
end;

procedure TShadowHighDlg.rbChannelClick(Sender: TObject);
begin
  FChan := EnsureRange(TRadioButton(Sender).Tag, 0, 3);
  LoadSliders;
  pboxHist.Invalidate;
end;

procedure TShadowHighDlg.cmbScaleChange(Sender: TObject);
begin
  pboxHist.Invalidate;
end;

// Resetuj: wybrany kanal; z Shift - wszystkie kanaly (jak w Krzywych).
procedure TShadowHighDlg.btnResetClick(Sender: TObject);
var
  C, K: Integer;
begin
  for C := 0 to 3 do
    if (C = FChan) or (GetKeyState(VK_SHIFT) < 0) then
      for K := 0 to 2 do
        FVals[C, K] := 0;
  LoadSliders;
  ValuesChanged;
end;

// Automatycznie wedlug histogramu wybranego kanalu: czern i biel na skrajne
// tony zdjecia (bez 0,1% pikseli z kazdej strony), Poltony 0.
procedure TShadowHighDlg.btnAutoClick(Sender: TObject);
var
  I, Total, Cut, Acc, Lo, Hi: Integer;
begin
  Total := 0;
  for I := 0 to 255 do
    Inc(Total, FHist[FChan, I]);
  if Total = 0 then Exit;
  Cut := Total div 1000;
  Acc := 0;
  Lo := 0;
  for I := 0 to 255 do
  begin
    Inc(Acc, FHist[FChan, I]);
    if Acc > Cut then
    begin
      Lo := I;
      Break;
    end;
  end;
  Acc := 0;
  Hi := 255;
  for I := 255 downto 0 do
  begin
    Inc(Acc, FHist[FChan, I]);
    if Acc > Cut then
    begin
      Hi := I;
      Break;
    end;
  end;
  if Hi <= Lo then Exit;
  FVals[FChan, 0] := Round((255 - Hi) * 100 / 255);
  FVals[FChan, 1] := 0;
  FVals[FChan, 2] := -Round(Lo * 100 / 255);
  LoadSliders;
  ValuesChanged;
end;

procedure TShadowHighDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoShadowHigh(FWorkingPreview, FVals);
  pboxPreview.Invalidate;
end;

// Kolor posredni A..B (Frac 0..1) - histogram i siatka w barwach motywu.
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

// Histogram wybranego kanalu (slupki mnozone przez skale, ucinane u gory)
// i linia krzywej: poziomo ton przed, pionowo po zmianie. Linii nie da sie
// chwycic - pokazuje wynik ustawien, jak w PhotoImpakcie.
procedure TShadowHighDlg.pboxHistPaint(Sender: TObject);
const
  cChanColor: array[1..3] of TColor = ($002828DC, $0028A028, $00DC5A28);
var
  GW, GH, I, Px, Py, MaxH, Sc: Integer;
  Bg, Fg: TColor;
  LUT: TShadHighLUT;
  PtsF: array[0..255] of TGPPointF;
  CurveC: TColor;
  RGBc: Integer;
  Gfx: TGPGraphics;
  CurvePen: TGPPen;
begin
  GW := Max(2, pboxHist.Width);
  GH := Max(2, pboxHist.Height);
  Bg := StyleServices.GetSystemColor(clWindow);
  Fg := StyleServices.GetSystemColor(clWindowText);
  Sc := cScales[EnsureRange(cmbScale.ItemIndex, 0, High(cScales))];
  with pboxHist.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := Bg;
    FillRect(Rect(0, 0, GW, GH));
    MaxH := 1;
    for I := 0 to 255 do
      MaxH := Max(MaxH, FHist[FChan, I]);
    Pen.Width := 1;
    Pen.Color := MixColor(Bg, Fg, 0.45);
    for Px := 0 to GW - 1 do
    begin
      I := EnsureRange(Round(Px * 255 / (GW - 1)), 0, 255);
      Py := Min(GH - 1, Round(Int64(FHist[FChan, I]) * Sc / MaxH * (GH - 1)));
      if Py > 0 then
      begin
        MoveTo(Px, GH - 1);
        LineTo(Px, GH - 1 - Py);
      end;
    end;
    Pen.Color := MixColor(Bg, Fg, 0.5);
    Brush.Style := bsClear;
    Rectangle(0, 0, GW, GH);
    ShadHighLUT(FVals[FChan, 0], FVals[FChan, 1], FVals[FChan, 2], LUT);
    // GDI+ z wygladzaniem krawedzi i wspolrzedne ulamkowe: bez schodkow
    // na stromych odcinkach (jak w oknie Krzywe)
    for I := 0 to 255 do
    begin
      PtsF[I].X := I * (GW - 1) / 255;
      PtsF[I].Y := (GH - 1) - LUT[I] * (GH - 1) / 255;
    end;
    if FChan = 0 then
      CurveC := Fg
    else
      CurveC := cChanColor[FChan];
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
    Pen.Width := 1;
  end;
end;

// Uklad zwarty: histogram, skala, kanaly, Automatycznie i Resetuj (dotycza
// wybranego kanalu, wiec pod nim), trzy suwaki; podglad z prawej. Wzorzec
// przyciskow nad suwakami: TWBDlg.RefitButtons (2026-12-22).
procedure TShadowHighDlg.RefitButtons;
var
  M, Y, X, G, TH, I, RowW, CmbW: Integer;
  Rbs: array[0..3] of TRadioButton;
  RbW: array[0..3] of Integer;
begin
  inherited;
  if pboxPreview = nil then Exit;
  lblHighlights.Caption := T('Highlights') + LabelColon;
  lblMidtones.Caption := T('Midtones') + LabelColon;
  lblShadows.Caption := T('Shadows') + LabelColon;
  lblScale.Caption := T('Histogram scale') + LabelColon;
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
  FitButtonGroup([btnReset, btnAuto]);
  CmbW := Canvas.TextWidth('16') + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  G := Max(256, RowW);
  G := Max(G, btnReset.Width + CtrlGap * 2 + btnAuto.Width);
  G := Max(G, Canvas.TextWidth(lblScale.Caption) + CtrlGap * 2 + CmbW);
  G := Max(G, Canvas.TextWidth(lblHighlights.Caption));
  G := Max(G, Canvas.TextWidth(lblMidtones.Caption));
  G := Max(G, Canvas.TextWidth(lblShadows.Caption));

  pboxHist.SetBounds(M, M, G, G * 3 div 4);
  Y := StackBelow(pboxHist, RowGap * 2);
  // skala histogramu: etykieta obok listy
  cmbScale.Width := CmbW;
  lblScale.Left := M;
  cmbScale.Left := M + Canvas.TextWidth(lblScale.Caption) + CtrlGap * 2;
  cmbScale.Top := Y;
  lblScale.Top := Y + (cmbScale.Height - TH) div 2;
  Y := StackBelow(cmbScale, SectionGap);
  X := M;
  for I := 0 to 3 do
  begin
    Rbs[I].SetBounds(X, Y, RbW[I], TH + CtrlGap);
    X := X + RbW[I] + CtrlGap * 2;
  end;
  Y := StackBelow(rbRGB, SectionGap);
  btnAuto.Left := M;
  btnAuto.Top := Y;
  btnReset.Left := btnAuto.Left + btnAuto.Width + CtrlGap * 2;
  btnReset.Top := Y;
  Y := StackBelow(btnAuto, SectionGap);
  Y := PlaceSliderColumn(Self, M, Y, G,
    [lblHighlights, lblMidtones, lblShadows],
    [tbHighlights, tbMidtones, tbShadows],
    [lblHighlightsVal, lblMidtonesVal, lblShadowsVal]);

  pboxPreview.Left := M + G + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TShadowHighDlg.pboxPreviewPaint(Sender: TObject);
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
      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;
  end;
end;

end.
