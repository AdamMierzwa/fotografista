unit frmColorKeyDlg;

// Zostaw jeden kolor (2026-12-20): klikniety w podgladzie kolor zostaje,
// reszta zdjecia przechodzi w szarosc albo sepie (color key / color splash).
// Kolor porownywany po odcieniu (cien na czapce zostaje kolorowy), szarosci
// nie lapia sie wcale. „Tylko obszar polaczony z kliknietym miejscem” -
// wypelnianie od punktu klikniecia po pikselach w tolerancji, zeby podobny
// kolor w innym miejscu zdjecia (samochod w tle) przeszedl w szarosc.
// Bez zaznaczania; maska ochronna i zaznaczenie dzialaja jak w kazdym efekcie.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar,
  frmSelectiveColourDlg;

type
  TColorKeyParams = record
    KeyR, KeyG, KeyB: Byte;
    Tol: Integer;          // 1..100: polowa szerokosci zakresu odcieni
    Soft: Integer;         // 0..100: szerokosc przejscia za zakresem
    Connected: Boolean;    // tylko obszar polaczony z punktem klikniecia
    PX, PY: Integer;       // punkt klikniecia, 0..10000 szerokosci/wysokosci
    Rest: Integer;         // 0 - szarosc, 1 - sepia
    RestSat: Integer;      // 0..100: nasycenie reszty (0 = pelna szarosc)
  end;

  TColorKeyDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblColour: TLabel;
    shpColour: TShape;
    lblTol: TLabel;
    tbTol: TTrackBar;
    lblTolVal: TLabel;
    lblSoft: TLabel;
    tbSoft: TTrackBar;
    lblSoftVal: TLabel;
    chkConnected: TCheckBox;
    lblRest: TLabel;
    cbRest: TComboBox;
    lblSat: TLabel;
    tbSat: TTrackBar;
    lblSatVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FHasColour: Boolean;
    FKeyR, FKeyG, FKeyB: Byte;
    FPX, FPY: Integer;
    function Params: TColorKeyParams;
    procedure ApplyPreview;
    procedure UpdateReadouts;
    function PreviewDestRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowColorKeyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoColorKey(Bitmap: TBitmap; const P: TColorKeyParams);
// Parametry makra: RRGGBB|tolerancja|miekkosc|polaczony|x|y|reszta|nasycenie
function ColorKeyParamsStr(const P: TColorKeyParams): string;
function ColorKeyFromParams(const Params: string): TColorKeyParams;
function ColorKeyMacroDetails(const Params: string): TArray<string>;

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
  cRestNames: array[0..1] of string = ('Greyscale', 'Sepia');
  // ponizej tej czystosci barwy (max - min, 0..1) kolor klikniety traktowany
  // jak szarosc: porownanie po odleglosci RGB zamiast po odcieniu
  cGrayKeyChroma = 0.08;
  // czystosc barwy piksela: ponizej C0 szarosc (nie lapie sie), od C1 pelna
  cChroma0 = 0.04;
  cChroma1 = 0.12;
  // waga roznicy nasycenia HSL (0..1) w stopniach odcienia: roznica 0,5
  // znaczy tyle co 60 stopni odcienia (skora przy czerwonej tkaninie)
  cSatWeight = 120;
  // sepia jak Efekty -> Sepia przy intensywnosci 50 (frmSepiaDlg.DoSepia)
  cSepiaT = 0.5;

var
  // ustawienia pamietane do zamkniecia programu
  gCKTol: Integer = 25;
  gCKSoft: Integer = 30;
  gCKConnected: Boolean = False;
  gCKRest: Integer = 0;
  gCKSat: Integer = 0;

function KeySmooth(T: Double): Double; inline;
begin
  if T <= 0 then Exit(0);
  if T >= 1 then Exit(1);
  Result := T * T * (3 - 2 * T);
end;

