unit frmAsciiArtDlg;

// Obraz z liter (2026-12-21): zdjecie przerysowane znakami o stalej
// szerokosci (Consolas). Obraz dzielony na komorki wielkosci znaku; srednia
// jasnosc komorki wybiera znak o podobnym zaczernieniu - gestosc znakow
// mierzona z ich wlasnego rysunku, wiec dziala dla kazdego zestawu.
// Znaki skladane z gotowych masek (raz narysowanych przez GDI) prosto do
// pikseli - bez TextOut na kazda komorke (setki tysiecy na duzym zdjeciu).
// Wielkosc znaku jako ulamek krotszego boku, suwak logarytmiczny (AsciiRatio).
// Krok makra ASCIIART: wielkosc|znaki|kolory. Podglad: cale zdjecie.

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uI18n, uTitleBar;

type
  TAsciiParams = record
    Size: Integer;     // pozycja suwaka 0-100, skala logarytmiczna (AsciiRatio)
    CharSet: Integer;  // 0 symbole, 1 litery i cyfry, 2 bloki, 3 binarne
    Colours: Integer;  // 0 czarne na bialym, 1 biale na czarnym, 2 kolory zdjecia na czarnym, 3 na bialym
  end;

  TAsciiArtForm = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblSize: TLabel;
    tbSize: TTrackBar;
    lblSizeVal: TLabel;
    lblChars: TLabel;
    cbChars: TComboBox;
    lblColours: TLabel;
    cbColours: TComboBox;
    chk100: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
  private
    FSrc: TBitmap;        // pelny obraz (tylko do odczytu)
    FCrop: TBitmap;       // cale zdjecie pomniejszone do cPreviewMax
    FScale: Double;       // skala FCrop wzgledem zdjecia
    FCenter: TBitmap;     // srodek zdjecia w skali 100% (pole 100%)
    FShown: TBitmap;      // FWorking pomniejszony do pola - gotowy do rysowania
    FWorking: TBitmap;
    FMinSide: Integer;
    procedure ControlChange(Sender: TObject);
    procedure PreviewPaint(Sender: TObject);
    procedure MakeCrop;
    procedure ApplyPreview;
    function Params: TAsciiParams;
  public
    constructor Create(AOwner: TComponent; ABmp: TBitmap); reintroduce;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
  end;

const
  // pozycje list okna (tez opis kroku makra)
  // nowe pozycje tylko na koncu - numery sa zapisane w makrach
  cAsciiCharSets: array[0..3] of string = ('Symbols', 'Letters and digits',
    'Blocks', 'Binary characters');
  cAsciiColours: array[0..3] of string = ('Black on white', 'White on black',
    'Photo colours on black', 'Photo colours on white');

// Wysokosc znaku w pikselach dla krotszego boku MinSide.
function AsciiCharPx(MinSide, Size: Integer): Integer;
// Wysokosc znaku jako ulamek krotszego boku dla pozycji suwaka 0-100.
function AsciiRatio(Size: Integer): Double;
// ACharPx: wysokosc znaku w pikselach (0 = z P.Size i krotszego boku Bitmap;
// podglad na pomniejszonej kopii podaje wysokosc przeskalowana).
procedure DoAsciiArt(Bitmap: TBitmap; const P: TAsciiParams;
  ACharPx: Integer = 0);
function AsciiParamsStr(const P: TAsciiParams): string;
function AsciiFromParams(const Params: string): TAsciiParams;
function ShowAsciiArtDlg(ABmp: TBitmap; out AElapsed: Double): Boolean;

implementation

uses
  System.Diagnostics, uMacros;

var
  gAscii: TAsciiParams = (Size: 30; CharSet: 0; Colours: 0);
  gAscii100: Boolean = False;  // podglad srodka w skali 100%

const
  cSymbols = ' .:-=+*#%@';
  cLetters = ' ilrtjfIcvxzsnuoaeLTJYCZUXOQ0mdbpqkhgAEHRNKSBGDPVFW8M';
  cBlocks = ' '#$2591#$2592#$2593#$2588;
  cBinary = ' 10';

