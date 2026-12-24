unit frmPoissonDlg;

// Raster Poissona (uPoissonStipple.DoPoissonDots).
// Okno 100% liczone w watku roboczym (TPoissonWorker). Interfejs nie czeka na wynik.
// Lewy podglad: liczony w tle na zdjeciu do Full HD i pomniejszany (TNavBackground, uPreviewFit).
// Okno 100%: fragment obrazu 1:1 z pelna srednica kropki.
// Wynik na pelnym obrazie przy OK liczony w watku TPoissonFullWorker (anulowanie przez Terminated).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uPreviewFit;

type
  // Watek roboczy: liczy fragment 100% (Zoom). Wejscie i wyjscie to ta sama bitmapa.
  TPoissonWorker = class(TThread)
  private
    FZoomDiamPx: Double;
    FBright: Integer;
  public
    Zoom: TBitmap;
    constructor Create(AZoom: TBitmap; AZoomDiamPx: Double; ABright: Integer);
    destructor Destroy; override;
    procedure Execute; override;
  end;

  // Watek roboczy pelnego przebiegu (OK). Pracuje na wlasnej kopii obrazu;
  // przerwanie przez Terminated sprawdzane w petlach algorytmu.
  TPoissonFullWorker = class(TThread)
  private
    FSize, FBright: Integer;
  public
    Bmp: TBitmap;             // kopia robocza (pf24bit); po zakonczeniu wynik
    Cancelled: Boolean;       // True gdy przerwano (wynik niepelny)
    constructor Create(ASource: TBitmap; ASize, ABright: Integer);
    destructor Destroy; override;
    procedure Execute; override;
  end;

  TPoissonDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblSize: TLabel;
    tbSize: TTrackBar;
    lblSizeVal: TLabel;
    lblBright: TLabel;
    tbBright: TTrackBar;
    lblBrightVal: TLabel;
    lblStatus: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure tbParamChange(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;  // nawigator: caly obraz 400 px (wejscie)
    FWorkingPreview: TBitmap;   // nawigator: wynik
    FZoomBmp: TBitmap;          // okno 100%: fragment wyniku
    FNavSrc: TBitmap;           // zdjecie do lewego podgladu (CreateNavWorkBitmap)
    FNavTimer: TTimer;          // lewy podglad liczony po zatrzymaniu suwaka
    FNavBg: TNavBackground;     // liczenie lewego podgladu w tle
    FSrcCopy: TBitmap;          // pelny obraz (pf24bit) do fragmentu 100%
    FSourceBmp: TBitmap;
    FSize: Integer;             // dziesiate % krotszego boku (1..20)
    FBright: Integer;            // 50..200, 100 = tony jak na zdjeciu
    FNavW, FNavH: Integer;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    FWorker: TPoissonWorker;    // nil = brak zadania w toku (podglad)
    FFullWorker: TPoissonFullWorker;  // nil = brak pelnego przebiegu w toku
    FFullSW: TStopwatch;        // czas pelnego przebiegu
    FFullElapsed: Double;
    FTimer: TTimer;             // sprawdza koniec zadania (co 30 ms)
    FPending: Boolean;          // parametry zmienily sie w trakcie zadania
    procedure StartWork;
    procedure RebuildNav;
    procedure NavTimerTick(Sender: TObject);
    procedure NavDone(Work: TBitmap);
    procedure WorkerTick(Sender: TObject);
    procedure RebuildZoom(X, Y: Integer);
    function CursorRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowPoissonDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uPoissonStipple, uI18n, uMacros, uEffectScale;

{$R *.dfm}

const
  // minimalna srednica kropki lewego podgladu, w pikselach kopii do Full HD
  // (po pomniejszeniu mniej niz piksel; drobniejsze licza sie bardzo dlugo)
  NavMinDiamPx = 2.0;

{ TPoissonWorker }

constructor TPoissonWorker.Create(AZoom: TBitmap; AZoomDiamPx: Double; ABright: Integer);
begin
  inherited Create(True);   // watek wstrzymany; Start wywoluje StartWork po przypisaniu do FWorker
  Zoom := AZoom;
  FZoomDiamPx := AZoomDiamPx;
  FBright := ABright;
end;

destructor TPoissonWorker.Destroy;
begin
  Zoom.Free;
  inherited;
end;

// Watek nie wywoluje metod VCL (Canvas, Invalidate). Tylko DoPoissonDotsPx na wlasnych bitmapach.
procedure TPoissonWorker.Execute;
begin
  DoPoissonDotsPx(Zoom, FZoomDiamPx, FBright);
end;

{ TPoissonFullWorker }

constructor TPoissonFullWorker.Create(ASource: TBitmap; ASize, ABright: Integer);
begin
  inherited Create(True);
  Bmp := TBitmap.Create;
  Bmp.PixelFormat := pf24bit;
  Bmp.Assign(ASource);
  FSize := ASize;
  FBright := ABright;
end;

destructor TPoissonFullWorker.Destroy;
begin
  Bmp.Free;
  inherited;
end;

// Pelny przebieg na kopii obrazu; anulowanie przez Terminated sprawdzane w petlach.
procedure TPoissonFullWorker.Execute;
begin
  DoPoissonDots(Bmp, FSize, FBright,
    function: Boolean
    begin
      Result := Terminated;
    end);
  Cancelled := Terminated;
end;

{ Okno dialogu }

function ShowPoissonDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TPoissonDlg;
  Scale: Double;
  pw, ph: Integer;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  gMacroPending.Code := '';
  Dlg := TPoissonDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;

    Dlg.FSrcCopy := TBitmap.Create;
    Dlg.FSrcCopy.PixelFormat := pf24bit;
    Dlg.FSrcCopy.Assign(Bitmap);

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;

    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(pw, ph);
    Dlg.FOriginalPreview.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(pw, ph);

    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomX := (Bitmap.Width - pw) div 2;
    Dlg.FZoomY := (Bitmap.Height - ph) div 2;

    // Tylko wymiary podgladow; polozenie wszystkiego liczy RefitButtons
    // (LayoutDualPreview) przy pokazaniu okna, zmianie czcionki i jezyka.
    Dlg.pboxPreview.Width := pw;
    Dlg.pboxPreview.Height := ph;
    Dlg.pboxZoom.Width := Dlg.FZoomW;
    Dlg.pboxZoom.Height := Dlg.FZoomH;

    Dlg.FSize := Dlg.tbSize.Position;
    Dlg.FBright := Dlg.tbBright.Position;
    Dlg.FWorkingPreview.Assign(Dlg.FOriginalPreview);  // widok startowy do czasu wyniku watku
    Dlg.FNavSrc := CreateNavWorkBitmap(Bitmap);
    Dlg.StartWork;
    Dlg.RebuildNav;   // przy otwarciu od razu, bez czekania na zegar

    if Dlg.ShowModal = mrOk then
    begin
      ElapsedSec := Dlg.FFullElapsed;
      // krok makra: rozmiar (dziesiate % krotszego boku) | jasnosc.
      // Nowy kod: dawne makra POISSON licza po staremu (DoPoissonStipple)
      gMacroPending.Code := 'POISSON2';
      gMacroPending.Params := IntToStr(Dlg.FSize) + '|' + IntToStr(Dlg.FBright);
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TPoissonDlg }