// Udzial koloru w wyniku 0..255 dla kazdego piksela.
procedure ComputeKeep(Bitmap: TBitmap; const P: TColorKeyParams; var Keep: TBytes);
var
  W, H, X, Y, I: Integer;
  Row: PRGBTripleArray;
  KH, KS, KL, KC, PH, PS, PL, PC, D, TolDeg, SoftDeg, K, CW: Double;
  GrayKey: Boolean;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  RgbToHsl(P.KeyR, P.KeyG, P.KeyB, KH, KS, KL, KC);
  GrayKey := KC < cGrayKeyChroma;
  TolDeg := EnsureRange(P.Tol, 1, 100) * 0.9;
  SoftDeg := EnsureRange(P.Soft, 0, 100) * 0.6;
  I := 0;
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      if GrayKey then
      begin
        // odleglosc RGB w skali 0..180 jak roznica odcieni
        D := Sqrt(Sqr(Row[X].R - P.KeyR) + Sqr(Row[X].G - P.KeyG) +
          Sqr(Row[X].B - P.KeyB)) / 441.68 * 180;
        CW := 1;
      end
      else
      begin
        RgbToHsl(Row[X].R, Row[X].G, Row[X].B, PH, PS, PL, PC);
        D := Abs(PH - KH);
        if D > 180 then D := 360 - D;
        // nasycenie HSL (nie czystosc C): skora ma odcien czerwieni, ale jest
        // duzo bledsza, a cien na czerwonej tkaninie zostaje nasycony
        D := Sqrt(Sqr(D) + Sqr((PS - KS) * cSatWeight));
        CW := KeySmooth((PC - cChroma0) / (cChroma1 - cChroma0));
      end;
      if D <= TolDeg then K := 1
      else if (SoftDeg > 0) and (D < TolDeg + SoftDeg) then
        K := 1 - KeySmooth((D - TolDeg) / SoftDeg)
      else K := 0;
      Keep[I] := Round(255 * K * CW);
      Inc(I);
    end;
  end;
end;

// Obszar polaczony z punktem klikniecia (wypelnianie liniami, sasiedztwo 4):
// poza nim udzial koloru 0. Punkt startu - najmocniejszy piksel w malym
// promieniu wokol klikniecia (punkt z podgladu na pelnym obrazie trafia
// czasem w szum albo krawedz).
procedure KeepConnected(W, H: Integer; const P: TColorKeyParams; var Keep: TBytes);
var
  Region: TBytes;
  Stack: TArray<Integer>;
  SP, SX, SY, R, X, Y, BestI, Best, XL, XR, I, NY, Base: Integer;
  InRun: Boolean;

  procedure Push(AX, AY: Integer);
  begin
    if SP >= Length(Stack) then
      SetLength(Stack, Max(1024, Length(Stack) * 2));
    Stack[SP] := AY * W + AX;
    Inc(SP);
  end;

begin
  SX := EnsureRange(Trunc(P.PX / 10000 * W), 0, W - 1);
  SY := EnsureRange(Trunc(P.PY / 10000 * H), 0, H - 1);
  R := Max(2, Min(W, H) div 100);
  BestI := -1;
  Best := 0;
  for Y := Max(0, SY - R) to Min(H - 1, SY + R) do
    for X := Max(0, SX - R) to Min(W - 1, SX + R) do
      if Keep[Y * W + X] > Best then
      begin
        Best := Keep[Y * W + X];
        BestI := Y * W + X;
      end;
  SetLength(Region, W * H);   // zera
  if BestI >= 0 then
  begin
    SP := 0;
    Push(BestI mod W, BestI div W);
    while SP > 0 do
    begin
      Dec(SP);
      I := Stack[SP];
      Y := I div W;
      X := I mod W;
      if Region[I] <> 0 then Continue;
      Base := Y * W;
      XL := X;
      while (XL > 0) and (Keep[Base + XL - 1] > 0) and (Region[Base + XL - 1] = 0) do
        Dec(XL);
      XR := X;
      while (XR < W - 1) and (Keep[Base + XR + 1] > 0) and (Region[Base + XR + 1] = 0) do
        Inc(XR);
      for X := XL to XR do
        Region[Base + X] := 1;
      for NY := Y - 1 to Y + 1 do
      begin
        if (NY = Y) or (NY < 0) or (NY >= H) then Continue;
        Base := NY * W;
        InRun := False;
        for X := XL to XR do
          if (Keep[Base + X] > 0) and (Region[Base + X] = 0) then
          begin
            if not InRun then
            begin
              Push(X, NY);
              InRun := True;
            end;
          end
          else
            InRun := False;
      end;
    end;
  end;
  for I := 0 to W * H - 1 do
    if Region[I] = 0 then
      Keep[I] := 0;
