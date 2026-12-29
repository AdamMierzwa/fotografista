unit frmBlendDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit,
  uConvolution, uAmiga, uI18n, uTitleBar, uEffectScale;

type
  TBlendDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblEffectA: TLabel;
    cbEffectA: TComboBox;
    lblEffectB: TLabel;
    cbEffectB: TComboBox;
    btnSwap: TButton;
    lblMode: TLabel;
    cbMode: TComboBox;
    lblMix: TLabel;
    tbMix: TTrackBar;
    lblMixVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure cbEffectAChange(Sender: TObject);
    procedure cbEffectBChange(Sender: TObject);
    procedure cbModeChange(Sender: TObject);
    procedure btnSwapClick(Sender: TObject);
    procedure tbMixChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  public
    procedure RefitButtons; override;
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowBlendDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoGray(Bitmap: TBitmap);
procedure DoInvert(Bitmap: TBitmap);

implementation

uses
  frmEdgeDlg, frmEmbossDlg, frmBlurDlg, uDuotone, uAutochrome;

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
  // Indeksy efektow wg blend.hws g_blend_fx (0 = Oryginal).
  FX_ORIGINAL   = 0;
  FX_GRAY       = 1;
  FX_INVERT     = 2;
  FX_CYANOTYPE  = 3;
  FX_SALTPRINT  = 4;
  FX_XRAY       = 5;
  FX_INFRARED   = 6;
  FX_NIGHTVISION = 7;
  FX_THERMAL    = 8;
  FX_ORTON      = 9;
  FX_WORKBENCH1 = 10;
  FX_WORKBENCH2 = 11;
  FX_MAGICWB    = 12;
  // 2026-12-09: efekty wnoszace strukture (stale ustawienia = domyslne
  // pozycje suwakow w ich oknach: Detekcja krawedzi 50, Wytlaczanie 30,
  // Rozmycie 20).
  FX_EDGE       = 13;
  FX_EMBOSS     = 14;
  FX_BLUR       = 15;
  // 2026-12-27: Macintosh czarno-bialy z roztrzasaniem Atkinsona; Autochrom
  // z ustawieniami domyslnymi okna (Dobrze zachowana, 100, 100, 100).
  FX_MACINTOSH  = 16;
  FX_AUTOCHROME = 17;
  // staly wzor ziarna Autochromu - losowany zmienialby sie przy kazdym ruchu
  // suwaka i bylby inny w podgladzie niz w wyniku
  BLEND_AUTOCHROME_SEED = 1907;

  // Tryby mieszania (lista "Tryb:", 2026-10-23; klucze i18n 438-441 zostaly
  // po usunietych Warstwach). Wynik trybu M(A, B), potem suwak:
  // out = A + (M - A) * T - przy BM_NORMAL M = B, czyli jak dotad.
  BM_NORMAL   = 0;
  BM_MULTIPLY = 1;
  BM_SCREEN   = 2;
  BM_OVERLAY  = 3;
  BM_DIFFERENCE = 4;
  // 2026-12-09: Kolor = barwa i nasycenie z B, jasnosc z A; Jasnosc =
  // odwrotnie (jak tryby Color/Luminosity w W3C Compositing); Swiatlo
  // lagodne = Soft light (wzor Pegtop, bez skoku w polowie skali).
  BM_COLOUR     = 5;
  BM_LUMINOSITY = 6;
  BM_SOFTLIGHT  = 7;

function LumOf(R, G, B: Byte): Integer; inline;
begin
  Result := (R * 299 + G * 587 + B * 114) div 1000;
end;

procedure DoGray(Bitmap: TBitmap);
// Skala szarosci dla menu, makra (GRAY) i Mieszania efektow - wzor z menu
// (zaokraglenie). Do 2026-12-14 makro i Mieszanie obcinaly (LumOf), wiec
// wynik roznil sie od menu o 1.
var
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
  g: Byte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      g := Round(Row[X].R * 0.299 + Row[X].G * 0.587 + Row[X].B * 0.114);
      Row[X].R := g;
      Row[X].G := g;
      Row[X].B := g;
    end;
  end;
