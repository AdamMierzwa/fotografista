unit frmInterfaceDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.Samples.Spin, Vcl.ExtCtrls, Vcl.Themes, uTitleBar, uI18n;

type
  TInterfacePreviewProc = procedure(AColor: TColor; AFontSize: Integer) of object;

  TInterfaceDlg = class(TFotoForm)
    lblCanvasBG: TLabel;
    btnCanvasBG: TButton;
    chkRememberWin: TCheckBox;
    lblFontSize: TLabel;
    spinFontSize: TSpinEdit;
    lblRecentCount: TLabel;
    spinRecentCount: TSpinEdit;
    lblTheme: TLabel;
    cmbTheme: TComboBox;
    lblBrushCursor: TLabel;
    cmbBrushCursor: TComboBox;
    chkBrushCrosshairCenter: TCheckBox;
    chkLoadICC: TCheckBox;
    lblLoadICCInfo: TLabel;
    chkFixExt: TCheckBox;
    chkSingleWindow: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnCanvasBGClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure spinFontSizeChange(Sender: TObject);
    procedure cmbBrushCursorChange(Sender: TObject);
  public
    procedure RefitButtons; override;
  private
    FCanvasBG: TColor;
    FTheme: string;
    FBaseFont: Integer;
    FOnPreview: TInterfacePreviewProc;
    procedure DoPreview;
  public
    property CanvasBG: TColor read FCanvasBG write FCanvasBG;
    property Theme: string read FTheme write FTheme;
    property OnPreview: TInterfacePreviewProc read FOnPreview write FOnPreview;
  end;

function ShowInterfaceDlg(var ACanvasBG: TColor;
  out ARememberWin: Boolean; out AFontSize, ARecentCount: Integer;
  var ATheme: string; var ABrushCursorMode: Integer;
  var ABrushCrosshairCenter, ALoadICC, AAskFixExt, ASingleWindow: Boolean;
  AOnPreview: TInterfacePreviewProc = nil): Boolean;

implementation

{$R *.dfm}

uses
  Vcl.ColorGrd,
  uPrefs, uColorPicker;

procedure TInterfaceDlg.FormCreate(Sender: TObject);
var
  S: string;
begin
  FCanvasBG := RGB(80, 80, 80);
  cmbTheme.Items.Add(T('Automatic'));   // pozycja 0 = cThemeAuto
  for S in TStyleManager.StyleNames do
    cmbTheme.Items.Add(S);
  cmbTheme.ItemIndex := 0;
  cmbBrushCursor.Items.Add(T('Circle outline'));
  cmbBrushCursor.Items.Add(T('Crosshair (precise)'));
end;

// Uklad z zawartosci (2026-10-21; wczesniej sztywne 340x484, sekcje na stalych
// Top co ~64 px, pola wyboru 300x17). Pionowy stos bez zmian wygladu; szerokosc
// kolumny z najdluzszego tekstu (etykiety, pola wyboru, pozycje list), opis
// koloru tla zawijany w tej szerokosci. Przeliczane takze przy zmianie
// czcionki z tego okna (podglad -> CMParentFontChanged -> RefitButtons).
// Od 2026-12-05 dwie kolumny o tej samej szerokosci (okno bylo za wysokie):
// lewa od pol okna do koloru tla, prawa od celownika pedzla do rozszerzen plikow;
// przyciski pod nizsza z kolumn.
procedure TInterfaceDlg.RefitButtons;
var
  Margin, W, X, Y, YLeft, TH, Check, I: Integer;

  procedure Section(L: TLabel; C: TControl);
  begin
    L.Left := X;
    L.Top := Y;
    Inc(Y, L.Height + CtrlGap);
    C.Left := X;
    C.Top := Y;
    Inc(Y, C.Height + SectionGap);
  end;

  procedure Check1(C: TCheckBox);
  begin
    C.SetBounds(X, Y, Canvas.TextWidth(C.Caption) + Check, TH + 4);
    Inc(Y, C.Height + SectionGap);
  end;

