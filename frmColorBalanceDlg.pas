unit frmColorBalanceDlg;

// Balans kolorow (2026-12-16, plan Neona 5/8): przesuniecie barwy osobno
// w cieniach, poltonach i swiatlach (Color Balance / Split Toning).
// Trzy suwaki -100..100: cyjan-czerwony (kanal R), magenta-zielony (G),
// zolty-niebieski (B). Tablica na kanal z wagami zakresow liczonymi z wartosci
// kanalu (plynne przejscia, jak w GIMP-ie); "Zachowaj jasnosc" przywraca
// jasnosc piksela sprzed korekty. Wszystko na 0 - obraz bez zmian.
// Krok makra COLORBAL: 9 liczb (cienie R G B, poltony R G B, swiatla R G B)
// i 0/1 dla zachowania jasnosci.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  // [zakres 0 cienie, 1 poltony, 2 swiatla][suwak 0 R, 1 G, 2 B]
  TColorBalValues = array[0..2, 0..2] of Integer;

  TColorBalanceDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rbShadows: TRadioButton;
    rbMidtones: TRadioButton;
    rbHighlights: TRadioButton;
    lblLeft0: TLabel;
    tbBal0: TTrackBar;
    lblRight0: TLabel;
    lblVal0: TLabel;
    lblLeft1: TLabel;
    tbBal1: TTrackBar;
    lblRight1: TLabel;
    lblVal1: TLabel;
    lblLeft2: TLabel;
    tbBal2: TTrackBar;
    lblRight2: TLabel;
    lblVal2: TLabel;
    chkPreserve: TCheckBox;
    btnReset: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rbRangeClick(Sender: TObject);
    procedure tbBalChange(Sender: TObject);
    procedure chkPreserveClick(Sender: TObject);
    procedure btnResetClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FValues: TColorBalValues;
    FRange: Integer;
    FLoading: Boolean;
    FBar: array[0..2] of TTrackBar;
    FVal: array[0..2] of TLabel;
    FLeft: array[0..2] of TLabel;
    FRight: array[0..2] of TLabel;
    procedure LoadRange;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

procedure DoColorBalance(Bitmap: TBitmap; const V: TColorBalValues;
  Preserve: Boolean);
function ColorBalParams(const V: TColorBalValues; Preserve: Boolean): string;
procedure ColorBalFromParams(const Params: string; out V: TColorBalValues;
  out Preserve: Boolean);
function ColorBalMacroDetails(const Params: string): TArray<string>;
function ShowColorBalanceDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uI18n, uMacros, uEffectScale;

{$R *.dfm}

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  cRangeKeys: array[0..2] of string = ('Shadows', 'Midtones', 'Highlights');
  cLeftKeys: array[0..2] of string = ('Cyan', 'Magenta', 'Yellow');
  cRightKeys: array[0..2] of string = ('Red', 'Green', 'Blue');

var
  gLastPreserve: Boolean = True;

// Wagi zakresow dla wartosci kanalu 0..255 (plynne, jak w GIMP-ie).
procedure RangeWeights(Vv: Integer; out WLo, WMid, WHi: Double);
const
  A = 64.0;
  B = 85.0;
begin
  WLo := EnsureRange((Vv - B) / -A + 0.5, 0, 1) * 0.7;
  WMid := EnsureRange((Vv - B) / A + 0.5, 0, 1) *
    EnsureRange((Vv + B - 255) / -A + 0.5, 0, 1) * 0.7;
  WHi := EnsureRange((Vv + B - 255) / A + 0.5, 0, 1) * 0.7;
end;

procedure DoColorBalance(Bitmap: TBitmap; const V: TColorBalValues;
  Preserve: Boolean);
var
  Lut: array[0..2, 0..255] of Integer;
  I, Ch, X, Y, R, G, B, D: Integer;
  WLo, WMid, WHi: Double;
  Row: PRGBTripleArray;
  Any: Boolean;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then Exit;
  Any := False;
  for I := 0 to 2 do
    for Ch := 0 to 2 do
      if V[I, Ch] <> 0 then Any := True;
  if not Any then Exit;
  for I := 0 to 255 do
  begin
    RangeWeights(I, WLo, WMid, WHi);
    for Ch := 0 to 2 do
      Lut[Ch, I] := EnsureRange(Round(I + V[0, Ch] * WLo + V[1, Ch] * WMid +
        V[2, Ch] * WHi), 0, 255);
  end;
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to Bitmap.Width - 1 do
    begin
      R := Lut[0, Row[X].R];
      G := Lut[1, Row[X].G];
      B := Lut[2, Row[X].B];
      if Preserve then
      begin
        D := ((Row[X].R - R) * 299 + (Row[X].G - G) * 587 +
          (Row[X].B - B) * 114) div 1000;
        R := EnsureRange(R + D, 0, 255);
        G := EnsureRange(G + D, 0, 255);
        B := EnsureRange(B + D, 0, 255);
      end;
      Row[X].R := R;
      Row[X].G := G;
      Row[X].B := B;
    end;
  end;
