unit uPreviewFit;

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, System.Classes,
  System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Graphics,
  Vcl.StdCtrls, uTitleBar;

type
  // Wspolny timer suwakow podgladu: OnChange suwaka nie przelicza podgladu
  // od razu, tylko najwyzej co 30 ms (ok. 30 klatek/s); po puszczeniu suwaka
  // ostatnia pozycja zawsze zostaje pokazana. Bez tego przy szybkim ruchu
  // podglad trzepotal (przeliczenie przy kazdym kroku, rysowanie nierowno).
  // Podpinany automatycznie przez FitPreviewToDialog - okna nie wymagaja zmian.
  TPreviewThrottle = class(TComponent)
  private
    FTimer: TTimer;
    FPB: TPaintBox;
    FHandlers: TDictionary<TTrackBar, TNotifyEvent>;
    FPending: TList<TTrackBar>;
    procedure TrackChange(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure HookIn(Root: TWinControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Hook(Root: TWinControl; PB: TPaintBox);
  end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer); overload;
procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer); overload;
// Podpina wspolny timer suwakow w oknie (idempotentne). PB moze byc nil -
// wtedy po przeliczeniu odswiezane jest cale okno. Wolane tez z TFotoForm.DoShow.
procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);
// Podglad do narysowania w korektach tonalnych. Przy Prefs.ShowClipping kopia
// Work z czysta biela (R=G=B=255) na czerwono i czernia (R=G=B=0) na niebiesko;
// inaczej sam Work. Work i wynik efektu zostaja nietkniete.
function ClipMarkedPreview(Work: TBitmap): TBitmap;
// Pole wyboru w osobnym wierszu pod reszta tresci, przyciski pod nim, okno
// dopasowane do zawartosci - wg AGENTS.md: odstepy z CtrlGap, wysokosc pola
// z czcionki (jak frmDistortDlg), AlignButtonsRight + FitHeight (wzorzec
// frmWaterRippleDlg). Extra = przycisk z lewej w rzedzie OK/Anuluj albo nil.
// Wolac po FitPreviewToDialog.
procedure PlaceCheckRow(Dlg: TFotoForm; Chk: TCheckBox;
  BtnOK, BtnCancel: TButton; Extra: TButton = nil);
// Szerokosc kolumny suwakow z czcionki: 30 cyfr (270 px przy 12 pt),
// niezalezna od podgladu i okna (przeglad ukladu 2026-12-19). Dluzsza
// etykieta lamie sie w PlaceSliderColumn.
function SliderColumnW(Dlg: TFotoForm): Integer;
// Kolumna suwakow od (X, Y), szerokosc ColW: etykieta nad suwakiem (szersza
// niz ColW lamie sie na kolejne wiersze), odczyt w tym samym wierszu co
// suwak, wyrownany do prawej (wzorzec TWatermarkDlg.RefitButtons); szerokosc
// odczytu z zakresu suwaka. Zwraca Y pod ostatnim suwakiem.
function PlaceSliderColumn(Dlg: TFotoForm; X, Y, ColW: Integer;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel): Integer;
// Uklad zwarty (2026-12-07): suwaki z lewej, podglad z prawej (jak Risografia,
// Stereogram, Tworzenie nadruku, Znak wodny), OK/Anuluj pod nizsza z kolumn,
// okno z zawartosci. Wolac z RefitButtons po inherited (po FitPreviewToDialog,
// ktory ustala rozmiar podgladu). Chk (albo nil) - pole wyboru pod suwakami;
// Extra (albo nil) - przycisk z lewej w rzedzie OK/Anuluj (np. Auto).
procedure LayoutSlidersPreviewRight(Dlg: TFotoForm; PB: TPaintBox;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton;
  Chk: TCheckBox = nil; Extra: TButton = nil);
// Uklad zwarty z etykieta obok kontrolki (wzorzec TColorKeyDlg, 2026-12-20):
// etykiety z lewej, w tym samym wierszu suwak albo lista wyboru, odczyt
// suwaka (albo nil) wyrownany do prawej w jego wierszu; podglad z prawej,
// pod nim podpowiedz Hint (albo nil); OK/Anuluj pod nizsza z kolumn, okno
// z zawartosci. Kontrolka niewidoczna (Visible = False) nie zajmuje wiersza.
// Wolac z RefitButtons po inherited (po FitPreviewToDialog).
procedure LayoutRowsPreviewRight(Dlg: TFotoForm; PB: TPaintBox; Hint: TLabel;
  const Lbls: array of TLabel; const Ctrls: array of TControl;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton);
// Okna z dwoma podgladami (caly obraz + 100%), regula z 2026-12-19:
// podglady obok siebie, pole 200% (ChkZoom2) pod podgladem 100%. Zdjecie
// poziome z podgladem szerszym niz kolumna suwakow - suwaki pod podgladami
// w dwoch kolumnach SliderColumnW, kazda wysrodkowana pod swoim podgladem
// (wierszami: 1 | 2, 3 | 4 ...); inaczej jedna kolumna z lewej,
// podglady z prawej. OK/Anuluj pod spodem, okno z zawartosci (rosnie
// w dol). Wolac z RefitButtons po inherited, gdy podglady maja juz wymiary.
procedure LayoutDualPreview(Dlg: TFotoForm; PBNav, PBZoom: TPaintBox;
  ChkZoom2: TCheckBox; const Lbls: array of TLabel;
  const Bars: array of TTrackBar; const Vals: array of TLabel;
  BtnOK, BtnCancel: TButton); overload;

type
  // Komorka dodatkowa w ukladzie dwoch podgladow: Main (ramka wyboru, lista,
  // przycisk, napis informacyjny), z lewej opcjonalnie Lead (napis, probka
  // koloru) albo nil.
  TDualCell = record
    Lead, Main: TControl;
  end;

function DualCell(Lead, Main: TControl): TDualCell;
// Jak wyzej, z kontrolkami dodatkowymi (zgoda uzytkownika 2026-12-19):
// pierwsze NBefore komorek nad suwakami, reszta pod nimi (lista nigdy nie
// jest pusta - bez pustego konstruktora []); kazda komorka zajmuje miejsce jak
// suwak - przy zdjeciu poziomym wiersze 1 | 2 pod podgladami, inaczej
// w kolumnie z lewej. Ramka wyboru ma szerokosc kolumny i wysokosc
// z czcionki (dwie ramki w jednym wierszu - wspolna wysokosc); napis bez
// AutoSize - reszta kolumny; inne kontrolki zachowuja szerokosc. Kolumna
// poszerza sie, gdy komorka sie w niej nie miesci.
procedure LayoutDualPreview(Dlg: TFotoForm; PBNav, PBZoom: TPaintBox;
  ChkZoom2: TCheckBox; const Lbls: array of TLabel;
  const Bars: array of TTrackBar; const Vals: array of TLabel;
  BtnOK, BtnCancel: TButton; const Cells: array of TDualCell;
  NBefore: Integer); overload;
