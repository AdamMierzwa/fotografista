unit frmAssignProfileDlg;

// Korektor > Przypisz profil kolorow (BR-16, 2026-12-19). Plik zapisany
// w Adobe RGB / Display P3 / ProPhoto RGB bez osadzonego profilu wyglada
// w programie blado. Polecenie przelicza piksele z wybranego profilu do sRGB
// tak, jakby profil byl osadzony w pliku - ta sama funkcja co przy otwieraniu
// (uImageIO.ApplyICCToBitmapRGB, metoda i BPC z ustawien). Zawsze caly obraz:
// profil dotyczy pliku, nie fragmentu. Profile wbudowane buduje lcms2
// (uColorICM.BuildRGBSpaceProfile), bez dolaczonych plikow ICC.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  System.Diagnostics, System.IOUtils, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, uTitleBar;

type
  TAssignProfileDlg = class(TFotoForm)
    lblSpace: TLabel;
    rgSpace: TRadioGroup;
    btnBrowse: TButton;
    lblFile: TLabel;
    pboxPreview: TPaintBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormDestroy(Sender: TObject);
    procedure rgSpaceClick(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    // profile przestrzeni wbudowanych, budowane przy pierwszym wyborze
    FSpaceProfiles: array[0..2] of TBytes;
    FFileProfile: TBytes;
    FFilePath: string;
    FLastIndex: Integer;
    FUpdating: Boolean;
    function CurrentProfile: TBytes;
    function LoadProfileFile(const APath: string; AQuiet: Boolean): Boolean;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

// Okno wyboru profilu i przeliczenie Bitmap (pf24bit) do sRGB. APreselect >= 0:
// pozycja zaznaczona na starcie (EXIF R03 - Adobe RGB); -1 - ostatni wybor.
function ShowAssignProfileDlg(Bitmap: TBitmap; APreselect: Integer;
  out ElapsedSec: Double): Boolean;

// True, gdy EXIF pliku wskazuje Adobe RGB: ColorSpace (0xA001) = 0xFFFF
// i indeks interoperacyjnosci 'R03' (DCF) - jak w oknie informacji o obrazie
// (frmFileInfoDlg, ExifColorSpaceName). Profilu ICC nie sprawdza.
function ExifSaysAdobeRGB(const APath: string): Boolean;

implementation

uses
  System.UITypes, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.GDIPOBJ, uI18n, uPreviewFit, uColorICM, uImageIO,
  uMacros;

{$R *.dfm}

const
  cFileItem = 3;   // pozycja "Z pliku ICC..."

var
  // ostatni wybor w biezacej sesji programu
  gAssignLastIndex: Integer = 0;
  gAssignLastFile: string = '';

function ExifSaysAdobeRGB(const APath: string): Boolean;

  // wartosc znacznika liczbowego (SHORT/LONG) albo tekstu (pierwsze 3 bajty)
  function TagWord(AImg: TGPImage; AId: PROPID; out AValue: Cardinal): Boolean;
  var
    Sz: UINT;
    B: PPropertyItem;
  begin
    Result := False;
    AValue := 0;
    Sz := AImg.GetPropertyItemSize(AId);
    if Sz = 0 then Exit;
    GetMem(B, Sz);
    try
      if AImg.GetPropertyItem(AId, Sz, B) <> Ok then Exit;
      if (B.type_ = 3) and (B.length >= 2) then AValue := PWord(B.value)^
      else if (B.type_ = 4) and (B.length >= 4) then AValue := PCardinal(B.value)^
      else if (B.type_ = 2) and (B.length >= 3) then
        AValue := PByte(B.value)[0] or (PByte(B.value)[1] shl 8) or
          (PByte(B.value)[2] shl 16)
      else Exit;
      Result := True;
    finally
      FreeMem(B);
    end;
  end;

var
  Img: TGPImage;
  V, Idx: Cardinal;
begin
  Result := False;
  if (APath = '') or not FileExists(APath) then Exit;
  try
    Img := TGPImage.Create(APath);
    try
      if Img.GetLastStatus <> Ok then Exit;
      Result := TagWord(Img, $A001, V) and (V = $FFFF) and
        TagWord(Img, $5041, Idx) and
        (Idx = Cardinal(Ord('R') or (Ord('0') shl 8) or (Ord('3') shl 16)));
    finally
      Img.Free;
    end;
  except
    Result := False;
  end;
end;

function ShowAssignProfileDlg(Bitmap: TBitmap; APreselect: Integer;
  out ElapsedSec: Double): Boolean;
var
  Dlg: TAssignProfileDlg;
  Scale: Double;
  pw, ph, Start: Integer;
  SW: TStopwatch;
  Prof: TBytes;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TAssignProfileDlg.Create(Application);
  try
    Dlg.lblSpace.Caption := T('Image saved in colour space') + LabelColon;
    Dlg.rgSpace.Items.Clear;
    Dlg.rgSpace.Items.Add('Adobe RGB (1998)');
    Dlg.rgSpace.Items.Add('Display P3');
    Dlg.rgSpace.Items.Add('ProPhoto RGB');
    Dlg.rgSpace.Items.Add(T('From ICC file...'));
    Dlg.lblFile.Caption := '';

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));
    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(pw, ph);
    Dlg.FOriginalPreview.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);
    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(pw, ph);

    // wybor startowy: EXIF R03, inaczej ostatni (plik ICC - jesli jest)
    if APreselect >= 0 then
      Start := APreselect
    else
      Start := gAssignLastIndex;
    if (Start = cFileItem) and not Dlg.LoadProfileFile(gAssignLastFile, True) then
      Start := 0;
    if (Start < 0) or (Start > cFileItem) then
      Start := 0;
    Dlg.FUpdating := True;
    Dlg.rgSpace.ItemIndex := Start;
    Dlg.FUpdating := False;
    Dlg.FLastIndex := Start;
    Dlg.btnBrowse.Enabled := Start = cFileItem;

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      Prof := Dlg.CurrentProfile;
      SW := TStopwatch.StartNew;
      if ApplyICCToBitmapRGB(Bitmap, Prof) then
      begin
        gAssignLastIndex := Dlg.rgSpace.ItemIndex;
        if Dlg.FFilePath <> '' then
          gAssignLastFile := Dlg.FFilePath;
        ElapsedSec := SW.Elapsed.TotalSeconds;
        Result := True;
      end
      else if not ColorEngineAvailable then
        MessageDlg(T('The lcms2.dll file is missing from the program folder.'),
          mtError, [mbOK], 0);
    end;
  finally
    Dlg.Free;
  end;
