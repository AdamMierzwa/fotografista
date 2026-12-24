unit frmHistogramDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls, uTitleBar;

type
  // Podglad wyrownania na obrazie w edytorze (bez Cofnij i makra); Mode '' =
  // oryginal. Zatwierdzenie/odrzucenie robi wolajacy po ShowModal.
  TEqualizePreviewEvent = procedure(const Mode: string) of object;

  THistogramData = array[0..255] of Integer;

  THistogramDlg = class(TFotoForm)
    pboxHistogram: TPaintBox;
    btnAll: TButton;
    btnR: TButton;
    btnG: TButton;
    btnB: TButton;
    btnLum: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    lblInfo: TLabel;
    lblDist: TLabel;
    lblEqualize: TLabel;
    rbEqNone: TRadioButton;
    rbEqRGB: TRadioButton;
    rbEqLum: TRadioButton;
    procedure pboxHistogramPaint(Sender: TObject);
    procedure btnAllClick(Sender: TObject);
    procedure btnRClick(Sender: TObject);
    procedure btnGClick(Sender: TObject);
    procedure btnBClick(Sender: TObject);
    procedure btnLumClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure rbEqClick(Sender: TObject);
  public
    procedure RefitButtons; override;
  private
    FDataR: THistogramData;
    FDataG: THistogramData;
    FDataB: THistogramData;
    FDataLum: THistogramData;
    FMode: string;
    FEqMode: string;   // '' = bez wyrownania, 'lum', 'rgb'
    FOnPreview: TEqualizePreviewEvent;
  public
    procedure CalcHistogram;
    procedure SetChannel(const Mode: string);
    // Wybrany tryb wyrownania. Wybor pokazuje podglad na obrazie (OnPreview);
    // OK zatwierdza, Anuluj przywraca - obie decyzje w fMain.mnuHistogramClick.
    property EqMode: string read FEqMode;
    property OnPreview: TEqualizePreviewEvent read FOnPreview write FOnPreview;
  end;

var
  HistogramSourceBmp: TBitmap = nil;

procedure EqualizeHistogram(Bitmap: TBitmap; const Mode: string);

implementation

uses
  System.Generics.Collections, uI18n;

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

{ THistogramDlg }

procedure THistogramDlg.FormCreate(Sender: TObject);
begin
  FMode := 'all';
  FEqMode := '';
  rbEqNone.Checked := True;
end;

// Uklad (2026-10-21):
//   Informacja
//     Rozklad barw   [Wszystkie] [R] [G] [B]     [Jasnosc]
//   Wyrownanie
//     (o) Bez wyrownania  ( ) Wyrownaj kanaly RGB  ( ) Wyrownaj jasnosc
//                                                  [OK] [Anuluj]
// Jasnosc ostatnia w obu rzedach. Pozycje z szerokosci tekstow (czcionka
// 8-12 pt, tlumaczenia), rozmiar okna z FitToContent.
procedure THistogramDlg.RefitButtons;
const
  Gap = 6;
var
  X0, Indent, Y, X, Check: Integer;

  procedure PlaceRadio(R: TRadioButton);
  begin
    R.Width := Canvas.TextWidth(R.Caption) + Check;
    R.Height := Canvas.TextHeight('Wg') + 4;
    R.Left := X;
    R.Top := Y;
    X := R.Left + R.Width + Gap * 3;
  end;

