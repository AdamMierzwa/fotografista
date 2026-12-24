unit frmEngravingDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uPreviewFit;

type
  TEngravingTileMap = array of array of Byte;

  TEngravingDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblAngle: TLabel;
    tbAngle: TTrackBar;
    lblAngleVal: TLabel;
    lblCell: TLabel;
    tbCell: TTrackBar;
    lblCellVal: TLabel;
    lblThick: TLabel;
    tbThick: TTrackBar;
    lblThickVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure tbAngleChange(Sender: TObject);
    procedure tbCellChange(Sender: TObject);
    procedure tbThickChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FMapBmp: TBitmap;
    FZoomBmp: TBitmap;
    FNavSrc: TBitmap;        // zdjecie do lewego podgladu (CreateNavWorkBitmap)
    FNavTimer: TTimer;       // lewy podglad liczony po zatrzymaniu suwaka
    FTiles: TEngravingTileMap;
    FTileSize: Integer;
    FPadX, FPadY: Integer;   // przesuniecie siatki mapy (uEffectScale)
    FAngleSize: Integer;
    FThickSize: Integer;
    FSize: Integer;
    FAngle: Integer;
    FThick: Integer;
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

function ShowEngravingDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoEngraving(Bitmap: TBitmap; Angle, CellSize, MaxThick: Integer);

implementation

uses
  uMacros, uEffectScale;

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

// Ryt grawerski (p_EngravingCore + p_ApplyTiles z image_fx_effects.hws:488).
// Buduje N=SIZE kafli SIZE×SIZE — kreski pod kątem angle, grubość =
// Int(lv*max_thick/Max(1,N-1)). 0 = czarny, 255 = biały. Wspólne dla
// DoEngraving (miniaturka / pełny obraz) i cache podglądu 100%.
procedure BuildEngravingTiles(Angle, CellSize, MaxThick: Integer; out SIZE: Integer;
  out tiles: TEngravingTileMap);
var
  N, lv, ti, tj, phase, raw, thickness: Integer;
  alpha, sin_a, cos_a: Double;
begin
  SIZE := CellSize;
  if SIZE < 4 then SIZE := 4;
  // gorne granice jak suwaki w ShowEngravingDlg; kafle SIZE^3 bajtow (16 MB)
  if SIZE > 256 then SIZE := 256;
  N := SIZE;
  if MaxThick < 1 then MaxThick := 1;
  if MaxThick > 128 then MaxThick := 128;

  alpha := Angle * Pi / 180.0;
  sin_a := Sin(alpha);
  cos_a := Cos(alpha);

  SetLength(tiles, N);
  for lv := 0 to N - 1 do
  begin
    SetLength(tiles[lv], SIZE * SIZE);
    thickness := Trunc(lv * MaxThick / Max(1, N - 1));
    for tj := 0 to SIZE - 1 do
      for ti := 0 to SIZE - 1 do
      begin
        raw := Trunc(ti * sin_a - tj * cos_a + 1000.0 * SIZE);
        phase := raw mod SIZE;
        if phase < 0 then phase := phase + SIZE;
        if phase < thickness then
          tiles[lv][tj * SIZE + ti] := 0
        else
          tiles[lv][tj * SIZE + ti] := 255;
      end;
  end;
end;

