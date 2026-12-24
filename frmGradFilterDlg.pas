unit frmGradFilterDlg;

// Filtr polowkowy (2026-12-07, wzorzec: Gradient Filter z PhotoImpact).
// Cyfrowy odpowiednik szklanego filtra polowkowego przed obiektywem: po jednej
// stronie linii przejscia swiatlo przechodzi przez kolor (mnozenie, jak
// prawdziwy filtr - bialy niczego nie zmienia, szary przyciemnia bez zmiany
// barwy), po drugiej bez zmian albo przez drugi kolor. Linie przejscia
// przesuwa sie mysza na podgladzie; kierunek 0 = kolor u gory.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TGradFilterDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblValStrength: TLabel;
    lblSoftness: TLabel;
    tbSoftness: TTrackBar;
    lblValSoftness: TLabel;
    lblDirection: TLabel;
    tbDirection: TTrackBar;
    lblValDirection: TLabel;
    swTop: TShape;
    btnTop: TButton;
    chkTopNone: TCheckBox;
    swBottom: TShape;
    btnBottom: TButton;
    chkBottomNone: TCheckBox;
    lblPreset: TLabel;
    cmbPreset: TComboBox;
    chkClip: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure tbChange(Sender: TObject);
    procedure btnTopClick(Sender: TObject);
    procedure btnBottomClick(Sender: TObject);
    procedure chkNoneClick(Sender: TObject);
    procedure cmbPresetChange(Sender: TObject);
    procedure chkClipClick(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FTopColor, FBottomColor: TColor;
    FPosX, FPosY: Double;        // punkt linii przejscia, 0..1 szerokosci/wysokosci
    FDragging: Boolean;
    FUpdating: Boolean;
    function DestRect: TRect;
    procedure SetPosFromMouse(X, Y: Integer);
    procedure UpdateControls;
    procedure ApplyPreview;
    function TopColorParam: TColor;
    function BottomColorParam: TColor;
  public
    procedure RefitButtons; override;
  end;

const
  cGradNone = TColor(-1);   // „Bez koloru”

function ShowGradFilterDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Strength, Softness 0..100, Direction 0..359 (0 = kolor TopColor u gory),
// PosX/PosY 0..1 - punkt, przez ktory biegnie linia przejscia.
// Kolor cGradNone = ta strona bez zmian.
procedure DoGradFilter(Bitmap: TBitmap; Strength, Softness, Direction: Integer;
  PosX, PosY: Double; TopColor, BottomColor: TColor);

implementation

uses
  Winapi.GDIPAPI, Winapi.GDIPOBJ, uI18n, uMacros, uEffectScale, uPrefs,
  uColorPicker;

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
  // gotowe ustawienia jak w PhotoImpact: kolor u gory, dol bez koloru
  // (kolejnosc jak w cmbPreset; czwarta pozycja "Wlasne" = kolory uzytkownika)
  cPresetColors: array[0..2] of TColor = (
    $003C85A9,   // Sepia     R=169 G=133 B=60  (#A9853C)
    $0050FF8A,   // Zielony   R=138 G=255 B=80  (#8AFF50)
    $00FF0000);  // Niebieski R=0   G=0   B=255 (#0000FF)
  cPresetDefault = 0;
  cPresetCustom = 3;
  cSteps = 256;  // rozdzielczosc wagi przejscia

procedure BuildTable(C: TColor; Amount: Double; out T: array of Integer;
  Channel: Integer);
var
  K, V: Integer;
  F: Double;
begin
  // T[k] = 65536 * (1 - Amount * w * (1 - C/255)), w = k / cSteps
  case Channel of
    0: V := GetRValue(ColorToRGB(C));
    1: V := GetGValue(ColorToRGB(C));
  else
    V := GetBValue(ColorToRGB(C));
  end;
  for K := 0 to cSteps do
  begin
    F := 1.0 - Amount * (K / cSteps) * (1.0 - V / 255.0);
    T[K] := Round(F * 65536.0);
  end;
end;

procedure DoGradFilter(Bitmap: TBitmap; Strength, Softness, Direction: Integer;
  PosX, PosY: Double; TopColor, BottomColor: TColor);
var
  W, H, X, Y, K: Integer;
  Row: PRGBTripleArray;
  Ang, Dx, Dy, D, HalfW, S0, SStep, S, T: Double;
  Amount: Double;
  TR, TG, TB, BR, BG, BB: array[0..cSteps] of Integer;
  HasTop, HasBottom: Boolean;
  FR, FG, FB: Int64;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  HasTop := TopColor <> cGradNone;
  HasBottom := BottomColor <> cGradNone;
  if (Strength <= 0) or not (HasTop or HasBottom) then Exit;
  Bitmap.PixelFormat := pf24bit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  Amount := EnsureRange(Strength, 0, 100) / 100.0;
  if HasTop then
  begin
    BuildTable(TopColor, Amount, TR, 0);
    BuildTable(TopColor, Amount, TG, 1);
    BuildTable(TopColor, Amount, TB, 2);
  end;
  if HasBottom then
  begin
    BuildTable(BottomColor, Amount, BR, 0);
    BuildTable(BottomColor, Amount, BG, 1);
    BuildTable(BottomColor, Amount, BB, 2);
  end;

  // wektor do strony „u gory” (0 st. = w gore, rosnie zgodnie z zegarem)
  Ang := DegToRad(Direction mod 360);
  Dx := Sin(Ang);
  Dy := -Cos(Ang);
  // polowa rozciaglosci obrazu wzdluz wektora: s = +-1 przy krawedziach
  D := Max(1.0, 0.5 * (W * Abs(Dx) + H * Abs(Dy)));
  // miekkosc: polowa szerokosci strefy przejscia jako czesc D
  HalfW := Max(0.004, EnsureRange(Softness, 0, 100) / 100.0);
  SStep := Dx / D;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    S0 := ((0.5 - PosX * W) * Dx + (Y + 0.5 - PosY * H) * Dy) / D;
    for X := 0 to W - 1 do
    begin
      S := S0 + X * SStep;
      // waga strony „u gory”: 0 po dolnej stronie strefy, 1 po gornej,
      // posrodku gladkie przejscie (smoothstep)
      T := (S + HalfW) / (2.0 * HalfW);
      if T <= 0 then K := 0
      else if T >= 1 then K := cSteps
      else
      begin
        T := T * T * (3.0 - 2.0 * T);
        K := Round(T * cSteps);
      end;
      FR := 65536; FG := 65536; FB := 65536;
      if HasTop then
      begin
        FR := TR[K]; FG := TG[K]; FB := TB[K];
      end;
      if HasBottom then
      begin
        FR := (FR * BR[cSteps - K]) shr 16;
        FG := (FG * BG[cSteps - K]) shr 16;
        FB := (FB * BB[cSteps - K]) shr 16;
      end;
      Row[X].R := Byte((Row[X].R * FR) shr 16);
      Row[X].G := Byte((Row[X].G * FG) shr 16);
      Row[X].B := Byte((Row[X].B * FB) shr 16);
    end;
  end;
end;

function ShowGradFilterDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TGradFilterDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TGradFilterDlg.Create(Application);
  try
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

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      DoGradFilter(Bitmap, Dlg.tbStrength.Position, Dlg.tbSoftness.Position,
        Dlg.tbDirection.Position, Dlg.FPosX, Dlg.FPosY,
        Dlg.TopColorParam, Dlg.BottomColorParam);
      gMacroPending.Code := 'GRADFILTER';
      gMacroPending.Params := IntToStr(Dlg.tbStrength.Position) + '|' +
        IntToStr(Dlg.tbSoftness.Position) + '|' + IntToStr(Dlg.tbDirection.Position) + '|' +
        IntToStr(Round(Dlg.FPosX * 100)) + '|' + IntToStr(Round(Dlg.FPosY * 100)) + '|' +
        IntToStr(Integer(Dlg.TopColorParam)) + '|' + IntToStr(Integer(Dlg.BottomColorParam));
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TGradFilterDlg }

