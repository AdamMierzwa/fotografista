unit frmClarityDlg;

// Przejrzystosc (2026-12-21, lokalny kontrast, Clarity): wieloskalowa, szybki
// lokalny filtr Laplace'a (2026-12-22, kod wg Neona) - wzmacnia srednie i
// duze struktury (cegly, bryla) bardziej niz drobny szczegol, a skoki
// jasnosci wieksze od progu (budynek na tle nieba) zostawia. Tylko w
// poltonach (waga 1 - ((L - 127,5) / 127,5)^4), czern i biel zostaja.
// Wczesniej: rozmycie Gaussa (dzialalo jak Wyostrzenie, autor) i
// jednoskalowy filtr prowadzony (za slaby, przegrywal z Wyostrzeniem).
// Sila ujemna wygladza fakture, kontury zostaja. Kanaly R, G, B mnozone
// przez ten sam wspolczynnik - odcien i nasycenie bez zmian. Promien
// w promilach krotszego boku calego zdjecia (EffectMinSide), wiec podglad,
// wycinek i pelny obraz wygladaja tak samo.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TClarityDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblStrength: TLabel;
    tbStrength: TTrackBar;
    lblStrengthVal: TLabel;
    lblRadius: TLabel;
    tbRadius: TTrackBar;
    lblRadiusVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    procedure ApplyPreview;
    procedure UpdateReadouts;
  public
    procedure RefitButtons; override;
  end;

const
  // promien w promilach krotszego boku: 1-8% (Neon: ponizej 1% to juz
  // wyostrzanie, powyzej 8% kontrast globalny)
  cClarityRadiusMin = 10;
  cClarityRadiusMax = 80;

function ShowClarityDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Strength -100..100 (0 = bez zmian); RadiusPermil 10..80 (1-8% krotszego boku)
procedure DoClarity(Bitmap: TBitmap; Strength, RadiusPermil: Integer);
function ClarityStrengthText(Strength: Integer): string;
function ClarityRadiusText(RadiusPermil: Integer): string;

implementation

uses
  System.Threading, uI18n, uMacros, uEffectScale;

{$R *.dfm}

var
  // ustawienia pamietane do zamkniecia programu
  // od 2.1 na start +40: przy zerze samo OK nic nie robilo (autor)
  gClStrength: Integer = 40;
  gClRadius: Integer = 30;

function ClarityStrengthText(Strength: Integer): string;
begin
  if Strength > 0 then
    Result := '+' + IntToStr(Strength)
  else
    Result := IntToStr(Strength);
end;

function ClarityRadiusText(RadiusPermil: Integer): string;
begin
  Result := FormatFloat('0.0', RadiusPermil / 10) + '%';
end;

// Kod wg Neona (2026-12-22): szybki lokalny filtr Laplace'a (Aubry, Paris,
// Hasinoff, Kautz, Durand 2014). Zmiany tylko pod kompilacje: parametry var
// i zmienna petli L nie moga byc uzyte w procedurze anonimowej (E2555,
// E1019), wiec tablice kopiowane do zmiennych lokalnych (te same dane).
type
  TFloatLevel = record
    W, H: Integer;
    Data: TArray<Single>;
  end;
  TFloatPyramid = TArray<TFloatLevel>;

// 5-punktowe rozmycie Gaussa [1, 4, 6, 4, 1] / 16, krawedzie powielone.
procedure Blur5(const Src: TArray<Single>; var Dst, Tmp: TArray<Single>;
  W, H: Integer);
var
  LSrc, LDst, LTmp: TArray<Single>;
