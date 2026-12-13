unit frmPartialLoadDlg;

// Okno "Ladowanie czesciowe" (Plik > Otworz, na wzor Photo Impact): miniatura
// calego obrazu z ramka wybranego obszaru. Z siatka klikniecie wybiera pole,
// przeciagniecie - prostokat z pol; bez siatki ramke rysuje sie, przesuwa
// i rozciaga mysza. Pod spodem wymiary i rozmiar w pamieci (24 bity na
// piksel) calego obrazu i wybranego obszaru.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Samples.Spin, uTitleBar;

type
  TPartialDrag = (pdNone, pdNew, pdMove, pdResize, pdCells);

  TPartialLoadDlg = class(TFotoForm)
    lblSelect: TLabel;
    lblX: TLabel;
    pnlPreview: TPanel;
    pboxPreview: TPaintBox;
    chkGrid: TCheckBox;
    spnCols: TSpinEdit;
    spnRows: TSpinEdit;
    grpInfo: TGroupBox;
    lblEntireCap: TLabel;
    lblSelCap: TLabel;
    lblEntireVal: TLabel;
    lblSelVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure chkGridClick(Sender: TObject);
    procedure spnGridChange(Sender: TObject);
  private
    FPreview: TBitmap;
    FImgW, FImgH: Integer;
    FScale: Double;
    FSel: TRect;          // obraz, prawa i dolna krawedz poza obszarem
    FDrag: TPartialDrag;
    FDownPt: TPoint;      // obraz
    FOrigSel: TRect;
    FEdgeL, FEdgeT, FEdgeR, FEdgeB: Boolean;
    FDownCol, FDownRow: Integer;
    function GridCols: Integer;
    function GridRows: Integer;
    function ToImage(X, Y: Integer): TPoint;
    function SelOnPreview: TRect;
    function CellRect(ACol, ARow: Integer): TRect;
    procedure CellAt(const P: TPoint; out ACol, ARow: Integer);
    procedure SnapToGrid;
    procedure HitTest(X, Y: Integer; out L, T, R, B, Inside: Boolean);
    procedure UpdateInfo;
    procedure LayoutDialog;
  public
    destructor Destroy; override;
  end;

// ABitmap - caly wczytany obraz (po obrocie z EXIF i profilu ICC).
// True i ARect (prawa/dolna krawedz poza obszarem) po OK.
function ShowPartialLoadDlg(ABitmap: TBitmap; out ARect: TRect): Boolean;

// Wyciecie prostokata z obrazu pf8bit/pf24bit/pf32bit (wiersze ScanLine,
// bez przeliczania kolorow); inne formaty przez CopyRect. Nowa bitmapa.
function CropBitmapTo(ABitmap: TBitmap; const ARect: TRect): TBitmap;

implementation

{$R *.dfm}

uses
  uI18n;

const
  cPreviewLimit = 400;   // jak podglady w oknach efektow
  cEdgeTol = 4;

function MemSizeText(W, H: Integer): string;
begin
  Result := Format(T('%d × %d pixels, %s KB'),
    [W, H, FormatFloat('#,##0', Int64(W) * H * 3 div 1024)]);
end;

function ShowPartialLoadDlg(ABitmap: TBitmap; out ARect: TRect): Boolean;
var
  Dlg: TPartialLoadDlg;
  PW, PH: Integer;
begin
  ARect := Rect(0, 0, ABitmap.Width, ABitmap.Height);
  Result := False;
  if (ABitmap.Width < 1) or (ABitmap.Height < 1) then Exit;
  Dlg := TPartialLoadDlg.Create(Application);
  try
    // pola liczby kolumn i wierszy nie pozwalaja wpisac wiecej pol niz pikseli;
    // przed FImgW, bo przy FImgW = 0 zmiana pola nie odswieza okna bez podgladu
    Dlg.spnCols.MaxValue := Max(1, Min(16, ABitmap.Width));
    Dlg.spnRows.MaxValue := Max(1, Min(16, ABitmap.Height));
    Dlg.spnCols.Value := Min(Dlg.spnCols.Value, Dlg.spnCols.MaxValue);
    Dlg.spnRows.Value := Min(Dlg.spnRows.Value, Dlg.spnRows.MaxValue);
    Dlg.FImgW := ABitmap.Width;
    Dlg.FImgH := ABitmap.Height;
    Dlg.FScale := Min(1.0, Min(cPreviewLimit / Dlg.FImgW, cPreviewLimit / Dlg.FImgH));
    PW := Max(1, Round(Dlg.FImgW * Dlg.FScale));
    PH := Max(1, Round(Dlg.FImgH * Dlg.FScale));
    Dlg.FPreview := TBitmap.Create;
    Dlg.FPreview.PixelFormat := pf24bit;
    Dlg.FPreview.SetSize(PW, PH);
    SetStretchBltMode(Dlg.FPreview.Canvas.Handle, HALFTONE);
    Dlg.FPreview.Canvas.StretchDraw(Rect(0, 0, PW, PH), ABitmap);

    Dlg.FSel := Rect(0, 0, Dlg.FImgW, Dlg.FImgH);
    Dlg.SnapToGrid;
    Dlg.LayoutDialog;
    Dlg.UpdateInfo;

    Result := Dlg.ShowModal = mrOk;
    if Result then
      ARect := Dlg.FSel;
  finally
    Dlg.Free;
  end;
