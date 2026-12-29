unit frmMosaicDlg;

// Mozaika z fuga (2026-12-20): zdjecie zamienia sie w plytki ze spoina.
// Plytki to komorki Woronoja wokol punktow siatki przesunietych losowo
// (Nieregularnosc 0 = kwadraty, 100 = nieregularne wielokaty); kolor plytki
// = sredni kolor zdjecia pod nia. Fuga - pas wzdluz granicy dwoch plytek,
// szerokosc jako czesc wielkosci plytki, jasnosc od czarnej do bialej,
// krawedz wygladzona na jednym pikselu. Siatka od rogu zdjecia
// (uEffectScale.EffectOrgX/Y): w zaznaczeniu plytki jak na calym zdjeciu.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TMosaicDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblSize: TLabel;
    tbSize: TTrackBar;
    lblSizeVal: TLabel;
    lblIrreg: TLabel;
    tbIrreg: TTrackBar;
    lblIrregVal: TLabel;
    lblGrout: TLabel;
    tbGrout: TTrackBar;
    lblGroutVal: TLabel;
    lblGroutBright: TLabel;
    tbGroutBright: TTrackBar;
    lblGroutBrightVal: TLabel;
    lblTiles: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FFullW, FFullH: Integer;  // obraz efektu (nie podglad) - liczba plytek
    procedure ApplyPreview;
    procedure UpdateReadouts;
  public
    procedure RefitButtons; override;
  end;

function ShowMosaicDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Size 1..100, Irreg 0..100, Grout 0..100, GroutBright 0..100
procedure DoMosaic(Bitmap: TBitmap; Size, Irreg, Grout, GroutBright: Integer);
// najwieksza plytka (suwak 100) w pikselach dla zdjecia W x H - margines
// wycinka zaznaczenia w fMain
function MosaicMaxTilePx(W, H: Integer): Integer;

implementation

uses
  uI18n, uMacros, uEffectScale, uAffineBlur;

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
  // plytka jako czesc krotszego boku zdjecia: suwak 1 i 100
  cTileMin = 0.006;
  cTileMax = 0.08;
  // najszersza fuga (suwak 100): czesc wielkosci plytki
  cGroutMax = 0.30;

var
  // ustawienia pamietane do zamkniecia programu
  gMosSize: Integer = 30;
  gMosIrreg: Integer = 60;
  gMosGrout: Integer = 30;
  gMosGroutBright: Integer = 85;

function MosaicMaxTilePx(W, H: Integer): Integer;
begin
  Result := Ceil(cTileMax * Min(W, H) * 2) + 2;
end;

// Wielkosc plytki w pikselach dla obrazu W x H (w zaznaczeniu jak na calym
// zdjeciu); wspolna dla efektu i napisu "Plytek w rzedzie".
function MosaicTilePx(W, H, Size: Integer): Double;
begin
  Result := Max(3.0, EffectMinSide(W, H) * (cTileMin + (cTileMax - cTileMin) *
    EnsureRange(Size, 1, 100) / 100));
end;

