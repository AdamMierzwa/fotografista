unit frmPhotoLookDlg;

// Fotografia > Kolorystyka ze zdjecia (2026-12-27). Miniatura pokazuje
// zdjecie wzorcowe, suwaki - ile z niego przejac (0 = nic, 100 = wszystko).
// Bez wzorca podglad bez zmian i OK wylaczone. Obliczenia i zapis kroku
// makra: uPhotoLook. Wzorzec i suwaki pamietane do zamkniecia programu.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uPhotoLook;

type
  TPhotoLookDlg = class(TFotoForm)
    btnLoad: TButton;
    pboxRef: TPaintBox;
    lblLight: TLabel;
    tbLight: TTrackBar;
    lblValLight: TLabel;
    lblSat: TLabel;
    tbSat: TTrackBar;
    lblValSat: TLabel;
    lblHue: TLabel;
    tbHue: TTrackBar;
    lblValHue: TLabel;
    pboxPreview: TPaintBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnLoadClick(Sender: TObject);
    procedure SliderChange(Sender: TObject);
    procedure pboxRefPaint(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSource: TLookSource;      // pomiar pelnego zdjecia
    FLook: TPhotoLook;         // pomiar wzorca
    FHasLook: Boolean;
    FRefThumb: TBitmap;        // wzorzec zmniejszony
    FRefShown: TBitmap;        // wzorzec w rozmiarze miniatury na ekranie
    FRefDir: string;
    FUpdating: Boolean;
    function Amounts: TLookAmounts;
    procedure ShowValues;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

function ShowPhotoLookDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  System.Types, System.UITypes, uI18n, uPreviewFit, uMacros, uEffectScale,
  uImageIO, uPrefs;

{$R *.dfm}

const
  cThumbSide = 800;

var
  // ostatni wybor w biezacej sesji programu
  gLastLook: TPhotoLook;
  gLastThumb: TBitmap = nil;
  gLastDir: string = '';
  gLastAmounts: TLookAmounts = (Light: 50; Sat: 50; Hue: 50);

// Kopia zmniejszona do ASide na dluzszym boku.
function SmallCopy(Src: TBitmap; ASide: Integer): TBitmap;
var
  Scale: Double;
begin
  Scale := Min(1.0, ASide / Max(Src.Width, Src.Height));
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(Max(1, Round(Src.Width * Scale)),
      Max(1, Round(Src.Height * Scale)));
    ShrinkToPreview(Src, Result);
  except
    Result.Free;
    raise;
  end;
end;

function ShowPhotoLookDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TPhotoLookDlg;
  SW: TStopwatch;
  Picked: TLookAmounts;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Dlg := TPhotoLookDlg.Create(Application);
  try
    TranslateForm(Dlg);
    Dlg.FOriginalPreview := SmallCopy(Bitmap, 400);
    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FSource := MeasureLookSource(Bitmap);

    Dlg.FUpdating := True;
    Dlg.tbLight.Position := gLastAmounts.Light;
    Dlg.tbSat.Position := gLastAmounts.Sat;
    Dlg.tbHue.Position := gLastAmounts.Hue;
    Dlg.FUpdating := False;
    Dlg.ShowValues;
    Dlg.FRefDir := gLastDir;
    if gLastThumb <> nil then
    begin
      Dlg.FRefThumb := TBitmap.Create;
      Dlg.FRefThumb.Assign(gLastThumb);
      Dlg.FLook := gLastLook;
      Dlg.FHasLook := True;
    end;

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, Dlg.FOriginalPreview.Width,
      Dlg.FOriginalPreview.Height);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      Picked := Dlg.Amounts;
      Screen.Cursor := crHourGlass;
      try
        SW := TStopwatch.StartNew;
        ApplyPhotoLook(Bitmap, Dlg.FSource, Dlg.FLook, Picked);
        ElapsedSec := SW.Elapsed.TotalSeconds;
      finally
        Screen.Cursor := crDefault;
      end;
      gLastLook := Dlg.FLook;
      gLastDir := Dlg.FRefDir;
      gLastAmounts := Picked;
      if gLastThumb = nil then
        gLastThumb := TBitmap.Create;
      gLastThumb.Assign(Dlg.FRefThumb);
      gMacroPending.Code := 'PHOTOLOOK';
      gMacroPending.Params := PhotoLookToParams(Dlg.FLook, Picked);
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TPhotoLookDlg }

procedure TPhotoLookDlg.FormCreate(Sender: TObject);
begin
  btnOK.Enabled := False;
end;

procedure TPhotoLookDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FRefThumb.Free;
  FRefShown.Free;
end;

function TPhotoLookDlg.Amounts: TLookAmounts;
begin
  Result.Light := tbLight.Position;
  Result.Sat := tbSat.Position;
  Result.Hue := tbHue.Position;
end;

