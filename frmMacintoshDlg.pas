unit frmMacintoshDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uAmiga, uPreviewFit, uI18n, uTitleBar;

type
  TMacintoshDlg = class(TFotoForm)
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
    FScreenNo: Integer;   // 0 = wylaczony, 1 = 512 x 342, 2 = 640 x 480
    procedure FillScreens;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowMacintoshDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uMacros, uEffectScale;

{$R *.dfm}

function ShowMacintoshDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TMacintoshDlg;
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

  Dlg := TMacintoshDlg.Create(Application);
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
    // dluzsze napisy (np. hiszpanski) przy 12 pt: okno szersze, nie uciety napis
    I := Dlg.cbScreen.Left + Dlg.cbScreen.Width - Dlg.rgDither.Left - Dlg.rgDither.Width;
    if I > 0 then
    begin
      Dlg.ClientWidth := Dlg.ClientWidth + I;
      Dlg.rgPal.Width := Dlg.rgPal.Width + I;
      Dlg.rgDither.Width := Dlg.rgDither.Width + I;
      Dlg.CenterHorizontally(Dlg.pboxPreview);
      Dlg.AlignButtonsRight([Dlg.btnOK, Dlg.btnCancel], Dlg.rgDither.Left);
    end;
    Dlg.btnOK.Top := Dlg.StackBelow(Dlg.cbScreen, Dlg.SectionGap);
    Dlg.btnCancel.Top := Dlg.btnOK.Top;
    Dlg.FitHeight(Dlg.SectionGap);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'MACINTOSH';
      gMacroPending.Params := IntToStr(Dlg.rgPal.ItemIndex) + '|' +
        IntToStr(Ord(Dlg.rgDither.ItemIndex = 0)) + '|' +
        IntToStr(Dlg.FScreenNo);   // paleta|roztrzasanie|ekran
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TMacintoshDlg }

procedure TMacintoshDlg.FormCreate(Sender: TObject);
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
  FillScreens;
  cbScreen.Hint := T('The photo keeps its size, the screen pixels are enlarged');
end;

procedure TMacintoshDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

// Lista ekranow zalezna od palety: ekran 512 x 342 byl tylko czarno-bialy.
// Przy zmianie na palete kolorowa 512 x 342 przechodzi w 640 x 480.
procedure TMacintoshDlg.FillScreens;
begin
  cbScreen.Items.Clear;
  cbScreen.Items.Add(T('Off'));
  if rgPal.ItemIndex <= 0 then
    cbScreen.Items.Add(T('512 × 342 (early Macintosh)'))
  else if FScreenNo = 1 then
    FScreenNo := 2;
  cbScreen.Items.Add('640 × 480 (Macintosh II)');
  if rgPal.ItemIndex <= 0 then
    cbScreen.ItemIndex := FScreenNo
  else
    cbScreen.ItemIndex := FScreenNo div 2;
end;

procedure TMacintoshDlg.rgPalClick(Sender: TObject);
begin
  FillScreens;
  ApplyPreview;
end;

procedure TMacintoshDlg.rgDitherClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TMacintoshDlg.cbScreenChange(Sender: TObject);
begin
  FScreenNo := Max(0, cbScreen.ItemIndex);
  if rgPal.ItemIndex > 0 then
    FScreenNo := FScreenNo * 2;
  ApplyPreview;
end;

procedure TMacintoshDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  // ekran liczony z calego obrazu, zeby piksele byly takie jak w wyniku
  ApplyMacintoshScreen(FSourceBmp, FWorkingPreview, rgPal.ItemIndex,
    rgDither.ItemIndex = 0, FScreenNo);
  pboxPreview.Invalidate;
end;

procedure TMacintoshDlg.ApplyFull;
begin
  ApplyMacintoshScreen(FSourceBmp, FSourceBmp, rgPal.ItemIndex,
    rgDither.ItemIndex = 0, FScreenNo);
end;

procedure TMacintoshDlg.pboxPreviewPaint(Sender: TObject);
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
