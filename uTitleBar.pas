unit uTitleBar;

interface

uses
  System.Types, System.Classes, Vcl.Controls, Vcl.Graphics, Vcl.Forms,
  Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.TitleBarCtrls;

type
  TFotoForm = class(TForm)
  strict private
    FTitleBarApplied: Boolean;
    FContentHost: TPanel;
    FTitleBarPanel: TTitleBarPanel;
    FBarHeight: Integer;
    FBeforeReady: Boolean;     // okno rysuje podglad przez BeforeView
    FShowingBefore: Boolean;
    FBeforeTimer: TTimer;
    FBeforeZoomBmp: TBitmap;
    procedure BeforeInit;
    procedure BeforeTick(Sender: TObject);
    procedure BeforeChange(AShow: Boolean);
    procedure TitleBarPanelPaint(Sender: TObject; Canvas: TCanvas; var ARect: TRect);
  protected
    function UseCustomTitleBar: Boolean; virtual;
    procedure DoShow; override;
    procedure CMParentFontChanged(var Message: TCMParentFontChanged); message CM_PARENTFONTCHANGED;
    procedure CMChildKey(var Message: TCMChildKey); message CM_CHILDKEY;
    procedure LayoutDialogContent;
  public
    procedure AfterConstruction; override;
    destructor Destroy; override;
    // Przytrzymany P = podglad bez biezacego efektu. Okno rysuje w OnPaint
    // bitmape zwrocona przez BeforeView (caly obraz) i BeforeZoom (fragment
    // 100% od X0, Y0); pierwsze uzycie wlacza klawisz i dymek.
    function BeforeView(Work, Orig: TBitmap): TBitmap;
    function BeforeZoom(Work, Src: TBitmap; X0, Y0: Integer): TBitmap;
    property ShowingBefore: Boolean read FShowingBefore;
    function ContentParent: TWinControl;
    function TitleBarGap: Integer;
    function CtrlGap: Integer;
    function RowGap: Integer;
    function SectionGap: Integer;
    procedure FitToContent(AMarginBottom: Integer = 8; AMarginRight: Integer = 8);
    procedure ReflowTrackBarRows; overload;
    procedure ReflowTrackBarRows(Host: TWinControl); overload;
    procedure CenterHorizontally(C: TControl);
    procedure AlignRightEdge(C: TControl; Margin: Integer = 0);
    procedure AlignButtonsRight(const Buttons: array of TButton; RightMargin: Integer = 0);
    procedure ButtonsToLeft(const Buttons: array of TButton; LeftMargin: Integer = 0);
    procedure FitRadioGroupHeight(G: TRadioGroup);
    function StackBelow(TopOf: Integer; Gap: Integer): Integer; overload;
    function StackBelow(C: TControl; Gap: Integer): Integer; overload;
    procedure FitHeight(MarginBottom: Integer = 0);
    function ButtonPad: Integer;
    function WidestCaption(const ASkip: array of TControl): Integer;
    procedure FitButton(B: TButton; AMinWidth: Integer = 85);
    procedure FitButtonGroup(const Buttons: array of TButton; AMinWidth: Integer = 85);
    procedure RefitButtons; virtual;
    procedure DisableTrackBarTicks;
  private
    procedure DisableTrackBarTicksIn(Host: TWinControl);
    procedure FitOkCancelPair;
    procedure FitSingleButton;
  end;

procedure PaintTitleBarCaption(Canvas: TCanvas; const ARect: TRect; AForm: TCustomForm);

// Kolor tla okna w biezacym motywie - do malowania wokol obrazu w podgladach.
// Samo clBtnFace to kolor systemu Windows: w kolorowych i ciemnych motywach
// dawalo jasnoszare pasy.
function ThemeFace: TColor;

implementation

uses
  System.SysUtils, System.Math, Winapi.Windows, Vcl.Themes, Vcl.ComCtrls,
  Vcl.Buttons, uI18n, uPreviewFit, uWrappedCheck;

type
  TCaptionAccess = class(TControl);

var
  gFaceStyle: string = '';   // motyw, dla ktorego policzono gFaceColor
  gFaceColor: TColor = clBtnFace;

// Tlo malowane tak jak w TFormStyleHook.PaintBackground (Vcl.Forms.pas:19018),
// kolor ze srodka - w czesci motywow clBtnFace motywu nie jest kolorem okna.
function ThemeFace: TColor;
var
  B: Vcl.Graphics.TBitmap;
  D: TThemedElementDetails;
begin
  if not StyleServices.Available or StyleServices.IsSystemStyle then
    Exit(clBtnFace);
  if gFaceStyle <> StyleServices.Name then
  begin
    gFaceColor := StyleServices.GetSystemColor(clBtnFace);
    B := Vcl.Graphics.TBitmap.Create;
    try
      B.PixelFormat := pf24bit;
      B.SetSize(64, 64);
      B.Canvas.Brush.Color := gFaceColor;
      B.Canvas.FillRect(TRect.Create(0, 0, 64, 64));
      D := Default(TThemedElementDetails);
      D.Element := teWindow;
      StyleServices.DrawElement(B.Canvas.Handle, D, TRect.Create(0, 0, 64, 64));
      gFaceColor := B.Canvas.Pixels[32, 32];
    finally
      B.Free;
    end;
    gFaceStyle := StyleServices.Name;
  end;
  Result := gFaceColor;
