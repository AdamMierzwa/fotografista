unit frmAutoCorrectDlg;

// Automatyczna korekta (2026-12-16): okno z podgladem zamiast trzech polecen
// bez okna - wybor tonow, kontrastu albo kolorow jednym kliknieciem
// z natychmiastowym podgladem (pomniejszona kopia); od 2026-12-21 takze
// jasnosci (czwarty przelacznik). Algorytmy w uAutoCorrect.
// OK naklada wybrana korekte na caly obraz (zasada "przez okienko" - fMain
// przywraca oryginal poza zaznaczeniem). Wybor pamietany do zamkniecia.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TAutoCorrectDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    rbTone: TRadioButton;
    rbContrast: TRadioButton;
    rbColor: TRadioButton;
    rbBrightness: TRadioButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure rbKindClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FMaskPreview: TBitmap;   // pomniejszona maska przezroczystosci; nil = brak
    function Kind: Integer;
    procedure ApplyPreview;
  public
    procedure RefitButtons; override;
  end;

// Kind: 0 tony, 1 kontrast, 2 kolory, 3 jasnosc.
// Mask = maska przezroczystosci zdjecia (nil = brak), jak w uAutoCorrect.
procedure DoAutoCorrect(Bitmap, Mask: TBitmap; Kind: Integer);
function ShowAutoCorrectDlg(Bitmap, Mask: TBitmap; out ElapsedSec: Double;
  out Kind: Integer): Boolean;

implementation

uses
  uI18n, uMacros, uEffectScale, uAutoCorrect;

{$R *.dfm}

var
  gLastAutoKind: Integer = 0;

const
  cAutoCodes: array[0..3] of string = ('AUTOTONE', 'AUTOCONTRAST', 'AUTOCOLOR',
    'AUTOBRIGHT');

procedure DoAutoCorrect(Bitmap, Mask: TBitmap; Kind: Integer);
begin
  case Kind of
    0: DoAutoTone(Bitmap, Mask);
    1: DoAutoContrast(Bitmap, Mask);
    3: DoAutoBrightness(Bitmap, Mask);
  else
    DoAutoColor(Bitmap, Mask);
  end;
end;

function ShowAutoCorrectDlg(Bitmap, Mask: TBitmap; out ElapsedSec: Double;
  out Kind: Integer): Boolean;
var
  Dlg: TAutoCorrectDlg;
  Scale: Double;
  pw, ph, X, Y: Integer;
  S, D: PByte;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Kind := gLastAutoKind;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TAutoCorrectDlg.Create(Application);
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
    if (Mask <> nil) and (Mask.PixelFormat = pf8bit) and
       (Mask.Width = Bitmap.Width) and (Mask.Height = Bitmap.Height) then
    begin
      Dlg.FMaskPreview := TBitmap.Create;
      Dlg.FMaskPreview.PixelFormat := pf8bit;
      Dlg.FMaskPreview.SetSize(pw, ph);
      for Y := 0 to ph - 1 do
      begin
        S := Mask.ScanLine[Y * Mask.Height div ph];
        D := Dlg.FMaskPreview.ScanLine[Y];
        for X := 0 to pw - 1 do
          D[X] := S[X * Mask.Width div pw];
      end;
    end;

    case gLastAutoKind of
      1: Dlg.rbContrast.Checked := True;
      2: Dlg.rbColor.Checked := True;
      3: Dlg.rbBrightness.Checked := True;
    else
      Dlg.rbTone.Checked := True;
    end;
    FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      Kind := Dlg.Kind;
      gLastAutoKind := Kind;
      SW := TStopwatch.StartNew;
      DoAutoCorrect(Bitmap, Mask, Kind);
      gMacroPending.Code := cAutoCodes[Kind];
      gMacroPending.Params := '';
      if Kind <> 1 then   // bez parametru = obliczenia sprzed 2.1 (uAutoCorrect)
        gMacroPending.Params := '1';
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TAutoCorrectDlg }

procedure TAutoCorrectDlg.FormCreate(Sender: TObject);
begin
  rbTone.Hint := T('Stretch each colour channel from black to white - more contrast, less colour cast');
  rbContrast.Hint := T('Stretch brightness from black to white, colours unchanged');
  rbColor.Hint := T('Like auto tone, and also removes the colour cast in the midtones');
  rbBrightness.Hint := T('Lightens or darkens the midtones, black, white and colours unchanged');
  rbTone.ShowHint := True;
  rbContrast.ShowHint := True;
  rbColor.ShowHint := True;
  rbBrightness.ShowHint := True;
end;

procedure TAutoCorrectDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FMaskPreview.Free;
end;

function TAutoCorrectDlg.Kind: Integer;
begin
  if rbContrast.Checked then
    Result := 1
  else if rbColor.Checked then
    Result := 2
  else if rbBrightness.Checked then
    Result := 3
  else
    Result := 0;
end;

procedure TAutoCorrectDlg.rbKindClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TAutoCorrectDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoAutoCorrect(FWorkingPreview, FMaskPreview, Kind);
  pboxPreview.Invalidate;
end;

// Uklad zwarty: cztery przelaczniki z lewej jeden pod drugim, podglad z prawej.
procedure TAutoCorrectDlg.RefitButtons;
var
  M, Y, W, RbH: Integer;
begin
  inherited;
  if (pboxPreview = nil) or (rbTone = nil) then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  RbH := Canvas.TextHeight('Wg') + 4;
  W := Max(Canvas.TextWidth(rbTone.Caption),
    Max(Canvas.TextWidth(rbContrast.Caption),
    Max(Canvas.TextWidth(rbColor.Caption),
    Canvas.TextWidth(rbBrightness.Caption)))) + GetSystemMetrics(SM_CXMENUCHECK) +
    CtrlGap * 3;
  Y := M;
  rbTone.SetBounds(M, Y, W, RbH);
  Y := Y + RbH + RowGap;
  rbContrast.SetBounds(M, Y, W, RbH);
  Y := Y + RbH + RowGap;
  rbColor.SetBounds(M, Y, W, RbH);
  Y := Y + RbH + RowGap;
  rbBrightness.SetBounds(M, Y, W, RbH);
  Y := Y + RbH + SectionGap;

  pboxPreview.Left := M + W + M * 2;
  pboxPreview.Top := M;
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TAutoCorrectDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TW, TH: Integer;
  Sc: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if FWorkingPreview = nil then Exit;
    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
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
