unit frmSpotlightDlg;

// Reflektor (2026-12-21, PhotoImpact 12: Effect: Lighting - Lights, s. 222):
// lampa ze stozkiem swiatla nad zdjeciem, reszta zdjecia ciemniejsza.
// Lampa stoi nad kliknietym punktem i swieci w strone Kierunku, jak
// w PhotoImpakcie; os snopa pada na powierzchnie w odleglosci z Zasiegu
// (czesc przekatnej zaznaczenia), nachylona o Wysokosc lampy. Piksel jest oswietlony, gdy lezy
// w stozku o kacie Rozwarcia snopa (pelny kat, jak Spread w PhotoImpakcie):
// lampa z gory (90) daje kolo, nizej owal, przy samej powierzchni (0) klin
// od lampy. Brzeg rozmyty Miekkoscia brzegu (w katach), swiatlo slabnie
// z odlegloscia od lampy.
// Oswietlenie: Naswietlenie * (Otoczenie * kolor otoczenia + Swiatlo * maska *
// kolor swiatla). Ponizej 1 przyciemnia (mnozenie), powyzej 1 rozjasnia krzywa
// 1 - (1 - x)^oswietlenie: cienie mnozone, biel zostaje biela, bez przepalen.
// Wykres pod suwakami (jak w PhotoImpakcie): lampa z boku, czerwony wezel -
// lampa (Wysokosc lampy i Zasieg), granatowe - brzegi snopa (Rozwarcie).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TSpotlightDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblExposure: TLabel;
    tbExposure: TTrackBar;
    lblExposureVal: TLabel;
    lblAmbient: TLabel;
    tbAmbient: TTrackBar;
    lblAmbientVal: TLabel;
    lblAmbColor: TLabel;
    pnlAmbColor: TPanel;
    lblLight: TLabel;
    tbLight: TTrackBar;
    lblLightVal: TLabel;
    lblLightColor: TLabel;
    cbLightColor: TComboBox;
    lblReach: TLabel;
    tbReach: TTrackBar;
    lblReachVal: TLabel;
    lblSpread: TLabel;
    tbSpread: TTrackBar;
    lblSpreadVal: TLabel;
    lblSoftness: TLabel;
    tbSoftness: TTrackBar;
    lblSoftnessVal: TLabel;
    lblHeight: TLabel;
    tbHeight: TTrackBar;
    lblHeightVal: TLabel;
    lblDirection: TLabel;
    tbDirection: TTrackBar;
    lblDirectionVal: TLabel;
    pboxLamp: TPaintBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxLampPaint(Sender: TObject);
    procedure pboxLampMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxLampMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxLampMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ControlChange(Sender: TObject);
    procedure cbLightColorChange(Sender: TObject);
    procedure pnlAmbColorClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FCx, FCy: Integer;          // miejsce pod lampa, 0..100 zaznaczenia
    FLightColor: TColor;        // kolor z listy albo wybrany (Inny kolor...)
    FAmbColor: TColor;
    FLastPreset: Integer;
    FDrag: Integer;             // wykres: 0 - nic, 1 - lampa, 2 - brzeg snopa
    FDirDrag: Boolean;          // podglad: przeciaganie uchwytu kierunku
    procedure ApplyPreview;
    procedure UpdateReadouts;
    function PreviewDestRect: TRect;
    procedure PreviewMarker(out MX, MY, HX, HY: Integer);
    procedure SetDirectionFromPreview(X, Y: Integer);
    procedure SetCentreFromPreview(X, Y: Integer);
    procedure LampGeometry(out O: TPointF; out RMax: Double;
      out Lamp, Edge1, Edge2: TPointF);
    procedure DragLamp(X, Y: Integer);
  public
    procedure RefitButtons; override;
  end;

const
  // pozycje listy Kolor swiatla; ostatnia otwiera wybor koloru
  cSpotColorNames: array[0..4] of string = ('White', 'Light bulb', 'Candle',
    'Cool', 'Custom colour...');
  cSpotColors: array[0..3] of TColor = (
    $00FFFFFF,   // bialy
    $0078BEFF,   // zarowka   R=255 G=190 B=120
    $003C96FF,   // swieca    R=255 G=150 B=60
    $00FFDCC8);  // chlodny   R=200 G=220 B=255
  cSpotCustom = 4;

function ShowSpotlightDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// CxPct, CyPct 0..100 zaznaczenia (miejsce pod lampa, jak w PhotoImpakcie);
// Exposure 0..200; Ambient,
// Light 0..100; Reach 1..100 (odleglosc lampy); Spread 1..90 (pelny kat
// stozka); Softness 0..100; HeightDeg 0..90; DirDeg 0..359 (kierunek
// swiatla: 0 = w prawo, 90 = do gory); kolory RGB jak TColor.
procedure DoSpotlight(Bitmap: TBitmap; CxPct, CyPct, Exposure, Ambient,
  Light, Reach, Spread, Softness, HeightDeg, DirDeg: Integer;
  LightColor, AmbColor: TColor);

implementation

uses
  uI18n, uMacros, uEffectScale, uColorPicker;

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
  // Zasieg: odleglosc lampy od celu od 5% do 200% przekatnej, skala
  // logarytmiczna
  cReachMin = 0.05;
  cReachMax = 2.0;
  // swiatlo blisko lampy najwyzej 1,5 raza jasniejsze niz w celu
  cNearMax = 1.5;
  // tablica wyniku: oswietlenie 0..4 w krokach 1/256, po 256 jasnosci
  cIllSteps = 1024;
  // wykres: lampa najblizej na 1/10 promienia (dalej da sie ja chwycic)
  cLampMinR = 0.1;

var
  // ustawienia pamietane do zamkniecia programu
  gSpCx: Integer = 50;
  gSpCy: Integer = 50;
  gSpExposure: Integer = 100;
  gSpAmbient: Integer = 50;
  gSpLight: Integer = 80;
  gSpReach: Integer = 75;
  gSpSpread: Integer = 40;
  gSpSoftness: Integer = 60;
  gSpHeight: Integer = 90;
  gSpDir: Integer = 0;
  gSpPreset: Integer = 0;
  gSpLightColor: TColor = $00FFFFFF;
  gSpAmbColor: TColor = $00FFFFFF;

function SmoothStep01(T: Double): Double; inline;
begin
  if T <= 0 then Result := 0
  else if T >= 1 then Result := 1
  else Result := T * T * (3 - 2 * T);
end;

procedure DoSpotlight(Bitmap: TBitmap; CxPct, CyPct, Exposure, Ambient,
  Light, Reach, Spread, Softness, HeightDeg, DirDeg: Integer;
  LightColor, AmbColor: TColor);
