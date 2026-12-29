unit frmStarDlg;

// Filtr gwiazdkowy (2026-12-20, PhotoImpact 12 s. 101): promienie rozchodza
// sie od jasnych punktow - latarni, odbic, swiec. Efekt sam znajduje swiatla
// (przerobione 2026-12-21, prototyp tools\tmp\gwiazdka_proto\gwiazdka2.py):
// swiatlo to spojna plama pikseli ponad progiem, gwiazdka w jej srodku. Za
// duze plamy (niebo, oswietlone wnetrze) i wydluzone (swietlowki) pomijane.
// Sila = szczyt nadmiaru jasnosci * wielkosc plamy; najwyzej cStarMaxStars
// najsilniejszych, w odstepie cStarMinDist. Dlugosc i jasnosc promieni
// rosna z sila. Promienie rysowane mieszaniem „ekran” (rozjasnia, nigdy nie
// przyciemnia), w kolorze swiatla rozbielonym do polowy.
// Przy zaznaczeniu swieca tylko swiatla, ktore choc czescia w nim leza
// (gEffectSrcMask), a promienie wychodza poza nie.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.Diagnostics, System.Generics.Collections, System.Generics.Defaults,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uPreviewFit, uTitleBar;

type
  TStarParams = record
    Arms: Integer;     // 4..16
    Len: Integer;      // 1..100: dlugosc promieni (100 = 30% krotszego boku)
    Thr: Integer;      // 1..100: prog jasnosci
    Bright: Integer;   // 1..100: jasnosc promieni
    Rot: Integer;      // 0..90: obrot gwiazdek w stopniach
  end;

  TStarDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    lblArms: TLabel;
    tbArms: TTrackBar;
    lblArmsVal: TLabel;
    lblLen: TLabel;
    tbLen: TTrackBar;
    lblLenVal: TLabel;
    lblThr: TLabel;
    tbThr: TTrackBar;
    lblThrVal: TLabel;
    lblBright: TLabel;
    tbBright: TTrackBar;
    lblBrightVal: TLabel;
    lblRot: TLabel;
    tbRot: TTrackBar;
    lblRotVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure ControlChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FZoom: TFullZoom;   // podglad 100% (uPreviewFit)
    function Params: TStarParams;
    procedure ApplyPreview;
    procedure UpdateReadouts;
  public
    procedure RefitButtons; override;
  end;

function ShowStarDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
procedure DoStarFilter(Bitmap: TBitmap; const P: TStarParams);
// Parametry makra: ramiona|dlugosc|prog|jasnosc|obrot
function StarParamsStr(const P: TStarParams): string;
function StarFromParams(const Params: string): TStarParams;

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

  TStarSource = record
    X, Y: Double;        // srodek swiatla w pikselach
    R, G, B: Double;     // kolor promieni 0..1 (rozbielony)
    S: Double;           // sila 0..1
    Size: Double;        // wielkosc swiatla w pikselach (pierwiastek z pola)
    P: Double;           // sila: szczyt nadmiaru jasnosci * wielkosc
  end;

const
  // najwyzej tyle gwiazdek (najsilniejsze swiatla)
  cStarMaxStars = 40;
  // najmniejszy odstep gwiazdek: czesc krotszego boku zdjecia
  cStarMinDist = 0.04;
  // plama wieksza niz (cStarBigBlob * krotszy bok)^2 nie jest punktem swiatla
  cStarBigBlob = 0.08;
  // plama bardziej wydluzona nie jest punktem swiatla (swietlowka, krawedz)
  cStarElong = 4.0;
  // dlugosc promieni przy suwaku 100: czesc krotszego boku zdjecia
  cStarLenMax = 0.30;

var
  // ustawienia pamietane do zamkniecia programu
  gStarArms: Integer = 6;
  gStarLen: Integer = 40;
  gStarThr: Integer = 60;
  gStarBright: Integer = 70;
  gStarRot: Integer = 0;