end;

function CropBitmapTo(ABitmap: TBitmap; const ARect: TRect): TBitmap;
var
  Bpp, Y: Integer;
  R: TRect;
begin
  R := ARect;
  R.Left := EnsureRange(R.Left, 0, ABitmap.Width - 1);
  R.Top := EnsureRange(R.Top, 0, ABitmap.Height - 1);
  R.Right := EnsureRange(R.Right, R.Left + 1, ABitmap.Width);
  R.Bottom := EnsureRange(R.Bottom, R.Top + 1, ABitmap.Height);
  case ABitmap.PixelFormat of
    pf8bit: Bpp := 1;
    pf24bit: Bpp := 3;
    pf32bit: Bpp := 4;
  else
    Bpp := 0;
  end;
  Result := TBitmap.Create;
  try
    if Bpp = 0 then
    begin
      Result.PixelFormat := pf24bit;
      Result.SetSize(R.Width, R.Height);
      Result.Canvas.CopyRect(Rect(0, 0, R.Width, R.Height), ABitmap.Canvas, R);
    end
    else
    begin
      Result.PixelFormat := ABitmap.PixelFormat;
      if ABitmap.PixelFormat = pf8bit then
        Result.Palette := CopyPalette(ABitmap.Palette);
      Result.AlphaFormat := ABitmap.AlphaFormat;
      Result.SetSize(R.Width, R.Height);
      for Y := 0 to R.Height - 1 do
        Move((PByte(ABitmap.ScanLine[R.Top + Y]) + R.Left * Bpp)^,
          Result.ScanLine[Y]^, R.Width * Bpp);
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ TPartialLoadDlg }

destructor TPartialLoadDlg.Destroy;
begin
  FPreview.Free;
  inherited;
end;

function TPartialLoadDlg.GridCols: Integer;
begin
  // nie wiecej pol niz pikseli: inaczej pole ma 0 px (obraz 1 x 1, pasek 1 x 5000)
  Result := EnsureRange(spnCols.Value, 1, Max(1, Min(16, FImgW)));
end;

function TPartialLoadDlg.GridRows: Integer;
begin
  Result := EnsureRange(spnRows.Value, 1, Max(1, Min(16, FImgH)));
end;

function TPartialLoadDlg.ToImage(X, Y: Integer): TPoint;
begin
  Result.X := EnsureRange(Round(X / FScale), 0, FImgW);
  Result.Y := EnsureRange(Round(Y / FScale), 0, FImgH);
end;

function TPartialLoadDlg.SelOnPreview: TRect;
begin
  Result := Rect(Round(FSel.Left * FScale), Round(FSel.Top * FScale),
    Round(FSel.Right * FScale), Round(FSel.Bottom * FScale));
end;

function TPartialLoadDlg.CellRect(ACol, ARow: Integer): TRect;
begin
  Result := Rect(ACol * FImgW div GridCols, ARow * FImgH div GridRows,
    (ACol + 1) * FImgW div GridCols, (ARow + 1) * FImgH div GridRows);
end;

procedure TPartialLoadDlg.CellAt(const P: TPoint; out ACol, ARow: Integer);
begin
  ACol := EnsureRange(P.X * GridCols div FImgW, 0, GridCols - 1);
  ARow := EnsureRange(P.Y * GridRows div FImgH, 0, GridRows - 1);
end;

// Zaznaczenie rozszerzone do pol siatki, w ktorych leza jego rogi.
procedure TPartialLoadDlg.SnapToGrid;
var
  C0, R0, C1, R1: Integer;
begin
  if not chkGrid.Checked then Exit;
  CellAt(FSel.TopLeft, C0, R0);
  CellAt(Point(Max(FSel.Left, FSel.Right - 1), Max(FSel.Top, FSel.Bottom - 1)), C1, R1);
  // cale zdjecie przy wlaczonej siatce: pierwsze pole, jak w Photo Impact
  if (FSel.Left = 0) and (FSel.Top = 0) and (FSel.Right = FImgW) and
     (FSel.Bottom = FImgH) and ((GridCols > 1) or (GridRows > 1)) then
  begin
    C1 := 0;
    R1 := 0;
  end;
  FSel := CellRect(C0, R0);
  FSel.Union(CellRect(C1, R1));
