unit frmRasterPunktowyDlg;

// Raster punktowy: siatka punktow obrocona o wybrany kat (kat rastra).
// Dla kazdego piksela wyniku: komorka siatki obrocona, ton pobrany ze zrodla
// w srodku tej komorki, promien punktu zalezy od tonu (krzywa tonalna).
// Linie/krawedzie punktow wygladzane (suwak), linie liczone per piksel,
// wiec punkty przechodza przez granice komorek bez artefaktow.
// Stary Halftone (frmHalftoneDlg) pozostaje bez zmian.
// Okno liczy DoDotRaster (2.0, krok RASTERPUNKT2): ton ze sredniej komorki,
// krycie zgodne z tonem az do pelnej czerni. DoRasterPunktowy zostaje dla makr
// z krokiem RASTERPUNKT.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uPreviewFit;

type
  // Jasnosc komorek obroconej siatki; I0/J0 - numer pierwszej kolumny i wiersza.
  TDotMap = record
    Tone: TBytes;
    I0, J0, Cols: Integer;
  end;

  TRasterPunktowyDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblCell: TLabel;
    tbCell: TTrackBar;
    lblCellVal: TLabel;
    lblAngle: TLabel;
    tbAngle: TTrackBar;
    lblAngleVal: TLabel;
    lblRad: TLabel;
    tbRad: TTrackBar;
    lblRadVal: TLabel;
    lblGamma: TLabel;
    tbGamma: TTrackBar;
    lblGammaVal: TLabel;
    lblSoft: TLabel;
    tbSoft: TTrackBar;
    lblSoftVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure tbParamChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FSrcCopy: TBitmap;
    FDotMap: TDotMap;        // jasnosc komorek do podgladu 100%
    FMapCell, FMapAngle: Integer;
    FZoomBmp: TBitmap;
    FNavSrc: TBitmap;        // zdjecie do lewego podgladu (CreateNavWorkBitmap)
    FNavTimer: TTimer;       // lewy podglad liczony po zatrzymaniu suwaka
    FCell: Integer;
    FAngle: Integer;
    FRad: Integer;
    FGamma: Integer;
    FSoft: Integer;
    FNavW, FNavH: Integer;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    procedure ApplyPreview;
    procedure RebuildNav;
    procedure NavTimerTick(Sender: TObject);
    procedure ApplyFull;
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
    procedure RebuildZoom(X, Y: Integer);
    procedure RenderFragment;
  public
    procedure RefitButtons; override;
  end;

function ShowRasterPunktowyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoDotRaster(Bitmap: TBitmap; CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer);
// Dawny sposob liczenia - tylko dla makr z krokiem RASTERPUNKT.
procedure DoRasterPunktowy(Bitmap: TBitmap; CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer);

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

type
  TPunktParams = record
    Cell: Double;     // rozmiar komorki siatki (px)
    C, S: Double;     // cos / sin kata rastra
    RadMax: Double;   // promien punktu przy tonie 100% (px)
    Gam: Double;      // krzywa tonalna (wykladnik)
    Soft: Double;     // szerokosc wygladzenia krawedzi (px), 0 = ostra
  end;

// Parametry: kat w stopniach, maksymalny rozmiar punktu w % polowy komorki,
// krzywa tonalna w setnych (100 = liniowa), wygladzenie w dziesiatych px.
// RadMax = RadPct/100 * Cell/2 * sqrt(2): przy 100% punkt w rogu komorki
// siega dokladnie do narozy (pelne krycie przy ciemnym tonie).
function MakePunktParams(CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer): TPunktParams;
begin
  Result.Cell := Max(1, CellSize);
  Result.C := Cos(DegToRad(AngleDeg));
  Result.S := Sin(DegToRad(AngleDeg));
  Result.RadMax := RadPct / 100.0 * Result.Cell / 2.0 * Sqrt(2.0);
  Result.Gam := GammaPct / 100.0;
  Result.Soft := SoftTenths / 10.0;
end;

// Wartosc piksela wyniku (0 = czarny, 255 = bialy) dla pikselu (x, y) siatki obroconej.
// Ton z lokalnego srodka komorki w ukladzie zrodla; przy Soft > 0 krawedz miekka.
function PunktPixel(const Pr: TPunktParams; const SrcLines: array of PRGBTripleArray;
  W, H, x, y: Integer; OX: Integer = 0; OY: Integer = 0): Byte;
// OX/OY: rog obrazu w calym zdjeciu - siatka od rogu zdjecia (uEffectScale)
var
  u, v, uc, vc, xc, yc, dd, r, dist, cov: Double;
  i, j, sx, sy, gray: Integer;
  px: TRGBTriple;
