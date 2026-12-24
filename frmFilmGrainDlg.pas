unit frmFilmGrainDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TFilmGrainDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblLabel: TLabel;
    tbAmount: TTrackBar;
    lblValue: TLabel;
    lblSize: TLabel;
    tbSize: TTrackBar;
    lblSizeVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure tbAmountChange(Sender: TObject);
    procedure tbSizeChange(Sender: TObject);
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
    FSeed: Cardinal;   // wzor ziarna staly w oknie: podglad = wynik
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

function ShowFilmGrainDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Ziarno z 1.9.0 (szum co piksel) - tylko dla makr nagranych z sama sila.
procedure DoFilmGrainClassic(Bitmap: TBitmap; Strength: Integer);
// Faktura odbitki czarno-bialej. SizePct: 100 = jak na odbitce, ktorej
// dluzszy bok ma 13,5 cm. RefLong: dluzszy bok calego zdjecia w pikselach,
// 0 = z wymiarow Bitmap.
procedure DoFilmGrain(Bitmap: TBitmap; Strength: Integer;
  SizePct: Integer = 100; Seed: Cardinal = 0; OffsetX: Integer = 0;
  OffsetY: Integer = 0; RefLong: Double = 0);

implementation

uses
  System.Threading, uMacros, uEffectScale;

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

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

// Numer wzoru ziarna, nigdy 0 (0 = losuj, patrz DoFilmGrain).
function NewGrainSeed: Cardinal;
begin
  Result := Cardinal(GetTickCount) xor Cardinal(Random(MaxInt));
  if Result = 0 then
    Result := 1;
end;

procedure DoFilmGrainClassic(Bitmap: TBitmap; Strength: Integer);
var
  W, H, X, Y, Lum, Mask, Delta: Integer;
  Row: PRGBTripleArray;
  Lut: array[0..255] of Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  for Lum := 0 to 255 do
    Lut[Lum] := Trunc(Sin(Lum / 255.0 * PI) * Strength);

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Lum := (Row[X].R * 299 + Row[X].G * 587 + Row[X].B * 114) div 1000;
      Mask := Lut[Lum];
      if Mask > 0 then
      begin
        Delta := Random(Mask * 2 + 1) - Mask;
        Row[X].R := ClampByte(Row[X].R + Delta);
        Row[X].G := ClampByte(Row[X].G + Delta);
        Row[X].B := ClampByte(Row[X].B + Delta);
      end;
    end;
  end;
end;

// Wzor zmierzony na skanie trzech odbitek czarno-bialych 300 DPI
// (2026-12-23, tools/tmp/ziarno_skan). Kafelek jest w skali skanu: jego
// piksel = piksel odbitki, ktorej dluzszy bok ma cGrainPrintLong pikseli.
// Bok kafelka jest wiekszy niz odbitka, wiec przy 100% wzor sie nie powtarza.
const
  cGrainTile = 2048;
  cGrainTileMask = cGrainTile - 1;
  cGrainPrintLong = 1598.0;
  cGrainQuant = 4096.0;        // odchylenie standardowe faktury = 1
  cGrainRadius = 4;
  cGrainScanStrength = 20.0;   // polozenie suwaka = sila jak na odbitce

type
  TGrainKernel = array[-cGrainRadius..cGrainRadius] of Single;

var
  GrainTile: TArray<SmallInt>; // liczony raz, przy pierwszym uzyciu

{$IFOPT Q+}{$DEFINE FG_Q_ON}{$Q-}{$ENDIF}
{$IFOPT R+}{$DEFINE FG_R_ON}{$R-}{$ENDIF}

// Szum jednostajny, srednia 0, odchylenie standardowe 1. Mnozenie i
// dodawanie Cardinal modulo 2^32 jest zamierzone.
function GrainHash(X, Y: Integer; Salt: Cardinal): Single;
var
  H: Cardinal;
begin
  H := Cardinal(X) * Cardinal(374761393) + Cardinal(Y) * Cardinal(668265263) +
    Salt * Cardinal(1442695041);
  H := (H xor (H shr 13)) * Cardinal(1274126177);
  H := H xor (H shr 16);
  Result := (H * (2.0 / 4294967295.0) - 1.0) * 1.7320508;