procedure TPhotoLookDlg.ShowValues;
begin
  lblValLight.Caption := IntToStr(tbLight.Position);
  lblValSat.Caption := IntToStr(tbSat.Position);
  lblValHue.Caption := IntToStr(tbHue.Position);
end;

// Nieudane wczytanie zostawia poprzedni wzorzec.
procedure TPhotoLookDlg.btnLoadClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  Photo: TBitmap;
begin
  Photo := nil;
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := GetImageFilter;
    Dlg.Options := [ofFileMustExist, ofHideReadOnly, ofEnableSizing];
    if FRefDir <> '' then
      Dlg.InitialDir := FRefDir;
    if not Dlg.Execute(Handle) then Exit;
    FRefDir := ExtractFilePath(Dlg.FileName);
    try
      Screen.Cursor := crHourGlass;
      try
        Photo := LoadImageFile(Dlg.FileName, Prefs.LoadICCProfile);
        Photo.PixelFormat := pf24bit;
        FLook := LookFromSource(MeasureLookSource(Photo));
        FreeAndNil(FRefShown);
        FreeAndNil(FRefThumb);
        FHasLook := False;
        FRefThumb := SmallCopy(Photo, cThumbSide);
        FHasLook := True;
      finally
        Screen.Cursor := crDefault;
      end;
    except
      on E: Exception do
        MessageDlg(T('Cannot load image:') + sLineBreak + E.Message, mtError,
          [mbOK], 0);
    end;
  finally
    Photo.Free;
    Dlg.Free;
  end;
  pboxRef.Invalidate;
  ApplyPreview;
end;

procedure TPhotoLookDlg.SliderChange(Sender: TObject);
begin
  if FUpdating then Exit;
  ShowValues;
  ApplyPreview;
end;

procedure TPhotoLookDlg.ApplyPreview;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  btnOK.Enabled := FHasLook;
  if FHasLook then
    ApplyPhotoLook(FWorkingPreview, FSource, FLook, Amounts);
  pboxPreview.Invalidate;
end;

procedure TPhotoLookDlg.RefitButtons;
var
  M, Y, ColW: Integer;
begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  ColW := SliderColumnW(Self);

  FitButton(btnLoad);
  btnLoad.Left := M;
  btnLoad.Top := M;
  Y := StackBelow(btnLoad, CtrlGap * 2);
  // stale miejsce na miniature, tez pionowa: uklad nie skacze po wczytaniu
  pboxRef.SetBounds(M, Y, ColW, ColW * 2 div 3);
  Y := StackBelow(pboxRef, SectionGap);
  Y := PlaceSliderColumn(Self, M, Y, ColW, [lblLight, lblSat, lblHue],
    [tbLight, tbSat, tbHue], [lblValLight, lblValSat, lblValHue]);

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TPhotoLookDlg.pboxRefPaint(Sender: TObject);
var
  BoxW, BoxH, W, H: Integer;
  Scale: Double;
begin
  BoxW := pboxRef.ClientWidth;
  BoxH := pboxRef.ClientHeight;
  pboxRef.Canvas.Brush.Color := ThemeFace;
  pboxRef.Canvas.FillRect(pboxRef.ClientRect);
  if FRefThumb = nil then
  begin
    // puste miejsce na wzorzec
    pboxRef.Canvas.Brush.Color := clGray;
    pboxRef.Canvas.FrameRect(pboxRef.ClientRect);
    Exit;
  end;
  Scale := Min(1.0, Min(BoxW / FRefThumb.Width, BoxH / FRefThumb.Height));
  W := Max(1, Round(FRefThumb.Width * Scale));
  H := Max(1, Round(FRefThumb.Height * Scale));
  if (FRefShown = nil) or (FRefShown.Width <> W) or (FRefShown.Height <> H) then
  begin
    FreeAndNil(FRefShown);
    FRefShown := SmallCopy(FRefThumb, Max(W, H));
  end;
  pboxRef.Canvas.Draw(0, (BoxH - FRefShown.Height) div 2, FRefShown);
end;

procedure TPhotoLookDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if FWorkingPreview = nil then Exit;
    SrcW := FWorkingPreview.Width;
    SrcH := FWorkingPreview.Height;
    if (SrcW = 0) or (SrcH = 0) then Exit;
    TargetW := pboxPreview.ClientWidth;
    TargetH := pboxPreview.ClientHeight;
    Scale := Min(TargetW / SrcW, TargetH / SrcH);
    NewW := Round(SrcW * Scale);
    NewH := Round(SrcH * Scale);
    StretchDraw(Rect((TargetW - NewW) div 2, (TargetH - NewH) div 2,
      (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH),
      BeforeView(FWorkingPreview, FOriginalPreview));
  end;
end;

initialization

finalization
  FreeAndNil(gLastThumb);

end.