procedure DoMosaic(Bitmap: TBitmap; Size, Irreg, Grout, GroutBright: Integer);
var
  W, H, X, Y, CI0, CJ0, CI1, CJ1, NCX, NCY, OX, OY, CI, CJ, Idx,
    Best1, Best2, Gray: Integer;
  S, J, HalfG, GX, GY, D, D1, D2, SX1, SY1, SX2, SY2, E, Tt, Len: Double;
  SeedX, SeedY: TArray<Double>;
  SumR, SumG, SumB: TArray<Double>;
  Cnt: TArray<Integer>;
  Row: PRGBTripleArray;
  TR, TG, TB: Integer;

  // dwie najblizsze plytki piksela (GX, GY) - indeksy w tablicach ziaren
  procedure Nearest(AGX, AGY: Double; out B1, B2: Integer; out Dd1, Dd2: Double);
  var
    I0, J0, II, JJ, K: Integer;
    Dx, Dy, Dd: Double;
  begin
    I0 := Floor(AGX / S) - CI0;
    J0 := Floor(AGY / S) - CJ0;
    B1 := -1;
    B2 := -1;
    Dd1 := MaxDouble;
    Dd2 := MaxDouble;
    for JJ := Max(0, J0 - 1) to Min(NCY - 1, J0 + 1) do
      for II := Max(0, I0 - 1) to Min(NCX - 1, I0 + 1) do
      begin
        K := JJ * NCX + II;
        Dx := SeedX[K] - AGX;
        Dy := SeedY[K] - AGY;
        Dd := Dx * Dx + Dy * Dy;
        if Dd < Dd1 then
        begin
          Dd2 := Dd1; B2 := B1;
          Dd1 := Dd; B1 := K;
        end
        else if Dd < Dd2 then
        begin
          Dd2 := Dd; B2 := K;
        end;
      end;
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  S := MosaicTilePx(W, H, Size);
  J := EnsureRange(Irreg, 0, 100) / 100;
  HalfG := S * cGroutMax * EnsureRange(Grout, 0, 100) / 100 / 2;
  Gray := Round(EnsureRange(GroutBright, 0, 100) * 2.55);
  OX := EffectOrgX(W);
  OY := EffectOrgY(H);
  // komorki siatki pokrywajace obraz, z zapasem jednej z kazdej strony
  CI0 := Floor(OX / S) - 1;
  CJ0 := Floor(OY / S) - 1;
  CI1 := Floor((OX + W) / S) + 1;
  CJ1 := Floor((OY + H) / S) + 1;
  NCX := CI1 - CI0 + 1;
  NCY := CJ1 - CJ0 + 1;
  SetLength(SeedX, NCX * NCY);
  SetLength(SeedY, NCX * NCY);
  SetLength(SumR, NCX * NCY);
  SetLength(SumG, NCX * NCY);
  SetLength(SumB, NCX * NCY);
  SetLength(Cnt, NCX * NCY);
  for CJ := 0 to NCY - 1 do
    for CI := 0 to NCX - 1 do
    begin
      // ziarno w komorce; przesuniecie z numeru komorki w calym zdjeciu
      Idx := (CJ + CJ0) * 65599 + (CI + CI0);
      SeedX[CJ * NCX + CI] := (CI + CI0 + 0.5 + J * 0.9 * (Hash01(Idx * 2) - 0.5)) * S;
      SeedY[CJ * NCX + CI] := (CJ + CJ0 + 0.5 + J * 0.9 * (Hash01(Idx * 2 + 1) - 0.5)) * S;
    end;

  // 1. sredni kolor plytek
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    GY := OY + Y + 0.5;
    for X := 0 to W - 1 do
    begin
      GX := OX + X + 0.5;
      Nearest(GX, GY, Best1, Best2, D1, D2);
      if Best1 < 0 then Continue;
      SumR[Best1] := SumR[Best1] + Row[X].R;
      SumG[Best1] := SumG[Best1] + Row[X].G;
      SumB[Best1] := SumB[Best1] + Row[X].B;
      Inc(Cnt[Best1]);
    end;
  end;

  // 2. plytki i fuga
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    GY := OY + Y + 0.5;
    for X := 0 to W - 1 do
    begin
      GX := OX + X + 0.5;
      Nearest(GX, GY, Best1, Best2, D1, D2);
      if (Best1 < 0) or (Cnt[Best1] = 0) then Continue;
      TR := Round(SumR[Best1] / Cnt[Best1]);
      TG := Round(SumG[Best1] / Cnt[Best1]);
      TB := Round(SumB[Best1] / Cnt[Best1]);
      Tt := 1;
      if (HalfG > 0) and (Best2 >= 0) then
      begin
        // odleglosc od granicy plytek: (d2^2 - d1^2) / (2 * |ziarno2 - ziarno1|)
        SX1 := SeedX[Best1]; SY1 := SeedY[Best1];
        SX2 := SeedX[Best2]; SY2 := SeedY[Best2];
        Len := Sqrt(Sqr(SX2 - SX1) + Sqr(SY2 - SY1));
        if Len > 0 then
        begin
          E := (D2 - D1) / (2 * Len);
          // krawedz fugi wygladzona na jednym pikselu
          D := E - HalfG + 0.5;
          Tt := EnsureRange(D, 0, 1);
        end;
      end;
      Row[X].R := Round(Gray + (TR - Gray) * Tt);
      Row[X].G := Round(Gray + (TG - Gray) * Tt);
      Row[X].B := Round(Gray + (TB - Gray) * Tt);
    end;
  end;
