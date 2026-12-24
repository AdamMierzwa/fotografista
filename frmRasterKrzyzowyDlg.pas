unit frmRasterKrzyzowyDlg;

// Raster krzyzowy: dwa zestawy linii pod katami ustawianymi suwakami.
// Ton brany z komorki (Cell x Cell), linie liczone per piksel w ukladzie
// obroconym, wiec sa ciagle przez granice komorek. Krzyzyk = suma dwoch
// zestawow: piksel czarny, gdy trafia w ktorykolwiek z nich.
// Stary Crosshatch (frmCrosshatchDlg) pozostaje bez zmian.
// Okno liczy DoCrossRaster (2.0, krok RASTERKRZ2): ton ze sredniej komorki,
// cienie do pelnej czerni. DoRasterKrzyzowy zostaje dla makr z krokiem RASTERKRZ.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uPreviewFit;

type
  TRasterKrzyzowyDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblCell: TLabel;
    tbCell: TTrackBar;
    lblCellVal: TLabel;
    lblThick: TLabel;
    tbThick: TTrackBar;
    lblThickVal: TLabel;
    lblAngle1: TLabel;
    tbAngle1: TTrackBar;
    lblAngle1Val: TLabel;
    lblAngle2: TLabel;
    tbAngle2: TTrackBar;
    lblAngle2Val: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure tbCellChange(Sender: TObject);
    procedure tbThickChange(Sender: TObject);
    procedure tbAngleChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FMap: TBytes;            // jasnosc komorek (BuildToneMap)
    FMapCols: Integer;
    FMapCell: Integer;
    FPadX, FPadY: Integer;   // przesuniecie siatki mapy (uEffectScale)
    FZoomBmp: TBitmap;
    FNavSrc: TBitmap;        // zdjecie do lewego podgladu (CreateNavWorkBitmap)
    FNavTimer: TTimer;       // lewy podglad liczony po zatrzymaniu suwaka
    FCell: Integer;
    FThick: Integer;
    FThickRatio: Double;     // grubosc / komorka - trzymana przy zmianie komorki
    FThickSync: Boolean;     // grubosc ustawia tbCellChange, nie uzytkownik
    FAngle1: Integer;
    FAngle2: Integer;
    FNavW, FNavH: Integer;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    procedure ApplyPreview;
    procedure RebuildNav;
    procedure NavTimerTick(Sender: TObject);
    procedure ApplyFull;
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
    procedure RebuildZoom(X, Y: Integer);
    procedure RebuildZoomCache;
    procedure RenderFragment;
  public
    procedure RefitButtons; override;
  end;

function ShowRasterKrzyzowyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoCrossRaster(Bitmap: TBitmap; CellSize, MaxThick, Angle1, Angle2: Integer);
// Dawny sposob liczenia - tylko dla makr z krokiem RASTERKRZ.
procedure DoRasterKrzyzowy(Bitmap: TBitmap; CellSize, MaxThick, Angle1, Angle2: Integer);

implementation

uses
  uMacros, uI18n, uEffectScale;

{$R *.dfm}

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  RK_LEVELS = 16;   // poziomy tonalne (0 = biale, 15 = najciemniejsze)

type
  TRasterParams = record
    Cell: Integer;
    Thick: array[0..RK_LEVELS - 1] of Integer;
    C1, S1, C2, S2: Double;
  end;

// Parametry dla danego rozmiaru komorki, maksymalnej grubosci i dwoch katow.
// Grubosc poziomu lv = Round(lv * MaxThick / (RK_LEVELS - 1)), ograniczona do Cell.
function MakeRasterParams(CellSize, MaxThick, Angle1, Angle2: Integer): TRasterParams;
var
  lv: Integer;
begin
  Result.Cell := Max(1, CellSize);
  for lv := 0 to RK_LEVELS - 1 do
    Result.Thick[lv] := Min(Result.Cell, Round(lv * MaxThick / (RK_LEVELS - 1)));
  Result.C1 := Cos(DegToRad(Angle1));
  Result.S1 := Sin(DegToRad(Angle1));
  Result.C2 := Cos(DegToRad(Angle2));
  Result.S2 := Sin(DegToRad(Angle2));
end;

// Poziom tonalny z koloru komorki (jasne = 0, ciemne = RK_LEVELS - 1).
function ToneLevel(R, G, B: Byte): Integer;
var
  gray: Integer;
