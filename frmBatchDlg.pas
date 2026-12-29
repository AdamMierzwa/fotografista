unit frmBatchDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.FileCtrl,
  uMacros, uI18n, uTitleBar;

type
  // format plikow wynikowych; kolejnosc = kolejnosc na liscie cbFormat
  TBatchFormat = (bfOriginal, bfJpeg, bfPng, bfTiff, bfWebP);

  TBatchOptions = record
    SrcDir: string;
    DstDir: string;
    MacroIndex: Integer;
    NoMacro: Boolean;
    Scale: Boolean;
    TargetEdge: Integer;
    Prefix: string;       // dopisek na poczatku nazwy pliku wynikowego
    Suffix: string;       // i na koncu (przed rozszerzeniem)
    CopyOnly: Boolean;    // kopia bajt w bajt pod nowa nazwa
    OutFormat: TBatchFormat;   // przy CopyOnly zawsze bfOriginal
  end;

  TBatchDlg = class(TFotoForm)
    lblSrc: TLabel;
    edSrc: TEdit;
    btnSrc: TButton;
    lblDst: TLabel;
    edDst: TEdit;
    btnDst: TButton;
    lblMacro: TLabel;
    cbMacro: TComboBox;
    chkNoMacro: TCheckBox;
    chkScale: TCheckBox;
    edEdge: TEdit;
    lblFormat: TLabel;
    cbFormat: TComboBox;
    lblPrefix: TLabel;
    edPrefix: TEdit;
    lblSuffix: TLabel;
    edSuffix: TEdit;
    lblExample: TLabel;
    chkCopyOnly: TCheckBox;
    btnStart: TButton;
    btnClose: TButton;
    procedure btnSrcClick(Sender: TObject);
    procedure btnDstClick(Sender: TObject);
    procedure btnStartClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure chkScaleClick(Sender: TObject);
    procedure NamePartChange(Sender: TObject);
    procedure chkCopyOnlyClick(Sender: TObject);
  private
    FOpts: TBatchOptions;
    procedure UpdateExample;
  public
    procedure RefitButtons; override;
  end;

function ShowBatchDlg(out Opts: TBatchOptions): Boolean;

implementation

{$R *.dfm}

uses
  fMain;

function ShowBatchDlg(out Opts: TBatchOptions): Boolean;
var
  Dlg: TBatchDlg;
  i: Integer;
begin
  Result := False;
  Dlg := TBatchDlg.Create(Application);
  try
    for i := 0 to MacrosTotal - 1 do
      Dlg.cbMacro.Items.Add(MacrosGet(i).Name);
    if Dlg.cbMacro.Items.Count > 0 then
      Dlg.cbMacro.ItemIndex := 0;
    // brak wlasnych makr: przebieg bez makra (makro z programu wybiera uzytkownik)
    if MacrosCount = 0 then
      Dlg.chkNoMacro.Checked := True;
    Dlg.lblFormat.Caption := Trim(T('Format') + LabelColon);
    Dlg.cbFormat.Items.Add(T('As in the original'));
    Dlg.cbFormat.Items.Add('JPEG');
    Dlg.cbFormat.Items.Add('PNG');
    Dlg.cbFormat.Items.Add('TIFF');
    Dlg.cbFormat.Items.Add('WebP');
    Dlg.cbFormat.ItemIndex := 0;
    Dlg.edEdge.Text := '1920';
    Dlg.chkScaleClick(nil);
    Dlg.UpdateExample;
    if Dlg.ShowModal = mrOk then
    begin
      Opts := Dlg.FOpts;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

// Kopiowanie w tym samym folderze: czy ktoras nowa nazwa trafia na istniejacy
// plik (zdjecie, ktore zostaloby nadpisane).
function CopyHitsExisting(const Opts: TBatchOptions): Boolean;
var
  SR: TSearchRec;
begin
  Result := False;
  if FindFirst(IncludeTrailingPathDelimiter(Opts.SrcDir) + '*.*', faAnyFile, SR) <> 0 then
    Exit;
  try
    repeat
      if ((SR.Attr and faDirectory) = 0) and BatchExtSupported(SR.Name) and
         FileExists(BatchDstPath(Opts, SR.Name)) then
        Exit(True);
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
end;