// Skala logarytmiczna (2026-12-21, za rada Neona, dolna granica nizej):
// 0,25% do 3% krotszego boku - polowa suwaka na male znaki, ktore oddaja
// szczegoly. Ulamek, nie piksele: makro daje ten sam wyglad na kazdym
// rozmiarze. Ponizej 6 px znaki traca ksztalt.
function AsciiRatio(Size: Integer): Double;
const
  cMinRatio = 0.0025;
  cMaxRatio = 0.03;
begin
  Result := cMinRatio * Power(cMaxRatio / cMinRatio,
    EnsureRange(Size, 0, 100) / 100);
end;

function AsciiCharPx(MinSide, Size: Integer): Integer;
begin
  Result := Max(6, Round(MinSide * AsciiRatio(Size)));
end;

function AsciiParamsStr(const P: TAsciiParams): string;
begin
  Result := IntToStr(P.Size) + '|' + IntToStr(P.CharSet) + '|' +
    IntToStr(P.Colours);
end;

function AsciiFromParams(const Params: string): TAsciiParams;
var
  S: TArray<string>;
begin
  S := Params.Split(['|']);
  Result.Size := 30;
  Result.CharSet := 0;
  Result.Colours := 0;
  if Length(S) > 0 then Result.Size := EnsureRange(StrToIntDef(S[0], 30), 0, 100);
  if Length(S) > 1 then Result.CharSet := EnsureRange(StrToIntDef(S[1], 0), 0, 3);
  if Length(S) > 2 then Result.Colours := EnsureRange(StrToIntDef(S[2], 0), 0, 3);
end;

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

  TGlyph = record
    Mask: TBytes;      // Cw * Ch, pokrycie 0-255
    Ink: Double;       // srednie pokrycie 0-1
  end;

procedure DoAsciiArt(Bitmap: TBitmap; const P: TAsciiParams; ACharPx: Integer);
var
  W, H, Ch, Cw, Cols, RowsN, CX, CY, X, Y, X0, Y0, X1, Y1, I, N, Best,
    A, BgR, BgG, BgB, FgR, FgG, FgB: Integer;
  Chars: string;
  Glyphs: TArray<TGlyph>;
  G: TBitmap;
  Src: TBitmap;
  Row: PRGBTripleArray;
  SumL, SumR, SumG, SumB, T, D, BestD, InkMax, Mx, Ir, Ig, Ib, InkL: Double;
  Px: ^TRGBTriple;
  M: PByte;
  Tmp: TGlyph;