begin
  LSrc := Src;
  LDst := Dst;
  LTmp := Tmp;
  // Przebieg poziomy: Src -> Tmp
  TParallel.For(0, H - 1,
    procedure(Y: Integer)
    var
      X, Base, Xm2, Xm1, Xp1, Xp2: Integer;
    begin
      Base := Y * W;
      for X := 0 to W - 1 do
      begin
        Xm2 := Max(0, X - 2);
        Xm1 := Max(0, X - 1);
        Xp1 := Min(W - 1, X + 1);
        Xp2 := Min(W - 1, X + 2);
        LTmp[Base + X] := (LSrc[Base + Xm2] + 4.0 * LSrc[Base + Xm1] +
          6.0 * LSrc[Base + X] + 4.0 * LSrc[Base + Xp1] +
          LSrc[Base + Xp2]) * 0.0625;
      end;
    end);

  // Przebieg pionowy: Tmp -> Dst
  TParallel.For(0, H - 1,
    procedure(Y: Integer)
    var
      X, Base, Bm2, Bm1, Bp1, Bp2: Integer;
    begin
      Base := Y * W;
      Bm2 := Max(0, Y - 2) * W;
      Bm1 := Max(0, Y - 1) * W;
      Bp1 := Min(H - 1, Y + 1) * W;
      Bp2 := Min(H - 1, Y + 2) * W;
      for X := 0 to W - 1 do
        LDst[Base + X] := (LTmp[Bm2 + X] + 4.0 * LTmp[Bm1 + X] +
          6.0 * LTmp[Base + X] + 4.0 * LTmp[Bp1 + X] +
          LTmp[Bp2 + X]) * 0.0625;
    end);
end;

// Zmniejszenie o polowe po rozmyciu 5-punktowym (odpowiednik blur(a)[::2, ::2]).
procedure Downsample(const Src: TFloatLevel; var Dst: TFloatLevel;
  var BlurBuf, Tmp: TArray<Single>);
var
  DW, DH, SW: Integer;
  LBlur, LDst: TArray<Single>;
begin
  Blur5(Src.Data, BlurBuf, Tmp, Src.W, Src.H);
  DW := Dst.W;
  DH := Dst.H;
  SW := Src.W;
  LBlur := BlurBuf;
  LDst := Dst.Data;
  TParallel.For(0, DH - 1,
    procedure(Y: Integer)
    var
      X, SrcBase, DstBase: Integer;
    begin
      SrcBase := (Y * 2) * SW;
      DstBase := Y * DW;
      for X := 0 to DW - 1 do
        LDst[DstBase + X] := LBlur[SrcBase + X * 2];
    end);
end;

// Odwrotnosc sumy wag jadra [1, 4, 6, 4, 1] / 16, ktore przy powiekszaniu
// trafiaja na prawdziwe probki (indeksy parzyste), dla kazdej pozycji 0..N-1.
// W srodku zawsze 2. Przy brzegu powielanie krawedzi zmienia sume (1,5 raza
// za duzo na poczatku, 0,5 na koncu przy parzystym N) i bez tej poprawki
// zostawal pasek o zlej jasnosci wzdluz krawedzi zdjecia (blad w 2.0).
function UpsampleNorm(N: Integer): TArray<Single>;
const
  cKernel: array[-2..2] of Integer = (1, 4, 6, 4, 1);
var
  I, K, Sum: Integer;
begin
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    Sum := 0;
    for K := -2 to 2 do
      if not Odd(EnsureRange(I + K, 0, N - 1)) then
        Inc(Sum, cKernel[K]);
    Result[I] := 16.0 / Sum;
  end;
end;

// Powiekszenie 2x z wstawieniem zer i rozmyciem 5-punktowym, z wyrownaniem
// wag przy brzegach (UpsampleNorm; w srodku obrazu mnoznik 2 x 2 = 4).
procedure Upsample(const Src: TFloatLevel; var Dst: TFloatLevel;
  var ZeroBuf, Tmp: TArray<Single>);
var
  DW, DH, SW, SH: Integer;
  LZero, LSrc, LDst, NormX, NormY: TArray<Single>;
begin
  DW := Dst.W;
  DH := Dst.H;
  SW := Src.W;
  SH := Src.H;
  FillChar(ZeroBuf[0], DW * DH * SizeOf(Single), 0);
  LZero := ZeroBuf;
  LSrc := Src.Data;
  TParallel.For(0, SH - 1,
    procedure(Y: Integer)
    var
      X, SrcBase, DstBase: Integer;
    begin
      SrcBase := Y * SW;
      DstBase := (Y * 2) * DW;
      for X := 0 to SW - 1 do
        LZero[DstBase + X * 2] := LSrc[SrcBase + X];
    end);
  Blur5(ZeroBuf, Dst.Data, Tmp, DW, DH);
  LDst := Dst.Data;
  NormX := UpsampleNorm(DW);
  NormY := UpsampleNorm(DH);
  TParallel.For(0, DH - 1,
    procedure(Y: Integer)
    var
      X, Base: Integer;
      NY: Single;
    begin
      Base := Y * DW;
      NY := NormY[Y];
      for X := 0 to DW - 1 do
        LDst[Base + X] := LDst[Base + X] * NormX[X] * NY;
    end);
