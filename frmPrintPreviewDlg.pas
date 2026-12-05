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
    lblInfo: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnBrowseClick(Sender: TObject);
  private
    FPaths: TArray<string>;   // pelne sciezki, rownolegle do cmbProfile.Items
    procedure AddProfile(const APath: string; ASelect: Boolean);
    function SelectedPath: string;
  public
    procedure RefitButtons; override;
  end;

// AShow / AProfilePath / AGamut: stan wejsciowy i wynik. False = Anuluj.
function ShowPrintPreviewDlg(var AShow: Boolean; var AProfilePath: string;
  var AGamut: Boolean): Boolean;

implementation

{$R *.dfm}

const
  cDefaultProof = 'CoatedFOGRA39.icc';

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
  P: TICMProofer;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := '*.icc;*.icm|*.icc;*.icm';
    Dlg.Options := Dlg.Options + [ofFileMustExist];
    if SelectedPath <> '' then
      Dlg.InitialDir := ExtractFilePath(SelectedPath);
    if not Dlg.Execute then Exit;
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
begin
  inherited;
  Margin := CtrlGap * 3;
  TH := Canvas.TextHeight('Wg');
  Check := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;

  chkShow.SetBounds(Margin, Margin, Canvas.TextWidth(chkShow.Caption) + Check, TH + 4);

  lblProfile.Left := Margin;
  lblProfile.Top := chkShow.Top + chkShow.Height + SectionGap;

  ComboW := Canvas.TextWidth('W') * 16;
  for I := 0 to cmbProfile.Items.Count - 1 do
    ComboW := Max(ComboW, Canvas.TextWidth(cmbProfile.Items[I]) +
      GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4);
  cmbProfile.SetBounds(Margin, lblProfile.Top + lblProfile.Height + RowGap,
    ComboW, cmbProfile.Height);
  FitButton(btnBrowse);
  btnBrowse.Left := cmbProfile.Left + cmbProfile.Width + CtrlGap * 2;
  btnBrowse.Top := cmbProfile.Top + (cmbProfile.Height - btnBrowse.Height) div 2;

  chkGamut.SetBounds(Margin, cmbProfile.Top + cmbProfile.Height + SectionGap,
    Canvas.TextWidth(chkGamut.Caption) + Check, TH + 4);

  ContentW := btnBrowse.Left + btnBrowse.Width - Margin;
  ContentW := Max(ContentW, chkShow.Width);
  ContentW := Max(ContentW, chkGamut.Width);

  // zawijany opis: szerokosc z zawartosci, wysokosc liczy AutoSize
  lblInfo.Left := Margin;
  lblInfo.Top := chkGamut.Top + chkGamut.Height + SectionGap;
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

function ShowPrintPreviewDlg(var AShow: Boolean; var AProfilePath: string;
  var AGamut: Boolean): Boolean;
var
  Dlg: TPrintPreviewDlg;
  F, Def: string;
begin
  Result := False;
  Dlg := TPrintPreviewDlg.Create(Application);
  try
    Def := '';
    for F in SystemPrinterProfiles do
    begin
      Dlg.AddProfile(F, False);
      if SameText(ExtractFileName(F), cDefaultProof) then
        Def := F;
    end;
    // zapamietany profil spoza katalogu systemowego - dopisany do listy
    if (AProfilePath <> '') and FileExists(AProfilePath) then
      Dlg.AddProfile(AProfilePath, True)
    else if Def <> '' then
      Dlg.AddProfile(Def, True)
    else if Dlg.cmbProfile.Items.Count > 0 then
      Dlg.cmbProfile.ItemIndex := 0;
    Dlg.chkShow.Checked := AShow;
    Dlg.chkGamut.Checked := AGamut;
    Dlg.RefitButtons;
    if Dlg.ShowModal = mrOk then
    begin
      AShow := Dlg.chkShow.Checked;
      AProfilePath := Dlg.SelectedPath;
      AGamut := Dlg.chkGamut.Checked;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
