unit frmOldPrintDlg;

// Odnawianie starej odbitki (2026-12-23): kolory wracaja od razu po otwarciu,
// zagieta czesc w innym kolorze - kilka klikniec wzdluz zalamania, obszary
// wyblakle inaczej - wskazane miejsca o tym samym kolorze. Liczy uPrintRestore.
// Makro pamieta tylko suwaki: kazda odbitka jest zagieta inaczej.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar, uI18n, uPrintRestore;

type
  TOldPrintDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblStrength: TLabel;
    lblTemp: TLabel;
    lblBright: TLabel;
    lblFold: TLabel;
    tbStrength: TTrackBar;
    tbTemp: TTrackBar;
    tbBright: TTrackBar;
    lblValStrength: TLabel;
    lblValTemp: TLabel;
    lblValBright: TLabel;
    rbLine: TRadioButton;
    rbSame: TRadioButton;
    lblSame: TLabel;
    btnClearLine: TButton;
    btnClearSame: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure tbStrengthChange(Sender: TObject);
    procedure tbTempChange(Sender: TObject);
    procedure tbBrightChange(Sender: TObject);
    procedure btnClearLineClick(Sender: TObject);
    procedure btnClearSameClick(Sender: TObject);
    procedure rbModeClick(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxPreviewMouseLeave(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FRestorer: TPrintRestorer;
    FPtX, FPtY: TArray<Double>;   // punkty zagiecia, ulamki obrazu
    FSameX, FSameY: TArray<Double>;   // miejsca o tym samym kolorze
    FHover: Boolean;              // mysz nad podgladem: punkty widoczne
    procedure UpdatePoints;
    procedure EditPoints(var PX, PY: TArray<Double>; Button: TMouseButton;
      X, Y: Integer);
    procedure ApplyPreview;
    procedure DrawPoints(C: TCanvas);
  public
    procedure RefitButtons; override;
  end;

// AOnlySelection: Bitmap = wycinek zaznaczenia, kolory mierzone tylko z niego
function ShowOldPrintDlg(Bitmap: TBitmap; out ElapsedSec: Double;
  AOnlySelection: Boolean): Boolean;

implementation

uses
  uMacros, uEffectScale;

{$R *.dfm}

function ShowOldPrintDlg(Bitmap: TBitmap; out ElapsedSec: Double;
  AOnlySelection: Boolean): Boolean;
const
  // wiekszy niz zwykle 400: zalamanie trzeba trafic mysza
  cMaxW = 560.0;
  cMaxH = 480.0;
var
  Dlg: TOldPrintDlg;
  Scale: Double;
  PW, PH: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Dlg := TOldPrintDlg.Create(Application);
  try
    TranslateForm(Dlg);
    // przy zaznaczeniu mierzone jest tylko ono, bez marginesu wycinka
    if AOnlySelection then
      Dlg.FRestorer.Analyse(Bitmap, gEffectSelMask, gEffectSelW, gEffectSelH)
    else
      Dlg.FRestorer.Analyse(Bitmap, nil, 0, 0);

    Scale := Min(1.0, Min(cMaxW / Bitmap.Width, cMaxH / Bitmap.Height));
    PW := Max(1, Round(Bitmap.Width * Scale));
    PH := Max(1, Round(Bitmap.Height * Scale));
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(PW, PH);
    SetStretchBltMode(Dlg.FOriginalPreview.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Dlg.FOriginalPreview.Canvas.Handle, 0, 0, nil);
    StretchBlt(Dlg.FOriginalPreview.Canvas.Handle, 0, 0, PW, PH,
      Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height, SRCCOPY);

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, PW, PH);
    Dlg.pboxPreview.Width := PW;
    Dlg.pboxPreview.Height := PH;
    // uklad liczy RefitButtons (TFotoForm.DoShow)
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.FRestorer.Apply(Bitmap, Dlg.tbStrength.Position, Dlg.tbTemp.Position,
        Dlg.tbBright.Position);
      gMacroPending.Code := 'OLDPRINT';
      gMacroPending.Params := IntToStr(Dlg.tbStrength.Position) + '|' +
        IntToStr(Dlg.tbTemp.Position) + '|' + IntToStr(Dlg.tbBright.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TOldPrintDlg }

procedure TOldPrintDlg.FormCreate(Sender: TObject);
begin
  FRestorer := TPrintRestorer.Create;
  FOriginalPreview := TBitmap.Create;
  FWorkingPreview := TBitmap.Create;
  btnClearLine.Enabled := False;
  btnClearSame.Enabled := False;
end;

procedure TOldPrintDlg.FormDestroy(Sender: TObject);
begin
  FRestorer.Free;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TOldPrintDlg.tbStrengthChange(Sender: TObject);
begin
  lblValStrength.Caption := IntToStr(tbStrength.Position);
  ApplyPreview;
end;

procedure TOldPrintDlg.tbTempChange(Sender: TObject);
begin
  if tbTemp.Position > 0 then
    lblValTemp.Caption := '+' + IntToStr(tbTemp.Position)
  else
    lblValTemp.Caption := IntToStr(tbTemp.Position);
  ApplyPreview;
end;

procedure TOldPrintDlg.tbBrightChange(Sender: TObject);
begin
  lblValBright.Caption := IntToStr(tbBright.Position);
  ApplyPreview;
end;

procedure TOldPrintDlg.ApplyPreview;
begin
  // zmiana suwaka przy wczytywaniu okna: podgladu jeszcze nie ma
  if (FOriginalPreview = nil) or (FOriginalPreview.Width = 0) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  FRestorer.Apply(FWorkingPreview, tbStrength.Position, tbTemp.Position,
    tbBright.Position);
  pboxPreview.Invalidate;
end;

procedure TOldPrintDlg.UpdatePoints;
begin
  Screen.Cursor := crHourGlass;
  try
    if rbSame.Checked then
      FRestorer.SetSameColour(FSameX, FSameY)
    else
      FRestorer.SetFold(FPtX, FPtY);
  finally
    Screen.Cursor := crDefault;
  end;
  btnClearLine.Enabled := Length(FPtX) > 0;
  btnClearSame.Enabled := Length(FSameX) > 0;
  ApplyPreview;
end;

procedure TOldPrintDlg.btnClearLineClick(Sender: TObject);
begin
  FPtX := nil;
  FPtY := nil;
  UpdatePoints;
end;

procedure TOldPrintDlg.btnClearSameClick(Sender: TObject);
begin
  FSameX := nil;
  FSameY := nil;
  UpdatePoints;
end;

// Co wskazuja klikniecia w podgladzie; punkty drugiego rodzaju zostaja
procedure TOldPrintDlg.rbModeClick(Sender: TObject);
begin
  lblFold.Visible := rbLine.Checked;
  btnClearLine.Visible := rbLine.Checked;
  lblSame.Visible := rbSame.Checked;
  btnClearSame.Visible := rbSame.Checked;
  pboxPreview.Invalidate;
end;

// Lewy przycisk dodaje punkt, prawy usuwa najblizszy (do 12 px od kursora)
procedure TOldPrintDlg.EditPoints(var PX, PY: TArray<Double>;
  Button: TMouseButton; X, Y: Integer);
var
  N, I, Best: Integer;
  D, BestD: Double;
begin
  N := Length(PX);
  if Button = mbLeft then
  begin
    SetLength(PX, N + 1);
    SetLength(PY, N + 1);
    PX[N] := EnsureRange((X + 0.5) / pboxPreview.Width, 0.0, 1.0);
    PY[N] := EnsureRange((Y + 0.5) / pboxPreview.Height, 0.0, 1.0);
  end
  else
  begin
    Best := -1;
    BestD := Sqr(12.0);
    for I := 0 to N - 1 do
    begin
      D := Sqr(PX[I] * pboxPreview.Width - X) + Sqr(PY[I] * pboxPreview.Height - Y);
      if D <= BestD then
      begin
        BestD := D;
        Best := I;
      end;
    end;
    if Best < 0 then Exit;
    for I := Best to N - 2 do
    begin
      PX[I] := PX[I + 1];
      PY[I] := PY[I + 1];
    end;
    SetLength(PX, N - 1);
    SetLength(PY, N - 1);
  end;
  FHover := True;
  UpdatePoints;
end;

procedure TOldPrintDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button <> mbLeft) and (Button <> mbRight) then Exit;
  if (pboxPreview.Width = 0) or (pboxPreview.Height = 0) then Exit;
  if rbSame.Checked then
    EditPoints(FSameX, FSameY, Button, X, Y)
  else
    EditPoints(FPtX, FPtY, Button, X, Y);
