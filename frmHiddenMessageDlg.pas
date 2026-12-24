unit frmHiddenMessageDlg;

// Okno "Ukrywanie wiadomosci..." (2026-12-21): jedno pole na tekst do zapisu
// i odczytu. Po otwarciu okno samo probuje pustego hasla; "Odczytaj" (albo
// Enter w polu hasla) wpisuje znaleziona wiadomosc do pola, "Ukryj" zapisuje
// tekst z pola w obrazie i zamyka okno. Algorytm: uHiddenMessage.pas.
// Okno tworzone w kodzie (wzorzec frmBenchmarkDlg): konstruktor tylko tworzy
// kontrolki, wymiary liczy RefitButtons. Hasla nie zapisujemy w ustawieniach.
// 2026-12-22: "Wczytaj z pliku..." i "Zapisz do pliku..." - czysty tekst UTF-8
// (.txt, .md, .csv, .json); format zapisu w obrazie bez zmian. Plik wiekszy
// niz pojemnosc obrazu nie trafia do pola (komunikat zamiast cichego uciecia).

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Diagnostics, System.IOUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Dialogs,
  uI18n, uTitleBar, uHiddenMessage;

type
  THiddenMsgForm = class(TFotoForm)
    lblMsg: TLabel;
    memoMsg: TMemo;
    lblLeft: TLabel;
    btnLoadFile: TButton;
    btnSaveFile: TButton;
    lblPwd: TLabel;
    edtPwd: TEdit;
    btnRead: TButton;
    lblStatus: TLabel;
    lblInfo: TLabel;
    btnHide: TButton;
    btnCancel: TButton;
  private
    FBmp: TBitmap;
    FCapacity: Int64;
    procedure MsgChange(Sender: TObject);
    procedure ReadClick(Sender: TObject);
    procedure PwdKeyPress(Sender: TObject; var Key: Char);
    procedure LoadFileClick(Sender: TObject);
    procedure SaveFileClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; ABmp: TBitmap); reintroduce;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
  end;

// Okno ukrywania i odczytu. True = "Ukryj": wiadomosc jest juz w ABmp.
function ShowHiddenMessageDlg(ABmp: TBitmap; out AElapsed: Double): Boolean;

implementation

