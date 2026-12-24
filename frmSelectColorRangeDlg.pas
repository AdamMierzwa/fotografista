unit frmSelectColorRangeDlg;

// Zaznacz kolor lub tony (2026-12-22, projekt Neona; odpowiednik Select by
// Color Range z PhotoImpacta 12, s. 126-127): miekka maska 0..255 calego
// zdjecia wedlug probek koloru albo jasnosci (swiatla, poltony, cienie).
// Klik w podglad - nowa probka, Shift dodaje, Alt odejmuje. Kolor porownywany
// jak w Zostaw jeden kolor (frmColorKeyDlg.ComputeKeep). Okno zwraca maske
// pf8bit, zaznaczenie ustawia fMain (TSelection.SetRegionFromMask).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TColorRangeSample = record
    R, G, B: Byte;
    H, S, C: Double;
    GrayKey: Boolean;      // probka szara: porownanie po RGB, nie po odcieniu
  end;

  TSelectColorRangeDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblMode: TLabel;
    cbMode: TComboBox;
    lblColour: TLabel;
    shpColour: TShape;
    lblTol: TLabel;
    tbTol: TTrackBar;
    lblTolVal: TLabel;
    lblSoft: TLabel;
    tbSoft: TTrackBar;
    lblSoftVal: TLabel;
    lblPreview: TLabel;
    cbPreview: TComboBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ControlChange(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FAddSamples: TArray<TColorRangeSample>;
    FSubSamples: TArray<TColorRangeSample>;
    procedure UpdateModeUI;
    procedure UpdateReadouts;
    procedure ApplyPreview;
    function PreviewDestRect: TRect;
    function BuildMaskForBitmap(Src: TBitmap): TBitmap;
  public
    procedure RefitButtons; override;
  end;

// nil = Anuluj; maske zwalnia wywolujacy
function ShowSelectColorRangeDlg(Bitmap: TBitmap;
  out ElapsedSec: Double): TBitmap;

implementation

uses
  uI18n, frmSelectiveColourDlg;

{$R *.dfm}

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

const
  cMaxSamples = 16;
  // progi jak w frmColorKeyDlg (Zostaw jeden kolor)
  cGrayKeyChroma = 0.08;
  cChroma0 = 0.04;
  cChroma1 = 0.12;
  cSatWeight = 120.0;

var
  // ustawienia pamietane do zamkniecia programu
  gSCRMode: Integer = 0;       // 0 kolor, 1 swiatla, 2 poltony, 3 cienie
  gSCRTol: Integer = 30;
  gSCRSoft: Integer = 25;
  gSCRPreview: Integer = 1;    // 0 maska, 1 przyciemnione zdjecie

function Smooth01(V: Double): Double; inline;
begin
  if V <= 0.0 then Exit(0.0);
  if V >= 1.0 then Exit(1.0);
  Result := V * V * (3.0 - 2.0 * V);
end;

function MakeSample(R, G, B: Byte): TColorRangeSample;
var
  L: Double;
begin
  Result.R := R;
  Result.G := G;
  Result.B := B;
  RgbToHsl(R, G, B, Result.H, Result.S, L, Result.C);
  Result.GrayKey := Result.C < cGrayKeyChroma;
end;

// Przynaleznosc piksela do probki 0..1 (PH, PS, PC - HSL piksela).
function SampleWeight(const Smp: TColorRangeSample; R, G, B: Byte;
  PH, PS, PC, TolDeg, SoftDeg: Double): Double;
var
  D, CW: Double;
begin
  if Smp.GrayKey then
  begin
    D := Sqrt(Sqr(Integer(R) - Smp.R) + Sqr(Integer(G) - Smp.G) +
      Sqr(Integer(B) - Smp.B)) / 441.68 * 180.0;
    CW := 1.0;
  end
  else
  begin
    D := Abs(PH - Smp.H);
    if D > 180.0 then D := 360.0 - D;
    D := Sqrt(Sqr(D) + Sqr((PS - Smp.S) * cSatWeight));
    CW := Smooth01((PC - cChroma0) / (cChroma1 - cChroma0));
  end;
  if D <= TolDeg then
    Result := CW
  else if (SoftDeg > 0.0) and (D < TolDeg + SoftDeg) then
    Result := (1.0 - Smooth01((D - TolDeg) / SoftDeg)) * CW
  else
    Result := 0.0;
end;

// Krycie dla jasnosci 0..255: 1 swiatla, 2 poltony, 3 cienie.
procedure BuildToneLut(Mode, Tol, Soft: Integer; out Lut: array of Byte);
var
  I: Integer;
  Thr, S, D, W: Double;
begin
  S := Max(1.0, Soft * 0.8);
  for I := 0 to 255 do
  begin
    case Mode of
      1:
        begin
          Thr := 255.0 - Tol * 1.8;
          if I >= Thr then W := 1.0
          else W := Smooth01((I - (Thr - S)) / S);
        end;
      2:
        begin
          Thr := Tol * 0.9;
          D := Abs(I - 127.5);
          if D <= Thr then W := 1.0
          else W := 1.0 - Smooth01((D - Thr) / S);
        end;
    else
      begin
        Thr := Tol * 1.8;
        if I <= Thr then W := 1.0
        else W := 1.0 - Smooth01((I - Thr) / S);
      end;
    end;
    Lut[I] := Round(255.0 * W);
  end;
end;

function ShowSelectColorRangeDlg(Bitmap: TBitmap;
  out ElapsedSec: Double): TBitmap;
var
  Dlg: TSelectColorRangeDlg;
  Scale: Double;
  PW, PH: Integer;
  SW: TStopwatch;
begin
  Result := nil;
  ElapsedSec := 0;
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Dlg := TSelectColorRangeDlg.Create(Application);
  try
    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    PW := Max(1, Round(Bitmap.Width * Scale));
    PH := Max(1, Round(Bitmap.Height * Scale));

    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(PW, PH);
    SetStretchBltMode(Dlg.FOriginalPreview.Canvas.Handle, HALFTONE);
    Dlg.FOriginalPreview.Canvas.StretchDraw(Rect(0, 0, PW, PH), Bitmap);

    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.FWorkingPreview.SetSize(PW, PH);

    FitPreviewToDialog(Dlg, Dlg.pboxPreview, PW, PH);
    Dlg.UpdateModeUI;
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      gSCRMode := Dlg.cbMode.ItemIndex;
      gSCRTol := Dlg.tbTol.Position;
      gSCRSoft := Dlg.tbSoft.Position;
      gSCRPreview := Dlg.cbPreview.ItemIndex;
      SW := TStopwatch.StartNew;
      Result := Dlg.BuildMaskForBitmap(Bitmap);
      ElapsedSec := SW.Elapsed.TotalSeconds;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TSelectColorRangeDlg }

