unit frmUsunMgleDlg;

// Usun mgle (2026-12-05): lokalnie dopasowany punkt czerni. Pomysl z dark
// channel prior (He, Sun, Tang 2009), ale bez zalozenia, ze scena bez mgly ma
// w kazdej okolicy czern: mgla = dolna obwiednia obrazu. Proba i porownanie
// na zdjeciu z akwarium: tools/tmp/mgla/usun_mgle.py.
//   1. obraz roboczy pomniejszony do ~816 px (srednia z blokow); w kazdej
//      okolicy (4,5% dluzszego boku) minimum z trzech kanalow (ile mgly)
//      i osobno R, G, B (jej kolor);
//   2. mapa wygladzona: rozmycie, potem filtr prowadzony po jasnosci
//      (bez obwodek wokol konturow);
//   3. lokalny punkt czerni B = sila * mapa, wynik J = (I - B) / (1 - B),
//      co przywraca kontrast tam, gdzie mgle odjeto.
// Gdzie w okolicy jest czern (np. ciemne ubranie), B ~ 0 i ciemne miejsca
// zostaja prawie bez zmian - inaczej niz przy globalnym punkcie czerni.
// Jasne niebo tez wyglada jak mgla i przy pelnej sile czernialo (50 z 271
// zdjec z Londynu) - pole "Chron jasne niebo" (2026-12-25), domyslnie
// wylaczone, bo oslabia tez usuwanie jasnego odblasku.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TUsunMgleDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblValStrength: TLabel;
    chkSky: TCheckBox;
    chkClip: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure tbStrengthChange(Sender: TObject);
    procedure chkSkyClick(Sender: TObject);
    procedure chkClipClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    procedure ApplyPreview;
    procedure ApplyFull;
  end;

function ShowUsunMgleDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Strength 0-100: udzial mapy mgly w lokalnym punkcie czerni (0 = bez zmian).
// ProtectSky: jasne, gladkie miejsca (niebo) nie ciemnieja.
procedure DoUsunMgle(Bitmap: TBitmap; Strength: Integer;
  ProtectSky: Boolean = False);

implementation

uses
  uMacros, uEffectScale, uPrefs;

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

  TSingleArray = array of Single;
  THazeMap = array[0..2] of TSingleArray;   // 0 = R, 1 = G, 2 = B
  TLineOp = (loMin, loBox);

const
  cHazeWorkSide = 816;   // dluzszy bok obrazu roboczego (proba: 3264 / 4)
  cHazePatch = 0.045;    // okolica minimum: ulamek dluzszego boku
  cHazeEps = 2e-3;       // filtr prowadzony: regularyzacja
  cHazeMax = 0.98;       // najwyzszy punkt czerni (mianownik 1 - B > 0)
  cSkyLo = 0.30;         // ochrona nieba: od tej jasnosci okolicy narasta,
  cSkyHi = 0.85;         // od tej jest pelna

// minimum w oknie [J-R, J+R], krawedzie powielone (van Herk / Gil-Werman)
procedure MinLine(var Line, Pad, G, Hh: TSingleArray; N, R: Integer);
var
  K, L, J: Integer;
begin
  K := 2 * R + 1;
  L := N + 2 * R;
  for J := 0 to L - 1 do
    Pad[J] := Line[EnsureRange(J - R, 0, N - 1)];
  for J := 0 to L - 1 do
    if J mod K = 0 then G[J] := Pad[J]
    else G[J] := Min(G[J - 1], Pad[J]);
  for J := L - 1 downto 0 do
    if (J = L - 1) or (J mod K = K - 1) then Hh[J] := Pad[J]
    else Hh[J] := Min(Hh[J + 1], Pad[J]);
  for J := 0 to N - 1 do
    Line[J] := Min(Hh[J], G[J + K - 1]);
end;

// srednia w oknie [J-R, J+R], krawedzie powielone
procedure BoxLine(var Line, Tmp: TSingleArray; N, R: Integer);
var
  J: Integer;
  S, InvK: Double;
