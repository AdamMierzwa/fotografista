unit frmSelectiveColourDlg;

// Korekcja wybranych barw (2026-12-09): odcien, nasycenie i jasnosc osobno
// dla 8 zakresow barw (jak HSL w Lightroomie / Kolor selektywny w Photoshopie).
// Zakresy plynnie zachodza na siebie (bez pasow na przejsciach barw), piksele
// malo nasycone zmieniaja sie slabo albo wcale (korekta nieba nie barwi chmur).
// Klikniecie w podglad wybiera zakres barwy pod kursorem.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

const
  cSelColourRangeCount = 8;
  // nazwy zakresow (klucze EN dla T()) - jedno zrodlo dla okna i opisu kroku
  // makra (uMacros)
  cSelColourRanges: array[0..cSelColourRangeCount - 1] of string = (
    'Reds', 'Oranges', 'Yellows', 'Greens', 'Aquas', 'Blues', 'Purples',
    'Magentas');

type
  // [zakres, 0 = odcien -30..30, 1 = nasycenie -100..100, 2 = jasnosc -100..100]
  TSelColourValues = array[0..cSelColourRangeCount - 1, 0..2] of Integer;

  TSelectiveColourDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblRange: TLabel;
    cbRange: TComboBox;
    btnReset: TButton;
    lblHue: TLabel;
    tbHue: TTrackBar;
    lblHueVal: TLabel;
    lblSat: TLabel;
    tbSat: TTrackBar;
    lblSatVal: TLabel;
    lblLight: TLabel;
    tbLight: TTrackBar;
    lblLightVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure cbRangeChange(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure tbSliderChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FValues: TSelColourValues;
    FLoading: Boolean;
    procedure LoadRange;
    procedure UpdateReadouts;
    procedure ApplyPreview;
    function PreviewDestRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowSelectiveColourDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoSelectiveColour(Bitmap: TBitmap; const V: TSelColourValues);
// Parametry makra: 24 liczby (zakres po zakresie: odcien|nasycenie|jasnosc).
function SelColourParams(const V: TSelColourValues): string;
function SelColourFromParams(const Params: string): TSelColourValues;
// Udzialy dwoch sasiednich zakresow cSelColourRanges dla odcienia H (0..360)
// i barwa piksela w HSL (C = max - min, 0..1) - wspolne z frmGrayMixDlg.
procedure RangeWeights(H: Double; out I0, I1: Integer; out W1: Double);
procedure RgbToHsl(R, G, B: Byte; out H, S, L, C: Double);

implementation

uses
  uI18n, uMacros, uEffectScale, uConvolution;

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
  // srodki zakresow na kole barw (stopnie), kolejnosc = cSelColourRanges
  cRangeCenter: array[0..cSelColourRangeCount - 1] of Double = (
    0, 30, 60, 120, 180, 225, 270, 315);
  // ponizej tej czystosci barwy (max - min, 0..1) klikniecie w podglad nie
  // zmienia zakresu - szarosci nie naleza do zadnego
  cPickMinChroma = 0.08;

// Udzialy dwoch sasiednich zakresow dla odcienia H (0..360): miedzy srodkami
// I0 i I1 przejscie wygladzone (smoothstep), suma udzialow = 1.
procedure RangeWeights(H: Double; out I0, I1: Integer; out W1: Double);
var
  I: Integer;
  C0, C1, T: Double;
begin
  I0 := cSelColourRangeCount - 1;
  for I := 0 to cSelColourRangeCount - 1 do
    if H >= cRangeCenter[I] then
      I0 := I;
  I1 := (I0 + 1) mod cSelColourRangeCount;
  C0 := cRangeCenter[I0];
  C1 := cRangeCenter[I1];
  if C1 <= C0 then C1 := C1 + 360;
  if H < C0 then H := H + 360;
  T := (H - C0) / (C1 - C0);
  W1 := T * T * (3 - 2 * T);
end;

procedure RgbToHsl(R, G, B: Byte; out H, S, L, C: Double);
var
  Rf, Gf, Bf, Mx, Mn: Double;
begin
  Rf := R / 255; Gf := G / 255; Bf := B / 255;
  Mx := Max(Rf, Max(Gf, Bf));
  Mn := Min(Rf, Min(Gf, Bf));
  C := Mx - Mn;
  L := (Mx + Mn) / 2;
  if C = 0 then
  begin
    H := 0;
    S := 0;
    Exit;
  end;
  S := C / (1 - Abs(2 * L - 1));
  if Mx = Rf then
    H := 60 * (Gf - Bf) / C
  else if Mx = Gf then
    H := 60 * (Bf - Rf) / C + 120
  else
    H := 60 * (Rf - Gf) / C + 240;
  if H < 0 then H := H + 360;
  if H >= 360 then H := H - 360;
end;

function HslToRgb(H, S, L: Double): TRGBTriple;
var
  C, X, M, R1, G1, B1: Double;
begin
  C := (1 - Abs(2 * L - 1)) * S;
  X := C * (1 - Abs(Frac(H / 120) * 2 - 1));
  M := L - C / 2;
  if H < 60 then begin R1 := C; G1 := X; B1 := 0; end
  else if H < 120 then begin R1 := X; G1 := C; B1 := 0; end
  else if H < 180 then begin R1 := 0; G1 := C; B1 := X; end
  else if H < 240 then begin R1 := 0; G1 := X; B1 := C; end
  else if H < 300 then begin R1 := X; G1 := 0; B1 := C; end
  else begin R1 := C; G1 := 0; B1 := X; end;
  Result.R := Byte(EnsureRange(Round((R1 + M) * 255), 0, 255));
  Result.G := Byte(EnsureRange(Round((G1 + M) * 255), 0, 255));
  Result.B := Byte(EnsureRange(Round((B1 + M) * 255), 0, 255));
end;

// 2026-12-09 (zgloszenie: wydobywa szum na zdjeciach ze starych telefonow):
// o sile korekty decyduje lekko rozmyta kopia obrazu, zmiana idzie na
// oryginal. Wczesniej kazdy piksel sam wybieral zakres i sile, wiec w szumie
// sasiednie piksele dostawaly rozne korekty (roznice rosly), ciemny szum
// kolorowy mial wysokie nasycenie HSL i byl podbijany, a jasnosc wazona
// czystoscia barwy piksela zamieniala szum kolorowy w szum jasnosci.
// Teraz: zakres i czystosc barwy z kopii rozmytej (szum sie usrednia), sila
// wygaszana plynnie ponizej cFadeLo..cFadeHi czystosci (szarosci, biel, czern
// i zaszumione cienie bez zmian), jasnosc wazona czystoscia kopii rozmytej.
const
  cFadeLo = 0.04;
  cFadeHi = 0.12;
  // promien rozmycia sterujacego: czesc krotszego boku calego zdjecia
  // (3000 px -> 5 px); granica korekty przesuwa sie najwyzej o tyle
  cGuideDiv = 600;

procedure DoSelectiveColour(Bitmap: TBitmap; const V: TSelColourValues);
var
  W, Hh, X, Y, I, I0, I1: Integer;
  Row, GRow: PRGBTripleArray;
  H, S, L, C, Hg, Sg, Lg, Cg, W1, F, DH, DS, DL: Double;
  Any: Boolean;
  Guide: TBitmap;
begin
  W := Bitmap.Width;
  Hh := Bitmap.Height;
  if (W = 0) or (Hh = 0) then Exit;
  Any := False;
  for I := 0 to cSelColourRangeCount - 1 do
    if (V[I, 0] <> 0) or (V[I, 1] <> 0) or (V[I, 2] <> 0) then
      Any := True;
  if not Any then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Guide := TBitmap.Create;
  try
    BoxBlur(Bitmap, Guide, Max(1, Round(EffectMinSide(W, Hh) / cGuideDiv)));
    for Y := 0 to Hh - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      GRow := Guide.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        RgbToHsl(GRow[X].R, GRow[X].G, GRow[X].B, Hg, Sg, Lg, Cg);
        if Cg <= cFadeLo then Continue;
        F := Min(1, (Cg - cFadeLo) / (cFadeHi - cFadeLo));
        F := F * F * (3 - 2 * F);
        RangeWeights(Hg, I0, I1, W1);
        DH := (V[I0, 0] * (1 - W1) + V[I1, 0] * W1) * F;
        DS := (V[I0, 1] * (1 - W1) + V[I1, 1] * W1) / 100 * F;
        DL := (V[I0, 2] * (1 - W1) + V[I1, 2] * W1) / 100 * F;
        if (DH = 0) and (DS = 0) and (DL = 0) then Continue;
        RgbToHsl(Row[X].R, Row[X].G, Row[X].B, H, S, L, C);
        // odcien: przesuniecie w stopniach (szary piksel i tak bez zmian)
        H := H + DH;
        if H < 0 then H := H + 360;
        if H >= 360 then H := H - 360;
        // nasycenie: mnozone, wiec szarosc zostaje szaroscia
        S := EnsureRange(S * (1 + DS), 0, 1);
        // jasnosc: do bieli albo do czerni proporcjonalnie do zapasu; sila
        // wazona czystoscia barwy kopii rozmytej (jak dotad, ale bez szumu)
        DL := DL * Cg;
        if DL > 0 then
          L := L + (1 - L) * DL
        else
          L := L + L * DL;
        Row[X] := HslToRgb(H, S, EnsureRange(L, 0, 1));
      end;
    end;
  finally
    Guide.Free;
  end;
end;

function SelColourParams(const V: TSelColourValues): string;
var
  I, K: Integer;
begin
  Result := '';
  for I := 0 to cSelColourRangeCount - 1 do
    for K := 0 to 2 do
    begin
      if Result <> '' then Result := Result + '|';
      Result := Result + IntToStr(V[I, K]);
    end;
end;

function SelColourFromParams(const Params: string): TSelColourValues;
var
  P: TArray<string>;
  I, K, N: Integer;
begin
  P := Params.Split(['|']);
  for I := 0 to cSelColourRangeCount - 1 do
    for K := 0 to 2 do
    begin
      N := I * 3 + K;
      if N < Length(P) then
        Result[I, K] := StrToIntDef(P[N], 0)
      else
        Result[I, K] := 0;
    end;
end;

function ShowSelectiveColourDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TSelectiveColourDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TSelectiveColourDlg.Create(Application);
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

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      DoSelectiveColour(Bitmap, Dlg.FValues);
      gMacroPending.Code := 'SELCOLOUR';
      gMacroPending.Params := SelColourParams(Dlg.FValues);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TSelectiveColourDlg }

