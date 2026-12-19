unit frmPrintPreviewDlg;

// Podglad wydruku (2026-12-05): wybor profilu druku i kontroli gamy. Samo
// przeliczanie robi fMain (TICMProofer z uColorICM) - tylko na ekranie, obraz
// sie nie zmienia.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  uI18n, uTitleBar, uColorICM;

type
  TPrintPreviewDlg = class(TFotoForm)
    chkShow: TCheckBox;
    lblProfile: TLabel;
    cmbProfile: TComboBox;
    btnBrowse: TButton;
    chkGamut: TCheckBox;
    lblIntent: TLabel;
    cmbIntent: TComboBox;
    chkBPC: TCheckBox;
    lblInfo: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnBrowseClick(Sender: TObject);
    procedure cmbIntentChange(Sender: TObject);
  private
    FPaths: TArray<string>;   // pelne sciezki, rownolegle do cmbProfile.Items
    FExport: Boolean;         // Eksport CMYK do druku: bez pol wyboru
    FBPCChoice: Boolean;      // wybor kompensacji czerni sprzed metody absolutnej
    procedure AddProfile(const APath: string; ASelect: Boolean);
    function SelectedPath: string;
    procedure FillIntents;
    procedure SyncBPCState;
    function BPCResult: Boolean;
  public
    procedure RefitButtons; override;
  end;

// AShow / AProfilePath / AGamut / AIntent / ABPC: stan wejsciowy i wynik. False = Anuluj.
function ShowPrintPreviewDlg(var AShow: Boolean; var AProfilePath: string;
  var AGamut: Boolean; var AIntent: Integer; var ABPC: Boolean): Boolean;
// Eksport CMYK do druku (BR-20): to samo okno z samym wyborem profilu.
// AProfilePath/AIntent/ABPC: stan wejsciowy i wynik. False = Anuluj.
function ShowCMYKExportDlg(var AProfilePath: string; var AIntent: Integer;
  var ABPC: Boolean): Boolean;

implementation

{$R *.dfm}

const
  cDefaultProof = 'CoatedFOGRA39.icc';

procedure TPrintPreviewDlg.FillIntents;
begin
  cmbIntent.Items.BeginUpdate;
  try
    cmbIntent.Items.Clear;
    cmbIntent.Items.Add(T('Perceptual'));
    cmbIntent.Items.Add(T('Relative colorimetric (default)'));
    cmbIntent.Items.Add(T('Saturation (graphics)'));
    cmbIntent.Items.Add(T('Absolute colorimetric'));
  finally
    cmbIntent.Items.EndUpdate;
  end;
end;

procedure TPrintPreviewDlg.SyncBPCState;
begin
  // BPC nie ma sensu przy intencji absolutnej: pole odznaczone i wyszarzone,
  // a wybor uzytkownika zapamietany i przywracany po zmianie metody.
  if NormalizeICCIntent(cmbIntent.ItemIndex) = 3 then
  begin
    if chkBPC.Enabled then
      FBPCChoice := chkBPC.Checked;
    chkBPC.Checked := False;
    chkBPC.Enabled := False;
  end
  else if not chkBPC.Enabled then
  begin
    chkBPC.Enabled := True;
    chkBPC.Checked := FBPCChoice;
  end;
end;

// Do ustawien: przy metodzie absolutnej zostaje wybor sprzed niej (lcms i tak
// pomija wtedy kompensacje), zeby po powrocie do innej metody byl ten sam.
function TPrintPreviewDlg.BPCResult: Boolean;
begin
  if chkBPC.Enabled then
    Result := chkBPC.Checked
  else
    Result := FBPCChoice;
end;

procedure TPrintPreviewDlg.cmbIntentChange(Sender: TObject);
begin
  SyncBPCState;
end;

procedure TPrintPreviewDlg.AddProfile(const APath: string; ASelect: Boolean);
var
  I: Integer;