procedure DoEngraving(Bitmap: TBitmap; Angle, CellSize, MaxThick: Integer);
var
  GPX, GPY: Integer;
  W, H, SIZE, NTiles, cols, rows, lv, ti, tj, ti2, tj2: Integer;
  tiles: TEngravingTileMap;
  small: TBitmap;
  smallLines: array of PRGBTripleArray;
  outLines: array of PRGBTripleArray;
  gray, px: Integer;
  X, Y: Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  BuildEngravingTiles(Angle, CellSize, MaxThick, SIZE, tiles);
  NTiles := Length(tiles);

  // Sufit (nie podłoga): częściowy kafelek przy krawędzi jest renderowany
  // w całości — inaczej na krawędzi obrazu zostaje biały pasek.
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  if EffectGridPad(W, H, SIZE, SIZE, GPX, GPY) then
  begin
    EffectAlignedRun(Bitmap, SIZE, SIZE,
      procedure(B: TBitmap) begin DoEngraving(B, Angle, CellSize, MaxThick); end);
    Exit;
  end;
  cols := (W + SIZE - 1) div SIZE;
  rows := (H + SIZE - 1) div SIZE;

  // Downscale źródła do siatki cols×rows (ScaleBrush(small, cols, rows, True))
  small := TBitmap.Create;
  try
    small.PixelFormat := pf24bit;
    small.SetSize(cols, rows);
    small.Canvas.StretchDraw(Rect(0, 0, cols, rows), Bitmap);

    SetLength(smallLines, rows);
    for Y := 0 to rows - 1 do
      smallLines[Y] := small.ScanLine[Y];

    SetLength(outLines, H);
    for Y := 0 to H - 1 do
      outLines[Y] := Bitmap.ScanLine[Y];

    // Tło białe (p_ApplyTiles: bg_color = $FFFFFF)
    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        outLines[Y][X].R := 255;
        outLines[Y][X].G := 255;
        outLines[Y][X].B := 255;
      end;

    // Każda komórka dostaje kafel wg luminancji
    for tj2 := 0 to rows - 1 do
      for ti2 := 0 to cols - 1 do
      begin
        px := smallLines[tj2][ti2].R;
        gray := (px * 299 + smallLines[tj2][ti2].G * 587 + smallLines[tj2][ti2].B * 114) div 1000;
        lv := Trunc((255 - gray) * NTiles / 256);
        if lv < 0 then lv := 0;
        if lv > NTiles - 1 then lv := NTiles - 1;

        for tj := 0 to SIZE - 1 do
        begin
          Y := tj2 * SIZE + tj;
          if Y >= H then Break;
          for ti := 0 to SIZE - 1 do
          begin
            X := ti2 * SIZE + ti;
            if X >= W then Break;
            if tiles[lv][tj * SIZE + ti] = 0 then
            begin
              outLines[Y][X].R := 0;
              outLines[Y][X].G := 0;
              outLines[Y][X].B := 0;
            end;
          end;
        end;
      end;
  finally
    small.Free;
  end;
end;

function ShowEngravingDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TEngravingDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TEngravingDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;
    // Gorne granice wg rozmiaru zdjecia, jak w Rastrze liniowym: komorka do
    // dwoch domyslnych komorek Rastra CMYK (min. 16 px), grubosc do polowy
    // komorki (min. 8 px). Stale 16/8 px to przy 12000 px mikroskopijna
    // kreska (przeglad Neona, porcja 9)
    Dlg.tbCell.Max := Min(256, Max(16, 2 * Max(1, Round(Sqrt(Bitmap.Width *
      Bitmap.Height) * EffectAreaScale / 700.0)) * 4));
    Dlg.tbThick.Max := Max(8, Dlg.tbCell.Max div 2);

    // Nawigator: cały obraz skalowany do 400 px (jak pozostałe dialogi).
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

    // Podgląd 100%: te same wymiary co nawigator (pw x ph, orientacja zdjęcia).
    // Fragment = 1:1 pikseli oryginału.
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

    Dlg.FAngle := Dlg.tbAngle.Position;
    Dlg.FSize := Dlg.tbCell.Position;
    Dlg.FThick := Dlg.tbThick.Position;
    Dlg.FNavSrc := CreateNavWorkBitmap(Bitmap);
    Dlg.ApplyPreview;
    Dlg.RebuildNav;   // przy otwarciu od razu, bez czekania na zegar

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'ENGRAVING';
      gMacroPending.Params := IntToStr(Dlg.tbAngle.Position) + '|' + IntToStr(Dlg.tbCell.Position) + '|' + IntToStr(Dlg.tbThick.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TEngravingDlg }

// Układ wg reguły okien z dwoma podglądami (2026-12-19, wzór Raster
// punktowy): przy zdjęciu poziomym suwaki pod podglądami, inaczej kolumna
// z lewej i podglądy z prawej. Przed Show…Dlg podglądy nie mają wymiarów
// - wtedy tylko para OK/Anuluj (inherited).
procedure TEngravingDlg.RefitButtons;
begin
  inherited;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblAngle, lblCell, lblThick],
    [tbAngle, tbCell, tbThick],
    [lblAngleVal, lblCellVal, lblThickVal],
    btnOK, btnCancel);
end;