end;

procedure DoColorKey(Bitmap: TBitmap; const P: TColorKeyParams);
var
  W, H, X, Y, I, G: Integer;
  Row: PRGBTripleArray;
  Keep: TBytes;
  SepR, SepB: array[0..255] of Byte;
  GammaR, GammaB, S, K: Double;
  RR, RG, RB: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  SetLength(Keep, W * H);   // zera: przy Tol = 0 nic nie zostaje
  if P.Tol > 0 then
  begin
    ComputeKeep(Bitmap, P, Keep);
    if P.Connected then
      KeepConnected(W, H, P, Keep);
  end;
  GammaR := 1.0 / (1.0 + cSepiaT * 0.7);
  GammaB := 1.0 / (1.0 - cSepiaT * 0.55);
  for G := 0 to 255 do
  begin
    SepR[G] := EnsureRange(Round(255 * Power(G / 255.0, GammaR)), 0, 255);
    SepB[G] := EnsureRange(Round(255 * Power(G / 255.0, GammaB)), 0, 255);
  end;
  S := EnsureRange(P.RestSat, 0, 100) / 100;
  I := 0;
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      K := Keep[I] / 255;
      Inc(I);
      if K >= 1 then Continue;
      G := EnsureRange(Round(Row[X].R * 0.299 + Row[X].G * 0.587 +
        Row[X].B * 0.114), 0, 255);
      if P.Rest = 1 then
      begin
        RR := SepR[G]; RG := G; RB := SepB[G];
      end
      else
      begin
        RR := G; RG := G; RB := G;
      end;
      // nasycenie reszty: czesc oryginalnych barw wraca do szarosci/sepii
      RR := RR + (Row[X].R - RR) * S;
      RG := RG + (Row[X].G - RG) * S;
      RB := RB + (Row[X].B - RB) * S;
      Row[X].R := EnsureRange(Round(RR + (Row[X].R - RR) * K), 0, 255);
      Row[X].G := EnsureRange(Round(RG + (Row[X].G - RG) * K), 0, 255);
      Row[X].B := EnsureRange(Round(RB + (Row[X].B - RB) * K), 0, 255);
    end;
  end;
end;

function ColorKeyParamsStr(const P: TColorKeyParams): string;
begin
  Result := Format('%.2x%.2x%.2x|%d|%d|%d|%d|%d|%d|%d',
    [P.KeyR, P.KeyG, P.KeyB, P.Tol, P.Soft, Ord(P.Connected), P.PX, P.PY,
     P.Rest, P.RestSat]);
end;

function ColorKeyFromParams(const Params: string): TColorKeyParams;
var
  A: TArray<string>;
  C: Integer;
begin
  A := Params.Split(['|']);
  if Length(A) < 8 then SetLength(A, 8);
  C := StrToIntDef('$' + A[0], $FF0000);
  Result.KeyR := (C shr 16) and $FF;
  Result.KeyG := (C shr 8) and $FF;
  Result.KeyB := C and $FF;
  Result.Tol := EnsureRange(StrToIntDef(A[1], 25), 1, 100);
  Result.Soft := EnsureRange(StrToIntDef(A[2], 30), 0, 100);
  Result.Connected := A[3] = '1';
  Result.PX := EnsureRange(StrToIntDef(A[4], 5000), 0, 10000);
  Result.PY := EnsureRange(StrToIntDef(A[5], 5000), 0, 10000);
  Result.Rest := EnsureRange(StrToIntDef(A[6], 0), 0, 1);
  Result.RestSat := EnsureRange(StrToIntDef(A[7], 0), 0, 100);
