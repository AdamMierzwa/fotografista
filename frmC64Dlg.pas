unit frmC64Dlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uAmiga, uPreviewFit, uI18n, uTitleBar;

type
  TC64Dlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rgPal: TRadioGroup;
    rgDither: TRadioGroup;
    chkScreen: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rgPalClick(Sender: TObject);
    procedure rgDitherClick(Sender: TObject);
    procedure chkScreenClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowC64Dlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uMacros, uEffectScale;

{$R *.dfm}

function ShowC64Dlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TC64Dlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;

  Dlg := TC64Dlg.Create(Application);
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
    // „Ekran komputera” pod ostatnia ramka, przyciski pod nim
    Dlg.Canvas.Font.Assign(Dlg.chkScreen.Font);
    Dlg.chkScreen.SetBounds(Dlg.rgDither.Left,
      Dlg.StackBelow(Dlg.rgDither, Dlg.RowGap * 2),
      Dlg.Canvas.TextWidth(Dlg.chkScreen.Caption) + GetSystemMetrics(SM_CXMENUCHECK) +
      Dlg.CtrlGap * 2, Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap);
    Dlg.Canvas.Font.Assign(Dlg.Font);
    Dlg.btnOK.Top := Dlg.StackBelow(Dlg.chkScreen, Dlg.SectionGap);
    Dlg.btnCancel.Top := Dlg.btnOK.Top;
    Dlg.FitHeight(Dlg.SectionGap);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'C64';
      gMacroPending.Params := IntToStr(Dlg.rgPal.ItemIndex) + '|' +
        IntToStr(Dlg.rgDither.ItemIndex) + '|' +
        IntToStr(Ord(Dlg.chkScreen.Checked));
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TC64Dlg }

procedure TC64Dlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to rgPal.Items.Count - 1 do
    rgPal.Items[I] := T(rgPal.Items[I]);
  rgPal.ItemIndex := 0;
  for I := 0 to rgDither.Items.Count - 1 do
    rgDither.Items[I] := T(rgDither.Items[I]);
  rgDither.ItemIndex := 0;
  chkScreen.Hint := T('160 × 200 pixels and four colours in each 4 × 8 cell, as on the real screen');
end;

procedure TC64Dlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TC64Dlg.rgPalClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TC64Dlg.rgDitherClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TC64Dlg.chkScreenClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TC64Dlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  // ekran liczony z calego obrazu, zeby pola kolorow byly takie jak w wyniku
  if chkScreen.Checked then
    ApplyC64Screen(FSourceBmp, FWorkingPreview, rgPal.ItemIndex, rgDither.ItemIndex)
  else
  begin
    FWorkingPreview.Assign(FOriginalPreview);
    ApplyC64(FWorkingPreview, rgPal.ItemIndex, rgDither.ItemIndex);
  end;
  pboxPreview.Invalidate;
end;

procedure TC64Dlg.ApplyFull;
begin
  if chkScreen.Checked then
    ApplyC64Screen(FSourceBmp, FSourceBmp, rgPal.ItemIndex, rgDither.ItemIndex)
  else
    ApplyC64(FSourceBmp, rgPal.ItemIndex, rgDither.ItemIndex);
end;

procedure TC64Dlg.pboxPreviewPaint(Sender: TObject);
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
