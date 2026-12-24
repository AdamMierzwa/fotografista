unit frmAutochromeDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar, uAutochrome;

type
  TAutochromeDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblLook: TLabel;
    cbLook: TComboBox;
    lblColour: TLabel;
    tbColour: TTrackBar;
    lblColourVal: TLabel;
    lblSize: TLabel;
    tbSize: TTrackBar;
    lblSizeVal: TLabel;
    lblGrain: TLabel;
    tbGrain: TTrackBar;
    lblGrainVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure SettingChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FNavW, FNavH: Integer;
    FZoomW, FZoomH: Integer;
    FZoomX, FZoomY: Integer;
    FZoomBmp: TBitmap;
    FZoomTimer: TTimer;
    FZoomDirty: Boolean;
    FSeed: Cardinal;       // wzor ziarna staly w oknie: podglad = wynik
    FEngine: TAutochrome;  // analiza calego obrazu, raz na otwarcie okna
    function Params: TAutochromeParams;
    procedure ShowValues;
    procedure FitLookList;
    procedure ApplyPreview;
    procedure ApplyFull;
    procedure RenderFragment;
    procedure RebuildZoom(X, Y: Integer);
    procedure ZoomTimerTick(Sender: TObject);
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
  public
    procedure RefitButtons; override;
  end;

function ShowAutochromeDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Nazwa odmiany (pozycja listy w oknie i parametr makra); '' poza zakresem.
function AutochromeLookName(Index: Integer): string;

implementation

uses
  uMacros, uI18n, uEffectScale;

{$R *.dfm}

const
  // pozycje listy odmian, kolejnosc jak cLook... w uAutochrome; zapisane
  // w makrach - nowe tylko na koncu
  cAutochromeLooks: array[0..3] of string = (
    'Well preserved',
    'Pink cast',
    'Greenish cast',
    'Blue shadows');

function AutochromeLookName(Index: Integer): string;
begin
  if (Index < Low(cAutochromeLooks)) or (Index > High(cAutochromeLooks)) then
    Result := ''
  else
    Result := T(cAutochromeLooks[Index]);
end;

function ShowAutochromeDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TAutochromeDlg;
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
    Dlg := TAutochromeDlg.Create(Application);
    Dlg.FSourceBmp := Bitmap;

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

    // Podgląd 100%: te same wymiary co nawigator (orientacja zdjęcia,
    // dłuższy bok 400 px). Fragment = 1:1 pikseli oryginału.
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);

    // Początkowy środek podglądu = środek obrazu.
    Dlg.FZoomX := (Bitmap.Width - pw) div 2;
    Dlg.FZoomY := (Bitmap.Height - ph) div 2;

    // Tylko wymiary podglądów; położenie wszystkiego liczy RefitButtons
    // (LayoutDualPreview) przy pokazaniu okna, zmianie czcionki i języka.
    Dlg.pboxPreview.Width := pw;
    Dlg.pboxPreview.Height := ph;
    Dlg.pboxZoom.Width := Dlg.FZoomW;
    Dlg.pboxZoom.Height := Dlg.FZoomH;

    Screen.Cursor := crHourGlass;
    try
      Dlg.FEngine.Analyse(Bitmap);
      Dlg.ApplyPreview;
    finally
      Screen.Cursor := crDefault;
    end;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'AUTOCHROME';
      gMacroPending.Params := IntToStr(Dlg.cbLook.ItemIndex) + '|' +
        IntToStr(Dlg.tbColour.Position) + '|' +
        IntToStr(Dlg.tbSize.Position) + '|' +
        IntToStr(Dlg.tbGrain.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TAutochromeDlg }

// Układ wg reguły okien z dwoma podglądami (2026-12-19, wzór Relief): lista
// odmian nad suwakami; przy zdjęciu poziomym pod podglądami, inaczej kolumna
// z lewej i podglądy z prawej. Przed Show…Dlg podglądy nie mają wymiarów
// - wtedy tylko para OK/Anuluj (inherited).
procedure TAutochromeDlg.RefitButtons;
begin
  inherited;
  FitLookList;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblColour, lblSize, lblGrain],
    [tbColour, tbSize, tbGrain],
    [lblColourVal, lblSizeVal, lblGrainVal],
    btnOK, btnCancel, [DualCell(lblLook, cbLook)], 1);
end;

// Lista zaraz za napisem, szerokosc z najdluzszej nazwy we wszystkich
// jezykach - okno nie zmienia sie po przelaczeniu jezyka (wzor frmReliefDlg).
procedure TAutochromeDlg.FitLookList;
var
  I, MaxW: Integer;
  S: string;
begin
  Canvas.Font := cbLook.Font;
  MaxW := 0;
  for I := Low(cAutochromeLooks) to High(cAutochromeLooks) do
    for S in TAllLanguages(cAutochromeLooks[I]) do
      MaxW := Max(MaxW, Canvas.TextWidth(S));
  cbLook.Left := lblLook.Left + lblLook.Width + CtrlGap;
  cbLook.Width := MaxW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 2;
end;