begin
  gray := (Integer(R) * 299 + Integer(G) * 587 + Integer(B) * 114) div 1000;
  Result := Trunc((255 - gray) * RK_LEVELS / 256);
  if Result < 0 then Result := 0;
  if Result > RK_LEVELS - 1 then Result := RK_LEVELS - 1;
end;

// Piksel globalny (gx, gy) jest czarny, gdy lezy na linii ktoregokolwiek zestawu.
// Linia zestawu: u = -gx*S + gy*C (normalna do kierunku linii), p = u mod Cell,
// czarny gdy p < grubosc. Tak liczone, ze linie ciagnie sie przez granice komorek.
function RasterBlack(const P: TRasterParams; gx, gy, lv: Integer): Boolean;
var
  t: Integer;
  u, ph: Double;
begin
  t := P.Thick[lv];
  if t <= 0 then
  begin
    Result := False;
    Exit;
  end;
  u := -gx * P.S1 + gy * P.C1;
  ph := u - P.Cell * Floor(u / P.Cell);
  Result := ph < t;
  if not Result then
  begin
    u := -gx * P.S2 + gy * P.C2;
    ph := u - P.Cell * Floor(u / P.Cell);
    Result := ph < t;
  end;
end;

// Pelne przetworzenie bitmapy. Ton z komorek (StretchDraw do cols x rows),
// piksele wyniku: 0 = czarny, 255 = bialy.
procedure DoRasterKrzyzowy(Bitmap: TBitmap; CellSize, MaxThick, Angle1, Angle2: Integer);
var
  GOX, GOY, GPX, GPY: Integer;
  Pad: TBitmap;
  W, H, cols, rows, X, Y, cx, cy: Integer;
  P: TRasterParams;
  small: TBitmap;
  smallLines: array of PRGBTripleArray;
  outLines: array of PRGBTripleArray;
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  P := MakeRasterParams(CellSize, MaxThick, Angle1, Angle2);
  // Sufit: czesciowa komorka przy krawedzi jest renderowana w calosci.
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  GOX := EffectOrgX(W);
  GOY := EffectOrgY(H);
  EffectGridPad(W, H, P.Cell, P.Cell, GPX, GPY);
  cols := (W + GPX + P.Cell - 1) div P.Cell;
  rows := (H + GPY + P.Cell - 1) div P.Cell;

  small := TBitmap.Create;
  try
    small.PixelFormat := pf24bit;
    small.SetSize(cols, rows);
    SetStretchBltMode(small.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(small.Canvas.Handle, 0, 0, nil);
    if (GPX > 0) or (GPY > 0) then
    begin
      Pad := EffectPadBitmap(Bitmap, GPX, GPY);
      try
        small.Canvas.StretchDraw(Rect(0, 0, cols, rows), Pad);
      finally
        Pad.Free;
      end;
    end
    else
      small.Canvas.StretchDraw(Rect(0, 0, cols, rows), Bitmap);

    SetLength(smallLines, rows);
    for Y := 0 to rows - 1 do
      smallLines[Y] := small.ScanLine[Y];

    SetLength(outLines, H);
    for Y := 0 to H - 1 do
      outLines[Y] := Bitmap.ScanLine[Y];

    for Y := 0 to H - 1 do
    begin
      cy := (Y + GPY) div P.Cell;
      for X := 0 to W - 1 do
      begin
        cx := (X + GPX) div P.Cell;
        if RasterBlack(P, X + GOX, Y + GOY, ToneLevel(smallLines[cy][cx].R,
          smallLines[cy][cx].G, smallLines[cy][cx].B)) then
          C := 0
        else
          C := 255;
        outLines[Y][X].R := C;
        outLines[Y][X].G := C;
        outLines[Y][X].B := C;
      end;
    end;
  finally
    small.Free;
  end;
end;

type
  TCrossParams = record
    Cell: Integer;
    Thick: array[0..255] of Double;   // grubosc linii dla jasnosci komorki
    C1, S1, C2, S2: Double;
  end;

// Dwa zestawy linii o grubosci t zostawiaja (1 - t/Cell)^2 bieli, stad
// pierwiastek: przy MaxThick = Cell krycie idzie za tonem zdjecia az do pelnej
// czerni. Najjasniejsze 6% zostaje biale, najciemniejsze 8% jest czarne.
function MakeCrossParams(CellSize, MaxThick, Angle1, Angle2: Integer): TCrossParams;
const
  cWhite = 0.06;
  cRange = 0.86;
  cMinInk = 0.02;
  cMinLine = 0.7;   // cienszy skos rwalby sie na siatce pikseli
var
  I: Integer;
  D, T: Double;
begin
  Result.Cell := Max(1, CellSize);
  for I := 0 to 255 do
  begin
    D := EnsureRange((1 - I / 255 - cWhite) / cRange, 0.0, 1.0);
    T := 0;
    if D > cMinInk then
    begin
      T := (1 - Sqrt(1 - D)) * MaxThick;
      if T < cMinLine then T := cMinLine;
      if T > Result.Cell then T := Result.Cell;
    end;
    Result.Thick[I] := T;
  end;
  Result.C1 := Cos(DegToRad(Angle1));
  Result.S1 := Sin(DegToRad(Angle1));
  Result.C2 := Cos(DegToRad(Angle2));
  Result.S2 := Sin(DegToRad(Angle2));
end;

// Piksel (gx, gy) calego zdjecia lezy na linii ktoregos zestawu.
function CrossBlack(const P: TCrossParams; gx, gy: Integer; Tone: Byte): Boolean;
var
  t, u: Double;
begin
  t := P.Thick[Tone];
  if t <= 0 then Exit(False);
  if t >= P.Cell then Exit(True);
  u := -gx * P.S1 + gy * P.C1;
  if u - P.Cell * Floor(u / P.Cell) < t then Exit(True);
  u := -gx * P.S2 + gy * P.C2;
  Result := u - P.Cell * Floor(u / P.Cell) < t;
end;

// Srednia jasnosc kazdej komorki. PadX/PadY - przesuniecie siatki wzgledem rogu
// bitmapy (EffectGridPad); komorki niepelne licza srednia z tego, co maja.
function BuildToneMap(Src: TBitmap; Cell, PadX, PadY: Integer; out Cols: Integer): TBytes;
var
  Tmp, B: TBitmap;
  Rows, X, Y, CY, I, Idx, W, H: Integer;
  Line: PRGBTripleArray;
  Sum, Cnt: TArray<Integer>;
begin
  W := Src.Width;
  H := Src.Height;
  Cols := (W + PadX + Cell - 1) div Cell;
  Rows := (H + PadY + Cell - 1) div Cell;
  SetLength(Result, Cols * Rows);
  SetLength(Sum, Cols);
  SetLength(Cnt, Cols);
  Tmp := nil;
  try
    B := Src;
    if Src.PixelFormat <> pf24bit then
    begin
      Tmp := TBitmap.Create;
      Tmp.Assign(Src);
      Tmp.PixelFormat := pf24bit;
      B := Tmp;
    end;
    for CY := 0 to Rows - 1 do
    begin
      for I := 0 to Cols - 1 do
      begin
        Sum[I] := 0;
        Cnt[I] := 0;
      end;
      for Y := Max(0, CY * Cell - PadY) to Min(H, (CY + 1) * Cell - PadY) - 1 do
      begin
        Line := B.ScanLine[Y];
        for X := 0 to W - 1 do
        begin
          Idx := (X + PadX) div Cell;
          Inc(Sum[Idx], (Line[X].R * 299 + Line[X].G * 587 + Line[X].B * 114) div 1000);
          Inc(Cnt[Idx]);
        end;
      end;
      for I := 0 to Cols - 1 do
        Result[CY * Cols + I] := (Sum[I] + Cnt[I] div 2) div Max(1, Cnt[I]);
    end;
  finally
    Tmp.Free;
  end;
end;

procedure DoCrossRaster(Bitmap: TBitmap; CellSize, MaxThick, Angle1, Angle2: Integer);
var
  P: TCrossParams;
  Map: TBytes;
  W, H, X, Y, Cols, RowIdx, GPX, GPY, GOX, GOY: Integer;
  Line: PRGBTripleArray;
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  P := MakeCrossParams(CellSize, MaxThick, Angle1, Angle2);
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  GOX := EffectOrgX(W);
  GOY := EffectOrgY(H);
  EffectGridPad(W, H, P.Cell, P.Cell, GPX, GPY);
  Map := BuildToneMap(Bitmap, P.Cell, GPX, GPY, Cols);
  for Y := 0 to H - 1 do
  begin
    Line := Bitmap.ScanLine[Y];
    RowIdx := ((Y + GPY) div P.Cell) * Cols;
    for X := 0 to W - 1 do
    begin
      if CrossBlack(P, X + GOX, Y + GOY, Map[RowIdx + (X + GPX) div P.Cell]) then
        C := 0
      else
        C := 255;
      Line[X].R := C;
      Line[X].G := C;
      Line[X].B := C;
    end;
  end;
end;

function ShowRasterKrzyzowyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TRasterKrzyzowyDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TRasterKrzyzowyDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;

    // Nawigator: caly obraz skalowany do 400 px.
    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;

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

    // Podglad 100%: wymiary jak nawigator, fragment 1:1 pikseli wyniku.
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

    Dlg.FCell := Dlg.tbCell.Position;
    Dlg.FThick := Dlg.tbThick.Position;
    Dlg.FAngle1 := Dlg.tbAngle1.Position;
    Dlg.FAngle2 := Dlg.tbAngle2.Position;
    Dlg.FNavSrc := CreateNavWorkBitmap(Bitmap);
    Dlg.ApplyPreview;
    Dlg.RebuildNav;   // przy otwarciu od razu, bez czekania na zegar

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'RASTERKRZ2';
      gMacroPending.Params := IntToStr(Dlg.FCell) + '|' + IntToStr(Dlg.FThick) + '|' +
        IntToStr(Dlg.FAngle1) + '|' + IntToStr(Dlg.FAngle2);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TRasterKrzyzowyDlg }