// Pole 200% pod podgladem 100% (2026-12-07): z lewej krawedzi podgladu PB,
// RowGap pod nim; wysokosc z czcionki, szerokosc z napisu + pole zaznaczenia.
// Wolac po ustawieniu PB i ponownie (sam Left) po wysrodkowaniu podgladow.
procedure PlaceZoom2Check(Dlg: TFotoForm; Chk: TCheckBox; PB: TPaintBox);
// Przelaczenie 100% / 200%: zrodlo podgladu ZoomW x ZoomH = pole PB (100%)
// albo jego polowa (200%), srodek fragmentu zostaje. Po wywolaniu okno
// przelicza fragment i odswieza oba podglady.
procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; Src: TBitmap;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer); overload;
// Jak wyzej, z wymiarami obrazu, gdy wynik ma inne niz zdjecie.
procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; SrcW, SrcH: Integer;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer); overload;
// Rysuje fragment SrcW x SrcH z Bmp w (0, 0): przy Zoom2 dwukrotnie wiekszy,
// bez wygladzania (piksel = kwadrat 2 x 2), jak 200% w programach graficznych.
procedure DrawZoomBitmap(C: TCanvas; Bmp: TBitmap; SrcW, SrcH: Integer;
  Zoom2: Boolean);
// Lewy podglad (cale zdjecie) efektow ze wzorem w pikselach (2026-12-23):
// efekt liczony na kopii zdjecia o dluzszym boku najwyzej cNavWorkSide, gotowy
// obraz pomniejszany do okienka, przeliczenie cNavDelayMs po ostatnim ruchu
// suwaka. Liczony wprost na miniaturze 400 px wzor byl duzo za gruby.
const
  cNavWorkSide = 1920;
  cNavDelayMs = 400;
// Nowa bitmapa pf24bit: kopia Src, pomniejszona gdy dluzszy bok > cNavWorkSide.
function CreateNavWorkBitmap(Src: TBitmap): TBitmap;
// Src pomniejszony do rozmiaru Dst z usrednianiem (Dst ma juz wymiary).
procedure ShrinkToPreview(Src, Dst: TBitmap);

type
  // Efekt na kopii roboczej; Cancelled = wynik juz niepotrzebny (mozna przerwac).
  TNavProc = reference to procedure(Work: TBitmap; const Cancelled: TFunc<Boolean>);
  TNavDoneEvent = procedure(Work: TBitmap) of object;

  TNavWorker = class(TThread)
  private
    FBmp: TBitmap;
    FProc: TNavProc;
  protected
    procedure Execute; override;
  public
    constructor Create(ASrc: TBitmap; const AProc: TNavProc);
    destructor Destroy; override;
  end;

  // Lewy podglad ciezszych efektow liczony w tle. Start w trakcie liczenia
  // przerywa poprzednie zadanie i po nim liczy najnowsze; OnDone przychodzi
  // w watku glownym tylko dla aktualnych ustawien. AProc nie moze uzywac
  // Canvas (tylko ScanLine). Zwolnienie (z oknem) czeka na watek.
  TNavBackground = class(TComponent)
  private
    FWorker: TNavWorker;
    FTimer: TTimer;
    FNextSrc: TBitmap;       // obraz okna, nie na wlasnosc
    FNextProc: TNavProc;     // nil = nic nie czeka
    FOnDone: TNavDoneEvent;
    procedure Tick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Start(ASrc: TBitmap; const AProc: TNavProc);
    procedure Cancel;
    property OnDone: TNavDoneEvent read FOnDone write FOnDone;
  end;

  // Podglad 100% efektow, ktore zaleza od calego zdjecia (Wiatr: tlo, Filtr
  // gwiazdkowy: najsilniejsze swiatla), wiec wycinka nie da sie policzyc
  // osobno (2026-12-28). Cale zdjecie liczone w tle po zatrzymaniu suwaka,
  // okienko pokazuje jego fragment - dokladnie to, co da OK. Ruch ramki nic nie
  // liczy. Sam podpina malowanie pboxZoom, mysz nad pboxNav i pole 200%.
  // Okno: Create, Recalc po kazdej zmianie, DrawFrame w malowaniu lewego
  // podgladu, Stop przed policzeniem wyniku.
  TFullZoom = class(TComponent)
  private
    FDlg: TFotoForm;
    FNav, FZoom: TPaintBox;
    FChk: TCheckBox;
    FStatus: TLabel;         // napis na czas liczenia albo nil
    FBusy: string;
    FSrc: TBitmap;           // zdjecie, nie na wlasnosc
    FFull: TBitmap;          // ostatni gotowy wynik; nil = jeszcze nie ma
    FPart: TBitmap;          // fragment do okienka
    FX, FY, FW, FH: Integer; // fragment w pikselach zdjecia
    FBg: TNavBackground;
    FTimer: TTimer;
    FProc: TNavProc;
    procedure Render;
    procedure Tick(Sender: TObject);
    procedure Done(Work: TBitmap);
    procedure ZoomPaint(Sender: TObject);
    procedure NavMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure ChkClick(Sender: TObject);
    procedure SetStatus(const S: string);
  public
    // ANav ma juz wymiary miniatury; AZoom dostaje takie same
    constructor Create(ADlg: TFotoForm; ANav, AZoom: TPaintBox; AChk: TCheckBox;
      ASrc: TBitmap; AStatus: TLabel; const ABusy: string); reintroduce;
    destructor Destroy; override;
    procedure Recalc(const AProc: TNavProc);
    procedure DrawFrame;
    procedure Stop;
  end;

// Najmniejsza szerokosc kolumny kontrolek pod para podgladow: najszersza
// etykieta, suwak nie wezszy niz 25 cyfr (jak SliderMinW w frmComicDlg).
// Przy malym wycinku para podgladow bywa wezsza niz napisy.
function MinControlColumnW(Dlg: TFotoForm; const Lbls: array of TLabel): Integer;

implementation

uses
  uPrefs, uEffectScale;

var
  gClipBuf: TBitmap = nil;