procedure TAutochromeDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  // Bufor ekranu formy — bez tego podglądy (TPaintBox) migoczą przy każdej zmianie.
  DoubleBuffered := True;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  FEngine := TAutochrome.Create;
  FSeed := NewAutochromeSeed;
  for I := Low(cAutochromeLooks) to High(cAutochromeLooks) do
    cbLook.Items.Add(AutochromeLookName(I));
  cbLook.ItemIndex := 0;
  ShowValues;
end;

procedure TAutochromeDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  FEngine.Free;
end;

function TAutochromeDlg.Params: TAutochromeParams;
begin
  Result.Look := cbLook.ItemIndex;
  Result.Colour := tbColour.Position;
  Result.GrainSize := tbSize.Position;
  Result.Grain := tbGrain.Position;
  Result.Seed := FSeed;
end;

procedure TAutochromeDlg.ShowValues;
begin
  lblColourVal.Caption := IntToStr(tbColour.Position);
  lblSizeVal.Caption := IntToStr(tbSize.Position);
  lblGrainVal.Caption := IntToStr(tbGrain.Position);
end;

// Wspolna obsluga listy i suwakow
procedure TAutochromeDlg.SettingChange(Sender: TObject);
begin
  ShowValues;
  ApplyPreview;
end;

// Caly obraz w zmniejszeniu: barwy i jasnosc z analizy calego zdjecia, ziarno
// oslabione jak przy pomniejszaniu (TAutochrome.Render).
procedure TAutochromeDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) or (FSourceBmp = nil) then Exit;
  FEngine.Render(FOriginalPreview, FWorkingPreview, 0, 0, Params);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TAutochromeDlg.ApplyFull;
begin
  FEngine.Apply(FSourceBmp, Params);
end;

procedure TAutochromeDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
    if (FSourceBmp <> nil) and (FZoomW > 0) and (FZoomH > 0) then
    begin
      // Ramka obszaru podglądu 100%.
      R := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(R);
      Pen.Color := clWhite;
      FrameRect(Rect(R.Left - 1, R.Top - 1, R.Right + 1, R.Bottom + 1));
      Pen.Width := 1;
      Brush.Style := bsSolid;
    end;
  end;
end;

// Pozycja ramki podglądu 100% w pikselach nawigatora (proporcje miniaturki).
function TAutochromeDlg.CursorRect: TRect;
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

// Odświeża tylko obszar objęty aRect (współrzędne nawigatora).
procedure TAutochromeDlg.InvalidateNavRect(aRect: TRect);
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

procedure TAutochromeDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
  R, C, UR: TRect;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  MaxX := FSourceBmp.Width - FZoomW;
  MaxY := FSourceBmp.Height - FZoomH;
  if MaxX < 0 then MaxX := 0;
  if MaxY < 0 then MaxY := 0;
  if X < 0 then X := 0;
  if Y < 0 then Y := 0;
  if X > MaxX then X := MaxX;
  if Y > MaxY then Y := MaxY;
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  R := CursorRect;   // stara pozycja ramki
  FZoomX := X;
  FZoomY := Y;
  // Ramka rusza się natychmiast (tanie). Ciężki render 100% idzie przez
  // FZoomTimer, żeby szybki ruch myszy nie odpalał przeliczenia na każdy piksel.
  C := CursorRect;
  UR := Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom));
  InvalidateNavRect(UR);
  FZoomDirty := True;
  if (FZoomTimer <> nil) and (not FZoomTimer.Enabled) then
    FZoomTimer.Enabled := True;
end;

// Podgląd 100% — mapy i zakres jasności pochodzą z analizy całego obrazu,
// a ziarno zależy od położenia piksela i FSeed, więc fragment jest identyczny
// z tym samym miejscem w wyniku.
procedure TAutochromeDlg.RenderFragment;
var
  X0, Y0, X1, Y1, CW, CH: Integer;
  Fragment: TBitmap;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  X0 := FZoomX;
  if X0 < 0 then X0 := 0;
  Y0 := FZoomY;
  if Y0 < 0 then Y0 := 0;
  X1 := FZoomX + FZoomW;
  if X1 > FSourceBmp.Width then X1 := FSourceBmp.Width;
  Y1 := FZoomY + FZoomH;
  if Y1 > FSourceBmp.Height then Y1 := FSourceBmp.Height;
  CW := X1 - X0;
  CH := Y1 - Y0;
  if (CW <= 0) or (CH <= 0) then Exit;
  Fragment := TBitmap.Create;
  try
    Fragment.PixelFormat := pf24bit;
    Fragment.SetSize(CW, CH);
    FEngine.Render(FSourceBmp, Fragment, X0, Y0, Params);
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, CW, CH), Fragment.Canvas,
      Rect(0, 0, CW, CH));
  finally
    Fragment.Free;
  end;
  FZoomDirty := False;
end;

procedure TAutochromeDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty and (FZoomBmp <> nil) then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

procedure TAutochromeDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  // X, Y w pikselach pboxPreview => mapa do pikseli oryginału.
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  // Środek kursora = środek podglądu 100%.
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TAutochromeDlg.pboxZoomPaint(Sender: TObject);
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
procedure TAutochromeDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