begin
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W = 0) or (H = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  if ACharPx <= 0 then
    ACharPx := AsciiCharPx(Min(W, H), P.Size);
  case P.CharSet of
    1: Chars := cLetters;
    2: Chars := cBlocks;
    3: Chars := cBinary;
  else
    Chars := cSymbols;
  end;

  // 1. maski znakow: bialy znak na czarnym, pokrycie z zielonego kanalu
  G := TBitmap.Create;
  try
    G.PixelFormat := pf24bit;
    G.SetSize(1, 1);
    G.Canvas.Font.Name := 'Consolas';
    G.Canvas.Font.Height := Max(4, ACharPx);
    // bez ClearType: kolorowe obwodki zmienilyby zaczernienie znakow
    G.Canvas.Font.Quality := fqAntialiased;
    Cw := Max(1, G.Canvas.TextWidth('M'));
    Ch := Max(1, G.Canvas.TextHeight('M'));
    G.SetSize(Cw, Ch);
    G.Canvas.Font.Color := clWhite;
    SetLength(Glyphs, Length(Chars));
    for I := 0 to High(Glyphs) do
    begin
      // kolor pedzla co znak: VCL przy Brush.Style := bsClear przestawia
      // kolor na bialy - nastepne tlo bylo biale, kazdy znak pelnym blokiem
      G.Canvas.Brush.Style := bsSolid;
      G.Canvas.Brush.Color := clBlack;
      G.Canvas.FillRect(Rect(0, 0, Cw, Ch));
      G.Canvas.Brush.Style := bsClear;
      G.Canvas.TextOut(0, 0, Chars[I + 1]);
      // GDI odklada rysowanie w kolejce - przed odczytem ScanLine oproznic
      GdiFlush;
      SetLength(Glyphs[I].Mask, Cw * Ch);
      SumL := 0;
      for Y := 0 to Ch - 1 do
      begin
        Row := G.ScanLine[Y];
        for X := 0 to Cw - 1 do
        begin
          Glyphs[I].Mask[Y * Cw + X] := Row[X].G;
          SumL := SumL + Row[X].G;
        end;
      end;
      Glyphs[I].Ink := SumL / (255.0 * Cw * Ch);
    end;
  finally
    G.Free;
  end;
  // od najjasniejszego (spacja) do najciemniejszego; zaczernienie
  // przeskalowane do 0-1, zeby najgestszy znak oddawal czern zdjecia
  for I := 1 to High(Glyphs) do
  begin
    Tmp := Glyphs[I];
    N := I - 1;
    while (N >= 0) and (Glyphs[N].Ink > Tmp.Ink) do
    begin
      Glyphs[N + 1] := Glyphs[N];
      Dec(N);
    end;
    Glyphs[N + 1] := Tmp;
  end;
  InkMax := Max(1E-6, Glyphs[High(Glyphs)].Ink);

  if P.Colours in [0, 3] then
  begin
    BgR := 255; BgG := 255; BgB := 255;
  end
  else
  begin
    BgR := 0; BgG := 0; BgB := 0;
  end;

  // 2. komorki: srednia jasnosc i kolor ze zrodla, znak skladany w wyniku
  Src := TBitmap.Create;
  try
    Src.Assign(Bitmap);
    Src.PixelFormat := pf24bit;
    for Y := 0 to H - 1 do
    begin
      Row := Bitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Row[X].R := BgR;
        Row[X].G := BgG;
        Row[X].B := BgB;
      end;
    end;
    Cols := (W + Cw - 1) div Cw;
    RowsN := (H + Ch - 1) div Ch;
    for CY := 0 to RowsN - 1 do
    begin
      Y0 := CY * Ch;
      Y1 := Min(H, Y0 + Ch) - 1;
      for CX := 0 to Cols - 1 do
      begin
        X0 := CX * Cw;
        X1 := Min(W, X0 + Cw) - 1;
        SumR := 0; SumG := 0; SumB := 0;
        for Y := Y0 to Y1 do
        begin
          Row := Src.ScanLine[Y];
          for X := X0 to X1 do
          begin
            Px := @Row[X];
            SumR := SumR + Px.R;
            SumG := SumG + Px.G;
            SumB := SumB + Px.B;
          end;
        end;
        N := (Y1 - Y0 + 1) * (X1 - X0 + 1);
        SumR := SumR / N;
        SumG := SumG / N;
        SumB := SumB / N;
        SumL := (SumR * 0.299 + SumG * 0.587 + SumB * 0.114) / 255;
        // ile tuszu: na bialym tle ciemne miejsca, na czarnym jasne; kolory
        // na bialym - z najciemniejszego kanalu (zolty kwiat to gesty znak)
        case P.Colours of
          0: T := 1 - SumL;
          3: T := 1 - Min(SumR, Min(SumG, SumB)) / 255;
        else
          T := SumL;
        end;
        if P.CharSet = 3 then
        begin
          // binarne: znak z trzech progow (spacja, 1, 0 - maski od
          // najrzadszej), tony oddaje sila koloru znaku nizej
          if T < 0.06 then Best := 0
          else if T < 0.5 then Best := 1
          else Best := 2;
        end
        else
        begin
          Best := 0;
          BestD := 2;
          for I := 0 to High(Glyphs) do
          begin
            D := Abs(Glyphs[I].Ink / InkMax - T);
            if D < BestD then
            begin
              BestD := D;
              Best := I;
            end;
          end;
        end;
        if Glyphs[Best].Ink <= 0 then Continue;
        case P.Colours of
          0: begin FgR := 0; FgG := 0; FgB := 0; end;
          1: begin FgR := 255; FgG := 255; FgB := 255; end;
          3:
            begin
              // kolor tuszu tak, zeby komorka z odleglosci miala kolor
              // zdjecia: C = (1 - c) + c * I, c = T (wzor z konsultacji
              // z Neonem 2026-12-21); za jasny tusz (zolty, turkus)
              // przyciemniony do jasnosci 0,72 - czytelny na bieli
              Ir := EnsureRange(1 - (1 - SumR / 255) / T, 0, 1);
              Ig := EnsureRange(1 - (1 - SumG / 255) / T, 0, 1);
              Ib := EnsureRange(1 - (1 - SumB / 255) / T, 0, 1);
              InkL := 0.299 * Ir + 0.587 * Ig + 0.114 * Ib;
              if InkL > 0.72 then
              begin
                Ir := Ir * 0.72 / InkL;
                Ig := Ig * 0.72 / InkL;
                Ib := Ib * 0.72 / InkL;
              end;
              FgR := Round(Ir * 255);
              FgG := Round(Ig * 255);
              FgB := Round(Ib * 255);
            end;
        else
          // kolor komorki w pelnej jasnosci - jasnosc oddaje juz gestosc znaku
          Mx := Max(1, Max(SumR, Max(SumG, SumB)));
          FgR := Round(SumR * 255 / Mx);
          FgG := Round(SumG * 255 / Mx);
          FgB := Round(SumB * 255 / Mx);
        end;
        if P.CharSet = 3 then
        begin
          // binarne: kolor znaku od tla do pelnego wg tuszu (256 tonow przy
          // trzech znakach; wykladnik 0,85 podbija slabe jedynki)
          D := Power(T, 0.85);
          FgR := BgR + Round((FgR - BgR) * D);
          FgG := BgG + Round((FgG - BgG) * D);
          FgB := BgB + Round((FgB - BgB) * D);
        end;
        for Y := Y0 to Y1 do
        begin
          Row := Bitmap.ScanLine[Y];
          M := @Glyphs[Best].Mask[(Y - Y0) * Cw];
          for X := X0 to X1 do
          begin
            A := M^;
            Inc(M);
            if A = 0 then Continue;
            Px := @Row[X];
            Px.R := BgR + (FgR - BgR) * A div 255;
            Px.G := BgG + (FgG - BgG) * A div 255;
            Px.B := BgB + (FgB - BgB) * A div 255;
          end;
        end;
      end;
    end;
  finally
    Src.Free;
  end;
end;

{ Okno }

function NewLabel(AOwner: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

function NewCombo(AOwner: TWinControl; const Items: array of string;
  AIndex: Integer; AEvent: TNotifyEvent): TComboBox;
var
  S: string;
begin
  Result := TComboBox.Create(AOwner);
  Result.Parent := AOwner;
  Result.Style := csDropDownList;
  for S in Items do
    Result.Items.Add(T(S));
  Result.ItemIndex := AIndex;
  Result.OnChange := AEvent;
end;

constructor TAsciiArtForm.Create(AOwner: TComponent; ABmp: TBitmap);
begin
  inherited CreateNew(AOwner);
  FSrc := ABmp;
  FMinSide := Min(ABmp.Width, ABmp.Height);
  Caption := T('Image from letters');
  // jak FitPreviewToDialog w oknach z .dfm: bez tego podglad migal przy
  // ruchu suwakiem (tlo kasowane przed kazdym rysowaniem)
  DoubleBuffered := True;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  FCrop := TBitmap.Create;
  FCenter := TBitmap.Create;
  FShown := TBitmap.Create;
  FWorking := TBitmap.Create;

  pboxPreview := TPaintBox.Create(Self);
  pboxPreview.Parent := Self;
  pboxPreview.OnPaint := PreviewPaint;

  lblSize := NewLabel(Self, T('Character size') + LabelColon);
  tbSize := TTrackBar.Create(Self);
  tbSize.Parent := Self;
  tbSize.Min := 0;
  tbSize.Max := 100;
  tbSize.Position := gAscii.Size;
  tbSize.OnChange := ControlChange;
  lblSizeVal := NewLabel(Self, '');

  lblChars := NewLabel(Self, T('Characters') + LabelColon);
  cbChars := NewCombo(Self, cAsciiCharSets, gAscii.CharSet, ControlChange);
  lblChars.FocusControl := cbChars;
  lblColours := NewLabel(Self, T('Colours') + LabelColon);
  cbColours := NewCombo(Self, cAsciiColours, gAscii.Colours, ControlChange);
  lblColours.FocusControl := cbColours;
  chk100 := TCheckBox.Create(Self);
  chk100.Parent := Self;
  chk100.Caption := '100%';
  chk100.Checked := gAscii100;
  chk100.OnClick := ControlChange;

  btnOK := TButton.Create(Self);
  btnOK.Parent := Self;
  btnOK.Caption := T('OK');
  btnOK.ModalResult := mrOk;
  btnOK.Default := True;

  btnCancel := TButton.Create(Self);
  btnCancel.Parent := Self;
  btnCancel.Caption := T('Cancel');
  btnCancel.ModalResult := mrCancel;
  btnCancel.Cancel := True;
end;

destructor TAsciiArtForm.Destroy;
begin
  FCrop.Free;
  FCenter.Free;
  FShown.Free;
  FWorking.Free;
  inherited;
end;

procedure TAsciiArtForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
  MakeCrop;
  ApplyPreview;
  ActiveControl := tbSize;
end;

function TAsciiArtForm.Params: TAsciiParams;
begin
  Result.Size := tbSize.Position;
  Result.CharSet := Max(0, cbChars.ItemIndex);
  Result.Colours := Max(0, cbColours.ItemIndex);
end;

// Cale zdjecie pomniejszone najwyzej do cPreviewMax na dluzszym boku: efekt
// liczony na tej kopii znakami przeskalowanymi w tej samej proporcji, potem
// pomniejszany do pola podgladu - widac cale zdjecie tak jak po OK
// (srodek w skali 100% byl nieczytelny, 2026-12-21).
procedure TAsciiArtForm.MakeCrop;
const
  cPreviewMax = 1600;
var
  CW, CH: Integer;
begin
  FScale := Min(1.0, cPreviewMax / Max(FSrc.Width, FSrc.Height));
  CW := Max(1, Round(FSrc.Width * FScale));
  CH := Max(1, Round(FSrc.Height * FScale));
  FCrop.PixelFormat := pf24bit;
  FCrop.SetSize(CW, CH);
  SetStretchBltMode(FCrop.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FCrop.Canvas.Handle, 0, 0, nil);
  FCrop.Canvas.StretchDraw(Rect(0, 0, CW, CH), FSrc);
  // pole 100%: srodek zdjecia wielkosci pola podgladu, prawdziwe litery
  CW := Max(1, Min(FSrc.Width, pboxPreview.Width));
  CH := Max(1, Min(FSrc.Height, pboxPreview.Height));
  FCenter.PixelFormat := pf24bit;
  FCenter.SetSize(CW, CH);
  BitBlt(FCenter.Canvas.Handle, 0, 0, CW, CH, FSrc.Canvas.Handle,
    (FSrc.Width - CW) div 2, (FSrc.Height - CH) div 2, SRCCOPY);
end;

procedure TAsciiArtForm.ControlChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TAsciiArtForm.ApplyPreview;
var
  Sc: Double;
begin
  if (FCrop = nil) or (FCrop.Width = 0) or (chk100 = nil) then Exit;
  lblSizeVal.Caption := IntToStr(AsciiCharPx(FMinSide, tbSize.Position)) + ' px';
  if chk100.Checked then
  begin
    FWorking.Assign(FCenter);
    DoAsciiArt(FWorking, Params, AsciiCharPx(FMinSide, tbSize.Position));
  end
  else
  begin
    FWorking.Assign(FCrop);
    DoAsciiArt(FWorking, Params,
      Round(AsciiCharPx(FMinSide, tbSize.Position) * FScale));
  end;
  // pomniejszenie raz tutaj, nie w kazdym OnPaint
  Sc := Min(1.0, Min(pboxPreview.Width / FWorking.Width,
    pboxPreview.Height / FWorking.Height));
  FShown.PixelFormat := pf24bit;
  FShown.SetSize(Max(1, Round(FWorking.Width * Sc)),
    Max(1, Round(FWorking.Height * Sc)));
  SetStretchBltMode(FShown.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FShown.Canvas.Handle, 0, 0, nil);
  FShown.Canvas.StretchDraw(Rect(0, 0, FShown.Width, FShown.Height), FWorking);
  pboxPreview.Invalidate;
end;

// Tlo tylko wokol obrazu (ExcludeClipRect) - pole nie jest najpierw
// zamalowywane w calosci, co dawalo migniecie przy ruchu suwakiem.
procedure TAsciiArtForm.PreviewPaint(Sender: TObject);
var
  X, Y: Integer;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    if (FShown = nil) or (FShown.Width <= 1) then
    begin
      FillRect(pboxPreview.ClientRect);
      Exit;
    end;
    X := (pboxPreview.Width - FShown.Width) div 2;
    Y := (pboxPreview.Height - FShown.Height) div 2;
    Draw(X, Y, FShown);
    ExcludeClipRect(Handle, X, Y, X + FShown.Width, Y + FShown.Height);
    FillRect(pboxPreview.ClientRect);
  end;
end;

// Uklad jak Ramka z danymi EXIF: suwak z etykieta nad nim, listy z etykieta
// obok, podglad z prawej.
procedure TAsciiArtForm.RefitButtons;
var
  M, Y, TH, BarW, ValW, ColW, BarH, LblW, CbW, I: Integer;
begin
  inherited;
  if btnCancel = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  ValW := Canvas.TextWidth('000 px') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 14;
  LblW := Max(Canvas.TextWidth(lblChars.Caption),
    Canvas.TextWidth(lblColours.Caption)) + CtrlGap * 2;
  CbW := 0;
  for I := 0 to cbChars.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbChars.Items[I]));
  for I := 0 to cbColours.Items.Count - 1 do
    CbW := Max(CbW, Canvas.TextWidth(cbColours.Items[I]));
  CbW := CbW + TH * 2 + CtrlGap * 2;
  ColW := Max(BarW + CtrlGap + ValW,
    Max(Canvas.TextWidth(lblSize.Caption), LblW + CbW));
  BarW := ColW - CtrlGap - ValW;
  BarH := TH + CtrlGap * 2;

  Y := M;
  lblSize.SetBounds(M, Y, Canvas.TextWidth(lblSize.Caption), TH);
  Y := Y + TH + CtrlGap;
  tbSize.SetBounds(M, Y, BarW, BarH);
  lblSizeVal.AutoSize := False;
  lblSizeVal.Alignment := taRightJustify;
  lblSizeVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + SectionGap;
  cbChars.SetBounds(M + LblW, Y, ColW - LblW, cbChars.Height);
  lblChars.SetBounds(M, Y + (cbChars.Height - TH) div 2,
    Canvas.TextWidth(lblChars.Caption), TH);
  Y := Y + cbChars.Height + RowGap;
  cbColours.SetBounds(M + LblW, Y, ColW - LblW, cbColours.Height);
  lblColours.SetBounds(M, Y + (cbColours.Height - TH) div 2,
    Canvas.TextWidth(lblColours.Caption), TH);
  Y := Y + cbColours.Height + SectionGap;
  chk100.SetBounds(M, Y, Canvas.TextWidth(chk100.Caption) + TH * 2,
    TH + CtrlGap * 2);
  Y := Y + chk100.Height + SectionGap;

  pboxPreview.SetBounds(M + ColW + M * 2, M, TH * 22, TH * 16);
  FitButtonGroup([btnOK, btnCancel]);
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

function ShowAsciiArtDlg(ABmp: TBitmap; out AElapsed: Double): Boolean;
var
  F: TAsciiArtForm;
  SW: TStopwatch;
  P: TAsciiParams;
begin
  Result := False;
  AElapsed := 0;
  gMacroPending.Code := '';
  if (ABmp = nil) or (ABmp.Width = 0) then Exit;
  F := TAsciiArtForm.Create(nil, ABmp);
  try
    F.ShowModal;
    gAscii100 := F.chk100.Checked;
    if F.ModalResult <> mrOk then Exit;
    P := F.Params;
  finally
    F.Free;
  end;
  gAscii := P;
  Screen.Cursor := crHourGlass;
  try
    SW := TStopwatch.StartNew;
    DoAsciiArt(ABmp, P);
    AElapsed := SW.Elapsed.TotalSeconds;
  finally
    Screen.Cursor := crDefault;
  end;
  gMacroPending.Code := 'ASCIIART';
  gMacroPending.Params := AsciiParamsStr(P);
  Result := True;
end;

end.