// StretchBlt wprost: TBitmap.Draw ustawia wlasny tryb i gubi piksele.
procedure ShrinkToPreview(Src, Dst: TBitmap);
begin
  if (Src = nil) or (Dst = nil) or (Src.Width = 0) or (Dst.Width = 0) then Exit;
  // ScanLine rozdziela obraz wspoldzielony przez Assign - StretchBlt na samym
  // uchwycie tego nie robi i zmienilby tez druga bitmape (miniature oryginalu)
  if Dst.ScanLine[0] = nil then Exit;
  SetStretchBltMode(Dst.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(Dst.Canvas.Handle, 0, 0, nil);
  StretchBlt(Dst.Canvas.Handle, 0, 0, Dst.Width, Dst.Height,
    Src.Canvas.Handle, 0, 0, Src.Width, Src.Height, SRCCOPY);
end;

function CreateNavWorkBitmap(Src: TBitmap): TBitmap;
var
  F: Double;
begin
  F := Min(1.0, cNavWorkSide / Max(1, Max(Src.Width, Src.Height)));
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(Max(1, Round(Src.Width * F)), Max(1, Round(Src.Height * F)));
    ShrinkToPreview(Src, Result);
  except
    Result.Free;
    raise;
  end;
end;

{ TNavWorker }

constructor TNavWorker.Create(ASrc: TBitmap; const AProc: TNavProc);
begin
  inherited Create(True);
  FProc := AProc;
  // Kopia w watku glownym; ScanLine od razu rozdziela obraz wspoldzielony
  // przez Assign, zeby watek nie robil tego sam.
  FBmp := TBitmap.Create;
  FBmp.Assign(ASrc);
  FBmp.PixelFormat := pf24bit;
  if (FBmp.Height > 0) and (FBmp.ScanLine[0] = nil) then
    raise EInvalidGraphic.Create('ScanLine');
end;

destructor TNavWorker.Destroy;
begin
  inherited;   // najpierw koniec watku, potem jego obraz
  FBmp.Free;
end;

procedure TNavWorker.Execute;
begin
  FProc(FBmp,
    function: Boolean
    begin
      Result := Terminated;
    end);
end;

{ TNavBackground }

constructor TNavBackground.Create(AOwner: TComponent);
begin
  inherited;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 50;
  FTimer.OnTimer := Tick;
end;

destructor TNavBackground.Destroy;
begin
  Cancel;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  inherited;
end;

procedure TNavBackground.Start(ASrc: TBitmap; const AProc: TNavProc);
begin
  if FWorker <> nil then
  begin
    FWorker.Terminate;
    FNextSrc := ASrc;
    FNextProc := AProc;
    Exit;
  end;
  FWorker := TNavWorker.Create(ASrc, AProc);
  FWorker.Start;
  FTimer.Enabled := True;
end;

{ TFullZoom }

constructor TFullZoom.Create(ADlg: TFotoForm; ANav, AZoom: TPaintBox;
  AChk: TCheckBox; ASrc: TBitmap; AStatus: TLabel; const ABusy: string);
begin
  inherited Create(ADlg);
  FDlg := ADlg;
  FNav := ANav;
  FZoom := AZoom;
  FChk := AChk;
  FSrc := ASrc;
  FStatus := AStatus;
  FBusy := ABusy;
  FZoom.Width := FNav.Width;
  FZoom.Height := FNav.Height;
  FNav.ControlStyle := FNav.ControlStyle + [csOpaque];
  FZoom.ControlStyle := FZoom.ControlStyle + [csOpaque];
  FW := FZoom.Width;
  FH := FZoom.Height;
  FX := Max(0, (FSrc.Width - FW) div 2);
  FY := Max(0, (FSrc.Height - FH) div 2);
  FPart := TBitmap.Create;
  FPart.PixelFormat := pf24bit;
  FBg := TNavBackground.Create(Self);
  FBg.OnDone := Done;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := cNavDelayMs;
  FTimer.OnTimer := Tick;
  FZoom.OnPaint := ZoomPaint;
  FNav.OnMouseMove := NavMouseMove;
  FChk.OnClick := ChkClick;
  SetStatus('');
  Render;
end;

destructor TFullZoom.Destroy;
begin
  Stop;
  FPart.Free;
  inherited;
end;

procedure TFullZoom.Stop;
begin
  FTimer.Enabled := False;
  FreeAndNil(FBg);     // przerywa liczenie i czeka na watek
  FreeAndNil(FFull);   // pamiec dla wyniku
end;

procedure TFullZoom.SetStatus(const S: string);
begin
  if FStatus <> nil then
    FStatus.Caption := S;
end;

procedure TFullZoom.Recalc(const AProc: TNavProc);
begin
  if FBg = nil then Exit;
  FProc := AProc;
  FBg.Cancel;   // wynik dla poprzednich ustawien juz niepotrzebny
  SetStatus(FBusy);
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TFullZoom.Tick(Sender: TObject);
begin
  FTimer.Enabled := False;
  if FBg = nil then Exit;
  try
    FBg.Start(FSrc, FProc);
  except
    // brak pamieci na kopie duzego zdjecia: okienko zostaje bez podgladu
    // efektu, reszta okna dziala
    on E: EOutOfMemory do SetStatus('');
    on E: EOutOfResources do SetStatus('');
    on E: EInvalidGraphic do SetStatus('');
  end;
end;

procedure TFullZoom.Done(Work: TBitmap);
begin
  if FFull = nil then
    FFull := TBitmap.Create;
  FFull.Assign(Work);
  SetStatus('');
  Render;
end;

procedure TFullZoom.Render;
var
  Src: TBitmap;
begin
  Src := FFull;
  if Src = nil then
    Src := FSrc;
  FPart.SetSize(FW, FH);
  FPart.Canvas.CopyRect(Rect(0, 0, FW, FH), Src.Canvas,
    Rect(FX, FY, FX + FW, FY + FH));
  FZoom.Invalidate;
end;

procedure TFullZoom.ZoomPaint(Sender: TObject);
begin
  FZoom.Canvas.Brush.Color := ThemeFace;
  FZoom.Canvas.FillRect(FZoom.ClientRect);
  // poza zaznaczeniem oryginal (uEffectScale)
  EffectMaskZoom(FPart, FSrc, FX, FY);
  DrawZoomBitmap(FZoom.Canvas, FDlg.BeforeZoom(FPart, FSrc, FX, FY),
    FW, FH, FChk.Checked);
end;

procedure TFullZoom.NavMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  NX, NY: Integer;
begin
  NX := EnsureRange(Round(X * FSrc.Width / FNav.Width) - FW div 2, 0,
    Max(0, FSrc.Width - FW));
  NY := EnsureRange(Round(Y * FSrc.Height / FNav.Height) - FH div 2, 0,
    Max(0, FSrc.Height - FH));
  if (NX = FX) and (NY = FY) then Exit;
  FX := NX;
  FY := NY;
  Render;
  FNav.Invalidate;
end;

procedure TFullZoom.ChkClick(Sender: TObject);
begin
  ToggleZoom2(FChk, FZoom, FSrc, FX, FY, FW, FH);
  Render;
  FNav.Invalidate;
end;

// Ramka fragmentu na miniaturze, jak w pozostalych oknach z podgladem 100%.
procedure TFullZoom.DrawFrame;
var
  R: TRect;
  Sx, Sy: Double;
begin
  Sx := FNav.Width / FSrc.Width;
  Sy := FNav.Height / FSrc.Height;
  R.Left := Max(0, Round(FX * Sx));
  R.Top := Max(0, Round(FY * Sy));
  R.Right := Min(FNav.Width, Round((FX + FW) * Sx));
  R.Bottom := Min(FNav.Height, Round((FY + FH) * Sy));
  with FNav.Canvas do
  begin
    Brush.Style := bsClear;
    Pen.Style := psSolid;
    Pen.Width := 1;
    Pen.Color := clBlack;
    Rectangle(R);
    Pen.Color := clWhite;
    FrameRect(Rect(R.Left - 1, R.Top - 1, R.Right + 1, R.Bottom + 1));
    Brush.Style := bsSolid;
  end;
end;

procedure TNavBackground.Cancel;
begin
  FNextProc := nil;
  if FWorker <> nil then
    FWorker.Terminate;
end;

procedure TNavBackground.Tick(Sender: TObject);
var
  W: TNavWorker;
  Next: TNavProc;
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  FTimer.Enabled := False;
  W := FWorker;
  FWorker := nil;
  try
    W.WaitFor;
    if Assigned(FNextProc) then
    begin
      Next := FNextProc;
      FNextProc := nil;
      Start(FNextSrc, Next);
    end
    else if (not W.Terminated) and (W.FatalException = nil)
      and Assigned(FOnDone) then
      FOnDone(W.FBmp);
  finally
    W.Free;
  end;
end;

function ClipMarkedPreview(Work: TBitmap): TBitmap;
var
  X, Y: Integer;
  P: PByte;
begin
  Result := Work;
  if not Prefs.ShowClipping then Exit;
  if (Work = nil) or (Work.Width = 0) or (Work.Height = 0) then Exit;
  if gClipBuf = nil then
    gClipBuf := TBitmap.Create;
  gClipBuf.Assign(Work);
  gClipBuf.PixelFormat := pf24bit;
  for Y := 0 to gClipBuf.Height - 1 do
  begin
    P := gClipBuf.ScanLine[Y];
    for X := 0 to gClipBuf.Width - 1 do
    begin
      // kolejnosc bajtow B, G, R
      if (P[0] = 255) and (P[1] = 255) and (P[2] = 255) then
      begin
        P[0] := 0; P[1] := 0;
      end
      else if (P[0] = 0) and (P[1] = 0) and (P[2] = 0) then
        P[0] := 255;
      Inc(P, 3);
    end;
  end;
  Result := gClipBuf;
end;

procedure PlaceCheckRow(Dlg: TFotoForm; Chk: TCheckBox;
  BtnOK, BtnCancel: TButton; Extra: TButton);
var
  Host: TWinControl;
  I, Bottom: Integer;
  C: TControl;
begin
  Host := Chk.Parent;
  Bottom := 0;
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if (C = Chk) or (C is TButton) or not C.Visible then Continue;
    if C.Top + C.Height > Bottom then
      Bottom := C.Top + C.Height;
  end;

  Dlg.Canvas.Font.Assign(Chk.Font);
  Chk.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Chk.Top := Bottom + Dlg.CtrlGap * 3;

  BtnOK.Top := Chk.Top + Chk.Height + Dlg.CtrlGap * 3;
  BtnCancel.Top := BtnOK.Top;
  if Extra <> nil then
    Extra.Top := BtnOK.Top;
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], Dlg.CtrlGap * 3);
  Dlg.FitHeight(Dlg.CtrlGap * 3);