end;

function ShowMosaicDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TMosaicDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TMosaicDlg.Create(Application);
  try
    Dlg.FFullW := Bitmap.Width;
    Dlg.FFullH := Bitmap.Height;
    Dlg.UpdateReadouts;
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
      gMosSize := Dlg.tbSize.Position;
      gMosIrreg := Dlg.tbIrreg.Position;
      gMosGrout := Dlg.tbGrout.Position;
      gMosGroutBright := Dlg.tbGroutBright.Position;
      SW := TStopwatch.StartNew;
      DoMosaic(Bitmap, gMosSize, gMosIrreg, gMosGrout, gMosGroutBright);
      gMacroPending.Code := 'MOSAIC';
      gMacroPending.Params := Format('%d|%d|%d|%d',
        [gMosSize, gMosIrreg, gMosGrout, gMosGroutBright]);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TMosaicDlg }

procedure TMosaicDlg.FormCreate(Sender: TObject);
begin
  tbSize.Min := 1;
  tbSize.Max := 100;
  tbSize.Position := gMosSize;
  tbIrreg.Min := 0;
  tbIrreg.Max := 100;
  tbIrreg.Position := gMosIrreg;
  tbGrout.Min := 0;
  tbGrout.Max := 100;
  tbGrout.Position := gMosGrout;
  tbGroutBright.Min := 0;
  tbGroutBright.Max := 100;
  tbGroutBright.Position := gMosGroutBright;
  UpdateReadouts;
end;

procedure TMosaicDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TMosaicDlg.UpdateReadouts;
begin
  lblSizeVal.Caption := IntToStr(tbSize.Position);
  lblIrregVal.Caption := IntToStr(tbIrreg.Position);
  lblGroutVal.Caption := IntToStr(tbGrout.Position);
  lblGroutBrightVal.Caption := IntToStr(tbGroutBright.Position);
  // FormCreate: wymiary zdjecia jeszcze nieznane
  if FFullW > 0 then
    lblTiles.Caption := Format(T('Tiles per row: about %s'),
      [IntToStr(Max(1, Round(FFullW * gEffectRefScale /
        MosaicTilePx(FFullW, FFullH, tbSize.Position))))]);
end;

procedure TMosaicDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TMosaicDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoMosaic(FWorkingPreview, tbSize.Position, tbIrreg.Position,
    tbGrout.Position, tbGroutBright.Position);
  pboxPreview.Invalidate;
end;

procedure TMosaicDlg.RefitButtons;
begin
  inherited;
  if (pboxPreview = nil) or (tbSize = nil) then Exit;
  LayoutRowsPreviewRight(Self, pboxPreview, nil,
    [lblSize, lblIrreg, lblGrout, lblGroutBright],
    [tbSize, tbIrreg, tbGrout, tbGroutBright],
    [lblSizeVal, lblIrregVal, lblGroutVal, lblGroutBrightVal],
    btnOK, btnCancel);
  // napis pod suwakami, w wolnym miejscu obok podgladu; przy niskim podgladzie
  // (panorama) przyciski schodza pod napis
  lblTiles.Left := lblGroutBright.Left;
  lblTiles.Top := StackBelow(tbGroutBright, SectionGap);
  btnOK.Top := Max(btnOK.Top, StackBelow(lblTiles, SectionGap));
  btnCancel.Top := btnOK.Top;
  FitToContent(SectionGap, CtrlGap * 3);
  AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3);
end;

procedure TMosaicDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH, TargetW, TargetH: Integer;
  Scale: Double;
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
    TargetW := pboxPreview.ClientWidth;
    TargetH := pboxPreview.ClientHeight;
    Scale := Min(TargetW / SrcW, TargetH / SrcH);
    NewW := Round(SrcW * Scale);
    NewH := Round(SrcH * Scale);
    StretchDraw(Rect((TargetW - NewW) div 2, (TargetH - NewH) div 2,
      (TargetW - NewW) div 2 + NewW, (TargetH - NewH) div 2 + NewH),
      BeforeView(FWorkingPreview, FOriginalPreview));
  end;
end;

end.
