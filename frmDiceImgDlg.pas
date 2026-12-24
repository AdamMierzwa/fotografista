unit frmDiceImgDlg;

// Obraz z kostek do gry: plan ukladanki z prawdziwych kostek (6 poziomow
// jasnosci, z zamalowanymi jedynkami 7). Uzytkownik podaje wielkosc kostki
// w mm i dluzszy bok ukladanki w cm; program liczy z tego kolumny i wiersze.
// Obraz wynikowy ma wymiary z liczby kostek (Cell px na kostke), nie ze zdjecia.
// Komorka = sciana kostki + 1 px biala przerwa. Wzorzec oczka jest jeden
// (maska stamp), wstawiany w calkowitych wspolrzednych - wszystkie oczka
// jednej kostki maja identyczny ksztalt.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, uTitleBar, uPreviewFit;

type
  TDiceImgTile = array of Byte;               // Cell*Cell: 0 = czarne, 255 = biale
  TDiceImgTileMap = array of TDiceImgTile;    // [lv]

  TDiceImgDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblDie: TLabel;
    cbDie: TComboBox;
    lblLong: TLabel;
    tbLong: TTrackBar;
    lblLongVal: TLabel;
    chkBlack: TCheckBox;
    lblInfo: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure SettingChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FZoomBmp: TBitmap;
    FTiles: TDiceImgTileMap;
    FLevels: TArray<Byte>;             // poziom kazdej kostki, wierszami
    FCols, FRows, FCell: Integer;
    FOutW, FOutH: Integer;             // wymiary obrazu wynikowego
    FNavW, FNavH: Integer;
    FZoomX, FZoomY, FZoomW, FZoomH: Integer;
    function DieMM: Integer;
    function LongCM: Integer;
    procedure ApplyPreview;
    procedure UpdateInfo;
    procedure RenderNav;
    function CursorRect: TRect;
    procedure InvalidateNavRect(aRect: TRect);
    procedure RebuildZoom(X, Y: Integer);
    procedure RenderFragment;
  public
    procedure RefitButtons; override;
  end;

function ShowDiceImgDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Uklad z kostek DieMM (mm), dluzszy bok LongCM (cm); BlackOnes - najciemniejsze
// miejsca z zamalowanych jedynek. Zmienia wymiary Bitmap.
procedure DoDiceMosaic(Bitmap: TBitmap; DieMM, LongCM: Integer; BlackOnes: Boolean);
// Krok makra "mm|cm|0/1"; sama liczba = makro sprzed zmiany (komorka w px).
procedure DoDiceImageFromStr(Bitmap: TBitmap; const Params: string);
procedure DoDiceImage(Bitmap: TBitmap; CellSize: Integer);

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
  DICE_IMG_LEVELS = 6;     // poziomy jasnosci = 1..6 oczek
  cDieSizes: array[0..4] of Integer = (8, 10, 12, 14, 16);   // mm
  cDieDefault = 2;         // 12 mm
  cLongStep = 5;           // suwak dluzszego boku: co 5 cm
  cLongMin = 30;           // cm
  cLongMax = 200;
  cDiceMany = 5000;        // powyzej: uwaga, ze to duzo do ulozenia
  cDiceFew = 1000;         // ponizej: uwaga, ze szczegoly znikna
  cNoteMany = 'That is a lot of dice to lay out. You can use larger dice or make the picture smaller.';
  cNoteFew = 'With so few dice, fine details will be lost. You can use smaller dice or make the picture larger.';

// Wzorzec oczka dla rozmiaru komorki (cell = sciana + 1 px przerwa).
// Sciana F = Cell - 1, srodek M = (F - 1) div 2 (dla parzystych Cell, czyli
// nieparzystego F, srodek wzoru lezy dokladnie na pikselu).
// R = Round(F / 11), zmniejszane tak, by oczka mialy co najmniej 3 px marginesu od
// krawedzi sciany (odstep miedzy oczkami sasiednich kostek = 2*3+1 = 7 px).
// Od 24 px wzwyz; mniejsze komorki wymagalyby krzyzykow (R=1) lub mniejszego marginesu.
// Thr = R*R + R div 2 (kolo); odstep srodkow D = 2R + 2 (1 px przerwy).
// Dla 24 i 32 px: R = 2 / 3, Thr = 5 / 10, D = 6 / 8.
procedure DiceImgPipParams(CellSize: Integer; out Thr, R, D: Integer);
var
  F, M: Integer;
