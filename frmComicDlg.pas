unit frmComicDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uQuantize, uI18n, uTitleBar, uMacros;

type
  // Ustawienia okna, z ktorymi liczony jest wynik (porownanie: czy gotowy
  // wynik w tle pasuje do biezacych ustawien).
  TComicParams = record
    Style, Colors, Edge, Thick, Accent: Integer;
  end;

  // Warstwy stylu Ben-Day - kolor (DoComicGazetaLayers): zmiana farby bez
  // liczenia efektu od nowa. Puste dla pozostalych stylow.
  TComicLayers = record
    Cls, Msk: TArray<Byte>;
  end;

  // Watek roboczy: DoComic na wlasnej kopii pelnego obrazu (podglad 100%
  // i nawigator), zeby okno nie stalo w miejscu na czas liczenia. Kod stylow
  // nie uzywa Canvas ani zmiennych globalnych (gComicAccent - threadvar).
  TComicWorker = class(TThread)
  public
    Bmp: TBitmap;             // kopia robocza (pf24bit); po zakonczeniu wynik
    Params: TComicParams;
    Layers: TComicLayers;
    constructor Create(ASource: TBitmap; const AParams: TComicParams);
    destructor Destroy; override;
    procedure Execute; override;
  end;

  TComicDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblColors: TLabel;
    tbColors: TTrackBar;
    lblCValue: TLabel;
    rgStyle: TRadioGroup;
    rgAccent: TRadioGroup;
    lblEdge: TLabel;
    tbEdge: TTrackBar;
    lblEValue: TLabel;
    lblThick: TLabel;
    tbThick: TTrackBar;
    lblTValue: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure tbColorsChange(Sender: TObject);
    procedure rgStyleClick(Sender: TObject);
    procedure rgAccentClick(Sender: TObject);
    procedure tbEdgeChange(Sender: TObject);
    procedure tbThickChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FZoomBmp: TBitmap;      // fragment 1:1 wyswietlany w pboxZoom
    FFullBmp: TBitmap;      // wynik efektu na pelnym obrazie (zrodlo podgladu 100%);
                            // wskazuje obraz z FCache, nie zwalniac osobno
    // ostatni pelny wynik kazdego stylu - powrot do stylu bez liczenia od nowa
    FCache: array[0..4] of record   // tyle, ile stylow w cComicStyles
      Bmp: TBitmap;
      Params: TComicParams;
      Layers: TComicLayers;   // tylko Ben-Day - kolor
    end;
    FFullValid: Boolean;
    FZoomTimer: TTimer;     // opoznione przeliczenie FFullBmp po zmianie parametrow
    FFullParams: TComicParams;   // ustawienia, z ktorymi policzono FFullBmp
    FWorker: TComicWorker;  // nil = brak liczenia w tle
    FPending: Boolean;      // ustawienia zmienily sie w trakcie liczenia
    FWorkTimer: TTimer;     // sprawdza koniec liczenia w tle (co 50 ms)
    FStatus: TLabel;        // „Przetwarzanie…” - podglady pokazuja jeszcze stary wynik
    FNavW, FNavH: Integer;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    procedure UpdateStatus;
    function CurrentParams: TComicParams;
    procedure StartFullWork;
    procedure TakeWorkerResult;
    procedure ShowFullResult;
    function TryCached: Boolean;
    procedure WorkTimerTick(Sender: TObject);
    procedure ApplyPreview;
    procedure ApplyFull;
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
    procedure RebuildZoom(X, Y: Integer);
    procedure RenderFragment;
    procedure ZoomTimerTick(Sender: TObject);
  public
    procedure RefitButtons; override;
  end;

function ShowComicDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Accent: farba akcentu stylu Ben-Day - kolor (0 czerwona, 1 zielona, 2 niebieska,
// 3 zolta); inne style ja pomijaja.
procedure DoComic(Bitmap: TBitmap; Style, Colors, EdgePct: Integer; ThickPct: Integer = -1;
  Accent: Integer = 0);
// Nazwa stylu do wyswietlenia (tlumaczona albo robocza); '' poza zakresem.
function ComicStyleName(Style: Integer): string;
// Nazwa stylu ostatnio zatwierdzonego w oknie (pasek stanu, historia Cofnij).
function ComicLastStyleName: string;
// Krok makra COMIC w Zarzadzaniu makrami: nazwa na liscie krokow
// („Komiks: Ben-Day – kolor”) i wiersze panelu szczegolow
// („Czulosc krawedzi: 50”, ...).
function ComicMacroName(const Params: string): string;
function ComicMacroDetails(const Params: string): TArray<string>;

implementation

uses
  uComicCzarnoBialy, uComicGazeta, uComicKomiks1, uComicKomiks2, uComicSiatka,
  uEffectScale;

type
  TComicStyleProc = procedure(Bitmap: TBitmap; Colors, EdgePct, ThickPct: Integer);
  TComicStyle = record
    Name: string;          // klucz EN dla T() albo nazwa robocza
    Translate: Boolean;    // False: nazwa robocza, bez tlumaczenia (do zatwierdzenia stylu)
    Proc: TComicStyleProc; // procedura z unitu stylu (uComic*.pas)
    UsesColors: Boolean;   // dziala suwak Kolory
    UsesThick: Boolean;    // dziala suwak Grubosc
    UsesAccent: Boolean;   // dziala wybor Kolor tuszu (farba akcentu)
  end;

var
  gComicLastStyle: Integer = 0;

// threadvar (2026-10-23): pelny podglad liczy DoComic w watku roboczym
// (TComicWorker) rownolegle z miniatura w watku glownym - kazdy watek ma
// wlasna farbe akcentu. Domyslnie 0, jak dotad.
threadvar
  gComicAccent: Integer;   // farba akcentu dla ComicGazetaProc (ustawia DoComic)
  gComicLayers: Pointer;   // ^TComicLayers watku roboczego; nil = bez warstw

// Posrednik stylu Gazeta: wspolna sygnatura tabeli nie ma pola farby, wiec
// farba idzie przez gComicAccent (sygnatury pozostalych stylow bez zmian).
// Pole Colors Gazeta pomija.
procedure ComicGazetaProc(Bitmap: TBitmap; Colors, EdgePct, ThickPct: Integer);
var
  L: ^TComicLayers;
begin
  L := gComicLayers;
  if L <> nil then
    DoComicGazetaLayers(Bitmap, gComicAccent, EdgePct, ThickPct, L^.Cls, L^.Msk)
  else
    DoComicGazeta(Bitmap, gComicAccent, EdgePct, ThickPct);
end;

const
  // JEDYNE zrodlo listy stylow: pozycje w ramce Styl, wybor procedury, aktywne
  // suwaki, nazwa na pasku stanu i w historii Cofnij. Indeks = numer stylu
  // zapisywany w makrze COMIC - nowe style dopisywac TYLKO na koncu (zmiana
  // kolejnosci albo usuniecie ze srodka zmienia znaczenie zapisanych makr).
  // Zestaw zamkniety 2026-10-20 (przed wydaniem 1.3.0, makra COMIC z wersji
  // roboczych nie sa chronione): usuniete Kreskowka i Stary druk (wchlonela go
  // Pop-art - dwie farby z wyborem farby). 2026-10-24: Pop-art - czern / dwie
  // farby przemianowane na Ben-Day - czern / kolor (czern + jeden kolor, nie
  // dwie farby do wyboru; "pop-art" to nazwa potoczna).
  cComicStyles: array[0..4] of TComicStyle = (
    (Name: 'Ben-Day – black';    Translate: True;  Proc: DoComicCzarnoBialy; UsesColors: False; UsesThick: True; UsesAccent: False),
    (Name: 'Ben-Day – colour';   Translate: True;  Proc: ComicGazetaProc;    UsesColors: False; UsesThick: True; UsesAccent: True),
    (Name: 'PRL – soft';         Translate: True;  Proc: DoComic1;           UsesColors: True;  UsesThick: True; UsesAccent: False),
    (Name: 'PRL – halftone';     Translate: True;  Proc: DoComic2;           UsesColors: True;  UsesThick: True; UsesAccent: False),
    (Name: 'Comic – dots';       Translate: True;  Proc: DoComicKropki;      UsesColors: True;  UsesThick: True; UsesAccent: False));

  // pozycje ramki Kolor tuszu (klucze EN dla T(); kolejnosc = cGazetaInks w uComicGazeta)
  cComicAccentNames: array[0..3] of string = ('Red', 'Green', 'Blue', 'Yellow');

{$R *.dfm}

function ComicStyleName(Style: Integer): string;
begin
  if (Style < Low(cComicStyles)) or (Style > High(cComicStyles)) then Exit('');
  if cComicStyles[Style].Translate then
    Result := T(cComicStyles[Style].Name)
  else
    Result := cComicStyles[Style].Name;
end;

function ComicLastStyleName: string;
begin
  Result := ComicStyleName(gComicLastStyle);
end;

// Parametry jak w fMain.RunMacroStep: styl|kolory|czulosc[|grubosc|farba];
// starsze makra bez grubosci (= czulosc) i bez farby (czerwona).
function ComicMacroParams(const Params: string): TArray<string>;
begin
  Result := Params.Split(['|']);
  if Length(Result) < 5 then SetLength(Result, 5);
  if Result[3] = '' then Result[3] := Result[2];
end;

function ComicMacroName(const Params: string): string;
var
  St: Integer;
begin
  St := StrToIntDef(ComicMacroParams(Params)[0], -1);
  if (St < Low(cComicStyles)) or (St > High(cComicStyles)) then
    Exit(T('Comic'));
  Result := T('Comic') + LabelColon + ComicStyleName(St);
end;

// Etykiety z istniejacych kluczy okna Komiksu (Colors, Edge sensitivity:,
// Thickness, Ink color), farba z cComicAccentNames; parametry nieuzywane
// przez styl pomijane (jak wyszarzone kontrolki w oknie).
function ComicMacroDetails(const Params: string): TArray<string>;
var
  P: TArray<string>;
  St, Ac: Integer;

  function Lbl(const Key: string): string;
  begin
    Result := StripLabelColon(T(Key)) + LabelColon;
  end;

begin
  Result := nil;
  P := ComicMacroParams(Params);
  St := StrToIntDef(P[0], -1);
  if (St < Low(cComicStyles)) or (St > High(cComicStyles)) then Exit;
  if cComicStyles[St].UsesColors then
    Result := Result + [Lbl('Colours') + P[1]];
  Result := Result + [Lbl('Edge sensitivity:') + P[2]];
  if cComicStyles[St].UsesThick then
    Result := Result + [Lbl('Thickness') + P[3]];
  if cComicStyles[St].UsesAccent then
  begin
    Ac := EnsureRange(StrToIntDef(P[4], 0), Low(cComicAccentNames), High(cComicAccentNames));
    Result := Result + [Lbl('Ink colour') + T(cComicAccentNames[Ac])];
  end;
end;

// Okno Komiksu laczy niezalezne efekty - kazdy styl jest osobnym unitem
// (uComic*.pas) z wlasnym kodem; tu tylko normalizacja parametrow i wybor
// procedury z tabeli cComicStyles. ThickPct < 0: grubosc z EdgePct (makra
// COMIC z trzema polami).
procedure DoComic(Bitmap: TBitmap; Style, Colors, EdgePct: Integer; ThickPct: Integer = -1;
  Accent: Integer = 0);
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Style := EnsureRange(Style, Low(cComicStyles), High(cComicStyles));
  Colors := EnsureRange(Colors, 2, 16);
  EdgePct := EnsureRange(EdgePct, 1, 100);
  if ThickPct < 0 then ThickPct := EdgePct;
  ThickPct := EnsureRange(ThickPct, 1, 100);
  gComicAccent := EnsureRange(Accent, Low(cComicAccentNames), High(cComicAccentNames));
  cComicStyles[Style].Proc(Bitmap, Colors, EdgePct, ThickPct);
end;

{ TComicWorker }

constructor TComicWorker.Create(ASource: TBitmap; const AParams: TComicParams);
begin
  inherited Create(True);   // wstrzymany; Start po przypisaniu do FWorker
  Params := AParams;
  // Kopia tworzona w watku glownym. Assign wspoldzieli obraz ze zrodlem -
  // dostep do ScanLine wymusza wlasna kopie pikseli, zanim ruszy watek.
  Bmp := TBitmap.Create;
  Bmp.Assign(ASource);
  Bmp.PixelFormat := pf24bit;
  // sam odczyt ScanLine wymusza kopie; wynik niepotrzebny (ScanLine nie jest nil)
  if (Bmp.Height > 0) and (Bmp.ScanLine[0] = nil) then
    Exit;
end;

destructor TComicWorker.Destroy;
begin
  Bmp.Free;
  inherited;
end;

// Watek nie wywoluje metod VCL (Canvas, Invalidate) - tylko DoComic na Bmp.
procedure TComicWorker.Execute;
begin
  // Ben-Day - kolor oddaje tez warstwy (ComicGazetaProc); inne style je pomijaja.
  gComicLayers := @Layers;
  try
    DoComic(Bmp, Params.Style, Params.Colors, Params.Edge, Params.Thick, Params.Accent);
  finally
    gComicLayers := nil;
  end;
end;

function ShowComicDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TComicDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := nil;
  try
    Dlg := TComicDlg.Create(Application);
    Dlg.FSourceBmp := Bitmap;
    // klucze bez dwukropka sa wspolne z innymi miejscami; tu podpisy suwakow
    // jak lblEdge. Po Create, bo tam okno jest tlumaczone
    Dlg.lblColors.Caption := T('Colours') + LabelColon;
    Dlg.lblThick.Caption := T('Thickness') + LabelColon;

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

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);

    // Podglad 100% obok nawigatora (wzorzec frmRastrCmykDlg): ten sam rozmiar
    // co nawigator, fragment 1:1 pikseli wyniku; poczatkowo srodek obrazu.
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomBmp.Canvas.Brush.Color := ThemeFace;
    Dlg.FZoomBmp.Canvas.FillRect(Rect(0, 0, pw, ph));
    Dlg.FZoomX := (Bitmap.Width - pw) div 2;
    Dlg.FZoomY := (Bitmap.Height - ph) div 2;
    // Tylko wymiary podgladu 100%; polozenie wszystkiego liczy RefitButtons
    // (LayoutDualPreview) przy pokazaniu okna, zmianie czcionki i jezyka.
    Dlg.pboxZoom.Width := pw;
    Dlg.pboxZoom.Height := ph;
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gComicLastStyle := Dlg.rgStyle.ItemIndex;
      gMacroPending.Code := 'COMIC';
      // styl|kolory|czulosc|grubosc|farba (odczyt: fMain.RunMacroStep, krotsze
      // makra uzupelniane domyslnymi)
      gMacroPending.Params := IntToStr(Dlg.rgStyle.ItemIndex) + '|' +
        IntToStr(Dlg.tbColors.Position) + '|' + IntToStr(Dlg.tbEdge.Position) + '|' +
        IntToStr(Dlg.tbThick.Position) + '|' + IntToStr(Dlg.rgAccent.ItemIndex);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TComicDlg }