// Uklad wg reguly okien z dwoma podgladami (2026-12-19): przy zdjeciu
// poziomym suwaki i kontrolki dodatkowe pod podgladami, inaczej kolumna
// z lewej i podglady z prawej. Przed pokazaniem okna podglady nie maja
// wymiarow - wtedy tylko para OK/Anuluj (inherited).
procedure TPoissonDlg.RefitButtons;
begin
  inherited;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblSize, lblBright],
    [tbSize, tbBright],
    [lblSizeVal, lblBrightVal],
    btnOK, btnCancel, [DualCell(nil, lblStatus)], 0);
end;

procedure TPoissonDlg.FormCreate(Sender: TObject);
begin
  DoubleBuffered := True;
  lblStatus.Caption := '';
  btnOK.ModalResult := mrNone;
  btnOK.OnClick := btnOKClick;
  btnCancel.ModalResult := mrNone;
  btnCancel.OnClick := btnCancelClick;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 30;
  FTimer.OnTimer := WorkerTick;
  FNavTimer := TTimer.Create(Self);
  FNavTimer.Enabled := False;
  FNavTimer.Interval := cNavDelayMs;
  FNavTimer.OnTimer := NavTimerTick;
  FNavBg := TNavBackground.Create(Self);
  FNavBg.OnDone := NavDone;
  tbSize.Position := 2;
  tbBright.Position := 100;
  tbParamChange(Sender);