begin
  inherited;
  FitButton(btnCanvasBG);
  Margin := CtrlGap * 4;
  TH := Canvas.TextHeight('Wg');
  Check := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;

  // szerokosc kolumny: najdluzszy tekst jednowierszowy (opis koloru tla sie
  // zawija, wiec liczy sie tylko minimalnie)
  W := Canvas.TextWidth('0') * 30;
  W := Max(W, Canvas.TextWidth(lblFontSize.Caption));
  W := Max(W, Canvas.TextWidth(lblRecentCount.Caption));
  W := Max(W, Canvas.TextWidth(lblTheme.Caption));
  W := Max(W, Canvas.TextWidth(lblBrushCursor.Caption));
  W := Max(W, Canvas.TextWidth(chkRememberWin.Caption) + Check);
  W := Max(W, Canvas.TextWidth(chkSingleWindow.Caption) + Check);
  W := Max(W, Canvas.TextWidth(chkBrushCrosshairCenter.Caption) + Check);
  W := Max(W, Canvas.TextWidth(chkLoadICC.Caption) + Check);
  W := Max(W, Canvas.TextWidth(chkFixExt.Caption) + Check);
  for I := 0 to cmbTheme.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(cmbTheme.Items[I]) + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 3);
  for I := 0 to cmbBrushCursor.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(cmbBrushCursor.Items[I]) + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 3);

  // lewa kolumna: okno, czcionka, ostatnie pliki, motyw, kolor tla (dziala tylko
  // z motywem Windows, wiec stoi pod wyborem motywu; autor 2026-12-28)
  X := Margin;
  Y := Margin;
  Check1(chkRememberWin);
  Check1(chkSingleWindow);

  spinFontSize.Width := Canvas.TextWidth('000') + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  spinRecentCount.Width := spinFontSize.Width;
  Section(lblFontSize, spinFontSize);
  Section(lblRecentCount, spinRecentCount);
  cmbTheme.Width := W;
  cmbBrushCursor.Width := W;
  Section(lblTheme, cmbTheme);
  // kolor tla: opis zawijany w szerokosci kolumny (AutoSize + WordWrap -> wysokosc)
  // AutoSize wylaczany i wlaczany ponownie, zeby wysokosc przeliczyla sie dla
  // nowej szerokosci (setter AutoSize przelicza tylko przy zmianie wartosci)
  lblCanvasBG.AutoSize := False;
  lblCanvasBG.SetBounds(X, Y, W, TH);
  lblCanvasBG.AutoSize := True;
  Inc(Y, lblCanvasBG.Height + CtrlGap);
  btnCanvasBG.Left := X;
  btnCanvasBG.Top := Y;
  Inc(Y, btnCanvasBG.Height + SectionGap);
  YLeft := Y;

  // prawa kolumna: celownik pedzla, profile ICC, rozszerzenia plikow
  X := Margin * 2 + W;
  Y := Margin;
  lblBrushCursor.Left := X;
  lblBrushCursor.Top := Y;
  Inc(Y, lblBrushCursor.Height + CtrlGap);
  cmbBrushCursor.Left := X;
  cmbBrushCursor.Top := Y;
  Inc(Y, cmbBrushCursor.Height + RowGap * 2);
  Check1(chkBrushCrosshairCenter);

  // profil ICC: pole wyboru + opis zawijany w szerokosci kolumny (jak kolor tla)
  chkLoadICC.SetBounds(X, Y, Canvas.TextWidth(chkLoadICC.Caption) + Check, TH + 4);
  Inc(Y, chkLoadICC.Height + CtrlGap);
  lblLoadICCInfo.AutoSize := False;
  lblLoadICCInfo.SetBounds(X, Y, W, TH);
  lblLoadICCInfo.AutoSize := True;
  Inc(Y, lblLoadICCInfo.Height + SectionGap);
  Check1(chkFixExt);

  Y := Max(Y, YLeft);
  btnOK.Top := Y;
  btnCancel.Top := Y;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