function NewLabel(AOwner: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

constructor THiddenMsgForm.Create(AOwner: TComponent; ABmp: TBitmap);
begin
  inherited CreateNew(AOwner);
  FBmp := ABmp;
  FCapacity := HiddenMessageCapacity(ABmp.Width, ABmp.Height);
  Caption := T('Hidden message');
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;

  lblMsg := NewLabel(Self, T('Message:'));
  memoMsg := TMemo.Create(Self);
  memoMsg.Parent := Self;
  memoMsg.ScrollBars := ssVertical;
  memoMsg.WordWrap := True;
  memoMsg.WantReturns := True;
  lblMsg.FocusControl := memoMsg;
  lblLeft := NewLabel(Self, '');

  btnLoadFile := TButton.Create(Self);
  btnLoadFile.Parent := Self;
  btnLoadFile.Caption := T('Load from file...');
  btnLoadFile.OnClick := LoadFileClick;

  btnSaveFile := TButton.Create(Self);
  btnSaveFile.Parent := Self;
  btnSaveFile.Caption := T('Save to file...');
  btnSaveFile.OnClick := SaveFileClick;

  lblPwd := NewLabel(Self, T('Password:'));
  edtPwd := TEdit.Create(Self);
  edtPwd.Parent := Self;
  edtPwd.OnKeyPress := PwdKeyPress;
  lblPwd.FocusControl := edtPwd;

  btnRead := TButton.Create(Self);
  btnRead.Parent := Self;
  btnRead.Caption := T('Read');
  btnRead.OnClick := ReadClick;

  lblStatus := NewLabel(Self, '');

  lblInfo := NewLabel(Self,
    T('Without a password, anyone with Fotografista can read the message.') +
    sLineBreak +
    T('Save as PNG or BMP. JPEG and resizing destroy the message.'));

  // bez przycisku domyslnego: Enter w polu wiadomosci = nowy wiersz,
  // w polu hasla = Odczytaj (PwdKeyPress)
  btnHide := TButton.Create(Self);
  btnHide.Parent := Self;
  btnHide.Caption := T('Hide');
  btnHide.ModalResult := mrOk;

  btnCancel := TButton.Create(Self);
  btnCancel.Parent := Self;
  btnCancel.Caption := T('Cancel');
  btnCancel.ModalResult := mrCancel;
  btnCancel.Cancel := True;

  memoMsg.OnChange := MsgChange;
  MsgChange(nil);

  // wiadomosc bez hasla widac od razu; brak - bez komunikatu (okno sluzy
  // tez do ukrywania)
  ReadClick(nil);
end;

procedure THiddenMsgForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
  // zdjecie limitu dlugosci tekstu w polu wielowierszowym (Win32 EDIT)
  SendMessage(memoMsg.Handle, EM_SETLIMITTEXT, WPARAM($7FFFFFFE), 0);
  ActiveControl := memoMsg;
end;

// Licznik: ile bajtow UTF-8 jeszcze wolnych (litera polska zajmuje dwa).
procedure THiddenMsgForm.MsgChange(Sender: TObject);
var
  Used: Int64;
begin
  Used := TEncoding.UTF8.GetByteCount(memoMsg.Text);
  if Used > FCapacity then
    lblLeft.Caption := T('The message is too long for this image.')
  else
    lblLeft.Caption := Format(T('Remaining characters: %s'),
      [FormatFloat('#,##0', FCapacity - Used, FormatSettings)]);
  btnHide.Enabled := (Used > 0) and (Used <= FCapacity);
  btnSaveFile.Enabled := Used > 0;
end;

// Wczytanie czystego tekstu UTF-8. Za duzy plik nie trafia do pola: najpierw
// szybka odmowa po rozmiarze (zanim ReadAllText wciagnie np. 500 MB do
// pamieci), potem dokladna kontrola bajtow UTF-8.
procedure THiddenMsgForm.LoadFileClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  TextContent: string;
  ByteCount, MaxBytes: Int64;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := T('Text files') + ' (*.txt;*.md;*.csv;*.json)|*.txt;*.md;*.csv;*.json|' +
      T('All files') + ' (*.*)|*.*';
    if not Dlg.Execute then Exit;

    // szybkie odrzucenie oczywiscie za duzych plikow przed alokacja
    MaxBytes := FCapacity;
    if TFile.GetSize(Dlg.FileName) > MaxBytes * 2 then
    begin
      ShowMessage(Format(T('The file is too large for this image. File size: %s B, the image holds %s B.'),
        [FormatFloat('#,##0', TFile.GetSize(Dlg.FileName), FormatSettings),
         FormatFloat('#,##0', MaxBytes, FormatSettings)]));
      Exit;
    end;

    TextContent := TFile.ReadAllText(Dlg.FileName, TEncoding.UTF8);
    ByteCount := TEncoding.UTF8.GetByteCount(TextContent);
    if ByteCount > MaxBytes then
    begin
      ShowMessage(Format(T('The file is too large for this image. File size: %s B, the image holds %s B.'),
        [FormatFloat('#,##0', ByteCount, FormatSettings),
         FormatFloat('#,##0', MaxBytes, FormatSettings)]));
      Exit;
    end;

    memoMsg.Text := TextContent; // OnChange = MsgChange odswieza licznik
  finally
    Dlg.Free;
  end;
end;

// Zapis tresci pola jako UTF-8 .txt.
procedure THiddenMsgForm.SaveFileClick(Sender: TObject);
var
  Dlg: TSaveDialog;
begin
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Filter := T('Text files') + ' (*.txt)|*.txt';
    Dlg.DefaultExt := 'txt';
    Dlg.Options := Dlg.Options + [ofOverwritePrompt];
    if not Dlg.Execute then Exit;
    TFile.WriteAllText(Dlg.FileName, memoMsg.Text, TEncoding.UTF8);
  finally
    Dlg.Free;
  end;
end;

// Sender = nil: proba pustego hasla przy otwarciu okna.
procedure THiddenMsgForm.ReadClick(Sender: TObject);
var
  S: string;
begin
  Screen.Cursor := crHourGlass;
  try
    if ReadHiddenMessage(FBmp, edtPwd.Text, S) then
    begin
      lblStatus.Caption := T('Hidden message found.');
      memoMsg.Text := S;
    end
    else if Sender <> nil then
      lblStatus.Caption := T('No hidden message, or wrong password.');
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure THiddenMsgForm.PwdKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    ReadClick(btnRead);
  end;
end;

procedure THiddenMsgForm.RefitButtons;
var
  Margin, W, Y, LblW, LineH, LeftW: Integer;
begin
  inherited;
  Margin := SectionGap;
  LineH := Canvas.TextHeight('Wg');
  memoMsg.Font.Size := Font.Size;

  // wiersz licznika: licznik z lewej, Wczytaj/Zapisz z prawej; szerokosc
  // pola rosnie, gdy dluzszy napis licznika i przyciski sie nie mieszcza
  FitButtonGroup([btnLoadFile, btnSaveFile]);
  LeftW := Canvas.TextWidth(T('The message is too long for this image.'));
  LblW := Canvas.TextWidth(Format(T('Remaining characters: %s'),
    [FormatFloat('#,##0', FCapacity, FormatSettings)]));
  if LblW > LeftW then LeftW := LblW;
  W := Canvas.TextWidth('0') * 50;
  if LeftW + CtrlGap * 3 + btnLoadFile.Width + CtrlGap + btnSaveFile.Width > W then
    W := LeftW + CtrlGap * 3 + btnLoadFile.Width + CtrlGap + btnSaveFile.Width;

  lblMsg.SetBounds(Margin, Margin, lblMsg.Width, lblMsg.Height);
  Y := lblMsg.Top + lblMsg.Height + CtrlGap;
  memoMsg.SetBounds(Margin, Y, W, LineH * 8 + CtrlGap * 2);
  Y := memoMsg.Top + memoMsg.Height + CtrlGap;
  btnSaveFile.SetBounds(Margin + W - btnSaveFile.Width, Y,
    btnSaveFile.Width, btnSaveFile.Height);
  btnLoadFile.SetBounds(btnSaveFile.Left - CtrlGap - btnLoadFile.Width, Y,
    btnLoadFile.Width, btnLoadFile.Height);
  lblLeft.SetBounds(Margin, Y + (btnSaveFile.Height - LineH) div 2,
    lblLeft.Width, LineH);

  // haslo: etykieta, pole, Odczytaj w jednym wierszu
  FitButton(btnRead);
  LblW := Canvas.TextWidth(lblPwd.Caption);
  btnRead.SetBounds(Margin + W - btnRead.Width,
    btnSaveFile.Top + btnSaveFile.Height + SectionGap,
    btnRead.Width, btnRead.Height);
  edtPwd.SetBounds(Margin + LblW + CtrlGap * 2,
    btnRead.Top + (btnRead.Height - edtPwd.Height) div 2,
    btnRead.Left - CtrlGap * 2 - (Margin + LblW + CtrlGap * 2), edtPwd.Height);
  lblPwd.SetBounds(Margin, edtPwd.Top + (edtPwd.Height - lblPwd.Height) div 2,
    lblPwd.Width, lblPwd.Height);

  // wiersz komunikatu odczytu zarezerwowany, tez gdy pusty
  lblStatus.SetBounds(Margin, btnRead.Top + btnRead.Height + RowGap,
    lblStatus.Width, LineH);

  lblInfo.AutoSize := False;
  lblInfo.WordWrap := True;
  lblInfo.SetBounds(Margin, lblStatus.Top + LineH + SectionGap, W, 1);
  lblInfo.AutoSize := True;

  FitButtonGroup([btnHide, btnCancel]);
  btnHide.Top := lblInfo.Top + lblInfo.Height + SectionGap;
  btnCancel.Top := btnHide.Top;
  ButtonsToLeft([btnHide, btnCancel], Margin);
  FitToContent(Margin, Margin);
  AlignButtonsRight([btnHide, btnCancel], Margin);
end;

function ShowHiddenMessageDlg(ABmp: TBitmap; out AElapsed: Double): Boolean;
var
  F: THiddenMsgForm;
  SW: TStopwatch;
begin
  Result := False;
  AElapsed := 0;
  if (ABmp = nil) or (ABmp.Width = 0) then Exit;
  F := THiddenMsgForm.Create(nil, ABmp);
  try
    if F.ShowModal <> mrOk then Exit;
    Screen.Cursor := crHourGlass;
    try
      SW := TStopwatch.StartNew;
      Result := HideMessage(ABmp, F.memoMsg.Text, F.edtPwd.Text);
      AElapsed := SW.Elapsed.TotalSeconds;
    finally
      Screen.Cursor := crDefault;
    end;
  finally
    F.Free;
  end;
end;

end.