begin
  InvK := 1.0 / (2 * R + 1);
  S := 0;
  for J := -R to R do
    S := S + Line[EnsureRange(J, 0, N - 1)];
  for J := 0 to N - 1 do
  begin
    Tmp[J] := S * InvK;
    S := S + Line[EnsureRange(J + R + 1, 0, N - 1)] -
      Line[EnsureRange(J - R, 0, N - 1)];
  end;
  for J := 0 to N - 1 do
    Line[J] := Tmp[J];
end;

// filtr kwadratowy (2R+1) x (2R+1) w miejscu: wiersze, potem kolumny
procedure Filter2D(var A: TSingleArray; W, H, R: Integer; Op: TLineOp);
var
  Line, Pad, G, Hh: TSingleArray;
  X, Y: Integer;
begin
  if R <= 0 then Exit;
  SetLength(Line, Max(W, H));
  SetLength(Pad, Max(W, H) + 2 * R);
  SetLength(G, Length(Pad));
  SetLength(Hh, Length(Pad));
  for Y := 0 to H - 1 do
  begin
    for X := 0 to W - 1 do Line[X] := A[Y * W + X];
    if Op = loMin then MinLine(Line, Pad, G, Hh, W, R)
    else BoxLine(Line, Pad, W, R);
    for X := 0 to W - 1 do A[Y * W + X] := Line[X];
  end;
  for X := 0 to W - 1 do
  begin
    for Y := 0 to H - 1 do Line[Y] := A[Y * W + X];
    if Op = loMin then MinLine(Line, Pad, G, Hh, H, R)
    else BoxLine(Line, Pad, H, R);
    for Y := 0 to H - 1 do A[Y * W + X] := Line[Y];
  end;
end;

function ClampByte(V: Integer): Byte; inline;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := Byte(V);
end;

// Ochrona jasnego nieba: punkt czerni ograniczony tak, zeby okolica o sredniej
// jasnosci M nie spadla ponizej K * M; K rosnie od 0 (cSkyLo) do 1 (cSkyHi).
// Mean = jasnosc usredniona w okolicy R, tu usredniana drugi raz.
procedure LimitSky(var Hz: THazeMap; var Mean: TSingleArray; W, H, R: Integer);
var
  I, C: Integer;
  M, K, Lim, Lvl: Double;
begin
  Filter2D(Mean, W, H, R, loBox);
  for I := 0 to W * H - 1 do
  begin
    M := Mean[I];
    K := EnsureRange((M - cSkyLo) / (cSkyHi - cSkyLo), 0.0, 1.0);
    K := K * K * (3.0 - 2.0 * K);
    Lim := (M - K * M) / (1.0 - K * M + 1e-6);
    Lvl := (Hz[0][I] + Hz[1][I] + Hz[2][I]) / 3.0 + 1e-6;
    if Lvl > Lim then
      for C := 0 to 2 do
        Hz[C][I] := Hz[C][I] * Lim / Lvl;
  end;
end;

// Mapa mgly per kanal (0..cHazeMax) na obrazie roboczym SW x SH.
procedure HazeMap(Bitmap: TBitmap; ProtectSky: Boolean; out SW, SH: Integer;
  out Hz: THazeMap);
