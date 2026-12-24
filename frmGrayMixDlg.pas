unit frmGrayMixDlg;

// Szarosc z filtrami (2026-12-15): jasnosc 8 zakresow barw w szarosci
// (jak Czarno-bialy w Photoshopie / mieszanie B&W w Lightroomie) i gotowe
// filtry barwne jak szklo przed obiektywem. Zakresy i ich plynne przejscia
// wspolne z Korekcja wybranych barw (frmSelectiveColourDlg). Wszystkie
// suwaki na 0 - wynik jak Szarosc (ten sam wzor jasnosci).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar,
  frmSelectiveColourDlg;

type
  // jasnosc zakresu -100..100, kolejnosc = cSelColourRanges
  TGrayMixValues = array[0..cSelColourRangeCount - 1] of Integer;

  TGrayMixDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblFilter: TLabel;
    cbFilter: TComboBox;
    btnReset: TButton;
    lblMix0: TLabel;
    tbMix0: TTrackBar;
    lblMixVal0: TLabel;
    lblMix1: TLabel;
    tbMix1: TTrackBar;
    lblMixVal1: TLabel;
    lblMix2: TLabel;
    tbMix2: TTrackBar;
    lblMixVal2: TLabel;
    lblMix3: TLabel;
    tbMix3: TTrackBar;
    lblMixVal3: TLabel;
    lblMix4: TLabel;
    tbMix4: TTrackBar;
    lblMixVal4: TLabel;
    lblMix5: TLabel;
    tbMix5: TTrackBar;
    lblMixVal5: TLabel;
    lblMix6: TLabel;
    tbMix6: TTrackBar;
    lblMixVal6: TLabel;
    lblMix7: TLabel;
    tbMix7: TTrackBar;
    lblMixVal7: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure cbFilterChange(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure tbMixChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FLoading: Boolean;
    FLbl: array[0..cSelColourRangeCount - 1] of TLabel;
    FBar: array[0..cSelColourRangeCount - 1] of TTrackBar;
    FVal: array[0..cSelColourRangeCount - 1] of TLabel;
    function Values: TGrayMixValues;
    procedure SetValues(const V: TGrayMixValues);
    procedure ApplyPreview;
    function PreviewDestRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowGrayMixDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoGrayMix(Bitmap: TBitmap; const V: TGrayMixValues);
// Parametry makra: 8 liczb po kolei jak cSelColourRanges.
function GrayMixParams(const V: TGrayMixValues): string;
function GrayMixFromParams(const Params: string): TGrayMixValues;
function GrayMixMacroDetails(const Params: string): TArray<string>;

implementation

uses
  uI18n, uMacros, uEffectScale;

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
  // pozycje listy Filtr (klucze EN dla T())
  cGrayFilters: array[0..5] of string = ('No filter', 'Red filter',
    'Orange filter', 'Yellow filter', 'Green filter', 'Blue filter');
  // ustawienia suwakow filtra: czerwienie, pomarancze, zolcie, zielenie,
  // turkusy, blekity, fiolety, purpury. Filtr przepuszcza swoja barwe
  // (jasniejsza) i pochlania dopelniajaca (ciemniejsza).
  cGrayFilterValues: array[0..5] of TGrayMixValues = (
    (0, 0, 0, 0, 0, 0, 0, 0),
    (40, 30, 10, -30, -50, -60, -30, 20),
    (30, 40, 20, -20, -40, -50, -30, 10),
    (15, 25, 35, 0, -20, -35, -25, 0),
    (-30, -10, 20, 40, 20, -20, -30, -30),
    (-40, -30, -20, -10, 20, 40, 30, 0));
  // ponizej tej czystosci barwy klikniecie w podglad nie wybiera suwaka
  cPickMinChroma = 0.08;

// Jasnosc jak Szarosc (0,299 R + 0,587 G + 0,114 B), mnozona przez
// 1 + K * C: K - suwaki dwoch sasiednich zakresow wg odcienia (-1..1),
// C - czystosc barwy (szarosci bez zmian, barwy nasycone najmocniej).
procedure DoGrayMix(Bitmap: TBitmap; const V: TGrayMixValues);
var
  W, H, X, Y, I0, I1, I: Integer;
  Row: PRGBTripleArray;
  Lum, Hh, S, L, C, W1, K: Double;
  Any: Boolean;
  G: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Any := False;
  for I := 0 to High(V) do
    if V[I] <> 0 then Any := True;
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Lum := Row[X].R * 0.299 + Row[X].G * 0.587 + Row[X].B * 0.114;
      if Any then
      begin
        RgbToHsl(Row[X].R, Row[X].G, Row[X].B, Hh, S, L, C);
        if C > 0 then
        begin
          RangeWeights(Hh, I0, I1, W1);
          K := (V[I0] * (1 - W1) + V[I1] * W1) / 100;
          Lum := Lum * (1 + K * C);
        end;
      end;
      G := EnsureRange(Round(Lum), 0, 255);
      Row[X].R := G;
      Row[X].G := G;
      Row[X].B := G;
    end;
  end;
end;

function GrayMixParams(const V: TGrayMixValues): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(V) do
  begin
    if I > 0 then Result := Result + '|';
    Result := Result + IntToStr(V[I]);
  end;
end;

function GrayMixFromParams(const Params: string): TGrayMixValues;
var
  P: TArray<string>;
  I: Integer;
begin
  P := Params.Split(['|']);
  for I := 0 to High(Result) do
    if I < Length(P) then
      Result[I] := EnsureRange(StrToIntDef(P[I], 0), -100, 100)
    else
      Result[I] := 0;
end;

function GrayMixMacroDetails(const Params: string): TArray<string>;
var
  V: TGrayMixValues;
  I: Integer;
begin
  Result := nil;
  V := GrayMixFromParams(Params);
  for I := 0 to High(V) do
    if V[I] <> 0 then
      Result := Result + [T(cSelColourRanges[I]) + LabelColon + IntToStr(V[I])];
end;

function ShowGrayMixDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TGrayMixDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
  V: TGrayMixValues;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TGrayMixDlg.Create(Application);
  try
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
      V := Dlg.Values;
      DoGrayMix(Bitmap, V);
      gMacroPending.Code := 'GRAYMIX';
      gMacroPending.Params := GrayMixParams(V);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TGrayMixDlg }

