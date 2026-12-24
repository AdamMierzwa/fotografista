unit frmSharpenDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TSharpenDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblRadius: TLabel;
    tbRadius: TTrackBar;
    lblRadiusVal: TLabel;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblStrengthVal: TLabel;
    lblThreshold: TLabel;
    tbThreshold: TTrackBar;
    lblThresholdVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure tbSliderChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure UpdateReadouts;
    procedure ApplyPreview;
    procedure ApplyFull;
  public
    procedure RefitButtons; override;
  end;

function ShowSharpenDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Maska wyostrzajaca: Level - promien (dawny suwak Intensywnosc, 1-100),
// Amount - sila w % (100 = jak dotad), Threshold - roznica 0-100 ponizej
// ktorej piksel zostaje bez zmian (0 = jak dotad). Domyslne Amount i
// Threshold daja wynik co do bajtu jak przed dodaniem tych suwakow.
procedure DoSharpen(Bitmap: TBitmap; Level: Integer; Amount: Integer = 100;
  Threshold: Integer = 0);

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

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;
function ClampInt(V, Lo, Hi: Integer): Integer; inline;
begin
  if V < Lo then Result := Lo
  else if V > Hi then Result := Hi
  else Result := V;
end;

const
  REFERENCE_WIDTH = 1000;

function ScaledRadius(SliderValue: Double; ImageWidth: Integer): Integer;
begin
  // skala wzgledem calego zdjecia - przy wycinku zaznaczenia (uEffectScale)
  Result := Max(1, Round(SliderValue * ImageWidth * gEffectRefScale / REFERENCE_WIDTH));
end;

// Box blur (separable, horizontal then vertical, sliding window with edge clamping)
// All array accesses are bounds-safe with {$R+}
procedure BoxBlur(const Src: TBitmap; Dst: TBitmap; Radius: Integer);
var
  W, H, Y, X, Yi, Yc, Xi, Xc: Integer;
  SumR, SumG, SumB, Count: Integer;
  SrcRow, DstRow: PRGBTripleArray;
  Tmp: TBitmap;
  TmpLines, DstLines: array of PRGBTripleArray;
begin
  if (Radius < 1) or (Src.Width < 1) or (Src.Height < 1) then
  begin
    Dst.Assign(Src);
    Exit;
  end;

  W := Src.Width;
  H := Src.Height;

  Dst.PixelFormat := pf24bit;
  Dst.SetSize(W, H);

  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(W, H);

    // Cache scanlines
    SetLength(TmpLines, H);
    SetLength(DstLines, H);
    for Y := 0 to H - 1 do
    begin
      TmpLines[Y] := Tmp.ScanLine[Y];
      DstLines[Y] := Dst.ScanLine[Y];
    end;

    // Horizontal pass: Src -> Tmp (sliding window, edge clamp)
    Count := 2 * Radius + 1;
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      DstRow := TmpLines[Y];

      // Initialize window for X=0
      SumR := 0; SumG := 0; SumB := 0;
      for Xi := -Radius to Radius do
      begin
        Xc := ClampInt(Xi, 0, W - 1);
        Inc(SumR, SrcRow[Xc].R);
        Inc(SumG, SrcRow[Xc].G);
        Inc(SumB, SrcRow[Xc].B);
      end;
      DstRow[0].R := SumR div Count;
      DstRow[0].G := SumG div Count;
      DstRow[0].B := SumB div Count;

      // Slide window for X=1..W-1
      for X := 1 to W - 1 do
      begin
        Xi := X - Radius - 1;
        Xc := ClampInt(Xi, 0, W - 1);
        Dec(SumR, SrcRow[Xc].R);
        Dec(SumG, SrcRow[Xc].G);
        Dec(SumB, SrcRow[Xc].B);

        Xi := X + Radius;
        Xc := ClampInt(Xi, 0, W - 1);
        Inc(SumR, SrcRow[Xc].R);
        Inc(SumG, SrcRow[Xc].G);
        Inc(SumB, SrcRow[Xc].B);

        DstRow[X].R := SumR div Count;
        DstRow[X].G := SumG div Count;
        DstRow[X].B := SumB div Count;
      end;
    end;

    // Vertical pass: Tmp -> Dst (sliding window, edge clamp)
    for X := 0 to W - 1 do
    begin
      // Initialize window for Y=0
      SumR := 0; SumG := 0; SumB := 0;
      for Yi := -Radius to Radius do
      begin
        Yc := ClampInt(Yi, 0, H - 1);
        Inc(SumR, TmpLines[Yc][X].R);
        Inc(SumG, TmpLines[Yc][X].G);
        Inc(SumB, TmpLines[Yc][X].B);
      end;
      DstLines[0][X].R := SumR div Count;
      DstLines[0][X].G := SumG div Count;
      DstLines[0][X].B := SumB div Count;

      // Slide window for Y=1..H-1
      for Y := 1 to H - 1 do
      begin
        Yi := Y - Radius - 1;
        Yc := ClampInt(Yi, 0, H - 1);
        Dec(SumR, TmpLines[Yc][X].R);
        Dec(SumG, TmpLines[Yc][X].G);
        Dec(SumB, TmpLines[Yc][X].B);

        Yi := Y + Radius;
        Yc := ClampInt(Yi, 0, H - 1);
        Inc(SumR, TmpLines[Yc][X].R);
        Inc(SumG, TmpLines[Yc][X].G);
        Inc(SumB, TmpLines[Yc][X].B);

        DstLines[Y][X].R := SumR div Count;
        DstLines[Y][X].G := SumG div Count;
        DstLines[Y][X].B := SumB div Count;
      end;
    end;
  finally
    Tmp.Free;
  end;
