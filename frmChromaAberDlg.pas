unit frmChromaAberDlg;

// Korekta aberracji chromatycznej (2026-12-15) - odtworzenie okna PhotoImpact
// 12 "Correct Chromatic Aberration" (podrecznik PI 12, s. 88): kolor
// obwodki z gotowych probek albo pobrany z podgladu, Poziom 1-30 (domyslnie
// 20). Kazde klikniecie w podglad 100% dodaje kolejny kolor do usuwanych.
// Piksel w kolorze obwodki traci barwe (jasnosc zostaje), ale tylko w waskim
// pasie przy ostrej krawedzi - plaskie plamy tego koloru zostaja.
// Poziom = tolerancja odcienia: +/- 2 stopnie kola barw na jednostke.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TChromaColors = TArray<TColor>;

  TChromaAberDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    rbTemplate: TRadioButton;
    pboxSamples: TPaintBox;
    rbPick: TRadioButton;
    pboxPicked: TPaintBox;
    lblLevel: TLabel;
    tbLevel: TTrackBar;
    lblLevelVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure pboxZoomMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxSamplesPaint(Sender: TObject);
    procedure pboxSamplesMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPickedPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure rbModeClick(Sender: TObject);
    procedure tbLevelChange(Sender: TObject);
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
    FSample: Integer;
    FPicked: TChromaColors;
    function ActiveColors: TChromaColors;
    function ZoomFactor: Integer;
    function SampleSize: Integer;
    procedure ApplyPreview;
    procedure RenderFragment;
    procedure RebuildZoom(X, Y: Integer);
    procedure ZoomTimerTick(Sender: TObject);
    function CursorRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowChromaAberDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Level 1-30; Colors - kolory obwodek do usuniecia (pusta lista = bez zmian).
procedure DoChromaAber(Bitmap: TBitmap; Level: Integer; const Colors: TChromaColors);
// Parametry makra: "poziom|RRGGBB,RRGGBB,...".
function ChromaParams(Level: Integer; const Colors: TChromaColors): string;
procedure ChromaFromParams(const Params: string; out Level: Integer;
  out Colors: TChromaColors);
function ChromaMacroDetails(const Params: string): TArray<string>;

implementation

uses
  Vcl.Themes, uI18n, uMacros, uEffectScale;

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
  // gotowe probki jak w PhotoImpakcie: turkusowa, fioletowa, zolta obwodka
  cSamples: array[0..2] of TColor = ($00C8BE00, $00F03C78, $0028C8E6);
  // promien pasa przy krawedzi: 2 px przy szerokosci 1280 px (zdjecie z telefonu)
  cBandRadius = 2;
  cRefWidth = 1280;
  // skok jasnosci do sasiada, od ktorego zaczyna sie krawedz (pelna przy +30)
  cEdgeMin = 20;
  cEdgeFull = 30;

var
  // ustawienia z ostatniego OK do zamkniecia programu (Anuluj ich nie zmienia)
  gLastLevel: Integer = 20;
  gLastSample: Integer = 0;
  gLastPickMode: Boolean = False;
  gLastPicked: TChromaColors;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

function Lum(const P: TRGBTriple): Integer; inline;
begin
  Result := (P.R * 77 + P.G * 150 + P.B * 29) shr 8;
end;

// Odcien 0..360 i rozpietosc kanalow (max - min); szarosc - Spread = 0.
procedure HueSpread(R, G, B: Integer; out Hue: Double; out Spread: Integer);
var
  Mx, Mn: Integer;
begin
  Mx := Max(R, Max(G, B));
  Mn := Min(R, Min(G, B));
  Spread := Mx - Mn;
  Hue := 0;
  if Spread = 0 then Exit;
  if Mx = R then
  begin
    Hue := 60 * ((G - B) / Spread);
    if Hue < 0 then Hue := Hue + 360;
  end
  else if Mx = G then
    Hue := 60 * ((B - R) / Spread + 2)
  else
    Hue := 60 * ((R - G) / Spread + 4);
end;