begin
  for I := 0 to High(FPaths) do
    if SameText(FPaths[I], APath) then
    begin
      if ASelect then cmbProfile.ItemIndex := I;
      Exit;
    end;
  FPaths := FPaths + [APath];
  cmbProfile.Items.Add(ExtractFileName(APath));
  if ASelect then
    cmbProfile.ItemIndex := cmbProfile.Items.Count - 1;
end;

function TPrintPreviewDlg.SelectedPath: string;
begin
  if (cmbProfile.ItemIndex >= 0) and (cmbProfile.ItemIndex <= High(FPaths)) then
    Result := FPaths[cmbProfile.ItemIndex]
  else
    Result := '';
end;

// Profil z dysku: sprawdzany od razu (transformacja mscms), zeby blad wyszedl
// tutaj, a nie po zamknieciu okna.
procedure TPrintPreviewDlg.btnBrowseClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  P: TObject;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := '*.icc;*.icm|*.icc;*.icm';
    Dlg.Options := Dlg.Options + [ofFileMustExist];
    if SelectedPath <> '' then
      Dlg.InitialDir := ExtractFilePath(SelectedPath);
    if not Dlg.Execute then Exit;
    // eksport: tylko profil CMYK (TICMSeparator sprawdza przestrzen)
    if FExport then
      P := TICMSeparator.CreateFor(Dlg.FileName)
    else
      P := TICMProofer.CreateFor(Dlg.FileName, False);
    if P = nil then
    begin
      MessageDlg(Format(T('Cannot load: %s'), [Dlg.FileName]), mtError, [mbOK], 0);
      Exit;
    end;
    P.Free;
    AddProfile(Dlg.FileName, True);
    RefitButtons;
  finally
    Dlg.Free;
  end;
end;

// Uklad z zawartosci, wzor frmPerformanceDlg.RefitButtons.
procedure TPrintPreviewDlg.RefitButtons;
var
  I, TH, Check, Margin, ComboW, ContentW: Integer;
  AnchorTop: Integer;
begin
  inherited;
  Margin := CtrlGap * 3;
  TH := Canvas.TextHeight('Wg');
  Check := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;

  chkShow.SetBounds(Margin, Margin, Canvas.TextWidth(chkShow.Caption) + Check, TH + 4);

  lblProfile.Left := Margin;
  if FExport then
    lblProfile.Top := Margin
  else
    lblProfile.Top := chkShow.Top + chkShow.Height + SectionGap;

  ComboW := Canvas.TextWidth('W') * 16;
  for I := 0 to cmbProfile.Items.Count - 1 do
    ComboW := Max(ComboW, Canvas.TextWidth(cmbProfile.Items[I]) +
      GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4);
  for I := 0 to cmbIntent.Items.Count - 1 do
    ComboW := Max(ComboW, Canvas.TextWidth(cmbIntent.Items[I]) +
      GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4);
  cmbProfile.SetBounds(Margin, lblProfile.Top + lblProfile.Height + RowGap,
    ComboW, cmbProfile.Height);
  FitButton(btnBrowse);
  btnBrowse.Left := cmbProfile.Left + cmbProfile.Width + CtrlGap * 2;
  btnBrowse.Top := cmbProfile.Top + (cmbProfile.Height - btnBrowse.Height) div 2;

  chkGamut.SetBounds(Margin, cmbProfile.Top + cmbProfile.Height + SectionGap,
    Canvas.TextWidth(chkGamut.Caption) + Check, TH + 4);

  if FExport then
    AnchorTop := cmbProfile.Top + cmbProfile.Height + SectionGap
  else
    AnchorTop := chkGamut.Top + chkGamut.Height + SectionGap;

  lblIntent.Left := Margin;
  lblIntent.Top := AnchorTop;
  cmbIntent.SetBounds(Margin, lblIntent.Top + lblIntent.Height + RowGap,
    ComboW, cmbIntent.Height);
  chkBPC.SetBounds(Margin, cmbIntent.Top + cmbIntent.Height + SectionGap,
    Canvas.TextWidth(chkBPC.Caption) + Check, TH + 4);

  ContentW := btnBrowse.Left + btnBrowse.Width - Margin;
  ContentW := Max(ContentW, chkBPC.Width);
  if not FExport then
  begin
    ContentW := Max(ContentW, chkShow.Width);
    ContentW := Max(ContentW, chkGamut.Width);
  end;

  // zawijany opis: szerokosc z zawartosci, wysokosc liczy AutoSize
  lblInfo.Left := Margin;
  lblInfo.Top := chkBPC.Top + chkBPC.Height + SectionGap;
  lblInfo.AutoSize := False;
  lblInfo.Width := ContentW;
  lblInfo.AutoSize := True;

  btnOK.Top := lblInfo.Top + lblInfo.Height + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