end;

{$IFDEF FG_Q_ON}{$Q+}{$UNDEF FG_Q_ON}{$ENDIF}
{$IFDEF FG_R_ON}{$R+}{$UNDEF FG_R_ON}{$ENDIF}

// Suma kwadratow wag = 1: rozmyty szum zachowuje odchylenie 1.
function MakeGrainKernel(Sigma: Double): TGrainKernel;
var
  I: Integer;
  Sum: Double;
begin
  Sum := 0;
  for I := -cGrainRadius to cGrainRadius do
  begin
    Result[I] := Exp(-I * I / (2 * Sigma * Sigma));
    Sum := Sum + Sqr(Result[I]);
  end;
  for I := -cGrainRadius to cGrainRadius do
    Result[I] := Result[I] / Sqrt(Sum);
end;

// Dwa rozmyte szumy: drobny (sigma 0,5 px) i miekki (1,15 px), udzial
// wariancji 30/70 - tak samo maleje podobienstwo sasiednich pikseli skanu.
procedure EnsureGrainTile;
const
  cMixFine = 0.5477226;   // Sqrt(0.3)
  cMixSoft = 0.8366600;   // Sqrt(0.7)
var
  Fine, Soft: TGrainKernel;
  PassFine, PassSoft: TArray<Single>;
  Tile: TArray<SmallInt>;
begin
  if Length(GrainTile) > 0 then Exit;
  Fine := MakeGrainKernel(0.5);
  Soft := MakeGrainKernel(1.15);
  SetLength(PassFine, cGrainTile * cGrainTile);
  SetLength(PassSoft, cGrainTile * cGrainTile);
  SetLength(Tile, cGrainTile * cGrainTile);

  TParallel.For(0, cGrainTile - 1,
    procedure(RowIdx: Integer)
    var
      X, K: Integer;
      SumF, SumS: Single;
      LineF, LineS: array[0..cGrainTile - 1] of Single;
    begin
      for X := 0 to cGrainTile - 1 do
      begin
        LineF[X] := GrainHash(X, RowIdx, 1);
        LineS[X] := GrainHash(X, RowIdx, 2);
      end;
      for X := 0 to cGrainTile - 1 do
      begin
        SumF := 0;
        SumS := 0;
        for K := -cGrainRadius to cGrainRadius do
        begin
          SumF := SumF + Fine[K] * LineF[(X + K) and cGrainTileMask];
          SumS := SumS + Soft[K] * LineS[(X + K) and cGrainTileMask];
        end;
        PassFine[RowIdx * cGrainTile + X] := SumF;
        PassSoft[RowIdx * cGrainTile + X] := SumS;
      end;
    end);

  TParallel.For(0, cGrainTile - 1,
    procedure(RowIdx: Integer)
    var
      X, K, Src: Integer;
      Sum: Single;
    begin
      for X := 0 to cGrainTile - 1 do
      begin
        Sum := 0;
        for K := -cGrainRadius to cGrainRadius do
        begin
          Src := ((RowIdx + K) and cGrainTileMask) * cGrainTile + X;
          Sum := Sum + Fine[K] * cMixFine * PassFine[Src] +
            Soft[K] * cMixSoft * PassSoft[Src];
        end;
        Tile[RowIdx * cGrainTile + X] :=
          EnsureRange(Round(Sum * cGrainQuant), -32767, 32767);
      end;
    end);

  GrainTile := Tile;
end;

// Sila faktury na skanie zaleznie od jasnosci (odchylenie w poziomach 0-255).
// Srednie szarosci i jasne niebo z pomiaru, cienie dobrane.
function GrainScanLevel(Lum: Integer): Single;
const
  cLum: array[0..5] of Single = (0, 40, 110, 190, 231, 255);
  cDev: array[0..5] of Single = (1.0, 3.0, 3.8, 3.7, 2.2, 0.7);
var
  I: Integer;
begin
  I := 0;
  while (I < 4) and (Lum > cLum[I + 1]) do
    Inc(I);
  Result := cDev[I] + (cDev[I + 1] - cDev[I]) * (Lum - cLum[I]) /
    (cLum[I + 1] - cLum[I]);