end;

procedure TPartialLoadDlg.HitTest(X, Y: Integer; out L, T, R, B, Inside: Boolean);
var
  S: TRect;
  InX, InY: Boolean;
begin
  S := SelOnPreview;
  InX := (X >= S.Left - cEdgeTol) and (X <= S.Right + cEdgeTol);
  InY := (Y >= S.Top - cEdgeTol) and (Y <= S.Bottom + cEdgeTol);
  L := InY and (Abs(X - S.Left) <= cEdgeTol);
  R := InY and (Abs(X - S.Right) <= cEdgeTol) and not L;
  T := InX and (Abs(Y - S.Top) <= cEdgeTol);
  B := InX and (Abs(Y - S.Bottom) <= cEdgeTol) and not T;
  Inside := (X > S.Left) and (X < S.Right) and (Y > S.Top) and (Y < S.Bottom);
end;

procedure TPartialLoadDlg.UpdateInfo;
begin
  lblEntireVal.Caption := MemSizeText(FImgW, FImgH);
  lblSelVal.Caption := MemSizeText(FSel.Width, FSel.Height);
  spnCols.Enabled := chkGrid.Checked;
  spnRows.Enabled := chkGrid.Checked;
  lblX.Enabled := chkGrid.Checked;
  pboxPreview.Invalidate;
end;

// Uklad z czcionki (AGENTS.md: CtrlGap/RowGap/SectionGap, FitToContent,
// AlignButtonsRight); podglad z proporcji zdjecia, limit 400.
procedure TPartialLoadDlg.LayoutDialog;
var
  M, TH, SpinW, CapW, ValW, X: Integer;