procedure TGrayMixDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to cSelColourRangeCount - 1 do
  begin
    FLbl[I] := FindComponent('lblMix' + IntToStr(I)) as TLabel;
    FBar[I] := FindComponent('tbMix' + IntToStr(I)) as TTrackBar;
    FVal[I] := FindComponent('lblMixVal' + IntToStr(I)) as TLabel;
    FBar[I].Min := -100;
    FBar[I].Max := 100;
    FBar[I].Position := 0;
    FBar[I].Tag := I;
    FVal[I].Caption := '0';
  end;
  for I := 0 to High(cGrayFilters) do
    cbFilter.Items.Add(T(cGrayFilters[I]));
  cbFilter.ItemIndex := 0;
  pboxPreview.Cursor := crHandPoint;
  pboxPreview.Hint := T('Click the preview to pick the colour range');
  pboxPreview.ShowHint := True;
end;

procedure TGrayMixDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

function TGrayMixDlg.Values: TGrayMixValues;
var
  I: Integer;
begin
  for I := 0 to High(Result) do
    Result[I] := FBar[I].Position;
end;

procedure TGrayMixDlg.SetValues(const V: TGrayMixValues);
var
  I: Integer;
begin
  FLoading := True;
  try
    for I := 0 to High(V) do
    begin
      FBar[I].Position := V[I];
      FVal[I].Caption := IntToStr(V[I]);
    end;
  finally
    FLoading := False;
  end;
  ApplyPreview;