begin
  inherited;
  FitButton(btnAll, 75);
  FitButton(btnLum, 85);
  FitButtonGroup([btnR, btnG, btnB], 40);

  // stały margines lewy (wykres jest pozniej centrowany, wiec nie z jego Left -
  // inaczej kolejne wywolania przesuwalyby uklad)
  X0 := CtrlGap * 3;
  pboxHistogram.Left := X0;
  Indent := X0 + Canvas.TextWidth('WW');
  Check := GetSystemMetrics(SM_CXMENUCHECK) + Gap * 2;

  // Informacja
  Y := pboxHistogram.Top + pboxHistogram.Height + SectionGap;
  lblInfo.Left := X0;
  lblInfo.Top := Y;
  Y := lblInfo.Top + lblInfo.Height + RowGap;
  // Trzy grupy w rownych odstepach (SectionGap): napis, kanaly, jasnosc;
  // przyciski kanalow jak para OK/Anuluj (CtrlGap * 2). Szerokosc napisu z T(),
  // nie z Caption - uklad bywa liczony przed tlumaczeniem okna. (Do 2026-12-23
  // z najdluzszego jezyka: przed przyciskami zostawala dziura.)
  lblDist.AutoSize := False;
  lblDist.Width := Canvas.TextWidth(T('Colour distribution'));
  lblDist.Height := Canvas.TextHeight('Wg');
  lblDist.Left := Indent;
  lblDist.Top := Y + (btnAll.Height - lblDist.Height) div 2;
  btnAll.Left := lblDist.Left + lblDist.Width + SectionGap;
  btnR.Left := btnAll.Left + btnAll.Width + CtrlGap * 2;
  btnG.Left := btnR.Left + btnR.Width + CtrlGap * 2;
  btnB.Left := btnG.Left + btnG.Width + CtrlGap * 2;
  btnLum.Left := btnB.Left + btnB.Width + SectionGap;
  btnAll.Top := Y;
  btnR.Top := Y;
  btnG.Top := Y;
  btnB.Top := Y;
  btnLum.Top := Y;

  // Wyrownanie
  Y := btnAll.Top + btnAll.Height + SectionGap;
  lblEqualize.Left := X0;
  lblEqualize.Top := Y;
  Y := lblEqualize.Top + lblEqualize.Height + RowGap;
  X := Indent;
  PlaceRadio(rbEqNone);
  PlaceRadio(rbEqRGB);
  PlaceRadio(rbEqLum);

  // OK / Anuluj
  Y := rbEqNone.Top + rbEqNone.Height + SectionGap;
  btnOK.Top := Y;
  btnCancel.Top := Y;

  ButtonsToLeft([btnOK, btnCancel], X0);
  FitToContent(SectionGap, X0);
  // wykres na srodku, gdy rzad wyrownania jest szerszy niz wykres
  pboxHistogram.Left := Max(X0, (ClientWidth - pboxHistogram.Width) div 2);
  AlignButtonsRight([btnOK, btnCancel], X0);
end;

// Liczone z pikseli obrazu, nie z miniatury 256 px (do 2026-12-23): przy skali
// bez logarytmu szum tak malej probki strzepil krzywe. Duze zdjecia co Step
// pikseli w obu kierunkach - ok. 4 mln probek.
procedure THistogramDlg.CalcHistogram;
const
  MaxSamples = 4000000;
var
  W, H, X, Y, Step: Integer;
  Row: PRGBTripleArray;
  rv, gv, bv, lv: Byte;
begin
  FDataR := Default(THistogramData);
  FDataG := Default(THistogramData);
  FDataB := Default(THistogramData);
  FDataLum := Default(THistogramData);

  if HistogramSourceBmp = nil then Exit;
  W := HistogramSourceBmp.Width;
  H := HistogramSourceBmp.Height;
  if (W = 0) or (H = 0) then Exit;

  Step := Max(1, Ceil(Sqrt(1.0 * W * H / MaxSamples)));
  Y := 0;
  while Y < H do
  begin
    Row := HistogramSourceBmp.ScanLine[Y];
    X := 0;
    while X < W do
    begin
      rv := Row[X].R;
      gv := Row[X].G;
      bv := Row[X].B;
      lv := Round(rv * 0.299 + gv * 0.587 + bv * 0.114);
      Inc(FDataR[rv]);
      Inc(FDataG[gv]);
      Inc(FDataB[bv]);
      Inc(FDataLum[lv]);
      Inc(X, Step);
    end;
    Inc(Y, Step);
  end;
end;

procedure THistogramDlg.SetChannel(const Mode: string);
begin
  FMode := Mode;
  pboxHistogram.Invalidate;
end;

procedure THistogramDlg.btnAllClick(Sender: TObject);
begin
  SetChannel('all');
end;

procedure THistogramDlg.btnRClick(Sender: TObject);
begin
  SetChannel('r');
end;

procedure THistogramDlg.btnGClick(Sender: TObject);
begin
  SetChannel('g');
end;

procedure THistogramDlg.btnBClick(Sender: TObject);
begin
  SetChannel('b');
end;

procedure THistogramDlg.btnLumClick(Sender: TObject);
begin
  SetChannel('lum');
end;

procedure THistogramDlg.rbEqClick(Sender: TObject);
begin
  if rbEqLum.Checked then
    FEqMode := 'lum'
  else if rbEqRGB.Checked then
    FEqMode := 'rgb'
  else
    FEqMode := '';
  // podglad na obrazie; histogram liczony z obrazu po podgladzie
  if Assigned(FOnPreview) then
    FOnPreview(FEqMode);
  CalcHistogram;
  pboxHistogram.Invalidate;
end;