procedure TGradFilterDlg.FormCreate(Sender: TObject);
begin
  FUpdating := True;
  try
    tbStrength.Min := 0; tbStrength.Max := 100; tbStrength.Position := 50;
    tbSoftness.Min := 0; tbSoftness.Max := 100; tbSoftness.Position := 50;
    tbDirection.Min := 0; tbDirection.Max := 359; tbDirection.Position := 0;
    FPosX := 0.5;
    FPosY := 0.5;
    cmbPreset.Items.Clear;
    cmbPreset.Items.Add(T('Sepia'));
    cmbPreset.Items.Add(T('Green'));
    cmbPreset.Items.Add(T('Blue'));
    cmbPreset.Items.Add(T('Custom'));
    cmbPreset.ItemIndex := cPresetDefault;
    FTopColor := cPresetColors[cPresetDefault];
    FBottomColor := cPresetColors[cPresetDefault];
    chkTopNone.Checked := False;
    chkBottomNone.Checked := True;
    chkClip.Checked := Prefs.ShowClipping;
  finally
    FUpdating := False;
  end;
  UpdateControls;
end;

procedure TGradFilterDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

function TGradFilterDlg.TopColorParam: TColor;
begin
  if chkTopNone.Checked then Result := cGradNone else Result := FTopColor;