end;

procedure TOldPrintDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if FHover then Exit;
  FHover := True;
  if Length(FPtX) + Length(FSameX) > 0 then pboxPreview.Invalidate;
end;

procedure TOldPrintDlg.pboxPreviewMouseLeave(Sender: TObject);
begin
  FHover := False;
  if Length(FPtX) + Length(FSameX) > 0 then pboxPreview.Invalidate;
end;

// Klikniete punkty i linia dociagnieta do zalamania. Po zjechaniu mysza
// z podgladu znikaja, zeby bylo widac sam wynik.
procedure TOldPrintDlg.DrawPoints(C: TCanvas);
const
  cSteps = 100;
var
  Pts: array[0..cSteps] of TPoint;
  PX, PY: TArray<Double>;
  I, X, Y: Integer;
  Fx, Fy: Double;
begin
  if rbLine.Checked and FRestorer.HasFold then
  begin
    for I := 0 to cSteps do
    begin
      FRestorer.FoldPoint(I / cSteps, Fx, Fy);
      Pts[I] := Point(Round(Fx * pboxPreview.Width),
        Round(Fy * pboxPreview.Height));
    end;
    C.Pen.Style := psSolid;
    C.Pen.Color := clBlack;
    C.Pen.Width := 3;
    C.Polyline(Pts);
    C.Pen.Color := clYellow;
    C.Pen.Width := 1;
    C.Polyline(Pts);
  end;
  C.Pen.Style := psSolid;
  C.Pen.Width := 1;
  C.Pen.Color := clBlack;
  C.Brush.Style := bsSolid;
  C.Brush.Color := clYellow;
  if rbSame.Checked then
  begin
    PX := FSameX;
    PY := FSameY;
  end
  else
  begin
    PX := FPtX;
    PY := FPtY;
  end;
  for I := 0 to High(PX) do
  begin
    X := Trunc(PX[I] * pboxPreview.Width);
    Y := Trunc(PY[I] * pboxPreview.Height);
    C.Rectangle(X - 4, Y - 4, X + 5, Y + 5);
  end;
