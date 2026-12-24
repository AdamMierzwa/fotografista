unit frmRadialBlurDlg;

// Rozmycie promieniste (2026-12-20, PhotoImpact): najazd (smugi od srodka,
// jak przy zmianie ogniskowej w czasie naswietlania) albo obrot wokol srodka.
// Srodek ustawia klikniecie w podglad (albo przeciagniecie) i suwaki Srodek X
// i Y, liczone wzgledem zaznaczenia jak w Sztucznym bokeh (gEffectGeom*).
// Rozmycie - uAffineBlur.PathBlur, wspolne z Rozmyciem ruchu i Wiatrem.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TRadialBlurDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblKind: TLabel;
    cbKind: TComboBox;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblStrengthVal: TLabel;
    lblCx: TLabel;
    tbCx: TTrackBar;
    lblCxVal: TLabel;
    lblCy: TLabel;
    tbCy: TTrackBar;
    lblCyVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    procedure ApplyPreview;
    procedure UpdateReadouts;
    function PreviewDestRect: TRect;
    procedure SetCentreFromPreview(X, Y: Integer);
  public
    procedure RefitButtons; override;
  end;

const
  // pozycje listy Rodzaj (kolejnosc = parametr makra)
  cRadialKinds: array[0..1] of string = ('Zoom burst', 'Rotation');

function ShowRadialBlurDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Kind: 0 - najazd, 1 - obrot; Strength 1..100; srodek 0..100 zaznaczenia
procedure DoRadialBlur(Bitmap: TBitmap; Kind, Strength, CxPct, CyPct: Integer);

implementation

uses
  uI18n, uMacros, uEffectScale, uAffineBlur;

{$R *.dfm}

const
  // najazd przy sile 100: rozpietosc skali 0,5 (od 75% do 125% odleglosci)
  cZoomMax = 0.5;
  // obrot przy sile 100: 40 stopni
  cSpinMaxDeg = 40;

var
  // ustawienia pamietane do zamkniecia programu
  gRBKind: Integer = 0;
  gRBStrength: Integer = 30;
  gRBCx: Integer = 50;
  gRBCy: Integer = 50;

procedure DoRadialBlur(Bitmap: TBitmap; Kind, Strength, CxPct, CyPct: Integer);
var
  W, H: Integer;
  CX, CY: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  // srodek wzgledem prostokata zaznaczenia w wycinku (jak Sztuczne bokeh)
  CX := (gEffectGeomL + EnsureRange(CxPct, 0, 100) / 100 *
    (gEffectGeomR - gEffectGeomL)) * W;
  CY := (gEffectGeomT + EnsureRange(CyPct, 0, 100) / 100 *
    (gEffectGeomB - gEffectGeomT)) * H;
  if Kind = 1 then
    PathBlur(Bitmap, pkSpin, EnsureRange(Strength, 1, 100) / 100 *
      DegToRad(cSpinMaxDeg), 0, CX, CY)
  else
    PathBlur(Bitmap, pkZoom, EnsureRange(Strength, 1, 100) / 100 * cZoomMax,
      0, CX, CY);
end;

function ShowRadialBlurDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TRadialBlurDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TRadialBlurDlg.Create(Application);
  try
    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(pw, ph);
    SetStretchBltMode(Dlg.FOriginalPreview.Canvas.Handle, HALFTONE);
    Dlg.FOriginalPreview.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(pw, ph);

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      gRBKind := Max(0, Dlg.cbKind.ItemIndex);
      gRBStrength := Dlg.tbStrength.Position;
      gRBCx := Dlg.tbCx.Position;
      gRBCy := Dlg.tbCy.Position;
      SW := TStopwatch.StartNew;
      DoRadialBlur(Bitmap, gRBKind, gRBStrength, gRBCx, gRBCy);
      gMacroPending.Code := 'RADIALBLUR';
      gMacroPending.Params := Format('%d|%d|%d|%d',
        [gRBKind, gRBStrength, gRBCx, gRBCy]);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TRadialBlurDlg }

procedure TRadialBlurDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to High(cRadialKinds) do
    cbKind.Items.Add(T(cRadialKinds[I]));
  cbKind.ItemIndex := gRBKind;
  tbStrength.Min := 1;
  tbStrength.Max := 100;
  tbStrength.Position := gRBStrength;
  tbCx.Min := 0;
  tbCx.Max := 100;
  tbCx.Position := gRBCx;
  tbCy.Min := 0;
  tbCy.Max := 100;
  tbCy.Position := gRBCy;
  pboxPreview.Cursor := crCross;
  UpdateReadouts;