var
  W, H, D, N, X, Y, I, C, Patch, RGauss, RGuide, Pass: Integer;
  Row: PRGBTripleArray;
  Cnt: array of Integer;
  Dark, Gray, MI, VarI, MP, AB, BB: TSingleArray;
  A, Lvl, Sigma, V: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  D := Max(1, Ceil(Max(W, H) / cHazeWorkSide));
  SW := (W + D - 1) div D;
  SH := (H + D - 1) div D;
  N := SW * SH;
  for C := 0 to 2 do
  begin
    SetLength(Hz[C], N);
    FillChar(Hz[C][0], N * SizeOf(Single), 0);
  end;
  SetLength(Cnt, N);
  FillChar(Cnt[0], N * SizeOf(Integer), 0);

  // srednia z blokow D x D
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    I := (Y div D) * SW;
    for X := 0 to W - 1 do
    begin
      Hz[0][I + X div D] := Hz[0][I + X div D] + Row[X].R;
      Hz[1][I + X div D] := Hz[1][I + X div D] + Row[X].G;
      Hz[2][I + X div D] := Hz[2][I + X div D] + Row[X].B;
      Inc(Cnt[I + X div D]);
    end;
  end;
  SetLength(Gray, N);
  SetLength(Dark, N);
  for I := 0 to N - 1 do
  begin
    A := 1.0 / (255.0 * Cnt[I]);
    for C := 0 to 2 do
      Hz[C][I] := Hz[C][I] * A;
    Gray[I] := (Hz[0][I] + Hz[1][I] + Hz[2][I]) / 3.0;
    Dark[I] := Min(Hz[0][I], Min(Hz[1][I], Hz[2][I]));
  end;

  // minimum w okolicy: z trzech kanalow (ile mgly) i osobno (jej kolor)
  Patch := Round(Max(SW, SH) * cHazePatch);
  if Patch < 3 then Patch := 3;
  Filter2D(Dark, SW, SH, Patch div 2, loMin);
  for C := 0 to 2 do
    Filter2D(Hz[C], SW, SH, Patch div 2, loMin);
  for I := 0 to N - 1 do
  begin
    Lvl := (Hz[0][I] + Hz[1][I] + Hz[2][I]) / 3.0 + 1e-6;
    for C := 0 to 2 do
      Hz[C][I] := Hz[C][I] * Dark[I] / Lvl;
  end;

  // rozmycie (3 przejscia sredniej ~ Gauss, sigma = okolica / 2),
  // potem filtr prowadzony po jasnosci
  Sigma := Patch / 2.0;
  RGauss := Round((Sqrt(4.0 * Sigma * Sigma + 1.0) - 1.0) / 2.0);
  if RGauss < 1 then RGauss := 1;
  RGuide := Max(4, Patch div 2);
  MI := Copy(Gray);
  Filter2D(MI, SW, SH, RGuide, loBox);
  SetLength(VarI, N);
  for I := 0 to N - 1 do
    VarI[I] := Gray[I] * Gray[I];
  Filter2D(VarI, SW, SH, RGuide, loBox);
  for I := 0 to N - 1 do
    VarI[I] := VarI[I] - MI[I] * MI[I];
  SetLength(AB, N);
  SetLength(BB, N);
  for C := 0 to 2 do
  begin
    for Pass := 1 to 3 do
      Filter2D(Hz[C], SW, SH, RGauss, loBox);
    MP := Copy(Hz[C]);
    Filter2D(MP, SW, SH, RGuide, loBox);
    for I := 0 to N - 1 do
      AB[I] := Gray[I] * Hz[C][I];
    Filter2D(AB, SW, SH, RGuide, loBox);
    for I := 0 to N - 1 do
    begin
      A := (AB[I] - MI[I] * MP[I]) / (VarI[I] + cHazeEps);
      AB[I] := A;
      BB[I] := MP[I] - A * MI[I];
    end;
    Filter2D(AB, SW, SH, RGuide, loBox);
    Filter2D(BB, SW, SH, RGuide, loBox);
    for I := 0 to N - 1 do
    begin
      V := AB[I] * Gray[I] + BB[I];
      if V < 0 then V := 0
      else if V > cHazeMax then V := cHazeMax;
      Hz[C][I] := V;
    end;
  end;
  if ProtectSky then
    LimitSky(Hz, MI, SW, SH, RGuide);
end;