end;

// Wagi Catmulla-Roma dla czterech sasiadow
procedure GrainWeights(F: Single; out W0, W1, W2, W3: Single);
begin
  W0 := ((-0.5 * F + 1.0) * F - 0.5) * F;
  W1 := (1.5 * F - 2.5) * F * F + 1.0;
  W2 := ((-1.5 * F + 2.0) * F + 0.5) * F;
  W3 := (0.5 * F - 0.5) * F * F;
end;

// Seed = 0: losowe miejsce wzoru (makra, kazde zdjecie inne). OffsetX/OffsetY:
// polozenie wycinka w calym obrazie (podglad 100%).
procedure DoFilmGrain(Bitmap: TBitmap; Strength: Integer;
  SizePct: Integer = 100; Seed: Cardinal = 0; OffsetX: Integer = 0;
  OffsetY: Integer = 0; RefLong: Double = 0);
var
  W, H, Lum, Y, ShiftX, ShiftY: Integer;
  Lut: array[0..255] of Single;
  Rows: TArray<PRGBTripleArray>;
  Step, Atten: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Strength <= 0) then Exit;
  SizePct := EnsureRange(SizePct, 50, 200);
  if Seed = 0 then
    Seed := NewGrainSeed;
  EnsureGrainTile;
  ShiftX := Seed and cGrainTileMask;
  ShiftY := (Seed shr 11) and cGrainTileMask;

  // pikseli odbitki na piksel obrazu
  if RefLong <= 0 then
    RefLong := Max(W * gEffectRefScale, H * gEffectRefScaleY);
  Step := cGrainPrintLong * 100.0 / (RefLong * SizePct);
  // Obraz mniejszy od odbitki (takze podglad calosci): piksel obejmuje kilka
  // plamek, wiec faktura slabnie jak przy zmniejszaniu zdjecia.
  if Step > 1.0 then
    Atten := 1.0 / Sqrt(1.0 + 0.105 * (Step * Step - 1.0))
  else
    Atten := 1.0;

  for Lum := 0 to 255 do
    Lut[Lum] := GrainScanLevel(Lum) * Strength * Atten /
      (cGrainScanStrength * cGrainQuant);

  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bitmap.ScanLine[Y];

  TParallel.For(0, H - 1,
    procedure(RowIdx: Integer)
    var
      X, IX, IY, R0, R1, R2, R3, Luma, Delta: Integer;
      Row: PRGBTripleArray;
      Pos: Double;
      W0, W1, W2, W3: Single;
      Line: array[0..cGrainTile - 1] of Single;
    begin
      Row := Rows[RowIdx];
      Pos := (RowIdx + OffsetY) * Step + ShiftY;
      IY := Floor(Pos);
      GrainWeights(Pos - IY, W0, W1, W2, W3);
      R0 := ((IY - 1) and cGrainTileMask) * cGrainTile;
      R1 := (IY and cGrainTileMask) * cGrainTile;
      R2 := ((IY + 1) and cGrainTileMask) * cGrainTile;
      R3 := ((IY + 2) and cGrainTileMask) * cGrainTile;
      for X := 0 to cGrainTile - 1 do
        Line[X] := GrainTile[R0 + X] * W0 + GrainTile[R1 + X] * W1 +
          GrainTile[R2 + X] * W2 + GrainTile[R3 + X] * W3;

      for X := 0 to W - 1 do
      begin
        Pos := (X + OffsetX) * Step + ShiftX;
        IX := Floor(Pos);
        GrainWeights(Pos - IX, W0, W1, W2, W3);
        Luma := (Row[X].R * 299 + Row[X].G * 587 + Row[X].B * 114) div 1000;
        Delta := Round((Line[(IX - 1) and cGrainTileMask] * W0 +
          Line[IX and cGrainTileMask] * W1 +
          Line[(IX + 1) and cGrainTileMask] * W2 +
          Line[(IX + 2) and cGrainTileMask] * W3) * Lut[Luma]);
        Row[X].R := ClampByte(Row[X].R + Delta);
        Row[X].G := ClampByte(Row[X].G + Delta);
        Row[X].B := ClampByte(Row[X].B + Delta);
      end;
    end);