procedure TSelectColorRangeDlg.FormCreate(Sender: TObject);
begin
  cbMode.Items.Clear;
  cbMode.Items.Add(T('Colour'));
  cbMode.Items.Add(T('Highlights'));
  cbMode.Items.Add(T('Midtones'));
  cbMode.Items.Add(T('Shadows'));
  cbMode.ItemIndex := EnsureRange(gSCRMode, 0, 3);

  cbPreview.Items.Clear;
  cbPreview.Items.Add(T('Mask'));
  cbPreview.Items.Add(T('Dimmed photo'));
  cbPreview.ItemIndex := EnsureRange(gSCRPreview, 0, 1);

  tbTol.Min := 1;
  tbTol.Max := 100;
  tbTol.Position := EnsureRange(gSCRTol, 1, 100);
  tbSoft.Min := 0;
  tbSoft.Max := 100;
  tbSoft.Position := EnsureRange(gSCRSoft, 0, 100);

  shpColour.Brush.Style := bsBDiagonal;
  shpColour.Brush.Color := clGray;
  shpColour.Pen.Color := clGray;
  UpdateReadouts;
  UpdateModeUI;
end;

procedure TSelectColorRangeDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TSelectColorRangeDlg.UpdateModeUI;
var
  IsColour: Boolean;
begin
  IsColour := cbMode.ItemIndex = 0;
  lblColour.Visible := IsColour;
  shpColour.Visible := IsColour;
  lblHint.Visible := IsColour;
  if IsColour then
    pboxPreview.Cursor := crHandPoint
  else
    pboxPreview.Cursor := crDefault;
  btnOK.Enabled := (not IsColour) or (Length(FAddSamples) > 0);