var
  W, H, X, Y, I, J: Integer;
  Lut: TBytes;
  Ill, GW, GH, Diag, Dist, PX, PY, UX, UY, SinE, CosE, LX, LY, LZ,
  AX, AY, AZ, VX, VY, Len, C, Alpha, AIn, AOut, CosIn, CosOut,
  M, S, Expo, AmbK, LightK: Double;
  AmbR, AmbG, AmbB, LiR, LiG, LiB, IllR, IllG, IllB: Double;
  Row: PRGBTripleArray;

  function Chan(Col: TColor; Shift: Integer): Double;
  begin
    Result := ((ColorToRGB(Col) shr Shift) and $FF) / 255;
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  // Lut[I * 256 + v] - jasnosc v przy oswietleniu I / 256
  SetLength(Lut, (cIllSteps + 1) * 256);
  for I := 0 to cIllSteps do
  begin
    Ill := I / 256;
    for J := 0 to 255 do
      if Ill <= 1 then
        Lut[I * 256 + J] := Byte(EnsureRange(Round(J * Ill), 0, 255))
      else
        Lut[I * 256 + J] := Byte(EnsureRange(
          Round(255 * (1 - Power(1 - J / 255, Ill))), 0, 255));
  end;

  Expo := EnsureRange(Exposure, 0, 200) / 100;
  AmbK := EnsureRange(Ambient, 0, 100) / 100;
  LightK := EnsureRange(Light, 0, 100) / 100;
  AmbR := Chan(AmbColor, 0); AmbG := Chan(AmbColor, 8); AmbB := Chan(AmbColor, 16);
  LiR := Chan(LightColor, 0); LiG := Chan(LightColor, 8); LiB := Chan(LightColor, 16);

  // geometria wzgledem zaznaczenia w wycinku (jak Rozmycie promieniste)
  GW := Max(1.0, (gEffectGeomR - gEffectGeomL) * W);
  GH := Max(1.0, (gEffectGeomB - gEffectGeomT) * H);
  Diag := Sqrt(GW * GW + GH * GH);
  PX := (gEffectGeomL + EnsureRange(CxPct, 0, 100) / 100 *
    (gEffectGeomR - gEffectGeomL)) * W;
  PY := (gEffectGeomT + EnsureRange(CyPct, 0, 100) / 100 *
    (gEffectGeomB - gEffectGeomT)) * H;
  Dist := Diag * cReachMin * Power(cReachMax / cReachMin,
    (EnsureRange(Reach, 1, 100) - 1) / 99);

  // lampa nad kliknietym punktem, swieci w strone Kierunku (os Y w dol);
  // jak w PhotoImpakcie: wierzcholek klina lezy w kliknietym punkcie
  UX := Cos(DegToRad(DirDeg));
  UY := -Sin(DegToRad(DirDeg));
  SinE := Sin(DegToRad(EnsureRange(HeightDeg, 0, 90)));
  CosE := Cos(DegToRad(EnsureRange(HeightDeg, 0, 90)));
  LX := PX;
  LY := PY;
  LZ := Dist * SinE;
  // os snopa: od lampy do celu odleglego o Dist (jednostkowa)
  AX := UX * CosE;
  AY := UY * CosE;
  AZ := -SinE;

  // brzeg stozka: pelne swiatlo do AIn, zanik do AOut (katy od osi)
  Alpha := DegToRad(EnsureRange(Spread, 1, 90)) / 2;
  S := EnsureRange(Softness, 0, 100) / 100;
  AIn := Alpha * (1 - 0.8 * S);
  AOut := Min(Pi, Alpha * (1 + 0.6 * S) + DegToRad(0.5));
  CosIn := Cos(AIn);
  CosOut := Cos(AOut);

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    VY := Y + 0.5 - LY;
    for X := 0 to W - 1 do
    begin
      VX := X + 0.5 - LX;
      Len := Sqrt(VX * VX + VY * VY + LZ * LZ);
      if Len < 1E-6 then
        M := 0
      else
      begin
        C := (VX * AX + VY * AY - LZ * AZ) / Len;
        if C >= CosIn then M := 1
        else if C <= CosOut then M := 0
        else M := 1 - SmoothStep01((ArcCos(C) - AIn) / (AOut - AIn));
        // slabniecie z odlegloscia od lampy (w celu = 1)
        if M > 0 then
          M := M * Min(cNearMax, Dist / Len);
      end;
      M := M * LightK;
      IllR := Expo * (AmbK * AmbR + M * LiR);
      IllG := Expo * (AmbK * AmbG + M * LiG);
      IllB := Expo * (AmbK * AmbB + M * LiB);
      I := Min(cIllSteps, Round(IllR * 256));
      Row[X].R := Lut[I * 256 + Row[X].R];
      I := Min(cIllSteps, Round(IllG * 256));
      Row[X].G := Lut[I * 256 + Row[X].G];
      I := Min(cIllSteps, Round(IllB * 256));
      Row[X].B := Lut[I * 256 + Row[X].B];
    end;
  end;
end;

function ShowSpotlightDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TSpotlightDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TSpotlightDlg.Create(Application);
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
      gSpCx := Dlg.FCx;
      gSpCy := Dlg.FCy;
      gSpExposure := Dlg.tbExposure.Position;
      gSpAmbient := Dlg.tbAmbient.Position;
      gSpLight := Dlg.tbLight.Position;
      gSpReach := Dlg.tbReach.Position;
      gSpSpread := Dlg.tbSpread.Position;
      gSpSoftness := Dlg.tbSoftness.Position;
      gSpHeight := Dlg.tbHeight.Position;
      gSpDir := Dlg.tbDirection.Position;
      gSpPreset := Max(0, Dlg.cbLightColor.ItemIndex);
      gSpLightColor := Dlg.FLightColor;
      gSpAmbColor := Dlg.FAmbColor;
      SW := TStopwatch.StartNew;
      DoSpotlight(Bitmap, gSpCx, gSpCy, gSpExposure, gSpAmbient, gSpLight,
        gSpReach, gSpSpread, gSpSoftness, gSpHeight, gSpDir, gSpLightColor,
        gSpAmbColor);
      gMacroPending.Code := 'SPOTLIGHT';
      gMacroPending.Params := Format('%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d',
        [gSpExposure, gSpAmbient, gSpLight, gSpReach, gSpSoftness, gSpHeight,
         gSpDir, gSpCx, gSpCy, Integer(ColorToRGB(gSpLightColor)),
         Integer(ColorToRGB(gSpAmbColor)), gSpSpread]);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TSpotlightDlg }