// Uklad wg reguly okien z dwoma podgladami (2026-12-19, wzor Raster
// punktowy): przy zdjeciu poziomym suwaki pod podgladami, inaczej kolumna
// z lewej i podglady z prawej. Przed ShowRasterKrzyzowyDlg podglady nie maja
// wymiarow - wtedy tylko para OK/Anuluj (inherited).
procedure TRasterKrzyzowyDlg.RefitButtons;
begin
  inherited;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblCell, lblThick, lblAngle1, lblAngle2],
    [tbCell, tbThick, tbAngle1, tbAngle2],
    [lblCellVal, lblThickVal, lblAngle1Val, lblAngle2Val],
    btnOK, btnCancel);
end;

procedure TRasterKrzyzowyDlg.FormCreate(Sender: TObject);
begin
  DoubleBuffered := True;
  FNavTimer := TTimer.Create(Self);
  FNavTimer.Enabled := False;
  FNavTimer.Interval := cNavDelayMs;
  FNavTimer.OnTimer := NavTimerTick;
  tbCell.Position := 8;
  tbThick.Position := 8;
  tbAngle1.Position := 45;
  tbAngle2.Position := 135;
  lblCellVal.Caption := IntToStr(tbCell.Position);
  lblThickVal.Caption := IntToStr(tbThick.Position);
  lblAngle1Val.Caption := IntToStr(tbAngle1.Position);
  lblAngle2Val.Caption := IntToStr(tbAngle2.Position);
  FCell := tbCell.Position;
  FThick := tbThick.Position;
  FThickRatio := FThick / FCell;
  FAngle1 := tbAngle1.Position;
  FAngle2 := tbAngle2.Position;