end;

procedure TGrayMixDlg.cbFilterChange(Sender: TObject);
begin
  if (cbFilter.ItemIndex >= 0) and (cbFilter.ItemIndex <= High(cGrayFilterValues)) then
    SetValues(cGrayFilterValues[cbFilter.ItemIndex]);
end;

procedure TGrayMixDlg.btnResetClick(Sender: TObject);
begin
  cbFilter.ItemIndex := 0;
  SetValues(cGrayFilterValues[0]);
end;

procedure TGrayMixDlg.tbMixChange(Sender: TObject);
var
  I: Integer;
begin
  I := TTrackBar(Sender).Tag;
  if (I >= 0) and (I < cSelColourRangeCount) and (FVal[I] <> nil) then
    FVal[I].Caption := IntToStr(FBar[I].Position);
  if FLoading then Exit;
  ApplyPreview;
end;

procedure TGrayMixDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) or (FBar[0] = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoGrayMix(FWorkingPreview, Values);
  pboxPreview.Invalidate;
end;

function TGrayMixDlg.PreviewDestRect: TRect;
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

// Klikniecie: barwa oryginalu pod kursorem -> suwak zakresu o wiekszym
// udziale dostaje fokus (strzalki go przesuwaja).
procedure TGrayMixDlg.pboxPreviewMouseDown(Sender: TObject;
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
  if W1 > 0.5 then I0 := I1;
  if FBar[I0].CanFocus then
    FBar[I0].SetFocus;
end;

// Uklad zwarty: Filtr z lista w jednym wierszu, Resetuj pod lista, potem
// 8 wierszy etykieta - suwak - odczyt (etykieta obok suwaka); podglad z prawej.
procedure TGrayMixDlg.RefitButtons;
var
  M, Y, I, TH, LblW, ValW, BarW, ColW, BarH, CbW: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (FBar[0] = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  // klucz „Filter” bez dwukropka - dokladany tutaj, po tlumaczeniu okna
  lblFilter.Caption := T('Filter') + LabelColon;
  LblW := Canvas.TextWidth(lblFilter.Caption);
  for I := 0 to cSelColourRangeCount - 1 do
    LblW := Max(LblW, Canvas.TextWidth(FLbl[I].Caption));
  ValW := Canvas.TextWidth('-100') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 12;
  CbW := 0;
  for I := 0 to cbFilter.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbFilter.Items[I]));
  CbW := CbW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  BarW := Max(BarW, CbW - ValW - CtrlGap);
  ColW := LblW + CtrlGap * 2 + BarW + CtrlGap + ValW;
  FitButton(btnReset);

  Y := M;
  cbFilter.SetBounds(M + LblW + CtrlGap * 2, Y, CbW, cbFilter.Height);
  lblFilter.Left := M;
  lblFilter.Top := Y + (cbFilter.Height - TH) div 2;
  Y := StackBelow(cbFilter, CtrlGap * 2);
  // rowno z prawa krawedzia listy (jak Korekcja wybranych barw): rozwinieta
  // lista zakrywa caly przycisk, wiec nie da sie go kliknac przez pomylke
  btnReset.Left := cbFilter.Left + CbW - btnReset.Width;
  btnReset.Top := Y;
  Y := StackBelow(btnReset, SectionGap);
  BarH := TH + CtrlGap * 2;
  for I := 0 to cSelColourRangeCount - 1 do
  begin
    FLbl[I].Left := M;
    FLbl[I].Top := Y + (BarH - TH) div 2;
    FBar[I].SetBounds(M + LblW + CtrlGap * 2, Y, BarW, BarH);
    FVal[I].AutoSize := False;
    FVal[I].Alignment := taRightJustify;
    FVal[I].SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
    Y := Y + BarH + RowGap;
  end;
  Y := Y + SectionGap;

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TGrayMixDlg.pboxPreviewPaint(Sender: TObject);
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