begin
  F := CellSize - 1;
  M := (F - 1) div 2;
  R := Max(1, Round(F / 11));
  while (R > 1) and (M - (2 * R + 2) - R < 3) do
    Dec(R);
  Thr := R * R + R div 2;
  D := 2 * R + 2;
end;

// Kafle kostek: dla kazdego poziomu lv (n = 6 - lv oczek) tablica Cell*Cell.
// Ostatni kafel (n = 0) = jedynka zamalowana na czarno, tylko DoDiceMosaic.
// Ostatnia kolumna i wiersz komorki = biala przerwa (255).
procedure BuildDiceImgTiles(CellSize: Integer; out Tiles: TDiceImgTileMap);
var
  Face, Thr, R, D, M, lv, n: Integer;
  Tl: TDiceImgTile;
  ti, tj: Integer;

  procedure Stamp(CX, CY: Integer);
  var
    sx, sy: Integer;
  begin
    for sy := -R to R do
      for sx := -R to R do
        if sx * sx + sy * sy <= Thr then
          Tl[(CY + sy) * CellSize + (CX + sx)] := 255;
  end;

  procedure Pips(N: Integer);
  begin
    case N of
      1: Stamp(M, M);
      2: begin Stamp(M + D, M - D); Stamp(M - D, M + D); end;
      3: begin Stamp(M + D, M - D); Stamp(M, M); Stamp(M - D, M + D); end;
      4: begin Stamp(M - D, M - D); Stamp(M + D, M - D); Stamp(M - D, M + D); Stamp(M + D, M + D); end;
      5: begin Stamp(M - D, M - D); Stamp(M + D, M - D); Stamp(M, M); Stamp(M - D, M + D); Stamp(M + D, M + D); end;
      6: begin Stamp(M - D, M - D); Stamp(M - D, M); Stamp(M - D, M + D);
           Stamp(M + D, M - D); Stamp(M + D, M); Stamp(M + D, M + D); end;
    end;
  end;

begin
  DiceImgPipParams(CellSize, Thr, R, D);
  Face := CellSize - 1;
  M := (Face - 1) div 2;
  SetLength(Tiles, DICE_IMG_LEVELS + 1);
  for lv := 0 to DICE_IMG_LEVELS do
  begin
    n := DICE_IMG_LEVELS - lv;
    SetLength(Tl, CellSize * CellSize);
    for tj := 0 to CellSize - 1 do
      for ti := 0 to CellSize - 1 do
        if (ti = Face) or (tj = Face) then
          Tl[tj * CellSize + ti] := 255
        else
          Tl[tj * CellSize + ti] := 0;
    Pips(n);
    Tiles[lv] := Copy(Tl, 0, Length(Tl));
  end;
end;