// Uklad wg reguly okien z dwoma podgladami (2026-12-19): ramki Styl
// i Kolor tuszu nad suwakami, napis „Przetwarzanie…” na koncu; przy zdjeciu
// poziomym wiersze pod podgladami (Styl | Kolor tuszu, suwaki parami),
// inaczej kolumna z lewej i podglady z prawej. Kolumna poszerza sie, gdy
// napisy przelacznikow sie nie mieszcza (dawniej GroupNeedW tutaj, teraz
// RadioGroupNeedW w uPreviewFit). Przed pokazaniem okna podglady nie maja
// wymiarow - wtedy tylko para OK/Anuluj.
procedure TComicDlg.RefitButtons;
begin
  inherited;
  if (FNavW = 0) or (FStatus = nil) then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblColors, lblEdge, lblThick],
    [tbColors, tbEdge, tbThick],
    [lblCValue, lblEValue, lblTValue],
    btnOK, btnCancel,
    [DualCell(nil, rgStyle), DualCell(nil, rgAccent), DualCell(nil, FStatus)], 2);
end;

procedure TComicDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  tbColors.Min := 2;
  tbColors.Max := 16;
  tbColors.Position := 8;
  lblCValue.Caption := IntToStr(tbColors.Position);
  for I := Low(cComicStyles) to High(cComicStyles) do
    rgStyle.Items.Add(ComicStyleName(I));
  for I := Low(cComicAccentNames) to High(cComicAccentNames) do
    rgAccent.Items.Add(T(cComicAccentNames[I]));
  rgAccent.ItemIndex := 0;
  rgStyle.ItemIndex := 0;
  tbEdge.Min := 1;
  tbEdge.Max := 100;
  tbEdge.Position := 50;
  lblEValue.Caption := IntToStr(tbEdge.Position);
  tbThick.Min := 1;
  tbThick.Max := 100;
  tbThick.Position := 50;
  lblTValue.Caption := IntToStr(tbThick.Position);
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 400;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  FWorkTimer := TTimer.Create(Self);
  FWorkTimer.Interval := 50;
  FWorkTimer.Enabled := False;
  FWorkTimer.OnTimer := WorkTimerTick;
  FStatus := TLabel.Create(Self);
  FStatus.Parent := rgAccent.Parent;
  FStatus.StyleElements := [seClient, seBorder];
  FStatus.Caption := T('Processing...');
  FStatus.Visible := False;
