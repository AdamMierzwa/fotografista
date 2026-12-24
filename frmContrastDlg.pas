unit frmContrastDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  uPreviewFit, uTitleBar;

type
  TContrastDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblMode: TLabel;
    rbIncrease: TRadioButton;
    rbDecrease: TRadioButton;
    lblIntensity: TLabel;
    tbAmount: TTrackBar;
    lblValue: TLabel;
    chkClip: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rbIncreaseClick(Sender: TObject);
    procedure rbDecreaseClick(Sender: TObject);
    procedure tbAmountChange(Sender: TObject);
    procedure chkClipClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowContrastDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoContrast(Bitmap: TBitmap; Increase: Boolean; Amount: Integer);

implementation

uses
  uMacros, uEffectScale, uPrefs;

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

procedure DoContrast(Bitmap: TBitmap; Increase: Boolean; Amount: Integer);
var
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
  Factor: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Amount < 1) then Exit;

  if Increase then
    Factor := Power(1.1, Amount)
  else
    Factor := Power(0.9, Amount);

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Row[X].R := Byte(Max(0, Min(255, Round((Row[X].R - 128) * Factor + 128))));
      Row[X].G := Byte(Max(0, Min(255, Round((Row[X].G - 128) * Factor + 128))));
      Row[X].B := Byte(Max(0, Min(255, Round((Row[X].B - 128) * Factor + 128))));
    end;
  end;
end;

function ShowContrastDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TContrastDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TContrastDlg.Create(Application);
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
    // wysokosc przelacznikow z czcionki - w .dfm 20 px, przy 12 pt tekst ma
    // 21 px (kontrola ukladu 2026-11-08); odstep gornych krawedzi w .dfm 26 px
    Dlg.Canvas.Font.Assign(Dlg.rbIncrease.Font);
    Dlg.rbIncrease.Height := Dlg.Canvas.TextHeight('Wg') + 4;
    Dlg.rbDecrease.Height := Dlg.rbIncrease.Height;
    Dlg.Canvas.Font.Assign(Dlg.Font);
    PlaceCheckRow(Dlg, Dlg.chkClip, Dlg.btnOK, Dlg.btnCancel);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'CONTRAST';
      gMacroPending.Params := IntToStr(Ord(Dlg.rbIncrease.Checked)) + '|'
        + IntToStr(Dlg.tbAmount.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TContrastDlg }

procedure TContrastDlg.FormCreate(Sender: TObject);
begin
  tbAmount.Min := 1;
  tbAmount.Max := 10;
  tbAmount.Position := 3;
  rbIncrease.Checked := True;
  lblValue.Caption := '3';

  chkClip.Checked := Prefs.ShowClipping;
end;

procedure TContrastDlg.chkClipClick(Sender: TObject);
begin
  if Prefs.ShowClipping = chkClip.Checked then Exit;
  Prefs.ShowClipping := chkClip.Checked;
  SavePrefs;
  pboxPreview.Invalidate;
end;

procedure TContrastDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TContrastDlg.rbIncreaseClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TContrastDlg.rbDecreaseClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TContrastDlg.tbAmountChange(Sender: TObject);
begin
  lblValue.Caption := IntToStr(tbAmount.Position);
  ApplyPreview;
end;

procedure TContrastDlg.ApplyPreview;
begin
  FWorkingPreview.Assign(FOriginalPreview);
  DoContrast(FWorkingPreview, rbIncrease.Checked, tbAmount.Position);
  pboxPreview.Invalidate;
end;

procedure TContrastDlg.ApplyFull;
begin
  DoContrast(FSourceBmp, rbIncrease.Checked, tbAmount.Position);
end;

procedure TContrastDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH: Integer;
  NewW, NewH: Integer;
  TargetW, TargetH: Integer;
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
        (TargetW - NewW) div 2,
        (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW,
        (TargetH - NewH) div 2 + NewH
      );

      StretchDraw(DestRect, ClipMarkedPreview(BeforeView(FWorkingPreview, FOriginalPreview)));
    end;
  end;
end;

end.
