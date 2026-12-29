unit frmFingerDlg;

// Palec na obiektywie (2026-12-25): palec wskazuje klikniecie w niego albo linia
// z kilku klikniec wzdluz jego brzegu (jak zagiecie w Odnawianiu starej
// odbitki); reszte liczy uFingerFix. Calkiem zasloniete miejsce
// wypelnia faktura z miejsca obok palca albo wskazanego kliknieciem; mozna je
// tez uciac (przesuwana linia ciecia). Bez makra: na kazdym zdjeciu palec jest
// gdzie indziej.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar, uI18n, uFingerFix;

type
  TFingerDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rbFinger: TRadioButton;
    rbLine: TRadioButton;
    lblFinger: TLabel;
    lblLine: TLabel;
    rbTexture: TRadioButton;
    lblTexture: TLabel;
    chkCrop: TCheckBox;
    lblCrop: TLabel;
    btnClearLine: TButton;
    lblRecover: TLabel;
    lblDarken: TLabel;
    tbRecover: TTrackBar;
    tbDarken: TTrackBar;
    lblValRecover: TLabel;
    lblValDarken: TLabel;
    chkFill: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure rbModeClick(Sender: TObject);
    procedure SliderChange(Sender: TObject);
    procedure chkFillClick(Sender: TObject);
    procedure chkCropClick(Sender: TObject);
    procedure pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure btnClearLineClick(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxPreviewMouseLeave(Sender: TObject);
  private
    FFixer: TFingerFixer;
    FGuide: TFingerFixer;         // tylko ksztalt rysowanej linii
    FSourceBmp: TBitmap;          // zdjecie w pelnej wielkosci, tylko do odczytu
    FWorkBmp: TBitmap;            // pomniejszone, na nim liczony jest podglad
    FResultBmp: TBitmap;
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FPtX, FPtY: TArray<Double>;   // punkty linii granicznej, ulamki obrazu
    FHover: Boolean;              // mysz nad podgladem: linia widoczna
    FClicked: Boolean;            // palec wskazany kliknieciem
    FClickX, FClickY: Double;
    FDirty: Boolean;              // punkty zmienione, palec wyznaczyc od nowa
    FPicked: Boolean;             // faktura ze wskazanego miejsca
    FPickX, FPickY: Double;
    FPlanDirty: Boolean;          // linia zmieniona, fakture zaplanowac od nowa
    FCut: Double;                 // ile zdjecia zostaje, od krawedzi bez palca
    FCutDrag: Boolean;
    FNode: Integer;               // punkt linii pod kursorem albo -1
    FNodeDrag: Boolean;
    FGrabX, FGrabY: Integer;      // od kursora do srodka chwyconego punktu
    procedure ShowResult;
    procedure ApplyPreview;
    procedure UpdateFinger;
    procedure Recalc;
    procedure ShowNotes;
    procedure PlanTexture;
    procedure AskForTexture;
    procedure PickTexture(X, Y: Integer);
    function CutPixel: Integer;
    function NearCut(X, Y: Integer): Boolean;
    function CutRect(AWidth, AHeight: Integer): TRect;
    procedure DrawCut(C: TCanvas);
    procedure DrawSource(C: TCanvas);
    procedure FindFinger(X, Y: Integer);
    function NodeAt(X, Y: Integer): Integer;
    procedure MoveNode(X, Y: Integer);
    procedure EditLine(Button: TMouseButton; X, Y: Integer);
    procedure LineChanged;
    procedure DrawLine(C: TCanvas);
  public
    procedure RefitButtons; override;
  end;

// ACrop = co zostaje ze zdjecia (prawa i dolna krawedz juz poza nim); ucina fMain,
// bo razem ze zdjeciem ida maski.
function ShowFingerDlg(Bitmap: TBitmap; out ACrop: TRect;
  out ElapsedSec: Double): Boolean;

implementation

uses
  uMacros, uEffectScale;

{$R *.dfm}

procedure ShrinkTo(Src, Dst: TBitmap; AWidth, AHeight: Integer);
begin
  Dst.PixelFormat := pf24bit;
  Dst.SetSize(AWidth, AHeight);
  SetStretchBltMode(Dst.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(Dst.Canvas.Handle, 0, 0, nil);
  StretchBlt(Dst.Canvas.Handle, 0, 0, AWidth, AHeight, Src.Canvas.Handle,
    0, 0, Src.Width, Src.Height, SRCCOPY);
end;

function ShowFingerDlg(Bitmap: TBitmap; out ACrop: TRect;
  out ElapsedSec: Double): Boolean;
const
  // wiekszy niz zwykle 400: w brzeg palca trzeba trafic mysza
  cMaxW = 640.0;
  cMaxH = 520.0;
  cWorkSide = 1280.0;
var
  Dlg: TFingerDlg;
  Scale: Double;
  PW, PH: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  ACrop := Rect(0, 0, 0, 0);
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Dlg := TFingerDlg.Create(Application);
  try
    TranslateForm(Dlg);
    Dlg.FSourceBmp := Bitmap;
    Scale := Min(1.0, cWorkSide / Max(Bitmap.Width, Bitmap.Height));
    ShrinkTo(Bitmap, Dlg.FWorkBmp, Max(1, Round(Bitmap.Width * Scale)),
      Max(1, Round(Bitmap.Height * Scale)));
    Dlg.FResultBmp.Assign(Dlg.FWorkBmp);

    Scale := Min(1.0, Min(cMaxW / Bitmap.Width, cMaxH / Bitmap.Height));
    PW := Max(1, Round(Bitmap.Width * Scale));
    PH := Max(1, Round(Bitmap.Height * Scale));
    ShrinkTo(Dlg.FWorkBmp, Dlg.FOriginalPreview, PW, PH);

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, PW, PH);
    Dlg.pboxPreview.Width := PW;
    Dlg.pboxPreview.Height := PH;
    // uklad liczy RefitButtons (TFotoForm.DoShow)
    Dlg.ShowResult;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Screen.Cursor := crHourGlass;
      try
        if Dlg.FDirty then
          Dlg.UpdateFinger;
        if not Dlg.FFixer.Found then Exit;
        if Dlg.FPlanDirty and Dlg.chkFill.Checked then
          Dlg.PlanTexture;
        Dlg.FFixer.Apply(Bitmap, Dlg.tbRecover.Position, Dlg.tbDarken.Position);
        if Dlg.chkFill.Checked then
          Dlg.FFixer.FillTexture(Bitmap);
        ACrop := Rect(0, 0, Bitmap.Width, Bitmap.Height);
        if Dlg.chkCrop.Checked then
          ACrop := Dlg.CutRect(Bitmap.Width, Bitmap.Height);
      finally
        Screen.Cursor := crDefault;
      end;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TFingerDlg }