end;

function SameComicParams(const A, B: TComicParams): Boolean; forward;

// Napis „Przetwarzanie…” (miejsce w ukladzie - RefitButtons), gdy podglady czekaja na nowy
// pelny wynik (zmiana ustawien, liczenie w tle albo czekanie na start).
procedure TComicDlg.UpdateStatus;
begin
  if FStatus = nil then Exit;
  // liczenie w tle wyniku, ktory nie jest juz potrzebny (powrot do stylu
  // z pamieci) - bez napisu
  FStatus.Visible := (FFullBmp <> nil) and
    ((FWorker <> nil) or FPending or FZoomTimer.Enabled) and
    not (FFullValid and SameComicParams(FFullParams, CurrentParams));
end;

procedure TComicDlg.FormDestroy(Sender: TObject);
var
  I: Integer;
begin
  // DoComic nie ma punktow przerwania - zamkniecie okna w trakcie liczenia
  // czeka na koniec watku (watek pracuje na wlasnej kopii obrazu).
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  for I := Low(FCache) to High(FCache) do
    FCache[I].Bmp.Free;
  FFullBmp := nil;
end;

procedure TComicDlg.tbColorsChange(Sender: TObject);
begin
  lblCValue.Caption := IntToStr(tbColors.Position);
  ApplyPreview;