procedure DoStarFilter(Bitmap: TBitmap; const P: TStarParams);
var
  W, H, X, Y, I, J, A, K, KMax, Steps, PX, PY, Idx, Top, Q, QX, QY, DX, DY,
    BMinX, BMaxX, BMinY, BMaxY, BW, BH, Arms: Integer;
  Rows: array of PRGBTripleArray;
  M: TArray<Byte>;
  Stack: TArray<Integer>;
  MinS, Thr, E, Mx, LenMax, Ls, Wd, Ang, Cs, Sn, Xf, Yf, T, Inten, Dist, G,
    Al, Area, Peak, SumE, SumX, SumY, SumR, SumG, SumB, D2, F, PMax: Double;
  Ok, InSel: Boolean;
  Cp: ^TRGBTriple;
  Src, Chosen: TList<TStarSource>;
  S: TStarSource;

  function PixLum(const C: TRGBTriple): Integer;
  begin
    // jasnosc: w wiekszosci z najjasniejszego kanalu - kolorowa lampa tez swieci
    Result := (Max(C.R, Max(C.G, C.B)) * 6 +
      (C.R * 299 + C.G * 587 + C.B * 114) div 250) div 10;
  end;

  // piksel w zaznaczeniu; maska w wymiarach wycinka, obraz moze byc podgladem
  function Selected(AX, AY: Integer): Boolean;
  begin
    if Length(gEffectSrcMask) = 0 then Exit(True);
    AX := Min(gEffectSelW - 1, Trunc((AX + 0.5) * gEffectSelW / W));
    AY := Min(gEffectSelH - 1, Trunc((AY + 0.5) * gEffectSelH / H));
    Result := gEffectSrcMask[AY * gEffectSelW + AX] >= 128;
  end;

  procedure ScreenAdd(AX, AY: Integer; Alpha: Double; const Q: TStarSource);
  var
    Px: ^TRGBTriple;
  begin
    if (AX < 0) or (AY < 0) or (AX >= W) or (AY >= H) or (Alpha <= 0.002) then Exit;
    if Alpha > 1 then Alpha := 1;
    Px := @Rows[AY][AX];
    Px.R := Px.R + Round((255 - Px.R) * Alpha * Q.R);
    Px.G := Px.G + Round((255 - Px.G) * Alpha * Q.G);
    Px.B := Px.B + Round((255 - Px.B) * Alpha * Q.B);
  end;

begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Arms := EnsureRange(P.Arms, 4, 16);
  MinS := EffectMinSide(W, H);
  Thr := 150 + (EnsureRange(P.Thr, 1, 100) - 1) * 100 / 99;
  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bitmap.ScanLine[Y];

  // 1. piksele ponad progiem: M = 1 (2 = juz w plamie)
  SetLength(M, W * H);
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if PixLum(Rows[Y][X]) > Thr then
        M[Y * W + X] := 1;

  // 2. plamy (spojnosc 8-kierunkowa) - kazda plama to jedno swiatlo
  SetLength(Stack, 1024);
  Src := TList<TStarSource>.Create;
  Chosen := TList<TStarSource>.Create;
  try
    for Idx := 0 to W * H - 1 do
    begin
      if M[Idx] <> 1 then Continue;
      M[Idx] := 2;
      Stack[0] := Idx;
      Top := 1;
      InSel := False;
      Area := 0; Peak := 0; SumE := 0; SumX := 0; SumY := 0;
      SumR := 0; SumG := 0; SumB := 0;
      BMinX := W; BMaxX := -1; BMinY := H; BMaxY := -1;
      while Top > 0 do
      begin
        Dec(Top);
        Q := Stack[Top];
        QY := Q div W;
        QX := Q - QY * W;
        Cp := @Rows[QY][QX];
        if not InSel then InSel := Selected(QX, QY);
        E := (PixLum(Cp^) - Thr) / (255 - Thr);
        SumR := SumR + E * Cp.R;
        SumG := SumG + E * Cp.G;
        SumB := SumB + E * Cp.B;
        Area := Area + 1;
        Peak := Max(Peak, E);
        SumE := SumE + E;
        SumX := SumX + E * QX;
        SumY := SumY + E * QY;
        BMinX := Min(BMinX, QX); BMaxX := Max(BMaxX, QX);
        BMinY := Min(BMinY, QY); BMaxY := Max(BMaxY, QY);
        for DY := -1 to 1 do
        begin
          Y := QY + DY;
          if (Y < 0) or (Y >= H) then Continue;
          for DX := -1 to 1 do
          begin
            X := QX + DX;
            if (X < 0) or (X >= W) or (M[Y * W + X] <> 1) then Continue;
            M[Y * W + X] := 2;
            if Top >= Length(Stack) then
              SetLength(Stack, Length(Stack) * 2);
            Stack[Top] := Y * W + X;
            Inc(Top);
          end;
        end;
      end;
      if not InSel then Continue;
      // za duza plama (niebo, oswietlone wnetrze) i wydluzona (swietlowka,
      // krawedz) to nie punkt swiatla
      if Area > Sqr(cStarBigBlob * MinS) then Continue;
      BW := BMaxX - BMinX + 1;
      BH := BMaxY - BMinY + 1;
      if (Max(BW, BH) > cStarElong * Max(1, Min(BW, BH))) and
        (Max(BW, BH) > 4) then Continue;
      S.X := SumX / SumE + 0.5;
      S.Y := SumY / SumE + 0.5;
      S.R := SumR / SumE;
      S.G := SumG / SumE;
      S.B := SumB / SumE;
      Mx := Max(1, Max(S.R, Max(S.G, S.B)));
      S.R := 0.5 + 0.5 * S.R / Mx;
      S.G := 0.5 + 0.5 * S.G / Mx;
      S.B := 0.5 + 0.5 * S.B / Mx;
      S.S := Min(1, Peak * EnsureRange(P.Bright, 1, 100) / 100 * 1.2);
      S.Size := Sqrt(Area);
      S.P := Peak * S.Size;
      Src.Add(S);
    end;

    // 3. najsilniejsze, z odstepem od juz wybranych
    Src.Sort(TComparer<TStarSource>.Construct(
      function(const L, R: TStarSource): Integer
      begin
        Result := CompareValue(R.P, L.P);
      end));
    D2 := Sqr(cStarMinDist * MinS);
    for I := 0 to Src.Count - 1 do
    begin
      if Chosen.Count >= cStarMaxStars then Break;
      S := Src[I];
      Ok := True;
      for J := 0 to Chosen.Count - 1 do
        if Sqr(S.X - Chosen[J].X) + Sqr(S.Y - Chosen[J].Y) < D2 then
        begin
          Ok := False;
          Break;
        end;
      if Ok then
        Chosen.Add(S);
    end;
    if Chosen.Count = 0 then Exit;
    PMax := Max(1E-9, Chosen[0].P);

    // 4. promienie: dlugosc i jasnosc rosna z sila swiatla
    LenMax := EnsureRange(P.Len, 1, 100) / 100 * cStarLenMax * MinS;
    for I := 0 to Chosen.Count - 1 do
    begin
      S := Chosen[I];
      F := Sqrt(S.P / PMax);
      Ls := LenMax * F;
      if Ls < 1 then Continue;
      S.S := S.S * (0.5 + 0.5 * F);
      Wd := EnsureRange(S.Size * 0.04, 0.5, 0.5 + MinS * 0.0015);
      KMax := Ceil(Wd * 2.5);
      for A := 0 to Arms - 1 do
      begin
        Ang := DegToRad(P.Rot + A * 360 / Arms);
        Cs := Cos(Ang);
        Sn := -Sin(Ang);   // os Y ekranu w dol
        // krok o caly piksel wzdluz osi glownej, rozmycie w poprzek po osi drugiej
        if Abs(Cs) >= Abs(Sn) then
        begin
          Steps := Trunc(Ls * Abs(Cs));
          for K := 0 to Steps do
          begin
            Xf := S.X + K * Sign(Cs);
            Yf := S.Y + K * Sign(Cs) * Sn / Cs;
            T := K / Abs(Cs) / Ls;
            Inten := S.S * Sqr(1 - Min(1, T));
            PX := Floor(Xf);
            for PY := Floor(Yf) - KMax to Floor(Yf) + KMax do
            begin
              Dist := Abs(PY + 0.5 - Yf) * Abs(Cs);
              G := Exp(-Sqr(Dist) / (2 * Sqr(Wd)));
              Al := Inten * G;
              ScreenAdd(PX, PY, Al, S);
            end;
          end;
        end
        else
        begin
          Steps := Trunc(Ls * Abs(Sn));
          for K := 0 to Steps do
          begin
            Yf := S.Y + K * Sign(Sn);
            Xf := S.X + K * Sign(Sn) * Cs / Sn;
            T := K / Abs(Sn) / Ls;
            Inten := S.S * Sqr(1 - Min(1, T));
            PY := Floor(Yf);
            for PX := Floor(Xf) - KMax to Floor(Xf) + KMax do
            begin
              Dist := Abs(PX + 0.5 - Xf) * Abs(Sn);
              G := Exp(-Sqr(Dist) / (2 * Sqr(Wd)));
              Al := Inten * G;
              ScreenAdd(PX, PY, Al, S);
            end;
          end;
        end;
      end;
    end;
  finally
    Chosen.Free;
    Src.Free;
  end;
end;