end;

// Odczyty liczbowe przy suwakach (TLabel z AutoSize = False, tlo okna) jako
// nieprzezroczyste: przezroczysty TLabel przy kazdej zmianie Caption kaze
// wymazac tlo pod soba (Vcl.Controls.pas:7199-7200), przez co podglad migal
// (Posteryzacja, Ziarno filmowe). Etykiety opisowe maja AutoSize = True - bez
// zmian. Kolor tla z motywu.
procedure MakeReadoutsOpaque(Host: TWinControl);
var
  I: Integer;
  C: TControl;
  L: TLabel;
begin
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if C is TLabel then
    begin
      L := TLabel(C);
      if (not L.AutoSize) and L.Transparent and (L.Color = clBtnFace) then
      begin
        L.Transparent := False;
        L.Color := ThemeFace;
      end;
    end
    else if C is TWinControl then
      MakeReadoutsOpaque(TWinControl(C));
  end;
end;

// Podglady (pboxPreview, pboxZoom) nieprzezroczyste: Invalidate bez wymazania
// tla pod obrazem - inaczej podglad bez FitPreviewToDialog migal jak stroboskop
// (Wegiel). Audyt 2026-11-28 (tools/tmp/paintbox_audit.txt): kazda procedura
// malujaca tych kontrolek zamalowuje caly obszar (FillRect albo Draw bitmapy
// o rozmiarze podgladu), wiec nic nie zostaje po poprzedniej klatce.
// pboxSrc/pboxDst (Korekta perspektywy, 2026-12-20): obie procedury zaczynaja
// od FillRect calego obszaru; bez tego obraz migal przy przeciaganiu naroznika.
// pboxLamp (wykres lampy w Reflektorze, 2026-12-21): przezroczysty wykres
// odswiezany razem z podgladem wymazywal tlo calego obszaru i podglad migal.
procedure MakePreviewsOpaque(Host: TWinControl);
var
  I: Integer;
  C: TControl;
begin
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if (C is TPaintBox) and (SameText(C.Name, 'pboxPreview') or SameText(C.Name, 'pboxZoom') or
      SameText(C.Name, 'pboxSrc') or SameText(C.Name, 'pboxDst') or
      SameText(C.Name, 'pboxLamp') or SameText(C.Name, 'pboxEdge')) then
      C.ControlStyle := C.ControlStyle + [csOpaque]
    else if C is TWinControl then
      MakePreviewsOpaque(TWinControl(C));
  end;
end;

const
  cTextOffset = 6;
  cTitleBarHeight = 32;


function TFotoForm.UseCustomTitleBar: Boolean;
begin
  Result := False;
end;

function TFotoForm.ContentParent: TWinControl;
begin
  if FTitleBarApplied then
    Result := FContentHost
  else
    Result := Self;
end;

function TFotoForm.TitleBarGap: Integer;
begin
  if FTitleBarApplied then
    Result := 36
  else
    Result := 0;
end;

function TFotoForm.CtrlGap: Integer;
begin
  Result := 4;
end;

function TFotoForm.RowGap: Integer;
begin
  Result := Self.Canvas.TextHeight('Wg') div 3;
end;

function TFotoForm.SectionGap: Integer;
begin
  Result := Self.Canvas.TextHeight('Wg');
end;

procedure TFotoForm.FitToContent(AMarginBottom: Integer = 8; AMarginRight: Integer = 8);
var
  I: Integer;
  C: TControl;
  MaxBottom, MaxRight: Integer;
begin
  MaxBottom := 0;
  MaxRight := 0;

  for I := 0 to Self.ControlCount - 1 do
  begin
    C := Self.Controls[I];
    if (C = FTitleBarPanel) or (C = FContentHost) then
      Continue;
    if not C.Visible then
      Continue;
    if C is TListBox then
      TListBox(C).ItemHeight := TListBox(C).Canvas.TextHeight('Wg') + 2;
    if C.Top + C.Height > MaxBottom then
      MaxBottom := C.Top + C.Height;
    if C.Left + C.Width > MaxRight then
      MaxRight := C.Left + C.Width;
  end;

  ClientHeight := MaxBottom + AMarginBottom + TitleBarGap;
  ClientWidth := MaxRight + AMarginRight;
end;

procedure TFotoForm.CenterHorizontally(C: TControl);
begin
  C.Left := (ClientWidth - C.Width) div 2;
end;

procedure TFotoForm.AlignRightEdge(C: TControl; Margin: Integer);
begin
  C.Left := ClientWidth - Margin - C.Width;
end;

procedure TFotoForm.AlignButtonsRight(const Buttons: array of TButton; RightMargin: Integer);
var
  I: Integer;
  X: Integer;
begin
  if Length(Buttons) = 0 then Exit;
  X := ClientWidth - RightMargin;
  for I := High(Buttons) downto Low(Buttons) do
  begin
    Dec(X, Buttons[I].Width);
    Buttons[I].Left := X;
    Dec(X, CtrlGap * 2);
  end;
end;