procedure TEngravingDlg.FormCreate(Sender: TObject);
begin
  // Bufor ekranu formy — bez tego podglądy (TPaintBox) migoczą przy każdej
  // zmianie. To ustawienie robił dawniej FitPreviewToDialog (uPreviewFit.pas:38),
  // usunięty przy porcie wzorca podglądu.
  DoubleBuffered := True;
  FNavTimer := TTimer.Create(Self);
  FNavTimer.Enabled := False;
  FNavTimer.Interval := cNavDelayMs;
  FNavTimer.OnTimer := NavTimerTick;
  tbAngle.Position := 45;
  tbCell.Position := 8;
  tbThick.Position := 5;
  lblAngleVal.Caption := IntToStr(tbAngle.Position);
  lblCellVal.Caption := IntToStr(tbCell.Position);
  lblThickVal.Caption := IntToStr(tbThick.Position);
end;

procedure TEngravingDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  FNavSrc.Free;
  FMapBmp.Free;
end;

procedure TEngravingDlg.tbAngleChange(Sender: TObject);
begin
  lblAngleVal.Caption := IntToStr(tbAngle.Position);
  FAngle := tbAngle.Position;
  ApplyPreview;
end;

procedure TEngravingDlg.tbCellChange(Sender: TObject);
begin
  lblCellVal.Caption := IntToStr(tbCell.Position);
  FSize := tbCell.Position;
  ApplyPreview;
end;

procedure TEngravingDlg.tbThickChange(Sender: TObject);
begin
  lblThickVal.Caption := IntToStr(tbThick.Position);
  FThick := tbThick.Position;
  ApplyPreview;
end;

procedure TEngravingDlg.ApplyPreview;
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

procedure TEngravingDlg.NavTimerTick(Sender: TObject);
begin
  RebuildNav;
end;

// Lewy podglad: ten sam efekt z tymi samymi ustawieniami na zdjeciu do Full HD,
// gotowy obraz pomniejszony do okienka.
procedure TEngravingDlg.RebuildNav;
var
  Work: TBitmap;
begin
  FNavTimer.Enabled := False;
  if (FNavSrc = nil) or (FWorkingPreview = nil) then Exit;
  Work := TBitmap.Create;
  try
    Work.Assign(FNavSrc);
    DoEngraving(Work, FAngle, FSize, FThick);
    ShrinkToPreview(Work, FWorkingPreview);
  finally
    Work.Free;
  end;
  // Poza zaznaczeniem oryginal (uEffectScale). Raz po przeliczeniu, nie przy
  // kazdym rysowaniu - powtarzane zmienialoby wtapiana krawedz.
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  pboxPreview.Invalidate;
end;

procedure TEngravingDlg.ApplyFull;
begin
  DoEngraving(FSourceBmp, tbAngle.Position, tbCell.Position, tbThick.Position);
end;

// Pozycja ramki podglądu 100% w pikselach nawigatora (proporcje miniaturki).
function TEngravingDlg.CursorRect: TRect;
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
procedure TEngravingDlg.InvalidateNavRect(aRect: TRect);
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

procedure TEngravingDlg.RebuildZoom(X, Y: Integer);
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
  // Pozycja bez zmian (kursor w tym samym pikselu) — nie przeliczamy niczego.
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  R := CursorRect;   // stara pozycja ramki
  FZoomX := X;
  FZoomY := Y;
  RenderFragment;
  // Na nawigatorze odświeżamy tylko sumę starej i nowej pozycji ramki.
  C := CursorRect;
  UR := Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom));
  InvalidateNavRect(UR);
  pboxZoom.Invalidate;
end;

// Podgląd 100% — bufory podręczne dla RenderFragment. Mapę (próbkowanie
// oryginału przez StretchDraw w skali komórki, po jednej próbce na kafelek)
// i LUT kafli przebudowuje się tylko przy zmianie kąta, rozmiaru komórki lub
// grubości kreski, więc jazda myszą nie przelicza całego obrazu.
procedure TEngravingDlg.RebuildZoomCache;
var
  Pad: TBitmap;
  sW, sH: Integer;