begin
  u := (x + OX + 0.5) * Pr.C + (y + OY + 0.5) * Pr.S;
  v := -(x + OX + 0.5) * Pr.S + (y + OY + 0.5) * Pr.C;
  i := Floor(u / Pr.Cell);
  j := Floor(v / Pr.Cell);
  uc := (i + 0.5) * Pr.Cell;
  vc := (j + 0.5) * Pr.Cell;
  xc := uc * Pr.C - vc * Pr.S;
  yc := uc * Pr.S + vc * Pr.C;
  sx := EnsureRange(Floor(xc) - OX, 0, W - 1);
  sy := EnsureRange(Floor(yc) - OY, 0, H - 1);
  px := SrcLines[sy][sx];
  gray := (Integer(px.R) * 299 + Integer(px.G) * 587 + Integer(px.B) * 114) div 1000;
  dd := Power(1.0 - gray / 255.0, Pr.Gam);
  r := Pr.RadMax * Sqrt(dd);
  dist := Sqrt(Sqr(u - uc) + Sqr(v - vc));
  if Pr.Soft <= 0 then
  begin
    if dist <= r then cov := 1.0 else cov := 0.0;
  end
  else
    cov := EnsureRange(0.5 + (r - dist) / Pr.Soft, 0.0, 1.0);
  Result := Round(255 * (1.0 - cov));
end;

// Przetwarza cala bitmape. Zrodlo = kopia wejscia (ton), wynik zapisywany w Bitmap.
procedure DoRasterPunktowy(Bitmap: TBitmap; CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer);
var
  GOX, GOY: Integer;
  W, H, X, Y: Integer;
  Pr: TPunktParams;
  src: TBitmap;
  srcLines: array of PRGBTripleArray;
  outLines: array of PRGBTripleArray;
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  GOX := EffectOrgX(W);
  GOY := EffectOrgY(H);
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  Pr := MakePunktParams(CellSize, AngleDeg, RadPct, GammaPct, SoftTenths);

  src := TBitmap.Create;
  try
    src.PixelFormat := pf24bit;
    src.Assign(Bitmap);

    SetLength(srcLines, H);
    for Y := 0 to H - 1 do
      srcLines[Y] := src.ScanLine[Y];

    SetLength(outLines, H);
    for Y := 0 to H - 1 do
      outLines[Y] := Bitmap.ScanLine[Y];

    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        C := PunktPixel(Pr, srcLines, W, H, X, Y, GOX, GOY);
        outLines[Y][X].R := C;
        outLines[Y][X].G := C;
        outLines[Y][X].B := C;
      end;
  finally
    src.Free;
  end;
end;

type
  TDotParams = record
    Cell, C, S, Soft: Double;
    Radius: array[0..255] of Double;   // promien punktu (px) dla jasnosci komorki
  end;

// Czesc komorki o boku 1 zakryta przez punkt o promieniu R. Powyzej 0,5 punkt
// wychodzi poza boki i odcinki kola wystajace za nie odpadaja.
function DotArea(R: Double): Double;
begin
  Result := Pi * Sqr(R);
  if R > 0.5 then
    Result := Result - 4 * (Sqr(R) * ArcCos(0.5 / R) - 0.5 * Sqrt(Sqr(R) - 0.25));
end;

// Promien dajacy krycie D (0..1); odwrotnosc DotArea przez polowienie.
function DotRadius(D: Double): Double;
var
  A, B: Double;
  I: Integer;
begin
  A := 0;
  B := Sqrt(0.5);
  for I := 1 to 24 do
  begin
    Result := (A + B) / 2;
    if DotArea(Result) < D then A := Result else B := Result;
  end;
  Result := (A + B) / 2;
end;

// Najjasniejsze 6% zostaje biale, najciemniejsze 8% jest czarne. RadPct
// zmniejsza gotowy promien, wiec ponizej 100% cienie zachowuja biale przerwy.
function MakeDotParams(CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer): TDotParams;
const
  cWhite = 0.06;
  cRange = 0.86;
  cMinInk = 0.02;
  cFullInk = 0.995;
var
  I: Integer;
  D: Double;
begin
  Result.Cell := Max(1, CellSize);
  Result.C := Cos(DegToRad(AngleDeg));
  Result.S := Sin(DegToRad(AngleDeg));
  Result.Soft := SoftTenths / 10.0;
  for I := 0 to 255 do
  begin
    D := EnsureRange((1 - I / 255 - cWhite) / cRange, 0.0, 1.0);
    if D > 0 then
      D := Power(D, GammaPct / 100.0);
    if D <= cMinInk then
      Result.Radius[I] := -Result.Cell - Result.Soft          // brak punktu
    else if (D >= cFullInk) and (RadPct >= 100) then
      Result.Radius[I] := Result.Cell + Result.Soft           // pelna czern, takze w rogach
    else
      Result.Radius[I] := DotRadius(D) * Result.Cell * RadPct / 100.0;
  end;
