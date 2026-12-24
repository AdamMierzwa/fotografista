unit frmSelDlg;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  Vcl.Buttons, Vcl.Samples.Spin, Vcl.AppEvnts,
  uI18n, uSelection, uTitleBar;

type
  // Panel Zaznaczenia (układ od 2.0): góra stała - kształt, Nowe / + / -,
  // miękkość krawędzi; środek zależny od kształtu; dół stały. Stan mieszka w frmMain
  // (FSelection, FSelectionView), dialog czyta go przy FormShow i zapisuje przez
  // publiczne akcesory; wzajemny sync chroni guard FUpdating.
  TSelDlg = class(TFotoForm)
    cmbSelShape: TComboBox;
    btnOpNew: TSpeedButton;
    btnOpAdd: TSpeedButton;
    btnOpSub: TSpeedButton;
    shpOp: TShape;
    pboxEdge: TPaintBox;
    bvlTop: TBevel;
    lblNoOptions: TLabel;
    rbSelOutline: TRadioButton;
    rbSelMask: TRadioButton;
    lblSelTol: TLabel;
    tbrSelTol: TTrackBar;
    lblSelTolVal: TLabel;
    lblSmartRange: TLabel;
    tbrSmartRange: TTrackBar;
    lblSmartRangeVal: TLabel;
    btnProtect: TSpeedButton;
    btnUnprotect: TSpeedButton;
    btnProtToSel: TButton;
    chkShowProt: TCheckBox;
    btnClearProt: TSpeedButton;
    btnDeselect: TSpeedButton;
    btnInvert: TSpeedButton;
    bvlOps: TBevel;
    bvlProt: TBevel;
    lblSelPx: TLabel;
    spnSelPx: TSpinEdit;
    btnGrow: TSpeedButton;
    btnShrink: TSpeedButton;
    lblFeather: TLabel;
    spnFeather: TSpinEdit;
    lblRatio: TLabel;
    cmbRatio: TComboBox;
    lblGrid: TLabel;
    cmbGrid: TComboBox;
    btnFeatherSlide: TSpeedButton;
    btnPxSlide: TSpeedButton;
    pnlSlide: TPanel;
    shpSlide: TShape;
    tbrSlide: TTrackBar;
    appSlide: TApplicationEvents;
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormShow(Sender: TObject);
    procedure cmbSelShapeChange(Sender: TObject);
    procedure btnOpClick(Sender: TObject);
    procedure pboxEdgePaint(Sender: TObject);
    procedure rbSelOutlineClick(Sender: TObject);
    procedure rbSelMaskClick(Sender: TObject);
    procedure tbrSelTolChange(Sender: TObject);
    procedure tbrSelTolKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure tbrSmartRangeChange(Sender: TObject);
    procedure btnProtectClick(Sender: TObject);
    procedure btnUnprotectClick(Sender: TObject);
    procedure btnProtToSelClick(Sender: TObject);
    procedure chkShowProtClick(Sender: TObject);
    procedure btnClearProtClick(Sender: TObject);
    procedure btnDeselectClick(Sender: TObject);
    procedure btnInvertClick(Sender: TObject);
    procedure btnGrowClick(Sender: TObject);
    procedure btnShrinkClick(Sender: TObject);
    procedure spnFeatherChange(Sender: TObject);
    procedure spnSelPxChange(Sender: TObject);
    procedure cmbRatioChange(Sender: TObject);
    procedure cmbGridChange(Sender: TObject);
    procedure btnSlideClick(Sender: TObject);
    procedure tbrSlideChange(Sender: TObject);
    procedure tbrSlideExit(Sender: TObject);
    procedure tbrSlideKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure appSlideMessage(var Msg: TMsg; var Handled: Boolean);
  protected
    // panel aktywny = narzedzie zaznaczenia (przy otwartym Retuszu zostawala
    // gumka/pedzel i nie dalo sie zaznaczac; 2026-11-24)
    procedure Activate; override;
    procedure Deactivate; override;
  private
    FUpdating: Boolean;
    FSlideSpin: TSpinEdit;   // pole, przy ktorym rozwiniety jest suwak; nil = schowany
    FSlidePos: Integer;      // pozycja suwaka juz przeniesiona do pola
    procedure FillShapes;
    procedure ResyncView;
    procedure LayoutDialog;
    procedure MarkActiveOp;
    function SpinPx(ASpin: TSpinEdit): Integer;
    procedure SlideFromSpin;
    procedure CloseSlide;
    function DebounceDelay: Integer;
  public
    procedure SyncStatus;   // wołane z frmMain po załadowaniu obrazu / zmianie tolerancji
    // stan przyciskow ochrony i pola Pokaz - z frmMain po zmianie zaznaczenia
    // i maski ochronnej (lekkie, bez ResyncView)
    procedure UpdateProtControls;
    class procedure ShowSelection;
  end;