// Makra sprzed 2026-12-23: komorka w pikselach, wymiary zdjecia bez zmian.
procedure DoDiceImage(Bitmap: TBitmap; CellSize: Integer);
var
  GPX, GPY: Integer;
  W, H, cols, rows, lv, ti, tj, ti2, tj2, X, Y, gray: Integer;
  tiles: TDiceImgTileMap;
  small: TBitmap;
  smallLines: array of PRGBTripleArray;
  outLines: array of PRGBTripleArray;
  C: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  BuildDiceImgTiles(CellSize, tiles);

  // Sufit: czesciowa kostka przy krawedzi jest renderowana w calosci.
  // siatka od rogu calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  if EffectGridPad(W, H, CellSize, CellSize, GPX, GPY) then
  begin
    EffectAlignedRun(Bitmap, CellSize, CellSize,
      procedure(B: TBitmap) begin DoDiceImage(B, CellSize); end);
    Exit;
  end;
  cols := (W + CellSize - 1) div CellSize;
  rows := (H + CellSize - 1) div CellSize;

  small := TBitmap.Create;
  try
    small.PixelFormat := pf24bit;
    small.SetSize(cols, rows);
    SetStretchBltMode(small.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(small.Canvas.Handle, 0, 0, nil);
    small.Canvas.StretchDraw(Rect(0, 0, cols, rows), Bitmap);

    SetLength(smallLines, rows);
    for Y := 0 to rows - 1 do
      smallLines[Y] := small.ScanLine[Y];

    SetLength(outLines, H);
    for Y := 0 to H - 1 do
      outLines[Y] := Bitmap.ScanLine[Y];

    for tj2 := 0 to rows - 1 do
      for ti2 := 0 to cols - 1 do
      begin
        gray := (smallLines[tj2][ti2].R * 299 + smallLines[tj2][ti2].G * 587
          + smallLines[tj2][ti2].B * 114) div 1000;
        lv := Trunc((255 - gray) * DICE_IMG_LEVELS / 256);
        if lv < 0 then lv := 0;
        if lv > DICE_IMG_LEVELS - 1 then lv := DICE_IMG_LEVELS - 1;

        for tj := 0 to CellSize - 1 do
        begin
          Y := tj2 * CellSize + tj;
          if Y >= H then Break;
          for ti := 0 to CellSize - 1 do
          begin
            X := ti2 * CellSize + ti;
            if X >= W then Break;
            C := tiles[lv][tj * CellSize + ti];
            outLines[Y][X].R := C;
            outLines[Y][X].G := C;
            outLines[Y][X].B := C;
          end;
        end;
      end;
  finally
    small.Free;
  end;
end;

// Kolumny i wiersze: dluzszy bok z wymiarow, krotszy z proporcji zdjecia
// (zaokraglony do calej kostki). Przy bardzo duzych ukladankach mniejsza
// komorka, zeby obraz nie przekraczal ok. 6000 px.
procedure DiceGrid(W, H, DieMM, LongCM: Integer; out Cols, Rows, Cell: Integer);
var
  N: Integer;
begin
  N := Max(1, Round(LongCM * 10 / DieMM));
  if W >= H then
  begin
    Cols := N;
    Rows := Max(1, Round(N * H / W));
  end
  else
  begin
    Rows := N;
    Cols := Max(1, Round(N * W / H));
  end;
  if N <= 150 then
    Cell := 32
  else
    Cell := 24;
end;

// Poziom kazdej kostki (0 = szesc oczek ... 5 = jedno, 6 = zamalowana jedynka).
function DiceLevels(Src: TBitmap; Cols, Rows: Integer; BlackOnes: Boolean): TArray<Byte>;
var
  Map: TBitmap;
  Line: PRGBTripleArray;
  X, Y, Gray, N: Integer;
begin
  N := DICE_IMG_LEVELS + Ord(BlackOnes);
  SetLength(Result, Cols * Rows);
  Map := TBitmap.Create;
  try
    Map.PixelFormat := pf24bit;
    Map.SetSize(Cols, Rows);
    SetStretchBltMode(Map.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Map.Canvas.Handle, 0, 0, nil);
    Map.Canvas.StretchDraw(Rect(0, 0, Cols, Rows), Src);
    for Y := 0 to Rows - 1 do
    begin
      Line := Map.ScanLine[Y];
      for X := 0 to Cols - 1 do
      begin
        Gray := (Line[X].R * 299 + Line[X].G * 587 + Line[X].B * 114) div 1000;
        Result[Y * Cols + X] := EnsureRange((255 - Gray) * N div 256, 0, N - 1);
      end;
    end;
  finally
    Map.Free;
  end;
end;

procedure DoDiceMosaic(Bitmap: TBitmap; DieMM, LongCM: Integer; BlackOnes: Boolean);
var
  Cols, Rows, Cell, X, Y, TX, TY: Integer;
  Levels: TArray<Byte>;
  Tiles: TDiceImgTileMap;
  Tile: TDiceImgTile;
  Line: PRGBTripleArray;
  C: Byte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  DiceGrid(Bitmap.Width, Bitmap.Height, DieMM, LongCM, Cols, Rows, Cell);
  Levels := DiceLevels(Bitmap, Cols, Rows, BlackOnes);
  BuildDiceImgTiles(Cell, Tiles);
  Bitmap.PixelFormat := pf24bit;
  Bitmap.SetSize(Cols * Cell, Rows * Cell);
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Line := Bitmap.ScanLine[Y];
    TY := (Y mod Cell) * Cell;
    for X := 0 to Cols - 1 do
    begin
      Tile := Tiles[Levels[(Y div Cell) * Cols + X]];
      for TX := 0 to Cell - 1 do
      begin
        C := Tile[TY + TX];
        Line[X * Cell + TX].R := C;
        Line[X * Cell + TX].G := C;
        Line[X * Cell + TX].B := C;
      end;
    end;
  end;
end;

procedure DoDiceImageFromStr(Bitmap: TBitmap; const Params: string);
var
  P: TArray<string>;
begin
  P := Params.Split(['|']);
  if Length(P) >= 3 then
    DoDiceMosaic(Bitmap,
      EnsureRange(StrToIntDef(P[0], cDieSizes[cDieDefault]), cDieSizes[0], cDieSizes[High(cDieSizes)]),
      EnsureRange(StrToIntDef(P[1], 100), cLongMin, cLongMax), P[2] = '1')
  else
    // przedzial dawnego suwaka; brak liczby = dawna wartosc domyslna
    DoDiceImage(Bitmap, EnsureRange(StrToIntDef(Params, 32), 24, 64));
end;

function ShowDiceImgDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TDiceImgDlg;
  Scale: Double;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TDiceImgDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;

    // Podglady: proporcje zdjecia, dluzszy bok do 400 px.
    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    Dlg.FNavW := Max(1, Round(Bitmap.Width * Scale));
    Dlg.FNavH := Max(1, Round(Bitmap.Height * Scale));
    Dlg.FZoomW := Dlg.FNavW;
    Dlg.FZoomH := Dlg.FNavH;

    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(Dlg.FNavW, Dlg.FNavH);
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(Dlg.FNavW, Dlg.FNavH);

    // Tylko wymiary podgladow; polozenie wszystkiego liczy RefitButtons
    // (LayoutDualPreview) przy pokazaniu okna, zmianie czcionki i jezyka.
    Dlg.pboxPreview.Width := Dlg.FNavW;
    Dlg.pboxPreview.Height := Dlg.FNavH;
    Dlg.pboxZoom.Width := Dlg.FNavW;
    Dlg.pboxZoom.Height := Dlg.FNavH;

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      DoDiceMosaic(Bitmap, Dlg.DieMM, Dlg.LongCM, Dlg.chkBlack.Checked);
      gMacroPending.Code := 'DICEIMG';
      gMacroPending.Params := Format('%d|%d|%d',
        [Dlg.DieMM, Dlg.LongCM, Ord(Dlg.chkBlack.Checked)]);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TDiceImgDlg }