end;

// Srednia jasnosc kwadratu Cell x Cell wokol srodka kazdej komorki. OX/OY: rog
// bitmapy w calym zdjeciu - siatka liczona od rogu zdjecia (uEffectScale).
function BuildDotMap(Src: TBitmap; Cell, AngleDeg, OX, OY: Integer): TDotMap;
var
  Lines: array of PRGBTripleArray;
  W, H, I, J, K, X, Y, CX, CY, RowCount, Sum, Cnt: Integer;
  Cs, Sn, U, V, UMin, UMax, VMin, VMax, XC, YC: Double;
begin
  W := Src.Width;
  H := Src.Height;
  Cs := Cos(DegToRad(AngleDeg));
  Sn := Sin(DegToRad(AngleDeg));
  SetLength(Lines, H);
  for Y := 0 to H - 1 do
    Lines[Y] := Src.ScanLine[Y];
  // zakres numerow komorek z czterech rogow bitmapy
  UMin := MaxDouble;
  VMin := MaxDouble;
  UMax := -MaxDouble;
  VMax := -MaxDouble;
  for K := 0 to 3 do
  begin
    XC := OX + (K and 1) * W;
    YC := OY + (K shr 1) * H;
    U := XC * Cs + YC * Sn;
    V := -XC * Sn + YC * Cs;
    if U < UMin then UMin := U;
    if U > UMax then UMax := U;
    if V < VMin then VMin := V;
    if V > VMax then VMax := V;
  end;
  Result.I0 := Floor(UMin / Cell) - 1;
  Result.J0 := Floor(VMin / Cell) - 1;
  Result.Cols := Floor(UMax / Cell) - Result.I0 + 2;
  RowCount := Floor(VMax / Cell) - Result.J0 + 2;
  SetLength(Result.Tone, Result.Cols * RowCount);
  for J := 0 to RowCount - 1 do
    for I := 0 to Result.Cols - 1 do
    begin
      U := (Result.I0 + I + 0.5) * Cell;
      V := (Result.J0 + J + 0.5) * Cell;
      CX := Floor(U * Cs - V * Sn) - OX;
      CY := Floor(U * Sn + V * Cs) - OY;
      Result.Tone[J * Result.Cols + I] := 255;
      // komorka obrocona siega najwyzej 0,71 boku od srodka - dalsze niepotrzebne
      if (CX < -Cell) or (CX > W + Cell) or (CY < -Cell) or (CY > H + Cell) then Continue;
      CX := EnsureRange(CX, 0, W - 1) - Cell div 2;
      CY := EnsureRange(CY, 0, H - 1) - Cell div 2;
      Sum := 0;
      Cnt := 0;
      for Y := Max(0, CY) to Min(H, CY + Cell) - 1 do
        for X := Max(0, CX) to Min(W, CX + Cell) - 1 do
        begin
          Inc(Sum, (Lines[Y][X].R * 299 + Lines[Y][X].G * 587 + Lines[Y][X].B * 114) div 1000);
          Inc(Cnt);
        end;
      if Cnt > 0 then
        Result.Tone[J * Result.Cols + I] := (Sum + Cnt div 2) div Cnt;
    end;
end;

// Piksel wyniku; gx/gy - wspolrzedne w calym zdjeciu.
function DotPixel(const Pr: TDotParams; const Map: TDotMap; gx, gy: Integer): Byte;
var
  U, V, R, Dist: Double;
  I, J: Integer;
begin
  U := (gx + 0.5) * Pr.C + (gy + 0.5) * Pr.S;
  V := -(gx + 0.5) * Pr.S + (gy + 0.5) * Pr.C;
  I := Floor(U / Pr.Cell);
  J := Floor(V / Pr.Cell);
  R := Pr.Radius[Map.Tone[(J - Map.J0) * Map.Cols + I - Map.I0]];
  Dist := Sqrt(Sqr(U - (I + 0.5) * Pr.Cell) + Sqr(V - (J + 0.5) * Pr.Cell));
  if Pr.Soft > 0 then
    Result := Round(255 * (1.0 - EnsureRange(0.5 + (R - Dist) / Pr.Soft, 0.0, 1.0)))
  else if Dist <= R then
    Result := 0
  else
    Result := 255;