var
  SelDlgInst: TSelDlg;

implementation

{$R *.dfm}

uses
  fMain, Vcl.Menus, Vcl.Themes
  {$IFDEF DEBUG}, uLayoutCheck{$ENDIF};

const
  // pozycje listy Proporcje (dluzszy : krotszy bok); 0 = dowolne, -1 = jak zdjecie
  cRatios: array[0..7] of Double = (0, -1, 1, 4 / 3, 1.5, 1.6, 16 / 9, 2);
  // Miekkosc krawedzi i Piksele: koniec suwaka i najwieksza liczba w polu.
  // Suwak krotszy, zeby latwo trafic w male wartosci; wieksze sie wpisuje.
  cSlidePxMax = 100;
  cEditPxMax = 2000;

procedure TSelDlg.FillShapes;
begin
  FUpdating := True;
  try
    cmbSelShape.Items.Clear;
    cmbSelShape.Items.Add(T('Rectangular selection'));
    cmbSelShape.Items.Add(T('Elliptical selection'));
    cmbSelShape.Items.Add(T('Lasso'));
    cmbSelShape.Items.Add(T('Magic wand'));
    cmbSelShape.Items.Add(T('Smart lasso'));
    cmbSelShape.ItemIndex := Ord(frmMain.FSelection.Shape);
    cmbRatio.Items.Clear;
    cmbRatio.Items.Add(T('Any'));
    cmbRatio.Items.Add(T('As the photo'));
    cmbRatio.Items.Add('1:1');
    cmbRatio.Items.Add('4:3');
    cmbRatio.Items.Add('3:2');
    cmbRatio.Items.Add('16:10');
    cmbRatio.Items.Add('16:9');
    cmbRatio.Items.Add('2:1');
    cmbGrid.Items.Clear;
    cmbGrid.Items.Add(T('No grid'));
    cmbGrid.Items.Add(T('Rule of thirds'));
    cmbGrid.Items.Add(T('Golden ratio'));
    cmbGrid.Items.Add(T('Diagonals'));
    cmbGrid.ItemIndex := gSelGrid;
  finally
    FUpdating := False;
  end;
end;

procedure TSelDlg.ResyncView;
begin
  FUpdating := True;
  try
    // ksztalt moze zmienic sie spoza panelu (menu Narzedzia)
    cmbSelShape.ItemIndex := Ord(frmMain.FSelection.Shape);
    MarkActiveOp;
    rbSelOutline.Checked := (frmMain.FSelectionView = svOutline);
    rbSelMask.Checked := (frmMain.FSelectionView = svMask);
    // Środek panelu zależy od kształtu z listy; zwykłe lasso nie ma ustawień.
    cmbRatio.Visible := (frmMain.FSelection.Shape in [hsRect, hsEllipse]);
    lblRatio.Visible := cmbRatio.Visible;
    cmbGrid.Visible := cmbRatio.Visible;
    lblGrid.Visible := cmbRatio.Visible;
    lblNoOptions.Visible := (frmMain.FSelection.Shape = hsLasso);
    tbrSelTol.Visible := (frmMain.FSelection.Shape = hsWand);
    lblSelTol.Visible := tbrSelTol.Visible;
    lblSelTolVal.Visible := tbrSelTol.Visible;
    if tbrSelTol.Visible then
    begin
      tbrSelTol.Position := frmMain.GetRetouchTolerance;
      lblSelTolVal.Caption := IntToStr(tbrSelTol.Position);
    end;
    tbrSmartRange.Visible := (frmMain.FSelection.Shape = hsSmartLasso);
    lblSmartRange.Visible := tbrSmartRange.Visible;
    lblSmartRangeVal.Visible := tbrSmartRange.Visible;
    if tbrSmartRange.Visible then
    begin
      tbrSmartRange.Position := frmMain.FSelection.SmartRange;
      lblSmartRangeVal.Caption := IntToStr(tbrSmartRange.Position);
    end;
    cmbRatio.ItemIndex := 0;
    for var I := 0 to High(cRatios) do
      if Abs(cRatios[I] - frmMain.FSelection.Aspect) < 0.001 then
        cmbRatio.ItemIndex := I;
    // tylko przy roznicy - nie przestawiac kursora w trakcie wpisywania
    if spnFeather.Value <> frmMain.FSelection.Feather then
      spnFeather.Value := frmMain.FSelection.Feather;
    pboxEdge.Invalidate;
  finally
    FUpdating := False;
  end;
  UpdateProtControls;
end;

