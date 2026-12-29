unit frmMotionBlurDlg;

// Rozmycie ruchu i Wiatr (2026-12-20) - jedno okno, ten sam kod smug
// (uAffineBlur). Rozmycie ruchu: smuga na odcinku w kierunku Kata,
// po rowno w obie strony, jak przy poruszeniu aparatu. Wiatr: smugi od
// przedmiotu w strone wiatru, tylko na tle, gasnace stopniowo (opis przy
// DoWind).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TMotionBlurDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblStatus: TLabel;
    lblAngle: TLabel;
    tbAngle: TTrackBar;
    lblAngleVal: TLabel;
    lblLen: TLabel;
    tbLen: TTrackBar;
    lblLenVal: TLabel;
    lblDensity: TLabel;
    tbDensity: TTrackBar;
    lblDensityVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FWind: Boolean;
    FZoom: TFullZoom;   // podglad 100% (uPreviewFit), tylko Wiatr
    procedure ApplyTo(Bmp: TBitmap);
    procedure ApplyPreview;
    procedure UpdateReadouts;
  public
    procedure RefitButtons; override;
  end;

// Wind = False - Rozmycie ruchu, True - Wiatr
function ShowMotionBlurDlg(Bitmap: TBitmap; Wind: Boolean;
  out ElapsedSec: Double): Boolean;
// Angle 0..359 (0 = w prawo, 90 = do gory), Len 1..100
procedure DoMotionBlur(Bitmap: TBitmap; Angle, Len: Integer);
// Angle - kierunek, w ktory wieje wiatr; Density 1..100. Cancelled (podglad
// w tle) - przerwanie, obraz zostaje wtedy niepelny.
procedure DoWind(Bitmap: TBitmap; Angle, Len, Density: Integer;
  const Cancelled: TFunc<Boolean> = nil);
// najdluzsza smuga (suwak 100) w pikselach dla zdjecia W x H - margines
// wycinka zaznaczenia w fMain
function MotionMaxLenPx(W, H: Integer): Integer;

implementation

uses
  uI18n, uMacros, uEffectScale, uAffineBlur;

{$R *.dfm}

{$Q-}{$R-}   // WindHash: mnozenie Cardinal modulo 2^32

const
  // dlugosc smugi przy suwaku 100: czesc krotszego boku zdjecia
  cMotionLenMax = 0.15;
  cWindLenMax = 0.35;

var
  // ustawienia pamietane do zamkniecia programu, osobno dla obu efektow
  gMBAngle: Integer = 0;
  gMBLen: Integer = 30;
  gWAngle: Integer = 0;
  gWLen: Integer = 40;
  gWDensity: Integer = 50;

function MotionMaxLenPx(W, H: Integer): Integer;
begin
  Result := Ceil(Max(cMotionLenMax, cWindLenMax) * Min(W, H)) + 2;
end;

procedure DoMotionBlur(Bitmap: TBitmap; Angle, Len: Integer);
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  PathBlur(Bitmap, pkLine, EnsureRange(Len, 1, 100) / 100 * cMotionLenMax *
    EffectMinSide(Bitmap.Width, Bitmap.Height), Angle, 0, 0);
end;

type
  PRGBTriple = ^TRGBTriple;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

// Wiatr (v4, 2026-12-20, prototyp tools\tmp\wiatr_proto\wiatr4.py).
// 1. Maska tla: tonacja tla = mediana jasnosci w promieniu cWindBgR krotszego
//    boku (na obrazie pomniejszonym do ok. 64 px na krotszym boku); tlo to
//    piksele blizsze tej tonacji niz cWindMaskT, po otwarciu kwadratem
//    cWindOpenR krotszego boku - male plamki (cien nosa, oko) wypadaja,
//    niebo i ciemne tlo zostaja; na koniec maska zmiekczona 3x3.
// 2. Smugi: obraz przechodzony liniami wzdluz wiatru (krok o caly piksel po
//    osi glownej, po drugiej przesuniecie zaokraglone - kazdy piksel w jednej
//    linii). Smuga startuje na krawedzi A->B (A poza tlem, B w tle, roznica
//    jasnosci > cWindEdgeT) z prawdopodobienstwem 0,75 * gestosc^1,1; ma kolor
//    A i dlugosc = dlugosc z suwaka * los^2; gasnie do zera na koncu
//    ((1 - i/dl)^1,5), kladzie sie z waga maski, konczy sie poza tlem. W trakcie
//    smugi nowa w tej linii nie startuje.
// 3. Zmiana (wynik - oryginal) lekko rozmyta w poprzek osi glownej.
// Losowanie od wspolrzednych zdjecia (EffectOrgX/Y) - przy wietrze poziomym
// i pionowym zaznaczenie wyglada jak cale zdjecie.
const
  cWindEdgeT = 30.0;   // roznica jasnosci (0..255) na krawedzi, od ktorej smuga
  cWindMaskT = 35.0;   // odstep od tonacji tla, do ktorego piksel jest tlem
  cWindBgR = 0.25;     // promien tonacji tla: czesc krotszego boku
  cWindOpenR = 0.03;   // najmniejszy obszar tla: czesc krotszego boku
  cWH1: Cardinal = 2654435761;
  cWH2: Cardinal = 2246822519;
  cWH3: Cardinal = 3266489917;