end;

function TGradFilterDlg.BottomColorParam: TColor;
begin
  if chkBottomNone.Checked then Result := cGradNone else Result := FBottomColor;
end;

procedure TGradFilterDlg.UpdateControls;
begin
  lblValStrength.Caption := IntToStr(tbStrength.Position);
  lblValSoftness.Caption := IntToStr(tbSoftness.Position);
  lblValDirection.Caption := IntToStr(tbDirection.Position) + '°';
  btnTop.Enabled := not chkTopNone.Checked;
  btnBottom.Enabled := not chkBottomNone.Checked;
  swTop.Visible := not chkTopNone.Checked;
  swBottom.Visible := not chkBottomNone.Checked;
  swTop.Brush.Color := FTopColor;
  swBottom.Brush.Color := FBottomColor;
end;

procedure TGradFilterDlg.ApplyPreview;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoGradFilter(FWorkingPreview, tbStrength.Position, tbSoftness.Position,
    tbDirection.Position, FPosX, FPosY, TopColorParam, BottomColorParam);
  pboxPreview.Invalidate;
end;

procedure TGradFilterDlg.tbChange(Sender: TObject);
begin
  if FUpdating then Exit;
  UpdateControls;
  ApplyPreview;
end;

procedure TGradFilterDlg.btnTopClick(Sender: TObject);
var
  Col: TColor;
begin
  Col := FTopColor;
  if PickColor(Col) then
  begin
    FTopColor := Col;
    cmbPreset.ItemIndex := cPresetCustom;
    UpdateControls;
    ApplyPreview;
  end;
end;

procedure TGradFilterDlg.btnBottomClick(Sender: TObject);
var
  Col: TColor;
begin
  Col := FBottomColor;
  if PickColor(Col) then
  begin
    FBottomColor := Col;
    cmbPreset.ItemIndex := cPresetCustom;
    UpdateControls;
    ApplyPreview;
  end;
end;

procedure TGradFilterDlg.chkNoneClick(Sender: TObject);
begin
  if FUpdating then Exit;
  cmbPreset.ItemIndex := cPresetCustom;
  UpdateControls;
  ApplyPreview;
end;

procedure TGradFilterDlg.cmbPresetChange(Sender: TObject);
begin
  // "Wlasne" zostawia biezace kolory uzytkownika
  if FUpdating or (cmbPreset.ItemIndex < 0) or
     (cmbPreset.ItemIndex >= cPresetCustom) then Exit;
  FUpdating := True;
  try
    FTopColor := cPresetColors[cmbPreset.ItemIndex];
    chkTopNone.Checked := False;
    chkBottomNone.Checked := True;
  finally
    FUpdating := False;
  end;
  UpdateControls;
  ApplyPreview;
end;

procedure TGradFilterDlg.chkClipClick(Sender: TObject);
begin
  if Prefs.ShowClipping = chkClip.Checked then Exit;
  Prefs.ShowClipping := chkClip.Checked;
  SavePrefs;
  pboxPreview.Invalidate;
end;

function TGradFilterDlg.DestRect: TRect;
var
  SrcW, SrcH, NewW, NewH, TW, TH: Integer;
  Scale: Double;