procedure TFingerDlg.FormCreate(Sender: TObject);
begin
  FFixer := TFingerFixer.Create;
  FGuide := TFingerFixer.Create;
  FWorkBmp := TBitmap.Create;
  FResultBmp := TBitmap.Create;
  FOriginalPreview := TBitmap.Create;
  FWorkingPreview := TBitmap.Create;
  // najpierw palec: bez niego nie ma czego liczyc
  btnOK.Enabled := False;
  btnClearLine.Enabled := False;
  chkCrop.Enabled := False;
  FCut := 1.0;
  FNode := -1;
end;

procedure TFingerDlg.FormDestroy(Sender: TObject);
begin
  FFixer.Free;
  FGuide.Free;
  FWorkBmp.Free;
  FResultBmp.Free;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TFingerDlg.PlanTexture;
begin
  FPlanDirty := False;
  if FFixer.PlanTexture(FWorkBmp, FPicked, FPickX, FPickY) then
    lblTexture.Caption := T('Click the place to take the texture from. Its outline is shown in the preview.')
  else if FPicked then
    lblTexture.Caption := T('No texture can be taken here. Click a larger uniform area away from the finger.')
  else
    lblTexture.Caption := T('No uniform area next to the finger. Click the place to take the texture from.');
end;

procedure TFingerDlg.ShowResult;
begin
  if FOriginalPreview.Width = 0 then Exit;
  ShrinkTo(FResultBmp, FWorkingPreview, FOriginalPreview.Width,
    FOriginalPreview.Height);
  pboxPreview.Invalidate;