end;

function SliderColumnW(Dlg: TFotoForm): Integer;
begin
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Result := Dlg.Canvas.TextWidth('0') * 30;
end;

// Najszerszy mozliwy odczyt: biezacy napis z cyframi zamienionymi na '0';
// gdy napis ma jedna liczbe, dopelniona do liczby cyfr skrajnej wartosci
// suwaka, przy ujemnym Min z minusem. Wczesniej mierzony byl sam biezacy
// napis (wartosc domyslna) - przy dluzszej wartosci odczyt sie nie miescil.
function WidestReadout(const S: string; Bar: TTrackBar): string;
var
  I, Runs, Digits, Need: Integer;
  InRun: Boolean;
begin
  Result := S;
  Runs := 0;
  Digits := 0;
  InRun := False;
  for I := 1 to Length(Result) do
    if CharInSet(Result[I], ['0'..'9']) then
    begin
      Result[I] := '0';
      Inc(Digits);
      if not InRun then
        Inc(Runs);
      InRun := True;
    end
    else
      InRun := False;
  Need := Max(Length(IntToStr(Abs(Bar.Min))), Length(IntToStr(Abs(Bar.Max))));
  if (Runs = 1) and (Digits < Need) then
  begin
    I := Pos('0', Result);
    Insert(StringOfChar('0', Need - Digits), Result, I);
  end;
  if (Bar.Min < 0) and (Pos('-', Result) = 0) and (Pos(#$2212, Result) = 0) then
    Result := '-' + Result;
end;

// Szerokosc odczytu wspolna dla calej grupy suwakow (rowne suwaki).
function SliderValW(Dlg: TFotoForm; const Bars: array of TTrackBar;
  const Vals: array of TLabel): Integer;
var
  I: Integer;
begin
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Result := Dlg.Canvas.TextWidth('359' + #176) + Dlg.CtrlGap * 2;  // plik bez BOM: stopien jako #176
  for I := 0 to High(Vals) do
    Result := Max(Result, Dlg.Canvas.TextWidth(WidestReadout(Vals[I].Caption, Bars[I]))
      + Dlg.CtrlGap * 2);
end;

// Etykieta w szerokosci kolumny, dluzsza lamie sie: WordWrap + ponowne
// AutoSize (TCustomLabel.AdjustBounds liczy wysokosc przy biezacej
// szerokosci; wolana z SetAutoSize, nie z SetBounds).
// Lamanie przed nawiasem (2026-12-19): DT_WORDBREAK lamal tez po
// polpauzie i po '=' - "(10-" / "100%):". Gdy etykieta sie nie miesci,
// a nawias z koncowka miesci sie w jednym wierszu, nawias idzie w calosci
// do nowego wiersza. Lamanie siedzi w samym napisie; TranslateControlTree
// (uI18n) przy zmianie jezyka przywraca czysty napis, a kolejne wywolanie
// najpierw usuwa poprzednie wlasne lamanie.
procedure WrapSliderLabel(Dlg: TFotoForm; Lbl: TLabel; ColW: Integer);
var
  S: string;
  I, P: Integer;
begin
  S := StringReplace(Lbl.Caption, sLineBreak + '(', ' (', [rfReplaceAll]);
  Dlg.Canvas.Font.Assign(Lbl.Font);
  if Dlg.Canvas.TextWidth(S) > ColW then
  begin
    P := 0;
    for I := Length(S) - 1 downto 1 do
      if (S[I] = ' ') and (S[I + 1] = '(') then
      begin
        P := I;
        Break;
      end;
    if (P > 1) and (Dlg.Canvas.TextWidth(Copy(S, P + 1, MaxInt)) <= ColW) then
      S := Copy(S, 1, P - 1) + sLineBreak + Copy(S, P + 1, MaxInt);
  end;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  if S <> Lbl.Caption then
    Lbl.Caption := S;
  Lbl.WordWrap := True;
  Lbl.AutoSize := False;
  Lbl.Width := ColW;
  Lbl.AutoSize := True;
end;

// Jeden wiersz: etykieta w (X, Y), suwak LblH + CtrlGap nizej, odczyt
// w wierszu suwaka z prawej. LblH podawane z zewnatrz, zeby w dwoch
// kolumnach suwaki jednego wiersza staly na tej samej wysokosci. Zwraca Y
// pod wierszem.
function PlaceSliderRow(Dlg: TFotoForm; X, Y, ColW, ValW, LblH: Integer;
  Lbl: TLabel; Bar: TTrackBar; Val: TLabel): Integer;
var
  TH: Integer;
begin
  Dlg.Canvas.Font.Assign(Dlg.Font);
  TH := Dlg.Canvas.TextHeight('Wg');
  Lbl.Left := X;
  Lbl.Top := Y;
  Y := Dlg.StackBelow(Y + LblH, Dlg.CtrlGap);
  Bar.SetBounds(X, Y, ColW - ValW - Dlg.CtrlGap, TH + Dlg.CtrlGap * 2);
  Val.AutoSize := False;
  Val.Alignment := taRightJustify;
  Val.SetBounds(X + ColW - ValW, Y + (Bar.Height - TH) div 2, ValW, TH + 2);
  Result := Dlg.StackBelow(Bar, Dlg.RowGap * 2);
end;

function PlaceSliderColumn(Dlg: TFotoForm; X, Y, ColW: Integer;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel): Integer;
var
  I, ValW: Integer;
begin
  ValW := SliderValW(Dlg, Bars, Vals);
  for I := 0 to High(Bars) do
  begin
    WrapSliderLabel(Dlg, Lbls[I], ColW);
    Y := PlaceSliderRow(Dlg, X, Y, ColW, ValW, Lbls[I].Height,
      Lbls[I], Bars[I], Vals[I]);
  end;
  Result := Y;
end;

procedure LayoutSlidersPreviewRight(Dlg: TFotoForm; PB: TPaintBox;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton;
  Chk: TCheckBox; Extra: TButton);
var
  M, ColW, Y, ChkW: Integer;
begin
  M := Dlg.CtrlGap * 3;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  ChkW := 0;
  if Chk <> nil then
    ChkW := Dlg.Canvas.TextWidth(Chk.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap * 3;
  // kolumna z czcionki; etykiety sie w niej lamia (PlaceSliderColumn), pole
  // wyboru jeszcze nie - ono moze kolumne poszerzyc
  ColW := Max(SliderColumnW(Dlg), ChkW);
  Y := PlaceSliderColumn(Dlg, M, M, ColW, Lbls, Bars, Vals);
  if Chk <> nil then
  begin
    Chk.SetBounds(M, Y, ChkW, Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap);
    Y := Dlg.StackBelow(Chk, Dlg.SectionGap);
  end;
  // odstep kolumn poczworny jak w Znaku wodnym (odczyty nie stykaja sie z podgladem)
  PB.Left := M + ColW + M * 4;
  PB.Top := M;
  BtnOK.Top := Max(Y, Dlg.StackBelow(PB, Dlg.SectionGap));
  BtnCancel.Top := BtnOK.Top;
  BtnOK.Left := M;
  BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  if Extra <> nil then
  begin
    // dodatkowy przycisk z lewej; OK/Anuluj za nim, zeby szerokosc okna je objela
    Dlg.FitButton(Extra);
    Extra.Left := M;
    Extra.Top := BtnOK.Top;
    BtnOK.Left := Extra.Left + Extra.Width + Dlg.CtrlGap * 4;
    BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  end;
  Dlg.FitToContent(Dlg.SectionGap, M);
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], M);
end;

procedure LayoutRowsPreviewRight(Dlg: TFotoForm; PB: TPaintBox; Hint: TLabel;
  const Lbls: array of TLabel; const Ctrls: array of TControl;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton);
var
  M, Y, YB, TH, LblW, ValW, BarW, ColW, BarH, CbW, X0, I, J, RowH: Integer;
  CB: TComboBox;
begin
  M := Dlg.CtrlGap * 3;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  TH := Dlg.Canvas.TextHeight('Wg');
  LblW := 0;
  CbW := 0;
  for I := 0 to High(Lbls) do
  begin
    if not Ctrls[I].Visible then Continue;
    Lbls[I].WordWrap := False;
    Lbls[I].AutoSize := True;
    LblW := Max(LblW, Dlg.Canvas.TextWidth(Lbls[I].Caption));
    if Ctrls[I] is TComboBox then
    begin
      CB := TComboBox(Ctrls[I]);
      for J := 0 to CB.Items.Count - 1 do
        CbW := Max(CbW, Dlg.Canvas.TextWidth(CB.Items[J]));
    end;
  end;
  if CbW > 0 then
    CbW := CbW + GetSystemMetrics(SM_CXVSCROLL) + Dlg.CtrlGap * 4;
  ValW := Dlg.Canvas.TextWidth('100') + Dlg.CtrlGap * 2;
  BarW := Dlg.Canvas.TextWidth('W') * 12;
  ColW := Max(LblW + Dlg.CtrlGap * 3 + BarW + ValW, LblW + Dlg.CtrlGap * 2 + CbW);
  BarW := ColW - LblW - Dlg.CtrlGap * 3 - ValW;
  X0 := M + LblW + Dlg.CtrlGap * 2;
  BarH := TH + Dlg.CtrlGap * 2;

  Y := M;
  for I := 0 to High(Lbls) do
  begin
    Lbls[I].Visible := Ctrls[I].Visible;
    if (I <= High(Vals)) and (Vals[I] <> nil) then
      Vals[I].Visible := Ctrls[I].Visible;
    if not Ctrls[I].Visible then Continue;
    if Ctrls[I] is TTrackBar then
    begin
      RowH := BarH;
      Ctrls[I].SetBounds(X0, Y, BarW, BarH);
      if (I <= High(Vals)) and (Vals[I] <> nil) then
      begin
        Vals[I].AutoSize := False;
        Vals[I].Alignment := taRightJustify;
        Vals[I].SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
      end;
    end
    else
    begin
      RowH := Ctrls[I].Height;
      if Ctrls[I] is TComboBox then
        Ctrls[I].SetBounds(X0, Y, CbW, RowH)
      else
        Ctrls[I].SetBounds(X0, Y, Ctrls[I].Width, RowH);
    end;
    Lbls[I].Left := M;
    Lbls[I].Top := Y + (RowH - TH) div 2;
    Y := Y + RowH + Dlg.RowGap;
  end;
  Y := Y - Dlg.RowGap + Dlg.SectionGap;

  // odstep kolumn poczworny jak w LayoutSlidersPreviewRight
  PB.Left := M + ColW + M * 4;
  PB.Top := M;
  YB := Dlg.StackBelow(PB, Dlg.SectionGap);
  if Hint <> nil then
  begin
    Hint.WordWrap := False;
    Hint.AutoSize := True;
    Hint.Left := PB.Left + Max(0, (PB.Width - Hint.Width) div 2);
    Hint.Top := Dlg.StackBelow(PB, Dlg.CtrlGap * 2);
    YB := Dlg.StackBelow(Hint, Dlg.SectionGap);
  end;
  BtnOK.Top := Max(Y, YB);
  BtnCancel.Top := BtnOK.Top;
  BtnOK.Left := M;
  BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  Dlg.FitToContent(Dlg.SectionGap, M);
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], M);
end;