// Czy obie sciezki prowadza do tego samego folderu, takze gdy sa zapisane
// inaczej (dysk sieciowy, SUBST, dowiazanie, nazwa 8.3): porownanie numeru
// folderu na dysku. Folder, ktorego jeszcze nie ma, jest inny.
function SameFolder(const A, B: string): Boolean;

  function FolderId(const APath: string; out Info: TByHandleFileInformation): Boolean;
  var
    H: THandle;
  begin
    H := CreateFile(PChar(APath), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or
      FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
    Result := H <> INVALID_HANDLE_VALUE;
    if not Result then Exit;
    Result := GetFileInformationByHandle(H, Info);
    CloseHandle(H);
  end;

var
  PA, PB: string;
  IA, IB: TByHandleFileInformation;
begin
  PA := IncludeTrailingPathDelimiter(ExpandFileName(A));
  PB := IncludeTrailingPathDelimiter(ExpandFileName(B));
  Result := SameText(PA, PB);
  if not Result and FolderId(PA, IA) and FolderId(PB, IB) then
    // numer 0 = system plikow dysku sieciowego go nie podaje
    Result := (IA.nFileIndexHigh or IA.nFileIndexLow <> 0) and
      (IA.dwVolumeSerialNumber = IB.dwVolumeSerialNumber) and
      (IA.nFileIndexHigh = IB.nFileIndexHigh) and
      (IA.nFileIndexLow = IB.nFileIndexLow);
end;

// Po wybraniu folderu pole pokazuje koniec sciezki (nazwe folderu), a nie
// poczatek: kursor na koncu tekstu przewija pole (wymaga fokusu).
procedure ShowPathEnd(E: TEdit);
begin
  if E.CanFocus then
    E.SetFocus;
  E.SelStart := Length(E.Text);
  E.SelLength := 0;
end;

procedure TBatchDlg.btnSrcClick(Sender: TObject);
var
  Dir: string;
begin
  Dir := edSrc.Text;
  if SelectDirectory(T('Select source folder'), '', Dir, [sdNewUI]) then
  begin
    edSrc.Text := Dir;
    ShowPathEnd(edSrc);
  end;
end;

procedure TBatchDlg.btnDstClick(Sender: TObject);
var
  Dir: string;
begin
  Dir := edDst.Text;
  if SelectDirectory(T('Select output folder'), '', Dir, [sdNewUI]) then
  begin
    edDst.Text := Dir;
    ShowPathEnd(edDst);
  end;
end;

procedure TBatchDlg.chkScaleClick(Sender: TObject);
begin
  edEdge.Enabled := chkScale.Checked and not chkCopyOnly.Checked;
end;

procedure TBatchDlg.chkCopyOnlyClick(Sender: TObject);
var
  Usable: Boolean;
begin
  Usable := not chkCopyOnly.Checked;
  lblMacro.Enabled := Usable;
  cbMacro.Enabled := Usable;
  chkNoMacro.Enabled := Usable;
  chkScale.Enabled := Usable;
  // kopia nie zmienia formatu: lista nieczynna, wybor zostaje na pozniej
  lblFormat.Enabled := Usable;
  cbFormat.Enabled := Usable;
  chkScaleClick(nil);
  UpdateExample;
end;

procedure TBatchDlg.UpdateExample;
const
  cExt: array[TBatchFormat] of string = ('.jpg', '.jpg', '.png', '.tif', '.webp');
var
  Ext: string;
begin
  Ext := cExt[bfOriginal];
  if (cbFormat.ItemIndex > 0) and not chkCopyOnly.Checked then
    Ext := cExt[TBatchFormat(cbFormat.ItemIndex)];
  lblExample.Caption := T('Example') + LabelColon + edPrefix.Text + 'IMG_0001' +
    edSuffix.Text + Ext;
end;

procedure TBatchDlg.NamePartChange(Sender: TObject);
begin
  UpdateExample;
end;

procedure TBatchDlg.btnStartClick(Sender: TObject);
var
  EdgeVal: Integer;
  i: Integer;
  M: TMacro;
  HasResize, SameDir: Boolean;
  Probe: TBatchOptions;
begin
  if (Trim(edSrc.Text) = '') or (Trim(edDst.Text) = '') then
  begin
    MessageDlg(T('Fill in all fields.'), mtWarning, [mbOK], 0);
    Exit;
  end;
  // makro wymagane tylko wtedy, gdy ma byc uzyte
  if (cbMacro.ItemIndex < 0) and not chkNoMacro.Checked and
     not chkCopyOnly.Checked then
  begin
    MessageDlg(T('Fill in all fields.'), mtWarning, [mbOK], 0);
    Exit;
  end;
  for var Ch in edPrefix.Text + edSuffix.Text do
    if CharInSet(Ch, ['\', '/', ':', '*', '?', '"', '<', '>', '|']) then
    begin
      MessageDlg(T('A file name cannot contain the characters') + LabelColon +
        '\ / : * ? " < > |', mtWarning, [mbOK], 0);
      Exit;
    end;
  // ten sam folder = wynik nadpisalby oryginaly; zapis ma byc swiadomy.
  // Wyjatek: samo kopiowanie pod nowa nazwa, ktora nie trafia na zaden plik.
  SameDir := SameFolder(Trim(edSrc.Text), Trim(edDst.Text));
  if SameDir and not chkCopyOnly.Checked then
  begin
    MessageDlg(T('The output folder must be different from the source folder.'),
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if SameDir then
  begin
    if edPrefix.Text + edSuffix.Text = '' then
    begin
      MessageDlg(T('To copy within the same folder, enter text for the start or the end of the name.'),
        mtWarning, [mbOK], 0);
      Exit;
    end;
    Probe := Default(TBatchOptions);
    Probe.SrcDir := Trim(edSrc.Text);
    Probe.DstDir := Trim(edDst.Text);
    Probe.Prefix := edPrefix.Text;
    Probe.Suffix := edSuffix.Text;
    Probe.CopyOnly := True;
    if CopyHitsExisting(Probe) then
    begin
      MessageDlg(T('A new name is the same as an existing photo. Enter a different text.'),
        mtWarning, [mbOK], 0);
      Exit;
    end;
  end;

  FOpts.SrcDir := Trim(edSrc.Text);
  FOpts.DstDir := Trim(edDst.Text);
  FOpts.MacroIndex := cbMacro.ItemIndex;
  FOpts.NoMacro := chkNoMacro.Checked;
  FOpts.Scale := chkScale.Checked;
  FOpts.TargetEdge := 1920;
  FOpts.Prefix := edPrefix.Text;
  FOpts.Suffix := edSuffix.Text;
  FOpts.CopyOnly := chkCopyOnly.Checked;
  FOpts.OutFormat := TBatchFormat(Max(0, cbFormat.ItemIndex));
  if FOpts.CopyOnly then
  begin
    FOpts.OutFormat := bfOriginal;
    FOpts.NoMacro := True;
    FOpts.Scale := False;
  end;
  if FOpts.Scale then
  begin
    EdgeVal := StrToIntDef(Trim(edEdge.Text), 0);
    if EdgeVal > 0 then
      FOpts.TargetEdge := EdgeVal;
  end;

  if FOpts.Scale and (not FOpts.NoMacro) then
  begin
    M := MacrosGet(FOpts.MacroIndex);
    HasResize := False;
    for i := 0 to High(M.Steps) do
    begin
      if SameText(M.Steps[i].Code, 'RESIZE') or SameText(M.Steps[i].Code, 'RESIZECROP') then
      begin
        HasResize := True;
        Break;
      end;
    end;
    if HasResize then
    begin
      if FotoMessageDlg(T('The macro contains the "Fit to size with crop" step. When scaling is on, this step is skipped: the photos will be resized but not cropped. Continue?'),
          mtWarning, [mbYes, mbNo], mbYes) <> mrYes then
        Exit;
    end;
  end;

  ModalResult := mrOk;
end;

procedure TBatchDlg.btnCloseClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

// Uklad z zawartosci (2026-10-21; wczesniej sztywne 470x225, pola na stalym
// Left = 130, pola wyboru 200x17, Zamknij dotykal prawej krawedzi okna).
// Uklad bez zmian: etykiety | pole + Wybierz...; makro; pola wyboru; Start/Zamknij
// do prawej. Kolumna etykiet z najdluzszej etykiety, wiersze z wysokosci
// kontrolek, odstepy z czcionki.
procedure TBatchDlg.RefitButtons;
var
  Margin, X1, Y, RowH, TH, Check, EdW, CbW, I: Integer;

  procedure PlaceLabel(L: TLabel; RowTop, RowHeight: Integer);
  begin
    L.Left := Margin;
    L.Top := RowTop + (RowHeight - L.Height) div 2;
  end;

begin
  inherited;
  Margin := CtrlGap * 3;
  TH := Canvas.TextHeight('Wg');
  Check := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;
  FitButtonGroup([btnSrc, btnDst]);
  FitButtonGroup([btnStart, btnClose]);

  X1 := Margin + Max(Canvas.TextWidth(lblSrc.Caption),
    Max(Canvas.TextWidth(lblDst.Caption), Canvas.TextWidth(lblMacro.Caption)));
  X1 := Max(X1, Margin + Max(Canvas.TextWidth(lblPrefix.Caption),
    Max(Canvas.TextWidth(lblSuffix.Caption), Canvas.TextWidth(lblFormat.Caption)))) + SectionGap;
  EdW := Canvas.TextWidth('0') * 40;   // sciezka ok. 40 znakow
  RowH := Max(edSrc.Height, btnSrc.Height);

  // Folder zrodlowy / docelowy: pole + Wybierz...
  Y := Margin;
  edSrc.SetBounds(X1, Y + (RowH - edSrc.Height) div 2, EdW, edSrc.Height);
  btnSrc.Left := X1 + EdW + CtrlGap * 2;
  btnSrc.Top := Y + (RowH - btnSrc.Height) div 2;
  PlaceLabel(lblSrc, Y, RowH);
  Inc(Y, RowH + RowGap * 2);
  edDst.SetBounds(X1, Y + (RowH - edDst.Height) div 2, EdW, edDst.Height);
  btnDst.Left := btnSrc.Left;
  btnDst.Top := Y + (RowH - btnDst.Height) div 2;
  PlaceLabel(lblDst, Y, RowH);
  Inc(Y, RowH + RowGap * 2);

  // Makro: lista na szerokosc pola + przycisku
  cbMacro.SetBounds(X1, Y, btnSrc.Left + btnSrc.Width - X1, cbMacro.Height);
  PlaceLabel(lblMacro, Y, cbMacro.Height);
  Inc(Y, cbMacro.Height + RowGap * 2);

  // Pola wyboru pod lista
  chkNoMacro.SetBounds(X1, Y, Canvas.TextWidth(chkNoMacro.Caption) + Check, TH + 4);
  Inc(Y, chkNoMacro.Height + RowGap * 2);
  RowH := Max(TH + 4, edEdge.Height);
  chkScale.SetBounds(X1, Y + (RowH - (TH + 4)) div 2,
    Canvas.TextWidth(chkScale.Caption) + Check, TH + 4);
  edEdge.SetBounds(chkScale.Left + chkScale.Width + CtrlGap * 2,
    Y + (RowH - edEdge.Height) div 2, Canvas.TextWidth('00000') + CtrlGap * 4,
    edEdge.Height);
  Inc(Y, RowH + RowGap * 2);

  // Format plikow wynikowych
  CbW := 0;
  for I := 0 to cbFormat.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbFormat.Items[I]));
  cbFormat.SetBounds(X1, Y, CbW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4,
    cbFormat.Height);
  PlaceLabel(lblFormat, Y, cbFormat.Height);
  Inc(Y, cbFormat.Height + SectionGap);

  // Nazwy plikow wynikowych: dopiski, przyklad, samo kopiowanie
  edPrefix.SetBounds(X1, Y, EdW div 2, edPrefix.Height);
  PlaceLabel(lblPrefix, Y, edPrefix.Height);
  Inc(Y, edPrefix.Height + RowGap * 2);
  edSuffix.SetBounds(X1, Y, EdW div 2, edSuffix.Height);
  PlaceLabel(lblSuffix, Y, edSuffix.Height);
  Inc(Y, edSuffix.Height + RowGap * 2);
  lblExample.SetBounds(X1, Y, btnSrc.Left + btnSrc.Width - X1, TH);
  Inc(Y, TH + RowGap * 2);
  chkCopyOnly.SetBounds(X1, Y, Canvas.TextWidth(chkCopyOnly.Caption) + Check, TH + 4);
  Inc(Y, TH + 4);

  btnStart.Top := Y + SectionGap;
  btnClose.Top := btnStart.Top;
  ButtonsToLeft([btnStart, btnClose], Margin);
  FitToContent(SectionGap, Margin);
  AlignButtonsRight([btnStart, btnClose], Margin);
end;

end.