function BandRadius(RefWidth: Double): Integer;
begin
  Result := Max(1, Round(cBandRadius * RefWidth / cRefWidth));
end;

// Rdzen: pas krawedzi liczony wierszami (pierscien 2R+1 wierszy maksimow),
// bez buforow wielkosci zdjecia. Wiersz Y zmieniany dopiero, gdy policzono
// krawedzie do Y+R - te wiersze czyta sie jeszcze niezmienione.
procedure DoChromaAberR(Bitmap: TBitmap; Level: Integer; const Colors: TChromaColors;
  Rr: Integer);
var
  W, H, Cnt, NextG, Y, X, I, K, Y0, Y1, Sp, Spread, L, M: Integer;
  HM: array of TArray<Byte>;
  VM, G: TArray<Byte>;
  LA, LB: TArray<Integer>;
  Row: PRGBTripleArray;
  Hues: TArray<Double>;
  Tol, Hue, D, Wt, Best, Ke, Kf: Double;

  procedure CalcRow(R: Integer);
  var
    XX, J, V: Integer;
    Ra, Rb: PRGBTripleArray;
    Dst: TArray<Byte>;
  begin
    Ra := Bitmap.ScanLine[R];
    Rb := Bitmap.ScanLine[Min(R + 1, H - 1)];
    for XX := 0 to W - 1 do
    begin
      LA[XX] := Lum(Ra[XX]);
      LB[XX] := Lum(Rb[XX]);
    end;
    for XX := 0 to W - 1 do
    begin
      V := Max(Abs(LA[Min(XX + 1, W - 1)] - LA[XX]), Abs(LB[XX] - LA[XX]));
      G[XX] := Min(255, V);
    end;
    Dst := HM[R mod Cnt];
    for XX := 0 to W - 1 do
    begin
      V := 0;
      for J := Max(0, XX - Rr) to Min(W - 1, XX + Rr) do
        if G[J] > V then V := G[J];
      Dst[XX] := V;
    end;
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) or (Length(Colors) = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Level := EnsureRange(Level, 1, 30);
  Tol := Level * 2.0;
  // odcienie kolorow do usuniecia (szary kolor nie ma odcienia - pominiety)
  Hues := nil;
  for I := 0 to High(Colors) do
  begin
    HueSpread(GetRValue(ColorToRGB(Colors[I])), GetGValue(ColorToRGB(Colors[I])),
      GetBValue(ColorToRGB(Colors[I])), Hue, Sp);
    if Sp > 0 then
      Hues := Hues + [Hue];
  end;
  if Length(Hues) = 0 then Exit;

  Rr := Max(1, Rr);
  Cnt := 2 * Rr + 1;
  SetLength(HM, Cnt);
  for I := 0 to Cnt - 1 do
    SetLength(HM[I], W);
  SetLength(VM, W);
  SetLength(G, W);
  SetLength(LA, W);
  SetLength(LB, W);
  NextG := 0;
  for Y := 0 to H - 1 do
  begin
    while NextG <= Min(H - 1, Y + Rr) do
    begin
      CalcRow(NextG);
      Inc(NextG);
    end;
    Y0 := Max(0, Y - Rr);
    Y1 := Min(H - 1, Y + Rr);
    for X := 0 to W - 1 do
    begin
      M := 0;
      for K := Y0 to Y1 do
        if HM[K mod Cnt][X] > M then M := HM[K mod Cnt][X];
      VM[X] := M;
    end;
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      if VM[X] <= cEdgeMin then Continue;
      HueSpread(Row[X].R, Row[X].G, Row[X].B, Hue, Spread);
      if Spread <= 8 then Continue;
      Best := 0;
      for I := 0 to High(Hues) do
      begin
        D := Abs(Hue - Hues[I]);
        if D > 180 then D := 360 - D;
        Wt := 1 - D / Tol;
        if Wt > Best then Best := Wt;
      end;
      if Best <= 0 then Continue;
      Ke := Min(1.0, (VM[X] - cEdgeMin) / cEdgeFull);
      Kf := 1 - Best * Ke * Min(1.0, (Spread - 8) / 24);
      L := Lum(Row[X]);
      Row[X].R := ClampByte(Round(L + (Row[X].R - L) * Kf));
      Row[X].G := ClampByte(Round(L + (Row[X].G - L) * Kf));
      Row[X].B := ClampByte(Round(L + (Row[X].B - L) * Kf));
    end;
  end;
end;

procedure DoChromaAber(Bitmap: TBitmap; Level: Integer; const Colors: TChromaColors);
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  DoChromaAberR(Bitmap, Level, Colors, BandRadius(Bitmap.Width * gEffectRefScale));
end;

function ColorHex(C: TColor): string;
begin
  C := ColorToRGB(C);
  Result := IntToHex(GetRValue(C), 2) + IntToHex(GetGValue(C), 2) +
    IntToHex(GetBValue(C), 2);
end;

function ChromaParams(Level: Integer; const Colors: TChromaColors): string;
var
  I: Integer;
begin
  Result := IntToStr(Level) + '|';
  for I := 0 to High(Colors) do
  begin
    if I > 0 then Result := Result + ',';
    Result := Result + ColorHex(Colors[I]);
  end;
end;

procedure ChromaFromParams(const Params: string; out Level: Integer;
  out Colors: TChromaColors);
var
  P, Cs: TArray<string>;
  I, V: Integer;
  S: string;
begin
  Colors := nil;
  P := Params.Split(['|']);
  Level := 20;
  if Length(P) > 0 then
    Level := EnsureRange(StrToIntDef(Trim(P[0]), 20), 1, 30);
  if Length(P) < 2 then Exit;
  Cs := P[1].Split([',']);
  for I := 0 to High(Cs) do
  begin
    S := Trim(Cs[I]);
    if (Length(S) = 6) and TryStrToInt('$' + S, V) then
      Colors := Colors + [TColor(RGB((V shr 16) and $FF, (V shr 8) and $FF, V and $FF))];
  end;
end;

function ChromaMacroDetails(const Params: string): TArray<string>;
var
  Level, I: Integer;
  Colors: TChromaColors;
  S: string;
begin
  ChromaFromParams(Params, Level, Colors);
  S := '';
  for I := 0 to High(Colors) do
  begin
    if S <> '' then S := S + ' ';
    S := S + '#' + ColorHex(Colors[I]);
  end;
  Result := [T('Level') + LabelColon + IntToStr(Level),
    T('Colour') + LabelColon + S];
end;

function ShowChromaAberDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TChromaAberDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
  Cols: TChromaColors;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TChromaAberDlg.Create(Application);
  try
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

    // podglad 100% tej samej wielkosci co caly obraz obok (jak Ziarno filmowe)
    Dlg.FNavW := pw;
    Dlg.FNavH := ph;
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomX := Max(0, (Bitmap.Width - pw) div 2);
    Dlg.FZoomY := Max(0, (Bitmap.Height - ph) div 2);
    Dlg.pboxPreview.SetBounds(Dlg.pboxPreview.Left, Dlg.pboxPreview.Top, pw, ph);
    Dlg.pboxZoom.SetBounds(Dlg.pboxZoom.Left, Dlg.pboxZoom.Top, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Cols := Dlg.ActiveColors;
      DoChromaAber(Bitmap, Dlg.tbLevel.Position, Cols);
      gLastLevel := Dlg.tbLevel.Position;
      gLastSample := Dlg.FSample;
      gLastPickMode := Dlg.rbPick.Checked;
      gLastPicked := Copy(Dlg.FPicked);
      gMacroPending.Code := 'CHROMAB';
      gMacroPending.Params := ChromaParams(Dlg.tbLevel.Position, Cols);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TChromaAberDlg }

procedure TChromaAberDlg.FormCreate(Sender: TObject);
begin
  DoubleBuffered := True;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  FSample := EnsureRange(gLastSample, 0, High(cSamples));
  FPicked := Copy(gLastPicked);
  if gLastPickMode then
    rbPick.Checked := True
  else
    rbTemplate.Checked := True;
  tbLevel.Position := gLastLevel;
  lblLevelVal.Caption := IntToStr(tbLevel.Position);
  pboxZoom.Cursor := crCross;
  pboxPreview.Cursor := crHandPoint;
  pboxSamples.Cursor := crHandPoint;
end;

procedure TChromaAberDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

function TChromaAberDlg.ActiveColors: TChromaColors;
begin
  if rbPick.Checked then
    Result := Copy(FPicked)
  else
    Result := [cSamples[FSample]];
end;

function TChromaAberDlg.ZoomFactor: Integer;
begin
  if chkZoom2.Checked then Result := 4 else Result := 1;
end;

function TChromaAberDlg.SampleSize: Integer;
begin
  Canvas.Font.Assign(Font);
  Result := Canvas.TextHeight('Wg') * 2;
end;

procedure TChromaAberDlg.tbLevelChange(Sender: TObject);
begin
  lblLevelVal.Caption := IntToStr(tbLevel.Position);
  ApplyPreview;
end;

procedure TChromaAberDlg.rbModeClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TChromaAberDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) or (FSourceBmp = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoChromaAberR(FWorkingPreview, tbLevel.Position, ActiveColors,
    BandRadius(FNavW * gEffectRefScale));
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
  pboxPicked.Invalidate;
  pboxSamples.Invalidate;
end;

// Wycinek 1:1 z marginesem pasa krawedzi - brzegi wycinka licza sie jak
// w calym zdjeciu.
procedure TChromaAberDlg.RenderFragment;
var
  Rr, Mg, X0, Y0, X1, Y1, CW, CH: Integer;
  Region: TBitmap;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  Rr := BandRadius(FSourceBmp.Width * gEffectRefScale);
  Mg := Rr + 2;
  X0 := Max(0, FZoomX - Mg);
  Y0 := Max(0, FZoomY - Mg);
  X1 := Min(FSourceBmp.Width, FZoomX + FZoomW + Mg);
  Y1 := Min(FSourceBmp.Height, FZoomY + FZoomH + Mg);
  CW := X1 - X0;
  CH := Y1 - Y0;
  if (CW <= 0) or (CH <= 0) then Exit;
  Region := TBitmap.Create;
  try
    Region.PixelFormat := pf24bit;
    Region.SetSize(CW, CH);
    Region.Canvas.CopyRect(Rect(0, 0, CW, CH), FSourceBmp.Canvas,
      Rect(X0, Y0, X1, Y1));
    DoChromaAberR(Region, tbLevel.Position, ActiveColors, Rr);
    FZoomBmp.Canvas.Brush.Color := ThemeFace;
    FZoomBmp.Canvas.FillRect(Rect(0, 0, FZoomBmp.Width, FZoomBmp.Height));
    FZoomBmp.Canvas.CopyRect(
      Rect(0, 0, Min(FZoomW, FSourceBmp.Width - FZoomX), Min(FZoomH, FSourceBmp.Height - FZoomY)),
      Region.Canvas,
      Rect(FZoomX - X0, FZoomY - Y0,
        FZoomX - X0 + Min(FZoomW, FSourceBmp.Width - FZoomX),
        FZoomY - Y0 + Min(FZoomH, FSourceBmp.Height - FZoomY)));
  finally
    Region.Free;
  end;
  FZoomDirty := False;
end;

function TChromaAberDlg.CursorRect: TRect;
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

procedure TChromaAberDlg.RebuildZoom(X, Y: Integer);
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  X := EnsureRange(X, 0, Max(0, FSourceBmp.Width - FZoomW));
  Y := EnsureRange(Y, 0, Max(0, FSourceBmp.Height - FZoomH));
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  FZoomX := X;
  FZoomY := Y;
  pboxPreview.Invalidate;
  FZoomDirty := True;
  if (FZoomTimer <> nil) and not FZoomTimer.Enabled then
    FZoomTimer.Enabled := True;
end;

procedure TChromaAberDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

// Fragment 100% przesuwa sie tylko kliknieciem albo przeciaganiem z wcisnietym
// przyciskiem - sam ruch myszy w drodze do podgladu 100% (gdzie pobiera sie
// kolor) nie moze go zmieniac.
procedure TChromaAberDlg.pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
    pboxPreviewMouseMove(Sender, [ssLeft], X, Y);
end;

procedure TChromaAberDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if not (ssLeft in Shift) then Exit;
  if (FSourceBmp = nil) or (FNavW = 0) or (FNavH = 0) then Exit;
  RebuildZoom(Round(X * FSourceBmp.Width / FNavW) - FZoomW div 2,
    Round(Y * FSourceBmp.Height / FNavH) - FZoomH div 2);
end;

procedure TChromaAberDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
      Draw(0, 0, BeforeView(FWorkingPreview, FOriginalPreview));
    if (FSourceBmp <> nil) and (FZoomW > 0) and (FZoomH > 0) then
    begin
      // ramka obszaru podgladu 100%
      R := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Width := 1;
      Pen.Color := clBlack;
      Rectangle(R);
      Pen.Color := clWhite;
      Rectangle(Rect(R.Left - 1, R.Top - 1, R.Right + 1, R.Bottom + 1));
      Brush.Style := bsSolid;
    end;
  end;
end;

procedure TChromaAberDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
    EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
    if Assigned(FZoomBmp) then
    begin
      // bez wygladzania: piksel zdjecia = kwadrat 4 x 4
      SetStretchBltMode(Handle, COLORONCOLOR);
      StretchBlt(Handle, 0, 0, FZoomW * ZoomFactor, FZoomH * ZoomFactor,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY).Canvas.Handle,
        0, 0, FZoomW, FZoomH, SRCCOPY);
    end;
  end;