// Chron: tylko przy istniejacym zaznaczeniu; Odwolaj: zaznaczenie i cos
// chronionego (te same warunki, przy ktorych handlery menu cokolwiek robia,
// fMain.mnuProtFromSelClick / mnuProtUnprotSelClick).
procedure TSelDlg.UpdateProtControls;
begin
  if frmMain = nil then Exit;
  FUpdating := True;
  try
    // proporcje tylko dla prostokata i elipsy
    // (po "Powieksz" / "Odwroc" to juz region, nie ramka). Tutaj, nie w
    // ResyncView: po usunieciu zaznaczenia lista zostawala szara do zmiany
    // ksztaltu (przeglad Neona, porcja 4)
    // istniejaca ramka wg jej ksztaltu, bez zaznaczenia - wg listy
    cmbRatio.Enabled :=
      (frmMain.FSelection.Active and
       (frmMain.FSelection.ActiveShape in [hsRect, hsEllipse]) and
       not frmMain.FSelection.HasRegion) or
      ((not frmMain.FSelection.Active) and
       (frmMain.FSelection.Shape in [hsRect, hsEllipse]));
    lblRatio.Enabled := cmbRatio.Enabled;
    cmbGrid.Enabled := cmbRatio.Enabled;
    lblGrid.Enabled := cmbRatio.Enabled;
    // Piksele i Miekkosc krawedzi: ten sam zakres na kazdym obrazie (rada
    // Neona 2026-12-22; wczesniej 1/10 dluzszego boku, co najmniej 250).
    // MaxLength: dluzszej liczby nie da sie wpisac
    if spnSelPx.MaxValue <> cEditPxMax then
    begin
      spnSelPx.MaxValue := cEditPxMax;
      spnFeather.MaxValue := cEditPxMax;
      spnSelPx.MaxLength := Length(IntToStr(cEditPxMax));
      spnFeather.MaxLength := spnSelPx.MaxLength;
    end;
    btnProtect.Enabled := frmMain.FSelection.IsValid;
    // Odwolaj: zawsze gdy maska istnieje - bez zaznaczenia maska wraca jako
    // zaznaczenie, z zaznaczeniem ochrona zdejmowana w zaznaczeniu
    btnUnprotect.Enabled := frmMain.ProtMaskCovered;
    // Zaznacz obszar chroniony / Pokaz: tylko gdy maska istnieje (bez maski
    // pole Pokaz niczego nie pokazuje i sugeruje, ze maska jest)
    btnProtToSel.Enabled := frmMain.ProtMaskCovered;
    chkShowProt.Enabled := frmMain.ProtMaskCovered;
    chkShowProt.Checked := frmMain.ProtMaskShown;
    btnClearProt.Enabled := frmMain.ProtMaskCovered;
    btnDeselect.Enabled := frmMain.FSelection.Active;
    btnInvert.Enabled := frmMain.FSelection.IsValid;
    btnGrow.Enabled := btnInvert.Enabled;
    btnShrink.Enabled := btnInvert.Enabled;
  finally
    FUpdating := False;
  end;
end;

// Jedna waska kolumna, kontrolki jedna pod druga. Szerokosc ColW = najdluzszy
// napis panelu (WidestCaption) albo najszerszy wiersz z kilku kontrolek.
procedure TSelDlg.LayoutDialog;
var
  ColLeft, ColW, RowTop, WVal, MaxW, LblW, MidH: Integer;
  SpinW, OpW, NewW, OpH, PairW, RadioW, EdgeMin, SlideW: Integer;

  procedure PlaceSlider(ALbl: TLabel; ABar: TTrackBar; AVal: TLabel;
    const AMaxText: string);
  begin
    Self.Canvas.Font.Assign(AVal.Font);
    WVal := Self.Canvas.TextWidth(AMaxText);
    ALbl.Left := ColLeft;
    ALbl.Top := RowTop;
    ABar.Top := StackBelow(ALbl, RowGap);
    ABar.Left := ColLeft;
    ABar.Width := ColW - CtrlGap - WVal;
    AVal.Top := ABar.Top + (ABar.Height - AVal.Height) div 2;
    AVal.Left := ABar.Left + ABar.Width + CtrlGap;
  end;

  // kreska miedzy czesciami panelu
  procedure PlaceLine(ALine: TBevel);
  begin
    ALine.SetBounds(ColLeft, RowTop + SectionGap div 2, ColW, 2);
    RowTop := ALine.Top + SectionGap div 2;
  end;

  // wiersz: przycisk na cala szerokosc kolumny, napis od lewej
  procedure PlaceButton(ABtn: TSpeedButton);
  begin
    ABtn.SetBounds(ColLeft, RowTop, ColW, ABtn.Height);
    ABtn.Margin := ButtonPad div 2;
    RowTop := StackBelow(ABtn, RowGap);
  end;

