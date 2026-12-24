unit frmLutDlg;

// Fotografia > Wyglad z pliku LUT (.cube) (BR-29, 2026-12-23). Lista pokazuje
// wyglady z programu (pole Wyglady z programu) i pod nimi wszystkie pliki
// .cube z katalogu wybranego pliku. Uszkodzony plik: powod pod
// suwakiem, podglad bez zmian, OK wylaczone. Odczyt i obliczenia: uLut3D.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  System.Diagnostics, System.IOUtils, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uLut3D;

type
  TLutDlg = class(TFotoForm)
    btnBrowse: TButton;
    lbFiles: TListBox;
    chkBuiltins: TCheckBox;
    lblWarn: TLabel;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblValStrength: TLabel;
    pboxPreview: TPaintBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure lbFilesClick(Sender: TObject);
    procedure chkBuiltinsClick(Sender: TObject);
    procedure tbStrengthChange(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FCurrentDir: string;       // katalog plikow uzytkownika ('' = nie wybrany)
    FPaths: TArray<string>;    // sciezki pozycji listy, takze "builtin:KOD"
    FFilePath: string;
    FLut: TLutData;
    FUpdating: Boolean;
    procedure PopulateList(const ASelect: string);
    function LoadSelectedFile(const APath: string; AQuiet: Boolean): Boolean;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

function ShowLutDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

var
  // katalog ostatnio wybranego pliku .cube; takze import makr (fMain)
  gLutLastDir: string = '';

implementation

uses
  System.Types, System.UITypes, uI18n, uPreviewFit, uMacros, uEffectScale,
  uPrefs;

{$R *.dfm}

const
  // komunikaty pod suwakiem (LoadCubeLut i uwaga o plikach Log)
  cLutNotes: array[0..6] of string = (
    'Note: this table strongly increases contrast (may be intended for Log video).',
    'This file contains both a 1D and a 3D table (unsupported).',
    'Unsupported table size (3D: 2-65, 1D: 2-65536).',
    'Invalid .cube file: invalid input range.',
    'Invalid .cube file: invalid number in colour table.',
    'Invalid .cube file: missing LUT size.',
    'Invalid .cube file: wrong number of entries in the table.');

var
  // ostatni wybor w biezacej sesji programu
  gLutLastFile: string = '';
  gLutLastStrength: Integer = 100;

function ShowLutDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TLutDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TLutDlg.Create(Application);
  try
    TranslateForm(Dlg);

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

    Dlg.FUpdating := True;
    Dlg.tbStrength.Position := EnsureRange(gLutLastStrength, 0, 100);
    Dlg.lblValStrength.Caption := IntToStr(Dlg.tbStrength.Position) + '%';
    Dlg.chkBuiltins.Checked := Prefs.LutBuiltins;
    Dlg.FUpdating := False;

    Dlg.FCurrentDir := gLutLastDir;
    Dlg.PopulateList(gLutLastFile);
    if Dlg.lbFiles.ItemIndex >= 0 then
      Dlg.LoadSelectedFile(gLutLastFile, True);

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      ApplyLutToBitmap(Bitmap, Dlg.FLut, Dlg.tbStrength.Position);
      gLutLastFile := Dlg.FFilePath;
      gLutLastDir := Dlg.FCurrentDir;
      gLutLastStrength := Dlg.tbStrength.Position;
      gMacroPending.Code := 'LUT3D';
      gMacroPending.Params := LutEsc(Dlg.FFilePath) + '|' +
        IntToStr(Dlg.tbStrength.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TLutDlg }

procedure TLutDlg.FormCreate(Sender: TObject);
begin
  FLut.Clear;
  tbStrength.Min := 0;
  tbStrength.Max := 100;
  tbStrength.Position := 100;
  lblValStrength.Caption := '100%';
  lblWarn.Caption := '';
  btnOK.Enabled := False;
end;

procedure TLutDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

// Lista od nowa: wyglady z programu, pod nimi pliki z FCurrentDir. Zaznaczona
// zostaje pozycja ASelect, gdy jest na liscie.
procedure TLutDlg.PopulateList(const ASelect: string);
var
  SL: TStringList;
  F: string;
  I: Integer;
begin
  FPaths := nil;
  if chkBuiltins.Checked then
    for I := 0 to LutBuiltinCount - 1 do
      FPaths := FPaths + [LutBuiltinPath(I)];
  if (FCurrentDir <> '') and TDirectory.Exists(FCurrentDir) then
  begin
    SL := TStringList.Create;
    try
      for F in TDirectory.GetFiles(FCurrentDir, '*.cube',
        TSearchOption.soTopDirectoryOnly) do
        SL.Add(F);
      SL.Sort;
      FPaths := FPaths + SL.ToStringArray;
    finally
      SL.Free;
    end;
  end;

  FUpdating := True;
  lbFiles.Items.BeginUpdate;
  try
    lbFiles.Items.Clear;
    for F in FPaths do
      lbFiles.Items.Add(LutDisplayName(F));
    lbFiles.ItemIndex := -1;
    for I := 0 to High(FPaths) do
      if SameText(FPaths[I], ASelect) then
      begin
        lbFiles.ItemIndex := I;
        Break;
      end;
  finally
    lbFiles.Items.EndUpdate;
    FUpdating := False;
  end;
end;

function TLutDlg.LoadSelectedFile(const APath: string; AQuiet: Boolean): Boolean;
var
  NewLut: TLutData;
  Err: string;
begin
  Result := False;
  if not LoadCubeLut(APath, NewLut, Err) then
  begin
    FLut.Clear;
    FFilePath := '';
    if AQuiet then
      lblWarn.Caption := ''
    else
      lblWarn.Caption := Err;
    Exit;
  end;
  FLut := NewLut;
  FFilePath := APath;
  if FLut.IsLogLike then
    lblWarn.Caption := T(cLutNotes[0])
  else
    lblWarn.Caption := '';
  Result := True;
end;

procedure TLutDlg.btnBrowseClick(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := '3D LUT (*.cube)|*.cube';
    Dlg.Options := Dlg.Options + [ofFileMustExist];
    if FCurrentDir <> '' then
      Dlg.InitialDir := FCurrentDir;
    if Dlg.Execute(Handle) then
    begin
      FCurrentDir := ExtractFilePath(Dlg.FileName);
      PopulateList(Dlg.FileName);
      LoadSelectedFile(Dlg.FileName, False);
      ApplyPreview;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TLutDlg.lbFilesClick(Sender: TObject);
var
  Path: string;
begin
  if FUpdating then Exit;
  if (lbFiles.ItemIndex < 0) or (lbFiles.ItemIndex > High(FPaths)) then Exit;
  Path := FPaths[lbFiles.ItemIndex];
  if SameText(Path, FFilePath) and FLut.IsValid then Exit;
  LoadSelectedFile(Path, False);
  ApplyPreview;
end;

procedure TLutDlg.chkBuiltinsClick(Sender: TObject);
begin
  if FUpdating then Exit;
  Prefs.LutBuiltins := chkBuiltins.Checked;
  SavePrefs;
  PopulateList(FFilePath);
  // wybrany wyglad zniknal z listy - zdjecie znow bez zmian
  if (lbFiles.ItemIndex < 0) and LutIsBuiltin(FFilePath) then
  begin
    FLut.Clear;
    FFilePath := '';
    lblWarn.Caption := '';
    ApplyPreview;
  end;
end;

procedure TLutDlg.tbStrengthChange(Sender: TObject);
begin
  lblValStrength.Caption := IntToStr(tbStrength.Position) + '%';
  if not FUpdating then ApplyPreview;
end;

procedure TLutDlg.ApplyPreview;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  btnOK.Enabled := FLut.IsValid;
  if FLut.IsValid then
    ApplyLutToBitmap(FWorkingPreview, FLut, tbStrength.Position);
  pboxPreview.Invalidate;
end;

procedure TLutDlg.RefitButtons;
var
  M, Y, ColW, TH, ListH, WarnH, I: Integer;
  R: TRect;
  S: string;
begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  ColW := SliderColumnW(Self);

  FitButton(btnBrowse);
  btnBrowse.Left := M;
  btnBrowse.Top := M;
  Y := StackBelow(btnBrowse, CtrlGap * 2);

  // wszystkie wyglady z programu i dwa pliki bez przewijania
  ListH := lbFiles.ItemHeight * (LutBuiltinCount + 2) + 8;
  lbFiles.SetBounds(M, Y, ColW, ListH);
  Y := StackBelow(lbFiles, CtrlGap * 2);
  chkBuiltins.SetBounds(M, Y, ColW, TH + CtrlGap);
  Y := StackBelow(chkBuiltins, SectionGap);

  Y := PlaceSliderColumn(Self, M, Y, ColW,
    [lblStrength], [tbStrength], [lblValStrength]);
  Y := Y + CtrlGap * 2;

  // Stale miejsce pod suwakiem na najdluzszy z komunikatow w biezacym jezyku:
  // uklad nie skacze przy przechodzeniu po liscie, tekst nie jest uciety
  WarnH := TH * 2;
  for I := 0 to High(cLutNotes) do
  begin
    S := T(cLutNotes[I]);
    R := Rect(0, 0, ColW, 0);
    DrawText(Canvas.Handle, PChar(S), Length(S), R,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    WarnH := Max(WarnH, R.Height);
  end;
  Inc(WarnH, 4);
  lblWarn.Visible := True;
  lblWarn.SetBounds(M, Y, ColW, WarnH);
  Y := StackBelow(lblWarn, SectionGap);

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TLutDlg.pboxPreviewPaint(Sender: TObject);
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

end.