begin
  M := CtrlGap * 3;
  TH := Canvas.TextHeight('Wg');

  lblSelect.SetBounds(M, M, lblSelect.Width, lblSelect.Height);
  pnlPreview.Left := M;
  pnlPreview.Top := lblSelect.Top + lblSelect.Height + CtrlGap;
  pnlPreview.Width := FPreview.Width;
  pnlPreview.Height := FPreview.Height;
  pboxPreview.SetBounds(0, 0, FPreview.Width, FPreview.Height);

  // wiersz siatki: [x] Siatka: [kol] x [wier]
  SpinW := Canvas.TextWidth('000') + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  spnCols.Width := SpinW;
  spnRows.Width := SpinW;
  spnCols.Top := pnlPreview.Top + pnlPreview.Height + SectionGap;
  spnRows.Top := spnCols.Top;
  chkGrid.SetBounds(M, spnCols.Top + (spnCols.Height - TH - CtrlGap) div 2,
    Canvas.TextWidth(chkGrid.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3,
    TH + CtrlGap);
  spnCols.Left := chkGrid.Left + chkGrid.Width + CtrlGap;
  lblX.Left := spnCols.Left + spnCols.Width + CtrlGap * 2;
  lblX.Top := spnCols.Top + (spnCols.Height - lblX.Height) div 2;
  spnRows.Left := lblX.Left + lblX.Width + CtrlGap * 2;

  // ramka Informacje: etykiety w kolumnie, wartosci obok
  CapW := Max(Canvas.TextWidth(lblEntireCap.Caption), Canvas.TextWidth(lblSelCap.Caption));
  ValW := Canvas.TextWidth(MemSizeText(FImgW, FImgH)) + CtrlGap * 2;
  X := CtrlGap * 3;
  lblEntireCap.SetBounds(X, TH + CtrlGap, lblEntireCap.Width, lblEntireCap.Height);
  lblSelCap.SetBounds(X, lblEntireCap.Top + TH + RowGap, lblSelCap.Width, lblSelCap.Height);
  lblEntireVal.SetBounds(X + CapW + SectionGap, lblEntireCap.Top, ValW, TH);
  lblSelVal.SetBounds(lblEntireVal.Left, lblSelCap.Top, ValW, TH);
  grpInfo.Left := M;
  grpInfo.Top := spnCols.Top + spnCols.Height + SectionGap;
  grpInfo.Width := Max(pnlPreview.Width, lblEntireVal.Left + ValW + CtrlGap * 3);
  grpInfo.Height := lblSelVal.Top + TH + CtrlGap * 3;

  btnOK.Top := grpInfo.Top + grpInfo.Height + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(M, M);
  if pnlPreview.Width < grpInfo.Width then
    pnlPreview.Left := M + (grpInfo.Width - pnlPreview.Width) div 2;
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TPartialLoadDlg.pboxPreviewPaint(Sender: TObject);
var
  C: TCanvas;
  I, P: Integer;
  S: TRect;
begin
  C := pboxPreview.Canvas;
  C.Draw(0, 0, FPreview);

  // linie siatki kropkowane, w negatywie - widoczne na kazdym tle
  if chkGrid.Checked then
  begin
    C.Pen.Width := 1;
    C.Pen.Style := psDot;
    C.Pen.Mode := pmNot;
    C.Brush.Style := bsClear;
    for I := 1 to GridCols - 1 do
    begin
      P := Round(I * FImgW div GridCols * FScale);
      C.MoveTo(P, 0);
      C.LineTo(P, FPreview.Height);
    end;
    for I := 1 to GridRows - 1 do
    begin
      P := Round(I * FImgH div GridRows * FScale);
      C.MoveTo(0, P);
      C.LineTo(FPreview.Width, P);
    end;
    C.Pen.Mode := pmCopy;
  end;

  // ramka obszaru: biala ciagla i czarna przerywana
  S := SelOnPreview;
  S.Right := Max(S.Left + 1, S.Right);
  S.Bottom := Max(S.Top + 1, S.Bottom);
  C.Brush.Style := bsClear;
  C.Pen.Width := 1;
  C.Pen.Mode := pmCopy;
  C.Pen.Style := psSolid;
  C.Pen.Color := clWhite;
  C.Rectangle(S);
  C.Pen.Style := psDash;
  C.Pen.Color := clBlack;
  C.Rectangle(S);
  C.Pen.Style := psSolid;
  C.Brush.Style := bsSolid;
end;

procedure TPartialLoadDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Inside: Boolean;
begin
  if Button <> mbLeft then Exit;
  FDownPt := ToImage(X, Y);
  FOrigSel := FSel;
  if chkGrid.Checked then
  begin
    FDrag := pdCells;
    CellAt(FDownPt, FDownCol, FDownRow);
    FSel := CellRect(FDownCol, FDownRow);
    UpdateInfo;
    Exit;
  end;
  HitTest(X, Y, FEdgeL, FEdgeT, FEdgeR, FEdgeB, Inside);
  if FEdgeL or FEdgeT or FEdgeR or FEdgeB then
    FDrag := pdResize
  else if Inside then
    FDrag := pdMove
  else
    FDrag := pdNew;
end;

procedure TPartialLoadDlg.pboxPreviewMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
  C, R, DX, DY: Integer;
  L, T, Rt, B, Inside: Boolean;
  N: TRect;
begin
  P := ToImage(X, Y);
  case FDrag of
    pdNone:
      begin
        if chkGrid.Checked then
          pboxPreview.Cursor := crHandPoint
        else
        begin
          HitTest(X, Y, L, T, Rt, B, Inside);
          if (L and T) or (Rt and B) then pboxPreview.Cursor := crSizeNWSE
          else if (Rt and T) or (L and B) then pboxPreview.Cursor := crSizeNESW
          else if L or Rt then pboxPreview.Cursor := crSizeWE
          else if T or B then pboxPreview.Cursor := crSizeNS
          else if Inside then pboxPreview.Cursor := crSizeAll
          else pboxPreview.Cursor := crCross;
        end;
        Exit;
      end;
    pdCells:
      begin
        CellAt(P, C, R);
        FSel := CellRect(FDownCol, FDownRow);
        FSel.Union(CellRect(C, R));
      end;
    pdNew:
      begin
        N := Rect(Min(FDownPt.X, P.X), Min(FDownPt.Y, P.Y),
          Max(FDownPt.X, P.X), Max(FDownPt.Y, P.Y));
        if (N.Width < 1) or (N.Height < 1) then Exit;
        FSel := N;
      end;
    pdMove:
      begin
        DX := EnsureRange(P.X - FDownPt.X, -FOrigSel.Left, FImgW - FOrigSel.Right);
        DY := EnsureRange(P.Y - FDownPt.Y, -FOrigSel.Top, FImgH - FOrigSel.Bottom);
        FSel := FOrigSel;
        FSel.Offset(DX, DY);
      end;
    pdResize:
      begin
        N := FOrigSel;
        if FEdgeL then N.Left := P.X;
        if FEdgeR then N.Right := P.X;
        if FEdgeT then N.Top := P.Y;
        if FEdgeB then N.Bottom := P.Y;
        N.NormalizeRect;
        if (N.Width < 1) or (N.Height < 1) then Exit;
        FSel := N;
      end;
  end;
  UpdateInfo;
end;

procedure TPartialLoadDlg.pboxPreviewMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    FDrag := pdNone;
end;

procedure TPartialLoadDlg.chkGridClick(Sender: TObject);
begin
  if FImgW = 0 then Exit;   // wczytywanie .dfm
  SnapToGrid;
  UpdateInfo;
end;

procedure TPartialLoadDlg.spnGridChange(Sender: TObject);
begin
  if FImgW = 0 then Exit;   // wczytywanie .dfm
  SnapToGrid;
  UpdateInfo;
end;

end.