end;

procedure DoInvert(Bitmap: TBitmap);
var
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Row[X].R := Byte(255 - Row[X].R);
      Row[X].G := Byte(255 - Row[X].G);
      Row[X].B := Byte(255 - Row[X].B);
    end;
  end;
end;

procedure ApplyBlendEffect(Bitmap: TBitmap; FxIndex: Integer);
// Stosuje efekt bezparametrowy na bitmapie. Te same procedury co menu i makra
// (2026-12-14; wczesniej Mieszanie mialo wlasne, inaczej liczace kopie
// z blend.hws: inna Termowizja, Cyjanotypia, Fotografia solna i Rentgen).
// Kolory Cyjanotypii i Fotografii solnej jak w mnuCyanotypeClick /
// mnuSaltprintClick (fMain).
begin
  case FxIndex of
    FX_ORIGINAL: ;
    FX_GRAY: DoGray(Bitmap);
    FX_INVERT: DoInvert(Bitmap);
    FX_CYANOTYPE: DoDuotone(Bitmap, RGB(0, 20, 60), RGB(200, 225, 255));
    FX_SALTPRINT: DoDuotone(Bitmap, RGB(61, 26, 0), RGB(255, 245, 224));
    FX_XRAY: DoXray(Bitmap);
    FX_INFRARED: DoFalseIR(Bitmap);
    FX_NIGHTVISION: DoNightVision(Bitmap);
    FX_THERMAL: DoThermal(Bitmap);
    FX_ORTON: DoOrton(Bitmap);
    FX_WORKBENCH1: ApplyWorkbench1(Bitmap);
    FX_WORKBENCH2: ApplyWorkbench2(Bitmap);
    FX_MAGICWB: ApplyMagicWB(Bitmap, True);
    FX_EDGE: DoEdge(Bitmap, 50);
    FX_EMBOSS: DoEmboss(Bitmap, 30);
    FX_BLUR: DoBlur(Bitmap, 20);
    FX_MACINTOSH: ApplyMacintosh(Bitmap, 0, True);
    FX_AUTOCHROME: DoAutochrome(Bitmap, 0, 100, 100, 100, BLEND_AUTOCHROME_SEED);
  end;
end;

// Wynik trybu dla jednego kanalu (A = efekt A, B = efekt B, 0..255).
function BlendChannel(A, B, Mode: Integer): Integer; inline;
begin
  case Mode of
    BM_MULTIPLY: Result := (A * B + 127) div 255;
    BM_SCREEN:   Result := 255 - ((255 - A) * (255 - B) + 127) div 255;
    BM_OVERLAY:
      if A < 128 then
        Result := (2 * A * B + 127) div 255
      else
        Result := 255 - (2 * (255 - A) * (255 - B) + 127) div 255;
    BM_DIFFERENCE: Result := Abs(A - B);
    BM_SOFTLIGHT:
      Result := ((255 - 2 * B) * A * A div 255 + 2 * B * A + 127) div 255;
  else
    Result := B;   // BM_NORMAL
  end;
end;

// Kolor C z jasnoscia przeniesiona na L (SetLum + ClipColor z W3C
// Compositing): barwa i nasycenie C zostaja, poza zakresem kolor sciagany
// ku szarosci o tej samej jasnosci zamiast obcinania kanalow.
procedure SetLum(var R, G, B: Integer; L: Integer);
var
  D, N, Mn, Mx: Integer;