end;

function ColorBalParams(const V: TColorBalValues; Preserve: Boolean): string;
var
  I, Ch: Integer;
begin
  Result := '';
  for I := 0 to 2 do
    for Ch := 0 to 2 do
      Result := Result + IntToStr(V[I, Ch]) + '|';
  Result := Result + IntToStr(Ord(Preserve));
end;

procedure ColorBalFromParams(const Params: string; out V: TColorBalValues;
  out Preserve: Boolean);
var
  P: TArray<string>;
  I, Ch: Integer;
begin
  P := Params.Split(['|']);
  for I := 0 to 2 do
    for Ch := 0 to 2 do
      if I * 3 + Ch < Length(P) then
        V[I, Ch] := EnsureRange(StrToIntDef(P[I * 3 + Ch], 0), -100, 100)
      else
        V[I, Ch] := 0;
  Preserve := (Length(P) < 10) or (P[9] <> '0');
end;

function ColorBalMacroDetails(const Params: string): TArray<string>;
var
  V: TColorBalValues;
  Preserve: Boolean;
  I: Integer;
begin
  Result := nil;
  ColorBalFromParams(Params, V, Preserve);
  for I := 0 to 2 do
    if (V[I, 0] <> 0) or (V[I, 1] <> 0) or (V[I, 2] <> 0) then
      Result := Result + [T(cRangeKeys[I]) + LabelColon +
        IntToStr(V[I, 0]) + ', ' + IntToStr(V[I, 1]) + ', ' + IntToStr(V[I, 2])];
  if Preserve then
    Result := Result + [T('Preserve brightness')];
end;

function ShowColorBalanceDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TColorBalanceDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TColorBalanceDlg.Create(Application);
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
    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;
    if Dlg.ShowModal = mrOk then
    begin
      gLastPreserve := Dlg.chkPreserve.Checked;
      SW := TStopwatch.StartNew;
      DoColorBalance(Bitmap, Dlg.FValues, Dlg.chkPreserve.Checked);
      gMacroPending.Code := 'COLORBAL';
      gMacroPending.Params := ColorBalParams(Dlg.FValues, Dlg.chkPreserve.Checked);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TColorBalanceDlg }

procedure TColorBalanceDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  FLoading := True;
  try
    for I := 0 to 2 do
    begin
      FBar[I] := FindComponent('tbBal' + IntToStr(I)) as TTrackBar;
      FVal[I] := FindComponent('lblVal' + IntToStr(I)) as TLabel;
      FLeft[I] := FindComponent('lblLeft' + IntToStr(I)) as TLabel;
      FRight[I] := FindComponent('lblRight' + IntToStr(I)) as TLabel;
      FBar[I].Min := -100;
      FBar[I].Max := 100;
      FBar[I].Position := 0;
      FBar[I].Tag := I;
    end;
    FRange := 1;
    rbMidtones.Checked := True;
    chkPreserve.Checked := gLastPreserve;
  finally
    FLoading := False;
  end;
  LoadRange;
end;

procedure TColorBalanceDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TColorBalanceDlg.LoadRange;
var
  I: Integer;
begin
  FLoading := True;
  try
    for I := 0 to 2 do
    begin
      FBar[I].Position := FValues[FRange, I];
      FVal[I].Caption := IntToStr(FValues[FRange, I]);
    end;
  finally
    FLoading := False;
  end;
end;

procedure TColorBalanceDlg.rbRangeClick(Sender: TObject);
begin
  if FLoading then Exit;
  if rbShadows.Checked then FRange := 0
  else if rbHighlights.Checked then FRange := 2
  else FRange := 1;
  LoadRange;
end;

procedure TColorBalanceDlg.tbBalChange(Sender: TObject);
var
  I: Integer;
begin
  I := TTrackBar(Sender).Tag;
  if (I < 0) or (I > 2) or (FVal[I] = nil) then Exit;
  FVal[I].Caption := IntToStr(FBar[I].Position);
  if FLoading then Exit;
  FValues[FRange, I] := FBar[I].Position;
  ApplyPreview;