end;

{ TAssignProfileDlg }

procedure TAssignProfileDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

function TAssignProfileDlg.CurrentProfile: TBytes;
var
  I: Integer;
begin
  Result := nil;
  I := rgSpace.ItemIndex;
  if I = cFileItem then
    Result := FFileProfile
  else if (I >= 0) and (I < cFileItem) then
  begin
    if Length(FSpaceProfiles[I]) = 0 then
      FSpaceProfiles[I] := BuildRGBSpaceProfile(TRGBSpace(I));
    Result := FSpaceProfiles[I];
  end;
end;

// Profil RGB z pliku .icc/.icm. AQuiet - bez komunikatu (ostatni plik
// z poprzedniego uzycia, ktorego juz nie ma).
function TAssignProfileDlg.LoadProfileFile(const APath: string;
  AQuiet: Boolean): Boolean;
var
  B: TBytes;
begin
  Result := False;
  if (APath = '') or not FileExists(APath) then Exit;
  try
    B := TFile.ReadAllBytes(APath);
  except
    if not AQuiet then
      MessageDlg(Format(T('Cannot load: %s'), [APath]), mtError, [mbOK], 0);
    Exit;
  end;
  if not ProfileHasSpace(B, 'RGB ') then
  begin
    if not AQuiet then
      MessageDlg(T('The selected file is not an RGB colour profile.'),
        mtError, [mbOK], 0);
    Exit;
  end;
  FFileProfile := B;
  FFilePath := APath;
  lblFile.Caption := ExtractFileName(APath);
  lblFile.Hint := APath;
  Result := True;
end;

procedure TAssignProfileDlg.rgSpaceClick(Sender: TObject);
begin
  if FUpdating then Exit;
  btnBrowse.Enabled := rgSpace.ItemIndex = cFileItem;
  // "Z pliku ICC..." bez wczytanego pliku: od razu wybor pliku; Anuluj albo
  // zly plik - wraca poprzedni wybor
  if (rgSpace.ItemIndex = cFileItem) and (Length(FFileProfile) = 0) then
  begin
    btnBrowseClick(btnBrowse);
    if Length(FFileProfile) = 0 then
    begin
      FUpdating := True;
      rgSpace.ItemIndex := FLastIndex;
      FUpdating := False;
      btnBrowse.Enabled := FLastIndex = cFileItem;
      Exit;
    end;
  end;
  FLastIndex := rgSpace.ItemIndex;
  ApplyPreview;
end;

procedure TAssignProfileDlg.btnBrowseClick(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := '*.icc;*.icm|*.icc;*.icm';
    Dlg.Options := Dlg.Options + [ofFileMustExist];
    if FFilePath <> '' then
      Dlg.InitialDir := ExtractFilePath(FFilePath);
    if Dlg.Execute(Handle) and LoadProfileFile(Dlg.FileName, False) then
      if rgSpace.ItemIndex = cFileItem then
        ApplyPreview;
  finally
    Dlg.Free;
  end;
end;

procedure TAssignProfileDlg.ApplyPreview;
var
  Prof: TBytes;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  Prof := CurrentProfile;
  btnOK.Enabled := (Length(Prof) > 0) and
    ApplyICCToBitmapRGB(FWorkingPreview, Prof);
  pboxPreview.Invalidate;
end;

// Uklad zwarty: wybor przestrzeni z lewej, podglad z prawej (wzorzec
// TUsunTloDlg.RefitButtons), okno z zawartosci.
procedure TAssignProfileDlg.RefitButtons;
var
  M, Y, ColW, TH, RadW, I: Integer;
begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  RadW := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 4;
  ColW := Max(Canvas.TextWidth('W') * 14, Canvas.TextWidth(lblSpace.Caption));
  for I := 0 to rgSpace.Items.Count - 1 do
    ColW := Max(ColW, Canvas.TextWidth(rgSpace.Items[I]) + RadW + 10);

  lblSpace.Left := M;
  lblSpace.Top := M;
  Y := StackBelow(lblSpace, CtrlGap);
  rgSpace.SetBounds(M, Y, ColW, rgSpace.Height);
  FitRadioGroupHeight(rgSpace);
  Y := StackBelow(rgSpace, CtrlGap);
  FitButton(btnBrowse);
  btnBrowse.Left := M;
  btnBrowse.Top := Y;
  Y := StackBelow(btnBrowse, CtrlGap);
  lblFile.SetBounds(M, Y, ColW, TH + 2);
  Y := StackBelow(lblFile, SectionGap);

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TAssignProfileDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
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

end.