function WindHash(A, B, Salt: Integer): Double;
var
  X: Cardinal;
begin
  X := Cardinal(A) * cWH1 + Cardinal(B) * cWH2 + Cardinal(Salt) * cWH3;
  X := X xor (X shr 15);
  X := X * cWH2;
  X := X xor (X shr 13);
  X := X * cWH3;
  X := X xor (X shr 16);
  Result := (X and $FFFFFF) / 16777216;
end;

// erozja 1D linii 0/1, okno [X-A, X+B] przyciete do linii
procedure WindErode1D(const Src: TArray<Byte>; var Dst: TArray<Byte>;
  var Run: TArray<Integer>; N, A, B: Integer);
var
  X, S, E: Integer;
begin
  for X := 0 to N - 1 do
    if Src[X] <> 0 then
    begin
      if X > 0 then Run[X] := Run[X - 1] + 1 else Run[X] := 1;
    end
    else
      Run[X] := 0;
  for X := 0 to N - 1 do
  begin
    S := Max(0, X - A);
    E := Min(N - 1, X + B);
    Dst[X] := Ord(Run[E] >= E - S + 1);
  end;
end;

// dylatacja 1D tym samym elementem (okno odbite: [X-B, X+A])
procedure WindDilate1D(const Src: TArray<Byte>; var Dst: TArray<Byte>;
  var Last: TArray<Integer>; N, A, B: Integer);
var
  X, S, E: Integer;
begin
  for X := 0 to N - 1 do
    if Src[X] <> 0 then
      Last[X] := X
    else if X > 0 then
      Last[X] := Last[X - 1]
    else
      Last[X] := -1;
  for X := 0 to N - 1 do
  begin
    S := Max(0, X - B);
    E := Min(N - 1, X + A);
    Dst[X] := Ord(Last[E] >= S);
  end;
end;

// erozja albo dylatacja kwadratem: wiersze, potem kolumny
procedure WindMorph(var M: TArray<Byte>; W, H, A, B: Integer; Dilate: Boolean);
var
  X, Y, L: Integer;
  Src, Dst: TArray<Byte>;
  Tmp: TArray<Integer>;
begin
  L := Max(W, H);
  SetLength(Src, L);
  SetLength(Dst, L);
  SetLength(Tmp, L);
  for Y := 0 to H - 1 do
  begin
    for X := 0 to W - 1 do Src[X] := M[Y * W + X];
    if Dilate then WindDilate1D(Src, Dst, Tmp, W, A, B)
    else WindErode1D(Src, Dst, Tmp, W, A, B);
    for X := 0 to W - 1 do M[Y * W + X] := Dst[X];
  end;
  for X := 0 to W - 1 do
  begin
    for Y := 0 to H - 1 do Src[Y] := M[Y * W + X];
    if Dilate then WindDilate1D(Src, Dst, Tmp, H, A, B)
    else WindErode1D(Src, Dst, Tmp, H, A, B);
    for Y := 0 to H - 1 do M[Y * W + X] := Dst[Y];
  end;
end;

// maska tla 0..1 (opis przy DoWind, punkt 1)
function BuildWindMask(const LumA: TArray<Single>; W, H: Integer;
  MinS: Double; const Cancelled: TFunc<Boolean>): TArray<Single>;
var
  K, SW, SH, X, Y, I, J, X1, Y1, XA, YA, R, Half, Acc, Bin, Cnt, O, A, B,
    DX, DY: Integer;
  Sum, FX, FY, TX, TY, Bg: Double;
  Small, Med, M: TArray<Byte>;
  Hist: array[0..255] of Integer;