begin
  CloseSlide;
  ColLeft := CtrlGap * 3;
  RowTop := ColLeft;

  // --- Napisy: wszystkie przed pomiarem szerokosci.
  // Nowe / + / -: znaki pismem 1,5x wiekszym, czcionka za kazdym razem od
  // listy ksztaltow (podaza za rozmiarem interfejsu)
  btnOpNew.Caption := T('New selection');
  btnOpAdd.Caption := '+';
  btnOpSub.Caption := Char($2212);
  btnOpAdd.Hint := T('Add (A)');
  btnOpSub.Hint := T('Subtract (S)');
  btnOpNew.Font.Assign(cmbSelShape.Font);
  btnOpAdd.Font.Assign(cmbSelShape.Font);
  btnOpAdd.Font.Height := MulDiv(cmbSelShape.Font.Height, 3, 2);
  btnOpAdd.Font.Style := [fsBold];
  btnOpSub.Font.Assign(btnOpAdd.Font);
  btnFeatherSlide.Caption := Char($25BC);
  btnPxSlide.Caption := btnFeatherSlide.Caption;
  lblFeather.Caption := T('Edge softness') + LabelColon;
  spnFeather.Hint := T('In pixels. Applies to the next effect and to the Del key');
  lblFeather.Hint := spnFeather.Hint;
  lblRatio.Caption := T('Proportions') + LabelColon;
  lblGrid.Caption := T('Grid') + LabelColon;
  lblSelPx.Caption := T('Pixels') + LabelColon;
  btnGrow.Hint := T('Enlarges the selection by the given number of pixels and rounds the corners');
  btnShrink.Hint := T('Shrinks the selection by the given number of pixels');

  // --- Szerokosc kolumny.
  // btnProtToSel ukryty na stale (Visible = False w .dfm, decyzja wlasciciela
  // 2026-10-24 - moze wroci do innego dzialania), wiec nie rozpycha panelu.
  ColW := WidestCaption([btnProtToSel]);

  // Nowe / + / -
  Self.Canvas.Font.Assign(btnOpAdd.Font);
  OpH := Self.Canvas.TextHeight('+') + CtrlGap * 2;
  OpW := Self.Canvas.TextWidth('+') + ButtonPad;
  Self.Canvas.Font.Assign(btnOpNew.Font);
  NewW := Self.Canvas.TextWidth(btnOpNew.Caption) + ButtonPad;
  ColW := Max(ColW, NewW + OpW * 2 + CtrlGap * 2);

  // Miekkosc krawedzi: etykieta, pole, strzalka suwaka, podglad (co najmniej
  // EdgeMin)
  Self.Canvas.Font.Assign(btnFeatherSlide.Font);
  SlideW := Self.Canvas.TextWidth(btnFeatherSlide.Caption) + Max(8, CtrlGap * 2);
  Self.Canvas.Font.Assign(lblFeather.Font);
  SpinW := Self.Canvas.TextWidth('0000') + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 2;
  EdgeMin := Self.Canvas.TextWidth('0000');
  ColW := Max(ColW, Self.Canvas.TextWidth(lblFeather.Caption) + SpinW +
    SlideW + EdgeMin + CtrlGap * 3);
  ColW := Max(ColW, Self.Canvas.TextWidth(lblSelPx.Caption) + SpinW + SlideW +
    CtrlGap);

  // Proporcje i Siatka: etykiety i listy rowno pod soba
  Self.Canvas.Font.Assign(lblRatio.Font);
  LblW := Max(Self.Canvas.TextWidth(lblRatio.Caption),
    Self.Canvas.TextWidth(lblGrid.Caption)) + CtrlGap;
  Self.Canvas.Font.Assign(cmbRatio.Font);
  MaxW := 0;
  for var I := 0 to cmbRatio.Items.Count - 1 do
    MaxW := Max(MaxW, Self.Canvas.TextWidth(cmbRatio.Items[I]));
  for var I := 0 to cmbGrid.Items.Count - 1 do
    MaxW := Max(MaxW, Self.Canvas.TextWidth(cmbGrid.Items[I]));
  ColW := Max(ColW, LblW + MaxW + 32);

  // Powieksz | Zmniejsz oraz Kontur | Maska
  Self.Canvas.Font.Assign(btnGrow.Font);
  PairW := Max(Self.Canvas.TextWidth(btnGrow.Caption),
    Self.Canvas.TextWidth(btnShrink.Caption)) + ButtonPad;
  ColW := Max(ColW, PairW * 2 + CtrlGap);
  Self.Canvas.Font.Assign(rbSelOutline.Font);
  RadioW := Max(Self.Canvas.TextWidth(rbSelOutline.Caption),
    Self.Canvas.TextWidth(rbSelMask.Caption)) + 30;
  ColW := Max(ColW, RadioW * 2 + CtrlGap * 2);
  // Canvas zostaje z czcionka okna - od niej licza sie RowGap i SectionGap

  // --- Gora, zawsze ta sama: ksztalt, Nowe / + / -, miekkosc krawedzi.
  cmbSelShape.SetBounds(ColLeft, RowTop, ColW, cmbSelShape.Height);
  RowTop := StackBelow(cmbSelShape, RowGap);
  NewW := Max(NewW, (ColW - CtrlGap * 2) div 3);
  OpW := (ColW - NewW - CtrlGap * 2) div 2;
  btnOpNew.SetBounds(ColLeft, RowTop, NewW, OpH);
  btnOpAdd.SetBounds(ColLeft + NewW + CtrlGap, RowTop, OpW, OpH);
  btnOpSub.SetBounds(ColLeft + ColW - OpW, RowTop, OpW, OpH);
  shpOp.Height := 3;
  shpOp.Top := RowTop + OpH + 1;
  RowTop := StackBelow(shpOp, RowGap);
  MarkActiveOp;

  lblFeather.Left := ColLeft;
  lblFeather.Top := RowTop + (spnFeather.Height - lblFeather.Height) div 2;
  spnFeather.SetBounds(ColLeft + Self.Canvas.TextWidth(lblFeather.Caption) + CtrlGap,
    RowTop, SpinW, spnFeather.Height);
  btnFeatherSlide.SetBounds(spnFeather.Left + SpinW, RowTop, SlideW,
    spnFeather.Height);
  pboxEdge.Left := btnFeatherSlide.Left + SlideW + CtrlGap * 2;
  pboxEdge.Top := RowTop;
  pboxEdge.Width := ColLeft + ColW - pboxEdge.Left;
  pboxEdge.Height := spnFeather.Height;
  RowTop := RowTop + spnFeather.Height;
  PlaceLine(bvlTop);

  // --- Srodek, zalezny od ksztaltu. Wysokosc zawsze ta sama (najwyzszy
  // zestaw), zeby dol panelu nie uciekal spod myszy przy zmianie ksztaltu.
  cmbRatio.SetBounds(ColLeft + LblW, RowTop, ColW - LblW, cmbRatio.Height);
  cmbGrid.SetBounds(cmbRatio.Left, StackBelow(cmbRatio, RowGap),
    cmbRatio.Width, cmbGrid.Height);
  lblRatio.Left := ColLeft;
  lblRatio.Top := cmbRatio.Top + (cmbRatio.Height - lblRatio.Height) div 2;
  lblGrid.Left := ColLeft;
  lblGrid.Top := cmbGrid.Top + (cmbGrid.Height - lblGrid.Height) div 2;
  PlaceSlider(lblSelTol, tbrSelTol, lblSelTolVal, '100');
  PlaceSlider(lblSmartRange, tbrSmartRange, lblSmartRangeVal, '100');
  lblNoOptions.Left := ColLeft;
  lblNoOptions.Top := RowTop;
  MidH := Max(cmbGrid.Top + cmbGrid.Height,
    Max(tbrSelTol.Top + tbrSelTol.Height,
        tbrSmartRange.Top + tbrSmartRange.Height)) - RowTop;
  RowTop := RowTop + MidH;
  PlaceLine(bvlOps);

  // --- Dzialania na zaznaczeniu.
  lblSelPx.Left := ColLeft;
  lblSelPx.Top := RowTop + (spnSelPx.Height - lblSelPx.Height) div 2;
  spnSelPx.SetBounds(ColLeft + Self.Canvas.TextWidth(lblSelPx.Caption) + CtrlGap,
    RowTop, SpinW, spnSelPx.Height);
  btnPxSlide.SetBounds(spnSelPx.Left + SpinW, RowTop, SlideW, spnSelPx.Height);
  RowTop := StackBelow(spnSelPx, RowGap);
  PairW := (ColW - CtrlGap) div 2;
  btnGrow.SetBounds(ColLeft, RowTop, PairW, btnInvert.Height);
  btnShrink.SetBounds(ColLeft + ColW - PairW, RowTop, PairW, btnInvert.Height);
  RowTop := StackBelow(btnGrow, RowGap);
  PlaceButton(btnInvert);
  PlaceButton(btnDeselect);
  // wysokosc z czcionki jak w Timelapse / Wydajnosci (TH + 4) - 17 px z .dfm
  // obcinalo przy 12 pt dol liter
  rbSelOutline.SetBounds(ColLeft, RowTop, RadioW,
    Self.Canvas.TextHeight('Wg') + 4);
  rbSelMask.SetBounds(ColLeft + RadioW + CtrlGap * 2, RowTop, RadioW,
    rbSelOutline.Height);
  RowTop := RowTop + rbSelOutline.Height;
  PlaceLine(bvlProt);

  // --- Maska ochronna, kolejnosc jak w dawnym podmenu.
  PlaceButton(btnProtect);
  PlaceButton(btnUnprotect);
  chkShowProt.SetBounds(ColLeft, RowTop, ColW, rbSelOutline.Height);
  RowTop := StackBelow(chkShowProt, RowGap);
  PlaceButton(btnClearProt);

  FitToContent(CtrlGap * 3, CtrlGap * 3);
  {$IFDEF DEBUG}
  CheckFormLayout(Self, cmbSelShape.Text);
  {$ENDIF}
