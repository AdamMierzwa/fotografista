unit frmCompareDlg;

// Narzedzia -> Porownaj dwa obrazy: wybor lewego i prawego obrazu do
// zestawienia obok siebie albo (kratka "Jeden pod drugim") lewy nad prawym;
// kratka "Zachowaj pierwotne rozmiary obrazow" - wspolna skala zamiast
// wspolnego wymiaru (mniejszy obraz nie jest powiekszany).
// Dostepne takze bez wczytanego obrazu (jak Timelapse). Sklejanie i wynik -
// fMain (ComposeSideBySide, ComposeStacked, mnuCompareTwoImagesClick).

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
    chkStacked: TCheckBox;
    chkKeepSizes: TCheckBox;
    lblLimit: TLabel;
    btnSwap: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormShow(Sender: TObject);
    procedure edPathChange(Sender: TObject);
    procedure btnLeftChoiceClick(Sender: TObject);
    procedure btnRightChoiceClick(Sender: TObject);
    procedure btnSwapClick(Sender: TObject);
    procedure chkStackedClick(Sender: TObject);
  private
    procedure ChooseFile(E, Other: TEdit);
    procedure UpdateButtons;
    procedure UpdateLimit;
  public
    procedure RefitButtons; override;
  end;

const
  // Wymiar wspolny obu obrazow w wyniku: wysokosc obok siebie (tez Eksport
  // porownania), szerokosc jeden pod drugim. Pokazywany w oknie (lblLimit).
  cCompareMaxHeight = 1080;
  cCompareMaxWidth = 1920;

// True = OK; LeftPath i RightPath to istniejace pliki; Stacked = lewy obraz
// nad prawym zamiast obok; KeepSizes = oba obrazy w tej samej skali (wolne
// miejsce przezroczyste), nie do wspolnego wymiaru.
function ShowCompareDlg(out LeftPath, RightPath: string;
  out Stacked, KeepSizes: Boolean): Boolean;

implementation

{$R *.dfm}

var
  // ostatnie sciezki i uklad - pamietane do zamkniecia programu
  gCompareLeft, gCompareRight: string;
  gCompareStacked, gCompareKeepSizes: Boolean;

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

function ShowCompareDlg(out LeftPath, RightPath: string;
  out Stacked, KeepSizes: Boolean): Boolean;
var
  Dlg: TCompareDlg;
begin
  Result := False;
  LeftPath := '';
  RightPath := '';
  Stacked := False;
  KeepSizes := False;
  Dlg := TCompareDlg.Create(Application);
  try
    Dlg.edLeft.Text := gCompareLeft;
    Dlg.edRight.Text := gCompareRight;
    Dlg.chkStacked.Checked := gCompareStacked;
    Dlg.chkKeepSizes.Checked := gCompareKeepSizes;
    Dlg.UpdateLimit;
    Dlg.UpdateButtons;
    if Dlg.ShowModal = mrOk then
    begin
      LeftPath := CleanPath(Dlg.edLeft.Text);
      RightPath := CleanPath(Dlg.edRight.Text);
      Stacked := Dlg.chkStacked.Checked;
      KeepSizes := Dlg.chkKeepSizes.Checked;
      gCompareLeft := LeftPath;
      gCompareRight := RightPath;
      gCompareStacked := Stacked;
      gCompareKeepSizes := KeepSizes;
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

// Informacja o wymiarze wyniku: przy obrazach obok siebie wspolna jest
// wysokosc, przy jednym pod drugim - szerokosc. Przy pierwotnych rozmiarach
// limit dotyczy tylko wiekszego obrazu (mniejszy w tej samej skali).
procedure TCompareDlg.UpdateLimit;
begin
  if chkKeepSizes.Checked then
  begin
    if chkStacked.Checked then
      lblLimit.Caption := Format(T('Larger image: at most %d px wide'),
        [cCompareMaxWidth])
    else
      lblLimit.Caption := Format(T('Larger image: at most %d px high'),
        [cCompareMaxHeight]);
  end
  else if chkStacked.Checked then
    lblLimit.Caption := Format(T('Common width: at most %d px'),
      [cCompareMaxWidth])
  else
    lblLimit.Caption := Format(T('Common height: at most %d px'),
      [cCompareMaxHeight]);
end;

procedure TCompareDlg.chkStackedClick(Sender: TObject);
begin
  UpdateLimit;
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
  Margin, LabelW, EdW, ColCtrl, ChkW, MinW: Integer;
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

  // Wiersz 3: kratki ukladu i rozmiarow, pod nimi wymiar wyniku. Szerokosc
  // z napisu - tlumaczenie bywa dluzsze niz pole sciezki.
  ChkW := Max(EdW, GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 2 +
    Max(Canvas.TextWidth(chkStacked.Caption),
    Canvas.TextWidth(chkKeepSizes.Caption)));
  chkStacked.SetBounds(ColCtrl, StackBelow(btnRightChoice, RowGap * 2), ChkW,
    Max(chkStacked.Height, Canvas.TextHeight('Wy') + CtrlGap));
  chkKeepSizes.SetBounds(ColCtrl, StackBelow(chkStacked, RowGap), ChkW,
    Max(chkKeepSizes.Height, Canvas.TextHeight('Wy') + CtrlGap));
  lblLimit.Left := ColCtrl;
  lblLimit.Top := StackBelow(chkKeepSizes, RowGap);

  // Przyciski: Zamien pod polami, OK/Anuluj do prawej.
  btnSwap.Left := ColCtrl;
  btnSwap.Top := StackBelow(lblLimit, SectionGap);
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