end;

procedure TColorBalanceDlg.chkPreserveClick(Sender: TObject);
begin
  if FLoading then Exit;
  ApplyPreview;
end;

procedure TColorBalanceDlg.btnResetClick(Sender: TObject);
begin
  FillChar(FValues, SizeOf(FValues), 0);
  LoadRange;
  ApplyPreview;
end;

procedure TColorBalanceDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoColorBalance(FWorkingPreview, FValues, chkPreserve.Checked);
  EffectMaskPreview(FWorkingPreview, FOriginalPreview);   // poza zaznaczeniem oryginal
  pboxPreview.Invalidate;
end;

// Uklad zwarty: przelaczniki zakresu w jednym wierszu; wiersze suwakow:
// barwa lewa - suwak - barwa prawa - odczyt; pod nimi Zachowaj jasnosc
// i Resetuj; podglad z prawej.
procedure TColorBalanceDlg.RefitButtons;
var
  M, Y, X, I, TH, LW, RW, ValW, BarW, BarH, RbH, ColW: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (FBar[0] = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  RbH := TH + 4;
  LW := 0;
  RW := 0;
  for I := 0 to 2 do
  begin
    FLeft[I].Caption := T(cLeftKeys[I]);
    FRight[I].Caption := T(cRightKeys[I]);
    LW := Max(LW, Canvas.TextWidth(FLeft[I].Caption));
    RW := Max(RW, Canvas.TextWidth(FRight[I].Caption));
  end;
  ValW := Canvas.TextWidth('-100') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 12;
  BarH := TH + CtrlGap * 2;

  Y := M;
  X := M;
  rbShadows.SetBounds(X, Y, Canvas.TextWidth(rbShadows.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3, RbH);
  X := rbShadows.Left + rbShadows.Width + CtrlGap * 2;
  rbMidtones.SetBounds(X, Y, Canvas.TextWidth(rbMidtones.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3, RbH);
  X := rbMidtones.Left + rbMidtones.Width + CtrlGap * 2;
  rbHighlights.SetBounds(X, Y, Canvas.TextWidth(rbHighlights.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3, RbH);
  ColW := Max(rbHighlights.Left + rbHighlights.Width - M,
    LW + CtrlGap * 2 + BarW + CtrlGap * 2 + RW + CtrlGap + ValW);
  BarW := ColW - (LW + CtrlGap * 2 + CtrlGap * 2 + RW + CtrlGap + ValW);
  Y := Y + RbH + SectionGap;

  for I := 0 to 2 do
  begin
    FLeft[I].SetBounds(M + LW - Canvas.TextWidth(FLeft[I].Caption),
      Y + (BarH - TH) div 2, Canvas.TextWidth(FLeft[I].Caption), TH);
    FBar[I].SetBounds(M + LW + CtrlGap * 2, Y, BarW, BarH);
    FRight[I].SetBounds(FBar[I].Left + BarW + CtrlGap * 2,
      Y + (BarH - TH) div 2, Canvas.TextWidth(FRight[I].Caption), TH);
    FVal[I].AutoSize := False;
    FVal[I].Alignment := taRightJustify;
    FVal[I].SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
    Y := Y + BarH + RowGap;
  end;
  Y := Y + SectionGap;
  chkPreserve.SetBounds(M, Y, Canvas.TextWidth(chkPreserve.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3, RbH);
  FitButton(btnReset);
  btnReset.Left := M + ColW - btnReset.Width;
  btnReset.Top := Y + (RbH - btnReset.Height) div 2;
  Y := Max(Y + RbH, btnReset.Top + btnReset.Height) + SectionGap;

  pboxPreview.Left := M + ColW + M * 2;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TColorBalanceDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TW, TH: Integer;
  Sc: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if FWorkingPreview = nil then Exit;
    SrcW := FWorkingPreview.Width;
    SrcH := FWorkingPreview.Height;
    if (SrcW = 0) or (SrcH = 0) then Exit;
    TW := pboxPreview.ClientWidth;
    TH := pboxPreview.ClientHeight;
    Sc := Min(TW / SrcW, TH / SrcH);
    NewW := Round(SrcW * Sc);
    NewH := Round(SrcH * Sc);
    StretchDraw(Rect((TW - NewW) div 2, (TH - NewH) div 2,
      (TW - NewW) div 2 + NewW, (TH - NewH) div 2 + NewH),
      BeforeView(FWorkingPreview, FOriginalPreview));
  end;
end;

end.