begin
  K := Max(1, Trunc(MinS / 64));
  SW := Max(1, W div K);
  SH := Max(1, H div K);
  // pomniejszenie: srednia blokow K x K
  SetLength(Small, SW * SH);
  for J := 0 to SH - 1 do
    for I := 0 to SW - 1 do
    begin
      Sum := 0;
      Cnt := 0;
      for Y := J * K to Min(H, J * K + K) - 1 do
        for X := I * K to Min(W, I * K + K) - 1 do
        begin
          Sum := Sum + LumA[Y * W + X];
          Inc(Cnt);
        end;
      if Cnt > 0 then
        Small[J * SW + I] := EnsureRange(Round(Sum / Cnt), 0, 255);
    end;
  // mediana w kwadracie (2R+1)^2, krawedzie powielone
  R := Max(1, Round(MinS * cWindBgR / K));
  Half := Sqr(2 * R + 1) div 2;
  SetLength(Med, SW * SH);
  for J := 0 to SH - 1 do
    for I := 0 to SW - 1 do
    begin
      FillChar(Hist, SizeOf(Hist), 0);
      for DY := -R to R do
      begin
        YA := EnsureRange(J + DY, 0, SH - 1) * SW;
        for DX := -R to R do
          Inc(Hist[Small[YA + EnsureRange(I + DX, 0, SW - 1)]]);
      end;
      Acc := 0;
      Bin := 0;
      while Acc + Hist[Bin] <= Half do
      begin
        Inc(Acc, Hist[Bin]);
        Inc(Bin);
      end;
      Med[J * SW + I] := Bin;
    end;
  if Assigned(Cancelled) and Cancelled() then Exit;
  // powiekszenie dwuliniowe i progowanie
  SetLength(M, W * H);
  for Y := 0 to H - 1 do
  begin
    FY := EnsureRange((Y + 0.5) * SH / H - 0.5, 0.0, SH - 1.0);
    YA := Trunc(FY);
    Y1 := Min(YA + 1, SH - 1);
    TY := FY - YA;
    for X := 0 to W - 1 do
    begin
      FX := EnsureRange((X + 0.5) * SW / W - 0.5, 0.0, SW - 1.0);
      XA := Trunc(FX);
      X1 := Min(XA + 1, SW - 1);
      TX := FX - XA;
      Bg := (Med[YA * SW + XA] * (1 - TX) + Med[YA * SW + X1] * TX) * (1 - TY) +
        (Med[Y1 * SW + XA] * (1 - TX) + Med[Y1 * SW + X1] * TX) * TY;
      M[Y * W + X] := Ord(Abs(LumA[Y * W + X] - Bg) < cWindMaskT);
    end;
  end;
  if Assigned(Cancelled) and Cancelled() then Exit;
  // otwarcie: male plamki tla wypadaja
  O := Max(1, Round(MinS * cWindOpenR));
  if O > 1 then
  begin
    A := O div 2;
    B := O - 1 - A;
    WindMorph(M, W, H, A, B, False);
    if Assigned(Cancelled) and Cancelled() then Exit;
    WindMorph(M, W, H, A, B, True);
  end;
  if Assigned(Cancelled) and Cancelled() then Exit;
  // zmiekczenie 3x3
  SetLength(Result, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      Cnt := 0;
      for DY := -1 to 1 do
      begin
        YA := EnsureRange(Y + DY, 0, H - 1) * W;
        for DX := -1 to 1 do
          Inc(Cnt, M[YA + EnsureRange(X + DX, 0, W - 1)]);
      end;
      Result[Y * W + X] := Cnt / 9;
    end;
end;

// zmiane (wynik - oryginal) rozmyc gaussem wzdluz kolumn (Vertical) albo
// wierszy; pomijane miejsca bez zmian w promieniu
procedure WindSoften(const Rows: array of PRGBTripleArray; const Orig: TBytes;
  W, H: Integer; Vertical: Boolean; Sigma: Double;
  const Cancelled: TFunc<Boolean>);
var
  R, LineLen, LineCount, L, K, D, Q, X, Y: Integer;
  SumW, SR, SG, SB: Double;
  Kern: TArray<Double>;
  DR, DG, DB, Cnt: TArray<Integer>;
  Px: ^TRGBTriple;
  P: PByte;
begin
  R := Max(1, Ceil(3 * Sigma));
  SetLength(Kern, 2 * R + 1);
  SumW := 0;
  for D := -R to R do
  begin
    Kern[D + R] := Exp(-Sqr(D) / (2 * Sqr(Sigma)));
    SumW := SumW + Kern[D + R];
  end;
  for D := 0 to 2 * R do
    Kern[D] := Kern[D] / SumW;
  if Vertical then
  begin
    LineLen := H; LineCount := W;
  end
  else
  begin
    LineLen := W; LineCount := H;
  end;
  SetLength(DR, LineLen);
  SetLength(DG, LineLen);
  SetLength(DB, LineLen);
  SetLength(Cnt, LineLen + 1);
  for L := 0 to LineCount - 1 do
  begin
    if Assigned(Cancelled) and Cancelled() then Exit;
    Cnt[0] := 0;
    for K := 0 to LineLen - 1 do
    begin
      if Vertical then
      begin
        X := L; Y := K;
      end
      else
      begin
        X := K; Y := L;
      end;
      Px := @Rows[Y][X];
      P := @Orig[(Y * W + X) * 3];
      DB[K] := Px.B - P[0];
      DG[K] := Px.G - P[1];
      DR[K] := Px.R - P[2];
      Cnt[K + 1] := Cnt[K] + Ord((DR[K] <> 0) or (DG[K] <> 0) or (DB[K] <> 0));
    end;
    if Cnt[LineLen] = 0 then Continue;
    for K := 0 to LineLen - 1 do
    begin
      if Cnt[Min(LineLen, K + R + 1)] - Cnt[Max(0, K - R)] = 0 then Continue;
      SR := 0; SG := 0; SB := 0;
      for D := -R to R do
      begin
        Q := K + D;
        if Q < 0 then Q := -Q - 1;
        if Q >= LineLen then Q := 2 * LineLen - Q - 1;
        Q := EnsureRange(Q, 0, LineLen - 1);
        SR := SR + Kern[D + R] * DR[Q];
        SG := SG + Kern[D + R] * DG[Q];
        SB := SB + Kern[D + R] * DB[Q];
      end;
      if Vertical then
      begin
        X := L; Y := K;
      end
      else
      begin
        X := K; Y := L;
      end;
      Px := @Rows[Y][X];
      P := @Orig[(Y * W + X) * 3];
      Px.B := EnsureRange(Round(P[0] + SB), 0, 255);
      Px.G := EnsureRange(Round(P[1] + SG), 0, 255);
      Px.R := EnsureRange(Round(P[2] + SR), 0, 255);
    end;
  end;
end;

procedure DoWind(Bitmap: TBitmap; Angle, Len, Density: Integer;
  const Cancelled: TFunc<Boolean>);
var
  W, H, NMaj, NMin, SM, M0, I, J, J0, J1, N, KMin, KMax, NL, X, Y, Idx,
    OffMin, OffMax, OrgMaj, OrgMin, PosG, LineG, Stride: Integer;
  MajorX: Boolean;
  UX, UY, UMaj, UMin, Slope, MinS, LenPx, Prob, YC, MC, CR, CG, CB, T, Wt,
    RR: Double;
  Offs: TArray<Integer>;
  Alive, Act: TArray<Boolean>;
  PR, PG, PB, PY, PM, SR, SG, SB, SLen, SI: TArray<Double>;
  Orig: TBytes;
  LumA, MaskA: TArray<Single>;
  Rows: array of PRGBTripleArray;
  Px: ^TRGBTriple;
  P: PByte;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bitmap.ScanLine[Y];
  Stride := W * 3;
  SetLength(Orig, Stride * H);
  for Y := 0 to H - 1 do
    Move(Rows[Y]^, Orig[Y * Stride], Stride);
  SetLength(LumA, W * H);
  for Idx := 0 to W * H - 1 do
  begin
    P := @Orig[Idx * 3];
    LumA[Idx] := P[2] * 0.299 + P[1] * 0.587 + P[0] * 0.114;
  end;
  MinS := EffectMinSide(W, H);
  LenPx := EnsureRange(Len, 1, 100) / 100 * cWindLenMax * MinS;
  Prob := 0.75 * Power(EnsureRange(Density, 1, 100) / 100, 1.1);
  MaskA := BuildWindMask(LumA, W, H, MinS, Cancelled);
  if Assigned(Cancelled) and Cancelled() then Exit;
  // kierunek wiatru w pikselach, os Y w dol: 0 = w prawo, 90 = do gory
  UX := Cos(DegToRad(Angle));
  UY := -Sin(DegToRad(Angle));
  MajorX := Abs(UX) >= Abs(UY);
  if MajorX then
  begin
    NMaj := W; NMin := H; UMaj := UX; UMin := UY;
    OrgMaj := EffectOrgX(W); OrgMin := EffectOrgY(H);
  end
  else
  begin
    NMaj := H; NMin := W; UMaj := UY; UMin := UX;
    OrgMaj := EffectOrgY(H); OrgMin := EffectOrgX(W);
  end;
  if UMaj > 0 then SM := 1 else SM := -1;
  if SM > 0 then M0 := 0 else M0 := NMaj - 1;
  Slope := UMin / Abs(UMaj);
  SetLength(Offs, NMaj);
  OffMin := 0;
  OffMax := 0;
  for I := 0 to NMaj - 1 do
  begin
    Offs[I] := Round(I * Slope);
    OffMin := Min(OffMin, Offs[I]);
    OffMax := Max(OffMax, Offs[I]);
  end;
  KMin := -OffMax - 1;
  KMax := NMin - 1 - OffMin + 1;
  NL := KMax - KMin + 1;
  SetLength(Alive, NL);   // False
  SetLength(Act, NL);     // False
  SetLength(PR, NL);
  SetLength(PG, NL);
  SetLength(PB, NL);
  SetLength(PY, NL);
  SetLength(PM, NL);
  SetLength(SR, NL);
  SetLength(SG, NL);
  SetLength(SB, NL);
  SetLength(SLen, NL);
  SetLength(SI, NL);

  for I := 0 to NMaj - 1 do
  begin
    if Assigned(Cancelled) and Cancelled() then Exit;
    // linie J, ktore w tym kroku leza w obrazie: 0 <= KMin + J + Offs[I] < NMin
    J0 := Max(0, -Offs[I] - KMin);
    J1 := Min(NL - 1, NMin - 1 - Offs[I] - KMin);
    PosG := M0 + I * SM + OrgMaj;
    for J := J0 to J1 do
    begin
      N := KMin + J + Offs[I];
      if MajorX then
      begin
        X := M0 + I * SM; Y := N;
      end
      else
      begin
        X := N; Y := M0 + I * SM;
      end;
      Idx := Y * W + X;
      P := @Orig[Idx * 3];
      CB := P[0]; CG := P[1]; CR := P[2];
      YC := LumA[Idx];
      MC := MaskA[Idx];
      // nowa smuga: poprzedni piksel (A) poza tlem, biezacy (B) w tle
      if Alive[J] and not Act[J] and (PM[J] < 0.5) and (MC >= 0.5) and
        (Abs(PY[J] - YC) > cWindEdgeT) then
      begin
        LineG := KMin + J + OrgMin + 1000000;
        if WindHash(LineG, PosG, 1) < Prob then
        begin
          RR := WindHash(LineG, PosG, 2);
          SLen[J] := Max(2.0, LenPx * RR * RR);
          SI[J] := 0;
          SR[J] := PR[J]; SG[J] := PG[J]; SB[J] := PB[J];
          Act[J] := True;
        end;
      end;
      if Act[J] then
      begin
        SI[J] := SI[J] + 1;
        T := SI[J] / SLen[J];
        if (T >= 1) or (MC < 0.5) then
          Act[J] := False
        else
        begin
          Wt := (1 - T) * Sqrt(1 - T) * MC;
          Px := @Rows[Y][X];
          Px.R := EnsureRange(Round(CR + (SR[J] - CR) * Wt), 0, 255);
          Px.G := EnsureRange(Round(CG + (SG[J] - CG) * Wt), 0, 255);
          Px.B := EnsureRange(Round(CB + (SB[J] - CB) * Wt), 0, 255);
        end;
      end;
      PR[J] := CR; PG[J] := CG; PB[J] := CB;
      PY[J] := YC;
      PM[J] := MC;
      Alive[J] := True;
    end;
  end;
  WindSoften(Rows, Orig, W, H, MajorX, Max(0.6, MinS / 900), Cancelled);
end;

function ShowMotionBlurDlg(Bitmap: TBitmap; Wind: Boolean;
  out ElapsedSec: Double): Boolean;
var
  Dlg: TMotionBlurDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TMotionBlurDlg.Create(Application);
  try
    Dlg.FWind := Wind;
    if Wind then
    begin
      Dlg.Caption := T('Wind');
      Dlg.tbAngle.Position := gWAngle;
      Dlg.tbLen.Position := gWLen;
      Dlg.tbDensity.Position := gWDensity;
    end
    else
    begin
      Dlg.Caption := T('Motion blur');
      Dlg.tbAngle.Position := gMBAngle;
      Dlg.tbLen.Position := gMBLen;
      Dlg.tbDensity.Visible := False;
      Dlg.pboxZoom.Visible := False;
      Dlg.chkZoom2.Visible := False;
      Dlg.lblStatus.Visible := False;
    end;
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

    if Wind then
    begin
      // polozenie wszystkiego liczy RefitButtons (LayoutDualPreview)
      Dlg.pboxPreview.Width := pw;
      Dlg.pboxPreview.Height := ph;
      Dlg.DoubleBuffered := True;
      HookPreviewThrottle(Dlg, Dlg.pboxPreview);
      Dlg.FZoom := TFullZoom.Create(Dlg, Dlg.pboxPreview, Dlg.pboxZoom,
        Dlg.chkZoom2, Bitmap, Dlg.lblStatus, T('Processing...'));
    end
    else
      FitPreviewToDialog(Dlg, Dlg.pboxPreview, pw, ph);
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      if Dlg.FZoom <> nil then
        Dlg.FZoom.Stop;
      SW := TStopwatch.StartNew;
      Dlg.ApplyTo(Bitmap);
      if Wind then
      begin
        gWAngle := Dlg.tbAngle.Position;
        gWLen := Dlg.tbLen.Position;
        gWDensity := Dlg.tbDensity.Position;
        gMacroPending.Code := 'WIND';
        gMacroPending.Params := Format('%d|%d|%d', [gWAngle, gWLen, gWDensity]);
      end
      else
      begin
        gMBAngle := Dlg.tbAngle.Position;
        gMBLen := Dlg.tbLen.Position;
        gMacroPending.Code := 'MOTIONBLUR';
        gMacroPending.Params := Format('%d|%d', [gMBAngle, gMBLen]);
      end;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TMotionBlurDlg }