end;

function ShowFilmGrainDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TFilmGrainDlg;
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
    Dlg := TFilmGrainDlg.Create(Application);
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

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'FILMGRAIN';
      gMacroPending.Params := IntToStr(Dlg.tbAmount.Position) + '|' +
        IntToStr(Dlg.tbSize.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TFilmGrainDlg }

// Układ wg reguły okien z dwoma podglądami (2026-12-19, wzór Raster
// punktowy): przy zdjęciu poziomym suwaki pod podglądami, inaczej kolumna
// z lewej i podglądy z prawej. Przed Show…Dlg podglądy nie mają wymiarów
// - wtedy tylko para OK/Anuluj (inherited).
procedure TFilmGrainDlg.RefitButtons;
begin
  inherited;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblLabel, lblSize],
    [tbAmount, tbSize],
    [lblValue, lblSizeVal],
    btnOK, btnCancel);
end;

procedure TFilmGrainDlg.FormCreate(Sender: TObject);
begin
  // Bufor ekranu formy — bez tego podglądy (TPaintBox) migoczą przy każdej zmianie.
  DoubleBuffered := True;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  FSeed := NewGrainSeed;
  tbAmount.Position := 20;
  lblValue.Caption := IntToStr(tbAmount.Position);
  tbSize.Position := 100;
  lblSizeVal.Caption := IntToStr(tbSize.Position);
end;

procedure TFilmGrainDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

procedure TFilmGrainDlg.tbAmountChange(Sender: TObject);
begin
  lblValue.Caption := IntToStr(tbAmount.Position);
  ApplyPreview;
end;

procedure TFilmGrainDlg.tbSizeChange(Sender: TObject);
begin
  lblSizeVal.Caption := IntToStr(tbSize.Position);
  ApplyPreview;
end;

// Caly obraz w zmniejszeniu: skale i oslabienie faktury liczy DoFilmGrain
// z wymiarow podgladu.
procedure TFilmGrainDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) or (FSourceBmp = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoFilmGrain(FWorkingPreview, tbAmount.Position, tbSize.Position, FSeed);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TFilmGrainDlg.ApplyFull;
begin
  DoFilmGrain(FSourceBmp, tbAmount.Position, tbSize.Position, FSeed);
end;

procedure TFilmGrainDlg.pboxPreviewPaint(Sender: TObject);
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
function TFilmGrainDlg.CursorRect: TRect;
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
procedure TFilmGrainDlg.InvalidateNavRect(aRect: TRect);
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

procedure TFilmGrainDlg.RebuildZoom(X, Y: Integer);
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

// Podgląd 100% — ziarno zależy tylko od położenia piksela i FSeed, więc
// fragment policzony z przesunięciem (X0, Y0) jest identyczny z tym samym
// miejscem w wyniku, bez marginesu.
procedure TFilmGrainDlg.RenderFragment;
var
  X0, Y0, X1, Y1, CW, CH: Integer;
  SrcRegion: TBitmap;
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
  SrcRegion := TBitmap.Create;
  try
    SrcRegion.PixelFormat := pf24bit;
    SrcRegion.SetSize(CW, CH);
    SrcRegion.Canvas.CopyRect(Rect(0, 0, CW, CH), FSourceBmp.Canvas,
      Rect(X0, Y0, X0 + CW, Y0 + CH));
    DoFilmGrain(SrcRegion, tbAmount.Position, tbSize.Position,
      FSeed, X0, Y0, Max(FSourceBmp.Width * gEffectRefScale,
      FSourceBmp.Height * gEffectRefScaleY));
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, CW, CH), SrcRegion.Canvas,
      Rect(0, 0, CW, CH));
  finally
    SrcRegion.Free;
  end;
  FZoomDirty := False;
end;

procedure TFilmGrainDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty and (FZoomBmp <> nil) then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

procedure TFilmGrainDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  // X, Y w pikselach pboxPreview => mapa do pikseli oryginału.
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  // Środek kursora = środek podglądu 100%.
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TFilmGrainDlg.pboxZoomPaint(Sender: TObject);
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
procedure TFilmGrainDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
