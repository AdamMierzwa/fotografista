unit frmHistoryDlg;

// Edycja > Historia: lista krokow Cofnij i Ponow (2026-12-23). OK przechodzi do
// wybranego stanu; samo przejscie wykonuje fMain (mnuEditHistoryClick).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.Themes, uTitleBar;

type
  THistoryDlg = class(TFotoForm)
    lbSteps: TListBox;
    lblSteps: TLabel;
    lblMemory: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure lbStepsDblClick(Sender: TObject);
    procedure lbStepsDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
      State: TOwnerDrawState);
  private
    FCurrent: Integer;   // wiersz stanu obecnego = liczba krokow Cofnij
    procedure FillSteps;
  protected
    procedure DoShow; override;
  public
    procedure RefitButtons; override;
  end;

// ATarget: ile krokow Cofnij ma zostac (0 = najstarszy stan). False = Anuluj.
function ShowHistoryDlg(out ATarget: Integer): Boolean;

implementation

{$R *.dfm}

uses
  uI18n, uUndo;

function ShowHistoryDlg(out ATarget: Integer): Boolean;
var
  Dlg: THistoryDlg;
begin
  ATarget := UndoDepth;
  Dlg := THistoryDlg.Create(Application);
  try
    Dlg.FillSteps;
    Result := (Dlg.ShowModal = mrOk) and (Dlg.lbSteps.ItemIndex >= 0);
    if Result then
      ATarget := Dlg.lbSteps.ItemIndex;
  finally
    Dlg.Free;
  end;
end;

// 1,2 GB / 850 MB
function MemStr(B: Int64): string;
begin
  if B >= Int64(1024) * 1024 * 1024 then
    Result := Format('%.1f GB', [B / (1024 * 1024 * 1024)])
  else
    Result := Format('%d MB', [B div (1024 * 1024)]);
end;

procedure THistoryDlg.FillSteps;
var
  S: string;
  Undone, Done: TArray<string>;
begin
  Done := UndoStepNames;
  Undone := RedoStepNames;
  FCurrent := Length(Done);
  lbSteps.Items.BeginUpdate;
  try
    lbSteps.Items.Clear;
    if UndoHistoryCut then
      lbSteps.Items.Add(T('Oldest state kept'))
    else
      lbSteps.Items.Add(T('Starting image'));
    for S in Done do
      lbSteps.Items.Add(S);
    for S in Undone do
      lbSteps.Items.Add(S + ' ' + T('(undone)'));
    lbSteps.Items[FCurrent] := lbSteps.Items[FCurrent] + ' ' + T('(current)');
  finally
    lbSteps.Items.EndUpdate;
  end;
  if UndoGetLimit > 0 then
    lblSteps.Caption := Format(T('Steps: %d of %d'),
      [Length(Done) + Length(Undone), UndoGetLimit])
  else
    lblSteps.Caption := Format(T('Steps: %d'), [Length(Done) + Length(Undone)]);
  lblMemory.Caption := Format(T('Memory: %s free'), [MemStr(UndoFreeMemory)]);
end;

// Fokus na liscie (strzalki), zaznaczony stan obecny; TFotoForm.DoShow
// ustawia uklad i fokus na OK, wiec dopiero po nim.
procedure THistoryDlg.DoShow;
begin
  inherited;
  ActiveControl := lbSteps;
  lbSteps.ItemIndex := FCurrent;
  // stan obecny w srodku listy - widac tez kroki przed nim i po nim
  lbSteps.TopIndex := Max(0, FCurrent - lbSteps.ClientHeight div lbSteps.ItemHeight div 2);
end;

procedure THistoryDlg.lbStepsDblClick(Sender: TObject);
begin
  if lbSteps.ItemIndex >= 0 then
    ModalResult := mrOk;
end;

// Numer kroku do prawej, nazwa; stan obecny pogrubiony, kroki cofniete szare.
// Tlo i kolor zaznaczonego wiersza ustawia VCL przed zdarzeniem.
procedure THistoryDlg.lbStepsDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  NumRight, Y: Integer;
  Num: string;
begin
  C := lbSteps.Canvas;
  C.FillRect(Rect);
  if (Index < 0) or (Index >= lbSteps.Items.Count) then Exit;
  NumRight := Rect.Left + CtrlGap + C.TextWidth(IntToStr(lbSteps.Items.Count - 1));
  Y := Rect.Top + (Rect.Height - C.TextHeight('Wg')) div 2;
  if (Index > FCurrent) and not (odSelected in State) then
    C.Font.Color := StyleServices.GetStyleFontColor(sfListItemTextDisabled);
  C.Brush.Style := bsClear;
  Num := IntToStr(Index);
  C.TextOut(NumRight - C.TextWidth(Num), Y, Num);
  if Index = FCurrent then
    C.Font.Style := [fsBold];
  C.TextOut(NumRight + CtrlGap * 2, Y, lbSteps.Items[Index]);
  C.Font.Style := [];
  C.Brush.Style := bsSolid;
end;

// Szerokosc z najdluzszej nazwy (od 36 do 60 znakow), wysokosc 8-16 wierszy,
// dluzsza historia przewijana. Pod lista liczba krokow i wolna pamiec.
procedure THistoryDlg.RefitButtons;
var
  Margin, RowH, ListW, I, Y: Integer;
begin
  inherited;
  Margin := CtrlGap * 3;
  RowH := Canvas.TextHeight('Wg') + CtrlGap;
  Canvas.Font.Style := [fsBold];
  ListW := 0;
  for I := 0 to lbSteps.Items.Count - 1 do
    ListW := Max(ListW, Canvas.TextWidth(lbSteps.Items[I]));
  Canvas.Font.Style := [];
  ListW := ListW + Canvas.TextWidth('0000') + CtrlGap * 6 +
    GetSystemMetrics(SM_CXVSCROLL);
  ListW := EnsureRange(ListW, Canvas.TextWidth('0') * 36, Canvas.TextWidth('0') * 60);
  ListW := Max(ListW, Canvas.TextWidth(lblSteps.Caption) + SectionGap * 2 +
    Canvas.TextWidth(lblMemory.Caption));
  lbSteps.SetBounds(Margin, Margin, ListW,
    RowH * EnsureRange(lbSteps.Items.Count, 8, 16) + CtrlGap);

  Y := lbSteps.Top + lbSteps.Height + RowGap;
  lblSteps.Left := Margin;
  lblSteps.Top := Y;
  lblMemory.Left := Margin + ListW - Canvas.TextWidth(lblMemory.Caption);
  lblMemory.Top := Y;

  btnOK.Top := Y + Canvas.TextHeight('Wg') + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  lbSteps.ItemHeight := RowH;   // FitToContent wpisuje wlasna wysokosc wiersza
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

end.