end;

procedure TOldPrintDlg.pboxPreviewPaint(Sender: TObject);
begin
  pboxPreview.Canvas.Brush.Style := bsSolid;
  pboxPreview.Canvas.Brush.Color := ThemeFace;
  pboxPreview.Canvas.FillRect(pboxPreview.ClientRect);
  if FWorkingPreview.Width = 0 then Exit;
  // poza zaznaczeniem oryginal (uEffectScale)
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);
  pboxPreview.Canvas.Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
  if FHover then
    DrawPoints(pboxPreview.Canvas);
end;

// Uklad zwarty: suwaki, objasnienie zagiecia i przycisk linii w lewej
// kolumnie, podglad z prawej, na dole tylko OK/Anuluj.
procedure TOldPrintDlg.RefitButtons;
var
  M, Y, ColW, LineH: Integer;

  procedure PlaceNote(L: TLabel);
  begin
    L.AutoSize := False;
    L.WordWrap := True;
    L.SetBounds(M, StackBelow(rbSame, RowGap), ColW, L.Height);
    L.AutoSize := True;
  end;

begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  FitButton(btnClearLine);
  FitButton(btnClearSame);
  Canvas.Font.Assign(Font);
  LineH := Canvas.TextHeight('Wg') + 4;
  // napis przelacznika + kolko
  ColW := Max(SliderColumnW(Self), Max(btnClearLine.Width, btnClearSame.Width));
  ColW := Max(ColW, Max(Canvas.TextWidth(rbLine.Caption),
    Canvas.TextWidth(rbSame.Caption)) + LineH + CtrlGap);
  Y := PlaceSliderColumn(Self, M, M, ColW,
    [lblStrength, lblTemp, lblBright],
    [tbStrength, tbTemp, tbBright],
    [lblValStrength, lblValTemp, lblValBright]);

  rbLine.SetBounds(M, Y + RowGap, ColW, LineH);
  rbSame.SetBounds(M, StackBelow(rbLine, 0), ColW, LineH);
  // oba objasnienia w tym samym miejscu, wiec przelaczenie nie rusza okna
  PlaceNote(lblFold);
  PlaceNote(lblSame);
  Y := Max(StackBelow(lblFold, RowGap), StackBelow(lblSame, RowGap));
  btnClearLine.Left := M;
  btnClearLine.Top := Y;
  btnClearSame.Left := M;
  btnClearSame.Top := Y;

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(StackBelow(btnClearLine, SectionGap),
    StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

end.
