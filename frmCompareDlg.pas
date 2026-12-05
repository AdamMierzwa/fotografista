unit frmCompareDlg;

// Narzedzia -> Porownaj dwa obrazy: wybor lewego i prawego obrazu do
// zestawienia obok siebie. Dostepne takze bez wczytanego obrazu (jak
// Timelapse). Sklejanie i wynik - fMain (ComposeSideBySide,
// mnuCompareTwoImagesClick).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  uTitleBar, uI18n, uImageIO;

type
  TCompareDlg = class(TFotoForm)
    lblLeft: TLabel;
    edLeft: TEdit;
    btnLeftChoice: TButton;
    lblRight: TLabel;
    edRight: TEdit;
    btnRightChoice: TButton;
    btnSwap: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormShow(Sender: TObject);
    procedure edPathChange(Sender: TObject);
    procedure btnLeftChoiceClick(Sender: TObject);
    procedure btnRightChoiceClick(Sender: TObject);
    procedure btnSwapClick(Sender: TObject);
  private
    procedure ChooseFile(E, Other: TEdit);
    procedure UpdateButtons;
  public
    procedure RefitButtons; override;
  end;

// True = OK; LeftPath i RightPath to istniejace pliki.
function ShowCompareDlg(out LeftPath, RightPath: string): Boolean;

implementation

{$R *.dfm}

var
  // ostatnie sciezki - pamietane do zamkniecia programu
  gCompareLeft, gCompareRight: string;

// Sciezka z pola: bez spacji na brzegach i bez cudzyslowow (Eksplorator,
// "Kopiuj jako sciezke", daje "C:\...\plik.png").
function CleanPath(const S: string): string;
begin
  Result := Trim(S);
  if (Length(Result) >= 2) and (Result[1] = '"') and
     (Result[Length(Result)] = '"') then
    Result := Copy(Result, 2, Length(Result) - 2);
end;

// Jak frmTimelapseDlg.ShowPathEnd: pole pokazuje koniec sciezki (nazwe
// pliku), nie poczatek - kursor na koncu tekstu przewija pole.
procedure ShowPathEnd(E: TEdit);
begin
  if E.CanFocus then
    E.SetFocus;
  E.SelStart := Length(E.Text);
  E.SelLength := 0;
end;

function ShowCompareDlg(out LeftPath, RightPath: string): Boolean;
var
  Dlg: TCompareDlg;
begin
  Result := False;
  LeftPath := '';
  RightPath := '';
  Dlg := TCompareDlg.Create(Application);
  try
    Dlg.edLeft.Text := gCompareLeft;
    Dlg.edRight.Text := gCompareRight;
    Dlg.UpdateButtons;
    if Dlg.ShowModal = mrOk then
    begin
      LeftPath := CleanPath(Dlg.edLeft.Text);
      RightPath := CleanPath(Dlg.edRight.Text);
      gCompareLeft := LeftPath;
      gCompareRight := RightPath;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TCompareDlg }

procedure TCompareDlg.FormShow(Sender: TObject);
begin
  UpdateButtons;
end;

// OK tylko gdy oba pliki istnieja; Zamien gdy jest co zamieniac.
procedure TCompareDlg.UpdateButtons;
begin
  btnOK.Enabled := FileExists(CleanPath(edLeft.Text)) and
    FileExists(CleanPath(edRight.Text));
  btnSwap.Enabled := (edLeft.Text <> '') or (edRight.Text <> '');
end;

procedure TCompareDlg.edPathChange(Sender: TObject);
begin
  UpdateButtons;
end;

// Okno Otworz dla jednego pliku; startuje w folderze z pola, a gdy puste -
// w folderze drugiego obrazu.
procedure TCompareDlg.ChooseFile(E, Other: TEdit);
var
  Dlg: TOpenDialog;
  P: string;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Title := T('Compare two images');
    Dlg.Filter := GetImageFilter;
    Dlg.FilterIndex := 1;
    // ofEnableSizing jak w Plik -> Otworz (fMain.mnuFileOpenClick)
    Dlg.Options := [ofFileMustExist, ofHideReadOnly, ofEnableSizing];
    P := CleanPath(E.Text);
    if P = '' then
      P := CleanPath(Other.Text);
    if P <> '' then
      Dlg.InitialDir := ExtractFilePath(P);
    if Dlg.Execute then
    begin
      E.Text := Dlg.FileName;
      ShowPathEnd(E);
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TCompareDlg.btnLeftChoiceClick(Sender: TObject);
begin
  ChooseFile(edLeft, edRight);
end;

procedure TCompareDlg.btnRightChoiceClick(Sender: TObject);
begin
  ChooseFile(edRight, edLeft);
end;

procedure TCompareDlg.btnSwapClick(Sender: TObject);
var
  S: string;
begin
  S := edLeft.Text;
  edLeft.Text := edRight.Text;
  edRight.Text := S;
end;

// Uklad z zawartosci, wzorzec frmSelSizeDlg.RefitButtons: etykiety w kolumnie
// z dluzszej etykiety, pole sciezki na ok. 40 znakow (jak Timelapse
// i Przetwarzanie wsadowe), obok Wybierz...; pod spodem Zamien pod polami,
// OK/Anuluj do prawej. Odstepy z czcionki.
procedure TCompareDlg.RefitButtons;
var
  Margin, LabelW, EdW, ColCtrl, MinW: Integer;
begin
  inherited;
  Canvas.Font.Assign(Font);
  Margin := CtrlGap * 3;
  LabelW := Max(Canvas.TextWidth(lblLeft.Caption),
    Canvas.TextWidth(lblRight.Caption));
  FitButtonGroup([btnLeftChoice, btnRightChoice]);
  FitButton(btnSwap);
  EdW := Canvas.TextWidth('0') * 40;
  ColCtrl := Margin + LabelW + CtrlGap * 2;

  // Wiersz 1: lewy obraz.
  btnLeftChoice.Top := Margin;
  edLeft.SetBounds(ColCtrl,
    btnLeftChoice.Top + (btnLeftChoice.Height - edLeft.Height) div 2,
    EdW, edLeft.Height);
  btnLeftChoice.Left := ColCtrl + EdW + CtrlGap;
  lblLeft.Left := Margin;
  lblLeft.Top := btnLeftChoice.Top +
    (btnLeftChoice.Height - lblLeft.Height) div 2;

  // Wiersz 2: prawy obraz.
  btnRightChoice.Top := StackBelow(btnLeftChoice, RowGap * 2);
  edRight.SetBounds(ColCtrl,
    btnRightChoice.Top + (btnRightChoice.Height - edRight.Height) div 2,
    EdW, edRight.Height);
  btnRightChoice.Left := ColCtrl + EdW + CtrlGap;
  lblRight.Left := Margin;
  lblRight.Top := btnRightChoice.Top +
    (btnRightChoice.Height - lblRight.Height) div 2;

  // Przyciski: Zamien pod polami, OK/Anuluj do prawej.
  btnSwap.Left := ColCtrl;
  btnSwap.Top := StackBelow(btnRightChoice, SectionGap);
  btnOK.Top := btnSwap.Top;
  btnCancel.Top := btnSwap.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  // okno co najmniej na Zamien i pare OK/Anuluj obok siebie
  MinW := btnSwap.Left + btnSwap.Width + CtrlGap * 3 + btnOK.Width +
    CtrlGap * 2 + btnCancel.Width + Margin;
  if ClientWidth < MinW then
    ClientWidth := MinW;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

end.