end;

// Klikniecie w podglad 100%: kolor z oryginalu (najbardziej barwny piksel
// 3 x 3 wokol kursora - obwodka ma 1-2 px) dopisany do usuwanych kolorow.
procedure TChromaAberDlg.pboxZoomMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  F, SX, SY, XX, YY, Sp, BestSp: Integer;
  Row: PRGBTripleArray;
  Hue: Double;
  Best: TColor;
begin
  if (Button <> mbLeft) or (FSourceBmp = nil) then Exit;
  F := ZoomFactor;
  SX := FZoomX + X div F;
  SY := FZoomY + Y div F;
  if (SX < 0) or (SY < 0) or (SX >= FSourceBmp.Width) or (SY >= FSourceBmp.Height) then Exit;
  BestSp := -1;
  Best := clBlack;
  for YY := Max(0, SY - 1) to Min(FSourceBmp.Height - 1, SY + 1) do
  begin
    Row := FSourceBmp.ScanLine[YY];
    for XX := Max(0, SX - 1) to Min(FSourceBmp.Width - 1, SX + 1) do
    begin
      HueSpread(Row[XX].R, Row[XX].G, Row[XX].B, Hue, Sp);
      if Sp > BestSp then
      begin
        BestSp := Sp;
        Best := TColor(RGB(Row[XX].R, Row[XX].G, Row[XX].B));
      end;
    end;
  end;
  if BestSp <= 8 then Exit;   // szarosc - nie ma czego usuwac
  FPicked := FPicked + [Best];
  rbPick.Checked := True;
  ApplyPreview;