// Przed FitToContent w oknach, ktore potem wolaja AlignButtonsRight: przyciski
// od lewego marginesu, obok siebie (odstep jak w AlignButtonsRight). Inaczej
// FitToContent mierzy je w pozycjach z .dfm i okno wychodzi szersze niz
// zawartosc - pusty pas po prawej (2026-10-23, okno Wydajnosc). Para nadal
// wymusza minimalna szerokosc okna, bo stoi w pomiarze.
procedure TFotoForm.ButtonsToLeft(const Buttons: array of TButton; LeftMargin: Integer);
var
  I, X: Integer;
begin
  X := LeftMargin;
  for I := Low(Buttons) to High(Buttons) do
  begin
    Buttons[I].Left := X;
    Inc(X, Buttons[I].Width + CtrlGap * 2);
  end;
end;

// Wysokosc ramki wyboru z czcionki i liczby wierszy (wzor frmPerformanceDlg:
// TRadioGroup.ArrangeButtons daje pozycji (Height - tmHeight - 5) div wiersze,
// Vcl.ExtCtrls.pas). Wysokosc z .dfm jest pod 9 pt - przy 12 pt kolka i
// napisy lezaly na dolnej krawedzi ramki (2026-10-23, Inne retrokomputery).
procedure TFotoForm.FitRadioGroupHeight(G: TRadioGroup);
var
  TH, Rows: Integer;
begin
  Canvas.Font.Assign(G.Font);
  TH := Canvas.TextHeight('Wg');
  Canvas.Font.Assign(Font);
  Rows := (Max(1, G.Items.Count) + Max(1, G.Columns) - 1) div Max(1, G.Columns);
  G.Height := TH + 5 + Rows * (TH + RowGap * 2);
end;

function TFotoForm.StackBelow(TopOf: Integer; Gap: Integer): Integer;
begin
  Result := TopOf + Gap;
end;

function TFotoForm.StackBelow(C: TControl; Gap: Integer): Integer;
begin
  Result := C.Top + C.Height + Gap;
end;

procedure TFotoForm.FitHeight(MarginBottom: Integer);
var
  Host: TWinControl;
  I: Integer;
  C: TControl;
  MaxBottom: Integer;
begin
  Host := ContentParent;
  MaxBottom := 0;
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if not C.Visible then Continue;
    if C.Top + C.Height > MaxBottom then
      MaxBottom := C.Top + C.Height;
  end;
  ClientHeight := MaxBottom + MarginBottom + TitleBarGap;
end;

procedure TFotoForm.AfterConstruction;
var
  Panel: TTitleBarPanel;
  CanApply: Boolean;
  I: Integer;
begin
  inherited AfterConstruction;
  // Forma bez .dfm (CreateNew) nie dostaje czcionki programu: robi to tylko
  // Loaded przy ParentFont = True z .dfm, a SetParentFont bez rodzica niczego
  // nie wysyla (Vcl.Controls.pas:6979-6980). Formy z .dfm maja ParentFont =
  // True (regula AGENTS.md), wiec ten warunek ich nie dotyczy. Font.Assign
  // zeruje ParentFont, stad ParentFont := True po nim - dalsze zmiany
  // Application.DefaultFont dojda przez CMParentFontChanged.
  if (not ParentFont) and (Parent = nil) and not (csDesigning in ComponentState) then
  begin
    Font.Assign(Application.DefaultFont);
    ParentFont := True;
  end;
  CanApply := (not (csDesigning in ComponentState)) and (not FTitleBarApplied)
    and UseCustomTitleBar and CustomTitleBar.Supported
    and (FormStyle <> fsMDIChild) and (Parent = nil);
  if CanApply then
  begin
    FTitleBarApplied := True;

    FBarHeight := Max(cTitleBarHeight, Abs(Self.Font.Height) + 20);

    Panel := TTitleBarPanel.Create(Self);
    Panel.Parent := Self;
    Panel.Left := 0;
    Panel.Top := 0;
    Panel.Align := alTop;
    Panel.Height := FBarHeight;
    Panel.OnPaint := TitleBarPanelPaint;
    FTitleBarPanel := Panel;

    FContentHost := TPanel.Create(Self);
    FContentHost.Parent := Self;
    FContentHost.Align := alClient;
    FContentHost.BevelOuter := bvNone;
    FContentHost.BorderStyle := bsNone;
    FContentHost.ParentBackground := True;

    I := 0;
    while I < ControlCount do
      if (Controls[I] = Panel) or (Controls[I] = FContentHost) then
        Inc(I)
      else
        Controls[I].Parent := FContentHost;

    CustomTitleBar.Enabled := True;
    if CustomTitleBar.Enabled then
    begin
      CustomTitleBar.Control := Panel;
      CustomTitleBar.ShowCaption := False;
      CustomTitleBar.ShowIcon := False;
      CustomTitleBar.SystemColors := False;
      CustomTitleBar.StyleColors := True;
      CustomTitleBar.SystemButtons := False;
      CustomTitleBar.SystemHeight := False;
      CustomTitleBar.Height := FBarHeight;
    end;
  end;

  if not (csDesigning in ComponentState) then
  begin
    // Tlumaczenie i szerokosc pary OK/Anuluj zaraz po OnCreate, PRZED ukladem
    // w funkcjach Show... (2026-10-23): wczesniej okno tlumaczylo sie dopiero
    // przy aktywacji (uI18n.ActiveFormChanged), wiec uklad mierzyl angielskie
    // napisy z .dfm, a przetlumaczony przycisk (AF „Kanselleer”) rosl potem
    // w prawo i zjadal margines. Para przez FitOkCancelPair, nie wirtualne
    // RefitButtons - nadpisane wersje licza uklad z danych z Show...
    TranslateForm(Self);
    FitOkCancelPair;
    ReflowTrackBarRows;
    DisableTrackBarTicks;
  end;