type
  // Pozycja ukladu dwoch podgladow: suwak (Bar <> nil) albo komorka.
  TDualItem = record
    Lbl, Val: TLabel;
    Bar: TTrackBar;
    Lead, Main: TControl;
  end;

function DualCell(Lead, Main: TControl): TDualCell;
begin
  Result.Lead := Lead;
  Result.Main := Main;
end;

// Szerokosc ramki, przy ktorej najdluzszy napis przelacznika miesci sie
// w swojej kolumnie (przeniesione z frmComicDlg.GroupNeedW): TRadioGroup
// daje przelacznikowi (Width - 10) div Columns (Vcl.ExtCtrls.pas,
// TCustomRadioGroup.ArrangeButtons); przelacznik = kolko + odstep + napis;
// ramka co najmniej na swoj tytul.
function RadioGroupNeedW(Dlg: TFotoForm; G: TRadioGroup): Integer;
var
  J, Tw, Cols: Integer;
begin
  Dlg.Canvas.Font.Assign(G.Font);
  Tw := 0;
  for J := 0 to G.Items.Count - 1 do
    Tw := Max(Tw, Dlg.Canvas.TextWidth(G.Items[J]));
  Cols := Max(1, G.Columns);
  Result := Cols * (GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap + Tw) +
    (Cols - 1) * Dlg.CtrlGap * 3 + Dlg.CtrlGap * 2 + 10;
  Result := Max(Result, Dlg.Canvas.TextWidth(G.Caption) + Dlg.CtrlGap * 4);
  Dlg.Canvas.Font.Assign(Dlg.Font);