end;

procedure TComicDlg.rgStyleClick(Sender: TObject);
begin
  // Suwaki nieuzywane przez wybrany styl sa wyszarzone (tabela cComicStyles).
  if (rgStyle.ItemIndex >= Low(cComicStyles)) and
     (rgStyle.ItemIndex <= High(cComicStyles)) then
  begin
    tbColors.Enabled := cComicStyles[rgStyle.ItemIndex].UsesColors;
    tbThick.Enabled := cComicStyles[rgStyle.ItemIndex].UsesThick;
    rgAccent.Enabled := cComicStyles[rgStyle.ItemIndex].UsesAccent;
  end;
  lblColors.Enabled := tbColors.Enabled;
  lblCValue.Enabled := tbColors.Enabled;
  lblThick.Enabled := tbThick.Enabled;
  lblTValue.Enabled := tbThick.Enabled;
  ApplyPreview;
end;

procedure TComicDlg.rgAccentClick(Sender: TObject);
begin
  ApplyPreview;
end;

// Wynik z pamieci stylu: te same ustawienia - od razu; Ben-Day - kolor
// rozniacy sie sama farba - skladany z warstw (GazetaCompose, co do bajtu
// jak pelne liczenie). Liczenie w tle dla innych ustawien zostanie odrzucone.
function TComicDlg.TryCached: Boolean;
var
  S: Integer;
  P, Q: TComicParams;