// Lista profili druku z Windows i zaznaczenie zapamietanego (albo FOGRA39).
procedure FillProfiles(ADlg: TPrintPreviewDlg; const AProfilePath: string);
var
  F, Def: string;
begin
  Def := '';
  for F in SystemPrinterProfiles do
  begin
    ADlg.AddProfile(F, False);
    if SameText(ExtractFileName(F), cDefaultProof) then
      Def := F;
  end;
  // zapamietany profil spoza katalogu systemowego - dopisany do listy
  if (AProfilePath <> '') and FileExists(AProfilePath) then
    ADlg.AddProfile(AProfilePath, True)
  else if Def <> '' then
    ADlg.AddProfile(Def, True)
  else if ADlg.cmbProfile.Items.Count > 0 then
    ADlg.cmbProfile.ItemIndex := 0;
end;

function ShowCMYKExportDlg(var AProfilePath: string; var AIntent: Integer;
  var ABPC: Boolean): Boolean;
var
  Dlg: TPrintPreviewDlg;
begin
  Result := False;
  Dlg := TPrintPreviewDlg.Create(Application);
  try
    Dlg.FExport := True;
    Dlg.Caption := T('CMYK export for print');
    Dlg.chkShow.Visible := False;
    Dlg.chkGamut.Visible := False;
    Dlg.lblInfo.Caption := T('The image will be converted to CMYK with the selected printing profile (ICC) and saved as TIFF or JPEG with the profile embedded. The image in the program does not change.');
    Dlg.FillIntents;
    FillProfiles(Dlg, AProfilePath);
    Dlg.cmbIntent.ItemIndex := NormalizeICCIntent(AIntent);
    Dlg.chkBPC.Checked := ABPC;
    Dlg.SyncBPCState;
    Dlg.RefitButtons;
    if (Dlg.ShowModal = mrOk) and (Dlg.SelectedPath <> '') then
    begin
      AProfilePath := Dlg.SelectedPath;
      AIntent := Dlg.cmbIntent.ItemIndex;
      ABPC := Dlg.BPCResult;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

function ShowPrintPreviewDlg(var AShow: Boolean; var AProfilePath: string;
  var AGamut: Boolean; var AIntent: Integer; var ABPC: Boolean): Boolean;
var
  Dlg: TPrintPreviewDlg;
begin
  Result := False;
  Dlg := TPrintPreviewDlg.Create(Application);
  try
    Dlg.FillIntents;
    FillProfiles(Dlg, AProfilePath);
    Dlg.chkShow.Checked := AShow;
    Dlg.chkGamut.Checked := AGamut;
    Dlg.cmbIntent.ItemIndex := NormalizeICCIntent(AIntent);
    Dlg.chkBPC.Checked := ABPC;
    Dlg.SyncBPCState;
    Dlg.RefitButtons;
    if Dlg.ShowModal = mrOk then
    begin
      AShow := Dlg.chkShow.Checked;
      AProfilePath := Dlg.SelectedPath;
      AGamut := Dlg.chkGamut.Checked;
      AIntent := Dlg.cmbIntent.ItemIndex;
      ABPC := Dlg.BPCResult;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