end;

// Wlaczony tryb: wcisniety przycisk i kreska pod nim w kolorze wyroznienia -
// sam wcisniety przycisk w ciemnych motywach slabo widac.
procedure TSelDlg.MarkActiveOp;
var
  SB: TSpeedButton;
begin
  case frmMain.GetSelectionOp of
    soAdd: SB := btnOpAdd;
    soSub: SB := btnOpSub;
  else
    SB := btnOpNew;
  end;
  SB.Down := True;
  shpOp.Left := SB.Left;
  shpOp.Width := SB.Width;
  shpOp.Brush.Color := StyleServices.GetSystemColor(clHighlight);
end;

// Podglad brzegu: bialy = zaznaczone, czarny = poza zaznaczeniem. Szerokosc
// przejscia z pierwiastka, zeby male wartosci tez byly widoczne; liczona do
// konca suwaka, wiec ta sama liczba wyglada tak samo przy kazdym obrazie.
procedure TSelDlg.pboxEdgePaint(Sender: TObject);
var
  W, H, X, G: Integer;
  Half, V: Double;
begin
  if frmMain = nil then Exit;
  W := pboxEdge.Width;
  H := pboxEdge.Height;
  V := EnsureRange(frmMain.FSelection.Feather / cSlidePxMax, 0.0, 1.0);
  Half := (W / 2 - 4) * Sqrt(V);
  pboxEdge.Canvas.Brush.Style := bsSolid;
  for X := 0 to W - 1 do
  begin
    if Half < 1 then
      V := Ord(X < W div 2)
    else
      V := EnsureRange((W / 2 + Half - X) / (2 * Half), 0.0, 1.0);
    G := Round(255 * V * V * (3 - 2 * V));
    pboxEdge.Canvas.Brush.Color := TColor(RGB(G, G, G));
    pboxEdge.Canvas.FillRect(TRect.Create(X, 0, X + 1, H));
  end;
  pboxEdge.Canvas.Brush.Color := clGray;
  pboxEdge.Canvas.FrameRect(TRect.Create(0, 0, W, H));