begin
  if FSourceBmp = nil then Exit;
  if (FMapBmp <> nil) and (FTileSize = FSize) and (FAngleSize = FAngle)
    and (FThickSize = FThick) then Exit;
  sW := FSourceBmp.Width;
  sH := FSourceBmp.Height;
  BuildEngravingTiles(FAngle, FSize, FThick, FTileSize, FTiles);
  FAngleSize := FAngle;
  FThickSize := FThick;
  if FMapBmp = nil then
    FMapBmp := TBitmap.Create;
  FMapBmp.PixelFormat := pf24bit;
  // Sufit: częściowy kafelek przy krawędzi obrazu ma próbkę w mapie.
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  EffectGridPad(sW, sH, FTileSize, FTileSize, FPadX, FPadY);
  FMapBmp.SetSize((sW + FPadX + FTileSize - 1) div FTileSize, (sH + FPadY + FTileSize - 1) div FTileSize);
  if (FPadX > 0) or (FPadY > 0) then
  begin
    Pad := EffectPadBitmap(FSourceBmp, FPadX, FPadY);
    try
      FMapBmp.Canvas.StretchDraw(Rect(0, 0, FMapBmp.Width, FMapBmp.Height), Pad);
    finally
      Pad.Free;
    end;
  end
  else
    FMapBmp.Canvas.StretchDraw(Rect(0, 0, FMapBmp.Width, FMapBmp.Height), FSourceBmp);
end;

// Renderuje fragment FZoomBmp (1:1, wymiary nawigatora) z globalnym offsetem
// FZoomX/FZoomY w obrazie źródłowym. Obszar poza obrazem — biały.
procedure TEngravingDlg.RenderFragment;
var
  W, H, SIZE, cols, rows, lv, ti2, tj2, tx, ty, nTiles: Integer;
  Black: Boolean;
  mapLines: array of PRGBTripleArray;
  outLines: array of PRGBTripleArray;
  X, Y, gx, gy, px, gray: Integer;
begin
  if (FZoomBmp = nil) or (FMapBmp = nil) or (FSourceBmp = nil) then Exit;
  W := FZoomBmp.Width;
  H := FZoomBmp.Height;
  SIZE := FTileSize;
  if SIZE <= 0 then Exit;
  nTiles := Length(FTiles);
  if nTiles = 0 then Exit;
  cols := FMapBmp.Width;
  rows := FMapBmp.Height;
  SetLength(mapLines, rows);
  for Y := 0 to rows - 1 do
    mapLines[Y] := FMapBmp.ScanLine[Y];
  SetLength(outLines, H);
  for Y := 0 to H - 1 do
    outLines[Y] := FZoomBmp.ScanLine[Y];
  for Y := 0 to H - 1 do
  begin
    gy := FZoomY + Y;
    if (gy >= 0) and (gy < FSourceBmp.Height) then
    begin
      tj2 := (gy + FPadY) div SIZE;
      if tj2 < rows then
      begin
        for X := 0 to W - 1 do
        begin
          gx := FZoomX + X;
          Black := False;
          if (gx >= 0) and (gx < FSourceBmp.Width) then
          begin
            ti2 := (gx + FPadX) div SIZE;
            if ti2 < cols then
            begin
              px := mapLines[tj2][ti2].R;
              gray := (px * 299 + mapLines[tj2][ti2].G * 587 + mapLines[tj2][ti2].B * 114) div 1000;
              lv := Trunc((255 - gray) * nTiles / 256);
              if lv < 0 then lv := 0;
              if lv > nTiles - 1 then lv := nTiles - 1;
              tx := gx + FPadX - ti2 * SIZE;
              ty := gy + FPadY - tj2 * SIZE;
              Black := FTiles[lv][ty * SIZE + tx] = 0;
            end;
          end;
          if Black then
          begin
            outLines[Y][X].R := 0;
            outLines[Y][X].G := 0;
            outLines[Y][X].B := 0;
          end
          else
          begin
            outLines[Y][X].R := 255;
            outLines[Y][X].G := 255;
            outLines[Y][X].B := 255;
          end;
        end;
        Continue;
      end;
    end;
    for X := 0 to W - 1 do
    begin
      outLines[Y][X].R := 255;
      outLines[Y][X].G := 255;
      outLines[Y][X].B := 255;
    end;
  end;
end;

procedure TEngravingDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  // X, Y w pikselach pboxPreview => mapa do pikseli oryginału.
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  // Środek kursora = środek podglądu 100%.
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TEngravingDlg.pboxZoomPaint(Sender: TObject);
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

procedure TEngravingDlg.pboxPreviewPaint(Sender: TObject);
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

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TEngravingDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