end;

// Palec z linii albo z klikniecia w niego. Bez jednego i drugiego (takze przy
// jednym punkcie linii) zdjecie zostaje bez zmian.
procedure TFingerDlg.UpdateFinger;
var
  OldSide: Integer;
begin
  FDirty := False;
  FPlanDirty := True;
  OldSide := FFixer.Side;
  if (Length(FPtX) = 0) and FClicked then
    FFixer.Analyse(FSourceBmp, FClickX, FClickY)
  else
    FFixer.SetLine(FSourceBmp, FPtX, FPtY);
  btnOK.Enabled := FFixer.Found;
  chkCrop.Enabled := FFixer.Found;
  if not FFixer.Found or (FFixer.Side <> OldSide) then
    chkCrop.Checked := False;
end;

procedure TFingerDlg.ApplyPreview;
begin
  if FFixer = nil then Exit;
  if FDirty then
    UpdateFinger;
  FResultBmp.Assign(FWorkBmp);
  if FFixer.Found then
  begin
    if FPlanDirty and chkFill.Checked then
      PlanTexture;
    FFixer.Apply(FResultBmp, tbRecover.Position, tbDarken.Position);
    if chkFill.Checked then
      FFixer.FillTexture(FResultBmp);
  end;
  ShowResult;
end;

procedure TFingerDlg.Recalc;
begin
  Screen.Cursor := crHourGlass;
  try
    ApplyPreview;
  finally
    Screen.Cursor := crDefault;
  end;
  ShowNotes;
  RefitButtons;
end;

procedure TFingerDlg.SliderChange(Sender: TObject);
begin
  lblValRecover.Caption := IntToStr(tbRecover.Position);
  lblValDarken.Caption := IntToStr(tbDarken.Position);
  ApplyPreview;
end;

procedure TFingerDlg.chkFillClick(Sender: TObject);
begin
  if rbTexture.Checked and not chkFill.Checked then
    rbFinger.Checked := True;
  ApplyPreview;
  AskForTexture;
end;

// Obok palca nie ma skad wziac faktury: nastepne klikniecie ja wskaze
procedure TFingerDlg.AskForTexture;
begin
  if FFixer.Found and chkFill.Checked and not FFixer.HasTexture then
    rbTexture.Checked := True;
  RefitButtons;
end;

procedure TFingerDlg.chkCropClick(Sender: TObject);
begin
  lblCrop.Visible := chkCrop.Checked;
  // na poczatek tuz za zaslonieta czescia
  if chkCrop.Checked then
    FCut := FFixer.CutLevel(tbRecover.Position);
  pboxPreview.Invalidate;
end;

// Polozenie linii ciecia na podgladzie
function TFingerDlg.CutPixel: Integer;
begin
  case FFixer.Side of
    0: Result := Round(FCut * pboxPreview.Height);
    1: Result := Round(FCut * pboxPreview.Width);
    2: Result := pboxPreview.Height - Round(FCut * pboxPreview.Height);
  else
    Result := pboxPreview.Width - Round(FCut * pboxPreview.Width);
  end;
end;

// Szeroki zapas: chybione chwycenie linii ciecia stawialoby punkt linii granicznej
function TFingerDlg.NearCut(X, Y: Integer): Boolean;
begin
  Result := False;
  if not (chkCrop.Checked and FFixer.Found) then Exit;
  if Odd(FFixer.Side) then
    Result := Abs(X - CutPixel) <= 16
  else
    Result := Abs(Y - CutPixel) <= 16;
end;

// Co zostaje po cieciu z obrazu o podanej wielkosci
function TFingerDlg.CutRect(AWidth, AHeight: Integer): TRect;
var
  Keep: Integer;