end;

procedure TChromaAberDlg.pboxSamplesPaint(Sender: TObject);
var
  I, S, X: Integer;
  Fg: TColor;
begin
  S := SampleSize;
  Fg := StyleServices.GetSystemColor(clHighlight);
  with pboxSamples.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := ThemeFace;
    FillRect(pboxSamples.ClientRect);
    for I := 0 to High(cSamples) do
    begin
      X := I * (S + CtrlGap * 2);
      Brush.Color := cSamples[I];
      Pen.Width := 1;
      Pen.Color := StyleServices.GetSystemColor(clWindowText);
      Rectangle(X + 3, 3, X + S - 3, S - 3);
      if (I = FSample) and rbTemplate.Checked then
      begin
        Brush.Style := bsClear;
        Pen.Color := Fg;
        Pen.Width := 2;
        Rectangle(X + 1, 1, X + S, S);
        Brush.Style := bsSolid;
        Pen.Width := 1;
      end;
    end;
  end;
end;

procedure TChromaAberDlg.pboxSamplesMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if Button <> mbLeft then Exit;
  I := X div (SampleSize + CtrlGap * 2);
  if (I < 0) or (I > High(cSamples)) then Exit;
  FSample := I;
  rbTemplate.Checked := True;
  pboxSamples.Invalidate;
  ApplyPreview;