end;

function ColorKeyMacroDetails(const Params: string): TArray<string>;
var
  P: TColorKeyParams;
begin
  P := ColorKeyFromParams(Params);
  Result := [T('Colour') + LabelColon + Format('#%.2x%.2x%.2x', [P.KeyR, P.KeyG, P.KeyB]),
    T('Tolerance') + LabelColon + IntToStr(P.Tol),
    T('Transition softness (0-100):') + ' ' + IntToStr(P.Soft)];
  if P.Connected then
    Result := Result + [T('Only the area connected to the clicked spot')];
  Result := Result + [T('Rest of the photo') + LabelColon + T(cRestNames[P.Rest]),
    T('Rest saturation') + LabelColon + IntToStr(P.RestSat)];
end;

function ShowColorKeyDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TColorKeyDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
  P: TColorKeyParams;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TColorKeyDlg.Create(Application);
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
      P := Dlg.Params;
      gCKTol := P.Tol;
      gCKSoft := P.Soft;
      gCKConnected := P.Connected;
      gCKRest := P.Rest;
      gCKSat := P.RestSat;
      SW := TStopwatch.StartNew;
      DoColorKey(Bitmap, P);
      gMacroPending.Code := 'COLORKEY';
      gMacroPending.Params := ColorKeyParamsStr(P);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TColorKeyDlg }

procedure TColorKeyDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  tbTol.Min := 1;
  tbTol.Max := 100;
  tbTol.Position := gCKTol;
  tbSoft.Min := 0;
  tbSoft.Max := 100;
  tbSoft.Position := gCKSoft;
  tbSat.Min := 0;
  tbSat.Max := 100;
  tbSat.Position := gCKSat;
  chkConnected.Checked := gCKConnected;
  for I := 0 to High(cRestNames) do
    cbRest.Items.Add(T(cRestNames[I]));
  cbRest.ItemIndex := gCKRest;
  shpColour.Brush.Style := bsBDiagonal;
  shpColour.Brush.Color := clGray;
  shpColour.Pen.Color := clGray;
  pboxPreview.Cursor := crHandPoint;
  btnOK.Enabled := False;
  UpdateReadouts;
end;

procedure TColorKeyDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

function TColorKeyDlg.Params: TColorKeyParams;
begin
  Result.KeyR := FKeyR;
  Result.KeyG := FKeyG;
  Result.KeyB := FKeyB;
  Result.Tol := tbTol.Position;
  Result.Soft := tbSoft.Position;
  Result.Connected := chkConnected.Checked;
  Result.PX := FPX;
  Result.PY := FPY;
  Result.Rest := Max(0, cbRest.ItemIndex);
  Result.RestSat := tbSat.Position;
end;

procedure TColorKeyDlg.UpdateReadouts;
begin
  lblTolVal.Caption := IntToStr(tbTol.Position);
  lblSoftVal.Caption := IntToStr(tbSoft.Position);
  lblSatVal.Caption := IntToStr(tbSat.Position);
end;

procedure TColorKeyDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TColorKeyDlg.ApplyPreview;
var
  P: TColorKeyParams;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  // przed kliknieciem podglad w oryginalnych kolorach - jest z czego wybrac
  if FHasColour then
  begin
    P := Params;
    DoColorKey(FWorkingPreview, P);
  end;
  pboxPreview.Invalidate;
end;

function TColorKeyDlg.PreviewDestRect: TRect;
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