end;

procedure AllocPyramid(var Pyr: TFloatPyramid; W, H, NLev: Integer);
var
  L, LW, LH: Integer;
begin
  SetLength(Pyr, NLev);
  LW := W;
  LH := H;
  for L := 0 to NLev - 1 do
  begin
    Pyr[L].W := LW;
    Pyr[L].H := LH;
    SetLength(Pyr[L].Data, LW * LH);
    LW := (LW + 1) div 2;
    LH := (LH + 1) div 2;
  end;
end;

procedure DoClarity(Bitmap: TBitmap; Strength, RadiusPermil: Integer);
const
  // Szybki lokalny filtr Laplace'a (Aubry et al. 2014).
  // cSigmaR = 0.12 lepiej odcina mocne krawedzie (budynek-niebo) niz 0.15;
  // cGainPos = 2.1 miesci sie ponizej progu odwracania gradientu (~2.24).
  cNumLevels = 12;
  cSigmaR    = 0.12;
  cGainPos   = 2.1;
  cGainNeg   = 0.8;
  // oslona cieni przy przyciemnianiu (Neon 2026-12-22, uwaga autora:
  // sciemnialy cegly w luku nad oknem); 160 = cegly jeszcze lzejsze
  cShadowProtL = 140.0;
var
  W, H, X, Y, L, J, NLev, FirstLev, MaxLev, Count: Integer;
  Rad, S, Alpha, Inv2Sr2, Step, GVal, InvStep: Single;
  G, Acc, WorkG: TFloatPyramid;
  BufA, BufB, Tmp: TArray<Single>;
  UpLvl: TFloatLevel;
  Row: PRGBTriple;
  L0, Wt, U, DL, MeanDL, SumDL, SumWt: Double;
  Scale, ScaleMax, Add: Double;
  R, Gr, B, MaxC: Integer;
  G0, Work0, GLev, WorkLev, AccLev, UpData: TArray<Single>;
  LevW: Integer;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  Strength := EnsureRange(Strength, -100, 100);
  if (W < 4) or (H < 4) or (Strength = 0) then Exit;
  Bitmap.PixelFormat := pf24bit;

  // Liczba poziomow piramidy z promienia (skalowana z pelnego obrazu)
  Rad := EnsureRange(RadiusPermil, cClarityRadiusMin, cClarityRadiusMax) /
    1000.0 * EffectMinSide(W, H);
  // Ograniczenie do rozmiaru biezacej bitmapy (najwyzszy poziom min. 2 px)
  MaxLev := 1;
  Count := Min(W, H);
  while (Count > 2) and (MaxLev < 12) do
  begin
    Count := (Count + 1) div 2;
    Inc(MaxLev);
  end;
  NLev := EnsureRange(Ceil(Log2(Max(Rad, 4.0))) + 1, 3, MaxLev);

  // Na pelnym zdjeciu pomijamy poziom 0 (1-2 px: szum i domena Wyostrzenia).
  // Na malym podgladzie (< 600 px) poziom 0 odpowiada juz detalom srednim.
  if Min(W, H) >= 600 then
    FirstLev := 1
  else
    FirstLev := 0;
  if FirstLev >= NLev - 1 then
    FirstLev := 0;

  AllocPyramid(G, W, H, NLev);
  AllocPyramid(Acc, W, H, NLev);
  AllocPyramid(WorkG, W, H, NLev);
  SetLength(BufA, W * H);
  SetLength(BufB, W * H);
  SetLength(Tmp, W * H);

  // 1. Luminancja [0..1] do G[0]
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      G[0].Data[Y * W + X] :=
        (Row.rgbtRed * 77 + Row.rgbtGreen * 150 + Row.rgbtBlue * 29) / 65280.0;
      Inc(Row);
    end;
  end;

  // 2. Piramida Gaussa oryginalu
  for L := 0 to NLev - 2 do
    Downsample(G[L], G[L + 1], BufA, Tmp);

  // 3. Poziomy niezmieniane (ponizej FirstLev oraz najgrubszy residual)
  for L := 0 to FirstLev - 1 do
  begin
    UpLvl.W := G[L].W;
    UpLvl.H := G[L].H;
    UpLvl.Data := BufB;
    Upsample(G[L + 1], UpLvl, BufA, Tmp);
    Count := G[L].W * G[L].H;
    for X := 0 to Count - 1 do
      Acc[L].Data[X] := G[L].Data[X] - UpLvl.Data[X];
  end;
  Move(G[NLev - 1].Data[0], Acc[NLev - 1].Data[0],
    Length(G[NLev - 1].Data) * SizeOf(Single));

  // 4. Szybki lokalny filtr Laplace'a (interpolacja po cNumLevels poziomach)
  S := Strength / 100.0;
  if S > 0 then
    Alpha := cGainPos * S
  else
    Alpha := cGainNeg * S;
  Inv2Sr2 := 1.0 / (2.0 * cSigmaR * cSigmaR);
  Step := 1.0 / (cNumLevels - 1);
  InvStep := 1.0 / Step;
  G0 := G[0].Data;
  Work0 := WorkG[0].Data;

  for J := 0 to cNumLevels - 1 do
  begin
    GVal := J * Step;

    // Remap G[0] -> WorkG[0]
    TParallel.For(0, H - 1,
      procedure(RowY: Integer)
      var
        ColX, Idx: Integer;
        D: Single;
      begin
        Idx := RowY * W;
        for ColX := 0 to W - 1 do
        begin
          D := G0[Idx + ColX] - GVal;
          Work0[Idx + ColX] := GVal +
            D * (1.0 + Alpha * Exp(-D * D * Inv2Sr2));
        end;
      end);

    // Piramida Gaussa po remapie
    for L := 0 to NLev - 2 do
      Downsample(WorkG[L], WorkG[L + 1], BufA, Tmp);

    // Akumulacja poziomow Laplace'a z waga trojkatna wokol G[L]
    for L := FirstLev to NLev - 2 do
    begin
      UpLvl.W := WorkG[L].W;
      UpLvl.H := WorkG[L].H;
      UpLvl.Data := BufB;
      Upsample(WorkG[L + 1], UpLvl, BufA, Tmp);

      GLev := G[L].Data;
      WorkLev := WorkG[L].Data;
      AccLev := Acc[L].Data;
      UpData := UpLvl.Data;
      LevW := WorkG[L].W;
      TParallel.For(0, WorkG[L].H - 1,
        procedure(RowY: Integer)
        var
          ColX, Idx: Integer;
          Weight, LapVal: Single;
        begin
          Idx := RowY * LevW;
          for ColX := 0 to LevW - 1 do
          begin
            Weight := 1.0 - Abs(GLev[Idx + ColX] - GVal) * InvStep;
            if Weight > 0.0 then
            begin
              LapVal := WorkLev[Idx + ColX] - UpData[Idx + ColX];
              AccLev[Idx + ColX] := AccLev[Idx + ColX] + Weight * LapVal;
            end;
          end;
        end);
    end;
  end;

  // 5. Rekonstrukcja piramidy (od gory w dol, wynik koncowy w Acc[0])
  for L := NLev - 2 downto 0 do
  begin
    UpLvl.W := Acc[L].W;
    UpLvl.H := Acc[L].H;
    UpLvl.Data := BufB;
    Upsample(Acc[L + 1], UpLvl, BufA, Tmp);
    Count := Acc[L].W * Acc[L].H;
    for X := 0 to Count - 1 do
      Acc[L].Data[X] := Acc[L].Data[X] + UpLvl.Data[X];
  end;

  // 6. Korekta sredniej jasnosci (usuwa dryf +3..4 przy mocnych ustawieniach)
  SumDL := 0.0;
  SumWt := 0.0;
  Count := W * H;
  for X := 0 to Count - 1 do
  begin
    L0 := G[0].Data[X] * 255.0;
    U := Sqr((L0 - 127.5) / 127.5);
    Wt := 1.0 - U * U;
    if (L0 >= 1.0) and (Wt > 0.0) then
    begin
      SumDL := SumDL + (Acc[0].Data[X] - G[0].Data[X]) * 255.0 * Wt;
      SumWt := SumWt + Wt;
    end;
  end;
  if SumWt > 0.0 then
    MeanDL := SumDL / SumWt
  else
    MeanDL := 0.0;

  // 7. Zastosowanie zmiany jasnosci do RGB (mnozenie kanalow + ochrona 255)
  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      R := Row.rgbtRed;
      Gr := Row.rgbtGreen;
      B := Row.rgbtBlue;
      L0 := G[0].Data[Y * W + X] * 255.0;
      U := Sqr((L0 - 127.5) / 127.5);
      Wt := 1.0 - U * U;
      if (L0 >= 1.0) and (Wt > 0.0) then
      begin
        DL := ((Acc[0].Data[Y * W + X] - G[0].Data[Y * W + X]) * 255.0 -
          MeanDL) * Wt;
        // Oslona cieni przy przyciemnianiu (dodatnia sila): ciemne fragmenty
        // faktury nie "brudnieja", a jasna czesc bryly zostaje w pelnej sile.
        if (Strength > 0) and (DL < 0.0) then
          DL := DL * EnsureRange(L0 / cShadowProtL, 0.15, 1.0);
        if Abs(DL) >= 0.5 then
        begin
          Scale := EnsureRange((L0 + DL) / L0, 0.2, 4.0);
          MaxC := Max(R, Max(Gr, B));
          if (Scale > 1.0) and (MaxC * Scale > 255.0) then
          begin
            ScaleMax := 255.0 / MaxC;
            Add := ((L0 + DL) - L0 * ScaleMax) * 0.5;
            Row.rgbtRed := EnsureRange(Round(R * ScaleMax + Add), 0, 255);
            Row.rgbtGreen := EnsureRange(Round(Gr * ScaleMax + Add), 0, 255);
            Row.rgbtBlue := EnsureRange(Round(B * ScaleMax + Add), 0, 255);
          end
          else
          begin
            Row.rgbtRed := EnsureRange(Round(R * Scale), 0, 255);
            Row.rgbtGreen := EnsureRange(Round(Gr * Scale), 0, 255);
            Row.rgbtBlue := EnsureRange(Round(B * Scale), 0, 255);
          end;
        end;
      end;
      Inc(Row);
    end;
  end;