end;

procedure TPoissonDlg.FormDestroy(Sender: TObject);
begin
  // Podglad konczy sie sam (krotki); pelny przebieg przerywamy (Terminated sprawdzane w petlach).
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FWorker.Free;
    FWorker := nil;
  end;
  if FFullWorker <> nil then
  begin
    FFullWorker.Terminate;
    FFullWorker.WaitFor;
    FFullWorker.Free;
    FFullWorker := nil;
  end;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  FNavSrc.Free;
  FSrcCopy.Free;
end;

procedure TPoissonDlg.tbParamChange(Sender: TObject);
begin
  lblSizeVal.Caption := FormatFloat('0.0', tbSize.Position / 10.0) + '%';
  lblBrightVal.Caption := IntToStr(tbBright.Position);
  FSize := tbSize.Position;
  FBright := tbBright.Position;
  if FSourceBmp = nil then Exit;
  StartWork;
  // Podglad 100% na zywo; lewy po zatrzymaniu suwaka (restart zegara), do tego
  // czasu zostaje poprzedni gotowy obraz - bez migotania.
  FNavTimer.Enabled := False;
  FNavTimer.Enabled := True;
end;

procedure TPoissonDlg.NavTimerTick(Sender: TObject);
begin
  RebuildNav;
end;

// Lewy podglad: ten sam efekt z tymi samymi ustawieniami na zdjeciu do Full HD,
// liczony w tle (TNavBackground), zeby okno reagowalo na slabszym komputerze.
procedure TPoissonDlg.RebuildNav;
var
  Diam: Double;
  Bright: Integer;
begin
  FNavTimer.Enabled := False;
  if (FNavSrc = nil) or (FWorkingPreview = nil) or (FFullWorker <> nil) then Exit;
  Diam := Max(NavMinDiamPx, FSize / 1000.0 * EffectMinSide(FNavSrc.Width, FNavSrc.Height));
  Bright := FBright;
  FNavBg.Start(FNavSrc,
    procedure(Work: TBitmap; const Cancelled: TFunc<Boolean>)
    begin
      DoPoissonDotsPx(Work, Diam, Bright, Cancelled);
    end);
end;

// Wynik z tla (watek glowny): pomniejszenie do okienka.
procedure TPoissonDlg.NavDone(Work: TBitmap);
begin
  ShrinkToPreview(Work, FWorkingPreview);
  // Poza zaznaczeniem oryginal (uEffectScale). Raz po przeliczeniu, nie przy
  // kazdym rysowaniu - powtarzane zmienialoby wtapiana krawedz.
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  pboxPreview.Invalidate;
end;

// Uruchamia zadanie w tle z aktualnymi parametrami. Gdy zadanie trwa, zapamietuje potrzebe ponownego liczenia.
procedure TPoissonDlg.StartWork;
var
  Crop: TBitmap;
begin
  if (FSourceBmp = nil) or (FWorkingPreview = nil) then Exit;
  if FWorker <> nil then
  begin
    FPending := True;
    Exit;
  end;
  FPending := False;

  // Bitmapy tworzone i kopiowane wylacznie w watku glownym (VCL nie jest bezpieczny w watku).
  Crop := TBitmap.Create;
  Crop.PixelFormat := pf24bit;
  Crop.SetSize(FZoomW, FZoomH);
  Crop.Canvas.CopyRect(Rect(0, 0, FZoomW, FZoomH), FSrcCopy.Canvas,
    Rect(FZoomX, FZoomY, FZoomX + FZoomW, FZoomY + FZoomH));

  // EffectMinSide, jak DoPoissonDots po OK: przy zaznaczeniu krotszy bok
  // calego zdjecia, nie wycinka - wczesniej podglad mial drobniejsze kropki
  // niz wynik (przeglad Neona, porcja 6)
  FWorker := TPoissonWorker.Create(Crop,
    FSize / 1000.0 * EffectMinSide(FSrcCopy.Width, FSrcCopy.Height),
    FBright);
  FWorker.Start;
  FTimer.Enabled := True;