end;

procedure TSelectColorRangeDlg.UpdateReadouts;
begin
  lblTolVal.Caption := IntToStr(tbTol.Position);
  lblSoftVal.Caption := IntToStr(tbSoft.Position);
end;

procedure TSelectColorRangeDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  UpdateModeUI;
  ApplyPreview;
end;

function TSelectColorRangeDlg.PreviewDestRect: TRect;
var
  Scale: Double;
  DW, DH: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if FOriginalPreview = nil then Exit;
  Scale := Min(pboxPreview.Width / FOriginalPreview.Width,
    pboxPreview.Height / FOriginalPreview.Height);
  DW := Max(1, Round(FOriginalPreview.Width * Scale));
  DH := Max(1, Round(FOriginalPreview.Height * Scale));
  Result.Left := (pboxPreview.Width - DW) div 2;
  Result.Top := (pboxPreview.Height - DH) div 2;
  Result.Right := Result.Left + DW;
  Result.Bottom := Result.Top + DH;
end;

function TSelectColorRangeDlg.BuildMaskForBitmap(Src: TBitmap): TBitmap;
var
  W, H, X, Y, I, Mode, Luma: Integer;
  SrcRow: PRGBTripleArray;
  DstRow: PByte;
  Lut: array[0..255] of Byte;
  TolDeg, SoftDeg, PH, PS, PL, PC, WAdd, WSub: Double;
  NeedHsl: Boolean;
begin
  if Src.PixelFormat <> pf24bit then
    Src.PixelFormat := pf24bit;
  W := Src.Width;
  H := Src.Height;
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf8bit;
    Result.SetSize(W, H);
    Mode := cbMode.ItemIndex;

    if Mode > 0 then
    begin
      BuildToneLut(Mode, tbTol.Position, tbSoft.Position, Lut);
      for Y := 0 to H - 1 do
      begin
        SrcRow := Src.ScanLine[Y];
        DstRow := Result.ScanLine[Y];
        for X := 0 to W - 1 do
        begin
          Luma := Round(0.2126 * SrcRow[X].rgbtRed +
            0.7152 * SrcRow[X].rgbtGreen + 0.0722 * SrcRow[X].rgbtBlue);
          DstRow[X] := Lut[EnsureRange(Luma, 0, 255)];
        end;
      end;
      Exit;
    end;

    // HSL piksela tylko wtedy, gdy ktoras probka jest barwna
    NeedHsl := False;
    for I := 0 to High(FAddSamples) do
      if not FAddSamples[I].GrayKey then NeedHsl := True;
    for I := 0 to High(FSubSamples) do
      if not FSubSamples[I].GrayKey then NeedHsl := True;

    TolDeg := tbTol.Position * 0.9;
    SoftDeg := tbSoft.Position * 0.6;
    PH := 0.0;
    PS := 0.0;
    PC := 0.0;
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      DstRow := Result.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        if NeedHsl then
          RgbToHsl(SrcRow[X].rgbtRed, SrcRow[X].rgbtGreen, SrcRow[X].rgbtBlue,
            PH, PS, PL, PC);
        WAdd := 0.0;
        for I := 0 to High(FAddSamples) do
          WAdd := Max(WAdd, SampleWeight(FAddSamples[I], SrcRow[X].rgbtRed,
            SrcRow[X].rgbtGreen, SrcRow[X].rgbtBlue, PH, PS, PC,
            TolDeg, SoftDeg));
        if WAdd <= 0.0 then
        begin
          DstRow[X] := 0;
          Continue;
        end;
        WSub := 0.0;
        for I := 0 to High(FSubSamples) do
          WSub := Max(WSub, SampleWeight(FSubSamples[I], SrcRow[X].rgbtRed,
            SrcRow[X].rgbtGreen, SrcRow[X].rgbtBlue, PH, PS, PC,
            TolDeg, SoftDeg));
        DstRow[X] := Round(255.0 * WAdd * (1.0 - WSub));
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

