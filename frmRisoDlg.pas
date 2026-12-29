unit frmRisoDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.UITypes,
  System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uRiso, uI18n, uTitleBar, uScreenSetup;

type
  TRisoVersion = (rvV1, rvV2, rvColors);

  // Sitodruk wielobarwny (2026-12-07: dawne Risografia v1 i v2 w jednym oknie).
  // Ten sam raster i te same zestawy farb; rvV1 dzieli obraz na farby wedlug
  // jasnosci, rvV2 wedlug barwy (kroki makr RISO1/RISO2 bez zmian), rvColors
  // wedlug kolorow - farby nalozone daja kolor piksela (uRiso.DoRisoV4Cell,
  // krok RISO4).
  // Dwa podglady (2026-12-07): caly obraz z miniatury (wskazanie miejsca,
  // ramka) i 100% liczony na pikselach zdjecia z komorka rastra calego
  // zdjecia - na miniaturze kropka i przesuniecie warstw wychodzily kilka razy
  // za duze. Wzor: frmScreenPrintDlg.
  // „Odwrotna kolejnosc farb” (2026-12-27): farby zestawu zamieniaja sie
  // miejscami, podzial i raster bez zmian (uRiso, parametr Reversed).
  // „Farby” (2026-12-29): CMYK - lista gotowych zestawow; Dwie farby - dwie
  // listy tych samych farb od najciemniejszej do najjasniejszej (uRiso,
  // cRisoInkOrder). Farba wybrana na jednej liscie jest na drugiej wyszarzona.
  TRisoDlg = class(TFotoForm)
    lblSep: TLabel;
    rbBright: TRadioButton;
    rbHue: TRadioButton;
    rbColors: TRadioButton;
    pnlInks: TPanel;
    lblInks: TLabel;
    rbCmyk: TRadioButton;
    rbPair: TRadioButton;
    lstPalettes: TListBox;
    lblInk1: TLabel;
    lblInk2: TLabel;
    lstInk1: TListBox;
    lstInk2: TListBox;
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    chkReverse: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure lstPalettesClick(Sender: TObject);
    procedure lstPalettesDrawItem(Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState);
    procedure lstInkClick(Sender: TObject);
    procedure lstSideKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure lstInkDrawItem(Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState);
    procedure rbInksClick(Sender: TObject);
    procedure rbSepClick(Sender: TObject);
    procedure chkReverseClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FVersion: TRisoVersion;
    FPrevW, FPrevH: Integer;   // rozmiar podgladu z proporcji zdjecia (limit 400)
    // podglad 100%: zrodlo FZoomW x FZoomH od (FZoomX, FZoomY) w FSourceBmp
    // (przy 200% polowa pola - uPreviewFit.ToggleZoom2)
    FZoomW, FZoomH: Integer;
    FZoomX, FZoomY: Integer;
    FZoomBmp: TBitmap;
    FZoomTimer: TTimer;
    FZoomDirty: Boolean;
    FScreen: TScreenSetupBox;   // kat sita, sito w lpi, kartka
    FInkPos: array[0..1] of Integer;   // wybrane pozycje list lstInk1, lstInk2
    function PaletteIndex: Integer;
    function CurrentPalette: TRisoPalette;
    function SepKind: Integer;
    procedure RunEffect(Bitmap: TBitmap);
    procedure ScreenChange(Sender: TObject);
    procedure FitPreview(pw, ph: Integer);
    procedure ApplyPreview;
    procedure ApplyFull;
    procedure RenderFragment;
    procedure RebuildZoom(X, Y: Integer);
    procedure ZoomTimerTick(Sender: TObject);
    function CursorRect: TRect;
  protected
    procedure DoShow; override;
  public
    procedure RefitButtons; override;
  end;

function ShowRisoDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  Vcl.Themes, uMacros, uEffectScale, uPreviewFit;

{$R *.dfm}

var
  // podzial na farby z ostatniego otwarcia okna (do zamkniecia programu)
  gLastRisoVersion: TRisoVersion = rvV1;
  gLastRisoReversed: Boolean = False;

function ShowRisoDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TRisoDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TRisoDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;
    Dlg.FScreen := TScreenSetupBox.Create(Dlg, Dlg.ContentParent, Bitmap, Dlg.ScreenChange);
    Dlg.FVersion := gLastRisoVersion;
    Dlg.chkReverse.Checked := gLastRisoReversed;
    case Dlg.FVersion of
      rvV1: Dlg.rbBright.Checked := True;
      rvV2: Dlg.rbHue.Checked := True;
    else
      Dlg.rbColors.Checked := True;
    end;

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Scaled := TBitmap.Create;
    try
      Scaled.PixelFormat := pf24bit;
      Scaled.SetSize(pw, ph);
      Scaled.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

      Dlg.FOriginalPreview := TBitmap.Create;
      Dlg.FOriginalPreview.PixelFormat := pf24bit;
      Dlg.FOriginalPreview.SetSize(pw, ph);
      Dlg.FOriginalPreview.Canvas.Draw(0, 0, Scaled);

      Dlg.FWorkingPreview := TBitmap.Create;
      Dlg.FWorkingPreview.PixelFormat := pf24bit;
      Dlg.FWorkingPreview.SetSize(pw, ph);
    finally
      Scaled.Free;
    end;

    Dlg.FitPreview(pw, ph);

    // Podglad 100%: pole tej wielkosci co podglad calosci, fragment 1:1
    // pikseli zdjecia, na poczatek ze srodka.
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomX := Max(0, (Bitmap.Width - pw) div 2);
    Dlg.FZoomY := Max(0, (Bitmap.Height - ph) div 2);
    // polozenie obu podgladow i pola 200%: RefitButtons

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      // krok makra: numer palety (ta sama lista w v1 i v2)|odwrotna kolejnosc 0/1
      // i od 2.1 |kat x 10|lpi|kartka, gdy inne niz domyslne
      gLastRisoVersion := Dlg.FVersion;
      gLastRisoReversed := Dlg.chkReverse.Checked;
      case Dlg.FVersion of
        rvV1: gMacroPending.Code := 'RISO1';
        rvV2: gMacroPending.Code := 'RISO2';
      else
        gMacroPending.Code := 'RISO4';
      end;
      gMacroPending.Params := IntToStr(Dlg.PaletteIndex) + '|' +
        IntToStr(Ord(Dlg.chkReverse.Checked)) + ScreenSetupToStr(Dlg.FScreen.Setup);
      Dlg.ApplyFull;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TRisoDlg }

procedure TRisoDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  DoubleBuffered := True;
  lstPalettes.Clear;
  for I := 0 to GetRisoPaletteCount - 1 do
    lstPalettes.Items.Add(GetRisoPaletteName(I));
  for I := 0 to cRisoInkCount - 1 do
  begin
    lstInk1.Items.Add(RisoInkName(cRisoInkOrder[I]));
    lstInk2.Items.Add(RisoInkName(cRisoInkOrder[I]));
    // na poczatek granatowa (8) i zolta (14)
    if cRisoInkOrder[I] = 8 then FInkPos[0] := I;
    if cRisoInkOrder[I] = 14 then FInkPos[1] := I;
  end;
  lstInk1.ItemIndex := FInkPos[0];
  lstInk2.ItemIndex := FInkPos[1];
  lstPalettes.ItemIndex := 0;
  // rozmiar listy, podgladu i okna: RefitButtons
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
end;

// Strzalki od razu na liscie zestawow; TFotoForm.DoShow daje klawiature OK,
// a Enter i tak dziala (OK jest domyslny).
procedure TRisoDlg.DoShow;
begin
  inherited DoShow;
  if lstPalettes.CanFocus then
    ActiveControl := lstPalettes
  else if lstInk1.CanFocus then
    ActiveControl := lstInk1;
end;

procedure TRisoDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

// Numer zestawu w uRiso (i w makrach).
function TRisoDlg.PaletteIndex: Integer;
begin
  if rbPair.Checked then
    Result := RisoPairIndex(cRisoInkOrder[FInkPos[0]], cRisoInkOrder[FInkPos[1]])
  else
    Result := lstPalettes.ItemIndex;