end;

procedure TSelDlg.FormShow(Sender: TObject);
begin
  if frmMain = nil then Exit;
  Self.Caption := T('Selection');
  FUpdating := True;
  try
    FillShapes;
    ResyncView;
  finally
    FUpdating := False;
  end;
  LayoutDialog;
end;

procedure TSelDlg.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  CloseSlide;
  Action := caHide;
  frmMain.ActivateTool(tkSelection);
  // Zamkniety panel = zwykle klikniecie: rozdzka i lasso nie dzialaja dalej
  // (decyzja wlasciciela 2026-11-24). Ksztalt wraca do prostokata (zaznacza
  // dopiero przeciagniecie), tryb do Nowe. Aktywna elipsa zostaje elipsa -
  // ma wlasny ksztalt (ActiveShape), niezalezny od listy.
  frmMain.SetSelectionOp(soNew);
  case frmMain.GetSelectionShape of
    hsWand, hsLasso, hsSmartLasso, hsEllipse:
      frmMain.DoSetSelectionShape(hsRect);
  end;
end;

procedure TSelDlg.Activate;
begin
  inherited;
  // ActivateTool przy tym samym narzedziu nic nie robi - zaznaczenie zostaje
  if frmMain <> nil then
    frmMain.ActivateTool(tkSelection);
end;

procedure TSelDlg.Deactivate;
begin
  CloseSlide;
  inherited;
end;

procedure TSelDlg.cmbSelShapeChange(Sender: TObject);
begin
  if FUpdating then Exit;
  if cmbSelShape.ItemIndex < 0 then Exit;
  frmMain.DoSetSelectionShape(THitShape(cmbSelShape.ItemIndex));
  // Po zmianie kształtu inne ustawienia w środku panelu.
  ResyncView;
  LayoutDialog;
end;

// Przyciski i pole ochrony wolaja handlery fMain.mnuProt*Click (dawne
// podmenu Narzedzia > Maska ochronna, usuniete 2026-10-24 - dublowalo panel).
procedure TSelDlg.btnProtectClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.mnuProtFromSelClick(Self);
  UpdateProtControls;
end;

procedure TSelDlg.btnUnprotectClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.mnuProtUnprotSelClick(Self);
  UpdateProtControls;
end;

procedure TSelDlg.btnProtToSelClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.MaskToSelection;   // przycisk zostaje na razie (decyzja wlasciciela)
  UpdateProtControls;
end;

procedure TSelDlg.chkShowProtClick(Sender: TObject);
begin
  if FUpdating then Exit;
  if chkShowProt.Checked <> frmMain.ProtMaskShown then
    frmMain.mnuProtShowClick(Self);   // przelacza podglad maski
end;

procedure TSelDlg.btnClearProtClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.mnuProtClearClick(Self);
  UpdateProtControls;
end;