// Klikniecie: kolor oryginalu pod kursorem (srednia 3 x 3) i miejsce
// klikniecia dla obszaru polaczonego.
procedure TColorKeyDlg.pboxPreviewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
  Px, Py, DX, DY, N, SR, SG, SB: Integer;
  Row: PRGBTripleArray;
begin
  if (Button <> mbLeft) or (FOriginalPreview = nil) then Exit;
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
      Inc(SR, Row[DX].R);
      Inc(SG, Row[DX].G);
      Inc(SB, Row[DX].B);
      Inc(N);
    end;
  end;
  FKeyR := SR div N;
  FKeyG := SG div N;
  FKeyB := SB div N;
  FPX := EnsureRange(Round((Px + 0.5) / FOriginalPreview.Width * 10000), 0, 10000);
  FPY := EnsureRange(Round((Py + 0.5) / FOriginalPreview.Height * 10000), 0, 10000);
  FHasColour := True;
  shpColour.Brush.Style := bsSolid;
  shpColour.Brush.Color := RGB(FKeyR, FKeyG, FKeyB);
  btnOK.Enabled := True;
  ApplyPreview;
end;

// Uklad zwarty jak Szarosc z filtrami: etykieta obok kontrolki, odczyt
// w wierszu suwaka, podglad z prawej, podpowiedz pod podgladem.
procedure TColorKeyDlg.RefitButtons;
var
  M, Y, TH, LblW, ValW, BarW, ColW, BarH, CbW, ChkW, I, X0: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (tbTol = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  // klucze bez dwukropka - dokladany tutaj, po tlumaczeniu okna
  lblColour.Caption := T('Colour') + LabelColon;
  lblTol.Caption := T('Tolerance') + LabelColon;
  lblSoft.Caption := T('Transition softness (0-100):');
  lblRest.Caption := T('Rest of the photo') + LabelColon;
  lblSat.Caption := T('Rest saturation') + LabelColon;
  LblW := Max(Max(Canvas.TextWidth(lblColour.Caption), Canvas.TextWidth(lblTol.Caption)),
    Max(Canvas.TextWidth(lblSoft.Caption), Max(Canvas.TextWidth(lblRest.Caption),
    Canvas.TextWidth(lblSat.Caption))));
  ValW := Canvas.TextWidth('100') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 12;
  CbW := 0;
  for I := 0 to cbRest.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbRest.Items[I]));
  CbW := CbW + GetSystemMetrics(SM_CXVSCROLL) + CtrlGap * 4;
  ColW := LblW + CtrlGap * 2 + BarW + CtrlGap + ValW;
  ChkW := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 2 +
    Canvas.TextWidth(chkConnected.Caption);
  ColW := Max(ColW, ChkW);
  ColW := Max(ColW, LblW + CtrlGap * 2 + CbW);
  BarW := ColW - LblW - CtrlGap * 2 - CtrlGap - ValW;
  X0 := M + LblW + CtrlGap * 2;
  BarH := TH + CtrlGap * 2;

  Y := M;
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
  Y := Y + BarH + RowGap;

  chkConnected.SetBounds(M, Y, ChkW, Max(chkConnected.Height, TH + 4));
  Y := StackBelow(chkConnected, SectionGap);

  cbRest.SetBounds(X0, Y, CbW, cbRest.Height);
  lblRest.Left := M;
  lblRest.Top := Y + (cbRest.Height - TH) div 2;
  Y := StackBelow(cbRest, RowGap * 2);

  lblSat.Left := M;
  lblSat.Top := Y + (BarH - TH) div 2;
  tbSat.SetBounds(X0, Y, BarW, BarH);
  lblSatVal.AutoSize := False;
  lblSatVal.Alignment := taRightJustify;
  lblSatVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + SectionGap;

  pboxPreview.Left := M + ColW + M * 4;
  pboxPreview.Top := M;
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
end;

procedure TColorKeyDlg.pboxPreviewPaint(Sender: TObject);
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