procedure TSpotlightDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to High(cSpotColorNames) do
    cbLightColor.Items.Add(T(cSpotColorNames[I]));
  FCx := gSpCx;
  FCy := gSpCy;
  FLightColor := gSpLightColor;
  FAmbColor := gSpAmbColor;
  FLastPreset := EnsureRange(gSpPreset, 0, cSpotCustom);
  cbLightColor.ItemIndex := FLastPreset;
  pnlAmbColor.Color := FAmbColor;
  tbExposure.Min := 0;
  tbExposure.Max := 200;
  tbExposure.Position := gSpExposure;
  tbAmbient.Min := 0;
  tbAmbient.Max := 100;
  tbAmbient.Position := gSpAmbient;
  tbLight.Min := 0;
  tbLight.Max := 100;
  tbLight.Position := gSpLight;
  tbReach.Min := 1;
  tbReach.Max := 100;
  tbReach.Position := gSpReach;
  tbSpread.Min := 1;
  tbSpread.Max := 90;
  tbSpread.Position := gSpSpread;
  tbSoftness.Min := 0;
  tbSoftness.Max := 100;
  tbSoftness.Position := gSpSoftness;
  tbHeight.Min := 0;
  tbHeight.Max := 90;
  tbHeight.Position := gSpHeight;
  tbDirection.Min := 0;
  tbDirection.Max := 359;
  tbDirection.Position := gSpDir;
  pboxPreview.Cursor := crCross;
  pboxLamp.Cursor := crHandPoint;
  UpdateReadouts;
end;

procedure TSpotlightDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TSpotlightDlg.UpdateReadouts;
begin
  lblExposureVal.Caption := IntToStr(tbExposure.Position);
  lblAmbientVal.Caption := IntToStr(tbAmbient.Position);
  lblLightVal.Caption := IntToStr(tbLight.Position);
  lblReachVal.Caption := IntToStr(tbReach.Position);
  lblSpreadVal.Caption := IntToStr(tbSpread.Position);
  lblSoftnessVal.Caption := IntToStr(tbSoftness.Position);
  lblHeightVal.Caption := IntToStr(tbHeight.Position);
  lblDirectionVal.Caption := IntToStr(tbDirection.Position);
  // Kierunek ma znaczenie tylko dla lampy nizej niz 90 stopni
  tbDirection.Enabled := tbHeight.Position < 90;
  lblDirection.Enabled := tbDirection.Enabled;
  lblDirectionVal.Enabled := tbDirection.Enabled;
end;

procedure TSpotlightDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  pboxLamp.Invalidate;
  ApplyPreview;
end;

procedure TSpotlightDlg.cbLightColorChange(Sender: TObject);
var
  Col: TColor;
begin
  if cbLightColor.ItemIndex = cSpotCustom then
  begin
    Col := FLightColor;
    if PickColor(Col) then
      FLightColor := Col
    else
    begin
      // rezygnacja: powrot do poprzedniej pozycji listy
      cbLightColor.ItemIndex := FLastPreset;
      Exit;
    end;
  end
  else if cbLightColor.ItemIndex >= 0 then
    FLightColor := cSpotColors[cbLightColor.ItemIndex];
  FLastPreset := Max(0, cbLightColor.ItemIndex);
  ApplyPreview;
end;

procedure TSpotlightDlg.pnlAmbColorClick(Sender: TObject);
var
  Col: TColor;
begin
  Col := FAmbColor;
  if PickColor(Col) then
  begin
    FAmbColor := Col;
    pnlAmbColor.Color := Col;
    ApplyPreview;
  end;
end;

procedure TSpotlightDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoSpotlight(FWorkingPreview, FCx, FCy, tbExposure.Position,
    tbAmbient.Position, tbLight.Position, tbReach.Position,
    tbSpread.Position, tbSoftness.Position, tbHeight.Position,
    tbDirection.Position, FLightColor, FAmbColor);
  pboxPreview.Invalidate;