end;

procedure TRasterKrzyzowyDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  FNavSrc.Free;
end;

procedure TRasterKrzyzowyDlg.tbCellChange(Sender: TObject);
begin
  lblCellVal.Caption := IntToStr(tbCell.Position);
  FCell := tbCell.Position;
  if FSourceBmp = nil then Exit;
  // Grubosc idzie za komorka: obraz zostaje tak samo ciemny.
  FThickSync := True;
  try
    tbThick.Position := Round(FCell * FThickRatio);
  finally
    FThickSync := False;
  end;
  ApplyPreview;
end;

procedure TRasterKrzyzowyDlg.tbThickChange(Sender: TObject);
begin
  lblThickVal.Caption := IntToStr(tbThick.Position);
  FThick := tbThick.Position;
  if FThickSync or (FSourceBmp = nil) then Exit;
  FThickRatio := FThick / FCell;
  ApplyPreview;
end;

procedure TRasterKrzyzowyDlg.tbAngleChange(Sender: TObject);
begin
  lblAngle1Val.Caption := IntToStr(tbAngle1.Position);
  lblAngle2Val.Caption := IntToStr(tbAngle2.Position);
  FAngle1 := tbAngle1.Position;
  FAngle2 := tbAngle2.Position;
  if FSourceBmp = nil then Exit;
  ApplyPreview;
end;

procedure TRasterKrzyzowyDlg.ApplyPreview;
begin
  if FSourceBmp = nil then Exit;
  RebuildZoomCache;
  RenderFragment;
  pboxZoom.Invalidate;
  // Podglad 100% na zywo; lewy po zatrzymaniu suwaka (restart zegara), do tego
  // czasu zostaje poprzedni gotowy obraz - bez migotania.
  FNavTimer.Enabled := False;
  FNavTimer.Enabled := True;