// Uklad wg reguly okien z dwoma podgladami (2026-12-19): przy zdjeciu
// poziomym kontrolki pod podgladami, inaczej kolumna z lewej i podglady
// z prawej. Napis z liczba kostek ma stala wysokosc (najdluzszy wariant),
// zeby okno nie zmienialo rozmiaru przy ruchu suwaka. Przed pokazaniem okna
// podglady nie maja wymiarow - wtedy tylko para OK/Anuluj (inherited).
procedure TDiceImgDlg.RefitButtons;
var
  ColW, NeedH: Integer;
  Counts: string;

  procedure Measure(const S: string);
  var
    R: TRect;
  begin
    R := Rect(0, 0, ColW, 0);
    DrawText(Canvas.Handle, PChar(S), Length(S), R,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    NeedH := Max(NeedH, R.Bottom);
  end;

begin
  inherited;
  if FNavW = 0 then Exit;
  ColW := SliderColumnW(Self);

  Canvas.Font.Assign(cbDie.Font);
  cbDie.Width := Canvas.TextWidth('00 mm') + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  Canvas.Font.Assign(chkBlack.Font);
  chkBlack.Height := Canvas.TextHeight('Wg') + CtrlGap;
  chkBlack.Width := Canvas.TextWidth(chkBlack.Caption)
    + GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 2;

  NeedH := 0;
  Canvas.Font.Assign(lblInfo.Font);
  Counts := T('Number of dice:') + ' 00000'#$00A0'(000'#$00A0#$00D7#$00A0'000)' + sLineBreak +
    Format(T('Ones to black out: %d'), [10000]) + sLineBreak + sLineBreak;
  Measure(Counts + T(cNoteMany));
  Measure(Counts + T(cNoteFew));
  Canvas.Font.Assign(Font);
  lblInfo.Height := NeedH;
  UpdateInfo;

  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblLong],
    [tbLong],
    [lblLongVal],
    btnOK, btnCancel, [DualCell(lblDie, cbDie), DualCell(nil, chkBlack),
      DualCell(nil, lblInfo)], 1);
end;

procedure TDiceImgDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  // Bufor ekranu formy (podglady bez migania) - jak w TDiceDlg.
  DoubleBuffered := True;
  for I := 0 to High(cDieSizes) do
    cbDie.Items.Add(IntToStr(cDieSizes[I]) + ' mm');
  cbDie.ItemIndex := cDieDefault;
  lblLongVal.Caption := IntToStr(LongCM);
end;

procedure TDiceImgDlg.FormDestroy(Sender: TObject);
begin
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

function TDiceImgDlg.DieMM: Integer;
begin
  Result := cDieSizes[EnsureRange(cbDie.ItemIndex, 0, High(cDieSizes))];
end;