function StarParamsStr(const P: TStarParams): string;
begin
  Result := Format('%d|%d|%d|%d|%d', [P.Arms, P.Len, P.Thr, P.Bright, P.Rot]);
end;

function StarFromParams(const Params: string): TStarParams;
var
  A: TArray<string>;
begin
  A := Params.Split(['|']);
  if Length(A) < 5 then SetLength(A, 5);
  Result.Arms := EnsureRange(StrToIntDef(A[0], 6), 4, 16);
  Result.Len := EnsureRange(StrToIntDef(A[1], 40), 1, 100);
  Result.Thr := EnsureRange(StrToIntDef(A[2], 60), 1, 100);
  Result.Bright := EnsureRange(StrToIntDef(A[3], 70), 1, 100);
  Result.Rot := EnsureRange(StrToIntDef(A[4], 0), 0, 90);
end;

function ShowStarDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TStarDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
  P: TStarParams;
begin
  ElapsedSec := 0;
  Result := False;
  gMacroPending.Code := '';
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TStarDlg.Create(Application);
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

    // polozenie wszystkiego liczy RefitButtons (LayoutDualPreview)
    Dlg.pboxPreview.Width := pw;
    Dlg.pboxPreview.Height := ph;
    Dlg.DoubleBuffered := True;
    HookPreviewThrottle(Dlg, Dlg.pboxPreview);
    Dlg.FZoom := TFullZoom.Create(Dlg, Dlg.pboxPreview, Dlg.pboxZoom,
      Dlg.chkZoom2, Bitmap, nil, '');
    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      P := Dlg.Params;
      gStarArms := P.Arms;
      gStarLen := P.Len;
      gStarThr := P.Thr;
      gStarBright := P.Bright;
      gStarRot := P.Rot;
      Dlg.FZoom.Stop;
      SW := TStopwatch.StartNew;
      DoStarFilter(Bitmap, P);
      gMacroPending.Code := 'STARFILTER';
      gMacroPending.Params := StarParamsStr(P);
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TStarDlg }

procedure TStarDlg.FormCreate(Sender: TObject);
begin
  tbArms.Min := 4;
  tbArms.Max := 16;
  tbArms.Position := gStarArms;
  tbLen.Min := 1;
  tbLen.Max := 100;
  tbLen.Position := gStarLen;
  tbThr.Min := 1;
  tbThr.Max := 100;
  tbThr.Position := gStarThr;
  tbBright.Min := 1;
  tbBright.Max := 100;
  tbBright.Position := gStarBright;
  tbRot.Min := 0;
  tbRot.Max := 90;
  tbRot.Position := gStarRot;
  UpdateReadouts;
end;

procedure TStarDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

function TStarDlg.Params: TStarParams;
begin
  Result.Arms := tbArms.Position;
  Result.Len := tbLen.Position;
  Result.Thr := tbThr.Position;
  Result.Bright := tbBright.Position;
  Result.Rot := tbRot.Position;
end;

procedure TStarDlg.UpdateReadouts;
begin
  lblArmsVal.Caption := IntToStr(tbArms.Position);
  lblLenVal.Caption := IntToStr(tbLen.Position);
  lblThrVal.Caption := IntToStr(tbThr.Position);
  lblBrightVal.Caption := IntToStr(tbBright.Position);
  lblRotVal.Caption := IntToStr(tbRot.Position);
end;

procedure TStarDlg.ControlChange(Sender: TObject);
begin
  UpdateReadouts;
  ApplyPreview;
end;

procedure TStarDlg.ApplyPreview;
var
  P: TStarParams;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  FWorkingPreview.Assign(FOriginalPreview);
  P := Params;
  DoStarFilter(FWorkingPreview, P);
  pboxPreview.Invalidate;
  if FZoom <> nil then
    FZoom.Recalc(
      procedure(Work: TBitmap; const Cancelled: TFunc<Boolean>)
      begin
        DoStarFilter(Work, P);
      end);
end;

procedure TStarDlg.RefitButtons;
begin
  inherited;
  if FZoom = nil then Exit;   // podglady nie maja jeszcze wymiarow
  LayoutDualPreview(Self, pboxPreview, pboxZoom, chkZoom2,
    [lblArms, lblLen, lblThr, lblBright, lblRot],
    [tbArms, tbLen, tbThr, tbBright, tbRot],
    [lblArmsVal, lblLenVal, lblThrVal, lblBrightVal, lblRotVal],
    btnOK, btnCancel);
end;

procedure TStarDlg.pboxPreviewPaint(Sender: TObject);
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