end;

// Start pelnego przebiegu w tle (przycisk OK).
procedure TPoissonDlg.btnOKClick(Sender: TObject);
begin
  if FFullWorker <> nil then Exit;
  FSize := tbSize.Position;
  FBright := tbBright.Position;
  FNavTimer.Enabled := False;
  FNavBg.Cancel;   // lewy podglad juz niepotrzebny
  FFullWorker := TPoissonFullWorker.Create(FSourceBmp, FSize, FBright);
  btnOK.Enabled := False;
  btnCancel.Enabled := True;
  lblStatus.Caption := T('Processing...');
  FFullSW := TStopwatch.StartNew;
  FFullWorker.Start;
  FTimer.Enabled := True;
end;

// Anuluj: w trakcie pelnego przebiegu przerwij i zamknij; inaczej zamknij dialog.
procedure TPoissonDlg.btnCancelClick(Sender: TObject);
begin
  if FFullWorker <> nil then
    FFullWorker.Terminate;
  ModalResult := mrCancel;
end;

// Odbior wyniku w watku glownym, po zakonczeniu zadania.
procedure TPoissonDlg.WorkerTick(Sender: TObject);
var
  W: TPoissonWorker;
  F: TPoissonFullWorker;
  Failed: Boolean;
begin
  // Po ustawieniu ModalResult (anulowanie lub zamkniecie) nie zmieniamy juz wyniku.
  if ModalResult <> mrNone then Exit;

  // Pelny przebieg dominuje: po zakonczeniu zamyka dialog.
  if FFullWorker <> nil then
  begin
    if FFullWorker.Finished then
    begin
      F := FFullWorker;
      FFullWorker := nil;
      F.WaitFor;
      FFullElapsed := FFullSW.Elapsed.TotalSeconds;
      Failed := F.Cancelled;
      if not Failed then
        FSourceBmp.Assign(F.Bmp);
      F.Free;
      if Failed then
        ModalResult := mrCancel
      else
        ModalResult := mrOk;
      Exit;
    end;
  end;

  // Podglad.
  if FWorker <> nil then
  begin
    if FWorker.Finished then
    begin
      W := FWorker;
      FWorker := nil;
      W.WaitFor;
      FZoomBmp.Assign(W.Zoom);
      W.Free;
      pboxZoom.Invalidate;
      if FPending and (FFullWorker = nil) then StartWork;
    end;
  end;

  if (FWorker = nil) and (FFullWorker = nil) then
    FTimer.Enabled := False;
end;

// Okno 100%: ustawia pozycje fragmentu i zleca przeliczenie w tle.
procedure TPoissonDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
begin
  if (FZoomBmp = nil) or (FSrcCopy = nil) or (FSourceBmp = nil) then Exit;
  MaxX := Max(0, FSrcCopy.Width - FZoomW);
  MaxY := Max(0, FSrcCopy.Height - FZoomH);
  FZoomX := EnsureRange(X, 0, MaxX);
  FZoomY := EnsureRange(Y, 0, MaxY);
  StartWork;
  pboxPreview.Invalidate;
end;

function TPoissonDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FNavW / FSrcCopy.Width;
  Sy := FNavH / FSrcCopy.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FNavW, Round((FZoomX + FZoomW) * Sx));
  Result.Bottom := Min(FNavH, Round((FZoomY + FZoomH) * Sy));
end;

procedure TPoissonDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  ImgX := Round(X * FSrcCopy.Width / FNavW);
  ImgY := Round(Y * FSrcCopy.Height / FNavH);
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TPoissonDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
    if (FSrcCopy <> nil) and (FZoomW > 0) then
    begin
      R := CursorRect;
      Brush.Style := bsClear;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(R);
      Brush.Style := bsSolid;
    end;
  end;
end;

procedure TPoissonDlg.pboxZoomPaint(Sender: TObject);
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

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TPoissonDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSrcCopy, FZoomX, FZoomY, FZoomW, FZoomH);
  StartWork;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