procedure TMotionBlurDlg.FormCreate(Sender: TObject);
begin
  tbAngle.Min := 0;
  tbAngle.Max := 359;
  tbLen.Min := 1;
  tbLen.Max := 100;
  tbDensity.Min := 1;
  tbDensity.Max := 100;
end;

procedure TMotionBlurDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TMotionBlurDlg.UpdateReadouts;
begin
  lblAngleVal.Caption := IntToStr(tbAngle.Position);
  lblLenVal.Caption := IntToStr(tbLen.Position);
  lblDensityVal.Caption := IntToStr(tbDensity.Position);
end;

procedure TMotionBlurDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TMotionBlurDlg.ApplyTo(Bmp: TBitmap);
begin
  if FWind then
    DoWind(Bmp, tbAngle.Position, tbLen.Position, tbDensity.Position)
  else
    DoMotionBlur(Bmp, tbAngle.Position, tbLen.Position);
end;

procedure TMotionBlurDlg.ApplyPreview;
var
  A, L, D: Integer;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  ApplyTo(FWorkingPreview);
  pboxPreview.Invalidate;
  if FZoom = nil then Exit;
  A := tbAngle.Position;
  L := tbLen.Position;
  D := tbDensity.Position;
  FZoom.Recalc(
    procedure(Work: TBitmap; const Cancelled: TFunc<Boolean>)
    begin
      DoWind(Work, A, L, D, Cancelled);
    end);
end;

procedure TMotionBlurDlg.RefitButtons;
begin
  inherited;
  if (pboxPreview = nil) or (tbAngle = nil) then Exit;
  if FZoom <> nil then
  begin
    LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
      [lblAngle, lblLen, lblDensity],
      [tbAngle, tbLen, tbDensity],
      [lblAngleVal, lblLenVal, lblDensityVal],
      btnOK, btnCancel, [DualCell(nil, lblStatus)], 0);
    Exit;
  end;
  LayoutRowsPreviewRight(Self, pboxPreview, nil,
    [lblAngle, lblLen, lblDensity],
    [tbAngle, tbLen, tbDensity],
    [lblAngleVal, lblLenVal, lblDensityVal],
    btnOK, btnCancel);
end;

procedure TMotionBlurDlg.pboxPreviewPaint(Sender: TObject);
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
  if FZoom <> nil then
    FZoom.DrawFrame;
end;

end.
