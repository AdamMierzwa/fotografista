unit frmPaletteDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  uI18n, uPreviewFit, uTitleBar;

type
  // paleta Amigi albo HAM na calej bitmapie; Dither bez znaczenia, gdy efekt
  // go nie ma (wtedy ADitherChoice = False)
  TApplyPaletteProc = reference to procedure(Bitmap: TBitmap; Dither: Boolean);

  TPaletteDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rgDither: TRadioGroup;
    lblScreen: TLabel;
    cbScreen: TComboBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rgDitherClick(Sender: TObject);
    procedure cbScreenChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;   // cale zdjecie, wlasnosc wywolujacego
    FApplyProc: TApplyPaletteProc;
    procedure ApplyPreview;
  end;

function ShowPaletteDlg(const ATitle: string; Bitmap: TBitmap;
  const ApplyProc: TApplyPaletteProc; ADitherChoice: Boolean;
  out UseDither: Boolean; out ScreenNo: Integer): Boolean;

implementation

uses
  uRetroScreen;

{$R *.dfm}

procedure TPaletteDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to rgDither.Items.Count - 1 do
    rgDither.Items[I] := T(rgDither.Items[I]);
  rgDither.ItemIndex := 0;
  rgDither.OnClick := rgDitherClick;
  lblScreen.Caption := T('Computer screen') + LabelColon;
  cbScreen.Items.Clear;
  cbScreen.Items.Add(T('Off'));
  cbScreen.Items.Add('320 × 256 (PAL)');
  cbScreen.Items.Add('640 × 512 (Double PAL)');
  cbScreen.ItemIndex := 0;
  cbScreen.Hint := T('The photo keeps its size, the screen pixels are enlarged');
end;

procedure TPaletteDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TPaletteDlg.rgDitherClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TPaletteDlg.cbScreenChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TPaletteDlg.ApplyPreview;
var
  Dither: Boolean;
begin
  if not Assigned(FOriginalPreview) then Exit;
  Dither := rgDither.ItemIndex = 0;
  FWorkingPreview.Assign(FOriginalPreview);
  // ApplyProc changes pixel format to palette — ignore errors on preview
  try
    // ekran liczony z calego zdjecia, zeby piksele byly takie jak w wyniku
    ApplyAmigaScreen(FSourceBmp, FWorkingPreview, cbScreen.ItemIndex,
      procedure(B: TBitmap)
      begin
        FApplyProc(B, Dither);
      end);
  except
  end;
  pboxPreview.Invalidate;
end;

procedure TPaletteDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if Assigned(FWorkingPreview) and (FWorkingPreview.Width > 0) then
    begin
      SrcW := FWorkingPreview.Width;
      SrcH := FWorkingPreview.Height;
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

function ShowPaletteDlg(const ATitle: string; Bitmap: TBitmap;
  const ApplyProc: TApplyPaletteProc; ADitherChoice: Boolean;
  out UseDither: Boolean; out ScreenNo: Integer): Boolean;
var
  Dlg: TPaletteDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  I, CbW: Integer;
  Above: TControl;
begin
  Result := False;
  UseDither := True;
  ScreenNo := 0;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;

  Dlg := TPaletteDlg.Create(Application);
  try
    Dlg.Caption := ATitle;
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
    // ramka z wysokoscia z czcionki, przyciski pod nia z odstepem - w .dfm
    // ramka (do 396 px) nachodzila na przyciski (od 391 px), przy 12 pt
    // kolka lezaly na dolnej krawedzi (jak Inne retrokomputery)
    Dlg.FitRadioGroupHeight(Dlg.rgDither);
    // „Ekran komputera” w jednym wierszu: etykieta, obok lista
    Dlg.rgDither.Visible := ADitherChoice;
    if ADitherChoice then
      Above := Dlg.rgDither
    else
      Above := Dlg.pboxPreview;
    Dlg.Canvas.Font.Assign(Dlg.cbScreen.Font);
    CbW := 0;
    for I := 0 to Dlg.cbScreen.Items.Count - 1 do
      CbW := Max(CbW, Dlg.Canvas.TextWidth(Dlg.cbScreen.Items[I]));
    Dlg.Canvas.Font.Assign(Dlg.Font);
    Dlg.cbScreen.Top := Dlg.StackBelow(Above, Dlg.SectionGap);
    Dlg.lblScreen.Left := Dlg.rgDither.Left;
    Dlg.lblScreen.Top := Dlg.cbScreen.Top +
      (Dlg.cbScreen.Height - Dlg.lblScreen.Height) div 2;
    Dlg.cbScreen.Left := Dlg.lblScreen.Left + Dlg.lblScreen.Width + Dlg.CtrlGap * 2;
    Dlg.cbScreen.Width := CbW + GetSystemMetrics(SM_CXVSCROLL) + Dlg.CtrlGap * 4;
    Dlg.btnOK.Top := Dlg.StackBelow(Dlg.cbScreen, Dlg.SectionGap);
    Dlg.btnCancel.Top := Dlg.btnOK.Top;
    Dlg.FitHeight(Dlg.SectionGap);

    Dlg.rgDither.ItemIndex := 0;
    Dlg.FApplyProc := ApplyProc;
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      UseDither := (Dlg.rgDither.ItemIndex = 0);
      ScreenNo := Dlg.cbScreen.ItemIndex;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