end;

// Kwadrat z ostatnio pobranym kolorem (pusty, dopoki nic nie pobrano).
procedure TChromaAberDlg.pboxPickedPaint(Sender: TObject);
var
  S: Integer;
begin
  S := pboxPicked.Height;
  with pboxPicked.Canvas do
  begin
    Brush.Style := bsSolid;
    Brush.Color := ThemeFace;
    FillRect(pboxPicked.ClientRect);
    Pen.Width := 1;
    Pen.Color := StyleServices.GetSystemColor(clWindowText);
    if Length(FPicked) > 0 then
      Brush.Color := FPicked[High(FPicked)]
    else
      Brush.Style := bsClear;
    Rectangle(3, 3, S - 3, S - 3);
    Brush.Style := bsSolid;
  end;
end;

// Tu 400% zamiast wspolnego 200% (2026-12-15): obwodka ma 1-2 px, a podglad
// sluzy do trafienia w nia probnikiem - calosc widac w lewym oknie.
procedure TChromaAberDlg.chkZoom2Click(Sender: TObject);
var
  CX, CY: Integer;
begin
  if FSourceBmp = nil then Exit;
  CX := FZoomX + FZoomW div 2;
  CY := FZoomY + FZoomH div 2;
  FZoomW := Max(1, pboxZoom.Width div ZoomFactor);
  FZoomH := Max(1, pboxZoom.Height div ZoomFactor);
  FZoomX := EnsureRange(CX - FZoomW div 2, 0, Max(0, FSourceBmp.Width - FZoomW));
  FZoomY := EnsureRange(CY - FZoomH div 2, 0, Max(0, FSourceBmp.Height - FZoomH));
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