end;

// Szerokosc, jakiej komorka potrzebuje w kolumnie.
function DualCellNeedW(Dlg: TFotoForm; const C: TDualItem): Integer;
begin
  if C.Main is TRadioGroup then
    Exit(RadioGroupNeedW(Dlg, TRadioGroup(C.Main)));
  if (C.Main is TLabel) and not TLabel(C.Main).AutoSize then
    Result := 0
  else
    Result := C.Main.Width;
  if C.Lead <> nil then
    Inc(Result, C.Lead.Width + Dlg.CtrlGap * 2);
end;

// Komorka w (X, Y): ramka wyboru na szerokosc kolumny, wysokosc nie mniejsza
// niz RowH; inaczej Lead z lewej, Main za nim, oba wysrodkowane w pionie.
// Zwraca Y pod komorka (z odstepem jak pod suwakiem).
function PlaceDualCell(Dlg: TFotoForm; X, Y, ColW, RowH: Integer;
  const C: TDualItem): Integer;
var
  H, MX: Integer;
begin
  if C.Main is TRadioGroup then
  begin
    C.Main.SetBounds(X, Y, ColW, Max(RowH, C.Main.Height));
    Exit(Dlg.StackBelow(C.Main, Dlg.RowGap * 2));
  end;
  // napis bez AutoSize: wysokosc z czcionki (z .dfm jest pod 9 pt), jak
  // odczyt suwaka w PlaceSliderRow; napis zawijany (WordWrap) ma wysokosc
  // ustalona przez okno
  if (C.Main is TLabel) and not TLabel(C.Main).AutoSize and
     not TLabel(C.Main).WordWrap then
  begin
    Dlg.Canvas.Font.Assign(TLabel(C.Main).Font);
    C.Main.Height := Dlg.Canvas.TextHeight('Wg') + 2;
    Dlg.Canvas.Font.Assign(Dlg.Font);
  end;
  H := C.Main.Height;
  MX := X;
  if C.Lead <> nil then
  begin
    H := Max(H, C.Lead.Height);
    C.Lead.SetBounds(X, Y + (H - C.Lead.Height) div 2, C.Lead.Width, C.Lead.Height);
    MX := X + C.Lead.Width + Dlg.CtrlGap * 2;
  end;
  if (C.Main is TLabel) and not TLabel(C.Main).AutoSize then
    C.Main.SetBounds(MX, Y + (H - C.Main.Height) div 2, X + ColW - MX, C.Main.Height)
  else
    C.Main.SetBounds(MX, Y + (H - C.Main.Height) div 2, C.Main.Width, C.Main.Height);
  Result := Y + H + Dlg.RowGap * 2;
end;

function PlaceDualItem(Dlg: TFotoForm; X, Y, ColW, ValW, LblH, RowH: Integer;
  const It: TDualItem): Integer;
begin
  if It.Bar <> nil then
    Result := PlaceSliderRow(Dlg, X, Y, ColW, ValW, LblH, It.Lbl, It.Bar, It.Val)
  else
    Result := PlaceDualCell(Dlg, X, Y, ColW, RowH, It);
end;

procedure LayoutDualItems(Dlg: TFotoForm; PBNav, PBZoom: TPaintBox;
  ChkZoom2: TCheckBox; const Items: TArray<TDualItem>;
  const Bars: array of TTrackBar; const Vals: array of TLabel;
  BtnOK, BtnCancel: TButton; ByColumns: Boolean);
var
  M, G, PairGap, ColW, ValW, X, X2, Y, Y2, I, Half, LblH, RowH: Integer;