procedure TSelectiveColourDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to cSelColourRangeCount - 1 do
    cbRange.Items.Add(T(cSelColourRanges[I]));
  cbRange.ItemIndex := 0;
  FillChar(FValues, SizeOf(FValues), 0);
  tbHue.Min := -30;
  tbHue.Max := 30;
  tbSat.Min := -100;
  tbSat.Max := 100;
  tbLight.Min := -100;
  tbLight.Max := 100;
  pboxPreview.Cursor := crHandPoint;
  pboxPreview.Hint := T('Click the preview to pick the colour range');
  pboxPreview.ShowHint := True;
  LoadRange;
end;

procedure TSelectiveColourDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

// Suwaki pokazuja wartosci wybranego zakresu (bez przeliczania podgladu).
procedure TSelectiveColourDlg.LoadRange;
var
  I: Integer;
begin
  I := cbRange.ItemIndex;
  if I < 0 then Exit;
  FLoading := True;
  try
    tbHue.Position := FValues[I, 0];
    tbSat.Position := FValues[I, 1];
    tbLight.Position := FValues[I, 2];
  finally
    FLoading := False;
  end;
  UpdateReadouts;
end;

procedure TSelectiveColourDlg.UpdateReadouts;
begin
  lblHueVal.Caption := IntToStr(tbHue.Position) + #176;
  lblSatVal.Caption := IntToStr(tbSat.Position);
  lblLightVal.Caption := IntToStr(tbLight.Position);
