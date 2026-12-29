unit frmGameBoyDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uAmiga, uPreviewFit, uI18n, uTitleBar;

type
  TGameBoyDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rgPal: TRadioGroup;
    rgDither: TRadioGroup;
    lblScreen: TLabel;
    cbScreen: TComboBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rgPalClick(Sender: TObject);
    procedure rgDitherClick(Sender: TObject);
    procedure cbScreenChange(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowGameBoyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uMacros, uEffectScale;

{$R *.dfm}

function ShowGameBoyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TGameBoyDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
  I, CbW: Integer;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;

  Dlg := TGameBoyDlg.Create(Application);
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
    // przyciski pod ostatnia ramka z odstepem - przy 12 pt ramka kleila sie
    // do przyciskow (pozycje z .dfm pod 9 pt)
    Dlg.FitRadioGroupHeight(Dlg.rgPal);
    Dlg.rgDither.Top := Dlg.StackBelow(Dlg.rgPal, Dlg.RowGap * 2);
    Dlg.FitRadioGroupHeight(Dlg.rgDither);
    // „Ekran komputera” w jednym wierszu: etykieta, obok lista (jak w oknie palet)
    Dlg.Canvas.Font.Assign(Dlg.cbScreen.Font);
    CbW := 0;
    for I := 0 to Dlg.cbScreen.Items.Count - 1 do
      CbW := Max(CbW, Dlg.Canvas.TextWidth(Dlg.cbScreen.Items[I]));
    Dlg.Canvas.Font.Assign(Dlg.Font);
    Dlg.cbScreen.Top := Dlg.StackBelow(Dlg.rgDither, Dlg.SectionGap);
    Dlg.lblScreen.Left := Dlg.rgDither.Left;
    Dlg.lblScreen.Top := Dlg.cbScreen.Top +
      (Dlg.cbScreen.Height - Dlg.lblScreen.Height) div 2;
    Dlg.cbScreen.Left := Dlg.lblScreen.Left + Dlg.lblScreen.Width + Dlg.CtrlGap * 2;
    Dlg.cbScreen.Width := CbW + GetSystemMetrics(SM_CXVSCROLL) + Dlg.CtrlGap * 4;
    Dlg.btnOK.Top := Dlg.StackBelow(Dlg.cbScreen, Dlg.SectionGap);
    Dlg.btnCancel.Top := Dlg.btnOK.Top;
    Dlg.FitHeight(Dlg.SectionGap);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'GAMEBOY';
      gMacroPending.Params := IntToStr(Dlg.rgPal.ItemIndex) + '|' +
        IntToStr(Ord(Dlg.rgDither.ItemIndex = 0)) + '|' +
        IntToStr(Ord(Dlg.cbScreen.ItemIndex = 1));   // na koncu roztrzasanie|ekran
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TGameBoyDlg }

procedure TGameBoyDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to rgPal.Items.Count - 1 do
    rgPal.Items[I] := T(rgPal.Items[I]);
  rgPal.ItemIndex := 0;
  for I := 0 to rgDither.Items.Count - 1 do
    rgDither.Items[I] := T(rgDither.Items[I]);
  rgDither.ItemIndex := 0;
  lblScreen.Caption := T('Computer screen') + LabelColon;
  cbScreen.Items.Clear;
  cbScreen.Items.Add(T('Off'));
  cbScreen.Items.Add('160 × 144');
  cbScreen.ItemIndex := 0;
  cbScreen.Hint := T('The photo keeps its size, the screen pixels are enlarged');
end;

procedure TGameBoyDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TGameBoyDlg.rgPalClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TGameBoyDlg.rgDitherClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TGameBoyDlg.cbScreenChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TGameBoyDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  // ekran liczony z calego obrazu, zeby piksele byly takie jak w wyniku
  ApplyGameBoyScreen(FSourceBmp, FWorkingPreview, rgPal.ItemIndex, rgDither.ItemIndex = 0,
    cbScreen.ItemIndex = 1);
  pboxPreview.Invalidate;
end;

procedure TGameBoyDlg.ApplyFull;
begin
  ApplyGameBoyScreen(FSourceBmp, FSourceBmp, rgPal.ItemIndex, rgDither.ItemIndex = 0,
    cbScreen.ItemIndex = 1);
end;

procedure TGameBoyDlg.pboxPreviewPaint(Sender: TObject);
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
      DestRect := Rect(
        (TargetW - NewW) div 2, (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH);
      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;
  end;
end;

end.