// Uklad: caly obraz i podglad 100% u gory, pod nimi wybor koloru (przycisk
// wyboru z probkami albo z pobranym kolorem obok) i Poziom.
procedure TChromaAberDlg.RefitButtons;
var
  M, TH, S, Y, XS, RbW, ColW: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (FNavW = 0) then Exit;
  rbTemplate.Caption := T('Colour from samples');
  rbPick.Caption := T('Colour picked from the preview');
  lblLevel.Caption := T('Level') + LabelColon;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  S := SampleSize;

  pboxPreview.SetBounds(M, M, FNavW, FNavH);
  pboxZoom.SetBounds(M + FNavW + CtrlGap * 2, M, FNavW, FNavH);
  PlaceZoom2Check(Self, chkZoom2, pboxZoom);
  Y := Max(StackBelow(pboxPreview, SectionGap), StackBelow(chkZoom2, SectionGap));

  RbW := Max(Canvas.TextWidth(rbTemplate.Caption), Canvas.TextWidth(rbPick.Caption)) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;
  XS := M + RbW + CtrlGap * 2;
  pboxSamples.SetBounds(XS, Y, Length(cSamples) * (S + CtrlGap * 2), S);
  rbTemplate.SetBounds(M, Y + (S - (TH + CtrlGap)) div 2, RbW, TH + CtrlGap);
  Y := StackBelow(pboxSamples, RowGap * 2);
  pboxPicked.SetBounds(XS, Y, S, S);
  rbPick.SetBounds(M, Y + (S - (TH + CtrlGap)) div 2, RbW, TH + CtrlGap);
  Y := StackBelow(pboxPicked, SectionGap);

  ColW := Max(Canvas.TextWidth('W') * 18, Canvas.TextWidth(lblLevel.Caption));
  Y := PlaceSliderColumn(Self, M, Y, ColW, [lblLevel], [tbLevel], [lblLevelVal]);

  btnOK.Top := Y;
  btnCancel.Top := Y;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

end.