begin
  Result := False;
  S := rgStyle.ItemIndex;
  if (S < Low(FCache)) or (S > High(FCache)) or (FCache[S].Bmp = nil) then Exit;
  P := CurrentParams;
  Q := FCache[S].Params;
  if not SameComicParams(P, Q) then
  begin
    if Length(FCache[S].Layers.Cls) = 0 then Exit;
    Q.Accent := P.Accent;
    if not SameComicParams(P, Q) then Exit;
    GazetaCompose(FCache[S].Bmp, P.Accent, FCache[S].Layers.Cls,
      FCache[S].Layers.Msk);
    FCache[S].Params := P;
  end;
  FFullBmp := FCache[S].Bmp;
  FFullParams := P;
  FFullValid := True;
  FPending := False;
  if FZoomTimer <> nil then
    FZoomTimer.Enabled := False;
  ShowFullResult;
  UpdateStatus;
  Result := True;
end;

procedure TComicDlg.tbEdgeChange(Sender: TObject);
begin
  lblEValue.Caption := IntToStr(tbEdge.Position);
  ApplyPreview;
end;

procedure TComicDlg.tbThickChange(Sender: TObject);
begin
  lblTValue.Caption := IntToStr(tbThick.Position);
  ApplyPreview;
end;

procedure TComicDlg.ApplyPreview;
begin
  if not Assigned(FOriginalPreview) or not Assigned(FWorkingPreview) then Exit;
  if TryCached then Exit;
  // Szybki podglad z miniatury tylko do pierwszego pelnego wyniku: ma inna
  // skale (np. raster) niz wynik, wiec pozniej przeskakiwanie miniatura <->
  // pelny wynik migotalo. Potem nawigator i podglad 100% zostaja przy
  // ostatnim pelnym wyniku, a napis „Przetwarzanie…” mowi, ze sa stare.
  if FFullBmp = nil then
  begin
    FWorkingPreview.Canvas.Draw(0, 0, FOriginalPreview);
    DoComic(FWorkingPreview, rgStyle.ItemIndex, tbColors.Position, tbEdge.Position,
      tbThick.Position, rgAccent.ItemIndex);
    pboxPreview.Invalidate;
  end;
  // Podglad 100% do przeliczenia - po ustaniu zmian (restart timera), bo
  // wymaga efektu na calym obrazie.
  FFullValid := False;
  if FZoomTimer <> nil then
  begin
    FZoomTimer.Enabled := False;
    FZoomTimer.Enabled := True;
  end;
  UpdateStatus;
end;

// Efekt Komiksu nie jest lokalny (skala robocza, plamy i siatka rastra zaleza
// od wymiarow calego obrazu), wiec - inaczej niz w frmRastrCmykDlg - wycinek
// nie moze byc liczony osobno: wierny 1:1 to fragment wyniku na pelnym obrazie.
// Liczony raz po zmianie parametrow (w tle, TComicWorker); ruch myszy tylko
// kopiuje fragment.
procedure TComicDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  StartFullWork;
  UpdateStatus;
end;

function TComicDlg.CurrentParams: TComicParams;
begin
  Result.Style := rgStyle.ItemIndex;
  Result.Colors := tbColors.Position;
  Result.Edge := tbEdge.Position;
  Result.Thick := tbThick.Position;
  Result.Accent := rgAccent.ItemIndex;
end;