begin
  Result := Rect(0, 0, 0, 0);
  if FWorkingPreview = nil then Exit;
  SrcW := FWorkingPreview.Width;
  SrcH := FWorkingPreview.Height;
  if (SrcW = 0) or (SrcH = 0) then Exit;
  TW := pboxPreview.ClientWidth;
  TH := pboxPreview.ClientHeight;
  Scale := Min(TW / SrcW, TH / SrcH);
  NewW := Round(SrcW * Scale);
  NewH := Round(SrcH * Scale);
  Result := Rect((TW - NewW) div 2, (TH - NewH) div 2,
    (TW - NewW) div 2 + NewW, (TH - NewH) div 2 + NewH);
end;

procedure TGradFilterDlg.SetPosFromMouse(X, Y: Integer);
var
  R: TRect;
begin
  R := DestRect;
  if (R.Width <= 0) or (R.Height <= 0) then Exit;
  FPosX := EnsureRange((X - R.Left) / R.Width, 0.0, 1.0);
  FPosY := EnsureRange((Y - R.Top) / R.Height, 0.0, 1.0);
  ApplyPreview;
  pboxPreview.Update;
end;

procedure TGradFilterDlg.pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  FDragging := True;
  SetPosFromMouse(X, Y);
end;

procedure TGradFilterDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if FDragging then
    SetPosFromMouse(X, Y);
end;

procedure TGradFilterDlg.pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDragging := False;
end;

procedure TGradFilterDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
  Cx, Cy, L, LineW: Integer;
  Ang, Lx, Ly: Double;
  DC: Integer;
  Gfx: TGPGraphics;
  LinePen: TGPPen;
  FillBr: TGPSolidBrush;
  X1, Y1, X2, Y2: Single;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if FWorkingPreview = nil then Exit;
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    R := DestRect;
    if (R.Width <= 0) or (R.Height <= 0) then Exit;
    StretchDraw(R, ClipMarkedPreview(BeforeView(FWorkingPreview, FOriginalPreview)));

    // linia przejscia: przez punkt (FPosX, FPosY), prostopadla do kierunku
    Cx := R.Left + Round(FPosX * R.Width);
    Cy := R.Top + Round(FPosY * R.Height);
    Ang := DegToRad(tbDirection.Position mod 360);
    Lx := Cos(Ang);
    Ly := Sin(Ang);
    L := R.Width + R.Height;
    // przyciecie do obrazu we wspolrzednych podgladu (IntersectClipRect bierze
    // wspolrzedne logiczne; SelectClipRgn bralo wspolrzedne okna, wiec po
    // przeniesieniu podgladu na prawo linia rysowala sie na suwakach, a
    // SelectClipRgn(0) kasowalo tez przyciecie do samego podgladu)
    DC := SaveDC(Handle);
    try
      IntersectClipRect(Handle, R.Left, R.Top, R.Right, R.Bottom);
      // linia widoczna na kazdym tle: szersza czarna pod spodem, na niej biala
      // (grubosc z czcionki, zeby rosla razem z interfejsem)
      LineW := Max(2, CtrlGap div 2);
      X1 := Cx - Lx * L;
      Y1 := Cy - Ly * L;
      X2 := Cx + Lx * L;
      Y2 := Cy + Ly * L;
      // GDI+ z wygladzaniem krawedzi: skosna linia i kolko bez schodkow
      // (GDI+ z uchwytu DC przejmuje przyciecie z IntersectClipRect)
      Gfx := TGPGraphics.Create(Handle);
      try
        Gfx.SetSmoothingMode(SmoothingModeAntiAlias);
        LinePen := TGPPen.Create(MakeColor(0, 0, 0), LineW + 2);
        try
          Gfx.DrawLine(LinePen, X1, Y1, X2, Y2);
          LinePen.SetColor(MakeColor(255, 255, 255));
          LinePen.SetWidth(LineW);
          Gfx.DrawLine(LinePen, X1, Y1, X2, Y2);
          // uchwyt: czerwona kropka z biala obwodka
          FillBr := TGPSolidBrush.Create(MakeColor(255, 0, 0));
          try
            Gfx.FillEllipse(FillBr, Cx - CtrlGap, Cy - CtrlGap,
              2 * CtrlGap, 2 * CtrlGap);
          finally
            FillBr.Free;
          end;
          LinePen.SetWidth(2);
          Gfx.DrawEllipse(LinePen, Cx - CtrlGap, Cy - CtrlGap,
            2 * CtrlGap, 2 * CtrlGap);
        finally
          LinePen.Free;
        end;
      finally
        Gfx.Free;
      end;
    finally
      RestoreDC(Handle, DC);
      // TCanvas nie wie o RestoreDC: niech pioro/pedzel wybierze od nowa
      pboxPreview.Canvas.Refresh;
    end;
    Brush.Color := ThemeFace;
  end;