end;

function ShowClarityDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TClarityDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TClarityDlg.Create(Application);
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
      gClStrength := Dlg.tbStrength.Position;
      gClRadius := Dlg.tbRadius.Position;
      SW := TStopwatch.StartNew;
      DoClarity(Bitmap, gClStrength, gClRadius);
      gMacroPending.Code := 'CLARITY';
      gMacroPending.Params := Format('%d|%d', [gClStrength, gClRadius]);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TClarityDlg }

procedure TClarityDlg.FormCreate(Sender: TObject);
begin
  tbStrength.Min := -100;
  tbStrength.Max := 100;
  tbStrength.Position := gClStrength;
  tbRadius.Min := cClarityRadiusMin;
  tbRadius.Max := cClarityRadiusMax;
  tbRadius.Position := gClRadius;
  UpdateReadouts;
end;

procedure TClarityDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TClarityDlg.UpdateReadouts;
begin
  lblStrengthVal.Caption := ClarityStrengthText(tbStrength.Position);
  lblRadiusVal.Caption := ClarityRadiusText(tbRadius.Position);
end;

procedure TClarityDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TClarityDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  DoClarity(FWorkingPreview, tbStrength.Position, tbRadius.Position);
  pboxPreview.Invalidate;
end;

procedure TClarityDlg.RefitButtons;
begin
  inherited;
  if pboxPreview = nil then Exit;
  LayoutSlidersPreviewRight(Self, pboxPreview,
    [lblStrength, lblRadius],
    [tbStrength, tbRadius],
    [lblStrengthVal, lblRadiusVal],
    btnOK, btnCancel);
end;

procedure TClarityDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH, NewW, NewH: Integer;
  Scale: Double;
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if FWorkingPreview = nil then Exit;
    // poza zaznaczeniem oryginal (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    SrcW := FWorkingPreview.Width;
    SrcH := FWorkingPreview.Height;
    if (SrcW = 0) or (SrcH = 0) then Exit;
    Scale := Min(pboxPreview.ClientWidth / SrcW, pboxPreview.ClientHeight / SrcH);
    NewW := Round(SrcW * Scale);
    NewH := Round(SrcH * Scale);
    R := Rect((pboxPreview.ClientWidth - NewW) div 2,
      (pboxPreview.ClientHeight - NewH) div 2,
      (pboxPreview.ClientWidth - NewW) div 2 + NewW,
      (pboxPreview.ClientHeight - NewH) div 2 + NewH);
    StretchDraw(R, BeforeView(FWorkingPreview, FOriginalPreview));
  end;
end;

end.