// Porownywane tylko ustawienia, ktorych styl uzywa (tabela cComicStyles):
// np. kolor tuszu nie zmienia wyniku PRL, wiec nie uniewaznia jego pamieci.
function SameComicParams(const A, B: TComicParams): Boolean;
begin
  Result := (A.Style = B.Style) and (A.Edge = B.Edge);
  if not Result then Exit;
  if (A.Style < Low(cComicStyles)) or (A.Style > High(cComicStyles)) then
    Exit((A.Colors = B.Colors) and (A.Thick = B.Thick) and (A.Accent = B.Accent));
  if cComicStyles[A.Style].UsesColors and (A.Colors <> B.Colors) then Exit(False);
  if cComicStyles[A.Style].UsesThick and (A.Thick <> B.Thick) then Exit(False);
  if cComicStyles[A.Style].UsesAccent and (A.Accent <> B.Accent) then Exit(False);
end;

// Start liczenia pelnego obrazu w tle. Gdy watek juz liczy - zapamietaj, ze
// po nim trzeba policzyc jeszcze raz (biezace ustawienia).
procedure TComicDlg.StartFullWork;
begin
  if FSourceBmp = nil then Exit;
  // wynik dla biezacych ustawien juz jest (pokazany albo w pamieci stylu)
  if (FFullValid and SameComicParams(FFullParams, CurrentParams)) or TryCached then
  begin
    FPending := False;
    Exit;
  end;
  if FWorker <> nil then
  begin
    FPending := True;
    Exit;
  end;
  FPending := False;
  FWorker := TComicWorker.Create(FSourceBmp, CurrentParams);
  FWorker.Start;
  FWorkTimer.Enabled := True;
end;

// Odbior wyniku w watku glownym. Wynik dla nieaktualnych ustawien odrzucany.
procedure TComicDlg.TakeWorkerResult;
var
  W: TComicWorker;
  S: Integer;
begin
  W := FWorker;
  FWorker := nil;
  if W = nil then Exit;
  try
    W.WaitFor;
    S := EnsureRange(W.Params.Style, Low(FCache), High(FCache));
    // wynik dla innych ustawien (szybkie przelaczanie) tez do pamieci stylu -
    // chyba ze jej obraz jest wlasnie pokazany
    if not SameComicParams(W.Params, CurrentParams) then
    begin
      if FCache[S].Bmp <> FFullBmp then
      begin
        FCache[S].Bmp.Free;
        FCache[S].Bmp := W.Bmp;
        W.Bmp := nil;
        FCache[S].Params := W.Params;
        FCache[S].Layers := W.Layers;
      end;
      Exit;
    end;
    FCache[S].Bmp.Free;
    FCache[S].Bmp := W.Bmp;
    W.Bmp := nil;
    FCache[S].Params := W.Params;
    FCache[S].Layers := W.Layers;
    FFullBmp := FCache[S].Bmp;
    FFullParams := W.Params;
    FFullValid := True;
  finally
    W.Free;
  end;
  ShowFullResult;
end;

procedure TComicDlg.ShowFullResult;
begin
  // Nawigator = pomniejszony wynik pelnego obrazu (HALFTONE usrednia kropki).
  // Efekt liczony na miniaturze ma inna skale - np. raster CMYK Komiksu 2
  // dostaje tam siatke 2 px i falszywe kolory - wiec zostaje tylko szybkim
  // podgladem na czas przeliczania.
  SetStretchBltMode(FWorkingPreview.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FWorkingPreview.Canvas.Handle, 0, 0, nil);
  StretchBlt(FWorkingPreview.Canvas.Handle, 0, 0, FWorkingPreview.Width,
    FWorkingPreview.Height, FFullBmp.Canvas.Handle, 0, 0, FFullBmp.Width,
    FFullBmp.Height, SRCCOPY);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TComicDlg.WorkTimerTick(Sender: TObject);
begin
  if (FWorker <> nil) and FWorker.Finished then
  begin
    TakeWorkerResult;
    if FPending then StartFullWork;
  end;
  if FWorker = nil then
    FWorkTimer.Enabled := False;
  UpdateStatus;
end;