begin
  M := Dlg.CtrlGap * 3;
  G := M * 4;                 // odstep kolumn jak w LayoutSlidersPreviewRight
  PairGap := Dlg.CtrlGap * 2; // miedzy podgladami, jak dotad w tych oknach
  // kolumna z czcionki; poszerza ja tylko komorka, ktora sie nie miesci
  // (np. ramka Styl w Komiksie po niemiecku)
  ColW := SliderColumnW(Dlg);
  for I := 0 to High(Items) do
    if Items[I].Bar = nil then
    begin
      if Items[I].Main is TRadioGroup then
        Dlg.FitRadioGroupHeight(TRadioGroup(Items[I].Main));
      ColW := Max(ColW, DualCellNeedW(Dlg, Items[I]));
    end;
  ValW := SliderValW(Dlg, Bars, Vals);

  // pole 200%: wymiary z czcionki (jak PlaceZoom2Check)
  Dlg.Canvas.Font.Assign(ChkZoom2.Font);
  ChkZoom2.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
  ChkZoom2.Width := Dlg.Canvas.TextWidth(ChkZoom2.Caption)
    + GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap * 2;
  Dlg.Canvas.Font.Assign(Dlg.Font);

  for I := 0 to High(Items) do
    if Items[I].Bar <> nil then
      WrapSliderLabel(Dlg, Items[I].Lbl, ColW);

  // Pole 200% to opcja podgladu 100% - zawsze pod nim, od jego lewej
  // krawedzi (uwaga uzytkownika 2026-12-19: w kolumnie kontrolek wisialo
  // w rogu okna, bez zwiazku z podgladem).
  // Zdjecie poziome: lewa kolumna wysrodkowana pod calym obrazem, prawa pod
  // podgladem 100%, obie szerokosci ColW (bez rozciagania); etykieta,
  // suwak i odczyt przesuwaja sie razem.
  // Warunek: lewa kolumna z odstepem G konczy sie przed prawa.
  if (PBNav.Width > PBNav.Height) and (ColW + G <= PBNav.Width + PairGap) then
  begin
    // zdjecie poziome: podglady u gory, pozycje pod nimi w dwoch kolumnach
    PBNav.SetBounds(M, M, PBNav.Width, PBNav.Height);
    PBZoom.SetBounds(M + PBNav.Width + PairGap, M, PBZoom.Width, PBZoom.Height);
    ChkZoom2.Left := PBZoom.Left;
    ChkZoom2.Top := PBZoom.Top + PBZoom.Height + Dlg.RowGap;
    Y := Max(Dlg.StackBelow(PBNav, Dlg.SectionGap),
      Dlg.StackBelow(ChkZoom2, Dlg.SectionGap));
    X := PBNav.Left + (PBNav.Width - ColW) div 2;
    X2 := PBZoom.Left + (PBZoom.Width - ColW) div 2;
    I := 0;
    if ByColumns then
    begin
      // Kolejnosc kolumnami (uwaga uzytkownika 2026-12-19, Sitodruk): okno
      // podzielone na kolumny - pierwsza polowa pozycji w lewej kolumnie,
      // reszta w prawej; przy nieparzystej liczbie lewa ma o jedna wiecej.
      // Tylko okna z komorkami - okna z samymi suwakami zostaja wierszami.
      Half := (Length(Items) + 1) div 2;
      Y2 := Y;
      for I := 0 to Half - 1 do
      begin
        LblH := 0;
        if Items[I].Bar <> nil then
          LblH := Items[I].Lbl.Height;
        Y2 := PlaceDualItem(Dlg, X, Y2, ColW, ValW, LblH, 0, Items[I]);
      end;
      for I := Half to High(Items) do
      begin
        LblH := 0;
        if Items[I].Bar <> nil then
          LblH := Items[I].Lbl.Height;
        Y := PlaceDualItem(Dlg, X2, Y, ColW, ValW, LblH, 0, Items[I]);
      end;
      Y := Max(Y, Y2);
      I := Length(Items);  // petla wierszami ponizej sie nie wykona
    end;
    while I <= High(Items) do
    begin
      // dwa suwaki jednego wiersza na tej samej wysokosci, dwie ramki
      // wyboru tej samej wysokosci
      LblH := 0;
      RowH := 0;
      if Items[I].Bar <> nil then
        LblH := Items[I].Lbl.Height;
      if I < High(Items) then
      begin
        if Items[I + 1].Bar <> nil then
          LblH := Max(LblH, Items[I + 1].Lbl.Height);
        if (Items[I].Main is TRadioGroup) and (Items[I + 1].Main is TRadioGroup) then
          RowH := Max(Items[I].Main.Height, Items[I + 1].Main.Height);
      end;
      Y2 := PlaceDualItem(Dlg, X, Y, ColW, ValW, LblH, RowH, Items[I]);
      if I < High(Items) then
        Y2 := Max(Y2, PlaceDualItem(Dlg, X2, Y, ColW, ValW, LblH, RowH, Items[I + 1]));
      Y := Y2;
      Inc(I, 2);
    end;
    Y := Y - Dlg.RowGap * 2 + Dlg.SectionGap;
  end
  else
  begin
    // zdjecie pionowe, kwadratowe albo maly wycinek: kolumna z lewej,
    // podglady z prawej
    Y := M;
    for I := 0 to High(Items) do
    begin
      LblH := 0;
      if Items[I].Bar <> nil then
        LblH := Items[I].Lbl.Height;
      Y := PlaceDualItem(Dlg, M, Y, ColW, ValW, LblH, 0, Items[I]);
    end;
    Y := Y - Dlg.RowGap * 2 + Dlg.SectionGap;
    X := M + ColW + G;
    PBNav.SetBounds(X, M, PBNav.Width, PBNav.Height);
    PBZoom.SetBounds(X + PBNav.Width + PairGap, M, PBZoom.Width, PBZoom.Height);
    ChkZoom2.Left := PBZoom.Left;
    ChkZoom2.Top := PBZoom.Top + PBZoom.Height + Dlg.RowGap;
    Y := Max(Y, Max(Dlg.StackBelow(PBNav, Dlg.SectionGap),
      Dlg.StackBelow(ChkZoom2, Dlg.SectionGap)));
  end;

  BtnOK.Top := Y;
  BtnCancel.Top := Y;
  BtnOK.Left := M;
  BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  Dlg.FitToContent(Dlg.SectionGap, M);
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], M);
end;

procedure LayoutDualPreview(Dlg: TFotoForm; PBNav, PBZoom: TPaintBox;
  ChkZoom2: TCheckBox; const Lbls: array of TLabel;
  const Bars: array of TTrackBar; const Vals: array of TLabel;
  BtnOK, BtnCancel: TButton);
var
  Items: TArray<TDualItem>;
  I: Integer;
begin
  SetLength(Items, Length(Bars));
  for I := 0 to High(Bars) do
  begin
    Items[I] := Default(TDualItem);
    Items[I].Lbl := Lbls[I];
    Items[I].Bar := Bars[I];
    Items[I].Val := Vals[I];
  end;
  LayoutDualItems(Dlg, PBNav, PBZoom, ChkZoom2, Items, Bars, Vals, BtnOK, BtnCancel, False);
end;

procedure LayoutDualPreview(Dlg: TFotoForm; PBNav, PBZoom: TPaintBox;
  ChkZoom2: TCheckBox; const Lbls: array of TLabel;
  const Bars: array of TTrackBar; const Vals: array of TLabel;
  BtnOK, BtnCancel: TButton; const Cells: array of TDualCell;
  NBefore: Integer);
var
  Items: TArray<TDualItem>;
  I, N: Integer;
begin
  NBefore := EnsureRange(NBefore, 0, Length(Cells));
  SetLength(Items, Length(Cells) + Length(Bars));
  N := 0;
  for I := 0 to NBefore - 1 do
  begin
    Items[N] := Default(TDualItem);
    Items[N].Lead := Cells[I].Lead;
    Items[N].Main := Cells[I].Main;
    Inc(N);
  end;
  for I := 0 to High(Bars) do
  begin
    Items[N] := Default(TDualItem);
    Items[N].Lbl := Lbls[I];
    Items[N].Bar := Bars[I];
    Items[N].Val := Vals[I];
    Inc(N);
  end;
  for I := NBefore to High(Cells) do
  begin
    Items[N] := Default(TDualItem);
    Items[N].Lead := Cells[I].Lead;
    Items[N].Main := Cells[I].Main;
    Inc(N);
  end;
  LayoutDualItems(Dlg, PBNav, PBZoom, ChkZoom2, Items, Bars, Vals, BtnOK, BtnCancel, True);
end;

{ TPreviewThrottle }

constructor TPreviewThrottle.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHandlers := TDictionary<TTrackBar, TNotifyEvent>.Create;
  FPending := TList<TTrackBar>.Create;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 30;
  FTimer.OnTimer := Tick;
end;

destructor TPreviewThrottle.Destroy;
begin
  FTimer.Enabled := False;
  FreeAndNil(FPending);
  FreeAndNil(FHandlers);
  inherited;
end;

procedure TPreviewThrottle.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
  begin
    if AComponent = FPB then
      FPB := nil;
    if (AComponent is TTrackBar) and Assigned(FHandlers) then
    begin
      FHandlers.Remove(TTrackBar(AComponent));
      FPending.Remove(TTrackBar(AComponent));
    end;
  end;
end;