end;

function TRisoDlg.CurrentPalette: TRisoPalette;
begin
  Result := GetRisoPalette(PaletteIndex);
end;

// Podzial na farby jak w uRiso.DoRiso.
function TRisoDlg.SepKind: Integer;
begin
  case FVersion of
    rvV1: Result := 1;
    rvV2: Result := 2;
  else
    Result := 4;
  end;
end;

procedure TRisoDlg.RunEffect(Bitmap: TBitmap);
begin
  DoRiso(Bitmap, SepKind, CurrentPalette, chkReverse.Checked, FScreen.Setup);
end;

procedure TRisoDlg.ScreenChange(Sender: TObject);
begin
  if FWorkingPreview <> nil then ApplyPreview;
end;

procedure TRisoDlg.FitPreview(pw, ph: Integer);
// Podgląd: rozmiar z proporcji zdjęcia (pw x ph, już ograniczone do 400 px
// w ShowRisoDlg). Położenie i rozmiar okna liczy RefitButtons (wcześniej
// obszar podglądu brany ze sztywnego ClientWidth z DFM).
begin
  if (pw <= 0) or (ph <= 0) then Exit;
  FPrevW := pw;
  FPrevH := ph;
  pboxPreview.Width := pw;
  pboxPreview.Height := ph;
end;

// Uklad z zawartosci (2026-10-21; wczesniej sztywne 640x465, lista 395 px
// wysokosci, szerokosc listy z zapasem 30 px liczona raz w FormCreate).
// U gory wiersz „Podzial na farby:” z dwoma polami wyboru obok etykiety
// (2026-12-07). Pod nim lista po lewej pokazuje wszystkie zestawy (bez
// przewijania), szerokosc z najdluzszej nazwy; po prawej podglad calosci
// i obok podglad 100% z polem 200% pod spodem (2026-12-07), lista i para
// podgladow wysrodkowane w pionie wzgledem siebie; OK/Anuluj do prawej.
// Pod podzialem na farby wiersz: kat sita, sito, kartka (2026-12-28).
// Kolumna po lewej (2026-12-29): wiersz „Farby:” z CMYK / Dwie farby, pod nim
// lista zestawow albo dwie listy farb z podpisami. Szerokosc i wysokosc liczone
// z obu ukladow, zeby okno nie zmienialo rozmiaru przy przelaczaniu.
// Pole „Odwrotna kolejnosc farb” pod podgladem calosci, w wierszu pola 200%;
// przy waskim podgladzie (zdjecie pionowe, zaznaczenie) wiersz nizej.
// Odstepy z czcionki.
procedure TRisoDlg.RefitButtons;
var
  Margin, I, W, IH, AreaH, X2, TH, RowH, Top0, PrevAreaH, PrevTop: Integer;
  ColW, ColH, ColTop, InkW: Integer;   // kolumna farb po lewej
  RevBelow: Boolean;