begin
  D := L - LumOf(R, G, B);
  R := R + D; G := G + D; B := B + D;
  N := (R * 299 + G * 587 + B * 114) div 1000;
  Mn := Min(R, Min(G, B));
  Mx := Max(R, Max(G, B));
  if (Mn < 0) and (N - Mn <> 0) then
  begin
    R := N + (R - N) * N div (N - Mn);
    G := N + (G - N) * N div (N - Mn);
    B := N + (B - N) * N div (N - Mn);
  end;
  if (Mx > 255) and (Mx - N <> 0) then
  begin
    R := N + (R - N) * (255 - N) div (Mx - N);
    G := N + (G - N) * (255 - N) div (Mx - N);
    B := N + (B - N) * (255 - N) div (Mx - N);
  end;
end;

procedure BlendTwo(SrcA, SrcB, Dst: TBitmap; T: Double; Mode: Integer);
// Blend per-pixel: out = A + (M - A) * T, M = wynik trybu (BlendChannel);
// przy BM_NORMAL M = B, czyli out = A + (B - A) * T (wg blend.hws).
// Kolor i Jasnosc licza M z calego piksela (SetLum), nie z kanalu.
var
  W, H, X, Y: Integer;
  RowA, RowB, RowD: PRGBTripleArray;
  Ro, Go, Bo, Mr, Mg, Mb: Integer;
begin
  W := SrcA.Width;
  H := SrcA.Height;
  if (W = 0) or (H = 0) then Exit;
  for Y := 0 to H - 1 do
  begin
    RowA := SrcA.ScanLine[Y];
    RowB := SrcB.ScanLine[Y];
    RowD := Dst.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      case Mode of
        BM_COLOUR:
          begin
            Mr := RowB[X].R; Mg := RowB[X].G; Mb := RowB[X].B;
            SetLum(Mr, Mg, Mb, LumOf(RowA[X].R, RowA[X].G, RowA[X].B));
          end;
        BM_LUMINOSITY:
          begin
            Mr := RowA[X].R; Mg := RowA[X].G; Mb := RowA[X].B;
            SetLum(Mr, Mg, Mb, LumOf(RowB[X].R, RowB[X].G, RowB[X].B));
          end;
      else
        Mr := BlendChannel(RowA[X].R, RowB[X].R, Mode);
        Mg := BlendChannel(RowA[X].G, RowB[X].G, Mode);
        Mb := BlendChannel(RowA[X].B, RowB[X].B, Mode);
      end;
      Ro := RowA[X].R + Round((Mr - RowA[X].R) * T);
      Go := RowA[X].G + Round((Mg - RowA[X].G) * T);
      Bo := RowA[X].B + Round((Mb - RowA[X].B) * T);
      RowD[X].R := Byte(Max(0, Min(255, Ro)));
      RowD[X].G := Byte(Max(0, Min(255, Go)));
      RowD[X].B := Byte(Max(0, Min(255, Bo)));
    end;
  end;
end;

function ShowBlendDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TBlendDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := nil;
  try
    Dlg := TBlendDlg.Create(Application);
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
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TBlendDlg }

procedure TBlendDlg.FormCreate(Sender: TObject);
begin
  cbEffectA.Items.Add(T('Original'));
  cbEffectA.Items.Add(T('Greyscale'));
  cbEffectA.Items.Add(T('Negative'));
  cbEffectA.Items.Add(T('Cyanotype'));
  cbEffectA.Items.Add(T('Salt print'));
  cbEffectA.Items.Add(T('X-Ray'));
  cbEffectA.Items.Add(T('False-colour infrared'));
  cbEffectA.Items.Add(T('Night vision'));
  cbEffectA.Items.Add(T('Thermal'));
  cbEffectA.Items.Add(T('Orton'));
  cbEffectA.Items.Add(T('WB 1.x'));
  cbEffectA.Items.Add(T('WB 2.x'));
  cbEffectA.Items.Add(T('MagicWB'));
  cbEffectA.Items.Add(T('Edge detection'));
  cbEffectA.Items.Add(T('Emboss'));
  cbEffectA.Items.Add(T('Blur'));
  cbEffectA.Items.Add(T('Macintosh'));
  cbEffectA.Items.Add(T('Autochrome'));
  cbEffectB.Items.Assign(cbEffectA.Items);
  cbEffectA.ItemIndex := FX_ORIGINAL;
  cbEffectB.ItemIndex := FX_GRAY;   // domyslnie: oryginal vs szarosc
  // Kolejnosc = stale BM_*.
  cbMode.Items.Add(T('Normal'));
  cbMode.Items.Add(T('Multiply'));
  cbMode.Items.Add(T('Screen'));
  cbMode.Items.Add(T('Overlay'));
  cbMode.Items.Add(T('Difference'));
  cbMode.Items.Add(T('Colour'));
  cbMode.Items.Add(T('Luminosity'));
  cbMode.Items.Add(T('Soft light'));
  cbMode.ItemIndex := BM_NORMAL;
  tbMix.Min := 0;
  tbMix.Max := 100;
  tbMix.Position := 50;
  lblMixVal.Caption := IntToStr(tbMix.Position);