end;

function TSpotlightDlg.PreviewDestRect: TRect;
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

// Punkt podgladu -> cel swiatla w procentach zaznaczenia (poza nim - skraj).
procedure TSpotlightDlg.SetCentreFromPreview(X, Y: Integer);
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
  FCx := EnsureRange(Round((FX - gEffectGeomL) / GW * 100), 0, 100);
  FCy := EnsureRange(Round((FY - gEffectGeomT) / GH * 100), 0, 100);
  ApplyPreview;
end;

// Znacznik lampy (MX, MY) i uchwyt kierunku (HX, HY) w pikselach podgladu;
// uchwyt lezy na kresce od lampy w strone Kierunku, jak w PhotoImpakcie.
procedure TSpotlightDlg.PreviewMarker(out MX, MY, HX, HY: Integer);
var
  R: TRect;
  L, A: Double;
begin
  R := PreviewDestRect;
  MX := R.Left + Round((gEffectGeomL + FCx / 100 *
    (gEffectGeomR - gEffectGeomL)) * R.Width);
  MY := R.Top + Round((gEffectGeomT + FCy / 100 *
    (gEffectGeomB - gEffectGeomT)) * R.Height);
  L := Max(16, CtrlGap * 6);
  A := DegToRad(tbDirection.Position);
  HX := MX + Round(L * Cos(A));
  HY := MY - Round(L * Sin(A));
end;

procedure TSpotlightDlg.SetDirectionFromPreview(X, Y: Integer);
var
  MX, MY, HX, HY, D: Integer;
begin
  PreviewMarker(MX, MY, HX, HY);
  if (X = MX) and (Y = MY) then Exit;
  D := Round(RadToDeg(ArcTan2(MY - Y, X - MX)));
  if D < 0 then Inc(D, 360);
  // OnChange suwaka odswieza podglad i wykres
  tbDirection.Position := D mod 360;
end;

procedure TSpotlightDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  MX, MY, HX, HY: Integer;
begin
  if Button <> mbLeft then Exit;
  PreviewMarker(MX, MY, HX, HY);
  // uchwyt kierunku tylko przy lampie nizej niz 90 stopni
  FDirDrag := tbDirection.Enabled and
    (Hypot(X - HX, Y - HY) <= Max(6, CtrlGap * 2));
  if FDirDrag then
    SetDirectionFromPreview(X, Y)
  else
    SetCentreFromPreview(X, Y);
end;

procedure TSpotlightDlg.pboxPreviewMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
begin
  if not (ssLeft in Shift) then Exit;
  if FDirDrag then
    SetDirectionFromPreview(X, Y)
  else
    SetCentreFromPreview(X, Y);
end;

// Wykres lampy z boku: O - cel na powierzchni (srodek dolnej krawedzi),
// RMax - promien najwiekszego polkola; lampa po prawej, pod katem Wysokosci,
// w odleglosci z Zasiegu (liniowo po suwaku); Edge1/2 - miejsca, gdzie brzegi
// snopa trafiaja w powierzchnie albo w ramke wykresu.
procedure TSpotlightDlg.LampGeometry(out O: TPointF; out RMax: Double;
  out Lamp, Edge1, Edge2: TPointF);
var
  Pad, R, E, Axis, Half, Sep: Double;

  function EdgePoint(Ang: Double): TPointF;
  var
    DX, DY, TT, TB: Double;
  begin
    // promien z lampy pod katem Ang (os Y w dol); najblizsze przeciecie
    // z powierzchnia albo z ramka wykresu
    DX := Cos(Ang);
    DY := Sin(Ang);
    TB := 1E9;
    if DY > 1E-6 then TB := Min(TB, (O.Y - Lamp.Y) / DY);
    if DY < -1E-6 then TB := Min(TB, (Pad - Lamp.Y) / DY);
    if DX > 1E-6 then TB := Min(TB, (pboxLamp.Width - Pad - Lamp.X) / DX);
    if DX < -1E-6 then TB := Min(TB, (Pad - Lamp.X) / DX);
    TT := Max(0, TB);
    Result := PointF(Lamp.X + DX * TT, Lamp.Y + DY * TT);
  end;