end;

procedure TSelectiveColourDlg.cbRangeChange(Sender: TObject);
begin
  LoadRange;
end;

procedure TSelectiveColourDlg.btnResetClick(Sender: TObject);
begin
  if cbRange.ItemIndex < 0 then Exit;
  FValues[cbRange.ItemIndex, 0] := 0;
  FValues[cbRange.ItemIndex, 1] := 0;
  FValues[cbRange.ItemIndex, 2] := 0;
  LoadRange;
  ApplyPreview;
end;

procedure TSelectiveColourDlg.tbSliderChange(Sender: TObject);
var
  I: Integer;
begin
  UpdateReadouts;
  if FLoading then Exit;
  I := cbRange.ItemIndex;
  if I < 0 then Exit;
  FValues[I, 0] := tbHue.Position;
  FValues[I, 1] := tbSat.Position;
  FValues[I, 2] := tbLight.Position;
  ApplyPreview;
end;

procedure TSelectiveColourDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoSelectiveColour(FWorkingPreview, FValues);
  pboxPreview.Invalidate;
end;

function TSelectiveColourDlg.PreviewDestRect: TRect;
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

// Klikniecie: barwa oryginalu pod kursorem -> zakres o wiekszym udziale.
procedure TSelectiveColourDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
  Px, Py, I0, I1: Integer;
  Row: PRGBTripleArray;
  H, S, L, C, W1: Double;