end;

// Uklad zwarty (2026-12-07): kontrolki z lewej, podglad z prawej z podpowiedzia
// pod nim (jak Znak wodny); odstepy z czcionki, okno z tresci.
procedure TGradFilterDlg.RefitButtons;
var
  M, Y, ColW, ChkW, Need, SwSide, W, I, X: Integer;

  function CheckWidth(C: TCheckBox): Integer;
  begin
    Result := Canvas.TextWidth(C.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;
  end;

  procedure PlaceColorRow(Sw: TShape; B: TButton; C: TCheckBox);
  begin
    B.Top := Y;
    Sw.Width := SwSide;
    Sw.Height := SwSide;
    Sw.Left := M;
    Sw.Top := Y + (B.Height - SwSide) div 2;
    B.Left := M + SwSide + CtrlGap * 2;
    C.Width := ChkW;
    C.Height := Canvas.TextHeight('Wg') + CtrlGap;
    C.Left := B.Left + B.Width + CtrlGap * 4;
    C.Top := Y + (B.Height - C.Height) div 2;
    Inc(Y, B.Height + RowGap);
  end;

begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);

  // szerokosc lewej kolumny: najszerszy wiersz, co najmniej 18 liter W
  FitButtonGroup([btnTop, btnBottom]);
  SwSide := btnTop.Height - CtrlGap;
  ChkW := Max(CheckWidth(chkTopNone), CheckWidth(chkBottomNone));
  W := 0;
  for I := 0 to cmbPreset.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(cmbPreset.Items[I]));
  cmbPreset.Width := W + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  Need := Canvas.TextWidth('W') * 18;
  Need := Max(Need, SwSide + CtrlGap * 2 + btnTop.Width + CtrlGap * 4 + ChkW);
  Need := Max(Need, lblPreset.Width + CtrlGap * 2 + cmbPreset.Width);
  Need := Max(Need, CheckWidth(chkClip));
  Need := Max(Need, Canvas.TextWidth(lblStrength.Caption));
  Need := Max(Need, Canvas.TextWidth(lblSoftness.Caption));
  Need := Max(Need, Canvas.TextWidth(lblDirection.Caption));
  ColW := Need;

  Y := PlaceSliderColumn(Self, M, M, ColW,
    [lblStrength, lblSoftness, lblDirection],
    [tbStrength, tbSoftness, tbDirection],
    [lblValStrength, lblValSoftness, lblValDirection]);
  Inc(Y, SectionGap - RowGap * 2);

  PlaceColorRow(swTop, btnTop, chkTopNone);
  PlaceColorRow(swBottom, btnBottom, chkBottomNone);
  Inc(Y, SectionGap - RowGap);

  lblPreset.Left := M;
  cmbPreset.Left := M + lblPreset.Width + CtrlGap * 2;
  cmbPreset.Top := Y;
  lblPreset.Top := Y + (cmbPreset.Height - lblPreset.Height) div 2;
  Y := StackBelow(cmbPreset, SectionGap);

  chkClip.SetBounds(M, Y, CheckWidth(chkClip), Canvas.TextHeight('Wg') + CtrlGap);
  Y := StackBelow(chkClip, SectionGap);

  // prawa kolumna: podglad, pod nim podpowiedz wysrodkowana wzgledem podgladu
  X := M + ColW + M * 4;
  pboxPreview.Left := X;
  pboxPreview.Top := M;
  lblHint.WordWrap := False;
  lblHint.Left := X + Max(0, (pboxPreview.Width - lblHint.Width) div 2);
  lblHint.Top := StackBelow(pboxPreview, CtrlGap * 2);

  btnOK.Top := Max(Y, StackBelow(lblHint, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

end.