procedure TSelDlg.btnDeselectClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.ClearSelection;   // to samo co Del / PPM na obrazie
  UpdateProtControls;
end;

procedure TSelDlg.btnOpClick(Sender: TObject);
begin
  if FUpdating then Exit;
  if Sender = btnOpAdd then
    frmMain.SetSelectionOp(soAdd)
  else if Sender = btnOpSub then
    frmMain.SetSelectionOp(soSub)
  else
    frmMain.SetSelectionOp(soNew);
  MarkActiveOp;
end;

procedure TSelDlg.cmbRatioChange(Sender: TObject);
begin
  if FUpdating or (cmbRatio.ItemIndex < 0) then Exit;
  frmMain.SetSelectionAspect(cRatios[cmbRatio.ItemIndex]);
  UpdateProtControls;
end;

procedure TSelDlg.cmbGridChange(Sender: TObject);
begin
  if FUpdating or (cmbGrid.ItemIndex < 0) then Exit;
  gSelGrid := cmbGrid.ItemIndex;
  frmMain.PaintBox.Invalidate;
end;

procedure TSelDlg.btnInvertClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.InvertSelection;
  UpdateProtControls;
end;

procedure TSelDlg.btnGrowClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.GrowSelection(SpinPx(spnSelPx));
  UpdateProtControls;
end;

procedure TSelDlg.btnShrinkClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.GrowSelection(-SpinPx(spnSelPx));
  UpdateProtControls;
end;

// Liczba z pola w granicach pola. TSpinEdit pilnuje MaxValue dopiero przy
// wyjsciu z pola (CMExit), a w trakcie wpisywania przepuszcza wszystko: za
// duza liczba zamienia sie od razu na najwieksza dozwolona. Za malej nie
// poprawiamy w polu, bo moze to byc poczatek wpisywania.
function TSelDlg.SpinPx(ASpin: TSpinEdit): Integer;
begin
  if ASpin.Value > ASpin.MaxValue then
  begin
    ASpin.Value := ASpin.MaxValue;
    ASpin.SelStart := Length(ASpin.Text);
  end;
  Result := EnsureRange(ASpin.Value, ASpin.MinValue, ASpin.MaxValue);
end;

procedure TSelDlg.spnSelPxChange(Sender: TObject);
begin
  if FUpdating or (frmMain = nil) then Exit;
  SpinPx(spnSelPx);
end;

// Miekkosc nie zmienia zaznaczenia - dziala przy nastepnym efekcie i Del;
// widac je od razu w widoku Maska.
procedure TSelDlg.spnFeatherChange(Sender: TObject);
begin
  if FUpdating or (frmMain = nil) then Exit;
  frmMain.FSelection.Feather := SpinPx(spnFeather);
  pboxEdge.Invalidate;
  if frmMain.FSelectionView = svMask then
    frmMain.PaintBox.Invalidate;
end;

// --- Suwak rozwijany strzalka przy polach Miekkosc krawedzi i Piksele. Jeden
// panel z suwakiem dla obu pol, wewnatrz okna, na wierzchu kontrolek pod polem.
// Wartosc rosnie z kwadratem polozenia (polowa suwaka = cwierc zakresu):
// male wartosci, uzywane najczesciej, ustawia sie dokladnie.

procedure TSelDlg.btnSlideClick(Sender: TObject);
var
  Spin: TSpinEdit;
  Pad: Integer;
begin
  if frmMain = nil then Exit;
  if Sender = btnFeatherSlide then
    Spin := spnFeather
  else
    Spin := spnSelPx;
  if FSlideSpin = Spin then
  begin
    CloseSlide;   // drugie klikniecie strzalki chowa
    Exit;
  end;
  CloseSlide;
  Pad := CtrlGap;
  pnlSlide.SetBounds(cmbSelShape.Left, Spin.Top + Spin.Height + 2,
    cmbSelShape.Width, tbrSlide.Height + Pad * 2);
  tbrSlide.SetBounds(Pad, Pad, pnlSlide.Width - Pad * 2, tbrSlide.Height);
  shpSlide.Pen.Color := StyleServices.GetSystemColor(clHighlight);
  FSlideSpin := Spin;
  SlideFromSpin;
  pnlSlide.Visible := True;
  pnlSlide.BringToFront;
  if tbrSlide.CanFocus then
    tbrSlide.SetFocus;
end;

// Polozenie suwaka z liczby w polu. Liczba ponad koniec suwaka zostaje
// w polu, suwak stoi wtedy na koncu.
procedure TSelDlg.SlideFromSpin;
var
  Range, Val: Integer;
begin
  Range := Max(1, cSlidePxMax - FSlideSpin.MinValue);
  Val := EnsureRange(SpinPx(FSlideSpin), FSlideSpin.MinValue, cSlidePxMax);
  FSlidePos := Round(tbrSlide.Max *
    Sqrt((Val - FSlideSpin.MinValue) / Range));
  tbrSlide.Position := FSlidePos;