begin
  if (Button <> mbLeft) or (FOriginalPreview = nil) then Exit;
  R := PreviewDestRect;
  if (R.Width = 0) or (X < R.Left) or (X >= R.Right) or (Y < R.Top) or
    (Y >= R.Bottom) then Exit;
  Px := EnsureRange((X - R.Left) * FOriginalPreview.Width div R.Width,
    0, FOriginalPreview.Width - 1);
  Py := EnsureRange((Y - R.Top) * FOriginalPreview.Height div R.Height,
    0, FOriginalPreview.Height - 1);
  Row := FOriginalPreview.ScanLine[Py];
  RgbToHsl(Row[Px].R, Row[Px].G, Row[Px].B, H, S, L, C);
  if C < cPickMinChroma then Exit;
  RangeWeights(H, I0, I1, W1);
  if W1 > 0.5 then
    cbRange.ItemIndex := I1
  else
    cbRange.ItemIndex := I0;
  LoadRange;
end;

// Uklad zwarty: zakres i suwaki z lewej, podglad z prawej. Etykieta zakresu
// w wierszu listy, Wyzeruj zakres pod lista (poza rzedem OK/Anuluj).
procedure TSelectiveColourDlg.RefitButtons;
var
  M, Y, ColW, TH, LblW, I: Integer;
begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  FitButton(btnReset);
  LblW := Canvas.TextWidth(lblRange.Caption);
  ColW := Max(Canvas.TextWidth('W') * 18, btnReset.Width);
  ColW := Max(ColW, Canvas.TextWidth(lblHue.Caption));
  ColW := Max(ColW, Canvas.TextWidth(lblSat.Caption));
  ColW := Max(ColW, Canvas.TextWidth(lblLight.Caption));
  for I := 0 to cbRange.Items.Count - 1 do
    ColW := Max(ColW, LblW + CtrlGap * 2 + Canvas.TextWidth(cbRange.Items[I]) +
      GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4);

  Y := M;
  cbRange.SetBounds(M + LblW + CtrlGap * 2, Y, ColW - LblW - CtrlGap * 2, cbRange.Height);
  lblRange.Left := M;
  lblRange.Top := Y + (cbRange.Height - TH) div 2;
  Y := StackBelow(cbRange, CtrlGap * 2);
  btnReset.Left := M + ColW - btnReset.Width;
  btnReset.Top := Y;
  Y := StackBelow(btnReset, SectionGap);
  Y := PlaceSliderColumn(Self, M, Y, ColW,
    [lblHue, lblSat, lblLight], [tbHue, tbSat, tbLight],
    [lblHueVal, lblSatVal, lblLightVal]);

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TSelectiveColourDlg.pboxPreviewPaint(Sender: TObject);
var
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    DestRect := PreviewDestRect;
    if DestRect.Width > 0 then
      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
  end;
end;

end.