begin
  Pad := Max(4, CtrlGap);
  RMax := Max(10.0, Min(pboxLamp.Width / 2 - Pad, pboxLamp.Height - 2 * Pad));
  O := PointF(pboxLamp.Width / 2, pboxLamp.Height - Pad);
  R := RMax * (cLampMinR + (1 - cLampMinR) * (tbReach.Position - 1) / 99);
  E := DegToRad(tbHeight.Position);
  Lamp := PointF(O.X + R * Cos(E), O.Y - R * Sin(E));
  // os snopa od lampy do celu, brzegi o pol rozwarcia w obie strony
  Axis := ArcTan2(O.Y - Lamp.Y, O.X - Lamp.X);
  Half := DegToRad(tbSpread.Position) / 2;
  Edge1 := EdgePoint(Axis - Half);
  Edge2 := EdgePoint(Axis + Half);
  // lampa na stole: dolny brzeg trafia w powierzchnie tuz przy lampie
  // i jego wezel chowal sie pod czerwonym; odsunac go wzdluz powierzchni
  Sep := 3 * Max(3, CtrlGap div 2 + 2);
  if Hypot(Edge1.X - Lamp.X, Edge1.Y - Lamp.Y) < Sep then
    Edge1 := PointF(Lamp.X - Sep, Edge1.Y);
  if Hypot(Edge2.X - Lamp.X, Edge2.Y - Lamp.Y) < Sep then
    Edge2 := PointF(Lamp.X - Sep, Edge2.Y);
end;

procedure TSpotlightDlg.pboxLampPaint(Sender: TObject);
var
  O, Lamp, E1, E2: TPointF;
  RMax: Double;
  K, D, R: Integer;

  procedure Node(P: TPointF; Col: TColor);
  begin
    with pboxLamp.Canvas do
    begin
      Pen.Color := clBlack;
      Pen.Width := 1;
      Brush.Color := Col;
      Rectangle(Round(P.X) - D, Round(P.Y) - D, Round(P.X) + D + 1,
        Round(P.Y) + D + 1);
    end;
  end;

begin
  LampGeometry(O, RMax, Lamp, E1, E2);
  D := Max(3, CtrlGap div 2 + 2);
  with pboxLamp.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxLamp.ClientRect);
    Brush.Style := bsClear;
    Pen.Color := clGray;
    Pen.Width := 1;
    // trzy polkola, pion i powierzchnia
    for K := 1 to 3 do
    begin
      R := Round(RMax * K / 3);
      Arc(Round(O.X) - R, Round(O.Y) - R, Round(O.X) + R + 1, Round(O.Y) + R + 1,
        Round(O.X) + R, Round(O.Y), Round(O.X) - R, Round(O.Y));
    end;
    MoveTo(Round(O.X), Round(O.Y));
    LineTo(Round(O.X), Round(O.Y - RMax));
    MoveTo(0, Round(O.Y));
    LineTo(pboxLamp.Width, Round(O.Y));
    Brush.Style := bsSolid;
    // snop: zielone brzegi od lampy
    Pen.Color := clLime;
    MoveTo(Round(Lamp.X), Round(Lamp.Y));
    LineTo(Round(E1.X), Round(E1.Y));
    MoveTo(Round(Lamp.X), Round(Lamp.Y));
    LineTo(Round(E2.X), Round(E2.Y));
  end;
  Node(E1, $00C05020);   // granatowe brzegi snopa
  Node(E2, $00C05020);
  Node(Lamp, clRed);     // lampa
end;

procedure TSpotlightDlg.pboxLampMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  O, Lamp, E1, E2: TPointF;
  RMax, Hit, DL, DE: Double;
begin
  if Button <> mbLeft then Exit;
  LampGeometry(O, RMax, Lamp, E1, E2);
  Hit := Max(6, CtrlGap * 2);
  // najblizszy wezel w zasiegu; klik obok wezlow przenosi lampe
  DL := Hypot(X - Lamp.X, Y - Lamp.Y);
  DE := Min(Hypot(X - E1.X, Y - E1.Y), Hypot(X - E2.X, Y - E2.Y));
  if (DE <= Hit) and (DE < DL) then
    FDrag := 2
  else
    FDrag := 1;
  // sam klik w brzeg snopa nic nie zmienia (odsuniety wezel lezy na osi);
  // rozwarcie zmienia dopiero ruch myszy
  if FDrag = 1 then
    DragLamp(X, Y);