begin
  Result := Rect(0, 0, AWidth, AHeight);
  if Odd(FFixer.Side) then
    Keep := EnsureRange(Round(FCut * AWidth), 1, AWidth)
  else
    Keep := EnsureRange(Round(FCut * AHeight), 1, AHeight);
  case FFixer.Side of
    0: Result.Bottom := Keep;
    1: Result.Right := Keep;
    2: Result.Top := AHeight - Keep;
  else
    Result.Left := AWidth - Keep;
  end;
end;

// Faktury nie ma do czego brac, dopoki palec nie jest wskazany
procedure TFingerDlg.ShowNotes;
begin
  lblFinger.Visible := rbFinger.Checked or
    (rbTexture.Checked and not FFixer.Found);
  lblLine.Visible := rbLine.Checked;
  lblTexture.Visible := rbTexture.Checked and FFixer.Found;
end;

// Co wskazuja klikniecia w podgladzie
procedure TFingerDlg.rbModeClick(Sender: TObject);
begin
  // wybor zrodla bez wypelnienia faktura nic by nie zmienial
  if rbTexture.Checked and not chkFill.Checked then
    chkFill.Checked := True;
  ShowNotes;
  pboxPreview.Invalidate;
end;

procedure TFingerDlg.FindFinger(X, Y: Integer);
begin
  FPtX := nil;
  FPtY := nil;
  FGuide.GuideLine(pboxPreview.Width, pboxPreview.Height, FPtX, FPtY);
  FNode := -1;
  btnClearLine.Enabled := False;
  FPicked := False;
  chkCrop.Checked := False;
  FClicked := True;
  FClickX := (X + 0.5) / pboxPreview.Width;
  FClickY := (Y + 0.5) / pboxPreview.Height;
  FDirty := True;
  Recalc;
  FClicked := FFixer.Found;
  if FClicked then
    lblFinger.Caption := T('Click the finger in the preview.')
  else
    lblFinger.Caption := T('No finger found here. Click the middle of a finger that touches the edge of the photo.');
  AskForTexture;
end;

procedure TFingerDlg.PickTexture(X, Y: Integer);
begin
  FPicked := True;
  FPickX := EnsureRange((X + 0.5) / pboxPreview.Width, 0.0, 1.0);
  FPickY := EnsureRange((Y + 0.5) / pboxPreview.Height, 0.0, 1.0);
  FPlanDirty := True;
  Recalc;
end;

// Przy klikaniu punktow nic sie nie liczy i widac samo zdjecie z linia; wynik po
// zjechaniu mysza z podgladu
procedure TFingerDlg.LineChanged;
begin
  FDirty := True;
  btnClearLine.Enabled := Length(FPtX) > 0;
  FGuide.GuideLine(pboxPreview.Width, pboxPreview.Height, FPtX, FPtY);
  btnOK.Enabled := FGuide.HasLine or ((Length(FPtX) = 0) and FClicked);
  pboxPreview.Invalidate;
end;

procedure TFingerDlg.btnClearLineClick(Sender: TObject);
begin
  FPtX := nil;
  FPtY := nil;
  LineChanged;
  Recalc;
end;

// Najblizszy punkt linii do 12 px od kursora, -1 = zaden
function TFingerDlg.NodeAt(X, Y: Integer): Integer;
var
  I: Integer;
  D, BestD: Double;
begin
  Result := -1;
  BestD := Sqr(12.0);
  for I := 0 to High(FPtX) do
  begin
    D := Sqr(FPtX[I] * pboxPreview.Width - X) +
      Sqr(FPtY[I] * pboxPreview.Height - Y);
    if D <= BestD then
    begin
      BestD := D;
      Result := I;
    end;
  end;
end;

procedure TFingerDlg.MoveNode(X, Y: Integer);
begin
  FPtX[FNode] := EnsureRange((X + FGrabX + 0.5) / pboxPreview.Width, 0.0, 1.0);
  FPtY[FNode] := EnsureRange((Y + FGrabY + 0.5) / pboxPreview.Height, 0.0, 1.0);
  LineChanged;
