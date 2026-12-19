unit frmCanvasSizeDlg;

// Rozmiar plotna (2026-12-16): pas wokol zdjecia bez skalowania - margines
// z kazdej strony i dodatkowy pas u dolu (passe-partout), w procentach
// krotszego boku (makra i wsad daja te sama ramke na roznych rozmiarach),
// kolor pasa. Krok makra CANVAS: margines|dol|kolor (hex RRGGBB).
// Ustawienia pamietane do zamkniecia programu.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TCanvasSizeDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblMargin: TLabel;
    tbMargin: TTrackBar;
    lblMarginVal: TLabel;
    lblBottom: TLabel;
    tbBottom: TTrackBar;
    lblBottomVal: TLabel;
    lblColor: TLabel;
    pnlColor: TPanel;
    lblNewSize: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure tbChange(Sender: TObject);
    procedure pnlColorClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FSrcW, FSrcH: Integer;
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FColor: TColor;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

// Szerokosci pasow w pikselach dla obrazu W x H.
procedure CanvasMargins(W, H, MarginPct, BottomPct: Integer;
  out L, T, R, B: Integer);
procedure DoCanvasSize(Bitmap: TBitmap; MarginPct, BottomPct: Integer;
  Color: TColor);
function CanvasParams(MarginPct, BottomPct: Integer; Color: TColor): string;
procedure CanvasFromParams(const Params: string; out MarginPct,
  BottomPct: Integer; out Color: TColor);
function CanvasMacroDetails(const Params: string): TArray<string>;
function ShowCanvasSizeDlg(Bitmap: TBitmap; out MarginPct, BottomPct: Integer;
  out Color: TColor): Boolean;

implementation

uses
  uI18n, uColorPicker;

{$R *.dfm}

var
  gLastMargin: Integer = 5;
  gLastBottom: Integer = 0;
  gLastColor: TColor = clWhite;

procedure CanvasMargins(W, H, MarginPct, BottomPct: Integer;
  out L, T, R, B: Integer);
var
  S: Integer;
begin
  S := Min(W, H);
  L := Round(S * MarginPct / 100);
  T := L;
  R := L;
  B := L + Round(S * BottomPct / 100);
end;

procedure DoCanvasSize(Bitmap: TBitmap; MarginPct, BottomPct: Integer;
  Color: TColor);
var
  L, T, R, B: Integer;
  New: TBitmap;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  CanvasMargins(Bitmap.Width, Bitmap.Height, MarginPct, BottomPct, L, T, R, B);
  if L + R + T + B = 0 then Exit;
  New := TBitmap.Create;
  try
    New.PixelFormat := Bitmap.PixelFormat;
    New.SetSize(Bitmap.Width + L + R, Bitmap.Height + T + B);
    New.Canvas.Brush.Color := Color;
    New.Canvas.FillRect(Rect(0, 0, New.Width, New.Height));
    BitBlt(New.Canvas.Handle, L, T, Bitmap.Width, Bitmap.Height,
      Bitmap.Canvas.Handle, 0, 0, SRCCOPY);
    Bitmap.Assign(New);
  finally
    New.Free;
  end;
end;

function CanvasParams(MarginPct, BottomPct: Integer; Color: TColor): string;
var
  C: Integer;
begin
  C := ColorToRGB(Color);
  Result := IntToStr(MarginPct) + '|' + IntToStr(BottomPct) + '|' +
    IntToHex(GetRValue(C), 2) + IntToHex(GetGValue(C), 2) +
    IntToHex(GetBValue(C), 2);
end;

procedure CanvasFromParams(const Params: string; out MarginPct,
  BottomPct: Integer; out Color: TColor);
var
  P: TArray<string>;
  V: Integer;
begin
  P := Params.Split(['|']);
  MarginPct := 5;
  BottomPct := 0;
  Color := clWhite;
  if Length(P) > 0 then MarginPct := EnsureRange(StrToIntDef(P[0], 5), 0, 50);
  if Length(P) > 1 then BottomPct := EnsureRange(StrToIntDef(P[1], 0), 0, 50);
  if (Length(P) > 2) and (Length(P[2]) = 6) then
  begin
    V := StrToIntDef('$' + P[2], -1);
    if V >= 0 then
      Color := TColor(RGB((V shr 16) and $FF, (V shr 8) and $FF, V and $FF));
  end;
end;

function CanvasMacroDetails(const Params: string): TArray<string>;
var
  M, Bt: Integer;
  C: TColor;
  P: TArray<string>;
begin
  CanvasFromParams(Params, M, Bt, C);
  P := Params.Split(['|']);
  Result := [T('Margin') + LabelColon + IntToStr(M) + '%',
    T('Extra at the bottom') + LabelColon + IntToStr(Bt) + '%'];
  if Length(P) > 2 then
    Result := Result + [T('Colour') + LabelColon + '#' + P[2]];
end;