begin
  inherited;
  Margin := CtrlGap * 3;

  // wiersz podzialu na farby: wysokosc pol wyboru z czcionki (jak Duplikator)
  TH := Canvas.TextHeight('Wg');
  rbBright.Height := TH + 4;
  rbHue.Height := TH + 4;
  rbColors.Height := TH + 4;
  rbBright.Width := Canvas.TextWidth(rbBright.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  rbHue.Width := Canvas.TextWidth(rbHue.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  rbColors.Width := Canvas.TextWidth(rbColors.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  chkReverse.Height := TH + CtrlGap;   // jak pole 200% (PlaceZoom2Check)
  chkReverse.Width := Canvas.TextWidth(chkReverse.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 2;
  RowH := Max(lblSep.Height, rbBright.Height);
  lblSep.SetBounds(Margin, Margin + (RowH - lblSep.Height) div 2,
    lblSep.Width, lblSep.Height);
  rbBright.Left := lblSep.Left + lblSep.Width + CtrlGap * 2;
  rbBright.Top := Margin + (RowH - rbBright.Height) div 2;
  rbHue.Left := rbBright.Left + rbBright.Width + CtrlGap * 2;
  rbHue.Top := rbBright.Top;
  rbColors.Left := rbHue.Left + rbHue.Width + CtrlGap * 2;
  rbColors.Top := rbBright.Top;
  Top0 := Margin + RowH + SectionGap;

  IH := TH;   // wysokosc wiersza z czcionki interfejsu
  // wiersz „Farby:” (panel - osobna grupa pol wyboru)
  lblInks.SetBounds(0, Max(0, (TH + 4 - lblInks.Height) div 2),
    lblInks.Width, lblInks.Height);
  rbCmyk.SetBounds(lblInks.Width + CtrlGap * 2, 0, Canvas.TextWidth(rbCmyk.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12, TH + 4);
  rbPair.SetBounds(rbCmyk.Left + rbCmyk.Width + CtrlGap * 2, 0,
    Canvas.TextWidth(rbPair.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + 12, TH + 4);
  ColW := rbPair.Left + rbPair.Width;

  // szerokosc zestawu CMYK i jednej listy farb (kwadracik koloru + nazwa)
  W := 0;
  for I := 0 to lstPalettes.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(lstPalettes.Items[I]));
  lstPalettes.ItemHeight := IH;
  lstPalettes.ClientWidth := W + CtrlGap * 4;
  ColW := Max(ColW, lstPalettes.Width);
  W := 0;
  for I := 0 to lstInk1.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(lstInk1.Items[I]));
  lstInk1.ItemHeight := IH;
  lstInk2.ItemHeight := IH;
  lstInk1.ClientWidth := IH + W + CtrlGap * 3;
  InkW := Max(lstInk1.Width, Max(lblInk1.Width, lblInk2.Width));
  ColW := Max(ColW, InkW * 2 + CtrlGap * 2);
  InkW := (ColW - CtrlGap * 2) div 2;

  pnlInks.SetBounds(Margin, 0, ColW, TH + 4);
  lstPalettes.Left := Margin;
  lstPalettes.Width := ColW;
  lstPalettes.ClientHeight := Max(1, lstPalettes.Items.Count) * IH;
  lstInk1.Left := Margin;
  lstInk1.Width := InkW;
  lstInk1.ClientHeight := Max(1, lstInk1.Items.Count) * IH;
  lstInk2.Left := Margin + ColW - InkW;
  lstInk2.Width := InkW;
  lstInk2.ClientHeight := lstInk1.ClientHeight;
  lblInk1.Left := lstInk1.Left;
  lblInk2.Left := lstInk2.Left;
  ColH := pnlInks.Height + RowGap + Max(lstPalettes.Height,
    lblInk1.Height + CtrlGap div 2 + lstInk1.Height);

  // kat sita, sito, kartka i ostrzezenie na szerokosc okna
  if FScreen <> nil then
  begin
    I := Max(rbColors.Left + rbColors.Width - Margin,
      ColW + SectionGap + FPrevW * 2 + CtrlGap * 2);
    Top0 := FScreen.PlaceRow(Margin, Top0 - SectionGap + RowGap, I) + RowGap;
  end;

  // para podgladow + pole 200% pod podgladem 100% (wysokosc z PlaceZoom2Check)
  PrevAreaH := 0;
  RevBelow := chkReverse.Width > FPrevW;
  if FPrevW > 0 then
  begin
    pboxZoom.SetBounds(0, 0, FPrevW, FPrevH);
    PlaceZoom2Check(Self, chkZoom2, pboxZoom);
    PrevAreaH := FPrevH + RowGap + chkZoom2.Height;
    if RevBelow then PrevAreaH := PrevAreaH + RowGap + chkReverse.Height;
  end;
  AreaH := Max(ColH, PrevAreaH);
  ColTop := Top0 + (AreaH - ColH) div 2;
  pnlInks.Top := ColTop;
  ColTop := ColTop + pnlInks.Height + RowGap;
  lstPalettes.Top := ColTop;
  lblInk1.Top := ColTop;
  lblInk2.Top := ColTop;
  lstInk1.Top := ColTop + lblInk1.Height + CtrlGap div 2;
  lstInk2.Top := lstInk1.Top;
  X2 := Margin + ColW + SectionGap;
  if FPrevW > 0 then
  begin
    PrevTop := Top0 + (AreaH - PrevAreaH) div 2;
    pboxPreview.SetBounds(X2, PrevTop, FPrevW, FPrevH);
    pboxZoom.SetBounds(X2 + FPrevW + CtrlGap * 2, PrevTop, FPrevW, FPrevH);
    PlaceZoom2Check(Self, chkZoom2, pboxZoom);
    chkReverse.Left := X2;
    chkReverse.Top := chkZoom2.Top;
    if RevBelow then
      chkReverse.Top := chkZoom2.Top + chkZoom2.Height + RowGap;
  end;

  btnOK.Top := Top0 + AreaH + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  // FitToContent wpisuje wlasna wysokosc wiersza
  lstPalettes.ItemHeight := IH;
  lstInk1.ItemHeight := IH;
  lstInk2.ItemHeight := IH;
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

procedure TRisoDlg.lstPalettesClick(Sender: TObject);
begin
  if lstPalettes.ItemIndex >= 0 then ApplyPreview;
end;

// Nazwa zestawu. Tlo i kolor zaznaczonego wiersza ustawia VCL przed zdarzeniem.
procedure TRisoDlg.lstPalettesDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
begin
  C := lstPalettes.Canvas;
  C.FillRect(Rect);
  if (Index < 0) or (Index >= lstPalettes.Items.Count) then Exit;
  C.Brush.Style := bsClear;
  C.TextOut(Rect.Left + 2, Rect.Top + (Rect.Height - C.TextHeight('Wg')) div 2,
    lstPalettes.Items[Index]);
  C.Brush.Style := bsSolid;
end;

// Farba zajeta przez druga liste: strzalki ja przeskakuja, klikniecie nic nie
// zmienia.
procedure TRisoDlg.lstInkClick(Sender: TObject);
var
  L: TListBox;
  Me, P, Taken: Integer;
  ByArrow: Boolean;
begin
  L := Sender as TListBox;
  Me := Ord(L = lstInk2);
  Taken := FInkPos[1 - Me];
  P := L.ItemIndex;
  if P < 0 then Exit;
  if P = Taken then
  begin
    ByArrow := (GetKeyState(VK_UP) < 0) or (GetKeyState(VK_DOWN) < 0);
    if ByArrow and (Abs(P - FInkPos[Me]) = 1) then
      P := P + (P - FInkPos[Me])
    else
      P := FInkPos[Me];
    if (P < 0) or (P >= cRisoInkCount) then P := FInkPos[Me];
    L.ItemIndex := P;
  end;
  if P = FInkPos[Me] then Exit;
  FInkPos[Me] := P;
  // wyszarzona pozycja na drugiej liscie
  lstInk1.Invalidate;
  lstInk2.Invalidate;
  ApplyPreview;
end;

// Strzalki w bok jak w menu aparatu: CMYK - pierwsza farba - druga farba;
// w gore i w dol wybor na liscie. Na koncach nic. Tabulator bez zmian.
procedure TRisoDlg.lstSideKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  K: Word;
begin
  if (Key <> VK_LEFT) and (Key <> VK_RIGHT) then Exit;
  K := Key;
  Key := 0;
  if K = VK_RIGHT then
  begin
    if Sender = lstPalettes then
    begin
      rbPair.Checked := True;   // rbInksClick pokazuje listy farb
      lstInk1.SetFocus;
    end
    else if Sender = lstInk1 then
      lstInk2.SetFocus;
  end
  else if Sender = lstInk2 then
    lstInk1.SetFocus
  else if Sender = lstInk1 then
  begin
    rbCmyk.Checked := True;
    lstPalettes.SetFocus;
  end;
end;

// Kwadracik w kolorze farby i nazwa; farba z drugiej listy wyszarzona.
procedure TRisoDlg.lstInkDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  L: TListBox;
  C: TCanvas;
  Back, Fore: TColor;
  Side, Y: Integer;
begin
  L := Control as TListBox;
  C := L.Canvas;
  C.FillRect(Rect);
  if (Index < 0) or (Index >= cRisoInkCount) then Exit;
  Back := C.Brush.Color;
  Fore := C.Font.Color;
  Side := Rect.Height - 6;
  Y := Rect.Top + 3;
  C.Pen.Color := Fore;
  C.Brush.Color := RisoInkColor(cRisoInkOrder[Index]);
  C.Rectangle(Rect.Left + 3, Y, Rect.Left + 3 + Side, Y + Side);
  if Index = FInkPos[Ord(L = lstInk1)] then
    C.Font.Color := StyleServices.GetStyleFontColor(sfListItemTextDisabled);
  C.Brush.Style := bsClear;
  C.TextOut(Rect.Left + 3 + Side + CtrlGap,
    Rect.Top + (Rect.Height - C.TextHeight('Wg')) div 2, L.Items[Index]);
  C.Brush.Style := bsSolid;
  C.Brush.Color := Back;
  C.Font.Color := Fore;
end;

procedure TRisoDlg.rbInksClick(Sender: TObject);
begin
  if csLoading in ComponentState then Exit;
  lstPalettes.Visible := rbCmyk.Checked;
  lblInk1.Visible := rbPair.Checked;
  lblInk2.Visible := rbPair.Checked;
  lstInk1.Visible := rbPair.Checked;
  lstInk2.Visible := rbPair.Checked;
  // po kliknieciu myszka klawiatura na liste, zeby strzalki zmienialy farby,
  // a nie to pole
  if Visible and (GetKeyState(VK_UP) >= 0) and (GetKeyState(VK_DOWN) >= 0) and
    (GetKeyState(VK_LEFT) >= 0) and (GetKeyState(VK_RIGHT) >= 0) then
    if rbPair.Checked then
      lstInk1.SetFocus
    else
      lstPalettes.SetFocus;
  if FWorkingPreview <> nil then ApplyPreview;
end;

procedure TRisoDlg.rbSepClick(Sender: TObject);
begin
  if rbColors.Checked then
    FVersion := rvColors
  else if rbHue.Checked then
    FVersion := rvV2
  else
    FVersion := rvV1;
  // ustawienie pola w ShowRisoDlg - przed utworzeniem podgladu
  if FWorkingPreview <> nil then ApplyPreview;
end;

procedure TRisoDlg.chkReverseClick(Sender: TObject);
begin
  // ustawienie pola w ShowRisoDlg - przed utworzeniem podgladu
  if FWorkingPreview <> nil then ApplyPreview;
end;

procedure TRisoDlg.ApplyPreview;
begin
  FScreen.RunPreview(FWorkingPreview, FOriginalPreview, RunEffect);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

// Pozycja ramki podgladu 100% w pikselach podgladu calosci.
function TRisoDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FPrevW / FSourceBmp.Width;
  Sy := FPrevH / FSourceBmp.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FPrevW, Round((FZoomX + FZoomW) * Sx));
  Result.Bottom := Min(FPrevH, Round((FZoomY + FZoomH) * Sy));
end;

procedure TRisoDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  MaxX := Max(0, FSourceBmp.Width - FZoomW);
  MaxY := Max(0, FSourceBmp.Height - FZoomH);
  X := EnsureRange(X, 0, MaxX);
  Y := EnsureRange(Y, 0, MaxY);
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  FZoomX := X;
  FZoomY := Y;
  // ramka od razu, ciezkie przeliczenie fragmentu przez FZoomTimer
  pboxPreview.Invalidate;
  FZoomDirty := True;
  if (FZoomTimer <> nil) and (not FZoomTimer.Enabled) then
    FZoomTimer.Enabled := True;
end;

// Podglad 100%: fragment zdjecia z komorka rastra i rogiem siatki calego
// zdjecia (jak po OK). Margines cMargin pikseli: warstwy biora piksel
// przesuniety o Dx/Dy zestawu (do 2 px), bez marginesu brzeg fragmentu
// zostawalby bez farby.
procedure TRisoDlg.RenderFragment;
const
  cMargin = 4;
var
  X0, Y0, X1, Y1, CW, CH, MX, MY, MW, MH: Integer;
  Region: TBitmap;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  X0 := Max(0, FZoomX);
  Y0 := Max(0, FZoomY);
  X1 := Min(FSourceBmp.Width, FZoomX + FZoomW);
  Y1 := Min(FSourceBmp.Height, FZoomY + FZoomH);
  CW := X1 - X0;
  CH := Y1 - Y0;
  if (CW <= 0) or (CH <= 0) then Exit;
  MX := Max(0, X0 - cMargin);
  MY := Max(0, Y0 - cMargin);
  MW := Min(FSourceBmp.Width, X1 + cMargin) - MX;
  MH := Min(FSourceBmp.Height, Y1 + cMargin) - MY;
  Region := TBitmap.Create;
  try
    Region.PixelFormat := pf24bit;
    Region.SetSize(MW, MH);
    Region.Canvas.CopyRect(Rect(0, 0, MW, MH), FSourceBmp.Canvas,
      Rect(MX, MY, MX + MW, MY + MH));
    DoRisoPart(Region, SepKind, CurrentPalette, chkReverse.Checked, FScreen.Setup,
      RisoTile(FSourceBmp.Width, FSourceBmp.Height, FScreen.Setup),
      MX + EffectOrgX(FSourceBmp.Width), MY + EffectOrgY(FSourceBmp.Height));
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, CW, CH), Region.Canvas,
      Rect(X0 - MX, Y0 - MY, X0 - MX + CW, Y0 - MY + CH));
  finally
    Region.Free;
  end;
  FZoomDirty := False;
end;

procedure TRisoDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty and (FZoomBmp <> nil) then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

procedure TRisoDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if (FSourceBmp = nil) or (FPrevW <= 0) or (FPrevH <= 0) then Exit;
  // srodek kursora = srodek podgladu 100% (jak w Sitodruku)
  RebuildZoom(Round(X * FSourceBmp.Width / FPrevW) - FZoomW div 2,
    Round(Y * FSourceBmp.Height / FPrevH) - FZoomH div 2);
end;

procedure TRisoDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
  end;
  // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
  EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
  if Assigned(FZoomBmp) then
    DrawZoomBitmap(pboxZoom.Canvas,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY),
        FZoomW, FZoomH, chkZoom2.Checked);