procedure TSelectColorRangeDlg.ApplyPreview;
var
  Mask: TBitmap;
  X, Y, Dim: Integer;
  SrcRow, DstRow: PRGBTripleArray;
  MaskRow: PByte;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  // przed kliknieciem podglad w oryginalnych kolorach - jest z czego wybrac
  if (cbMode.ItemIndex = 0) and (Length(FAddSamples) = 0) then
  begin
    FWorkingPreview.Assign(FOriginalPreview);
    pboxPreview.Invalidate;
    Exit;
  end;
  Mask := BuildMaskForBitmap(FOriginalPreview);
  try
    for Y := 0 to FWorkingPreview.Height - 1 do
    begin
      SrcRow := FOriginalPreview.ScanLine[Y];
      DstRow := FWorkingPreview.ScanLine[Y];
      MaskRow := Mask.ScanLine[Y];
      for X := 0 to FWorkingPreview.Width - 1 do
        if cbPreview.ItemIndex = 0 then
        begin
          DstRow[X].rgbtRed := MaskRow[X];
          DstRow[X].rgbtGreen := MaskRow[X];
          DstRow[X].rgbtBlue := MaskRow[X];
        end
        else
        begin
          // poza zaznaczeniem 25% jasnosci, w srodku 100%
          Dim := 64 + (MaskRow[X] * 191) div 255;
          DstRow[X].rgbtRed := (SrcRow[X].rgbtRed * Dim) div 255;
          DstRow[X].rgbtGreen := (SrcRow[X].rgbtGreen * Dim) div 255;
          DstRow[X].rgbtBlue := (SrcRow[X].rgbtBlue * Dim) div 255;
        end;
    end;
  finally
    Mask.Free;
  end;
  pboxPreview.Invalidate;
end;

procedure TSelectColorRangeDlg.pboxPreviewPaint(Sender: TObject);
var
  DestRect: TRect;
begin
  if FWorkingPreview = nil then Exit;
  pboxPreview.Canvas.Brush.Color := ThemeFace;
  pboxPreview.Canvas.FillRect(pboxPreview.ClientRect);
  DestRect := PreviewDestRect;
  if DestRect.Width > 0 then
    pboxPreview.Canvas.StretchDraw(DestRect, FWorkingPreview);
end;

// Kolor oryginalu pod kursorem (srednia 3 x 3). Klik - jedna nowa probka,
// Shift - kolejna, Alt - probka odejmowana.
procedure TSelectColorRangeDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
  Px, Py, DX, DY, N, SR, SG, SB: Integer;
  Row: PRGBTripleArray;
  Smp: TColorRangeSample;
begin
  if (Button <> mbLeft) or (FOriginalPreview = nil) then Exit;
  if cbMode.ItemIndex <> 0 then Exit;
  R := PreviewDestRect;
  if (R.Width = 0) or (X < R.Left) or (X >= R.Right) or (Y < R.Top) or
    (Y >= R.Bottom) then Exit;
  Px := EnsureRange((X - R.Left) * FOriginalPreview.Width div R.Width,
    0, FOriginalPreview.Width - 1);
  Py := EnsureRange((Y - R.Top) * FOriginalPreview.Height div R.Height,
    0, FOriginalPreview.Height - 1);
  N := 0; SR := 0; SG := 0; SB := 0;
  for DY := Max(0, Py - 1) to Min(FOriginalPreview.Height - 1, Py + 1) do
  begin
    Row := FOriginalPreview.ScanLine[DY];
    for DX := Max(0, Px - 1) to Min(FOriginalPreview.Width - 1, Px + 1) do
    begin
      Inc(SR, Row[DX].rgbtRed);
      Inc(SG, Row[DX].rgbtGreen);
      Inc(SB, Row[DX].rgbtBlue);
      Inc(N);
    end;
  end;
  Smp := MakeSample(SR div N, SG div N, SB div N);
  if ssAlt in Shift then
  begin
    // odejmowac jest od czego dopiero po pierwszej probce
    if (Length(FAddSamples) = 0) or (Length(FSubSamples) >= cMaxSamples) then Exit;
    FSubSamples := FSubSamples + [Smp];
  end
  else
  begin
    if ssShift in Shift then
    begin
      if Length(FAddSamples) >= cMaxSamples then Exit;
      FAddSamples := FAddSamples + [Smp];
    end
    else
    begin
      FAddSamples := [Smp];
      FSubSamples := nil;
    end;
    // pole koloru pokazuje ostatnia probke dodana, nie odejmowana
    shpColour.Brush.Style := bsSolid;
    shpColour.Brush.Color := RGB(Smp.R, Smp.G, Smp.B);
  end;
  UpdateModeUI;
  ApplyPreview;