end;

// Zdarzenie przychodzi z opoznieniem (TPreviewThrottle), takze po ustawieniu
// suwaka z programu - FSlidePos odroznia przesuniecie przez uzytkownika.
procedure TSelDlg.tbrSlideChange(Sender: TObject);
var
  Range: Integer;
begin
  if (FSlideSpin = nil) or (tbrSlide.Position = FSlidePos) then Exit;
  FSlidePos := tbrSlide.Position;
  Range := Max(1, cSlidePxMax - FSlideSpin.MinValue);
  FSlideSpin.Value := FSlideSpin.MinValue +
    Round(Range * Sqr(FSlidePos / tbrSlide.Max));
end;

procedure TSelDlg.CloseSlide;
begin
  if FSlideSpin = nil then Exit;
  tbrSlideChange(tbrSlide);   // ostatnie przesuniecie, jesli jeszcze czeka
  FSlideSpin := nil;          // przed ukryciem: ukrycie wywoluje OnExit
  pnlSlide.Visible := False;
end;

procedure TSelDlg.tbrSlideExit(Sender: TObject);
begin
  CloseSlide;
end;

// Strzalki klawiatury: dokladnie o 1, niezaleznie od podzialki suwaka.
procedure TSelDlg.tbrSlideKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  Step: Integer;
begin
  if FSlideSpin = nil then Exit;
  case Key of
    VK_LEFT, VK_DOWN: Step := -1;
    VK_RIGHT, VK_UP: Step := 1;
    VK_RETURN:
      begin
        Key := 0;
        CloseSlide;
        Exit;
      end;
  else
    Exit;
  end;
  Key := 0;
  tbrSlideChange(tbrSlide);
  FSlideSpin.Value := EnsureRange(FSlideSpin.Value + Step,
    FSlideSpin.MinValue, FSlideSpin.MaxValue);
  SlideFromSpin;
end;

// Klikniecie poza suwakiem (takze na obrazie) i Esc chowaja go. Klikniecie
// dziala dalej normalnie; strzalke obsluguje btnSlideClick.
procedure TSelDlg.appSlideMessage(var Msg: TMsg; var Handled: Boolean);
var
  Btn: TSpeedButton;
  P: TPoint;
begin
  if FSlideSpin = nil then Exit;
  case Msg.message of
    WM_KEYDOWN:
      if Msg.wParam = VK_ESCAPE then
      begin
        CloseSlide;
        Handled := True;
      end;
    WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN,
    WM_NCLBUTTONDOWN, WM_NCRBUTTONDOWN:
      begin
        if (Msg.hwnd = tbrSlide.Handle) or (Msg.hwnd = pnlSlide.Handle) then Exit;
        if FSlideSpin = spnFeather then
          Btn := btnFeatherSlide
        else
          Btn := btnPxSlide;
        P := Btn.ScreenToClient(Msg.pt);
        if (Msg.message = WM_LBUTTONDOWN) and Btn.ClientRect.Contains(P) then Exit;
        CloseSlide;
      end;
  end;
end;

procedure TSelDlg.rbSelOutlineClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.SetSelectionView(svOutline);
end;

procedure TSelDlg.rbSelMaskClick(Sender: TObject);
begin
  if FUpdating then Exit;
  frmMain.SetSelectionView(svMask);
end;

procedure TSelDlg.tbrSelTolChange(Sender: TObject);
begin
  if FUpdating then Exit;
  if not tbrSelTol.Visible then Exit;
  lblSelTolVal.Caption := IntToStr(tbrSelTol.Position);
  frmMain.SetRetouchTolerance(tbrSelTol.Position);
  frmMain.DebouncedWandFromSeed(DebounceDelay);
end;

procedure TSelDlg.tbrSmartRangeChange(Sender: TObject);
begin
  if FUpdating or (frmMain = nil) then Exit;
  if not tbrSmartRange.Visible then Exit;
  lblSmartRangeVal.Caption := IntToStr(tbrSmartRange.Position);
  frmMain.FSelection.SmartRange := tbrSmartRange.Position;
end;

procedure TSelDlg.tbrSelTolKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if tbrSelTol.Visible then
    frmMain.DebouncedWandFromSeed(DebounceDelay);
end;

function TSelDlg.DebounceDelay: Integer;
begin
  Result := 200; // ms - patrz AGENTS.md: live z debounce dla różdżki.
end;

procedure TSelDlg.SyncStatus;
begin
  if Visible and not FUpdating then
  begin
    ResyncView;
    LayoutDialog;
  end;
end;

class procedure TSelDlg.ShowSelection;
begin
  if SelDlgInst = nil then
    SelDlgInst := TSelDlg.Create(Application);
  frmMain.DoSetSelectionShape(
    frmMain.FSelection.Shape);
  SelDlgInst.Show;
end;

end.