end;

// Lewy przycisk chwyta punkt pod kursorem, a obok punktow stawia nowy, ktory
// od razu mozna przeciagnac; prawy usuwa punkt
procedure TFingerDlg.EditLine(Button: TMouseButton; X, Y: Integer);
var
  N, I: Integer;
begin
  if FNodeDrag then Exit;
  N := Length(FPtX);
  FNode := NodeAt(X, Y);
  FHover := True;
  if Button = mbLeft then
  begin
    FGrabX := 0;
    FGrabY := 0;
    FNodeDrag := True;
    if FNode >= 0 then
    begin
      FGrabX := Trunc(FPtX[FNode] * pboxPreview.Width) - X;
      FGrabY := Trunc(FPtY[FNode] * pboxPreview.Height) - Y;
      Exit;
    end;
    SetLength(FPtX, N + 1);
    SetLength(FPtY, N + 1);
    FNode := N;
    MoveNode(X, Y);
    Exit;
  end;
  if FNode < 0 then Exit;
  for I := FNode to N - 2 do
  begin
    FPtX[I] := FPtX[I + 1];
    FPtY[I] := FPtY[I + 1];
  end;
  SetLength(FPtX, N - 1);
  SetLength(FPtY, N - 1);
  FNode := NodeAt(X, Y);
  LineChanged;
end;

procedure TFingerDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button <> mbLeft) and (Button <> mbRight) then Exit;
  if (pboxPreview.Width = 0) or (pboxPreview.Height = 0) then Exit;
  if (Button = mbLeft) and NearCut(X, Y) and
    not (rbLine.Checked and (NodeAt(X, Y) >= 0)) then
    FCutDrag := True
  else if rbLine.Checked then
    EditLine(Button, X, Y)
  else if rbTexture.Checked and FFixer.Found then
  begin
    if Button = mbLeft then
      PickTexture(X, Y);
  end
  else if Button = mbLeft then
    FindFinger(X, Y);
end;

procedure TFingerDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Node: Integer;
begin
  if FCutDrag then
  begin
    case FFixer.Side of
      0: FCut := Y / pboxPreview.Height;
      1: FCut := X / pboxPreview.Width;
      2: FCut := 1.0 - Y / pboxPreview.Height;
    else
      FCut := 1.0 - X / pboxPreview.Width;
    end;
    FCut := EnsureRange(FCut, 0.05, 1.0);
    pboxPreview.Invalidate;
    Exit;
  end;
  if FNodeDrag then
  begin
    MoveNode(X, Y);
    Exit;
  end;
  Node := -1;
  if rbLine.Checked then
    Node := NodeAt(X, Y);
  if Node <> FNode then
  begin
    FNode := Node;
    pboxPreview.Invalidate;
  end;
  if FNode >= 0 then
    pboxPreview.Cursor := crSizeAll
  else if not NearCut(X, Y) then
    pboxPreview.Cursor := crCross
  else if Odd(FFixer.Side) then
    pboxPreview.Cursor := crSizeWE
  else
    pboxPreview.Cursor := crSizeNS;
  if FHover then Exit;
  FHover := True;
  pboxPreview.Invalidate;
end;

procedure TFingerDlg.pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  FCutDrag := False;
  if not FNodeDrag then Exit;
  FNodeDrag := False;
  // puszczony poza podgladem: jak zjechanie z niego mysza
  if not PtInRect(pboxPreview.ClientRect, Point(X, Y)) then
    pboxPreviewMouseLeave(nil);
end;

procedure TFingerDlg.pboxPreviewMouseLeave(Sender: TObject);
begin
  if FNodeDrag then Exit;
  FHover := False;
  FNode := -1;
  if FDirty then
    Recalc;
  pboxPreview.Invalidate;
end;