end;

procedure DoDotRaster(Bitmap: TBitmap; CellSize, AngleDeg, RadPct, GammaPct, SoftTenths: Integer);
var
  W, H, X, Y, GOX, GOY: Integer;
  Pr: TDotParams;
  Map: TDotMap;
  Line: PRGBTripleArray;
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;
  GOX := EffectOrgX(W);
  GOY := EffectOrgY(H);
  Pr := MakeDotParams(CellSize, AngleDeg, RadPct, GammaPct, SoftTenths);
  Map := BuildDotMap(Bitmap, Max(1, CellSize), AngleDeg, GOX, GOY);
  for Y := 0 to H - 1 do
  begin
    Line := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      C := DotPixel(Pr, Map, X + GOX, Y + GOY);
      Line[X].R := C;
      Line[X].G := C;
      Line[X].B := C;
    end;
  end;
end;

function ShowRasterPunktowyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TRasterPunktowyDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TRasterPunktowyDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;

    // Pelny obraz (pf24bit) do podgladu 100%: ton brany z oryginalu.
    Dlg.FSrcCopy := TBitmap.Create;
    Dlg.FSrcCopy.PixelFormat := pf24bit;
    Dlg.FSrcCopy.Assign(Bitmap);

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
    Dlg.FAngle := Dlg.tbAngle.Position;
    Dlg.FRad := Dlg.tbRad.Position;
    Dlg.FGamma := Dlg.tbGamma.Position;
    Dlg.FSoft := Dlg.tbSoft.Position;
    Dlg.FNavSrc := CreateNavWorkBitmap(Bitmap);
    Dlg.ApplyPreview;
    Dlg.RebuildNav;   // przy otwarciu od razu, bez czekania na zegar

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'RASTERPUNKT2';
      gMacroPending.Params := IntToStr(Dlg.FCell) + '|' + IntToStr(Dlg.FAngle) + '|' +
        IntToStr(Dlg.FRad) + '|' + IntToStr(Dlg.FGamma) + '|' + IntToStr(Dlg.FSoft);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TRasterPunktowyDlg }

procedure TRasterPunktowyDlg.FormCreate(Sender: TObject);
begin
  DoubleBuffered := True;
  FNavTimer := TTimer.Create(Self);
  FNavTimer.Enabled := False;
  FNavTimer.Interval := cNavDelayMs;
  FNavTimer.OnTimer := NavTimerTick;
  tbCell.Position := 8;
  tbAngle.Position := 45;
  tbRad.Position := 100;
  tbGamma.Position := 100;
  tbSoft.Position := 10;
  tbParamChange(Sender);
end;

// Uklad wg reguly okien z dwoma podgladami (2026-12-19): przy zdjeciu
// poziomym suwaki pod podgladami w dwoch kolumnach, inaczej kolumna z lewej
// i podglady z prawej. Przed ShowRasterPunktowyDlg podglady nie maja
// wymiarow - wtedy tylko para OK/Anuluj (inherited).
procedure TRasterPunktowyDlg.RefitButtons;
begin
  inherited;
  if FNavW = 0 then Exit;
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblCell, lblAngle, lblRad, lblGamma, lblSoft],
    [tbCell, tbAngle, tbRad, tbGamma, tbSoft],
    [lblCellVal, lblAngleVal, lblRadVal, lblGammaVal, lblSoftVal],
    btnOK, btnCancel);
end;

procedure TRasterPunktowyDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
  FNavSrc.Free;
  FSrcCopy.Free;
end;

// Jedna procedura dla wszystkich suwakow: etykiety, wartosci i podglad.
procedure TRasterPunktowyDlg.tbParamChange(Sender: TObject);
begin
  lblCellVal.Caption := IntToStr(tbCell.Position);
  lblAngleVal.Caption := IntToStr(tbAngle.Position);
  lblRadVal.Caption := IntToStr(tbRad.Position);
  lblGammaVal.Caption := IntToStr(tbGamma.Position);
  lblSoftVal.Caption := FormatFloat('0.0', tbSoft.Position / 10.0);
  FCell := tbCell.Position;
  FAngle := tbAngle.Position;
  FRad := tbRad.Position;
  FGamma := tbGamma.Position;
  FSoft := tbSoft.Position;
  if FSourceBmp = nil then Exit;
  ApplyPreview;
end;

procedure TRasterPunktowyDlg.ApplyPreview;
begin
  if FSourceBmp = nil then Exit;
  RenderFragment;
  pboxZoom.Invalidate;
  // Podglad 100% na zywo; lewy po zatrzymaniu suwaka (restart zegara), do tego
  // czasu zostaje poprzedni gotowy obraz - bez migotania.
  FNavTimer.Enabled := False;
  FNavTimer.Enabled := True;