end;

procedure TBlendDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TBlendDlg.cbEffectAChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TBlendDlg.cbEffectBChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TBlendDlg.cbModeChange(Sender: TObject);
begin
  ApplyPreview;
end;

// Tryby Mnozenie/Ekran/Nakladka zaleza od kolejnosci A i B - zamiana jednym
// przyciskiem zamiast przestawiania dwoch list.
procedure TBlendDlg.btnSwapClick(Sender: TObject);
var
  I: Integer;
begin
  I := cbEffectA.ItemIndex;
  cbEffectA.ItemIndex := cbEffectB.ItemIndex;
  cbEffectB.ItemIndex := I;
  ApplyPreview;
end;

// Szerokosc przycisku z napisu (tlumaczenia), prawa krawedz rowno z lista B.
procedure TBlendDlg.RefitButtons;
begin
  inherited;
  FitButton(btnSwap);
  btnSwap.Left := cbEffectB.Left + cbEffectB.Width - btnSwap.Width;
end;

procedure TBlendDlg.tbMixChange(Sender: TObject);
begin
  lblMixVal.Caption := IntToStr(tbMix.Position);
  ApplyPreview;
end;

procedure TBlendDlg.ApplyPreview;
var
  T: Double;
  TmpA, TmpB: TBitmap;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  T := tbMix.Position / 100.0;
  TmpA := TBitmap.Create;
  TmpB := TBitmap.Create;
  try
    TmpA.PixelFormat := pf24bit;
    TmpA.Assign(FOriginalPreview);
    ApplyBlendEffect(TmpA, cbEffectA.ItemIndex);
    TmpB.PixelFormat := pf24bit;
    TmpB.Assign(FOriginalPreview);
    ApplyBlendEffect(TmpB, cbEffectB.ItemIndex);
    BlendTwo(TmpA, TmpB, FWorkingPreview, T, cbMode.ItemIndex);
  finally
    TmpA.Free;
    TmpB.Free;
  end;
  pboxPreview.Invalidate;
end;

procedure TBlendDlg.ApplyFull;
var
  T: Double;
  TmpA, TmpB: TBitmap;
begin
  T := tbMix.Position / 100.0;
  TmpA := TBitmap.Create;
  TmpB := TBitmap.Create;
  try
    TmpA.PixelFormat := pf24bit;
    TmpA.Assign(FSourceBmp);
    ApplyBlendEffect(TmpA, cbEffectA.ItemIndex);
    TmpB.PixelFormat := pf24bit;
    TmpB.Assign(FSourceBmp);
    ApplyBlendEffect(TmpB, cbEffectB.ItemIndex);
    BlendTwo(TmpA, TmpB, FSourceBmp, T, cbMode.ItemIndex);
  finally
    TmpA.Free;
    TmpB.Free;
  end;
end;

procedure TBlendDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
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
        (TargetW - NewW) div 2, (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH);
      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;
  end;
end;

end.