// Punkty i linia graniczna. Miedzy skrajnymi punktami ciagla, dalej do krawedzi
// zdjecia kropkowana: te konce program dorysowuje sam.
procedure TFingerDlg.DrawLine(C: TCanvas);
var
  I, X, Y, R: Integer;
  T0, T1, U: Double;

  procedure Piece(AFrom, ATo: Double; ADotted: Boolean);
  const
    cSteps = 60;
  var
    Pts: array[0..cSteps] of TPoint;
    K, W: Integer;
    Fx, Fy: Double;
  begin
    if ATo <= AFrom then Exit;
    for K := 0 to cSteps do
    begin
      FGuide.LinePoint(AFrom + (ATo - AFrom) * K / cSteps, Fx, Fy);
      Pts[K] := Point(Round(Fx * pboxPreview.Width),
        Round(Fy * pboxPreview.Height));
    end;
    if ADotted then
    begin
      C.Brush.Style := bsSolid;
      for K := 0 to cSteps do
        if not Odd(K) then
          for W := 0 to 1 do
          begin
            C.Brush.Color := clBlack;
            if W = 1 then C.Brush.Color := clYellow;
            C.FillRect(Rect(Pts[K].X - 2 + W, Pts[K].Y - 2 + W,
              Pts[K].X + 2 - W, Pts[K].Y + 2 - W));
          end;
      Exit;
    end;
    C.Pen.Color := clBlack;
    C.Pen.Width := 4;
    C.Polyline(Pts);
    C.Pen.Color := clYellow;
    C.Pen.Width := 2;
    C.Polyline(Pts);
  end;

begin
  C.Pen.Style := psSolid;
  if FGuide.HasLine then
  begin
    T0 := 1.0;
    T1 := 0.0;
    for I := 0 to High(FPtX) do
    begin
      U := FPtX[I];
      if Odd(FGuide.Side) then U := FPtY[I];
      T0 := Min(T0, U);
      T1 := Max(T1, U);
    end;
    Piece(0.0, T0, True);
    Piece(T1, 1.0, True);
    Piece(T0, T1, False);
  end;
  C.Pen.Width := 1;
  C.Pen.Color := clBlack;
  C.Brush.Style := bsSolid;
  for I := 0 to High(FPtX) do
  begin
    X := Trunc(FPtX[I] * pboxPreview.Width);
    Y := Trunc(FPtY[I] * pboxPreview.Height);
    // punkt pod kursorem wiekszy i bialy: ten da sie chwycic
    R := 5;
    C.Brush.Color := clYellow;
    if I = FNode then
    begin
      R := 7;
      C.Brush.Color := clWhite;
    end;
    C.Rectangle(X - R, Y - R, X + R + 1, Y + R + 1);
  end;
end;

// Ucinana czesc przyciemniona, na jej brzegu linia ciecia
procedure TFingerDlg.DrawCut(C: TCanvas);
var
  R, Keep: TRect;
  Dark: TBitmap;
  BF: TBlendFunction;
begin
  R := pboxPreview.ClientRect;
  Keep := CutRect(R.Right, R.Bottom);
  case FFixer.Side of
    0: R.Top := Keep.Bottom;
    1: R.Left := Keep.Right;
    2: R.Bottom := Keep.Top;
  else
    R.Right := Keep.Left;
  end;
  if (R.Right > R.Left) and (R.Bottom > R.Top) then
  begin
    Dark := TBitmap.Create;
    try
      Dark.PixelFormat := pf24bit;
      Dark.SetSize(1, 1);
      Dark.Canvas.Pixels[0, 0] := clBlack;
      BF.BlendOp := AC_SRC_OVER;
      BF.BlendFlags := 0;
      BF.SourceConstantAlpha := 170;
      BF.AlphaFormat := 0;
      Winapi.Windows.AlphaBlend(C.Handle, R.Left, R.Top, R.Right - R.Left,
        R.Bottom - R.Top, Dark.Canvas.Handle, 0, 0, 1, 1, BF);
    finally
      Dark.Free;
    end;
  end;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clYellow;
  if Odd(FFixer.Side) then
    C.FillRect(Rect(CutPixel - 1, 0, CutPixel + 1, pboxPreview.Height))
  else
    C.FillRect(Rect(0, CutPixel - 1, pboxPreview.Width, CutPixel + 1));