procedure TInterfaceDlg.DoPreview;
begin
  if Assigned(FOnPreview) then
    // TSpinEdit pilnuje granic dopiero przy wyjsciu z pola
    FOnPreview(FCanvasBG, EnsureRange(spinFontSize.Value,
      spinFontSize.MinValue, spinFontSize.MaxValue) - FBaseFont);
end;

procedure TInterfaceDlg.btnCanvasBGClick(Sender: TObject);
var
  Col: TColor;
begin
  Col := FCanvasBG;
  if PickColor(Col) then
  begin
    FCanvasBG := Col;
    DoPreview;
  end;
end;

procedure TInterfaceDlg.spinFontSizeChange(Sender: TObject);
begin
  DoPreview;
end;

procedure TInterfaceDlg.cmbBrushCursorChange(Sender: TObject);
begin
  chkBrushCrosshairCenter.Enabled := (cmbBrushCursor.ItemIndex = 0);
end;

function ShowInterfaceDlg(var ACanvasBG: TColor;
  out ARememberWin: Boolean; out AFontSize, ARecentCount: Integer;
  var ATheme: string; var ABrushCursorMode: Integer;
  var ABrushCrosshairCenter, ALoadICC, AAskFixExt, ASingleWindow: Boolean;
  AOnPreview: TInterfacePreviewProc): Boolean;
var
  Dlg: TInterfaceDlg;
  Idx: Integer;
begin
  Result := False;
  Dlg := TInterfaceDlg.Create(Application);
  try
    Dlg.FBaseFont := Application.DefaultFont.Size - Prefs.UIFontSize;
    Dlg.CanvasBG := ACanvasBG;
    Dlg.spinFontSize.MinValue := 8;
    Dlg.spinFontSize.MaxValue := 12;
    Dlg.spinFontSize.MaxLength := 2;
    Dlg.spinRecentCount.MaxLength := 2;
    Dlg.spinFontSize.Value := Dlg.FBaseFont + AFontSize;
    Dlg.spinRecentCount.Value := ARecentCount;
    Dlg.chkRememberWin.Checked := ARememberWin;
    Dlg.Theme := ATheme;
    if Dlg.Theme = cThemeAuto then
      Idx := 0
    else
      Idx := Dlg.cmbTheme.Items.IndexOf(Dlg.Theme);
    if Idx >= 0 then
      Dlg.cmbTheme.ItemIndex := Idx;
    Dlg.cmbBrushCursor.ItemIndex := ABrushCursorMode;
    Dlg.chkBrushCrosshairCenter.Checked := ABrushCrosshairCenter;
    Dlg.cmbBrushCursorChange(Dlg.cmbBrushCursor);
    Dlg.chkLoadICC.Checked := ALoadICC;
    Dlg.chkFixExt.Checked := AAskFixExt;
    Dlg.chkSingleWindow.Checked := ASingleWindow;
    Dlg.OnPreview := AOnPreview;
    if Dlg.ShowModal = mrOk then
    begin
      ACanvasBG := Dlg.CanvasBG;
      ARememberWin := Dlg.chkRememberWin.Checked;
      // OK klawiszem Enter nie wychodzi z pola - granice pilnowane tutaj
      AFontSize := EnsureRange(Dlg.spinFontSize.Value,
        Dlg.spinFontSize.MinValue, Dlg.spinFontSize.MaxValue) - Dlg.FBaseFont;
      ARecentCount := EnsureRange(Dlg.spinRecentCount.Value,
        Dlg.spinRecentCount.MinValue, Dlg.spinRecentCount.MaxValue);
      if Dlg.cmbTheme.ItemIndex = 0 then
        ATheme := cThemeAuto
      else if Dlg.cmbTheme.ItemIndex > 0 then
        ATheme := Dlg.cmbTheme.Items[Dlg.cmbTheme.ItemIndex];
      ABrushCursorMode := Dlg.cmbBrushCursor.ItemIndex;
      ABrushCrosshairCenter := Dlg.chkBrushCrosshairCenter.Checked;
      ALoadICC := Dlg.chkLoadICC.Checked;
      AAskFixExt := Dlg.chkFixExt.Checked;
      ASingleWindow := Dlg.chkSingleWindow.Checked;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

end.