end;

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TRisoDlg.chkZoom2Click(Sender: TObject);
begin
  if FSourceBmp = nil then Exit;
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TRisoDlg.ApplyFull;
begin
  RunEffect(FSourceBmp);
end;

procedure TRisoDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH: Integer;
  NewW, NewH: Integer;
  TargetW, TargetH: Integer;
  Scale: Double;
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);

    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
    begin
      SrcW := FWorkingPreview.Width;
      SrcH := FWorkingPreview.Height;
      if (SrcW = 0) or (SrcH = 0) then Exit;

      TargetW := pboxPreview.ClientWidth;
      TargetH := pboxPreview.ClientHeight;

      Scale := Min(TargetW / SrcW, TargetH / SrcH);
      NewW := Round(SrcW * Scale);
      NewH := Round(SrcH * Scale);

      DestRect := Rect(
        (TargetW - NewW) div 2,
        (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW,
        (TargetH - NewH) div 2 + NewH
      );

      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;

    if (FSourceBmp <> nil) and (FZoomBmp <> nil) and (FPrevW > 0) then
    begin
      // ramka obszaru podgladu 100% (czarna z biala obwodka, jak w Sitodruku)
      DestRect := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(DestRect);
      Pen.Color := clWhite;
      FrameRect(Rect(DestRect.Left - 1, DestRect.Top - 1,
        DestRect.Right + 1, DestRect.Bottom + 1));
      Brush.Style := bsSolid;
    end;
  end;
end;

end.