procedure TPreviewThrottle.Hook(Root: TWinControl; PB: TPaintBox);
begin
  if Assigned(PB) and (FPB <> PB) then
  begin
    FPB := PB;
    if Assigned(PB) then
      PB.FreeNotification(Self);
  end;
  HookIn(Root);
end;

procedure TPreviewThrottle.HookIn(Root: TWinControl);
var
  I: Integer;
  C: TControl;
  TB: TTrackBar;
  M: TNotifyEvent;
begin
  M := TrackChange;
  for I := 0 to Root.ControlCount - 1 do
  begin
    C := Root.Controls[I];
    if C is TTrackBar then
    begin
      TB := TTrackBar(C);
      // tylko suwaki z wlasna obsluga, i nie podpiete drugi raz
      if Assigned(TB.OnChange) and
         (TMethod(TB.OnChange).Data <> TMethod(M).Data) then
      begin
        FHandlers.AddOrSetValue(TB, TB.OnChange);
        TB.FreeNotification(Self);
        TB.OnChange := TrackChange;
      end;
    end
    else if C is TWinControl then
      HookIn(TWinControl(C));
  end;
end;

procedure TPreviewThrottle.TrackChange(Sender: TObject);
begin
  if (Sender is TTrackBar) and not FPending.Contains(TTrackBar(Sender)) then
    FPending.Add(TTrackBar(Sender));
  FTimer.Enabled := True;
end;

procedure TPreviewThrottle.Tick(Sender: TObject);
var
  List: TArray<TTrackBar>;
  TB: TTrackBar;
  H: TNotifyEvent;
begin
  FTimer.Enabled := False;
  List := FPending.ToArray;
  FPending.Clear;
  for TB in List do
    if FHandlers.TryGetValue(TB, H) and Assigned(H) then
      H(TB);
  // rysuj od razu, nie czekaj az Windows znajdzie czas
  if Assigned(FPB) then
    FPB.Update;
  // pozostale podglady okna (np. powiekszenie 100%, okna bez FitPreviewToDialog)
  if (Owner is TWinControl) and TWinControl(Owner).HandleAllocated then
    RedrawWindow(TWinControl(Owner).Handle, nil, 0, RDW_UPDATENOW or RDW_ALLCHILDREN);
end;

procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);
var
  I: Integer;
  T: TPreviewThrottle;
begin
  T := nil;
  for I := 0 to Dlg.ComponentCount - 1 do
    if Dlg.Components[I] is TPreviewThrottle then
    begin
      T := TPreviewThrottle(Dlg.Components[I]);
      Break;
    end;
  if T = nil then
    T := TPreviewThrottle.Create(Dlg);
  T.Hook(Dlg, PB);
end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer);
var
  ParentCtrl: TWinControl;
begin
  if Dlg is TFotoForm then
  begin
    ParentCtrl := TFotoForm(Dlg).ContentParent;
    if ParentCtrl.ControlCount = 0 then
      ParentCtrl := Dlg;
  end else
    ParentCtrl := Dlg;
  FitPreviewToDialog(Dlg, ParentCtrl, PB, ImgW, ImgH);
end;

procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer);
var
  Scale: Double;
  PW, PH, Delta, I, MaxBottom, Gap: Integer;
  C: TControl;
begin
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  if Host = nil then Exit;

  Dlg.DoubleBuffered := True;
  // Podglad nieprzezroczysty: Invalidate bez wymazywania tla - inaczej panel
  // tresci (ParentBackground) rysuje tlo formy prosto na ekranie przed
  // buforowanym malowaniem i podglad miga przy ruchu suwakiem
  // (TWinControl.WMEraseBkgnd). Kazdy pboxPreviewPaint zaczyna od
  // FillRect(ClientRect), wiec zamalowuje caly obszar; jak w fMain.pas:2751.
  PB.ControlStyle := PB.ControlStyle + [csOpaque];
  HookPreviewThrottle(Dlg, PB);

  if Dlg is TFotoForm then
    Gap := TFotoForm(Dlg).TitleBarGap
  else
    Gap := 0;

  Scale := Min(400.0 / ImgW, 400.0 / ImgH);
  if Scale > 1.0 then Scale := 1.0;
  PW := Max(1, Round(ImgW * Scale));
  PH := Max(1, Round(ImgH * Scale));

  Delta := PH - PB.Height;
  PB.Width := PW;
  PB.Height := PH;

  if PW < Host.Width - 30 then
    PB.Left := (Host.Width - PW) div 2
  else
    PB.Left := 15;

  MaxBottom := PB.Top + PH;

  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if C = PB then Continue;
    if C.Top > PB.Top + (PB.Height - Delta) then
      C.Top := C.Top + Delta;
    if C.Top + C.Height > MaxBottom then
      MaxBottom := C.Top + C.Height;
  end;

  Dlg.ClientHeight := MaxBottom + 10 + Gap;
end;

procedure PlaceZoom2Check(Dlg: TFotoForm; Chk: TCheckBox; PB: TPaintBox);
begin
  Dlg.Canvas.Font.Assign(Chk.Font);
  Chk.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
  Chk.Width := Dlg.Canvas.TextWidth(Chk.Caption)
    + GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap * 2;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Chk.Left := PB.Left;
  Chk.Top := PB.Top + PB.Height + Dlg.RowGap;
end;

procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; Src: TBitmap;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer);
begin
  if Src <> nil then
    ToggleZoom2(Chk, PB, Src.Width, Src.Height, ZoomX, ZoomY, ZoomW, ZoomH);
end;

procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; SrcW, SrcH: Integer;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer);
var
  F, CX, CY: Integer;
begin
  CX := ZoomX + ZoomW div 2;
  CY := ZoomY + ZoomH div 2;
  if Chk.Checked then F := 2 else F := 1;
  ZoomW := Max(1, PB.Width div F);
  ZoomH := Max(1, PB.Height div F);
  ZoomX := EnsureRange(CX - ZoomW div 2, 0, Max(0, SrcW - ZoomW));
  ZoomY := EnsureRange(CY - ZoomH div 2, 0, Max(0, SrcH - ZoomH));
end;

procedure DrawZoomBitmap(C: TCanvas; Bmp: TBitmap; SrcW, SrcH: Integer;
  Zoom2: Boolean);
begin
  if Bmp = nil then Exit;
  if not Zoom2 then
    C.Draw(0, 0, Bmp)
  else
  begin
    SetStretchBltMode(C.Handle, COLORONCOLOR);
    StretchBlt(C.Handle, 0, 0, SrcW * 2, SrcH * 2,
      Bmp.Canvas.Handle, 0, 0, SrcW, SrcH, SRCCOPY);
  end;
end;

function MinControlColumnW(Dlg: TFotoForm; const Lbls: array of TLabel): Integer;
var
  I: Integer;
begin
  Result := SliderColumnW(Dlg);
  // etykiety pod para podgladow sie nie lamia (jeszcze nie PlaceSliderColumn)
  for I := Low(Lbls) to High(Lbls) do
    Result := Max(Result, Lbls[I].Width);
end;

initialization

finalization
  FreeAndNil(gClipBuf);

end.