procedure TComicDlg.RenderFragment;
begin
  // Fragment z ostatniego pelnego wyniku, takze w trakcie liczenia nowego
  // (FFullValid = False) - ruch myszy dalej przesuwa fragment.
  if (FZoomBmp = nil) or (FFullBmp = nil) then Exit;
  FZoomBmp.Canvas.CopyRect(Rect(0, 0, FZoomW, FZoomH), FFullBmp.Canvas,
    Rect(FZoomX, FZoomY, FZoomX + FZoomW, FZoomY + FZoomH));
end;

// Pozycja ramki podgladu 100% w pikselach nawigatora.
function TComicDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FNavW / FSourceBmp.Width;
  Sy := FNavH / FSourceBmp.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FNavW, Round((FZoomX + FZoomW) * Sx));
  Result.Bottom := Min(FNavH, Round((FZoomY + FZoomH) * Sy));
end;

// Odswieza tylko obszar objety aRect (wspolrzedne nawigatora).
procedure TComicDlg.InvalidateNavRect(aRect: TRect);
var
  P: TWinControl;
begin
  P := pboxPreview.Parent;
  if (P = nil) or (P.Handle = 0) then Exit;
  InflateRect(aRect, 1, 1);
  if aRect.Left < 0 then aRect.Left := 0;
  if aRect.Top < 0 then aRect.Top := 0;
  if aRect.Right > FNavW then aRect.Right := FNavW;
  if aRect.Bottom > FNavH then aRect.Bottom := FNavH;
  OffsetRect(aRect, pboxPreview.Left, pboxPreview.Top);
  InvalidateRect(P.Handle, @aRect, False);
end;

procedure TComicDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
  R, C, UR: TRect;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  MaxX := Max(0, FSourceBmp.Width - FZoomW);
  MaxY := Max(0, FSourceBmp.Height - FZoomH);
  X := EnsureRange(X, 0, MaxX);
  Y := EnsureRange(Y, 0, MaxY);
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  R := CursorRect;   // stara pozycja ramki
  FZoomX := X;
  FZoomY := Y;
  RenderFragment;
  C := CursorRect;
  UR := Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom));
  InvalidateNavRect(UR);
  pboxZoom.Invalidate;
end;

procedure TComicDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if (FSourceBmp = nil) or (FNavW = 0) or (FNavH = 0) then Exit;
  // Srodek kursora = srodek podgladu 100%.
  RebuildZoom(Round(X * FSourceBmp.Width / FNavW) - FZoomW div 2,
    Round(Y * FSourceBmp.Height / FNavH) - FZoomH div 2);
end;

procedure TComicDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
    if Assigned(FZoomBmp) then
      DrawZoomBitmap(pboxZoom.Canvas,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY),
        FZoomW, FZoomH, chkZoom2.Checked);
  end;
end;

// OK: gdy w tle liczy sie albo jest juz policzony wynik dla biezacych
// ustawien - przejmij go zamiast liczyc drugi raz.
procedure TComicDlg.ApplyFull;
begin
  if FWorker <> nil then
    TakeWorkerResult;
  if FFullValid and (FFullBmp <> nil) and SameComicParams(FFullParams, CurrentParams) then
    FSourceBmp.Assign(FFullBmp)
  else
    DoComic(FSourceBmp, rgStyle.ItemIndex, tbColors.Position, tbEdge.Position,
      tbThick.Position, rgAccent.ItemIndex);
end;

procedure TComicDlg.pboxPreviewPaint(Sender: TObject);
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

      // Ramka obszaru podgladu 100% (nawigator ma rozmiar FNavW x FNavH,
      // wiec DestRect zaczyna sie w 0,0).
      if (FSourceBmp <> nil) and (FNavW > 0) and (FZoomW > 0) then
      begin
        DestRect := CursorRect;
        Brush.Style := bsClear;
        Pen.Style := psSolid;
        Pen.Color := clBlack;
        Pen.Width := 1;
        Rectangle(DestRect);
        Brush.Color := clWhite;
        FrameRect(Rect(DestRect.Left - 1, DestRect.Top - 1,
          DestRect.Right + 1, DestRect.Bottom + 1));
        Brush.Style := bsSolid;
      end;
    end;
  end;
end;

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TComicDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