end;

// Unsharp mask: result = original + (original - blurred)
// Kanal po wyostrzeniu: O + D * Amount / 100, D = O - rozmyty; przy |D| <
// Threshold bez zmian. Amount = 100: D * 100 div 100 = D (wynik jak dawniej).
function SharpCh(O, B, Amount, Threshold: Integer): Byte; inline;
var
  D: Integer;
begin
  D := O - B;
  if Abs(D) < Threshold then
    Result := O
  else
    Result := ClampByte(O + D * Amount div 100);
end;

procedure DoSharpen(Bitmap: TBitmap; Level: Integer; Amount: Integer;
  Threshold: Integer);
var
  W, H, X, Y, Radius: Integer;
  Blurred: TBitmap;
  OrigLines, BlurLines: array of PRGBTripleArray;
begin
  if (Level < 1) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;

  // bez posredniego Round: na duzym zdjeciu kazdy krok suwaka zmienia promien
  Radius := ScaledRadius(Level / 100.0 * 30, Bitmap.Width);

  Blurred := TBitmap.Create;
  try
    BoxBlur(Bitmap, Blurred, Radius);

    W := Bitmap.Width;
    H := Bitmap.Height;

    SetLength(OrigLines, H);
    SetLength(BlurLines, H);
    for Y := 0 to H - 1 do
    begin
      OrigLines[Y] := Bitmap.ScanLine[Y];
      BlurLines[Y] := Blurred.ScanLine[Y];
    end;

    for Y := 0 to H - 1 do
      for X := 0 to W - 1 do
      begin
        OrigLines[Y][X].R := SharpCh(OrigLines[Y][X].R, BlurLines[Y][X].R, Amount, Threshold);
        OrigLines[Y][X].G := SharpCh(OrigLines[Y][X].G, BlurLines[Y][X].G, Amount, Threshold);
        OrigLines[Y][X].B := SharpCh(OrigLines[Y][X].B, BlurLines[Y][X].B, Amount, Threshold);
      end;
  finally
    Blurred.Free;
  end;
end;

function ShowSharpenDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TSharpenDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TSharpenDlg.Create(Application);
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
      Dlg.ApplyFull;
      gMacroPending.Code := 'SHARPEN';
      // promien|sila|prog
      gMacroPending.Params := IntToStr(Dlg.tbRadius.Position) + '|' +
        IntToStr(Dlg.tbStrength.Position) + '|' + IntToStr(Dlg.tbThreshold.Position);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TSharpenDlg }

procedure TSharpenDlg.FormCreate(Sender: TObject);
begin
  tbRadius.Min := 1;
  tbRadius.Max := 100;
  // 8 (2026-12-21, wg Neona; dawniej 20): ok. 4 px przy 1500 px szerokosci -
  // wyostrzenie szczegolu; wiekszy promien to juz lokalny kontrast
  // (Przejrzystosc). Makra maja zapisany wlasny promien - bez zmian.
  tbRadius.Position := 8;
  tbStrength.Min := 0;
  tbStrength.Max := 300;
  tbStrength.Position := 100;
  tbThreshold.Min := 0;
  tbThreshold.Max := 100;
  tbThreshold.Position := 0;
  UpdateReadouts;
end;

procedure TSharpenDlg.UpdateReadouts;
begin
  lblRadiusVal.Caption := IntToStr(tbRadius.Position);
  lblStrengthVal.Caption := IntToStr(tbStrength.Position) + '%';
  lblThresholdVal.Caption := IntToStr(tbThreshold.Position);
end;

// Uklad zwarty: suwaki z lewej, podglad z prawej. Etykiety z dwukropkiem
// tutaj (po tlumaczeniu okna) - klucza „Threshold:” nie ma, jest „Threshold”.
procedure TSharpenDlg.RefitButtons;
begin
  inherited;
  if pboxPreview = nil then Exit;
  lblRadius.Caption := T('Radius') + LabelColon;
  lblStrength.Caption := T('Strength') + LabelColon;
  lblThreshold.Caption := T('Threshold') + LabelColon;
  LayoutSlidersPreviewRight(Self, pboxPreview,
    [lblRadius, lblStrength, lblThreshold], [tbRadius, tbStrength, tbThreshold],
    [lblRadiusVal, lblStrengthVal, lblThresholdVal], btnOK, btnCancel);
end;

procedure TSharpenDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TSharpenDlg.tbSliderChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TSharpenDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoSharpen(FWorkingPreview, tbRadius.Position, tbStrength.Position,
    tbThreshold.Position);
  pboxPreview.Invalidate;
end;

procedure TSharpenDlg.ApplyFull;
begin
  DoSharpen(FSourceBmp, tbRadius.Position, tbStrength.Position,
    tbThreshold.Position);
end;

procedure TSharpenDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH: Integer;
  NewW, NewH: Integer;
  TargetW, TargetH: Integer;
  Scale: Double;
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);

    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
    begin
      SrcW := FWorkingPreview.Width;
      SrcH := FWorkingPreview.Height;
      if (SrcW = 0) or (SrcH = 0) then Exit;

      TargetW := pboxPreview.ClientWidth;
      TargetH := pboxPreview.ClientHeight;

      Scale := Min(TargetW / SrcW, TargetH / SrcH);
      NewW := Round(SrcW * Scale);
      NewH := Round(SrcH * Scale);

      DestRect := Rect(
        (TargetW - NewW) div 2,
        (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW,
        (TargetH - NewH) div 2 + NewH
      );

      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;
  end;
end;

end.