function ShowCanvasSizeDlg(Bitmap: TBitmap; out MarginPct, BottomPct: Integer;
  out Color: TColor): Boolean;
var
  Dlg: TCanvasSizeDlg;
  Scale: Double;
  pw, ph: Integer;
begin
  Result := False;
  MarginPct := gLastMargin;
  BottomPct := gLastBottom;
  Color := gLastColor;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TCanvasSizeDlg.Create(Application);
  try
    Dlg.FSrcW := Bitmap.Width;
    Dlg.FSrcH := Bitmap.Height;
    Dlg.FColor := gLastColor;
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
    Dlg.tbMargin.Position := gLastMargin;
    Dlg.tbBottom.Position := gLastBottom;
    Dlg.pnlColor.Color := gLastColor;
    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;
    if Dlg.ShowModal = mrOk then
    begin
      MarginPct := Dlg.tbMargin.Position;
      BottomPct := Dlg.tbBottom.Position;
      Color := Dlg.FColor;
      gLastMargin := MarginPct;
      gLastBottom := BottomPct;
      gLastColor := Color;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TCanvasSizeDlg }

procedure TCanvasSizeDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TCanvasSizeDlg.tbChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TCanvasSizeDlg.pnlColorClick(Sender: TObject);
var
  C: TColor;
begin
  C := FColor;
  if PickColor(C) then
  begin
    FColor := C;
    pnlColor.Color := C;
    ApplyPreview;
  end;
end;

// Podglad: ta sama procedura na pomniejszonej kopii (procenty - ta sama
// proporcja ramki); odczyt nowego rozmiaru z wymiarow pelnego obrazu.
procedure TCanvasSizeDlg.ApplyPreview;
var
  L, T, R, B: Integer;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  lblMarginVal.Caption := IntToStr(tbMargin.Position) + '%';
  lblBottomVal.Caption := IntToStr(tbBottom.Position) + '%';
  CanvasMargins(FSrcW, FSrcH, tbMargin.Position, tbBottom.Position,
    L, T, R, B);
  lblNewSize.Caption := uI18n.T('New size') + LabelColon +
    Format('%d × %d px', [FSrcW + L + R, FSrcH + T + B]);
  FWorkingPreview.Assign(FOriginalPreview);
  DoCanvasSize(FWorkingPreview, tbMargin.Position, tbBottom.Position, FColor);
  pboxPreview.Invalidate;
end;

// Uklad zwarty: etykieta nad suwakiem, odczyt w wierszu suwaka; Kolor
// z probka obok etykiety; Nowy rozmiar pod spodem; podglad z prawej.
procedure TCanvasSizeDlg.RefitButtons;
var
  M, Y, TH, BarW, ValW, ColW, BarH: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (tbMargin = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  lblMargin.Caption := uI18n.T('Margin') + LabelColon;
  lblBottom.Caption := uI18n.T('Extra at the bottom') + LabelColon;
  lblColor.Caption := uI18n.T('Colour') + LabelColon;
  ValW := Canvas.TextWidth('100%') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 14;
  ColW := Max(BarW + CtrlGap + ValW,
    Max(Canvas.TextWidth(lblBottom.Caption),
    Canvas.TextWidth(uI18n.T('New size') + LabelColon + '00000 × 00000 px')));
  BarW := ColW - CtrlGap - ValW;
  BarH := TH + CtrlGap * 2;

  Y := M;
  lblMargin.SetBounds(M, Y, Canvas.TextWidth(lblMargin.Caption), TH);
  Y := Y + TH + CtrlGap;
  tbMargin.SetBounds(M, Y, BarW, BarH);
  lblMarginVal.AutoSize := False;
  lblMarginVal.Alignment := taRightJustify;
  lblMarginVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + RowGap;
  lblBottom.SetBounds(M, Y, Canvas.TextWidth(lblBottom.Caption), TH);
  Y := Y + TH + CtrlGap;
  tbBottom.SetBounds(M, Y, BarW, BarH);
  lblBottomVal.AutoSize := False;
  lblBottomVal.Alignment := taRightJustify;
  lblBottomVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + SectionGap;
  pnlColor.SetBounds(M + Canvas.TextWidth(lblColor.Caption) + CtrlGap * 2, Y,
    TH * 3, TH + CtrlGap * 2);
  lblColor.SetBounds(M, Y + (pnlColor.Height - TH) div 2,
    Canvas.TextWidth(lblColor.Caption), TH);
  Y := Y + pnlColor.Height + SectionGap;
  lblNewSize.SetBounds(M, Y, ColW, TH);
  Y := Y + TH + SectionGap;

  pboxPreview.Left := M + ColW + M * 2;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TCanvasSizeDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TW, TH: Integer;
  Sc: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := clBtnFace;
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
      (TW - NewW) div 2 + NewW, (TH - NewH) div 2 + NewH), FWorkingPreview);
  end;
end;

end.