// Wykres (2026-12-23). Kanaly jak swiatlo: slabe wypelnienie kazdego kanalu
// dodaje sie do tla (czesc wspolna R+G+B szara, siatka przeswieca), na wierzchu
// obrys 1 px w pelnym kolorze - ksztalt kazdego kanalu widac takze nad czescia
// wspolna. Dodawanie i maksimum nie zaleza od kolejnosci kanalow.
// Wczesniej: kryjaca szarosc i skala logarytmiczna, ktora splaszczala ksztalty.
// 'all' = R, G i B; jasnosc ma wlasny przycisk.
procedure THistogramDlg.pboxHistogramPaint(Sender: TObject);
const
  cBack = 26;
  cGrid = 25;            // siatka: jasniejsza od tla o tyle
  cFrame = $00707070;
  cPad = 6;              // wolne miejsce nad najwyzszym slupkiem
  cClip = 0.98;          // percentyl niepustych slupkow
  cKnee = 0.88;          // jego wysokosc; wyzsze piki scisniete nad nia
  // kolumny: R, G, B
  cFill: array[0..3, 0..2] of Integer =
    ((62, 8, 8), (8, 62, 8), (8, 8, 62), (85, 85, 85));
  cLine: array[0..3, 0..2] of Integer =
    ((255, 96, 96), (96, 255, 96), (110, 160, 255), (225, 225, 225));
var
  Data: array[0..3] of THistogramData;
  Hgt: array[0..3] of THistogramData;   // wysokosci slupkow w pikselach
  Sorted: TArray<Integer>;
  Bmp: TBitmap;
  Row: PRGBTripleArray;
  First, Last, Gain: Integer;
  PW, PH, i, k, c, x, y, Lev, Bar, LowN: Integer;
  RefV, MaxV, S: Double;
  Add, Line: array[0..2] of Integer;
  HasLine: Boolean;
begin
  PW := pboxHistogram.Width - 2;    // ramka 1 px dookola, slupki 0 i 255 cale
  PH := pboxHistogram.Height - 2;
  if (PW < 1) or (PH <= cPad) then Exit;

  Data[0] := FDataR;
  Data[1] := FDataG;
  Data[2] := FDataB;
  Data[3] := FDataLum;
  First := 0;
  Last := 2;
  Gain := 1;
  if FMode <> 'all' then
  begin
    if FMode = 'r' then First := 0
    else if FMode = 'g' then First := 1
    else if FMode = 'b' then First := 2
    else First := 3;
    Last := First;
    if First < 3 then Gain := 2;    // jeden kanal: wyrazniejsze wypelnienie
  end;

  // skala wspolna dla pokazanych kanalow; pojedynczy pik jej nie splaszcza
  RefV := 1;
  MaxV := 1;
  SetLength(Sorted, 256 * 3);
  c := 0;
  for k := First to Last do
    for i := 0 to 255 do
      if Data[k][i] > 0 then
      begin
        Sorted[c] := Data[k][i];
        Inc(c);
      end;
  if c > 0 then
  begin
    SetLength(Sorted, c);
    TArray.Sort<Integer>(Sorted);
    RefV := Sorted[Round(cClip * (c - 1))];
    MaxV := Sorted[c - 1];
  end;

  for k := First to Last do
    for i := 0 to 255 do
    begin
      Hgt[k][i] := 0;
      if Data[k][i] = 0 then Continue;
      if Data[k][i] <= RefV then
        S := cKnee * Sqrt(Data[k][i] / RefV)
      else
        S := cKnee + (1 - cKnee) * Ln(Data[k][i] / RefV) / Ln(MaxV / RefV);
      Hgt[k][i] := Max(1, Round(S * (PH - cPad)));
    end;

  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(PW, PH);
    for y := 0 to PH - 1 do
    begin
      Row := Bmp.ScanLine[y];
      Lev := PH - y;                // wysokosc nad dolem, od 1
      for x := 0 to PW - 1 do
      begin
        i := x * 256 div PW;
        HasLine := False;
        for c := 0 to 2 do
        begin
          Add[c] := cBack;
          Line[c] := 0;
        end;
        if (x > 0) and (i mod 64 = 0) and ((x - 1) * 256 div PW <> i) then
          for c := 0 to 2 do
            Inc(Add[c], cGrid);
        for k := First to Last do
        begin
          Bar := Hgt[k][i];
          if Lev > Bar then Continue;
          // obrys: szczyt slupka i pion do nizszego sasiada
          LowN := Bar;
          if x > 0 then
            LowN := Min(LowN, Hgt[k][(x - 1) * 256 div PW]);
          if x < PW - 1 then
            LowN := Min(LowN, Hgt[k][(x + 1) * 256 div PW]);
          if (Lev = Bar) or (Lev > LowN) then
          begin
            HasLine := True;
            for c := 0 to 2 do
              Line[c] := Max(Line[c], cLine[k, c]);
          end;
          for c := 0 to 2 do
            Inc(Add[c], cFill[k, c] * Gain);
        end;
        if HasLine then
          Add := Line;
        Row[x].R := Byte(Min(255, Add[0]));
        Row[x].G := Byte(Min(255, Add[1]));
        Row[x].B := Byte(Min(255, Add[2]));
      end;
    end;
    pboxHistogram.Canvas.Draw(1, 1, Bmp);
  finally
    Bmp.Free;
  end;

  pboxHistogram.Canvas.Brush.Color := cFrame;
  pboxHistogram.Canvas.FrameRect(Rect(0, 0, pboxHistogram.Width, pboxHistogram.Height));