end;

procedure TRasterKrzyzowyDlg.NavTimerTick(Sender: TObject);
begin
  RebuildNav;
end;

// Lewy podglad: ten sam efekt z tymi samymi ustawieniami na zdjeciu do Full HD,
// gotowy obraz pomniejszony do okienka.
procedure TRasterKrzyzowyDlg.RebuildNav;
var
  Work: TBitmap;
begin
  FNavTimer.Enabled := False;
  if (FNavSrc = nil) or (FWorkingPreview = nil) then Exit;
  Work := TBitmap.Create;
  try
    Work.Assign(FNavSrc);
    DoCrossRaster(Work, FCell, FThick, FAngle1, FAngle2);
    ShrinkToPreview(Work, FWorkingPreview);
  finally
    Work.Free;
  end;
  // Poza zaznaczeniem oryginal (uEffectScale). Raz po przeliczeniu, nie przy
  // kazdym rysowaniu - powtarzane zmienialoby wtapiana krawedz.
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  pboxPreview.Invalidate;
end;

procedure TRasterKrzyzowyDlg.ApplyFull;
begin
  DoCrossRaster(FSourceBmp, FCell, FThick, FAngle1, FAngle2);
end;

// Pozycja ramki podgladu 100% w pikselach nawigatora.
function TRasterKrzyzowyDlg.CursorRect: TRect;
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

procedure TRasterKrzyzowyDlg.InvalidateNavRect(aRect: TRect);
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

procedure TRasterKrzyzowyDlg.RebuildZoom(X, Y: Integer);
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
  R := CursorRect;
  FZoomX := X;
  FZoomY := Y;
  RenderFragment;
  C := CursorRect;
  UR := Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom));
  InvalidateNavRect(UR);
  pboxZoom.Invalidate;
end;

// Mapa tonu (srednie komorek) przebudowywana tylko przy zmianie rozmiaru
// komorki. Kreski liczone sa w RenderFragment z katow i grubosci.
procedure TRasterKrzyzowyDlg.RebuildZoomCache;
begin
  if FSourceBmp = nil then Exit;
  if (FMap <> nil) and (FMapCell = FCell) then Exit;
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  EffectGridPad(FSourceBmp.Width, FSourceBmp.Height, FCell, FCell, FPadX, FPadY);
  FMap := BuildToneMap(FSourceBmp, FCell, FPadX, FPadY, FMapCols);
  FMapCell := FCell;
end;

// Fragment FZoomBmp (1:1) z offsetem FZoomX/FZoomY w obrazie wynikowym.
// Poza obrazem - bialo. Wspolrzedne globalne, wiec linie zgadzaja sie z pelnym wynikiem.
procedure TRasterKrzyzowyDlg.RenderFragment;
var
  P: TCrossParams;
  X, Y, gx, gy, OrgX, OrgY: Integer;
  C: Byte;
  Line: PRGBTripleArray;
begin
  if (FZoomBmp = nil) or (FMap = nil) or (FSourceBmp = nil) then Exit;
  P := MakeCrossParams(FCell, FThick, FAngle1, FAngle2);
  OrgX := EffectOrgX(FSourceBmp.Width);
  OrgY := EffectOrgY(FSourceBmp.Height);
  for Y := 0 to FZoomBmp.Height - 1 do
  begin
    Line := FZoomBmp.ScanLine[Y];
    gy := FZoomY + Y;
    for X := 0 to FZoomBmp.Width - 1 do
    begin
      gx := FZoomX + X;
      C := 255;
      if (gx >= 0) and (gx < FSourceBmp.Width) and (gy >= 0) and (gy < FSourceBmp.Height) then
        if CrossBlack(P, gx + OrgX, gy + OrgY,
          FMap[((gy + FPadY) div P.Cell) * FMapCols + (gx + FPadX) div P.Cell]) then
          C := 0;
      Line[X].R := C;
      Line[X].G := C;
      Line[X].B := C;
    end;
  end;
end;

procedure TRasterKrzyzowyDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TRasterKrzyzowyDlg.pboxZoomPaint(Sender: TObject);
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

procedure TRasterKrzyzowyDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
    if (FSourceBmp <> nil) and (FZoomW > 0) and (FZoomH > 0) then
    begin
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

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TRasterKrzyzowyDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