end;

{ tsAuto sam liczy gestosc kresek z Min/Max i szerokosci kontrolki, wiec ta sama
  kontrolka w dwoch oknach o roznych zakresach dostaje rozna liczbe kresek.
  Numeryczny odczyt pod suwakiem jest dokladniejszy, niz podzialka. Zero
  kresek wszedzie, bez wyjatku.

  Iteracja rekurencyjna jest konieczna: 7 z 92 suwakow lezy o co najmniej
  jeden poziom glebiej niz bezposrednie dziecko formy albo ContentParent.
  TBrushSizeSlider (uCanvasTools.pas) tez jest wlasnym komponentem
  kontrolki, wiec obsluguje suwak sam w swoim konstruktorze. }
procedure TFotoForm.DisableTrackBarTicksIn(Host: TWinControl);
var
  I: Integer;
begin
  for I := 0 to Host.ControlCount - 1 do
    if Host.Controls[I] is TTrackBar then
      TTrackBar(Host.Controls[I]).TickStyle := tsNone;
  for I := 0 to Host.ControlCount - 1 do
    if Host.Controls[I] is TWinControl then
      DisableTrackBarTicksIn(TWinControl(Host.Controls[I]));
end;

procedure TFotoForm.DisableTrackBarTicks;
begin
  DisableTrackBarTicksIn(Self);
end;

procedure TFotoForm.TitleBarPanelPaint(Sender: TObject; Canvas: TCanvas; var ARect: TRect);
begin
  PaintTitleBarCaption(Canvas, ARect, Self);
end;

destructor TFotoForm.Destroy;
begin
  FreeAndNil(FBeforeZoomBmp);
  inherited;
end;

// Dymek na podgladach; dotychczasowy tekst (klikniecie wybiera zakres barw)
// zostaje w pierwszym wierszu.
procedure TFotoForm.BeforeInit;
var
  N: string;
  C: TComponent;
begin
  FBeforeReady := True;
  for N in TArray<string>.Create('pboxPreview', 'pboxZoom') do
  begin
    C := FindComponent(N);
    if not (C is TPaintBox) then Continue;
    if TPaintBox(C).Hint <> '' then
      TPaintBox(C).Hint := TPaintBox(C).Hint + sLineBreak +
        T('Hold P to see the photo without this effect')
    else
      TPaintBox(C).Hint := T('Hold P to see the photo without this effect');
    TPaintBox(C).ShowHint := True;
  end;
end;

function TFotoForm.BeforeView(Work, Orig: Vcl.Graphics.TBitmap): Vcl.Graphics.TBitmap;
begin
  if not FBeforeReady then
    BeforeInit;
  if FShowingBefore and (Orig <> nil) then
    Result := Orig
  else
    Result := Work;
end;

function TFotoForm.BeforeZoom(Work, Src: Vcl.Graphics.TBitmap;
  X0, Y0: Integer): Vcl.Graphics.TBitmap;
var
  R: TRect;
begin
  if not FBeforeReady then
    BeforeInit;
  Result := Work;
  if not FShowingBefore or (Work = nil) or (Src = nil) then Exit;
  if FBeforeZoomBmp = nil then
  begin
    FBeforeZoomBmp := Vcl.Graphics.TBitmap.Create;
    FBeforeZoomBmp.PixelFormat := pf24bit;
  end;
  FBeforeZoomBmp.SetSize(Work.Width, Work.Height);
  FBeforeZoomBmp.Canvas.Brush.Color := ThemeFace;
  FBeforeZoomBmp.Canvas.FillRect(TRect.Create(0, 0, Work.Width, Work.Height));
  R := TRect.Create(0, 0, Min(Work.Width, Src.Width - X0),
    Min(Work.Height, Src.Height - Y0));
  if (R.Right > 0) and (R.Bottom > 0) then
    FBeforeZoomBmp.Canvas.CopyRect(R, Src.Canvas,
      TRect.Create(X0, Y0, X0 + R.Right, Y0 + R.Bottom));
  Result := FBeforeZoomBmp;
end;

// Tylko ponowne narysowanie podgladow - efekt nie jest liczony.
procedure TFotoForm.BeforeChange(AShow: Boolean);
var
  N: string;
  C: TComponent;
begin
  if FShowingBefore = AShow then Exit;
  FShowingBefore := AShow;
  if FBeforeTimer = nil then
  begin
    FBeforeTimer := TTimer.Create(Self);
    FBeforeTimer.Interval := 30;
    FBeforeTimer.OnTimer := BeforeTick;
  end;
  FBeforeTimer.Enabled := AShow;
  for N in TArray<string>.Create('pboxPreview', 'pboxZoom') do
  begin
    C := FindComponent(N);
    if C is TPaintBox then
      TPaintBox(C).Invalidate;
  end;
end;