end;

// Uklad jak w Zostaw jeden kolor: etykieta obok kontrolki, podglad z prawej,
// podpowiedz pod podgladem. Wiersz probki zostaje pusty w trybach tonalnych,
// zeby okno nie skakalo przy zmianie trybu.
procedure TSelectColorRangeDlg.RefitButtons;
var
  M, Y, TH, LblW, ValW, BarW, ColW, BarH, CbW, I, X0: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (tbTol = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  // klucze bez dwukropka - dokladany tutaj, po tlumaczeniu okna
  lblMode.Caption := T('Mode') + LabelColon;
  lblColour.Caption := T('Colour') + LabelColon;
  lblTol.Caption := T('Tolerance') + LabelColon;
  lblSoft.Caption := T('Transition softness (0-100):');
  lblPreview.Caption := T('Preview') + LabelColon;
  LblW := Max(Max(Canvas.TextWidth(lblMode.Caption), Canvas.TextWidth(lblColour.Caption)),
    Max(Canvas.TextWidth(lblTol.Caption), Max(Canvas.TextWidth(lblSoft.Caption),
    Canvas.TextWidth(lblPreview.Caption))));
  ValW := Canvas.TextWidth('100') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 12;
  CbW := 0;
  for I := 0 to cbMode.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbMode.Items[I]));
  for I := 0 to cbPreview.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbPreview.Items[I]));
  CbW := CbW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  ColW := Max(LblW + CtrlGap * 2 + BarW + CtrlGap + ValW,
    LblW + CtrlGap * 2 + CbW);
  BarW := ColW - LblW - CtrlGap * 2 - CtrlGap - ValW;
  X0 := M + LblW + CtrlGap * 2;
  BarH := TH + CtrlGap * 2;

  Y := M;
  cbMode.SetBounds(X0, Y, CbW, cbMode.Height);
  lblMode.Left := M;
  lblMode.Top := Y + (cbMode.Height - TH) div 2;
  Y := StackBelow(cbMode, RowGap * 2);

  shpColour.SetBounds(X0, Y, TH * 3, BarH);
  lblColour.Left := M;
  lblColour.Top := Y + (BarH - TH) div 2;
  Y := Y + BarH + SectionGap;

  lblTol.Left := M;
  lblTol.Top := Y + (BarH - TH) div 2;
  tbTol.SetBounds(X0, Y, BarW, BarH);
  lblTolVal.AutoSize := False;
  lblTolVal.Alignment := taRightJustify;
  lblTolVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + RowGap;

  lblSoft.Left := M;
  lblSoft.Top := Y + (BarH - TH) div 2;
  tbSoft.SetBounds(X0, Y, BarW, BarH);
  lblSoftVal.AutoSize := False;
  lblSoftVal.Alignment := taRightJustify;
  lblSoftVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + SectionGap;

  cbPreview.SetBounds(X0, Y, CbW, cbPreview.Height);
  lblPreview.Left := M;
  lblPreview.Top := Y + (cbPreview.Height - TH) div 2;
  Y := StackBelow(cbPreview, SectionGap);

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
  // podpowiedz widoczna na czas pomiaru: FitToContent pomija ukryte kontrolki,
  // a po przejsciu na Kolor nie moze wystawac poza okno
  lblHint.Visible := True;
  lblHint.WordWrap := False;
  lblHint.AutoSize := True;
  lblHint.Left := pboxPreview.Left + Max(0, (pboxPreview.Width - lblHint.Width) div 2);
  lblHint.Top := StackBelow(pboxPreview, CtrlGap * 2);
  btnOK.Top := Max(Y, StackBelow(lblHint, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
  lblHint.Visible := cbMode.ItemIndex = 0;
end;

end.