end;

procedure TRasterPunktowyDlg.NavTimerTick(Sender: TObject);
begin
  RebuildNav;
end;

// Lewy podglad: ten sam efekt z tymi samymi ustawieniami na zdjeciu do Full HD,
// gotowy obraz pomniejszony do okienka.
procedure TRasterPunktowyDlg.RebuildNav;
var
  Work: TBitmap;
begin
  FNavTimer.Enabled := False;
  if (FNavSrc = nil) or (FWorkingPreview = nil) then Exit;
  Work := TBitmap.Create;
  try
    Work.Assign(FNavSrc);
    DoDotRaster(Work, FCell, FAngle, FRad, FGamma, FSoft);
    ShrinkToPreview(Work, FWorkingPreview);
  finally
    Work.Free;
  end;
  // Poza zaznaczeniem oryginal (uEffectScale). Raz po przeliczeniu, nie przy
  // kazdym rysowaniu - powtarzane zmienialoby wtapiana krawedz.
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  pboxPreview.Invalidate;
end;

procedure TRasterPunktowyDlg.ApplyFull;
begin
  DoDotRaster(FSourceBmp, FCell, FAngle, FRad, FGamma, FSoft);
end;

// Pozycja ramki podgladu 100% w pikselach nawigatora.
function TRasterPunktowyDlg.CursorRect: TRect;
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

procedure TRasterPunktowyDlg.InvalidateNavRect(aRect: TRect);
var
  PW: TWinControl;
begin
  PW := pboxPreview.Parent;
  if (PW = nil) or (PW.Handle = 0) then Exit;
  InflateRect(aRect, 1, 1);
  if aRect.Left < 0 then aRect.Left := 0;
  if aRect.Top < 0 then aRect.Top := 0;
  if aRect.Right > FNavW then aRect.Right := FNavW;
  if aRect.Bottom > FNavH then aRect.Bottom := FNavH;
  OffsetRect(aRect, pboxPreview.Left, pboxPreview.Top);
  InvalidateRect(PW.Handle, @aRect, False);
end;

procedure TRasterPunktowyDlg.RebuildZoom(X, Y: Integer);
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

// Fragment FZoomBmp (1:1) z offsetem FZoomX/FZoomY. Jasnosc komorek z pelnego
// obrazu (FSrcCopy), liczona od nowa tylko po zmianie komorki albo kata.
// Poza obrazem - bialo.
procedure TRasterPunktowyDlg.RenderFragment;
var
  Pr: TDotParams;
  X, Y, gx, gy, SrcW, SrcH, OrgX, OrgY: Integer;
  C: Byte;
  Line: PRGBTripleArray;
begin
  if (FZoomBmp = nil) or (FSrcCopy = nil) then Exit;
  SrcW := FSrcCopy.Width;
  SrcH := FSrcCopy.Height;
  OrgX := EffectOrgX(SrcW);
  OrgY := EffectOrgY(SrcH);
  if (FDotMap.Tone = nil) or (FMapCell <> FCell) or (FMapAngle <> FAngle) then
  begin
    FDotMap := BuildDotMap(FSrcCopy, FCell, FAngle, OrgX, OrgY);
    FMapCell := FCell;
    FMapAngle := FAngle;
  end;
  Pr := MakeDotParams(FCell, FAngle, FRad, FGamma, FSoft);
  for Y := 0 to FZoomBmp.Height - 1 do
  begin
    Line := FZoomBmp.ScanLine[Y];
    gy := FZoomY + Y;
    for X := 0 to FZoomBmp.Width - 1 do
    begin
      gx := FZoomX + X;
      if (gx < 0) or (gx >= SrcW) or (gy < 0) or (gy >= SrcH) then
        C := 255
      else
        C := DotPixel(Pr, FDotMap, gx + OrgX, gy + OrgY);
      Line[X].R := C;
      Line[X].G := C;
      Line[X].B := C;
    end;
  end;
end;

procedure TRasterPunktowyDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ImgX, ImgY: Integer;
begin
  ImgX := Round(X * FSourceBmp.Width / FNavW);
  ImgY := Round(Y * FSourceBmp.Height / FNavH);
  RebuildZoom(ImgX - FZoomW div 2, ImgY - FZoomH div 2);
end;

procedure TRasterPunktowyDlg.pboxZoomPaint(Sender: TObject);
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

procedure TRasterPunktowyDlg.pboxPreviewPaint(Sender: TObject);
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
procedure TRasterPunktowyDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