procedure DoUsunMgle(Bitmap: TBitmap; Strength: Integer; ProtectSky: Boolean);
var
  W, H, SW, SH, X, Y, C, Y0, Y1, I0, I1: Integer;
  Hz: THazeMap;
  Line: THazeMap;
  XA, XB: array of Integer;
  XF: TSingleArray;
  S, SY, FY, V, Bc: Double;
  Row: PRGBTripleArray;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) or (Strength <= 0) then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  S := Min(Strength, 100) / 100.0;
  HazeMap(Bitmap, ProtectSky, SW, SH, Hz);

  // interpolacja liniowa mapy do pelnego rozmiaru (rogi do rogow)
  SetLength(XA, W);
  SetLength(XB, W);
  SetLength(XF, W);
  for X := 0 to W - 1 do
  begin
    if W > 1 then V := X * (SW - 1) / (W - 1) else V := 0;
    XA[X] := Trunc(V);
    if XA[X] > SW - 1 then XA[X] := SW - 1;
    XB[X] := XA[X] + 1;
    if XB[X] > SW - 1 then XB[X] := SW - 1;
    XF[X] := V - XA[X];
  end;
  for C := 0 to 2 do
    SetLength(Line[C], SW);

  for Y := 0 to H - 1 do
  begin
    if H > 1 then SY := Y * (SH - 1) / (H - 1) else SY := 0;
    Y0 := Trunc(SY);
    if Y0 > SH - 1 then Y0 := SH - 1;
    Y1 := Y0 + 1;
    if Y1 > SH - 1 then Y1 := SH - 1;
    FY := SY - Y0;
    I0 := Y0 * SW;
    I1 := Y1 * SW;
    // punkt czerni tego wiersza = sila * mapa
    for C := 0 to 2 do
      for X := 0 to SW - 1 do
        Line[C][X] := S * (Hz[C][I0 + X] + (Hz[C][I1 + X] - Hz[C][I0 + X]) * FY);

    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      Bc := Line[0][XA[X]] + (Line[0][XB[X]] - Line[0][XA[X]]) * XF[X];
      Row[X].R := ClampByte(Round((Row[X].R - 255.0 * Bc) / (1.0 - Bc)));
      Bc := Line[1][XA[X]] + (Line[1][XB[X]] - Line[1][XA[X]]) * XF[X];
      Row[X].G := ClampByte(Round((Row[X].G - 255.0 * Bc) / (1.0 - Bc)));
      Bc := Line[2][XA[X]] + (Line[2][XB[X]] - Line[2][XA[X]]) * XF[X];
      Row[X].B := ClampByte(Round((Row[X].B - 255.0 * Bc) / (1.0 - Bc)));
    end;
  end;
end;

function ShowUsunMgleDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TUsunMgleDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;

  Dlg := TUsunMgleDlg.Create(Application);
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
    // chkSky pod suwakiem, chkClip pod nim (PlaceCheckRow: pod najnizsza)
    Dlg.Canvas.Font.Assign(Dlg.chkSky.Font);
    Dlg.chkSky.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
    Dlg.Canvas.Font.Assign(Dlg.Font);
    Dlg.chkSky.Top := Max(Dlg.tbStrength.Top + Dlg.tbStrength.Height,
      Dlg.lblValStrength.Top + Dlg.lblValStrength.Height) + Dlg.CtrlGap * 3;
    PlaceCheckRow(Dlg, Dlg.chkClip, Dlg.btnOK, Dlg.btnCancel);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.ApplyFull;
      gMacroPending.Code := 'DEHAZE';
      gMacroPending.Params := IntToStr(Dlg.tbStrength.Position);
      if Dlg.chkSky.Checked then   // bez pola zapis jak dawniej: sama sila
        gMacroPending.Params := gMacroPending.Params + '|1';
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TUsunMgleDlg }

procedure TUsunMgleDlg.FormCreate(Sender: TObject);
begin
  tbStrength.Min := 0; tbStrength.Max := 100; tbStrength.Position := 100;
  lblValStrength.Caption := '100';

  chkClip.Checked := Prefs.ShowClipping;
end;

procedure TUsunMgleDlg.chkSkyClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TUsunMgleDlg.chkClipClick(Sender: TObject);
begin
  if Prefs.ShowClipping = chkClip.Checked then Exit;
  Prefs.ShowClipping := chkClip.Checked;
  SavePrefs;
  pboxPreview.Invalidate;
end;

procedure TUsunMgleDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TUsunMgleDlg.tbStrengthChange(Sender: TObject);
begin
  lblValStrength.Caption := IntToStr(tbStrength.Position);
  ApplyPreview;
end;

procedure TUsunMgleDlg.ApplyPreview;
begin
  FWorkingPreview.Assign(FOriginalPreview);
  DoUsunMgle(FWorkingPreview, tbStrength.Position, chkSky.Checked);
  pboxPreview.Invalidate;
end;

procedure TUsunMgleDlg.ApplyFull;
begin
  DoUsunMgle(FSourceBmp, tbStrength.Position, chkSky.Checked);
end;

procedure TUsunMgleDlg.pboxPreviewPaint(Sender: TObject);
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
      StretchDraw(DestRect, ClipMarkedPreview(BeforeView(FWorkingPreview, FOriginalPreview)));
    end;
  end;
end;

end.