end;

{ Equalize }

procedure EqualizeHistogram(Bitmap: TBitmap; const Mode: string);
var
  HR, HG, HB, HLum: array[0..255] of Integer;
  W, H, Total, X, Y, i: Integer;
  Row: PRGBTripleArray;
  rv, gv, bv, lv, nlv: Byte;
  cdf, cdfmin: Integer;
  found: Boolean;
  denom: Double;
  MR, MG, MB, ML: array[0..255] of Integer;
  scale: Double;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  Total := W * H;

  for i := 0 to 255 do
  begin
    HR[i] := 0; HG[i] := 0; HB[i] := 0; HLum[i] := 0;
  end;

  for Y := 0 to H - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      rv := Row[X].R;
      gv := Row[X].G;
      bv := Row[X].B;
      lv := Round(rv * 0.299 + gv * 0.587 + bv * 0.114);
      Inc(HR[rv]); Inc(HG[gv]); Inc(HB[bv]); Inc(HLum[lv]);
    end;
  end;

  if Mode = 'rgb' then
  begin
    cdfmin := 0; found := False; cdf := 0;
    for i := 0 to 255 do
    begin
      cdf := cdf + HR[i];
      if not found and (cdf > 0) then begin cdfmin := cdf; found := True; end;
      denom := Total - cdfmin;
      if denom > 0 then MR[i] := Max(0, Min(255, Round((cdf - cdfmin) / denom * 255.0)))
      else MR[i] := i;
    end;

    cdfmin := 0; found := False; cdf := 0;
    for i := 0 to 255 do
    begin
      cdf := cdf + HG[i];
      if not found and (cdf > 0) then begin cdfmin := cdf; found := True; end;
      denom := Total - cdfmin;
      if denom > 0 then MG[i] := Max(0, Min(255, Round((cdf - cdfmin) / denom * 255.0)))
      else MG[i] := i;
    end;

    cdfmin := 0; found := False; cdf := 0;
    for i := 0 to 255 do
    begin
      cdf := cdf + HB[i];
      if not found and (cdf > 0) then begin cdfmin := cdf; found := True; end;
      denom := Total - cdfmin;
      if denom > 0 then MB[i] := Max(0, Min(255, Round((cdf - cdfmin) / denom * 255.0)))
      else MB[i] := i;
    end;

    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Row[X].R := Byte(MR[Row[X].R]);
        Row[X].G := Byte(MG[Row[X].G]);
        Row[X].B := Byte(MB[Row[X].B]);
      end;
    end;
  end
  else
  begin
    cdfmin := 0; found := False; cdf := 0;
    for i := 0 to 255 do
    begin
      cdf := cdf + HLum[i];
      if not found and (cdf > 0) then begin cdfmin := cdf; found := True; end;
      denom := Total - cdfmin;
      if denom > 0 then ML[i] := Max(0, Min(255, Round((cdf - cdfmin) / denom * 255.0)))
      else ML[i] := i;
    end;

    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        rv := Row[X].R;
        gv := Row[X].G;
        bv := Row[X].B;
        lv := Round(rv * 0.299 + gv * 0.587 + bv * 0.114);
        nlv := Byte(ML[lv]);
        if lv > 0 then
        begin
          scale := nlv / lv;
          Row[X].R := Byte(Max(0, Min(255, Round(rv * scale))));
          Row[X].G := Byte(Max(0, Min(255, Round(gv * scale))));
          Row[X].B := Byte(Max(0, Min(255, Round(bv * scale))));
        end
        else
        begin
          Row[X].R := nlv;
          Row[X].G := nlv;
          Row[X].B := nlv;
        end;
      end;
    end;
  end;
end;

end.