end;

// Obrys miejsca, z ktorego wzieta jest faktura
procedure TFingerDlg.DrawSource(C: TCanvas);
var
  X, Y, W, H: Integer;
  Here: Boolean;
begin
  W := pboxPreview.Width;
  H := pboxPreview.Height;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clYellow;
  for Y := 0 to H - 2 do
    for X := 0 to W - 2 do
    begin
      Here := FFixer.SourceAt(X / W, Y / H);
      if (Here <> FFixer.SourceAt((X + 1) / W, Y / H)) or
         (Here <> FFixer.SourceAt(X / W, (Y + 1) / H)) then
        C.FillRect(Rect(X, Y, X + 2, Y + 2));
    end;
end;

procedure TFingerDlg.pboxPreviewPaint(Sender: TObject);
begin
  pboxPreview.Canvas.Brush.Style := bsSolid;
  pboxPreview.Canvas.Brush.Color := ThemeFace;
  pboxPreview.Canvas.FillRect(pboxPreview.ClientRect);
  if FWorkingPreview.Width = 0 then Exit;
  // poza zaznaczeniem oryginal (uEffectScale)
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  if FHover and rbLine.Checked then
  begin
    // brzeg palca widac tylko na zdjeciu przed zmiana
    pboxPreview.Canvas.Draw(0, 0, FOriginalPreview);
    DrawLine(pboxPreview.Canvas);
  end
  else
    pboxPreview.Canvas.Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
  if FHover and rbTexture.Checked and FFixer.HasTexture then
    DrawSource(pboxPreview.Canvas);
  if chkCrop.Checked and FFixer.Found then
    DrawCut(pboxPreview.Canvas);
end;

// Uklad zwarty: wszystko w lewej kolumnie, podglad z prawej, na dole tylko
// OK/Anuluj.
procedure TFingerDlg.RefitButtons;
var
  M, Y, ColW, LineH: Integer;

  procedure PlaceNote(L: TLabel; ATop: Integer);
  begin
    L.AutoSize := False;
    L.WordWrap := True;
    L.SetBounds(M, ATop, ColW, L.Height);
    L.AutoSize := True;
  end;

begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  FitButton(btnClearLine);
  Canvas.Font.Assign(Font);
  LineH := Canvas.TextHeight('Wg') + 4;
  // napis przelacznika albo pola + kolko
  ColW := Max(SliderColumnW(Self), btnClearLine.Width);
  ColW := Max(ColW, Max(Max(Canvas.TextWidth(chkFill.Caption),
    Canvas.TextWidth(chkCrop.Caption)), Max(Canvas.TextWidth(rbLine.Caption),
    Canvas.TextWidth(rbTexture.Caption))) + LineH + CtrlGap);

  rbFinger.SetBounds(M, M, ColW, LineH);
  rbLine.SetBounds(M, StackBelow(rbFinger, 0), ColW, LineH);
  rbTexture.SetBounds(M, StackBelow(rbLine, 0), ColW, LineH);
  // objasnienia w tym samym miejscu, wiec przelaczenie nie rusza okna
  Y := StackBelow(rbTexture, RowGap);
  PlaceNote(lblFinger, Y);
  PlaceNote(lblLine, Y);
  PlaceNote(lblTexture, Y);
  Y := Max(StackBelow(lblFinger, RowGap), Max(StackBelow(lblLine, RowGap),
    StackBelow(lblTexture, RowGap)));
  btnClearLine.Left := M;
  btnClearLine.Top := Y;
  Y := PlaceSliderColumn(Self, M, StackBelow(btnClearLine, SectionGap), ColW,
    [lblRecover, lblDarken], [tbRecover, tbDarken],
    [lblValRecover, lblValDarken]);
  chkFill.SetBounds(M, Y + RowGap, ColW, LineH);
  chkCrop.SetBounds(M, StackBelow(chkFill, RowGap), ColW, LineH);
  PlaceNote(lblCrop, StackBelow(chkCrop, 0));

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(StackBelow(lblCrop, SectionGap),
    StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

end.
