unit frmAgonyDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uAmiga, uPreviewFit, uTitleBar, uMacros;

type
  TAgonyDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHueTop: TLabel;
    tbHueTop: TTrackBar;
    lblHueTopValue: TLabel;
    lblHueBot: TLabel;
    tbHueBot: TTrackBar;
    lblHueBotValue: TLabel;
    lblBars: TLabel;
    tbBars: TTrackBar;
    lblBarsValue: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure tbHueTopChange(Sender: TObject);
    procedure tbHueBotChange(Sender: TObject);
    procedure tbBarsChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  public
    procedure RefitButtons; override;
  end;

function ShowAgonyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uEffectScale;

{$R *.dfm}

function ShowAgonyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TAgonyDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;

  Dlg := TAgonyDlg.Create(Application);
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

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      gMacroPending.Code := 'AGONY';
      gMacroPending.Params := IntToStr(Dlg.tbHueTop.Position) + '|' + IntToStr(Dlg.tbHueBot.Position) + '|' + IntToStr(Dlg.tbBars.Position);
      Dlg.ApplyFull;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TAgonyDlg }

procedure TAgonyDlg.FormCreate(Sender: TObject);
begin
  tbHueTop.Min := 0; tbHueTop.Max := 360; tbHueTop.Position := 170;
  tbHueBot.Min := 0; tbHueBot.Max := 360; tbHueBot.Position := 0;
  tbBars.Min := 32; tbBars.Max := 256; tbBars.Position := 64;
  lblHueTopValue.Caption := IntToStr(tbHueTop.Position);
  lblHueBotValue.Caption := IntToStr(tbHueBot.Position);
  lblBarsValue.Caption := IntToStr(tbBars.Position);
end;

procedure TAgonyDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TAgonyDlg.tbHueTopChange(Sender: TObject);
begin
  lblHueTopValue.Caption := IntToStr(tbHueTop.Position);
  ApplyPreview;
end;

procedure TAgonyDlg.tbHueBotChange(Sender: TObject);
begin
  lblHueBotValue.Caption := IntToStr(tbHueBot.Position);
  ApplyPreview;
end;

procedure TAgonyDlg.tbBarsChange(Sender: TObject);
begin
  lblBarsValue.Caption := IntToStr(tbBars.Position);
  ApplyPreview;
end;

procedure TAgonyDlg.ApplyPreview;
begin
  FWorkingPreview.Assign(FOriginalPreview);
  ApplyAmigaGradientAgony(FWorkingPreview, tbHueTop.Position, tbHueBot.Position, tbBars.Position);
  pboxPreview.Invalidate;
end;

procedure TAgonyDlg.ApplyFull;
begin
  ApplyAmigaGradientAgony(FSourceBmp, tbHueTop.Position, tbHueBot.Position, tbBars.Position);
end;

// Uklad zwarty: suwaki z lewej, podglad z prawej.
procedure TAgonyDlg.RefitButtons;
begin
  inherited;
  if pboxPreview = nil then Exit;
  LayoutSlidersPreviewRight(Self, pboxPreview,
    [lblHueTop, lblHueBot, lblBars], [tbHueTop, tbHueBot, tbBars],
    [lblHueTopValue, lblHueBotValue, lblBarsValue], btnOK, btnCancel);
end;

procedure TAgonyDlg.pboxPreviewPaint(Sender: TObject);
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