end;

procedure TRadialBlurDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TRadialBlurDlg.UpdateReadouts;
begin
  lblStrengthVal.Caption := IntToStr(tbStrength.Position);
  lblCxVal.Caption := IntToStr(tbCx.Position);
  lblCyVal.Caption := IntToStr(tbCy.Position);
end;

procedure TRadialBlurDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TRadialBlurDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoRadialBlur(FWorkingPreview, Max(0, cbKind.ItemIndex), tbStrength.Position,
    tbCx.Position, tbCy.Position);
  pboxPreview.Invalidate;
end;

function TRadialBlurDlg.PreviewDestRect: TRect;
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
begin
  Result := Rect(0, 0, 0, 0);
  if FWorkingPreview = nil then Exit;
  SrcW := FWorkingPreview.Width;
  SrcH := FWorkingPreview.Height;
  if (SrcW = 0) or (SrcH = 0) then Exit;
  TargetW := pboxPreview.ClientWidth;
  TargetH := pboxPreview.ClientHeight;
  Scale := Min(TargetW / SrcW, TargetH / SrcH);
  NewW := Round(SrcW * Scale);
  NewH := Round(SrcH * Scale);
  Result := Rect((TargetW - NewW) div 2, (TargetH - NewH) div 2,
    (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH);
end;

// Punkt podgladu -> Srodek X i Y w procentach zaznaczenia (poza nim - skraj).
procedure TRadialBlurDlg.SetCentreFromPreview(X, Y: Integer);
var
  R: TRect;
  FX, FY, GW, GH: Double;
begin
  R := PreviewDestRect;
  if (R.Width = 0) or (R.Height = 0) then Exit;
  FX := (X - R.Left + 0.5) / R.Width;
  FY := (Y - R.Top + 0.5) / R.Height;
  GW := Max(1E-6, gEffectGeomR - gEffectGeomL);
  GH := Max(1E-6, gEffectGeomB - gEffectGeomT);
  // OnChange suwakow przelicza podglad (przez wspolny timer podgladu)
  tbCx.Position := EnsureRange(Round((FX - gEffectGeomL) / GW * 100), 0, 100);
  tbCy.Position := EnsureRange(Round((FY - gEffectGeomT) / GH * 100), 0, 100);
end;

procedure TRadialBlurDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    SetCentreFromPreview(X, Y);
end;

procedure TRadialBlurDlg.pboxPreviewMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
begin
  if ssLeft in Shift then
    SetCentreFromPreview(X, Y);
end;

procedure TRadialBlurDlg.RefitButtons;
begin
  inherited;
  if (pboxPreview = nil) or (tbStrength = nil) then Exit;
  LayoutRowsPreviewRight(Self, pboxPreview, lblHint,
    [lblKind, lblStrength, lblCx, lblCy],
    [cbKind, tbStrength, tbCx, tbCy],
    [nil, lblStrengthVal, lblCxVal, lblCyVal],
    btnOK, btnCancel);
end;

procedure TRadialBlurDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
  MX, MY, D: Integer;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if FWorkingPreview = nil then Exit;
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    R := PreviewDestRect;
    if R.Width = 0 then Exit;
    StretchDraw(R, BeforeView(FWorkingPreview, FOriginalPreview));
    // znacznik srodka: krzyzyk bialy na czarnym, widoczny na kazdym tle
    MX := R.Left + Round((gEffectGeomL + tbCx.Position / 100 *
      (gEffectGeomR - gEffectGeomL)) * R.Width);
    MY := R.Top + Round((gEffectGeomT + tbCy.Position / 100 *
      (gEffectGeomB - gEffectGeomT)) * R.Height);
    D := Max(5, CtrlGap * 2);
    Pen.Width := 3;
    Pen.Color := clBlack;
    MoveTo(MX - D, MY); LineTo(MX + D + 1, MY);
    MoveTo(MX, MY - D); LineTo(MX, MY + D + 1);
    Pen.Width := 1;
    Pen.Color := clWhite;
    MoveTo(MX - D, MY); LineTo(MX + D + 1, MY);
    MoveTo(MX, MY - D); LineTo(MX, MY + D + 1);
  end;
end;

end.