end;

procedure TSpotlightDlg.pboxLampMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if (ssLeft in Shift) and (FDrag > 0) then
    DragLamp(X, Y);
end;

procedure TSpotlightDlg.pboxLampMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDrag := 0;
end;

// Przeciaganie na wykresie ustawia suwaki (OnChange suwakow odswieza reszte).
procedure TSpotlightDlg.DragLamp(X, Y: Integer);
var
  O, Lamp, E1, E2: TPointF;
  RMax, R, Ang, A1, A2, Diff: Double;
begin
  LampGeometry(O, RMax, Lamp, E1, E2);
  if FDrag = 1 then
  begin
    // lampa: kat nad powierzchnia (po lewej stronie celu - 90) i odleglosc
    Ang := RadToDeg(ArcTan2(O.Y - Y, X - O.X));
    if Ang < 0 then Ang := 0
    else if Ang > 90 then Ang := 90;
    R := Hypot(X - O.X, Y - O.Y) / RMax;
    tbHeight.Position := Round(Ang);
    tbReach.Position := EnsureRange(
      Round(1 + 99 * (R - cLampMinR) / (1 - cLampMinR)), 1, 100);
  end
  else if FDrag = 2 then
  begin
    // brzeg snopa: kat miedzy osia (lampa -> cel) a kierunkiem do kursora
    A1 := ArcTan2(O.Y - Lamp.Y, O.X - Lamp.X);
    A2 := ArcTan2(Y - Lamp.Y, X - Lamp.X);
    Diff := Abs(A2 - A1);
    if Diff > Pi then Diff := 2 * Pi - Diff;
    tbSpread.Position := EnsureRange(Round(2 * RadToDeg(Diff)), 1, 90);
  end;
end;

procedure TSpotlightDlg.RefitButtons;
var
  TH, M, ColR, LampW, LampH: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (tbExposure = nil) or (pboxLamp = nil) then Exit;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  // probka koloru otoczenia: wysokosc z czcionki, jak w Rozmiarze plotna
  pnlAmbColor.Width := TH * 3;
  pnlAmbColor.Height := TH + CtrlGap * 2;
  LayoutRowsPreviewRight(Self, pboxPreview, lblHint,
    [lblExposure, lblAmbient, lblAmbColor, lblLight, lblLightColor,
     lblReach, lblSpread, lblSoftness, lblHeight, lblDirection],
    [tbExposure, tbAmbient, pnlAmbColor, tbLight, cbLightColor,
     tbReach, tbSpread, tbSoftness, tbHeight, tbDirection],
    [lblExposureVal, lblAmbientVal, nil, lblLightVal, nil,
     lblReachVal, lblSpreadVal, lblSoftnessVal, lblHeightVal,
     lblDirectionVal],
    btnOK, btnCancel);
  // wykres lampy pod suwakami, na szerokosc kolumny kontrolek
  M := CtrlGap * 3;
  ColR := lblDirectionVal.Left + lblDirectionVal.Width;
  LampW := ColR - M;
  LampH := Min(LampW div 2 + CtrlGap * 2, TH * 9);
  pboxLamp.SetBounds(M, tbDirection.Top + tbDirection.Height + SectionGap,
    LampW, LampH);
  btnOK.Top := Max(btnOK.Top, pboxLamp.Top + pboxLamp.Height + SectionGap);
  btnCancel.Top := btnOK.Top;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TSpotlightDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
  MX, MY, HX, HY, D, K: Integer;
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
    PreviewMarker(MX, MY, HX, HY);
    D := Max(5, CtrlGap * 2);
    // kreska kierunku i zielony uchwyt (przy lampie nizej niz 90 stopni)
    if tbDirection.Enabled then
    begin
      Pen.Width := 3;
      Pen.Color := clBlack;
      MoveTo(MX, MY); LineTo(HX, HY);
      Pen.Width := 1;
      Pen.Color := clLime;
      MoveTo(MX, MY); LineTo(HX, HY);
      Pen.Color := clBlack;
      Brush.Color := clLime;
      K := Max(3, CtrlGap div 2 + 2);
      Rectangle(HX - K, HY - K, HX + K + 1, HY + K + 1);
    end;
    // znacznik lampy: krzyzyk bialy na czarnym, widoczny na kazdym tle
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