// Puszczenie klawisza z zegara, nie z WM_KEYUP: po przejsciu do innego okna
// to zdarzenie tu nie dochodzi (tak samo PrevTick w fMain).
procedure TFotoForm.BeforeTick(Sender: TObject);
begin
  if (GetAsyncKeyState(Ord('P')) >= 0) or (GetForegroundWindow <> Handle) then
    BeforeChange(False);
end;

// CM_CHILDKEY przychodzi przed obsluga klawisza w kontrolce (TWinControl.
// CNKeyDown); Result = 1 konczy obsluge, wiec P nie zmienia pozycji na liscie
// wyboru, a powtorzenia przytrzymanego klawisza nic nie robia.
procedure TFotoForm.CMChildKey(var Message: TCMChildKey);
begin
  if FBeforeReady and (Message.CharCode = Ord('P')) and
    (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
    not (Message.Sender is TCustomEdit) then
  begin
    BeforeChange(True);
    Message.Result := 1;
  end
  else
    inherited;
end;

procedure TFotoForm.DoShow;
var
  I: Integer;
begin
  if FTitleBarApplied and (FContentHost <> nil) then
  begin
    I := 0;
    while I < ControlCount do
      if (Controls[I] = FTitleBarPanel) or (Controls[I] = FContentHost) then
        Inc(I)
      else
        Controls[I].Parent := FContentHost;

    FBarHeight := Max(cTitleBarHeight, Abs(Self.Font.Height) + 20);
    if FTitleBarPanel <> nil then
      FTitleBarPanel.Height := FBarHeight;
    CustomTitleBar.Height := FBarHeight;
  end;
  inherited DoShow;
  RefitButtons;
  AlignWrappedChecks(Self);
  // podglady bez migotania we wszystkich oknach (AGENTS.md: Podglad - migotanie)
  if Self <> Application.MainForm then
  begin
    HookPreviewThrottle(Self, nil);
    MakeReadoutsOpaque(Self);
    MakePreviewsOpaque(Self);
  end;
  // tylko przycisk, ktory moze przyjac fokus - wylaczony OK (np. Znak wodny bez
  // tekstu i logo) dawal EInvalidOperation 'Cannot focus a disabled or invisible
  // window' (Vcl.Forms.pas SetActiveControl; kontrola ukladu 2026-11-08)
  if (FindComponent('btnOK') is TButton) and TButton(FindComponent('btnOK')).CanFocus then
    ActiveControl := TButton(FindComponent('btnOK'))
  else if (FindComponent('btnClose') is TButton) and TButton(FindComponent('btnClose')).CanFocus then
    ActiveControl := TButton(FindComponent('btnClose'));
end;

procedure TFotoForm.LayoutDialogContent;
var
  Host: TWinControl;
  I, J, BtnY, BtnCount: Integer;
  C: TControl;
  Sorted: TList;
  Buttons: array of TButton;
begin
  Host := ContentParent;
  if (Host = nil) or (Host.ControlCount = 0) then Exit;

  Sorted := TList.Create;
  try
    for I := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[I];
      if C.Visible then
        Sorted.Add(C);
    end;

    for I := 0 to Sorted.Count - 2 do
      for J := I + 1 to Sorted.Count - 1 do
        if TControl(Sorted[J]).Top < TControl(Sorted[I]).Top then
          Sorted.Exchange(I, J);

    for I := 0 to Sorted.Count - 1 do
    begin
      C := TControl(Sorted[I]);
      if (C is TImage) or (C is TPaintBox) then
      begin
        CenterHorizontally(C);
        Break;
      end;
    end;

    for I := 0 to Sorted.Count - 2 do
    begin
      C := TControl(Sorted[I]);
      var NextC := TControl(Sorted[I + 1]);
      if (NextC.Top > C.Top) and (NextC.Top < C.Top + C.Height + RowGap) then
        NextC.Top := C.Top + C.Height + RowGap;
    end;

    BtnY := -1;
    for I := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[I];
      if (C is TButton) and C.Visible then
      begin
        if BtnY < 0 then
          BtnY := C.Top
        else if C.Top > BtnY then
          BtnY := C.Top;
      end;
    end;

    if BtnY >= 0 then
    begin
      BtnCount := 0;
      for I := 0 to Host.ControlCount - 1 do
      begin
        C := Host.Controls[I];
        if (C is TButton) and C.Visible and (C.Top = BtnY) then
          Inc(BtnCount);
      end;
      if BtnCount > 1 then
      begin
        SetLength(Buttons, BtnCount);
        BtnCount := 0;
        for I := 0 to Host.ControlCount - 1 do
        begin
          C := Host.Controls[I];
          if (C is TButton) and C.Visible and (C.Top = BtnY) then
          begin
            Buttons[BtnCount] := TButton(C);
            Inc(BtnCount);
          end;
        end;
        if Buttons[0].Left > Host.Width div 2 then
          AlignButtonsRight(Buttons, CtrlGap * 3);
      end;
    end;

    FitHeight(CtrlGap * 3);
  finally
    Sorted.Free;
  end;
end;

function TFotoForm.ButtonPad: Integer;
begin
  Result := 2 * Self.Canvas.TextWidth('W');
end;

// Szerokosc kolumny, w ktorej kazda kontrolka stoi w osobnym wierszu:
// najdluzszy napis w biezacym jezyku i czcionce, z miejscem na ramke, strzalke
// albo kwadracik. Mierzy WSZYSTKIE kontrolki okna, takze ukryte - panel nie
// zmienia szerokosci przy zmianie narzedzia, a nowa kontrolka wlicza sie sama.
// Etykiety lamane (WordWrap) dopasowuja sie do kolumny, wiec sa pominiete.
// Kilka kontrolek w jednym wierszu dolicza okno.
function TFotoForm.WidestCaption(const ASkip: array of TControl): Integer;
var
  Host: TWinControl;
  I, J, W: Integer;
  C: TControl;
  Skip: Boolean;
begin
  Result := 0;
  Host := ContentParent;
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    Skip := False;
    for J := Low(ASkip) to High(ASkip) do
      if ASkip[J] = C then
        Skip := True;
    if Skip then Continue;

    Self.Canvas.Font.Assign(TCaptionAccess(C).Font);
    W := 0;
    if C is TComboBox then
    begin
      for J := 0 to TComboBox(C).Items.Count - 1 do
        W := Max(W, Self.Canvas.TextWidth(TComboBox(C).Items[J]));
      W := W + 32;
    end
    else if C is TCheckBox then
      W := SectionGap * 2 + Self.Canvas.TextWidth(TCaptionAccess(C).Caption) + CtrlGap
    else if C is TRadioButton then
      W := Self.Canvas.TextWidth(TCaptionAccess(C).Caption) + 30
    else if (C is TButton) or (C is TSpeedButton) then
      W := Self.Canvas.TextWidth(TCaptionAccess(C).Caption) + ButtonPad
    else if (C is TLabel) and not TLabel(C).WordWrap then
      W := Self.Canvas.TextWidth(TCaptionAccess(C).Caption);
    Result := Max(Result, W);
  end;
end;

procedure TFotoForm.FitButton(B: TButton; AMinWidth: Integer = 85);
var
  Need: Integer;
begin
  if B = nil then Exit;
  Need := Self.Canvas.TextWidth(B.Caption) + ButtonPad;
  B.Width := Max(AMinWidth, Need);
end;

procedure TFotoForm.FitButtonGroup(const Buttons: array of TButton; AMinWidth: Integer = 85);
var
  I, W, Need: Integer;
begin
  W := AMinWidth;
  for I := Low(Buttons) to High(Buttons) do
    if Buttons[I] <> nil then
    begin
      Need := Self.Canvas.TextWidth(Buttons[I].Caption) + ButtonPad;
      if Need > W then
        W := Need;
    end;
  for I := Low(Buttons) to High(Buttons) do
    if Buttons[I] <> nil then
      Buttons[I].Width := W;
end;

{ Globalne przeliczenie szerokosci pary OK/Anuluj. Wywolywane z DoShow,
  CMParentFontChanged oraz po SetLanguage/ActiveFormChanged - czyli dla
  wszystkich trzech wyzwalaczy: otwarcie okna, zmiana czcionki, zmiana
  jezyka. Po 67 okienach para nosi nazwy btnOK/btnCancel.
  Przycisk moze tylko urosnac: nigdy nie mniejszy sie i nie jest
  wyrównywany do najszerszego, zeby nie zepsuc szerokosci dobranej
  swiadomie. Pozycja przesuwana wylacznie przy wyjsciu za prawa
  krawedz rodzica. }
procedure TFotoForm.RefitButtons;
begin
  FitOkCancelPair;
end;

procedure TFotoForm.FitOkCancelPair;
var
  BtnOK, BtnCancel, LeftB, RightB: TButton;
  HostCtl: TWinControl;
  R, Over, WOK, WCancel, Need: Integer;
  RightPair: Boolean;

  procedure FitIfNeeded(B: TButton);
  var
    Need: Integer;
  begin
    Need := Self.Canvas.TextWidth(B.Caption) + ButtonPad;
    if B.Width < Need then
      B.Width := Need;
  end;

begin
  if not (FindComponent('btnCancel') is TButton) then
  begin
    FitSingleButton;
    Exit;
  end;
  if not (FindComponent('btnOK') is TButton) then Exit;
  BtnOK := TButton(FindComponent('btnOK'));
  BtnCancel := TButton(FindComponent('btnCancel'));

  WOK := BtnOK.Width;
  WCancel := BtnCancel.Width;
  FitIfNeeded(BtnCancel);
  FitIfNeeded(BtnOK);

  { VCL sam przelicza pozycje przyciskow z Align - nie mylisz go. }
  if (BtnOK.Align <> alNone) or (BtnCancel.Align <> alNone) then Exit;
  if BtnCancel.Parent <> BtnOK.Parent then Exit;
  if not (BtnCancel.Parent is TWinControl) then Exit;
  HostCtl := TWinControl(BtnCancel.Parent);

  { Para przy prawej krawedzi rosnie W LEWO: prawa krawedz i margines z
    ukladu zostaja (2026-10-23 - wczesniej przetlumaczony przycisk, AF
    „Kanselleer”, rosl w prawo i dochodzil do krawedzi okna). Prawy przycisk
    przesuwa sie o swoj przyrost, lewy o oba. }
  R := Max(BtnOK.Left + WOK, BtnCancel.Left + WCancel);
  RightPair := R >= HostCtl.ClientWidth div 2;
  if RightPair then
    if BtnOK.Left < BtnCancel.Left then
    begin
      BtnCancel.Left := BtnCancel.Left - (BtnCancel.Width - WCancel);
      BtnOK.Left := BtnOK.Left - (BtnCancel.Width - WCancel) - (BtnOK.Width - WOK);
    end
    else
    begin
      BtnOK.Left := BtnOK.Left - (BtnOK.Width - WOK);
      BtnCancel.Left := BtnCancel.Left - (BtnOK.Width - WOK) - (BtnCancel.Width - WCancel);
    end;

  { Przyciski w jednym rzedzie nie nachodza na siebie: odstep co najmniej
    CtrlGap * 2 (jak AlignButtonsRight). Para przy prawej krawedzi - lewy
    przycisk w lewo; wycentrowana / po lewej - prawy przycisk w prawo. }
  if BtnOK.Top = BtnCancel.Top then
  begin
    if BtnOK.Left < BtnCancel.Left then
    begin
      LeftB := BtnOK;
      RightB := BtnCancel;
    end
    else
    begin
      LeftB := BtnCancel;
      RightB := BtnOK;
    end;
    Need := LeftB.Left + LeftB.Width + CtrlGap * 2 - RightB.Left;
    if Need > 0 then
      if RightPair then
        LeftB.Left := LeftB.Left - Need
      else
        RightB.Left := RightB.Left + Need;
  end;

  R := Max(BtnOK.Left + BtnOK.Width, BtnCancel.Left + BtnCancel.Width);
  Over := R - HostCtl.ClientWidth;
  if Over <= 0 then Exit;

  { Uklad wycentrowany albo lewoszedny - zostaje nietkniety. }
  if R < HostCtl.ClientWidth div 2 then Exit;

  BtnCancel.Left := BtnCancel.Left - Over;
  BtnOK.Left := BtnOK.Left - Over;
end;

{ Okna z jednym przyciskiem zamykajacym (btnOK albo btnClose, bez btnCancel -
  Skroty klawiszowe, Informacje o pliku; 2026-12-06). Te same zasady co dla
  pary: przycisk tylko rosnie, przy prawej krawedzi rosnie w lewo (prawa
  krawedz zostaje), wycentrowany / po lewej rosnie w prawo. Tylko gdy to
  jedyny TButton w swoim kontenerze - okna z btnStart + btnClose (Wsadowe,
  Timelapse) licza uklad pary same i zostaja nietkniete. }
procedure TFotoForm.FitSingleButton;
var
  B: TButton;
  HostCtl: TWinControl;
  I, W0, Need: Integer;
begin
  if FindComponent('btnOK') is TButton then
    B := TButton(FindComponent('btnOK'))
  else if FindComponent('btnClose') is TButton then
    B := TButton(FindComponent('btnClose'))
  else
    Exit;
  if B.Align <> alNone then Exit;
  if not (B.Parent is TWinControl) then Exit;
  HostCtl := TWinControl(B.Parent);
  for I := 0 to HostCtl.ControlCount - 1 do
    if (HostCtl.Controls[I] <> B) and (HostCtl.Controls[I] is TButton) then
      Exit;

  W0 := B.Width;
  Need := Self.Canvas.TextWidth(B.Caption) + ButtonPad;
  if W0 >= Need then Exit;
  B.Width := Need;
  if B.Left + W0 >= HostCtl.ClientWidth div 2 then
    B.Left := B.Left - (Need - W0);
end;

procedure TFotoForm.CMParentFontChanged(var Message: TCMParentFontChanged);
begin
  inherited;
  RefitButtons;
end;

procedure TFotoForm.ReflowTrackBarRows;
begin
  ReflowTrackBarRows(ContentParent);
end;

procedure TFotoForm.ReflowTrackBarRows(Host: TWinControl);
var
  Gap, N, I, J, K: Integer;
  C: TControl;
  TBArr: array of TTrackBar;
  LblArr: array of TLabel;
  RdArr: array of TLabel;
  OrigTopArr: array of Integer;
  SwapTB: TTrackBar;
  Lbl: TLabel;
  Rd: TLabel;
  CumShift, RowBottom, NextOrigTop, LastLabelOrigTop: Integer;
  BtnY, BtnCount: Integer;
  Buttons: array of TButton;
begin
  if (Host = nil) or (Host.ControlCount = 0) then Exit;
  RowBottom := 0;

  Gap := RowGap;

  N := 0;
  for I := 0 to Host.ControlCount - 1 do
    if Host.Controls[I] is TTrackBar then
      Inc(N);
  if N = 0 then Exit;

  SetLength(TBArr, N);
  SetLength(LblArr, N);
  SetLength(RdArr, N);
  SetLength(OrigTopArr, N);

  J := 0;
  for I := 0 to Host.ControlCount - 1 do
    if Host.Controls[I] is TTrackBar then
    begin
      TBArr[J] := TTrackBar(Host.Controls[I]);
      Inc(J);
    end;

  for I := 0 to N - 2 do
    for J := I + 1 to N - 1 do
      if TBArr[J].Top < TBArr[I].Top then
      begin
        SwapTB := TBArr[I]; TBArr[I] := TBArr[J]; TBArr[J] := SwapTB;
      end;

  for I := 0 to N - 1 do
  begin
    LblArr[I] := nil;
    for J := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[J];
      if not (C is TLabel) then Continue;
      if not TLabel(C).AutoSize then Continue;
      if C.Top > TBArr[I].Top + TBArr[I].Height then Continue;
      if (LblArr[I] = nil) or (C.Top > LblArr[I].Top) then
        LblArr[I] := TLabel(C);
    end;

    if LblArr[I] <> nil then
      OrigTopArr[I] := LblArr[I].Top
    else
      OrigTopArr[I] := TBArr[I].Top;

    RdArr[I] := nil;
    for J := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[J];
      if not (C is TLabel) then Continue;
      if TLabel(C).AutoSize then Continue;
      if C.Top < OrigTopArr[I] then Continue;
      K := 0;
      while K < I do
      begin
        if RdArr[K] = TLabel(C) then Break;
        Inc(K);
      end;
      if K < I then Continue;
      if (RdArr[I] = nil) or (C.Top < RdArr[I].Top) then
        RdArr[I] := TLabel(C);
    end;
  end;

  CumShift := 0;
  LastLabelOrigTop := OrigTopArr[N - 1];

  for I := 0 to N - 1 do
  begin
    Lbl := LblArr[I];
    Rd := RdArr[I];

    if Lbl <> nil then
    begin
      Lbl.Top := OrigTopArr[I] + CumShift;
      TBArr[I].Top := Lbl.Top + Lbl.Height + Gap + (Gap div 2);
    end
    else
      TBArr[I].Top := TBArr[I].Top + CumShift;

    if Rd <> nil then
    begin
      Rd.Top := TBArr[I].Top + TBArr[I].Height + Gap;
      Rd.Left := TBArr[I].Left + (TBArr[I].Width - Rd.Width) div 2;
    end;

    if Rd <> nil then
      RowBottom := Rd.Top + Rd.Height
    else
      RowBottom := TBArr[I].Top + TBArr[I].Height;

    if I < N - 1 then
    begin
      NextOrigTop := OrigTopArr[I + 1];
      CumShift := Max(0, RowBottom + Gap - NextOrigTop);
    end;
  end;

  NextOrigTop := MaxInt;
  for J := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[J];
    K := 0;
    while K < N do
    begin
      if (C = LblArr[K]) or (C = TBArr[K]) or (C = RdArr[K]) then Break;
      Inc(K);
    end;
    if K < N then Continue;
    if C.Top > LastLabelOrigTop then
      if C.Top < NextOrigTop then
        NextOrigTop := C.Top;
  end;
  if NextOrigTop < MaxInt then
    CumShift := Max(0, RowBottom + Gap - NextOrigTop);

  if CumShift > 0 then
    for J := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[J];
      K := 0;
      while K < N do
      begin
        if (C = LblArr[K]) or (C = TBArr[K]) or (C = RdArr[K]) then Break;
        Inc(K);
      end;
      if K < N then Continue;
      if C.Top > LastLabelOrigTop then
        C.Top := C.Top + CumShift;
    end;

  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if (C is TPaintBox) or (C is TImage) then
    begin
      CenterHorizontally(C);
      Break;
    end;
  end;

  BtnY := -1;
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if (C is TButton) and C.Visible then
    begin
      if BtnY < 0 then
        BtnY := C.Top
      else if C.Top > BtnY then
        BtnY := C.Top;
    end;
  end;

  if BtnY >= 0 then
  begin
    BtnCount := 0;
    for I := 0 to Host.ControlCount - 1 do
    begin
      C := Host.Controls[I];
      if (C is TButton) and C.Visible and (Abs(C.Top - BtnY) <= 2) then
        Inc(BtnCount);
    end;
    if BtnCount > 1 then
    begin
      SetLength(Buttons, BtnCount);
      BtnCount := 0;
      for I := 0 to Host.ControlCount - 1 do
      begin
        C := Host.Controls[I];
        if (C is TButton) and C.Visible and (Abs(C.Top - BtnY) <= 2) then
        begin
          Buttons[BtnCount] := TButton(C);
          Inc(BtnCount);
        end;
      end;
      if Buttons[0].Left > Host.Width div 2 then
        AlignButtonsRight(Buttons, CtrlGap * 3);
    end;
  end;

  FitHeight(CtrlGap * 3);
end;

procedure PaintTitleBarCaption(Canvas: TCanvas; const ARect: TRect; AForm: TCustomForm);
const
  cDrawFlags = DT_LEFT or DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
var
  LTextRect: TRect;
begin
  if (AForm = nil) or (AForm.Caption = '') or (Canvas = nil) then
    Exit;

  Canvas.Font := AForm.Font;

  if AForm.Active then
    Canvas.Font.Color := StyleServices(AForm).GetSystemColor(clCaptionText)
  else
    Canvas.Font.Color := StyleServices(AForm).GetSystemColor(clInActiveCaptionText);

  Canvas.Brush.Style := bsClear;

  LTextRect := ARect;
  Inc(LTextRect.Left, cTextOffset);
  Dec(LTextRect.Right, cTextOffset);

  DrawText(Canvas.Handle, PChar(AForm.Caption), Length(AForm.Caption), LTextRect, cDrawFlags);
end;

end.