function TDiceImgDlg.LongCM: Integer;
begin
  Result := tbLong.Position * cLongStep;
end;

procedure TDiceImgDlg.SettingChange(Sender: TObject);
begin
  lblLongVal.Caption := IntToStr(LongCM);
  if FSourceBmp = nil then Exit;
  ApplyPreview;
end;

// Liczba kostek z ukladem, jedynki do zamalowania i po pustym wierszu
// ewentualna uwaga. Liczby z twardymi spacjami - przechodza do nowego
// wiersza w calosci.
procedure TDiceImgDlg.UpdateInfo;
var
  S: string;
  N, Ones: Integer;
  Lv: Byte;
begin
  N := FCols * FRows;
  S := T('Number of dice:') + ' ' +
    Format('%d'#$00A0'(%d'#$00A0#$00D7#$00A0'%d)', [N, FCols, FRows]);
  if chkBlack.Checked then
  begin
    Ones := 0;
    for Lv in FLevels do
      if Lv = DICE_IMG_LEVELS then
        Inc(Ones);
    S := S + sLineBreak + Format(T('Ones to black out: %d'), [Ones]);
  end;
  if N > cDiceMany then
    S := S + sLineBreak + sLineBreak + T(cNoteMany)
  else if N < cDiceFew then
    S := S + sLineBreak + sLineBreak + T(cNoteFew);
  lblInfo.Caption := S;
end;

procedure TDiceImgDlg.ApplyPreview;
var
  CX, CY: Double;
begin
  if FWorkingPreview = nil then Exit;
  // podglad 100% zostaje w tym samym miejscu motywu (na starcie: srodek)
  CX := 0.5;
  CY := 0.5;
  if FOutW > 0 then
  begin
    CX := (FZoomX + FZoomW / 2) / FOutW;
    CY := (FZoomY + FZoomH / 2) / FOutH;
  end;
  DiceGrid(FSourceBmp.Width, FSourceBmp.Height, DieMM, LongCM, FCols, FRows, FCell);
  FOutW := FCols * FCell;
  FOutH := FRows * FCell;
  FLevels := DiceLevels(FSourceBmp, FCols, FRows, chkBlack.Checked);
  BuildDiceImgTiles(FCell, FTiles);
  FZoomX := EnsureRange(Round(CX * FOutW - FZoomW / 2), 0, Max(0, FOutW - FZoomW));
  FZoomY := EnsureRange(Round(CY * FOutH - FZoomH / 2), 0, Max(0, FOutH - FZoomH));
  UpdateInfo;
  RenderNav;
  RenderFragment;
  pboxZoom.Invalidate;
  pboxPreview.Invalidate;
end;

// Pozycja ramki podgladu 100% w pikselach nawigatora.
function TDiceImgDlg.CursorRect: TRect;
begin
  Result.Left := Max(0, MulDiv(FZoomX, FNavW, FOutW));
  Result.Top := Max(0, MulDiv(FZoomY, FNavH, FOutH));
  Result.Right := Min(FNavW, MulDiv(FZoomX + FZoomW, FNavW, FOutW));
  Result.Bottom := Min(FNavH, MulDiv(FZoomY + FZoomH, FNavH, FOutH));
end;

procedure TDiceImgDlg.InvalidateNavRect(aRect: TRect);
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

procedure TDiceImgDlg.RebuildZoom(X, Y: Integer);
var
  R, C: TRect;
begin
  if (FZoomBmp = nil) or (FOutW = 0) then Exit;
  X := EnsureRange(X, 0, Max(0, FOutW - FZoomW));
  Y := EnsureRange(Y, 0, Max(0, FOutH - FZoomH));
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  R := CursorRect;
  FZoomX := X;
  FZoomY := Y;
  RenderFragment;
  C := CursorRect;
  InvalidateNavRect(Rect(Min(R.Left, C.Left), Min(R.Top, C.Top),
    Max(R.Right, C.Right), Max(R.Bottom, C.Bottom)));
  pboxZoom.Invalidate;
end;

// Podglad calosci = gotowy obraz pomniejszony do miniatury. Piksel miniatury to
// srednia z odpowiadajacego mu prostokata wyniku, liczona z poziomow i kafli
// bez ukladania calego obrazu (sumy czesciowe kafla).
procedure TDiceImgDlg.RenderNav;
var
  S1, X, Y, I, J, Lv, Gray, Sum, Area: Integer;
  X0, X1, Y0, Y1, GX, GY, EX, EY, TX0, TX1, TY0, TY1: Integer;
  Acc: array of TArray<Integer>;   // [poziom][(Cell + 1) * (Cell + 1)]: ile bialych
  Line: PRGBTripleArray;
begin
  S1 := FCell + 1;
  SetLength(Acc, Length(FTiles));
  for Lv := 0 to High(FTiles) do
  begin
    SetLength(Acc[Lv], S1 * S1);
    for J := 1 to FCell do
      for I := 1 to FCell do
        Acc[Lv][J * S1 + I] := Acc[Lv][(J - 1) * S1 + I] + Acc[Lv][J * S1 + I - 1]
          - Acc[Lv][(J - 1) * S1 + I - 1] + FTiles[Lv][(J - 1) * FCell + I - 1] div 255;
  end;

  for Y := 0 to FNavH - 1 do
  begin
    Line := FWorkingPreview.ScanLine[Y];
    Y0 := Min(FOutH - 1, MulDiv(Y, FOutH, FNavH));
    Y1 := Min(FOutH, Max(Y0 + 1, MulDiv(Y + 1, FOutH, FNavH)));
    for X := 0 to FNavW - 1 do
    begin
      X0 := Min(FOutW - 1, MulDiv(X, FOutW, FNavW));
      X1 := Min(FOutW, Max(X0 + 1, MulDiv(X + 1, FOutW, FNavW)));
      Sum := 0;
      GY := Y0;
      while GY < Y1 do
      begin
        J := GY div FCell;
        EY := Min((J + 1) * FCell, Y1);
        TY0 := (GY - J * FCell) * S1;
        TY1 := (EY - J * FCell) * S1;
        GX := X0;
        while GX < X1 do
        begin
          I := GX div FCell;
          EX := Min((I + 1) * FCell, X1);
          TX0 := GX - I * FCell;
          TX1 := EX - I * FCell;
          Lv := FLevels[J * FCols + I];
          Inc(Sum, Acc[Lv][TY1 + TX1] - Acc[Lv][TY0 + TX1]
            - Acc[Lv][TY1 + TX0] + Acc[Lv][TY0 + TX0]);
          GX := EX;
        end;
        GY := EY;
      end;
      Area := (X1 - X0) * (Y1 - Y0);
      Gray := (Sum * 255 + Area div 2) div Area;
      Line[X].R := Gray;
      Line[X].G := Gray;
      Line[X].B := Gray;
    end;
  end;
end;

// Fragment FZoomBmp (1:1) z offsetem FZoomX/FZoomY w obrazie wynikowym.
// Poza obrazem - bialo.
procedure TDiceImgDlg.RenderFragment;
var
  X, Y, GX, GY: Integer;
  Line: PRGBTripleArray;
  C: Byte;
begin
  if (FZoomBmp = nil) or (FOutW = 0) then Exit;
  for Y := 0 to FZoomBmp.Height - 1 do
  begin
    Line := FZoomBmp.ScanLine[Y];
    GY := FZoomY + Y;
    for X := 0 to FZoomBmp.Width - 1 do
    begin
      GX := FZoomX + X;
      if (GX >= FOutW) or (GY >= FOutH) then
        C := 255
      else
        C := FTiles[FLevels[(GY div FCell) * FCols + GX div FCell]]
          [(GY mod FCell) * FCell + GX mod FCell];
      Line[X].R := C;
      Line[X].G := C;
      Line[X].B := C;
    end;
  end;
end;

procedure TDiceImgDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  RebuildZoom(MulDiv(X, FOutW, FNavW) - FZoomW div 2,
    MulDiv(Y, FOutH, FNavH) - FZoomH div 2);
end;

procedure TDiceImgDlg.pboxZoomPaint(Sender: TObject);
begin
  pboxZoom.Canvas.Brush.Color := ThemeFace;
  pboxZoom.Canvas.FillRect(pboxZoom.ClientRect);
  DrawZoomBitmap(pboxZoom.Canvas, FZoomBmp, FZoomW, FZoomH, chkZoom2.Checked);
end;

procedure TDiceImgDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, FWorkingPreview);
    if FOutW > 0 then
    begin
      R := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(R);
      Brush.Style := bsSolid;
      Brush.Color := clWhite;
      FrameRect(Rect(R.Left - 1, R.Top - 1, R.Right + 1, R.Bottom + 1));
    end;
  end;
end;

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TDiceImgDlg.chkZoom2Click(Sender: TObject);
begin
  ToggleZoom2(chkZoom2, pboxZoom, FOutW, FOutH, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

end.
