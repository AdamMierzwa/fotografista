unit frmExifFrameDlg;

// Ramka z danymi EXIF (2026-12-21, PhotoImpact 12 s. 118-119, Photo Frame
// z tekstem EXIF): pas wokol zdjecia, u dolu dwa wiersze - aparat i obiektyw,
// pod spodem ogniskowa, przyslona, czas i ISO. Dane z pliku zrodlowego, tak
// jak w oknie informacji o obrazie (GDI+, a WebP/HEIC/AVIF/PNG/TIFF przez
// ReadExifTiffStream). Margines i napis w procentach krotszego boku. Poza
// makrami: kazde zdjecie ma inne dane. Ustawienia pamietane do zamkniecia
// programu. Okno tworzone w kodzie (wzorzec frmHiddenMessageDlg).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, uI18n, uTitleBar;

type
  TExifFrameForm = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblMargin: TLabel;
    tbMargin: TTrackBar;
    lblMarginVal: TLabel;
    lblText: TLabel;
    tbText: TTrackBar;
    lblTextVal: TLabel;
    lblColor: TLabel;
    cbColor: TComboBox;
    btnOK: TButton;
    btnCancel: TButton;
  private
    FLine1, FLine2: string;
    FOriginal: TBitmap;
    FWorking: TBitmap;
    procedure ControlChange(Sender: TObject);
    procedure PreviewPaint(Sender: TObject);
    procedure ApplyPreview;
  public
    constructor Create(AOwner: TComponent; ABmp: TBitmap;
      const ALine1, ALine2: string); reintroduce;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
  end;

// Dwa wiersze podpisu z EXIF pliku: aparat i obiektyw; ogniskowa, przyslona,
// czas, ISO. False, gdy plik nie ma zadnej z tych danych.
function ReadExifCaption(const APath: string; out ALine1, ALine2: string): Boolean;
// Szerokosci pasow w pikselach (jak CanvasMargins) dla obrazu W x H.
procedure ExifFrameMargins(W, H, MarginPct, TextPermil, Lines: Integer;
  out L, T, R, B: Integer);
procedure DoExifFrame(Bitmap: TBitmap; MarginPct, TextPermil: Integer;
  Black: Boolean; const ALine1, ALine2: string);
// Krok makra EXIFFRAME: sam styl ramki (margines|napis|czarna 0/1),
// podpis czytany z kazdego pliku osobno. ExifFrameLastParams = styl
// z ostatniego OK w oknie.
function ExifFrameLastParams: string;
procedure ExifFrameFromParams(const Params: string; out MarginPct,
  TextPermil: Integer; out Black: Boolean);
function ExifFrameMacroDetails(const Params: string): TArray<string>;
// Maska przezroczystosci wsadu: te same pasy co ramka, kolor bialy (kryjacy).
procedure PadExifFrameMask(Mask: TBitmap; MarginPct, TextPermil,
  Lines: Integer);
// Okno; True = OK, ramka jest juz w ABmp; L..B do poszerzenia masek.
function ShowExifFrameDlg(ABmp: TBitmap; const ALine1, ALine2: string;
  out L, T, R, B: Integer; out AElapsed: Double): Boolean;

implementation

uses
  System.Diagnostics, Winapi.GDIPAPI, Winapi.GDIPOBJ, uImageIO;

var
  gExifMargin: Integer = 3;     // margines: procent krotszego boku
  gExifText: Integer = 25;      // wysokosc napisu: promile krotszego boku
  gExifBlack: Boolean = False;

{ Odczyt EXIF }

function ReadExifCaption(const APath: string; out ALine1, ALine2: string): Boolean;
var
  Img: TGPImage;
  MS: TMemoryStream;
  Ext: string;
  Inv: TFormatSettings;

  function Prop(Id: Cardinal; out Typ: Word; out B: TBytes): Boolean;
  var
    Sz: UINT;
    P: PPropertyItem;
  begin
    Result := False;
    Typ := 0;
    B := nil;
    Sz := Img.GetPropertyItemSize(Id);
    if Sz = 0 then Exit;
    GetMem(P, Sz);
    try
      if Img.GetPropertyItem(Id, Sz, P) <> Ok then Exit;
      if (P.value = nil) or (P.length = 0) then Exit;
      Typ := P.type_;
      SetLength(B, P.length);
      Move(P.value^, B[0], P.length);
      Result := True;
    finally
      FreeMem(P);
    end;
  end;

  function Ascii(Id: Cardinal): string;
  var
    Typ: Word;
    B: TBytes;
    I: Integer;
  begin
    Result := '';
    if not Prop(Id, Typ, B) or (Typ <> PropertyTagTypeASCII) then Exit;
    I := 0;
    while (I < Length(B)) and (B[I] <> 0) do
      Inc(I);
    Result := Trim(TEncoding.ANSI.GetString(B, 0, I));
  end;

  // pierwszy ulamek bez znaku; False, gdy brak albo mianownik 0
  function Rational(Id: Cardinal; out V: Double; out ANum, ADen: Cardinal): Boolean;
  var
    Typ: Word;
    B: TBytes;
  begin
    Result := False;
    V := 0;
    ANum := 0;
    ADen := 0;
    if not Prop(Id, Typ, B) or (Typ <> PropertyTagTypeRational) or
      (Length(B) < 8) then Exit;
    ANum := PCardinal(@B[0])^;
    ADen := PCardinal(@B[4])^;
    if (ADen = 0) or (ANum = 0) then Exit;
    V := ANum / ADen;
    Result := True;
  end;

  function Num(V: Double; Decimals: Integer): string;
  begin
    Result := FloatToStrF(RoundTo(V, -Decimals), ffGeneral, 15, 0, Inv);
  end;

  procedure Add(var S: string; const Part: string);
  begin
    if Part = '' then Exit;
    if S <> '' then
      S := S + '   ';
    S := S + Part;
  end;

var
  Make, Model, Lens, Cam, W1: string;
  V: Double;
  N, D: Cardinal;
  Typ: Word;
  B: TBytes;
  Iso: Integer;
begin
  ALine1 := '';
  ALine2 := '';
  Result := False;
  if (APath = '') or not FileExists(APath) then Exit;
  Inv := TFormatSettings.Invariant;
  Ext := LowerCase(ExtractFileExt(APath));
  MS := nil;
  Img := nil;
  try
    try
      if (Ext = '.webp') or (Ext = '.heic') or (Ext = '.heif') or
        (Ext = '.avif') or (Ext = '.png') or (Ext = '.tif') or (Ext = '.tiff') or
        (Ext = '.jxl') or IsRawFile(APath) then
      begin
        MS := ReadExifTiffStream(APath);
        if MS = nil then Exit;
        Img := TGPImage.Create(TStreamAdapter.Create(MS, soReference));
      end
      else
        Img := TGPImage.Create(APath);
      if Img.GetLastStatus <> Ok then Exit;

      // aparat: model zwykle zaczyna sie od marki (Canon EOS..., NIKON D...)
      Make := Ascii($010F);
      Model := Ascii($0110);
      W1 := Make;
      if Pos(' ', W1) > 0 then
        W1 := Copy(W1, 1, Pos(' ', W1) - 1);
      if (Model <> '') and (W1 <> '') and
        SameText(Copy(Model, 1, Length(W1)), W1) then
        Cam := Model
      else
        Cam := Trim(Make + ' ' + Model);
      Lens := Ascii($A434);
      ALine1 := Cam;
      if (Lens <> '') and (Lens <> Cam) then
        if ALine1 <> '' then
          ALine1 := ALine1 + ' · ' + Lens
        else
          ALine1 := Lens;

      // ogniskowa, przyslona, czas, ISO - liczby z kropka (jak w oknie
      // informacji: EXIF bez tlumaczen)
      if Rational($920A, V, N, D) then
        Add(ALine2, Num(V, IfThen(V < 10, 1, 0)) + ' mm');
      if Rational($829D, V, N, D) then
        Add(ALine2, 'f/' + Num(V, 1));
      if Rational($829A, V, N, D) then
        if V < 0.25 then
          Add(ALine2, '1/' + IntToStr(Round(1 / V)) + ' s')
        else
          Add(ALine2, Num(V, 1) + ' s');
      if Prop($8827, Typ, B) then
      begin
        Iso := 0;
        if (Typ = PropertyTagTypeShort) and (Length(B) >= 2) then
          Iso := PWord(@B[0])^
        else if (Typ = PropertyTagTypeLong) and (Length(B) >= 4) then
          Iso := Integer(PCardinal(@B[0])^);
        if Iso > 0 then
          Add(ALine2, 'ISO ' + IntToStr(Iso));
      end;
    except
      ALine1 := '';
      ALine2 := '';
    end;
  finally
    Img.Free;
    MS.Free;
  end;
  Result := (ALine1 <> '') or (ALine2 <> '');
end;

{ Ramka }

function LineCount(const ALine1, ALine2: string): Integer;
begin
  Result := Ord(ALine1 <> '') + Ord(ALine2 <> '');
end;

// wysokosc liter w pikselach
function TextPx(W, H, TextPermil: Integer): Integer;
begin
  Result := Max(6, Round(Min(W, H) * EnsureRange(TextPermil, 10, 50) / 1000));
end;

procedure ExifFrameMargins(W, H, MarginPct, TextPermil, Lines: Integer;
  out L, T, R, B: Integer);
var
  Th: Integer;
begin
  L := Round(Min(W, H) * EnsureRange(MarginPct, 0, 10) / 100);
  T := L;
  R := L;
  Th := TextPx(W, H, TextPermil);
  // napis: wiersze co 1,5 wysokosci, nad i pod nim po 0,9
  B := L + Round(Th * (1.5 * Max(1, Lines) + 1.3));
end;

procedure DoExifFrame(Bitmap: TBitmap; MarginPct, TextPermil: Integer;
  Black: Boolean; const ALine1, ALine2: string);
var
  L, T, R, B, Th, N, Y, MaxW: Integer;
  New: TBitmap;

  procedure DrawLine(const S: string; Color: TColor; Bold: Boolean);
  var
    Px: Integer;
  begin
    if S = '' then Exit;
    Px := Th;
    New.Canvas.Font.Height := -Px;
    if Bold then
      New.Canvas.Font.Style := [fsBold]
    else
      New.Canvas.Font.Style := [];
    // za dlugi wiersz (dlugi opis obiektywu, waskie zdjecie) - mniejsze litery
    while (New.Canvas.TextWidth(S) > MaxW) and (Px > 6) do
    begin
      Px := Px * 9 div 10;
      New.Canvas.Font.Height := -Px;
    end;
    New.Canvas.Font.Color := Color;
    New.Canvas.TextOut((New.Width - New.Canvas.TextWidth(S)) div 2,
      Y + (Th - Px) div 2, S);
    Y := Y + Round(Th * 1.5);
  end;

begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  N := LineCount(ALine1, ALine2);
  if N = 0 then Exit;
  ExifFrameMargins(Bitmap.Width, Bitmap.Height, MarginPct, TextPermil, N,
    L, T, R, B);
  Th := TextPx(Bitmap.Width, Bitmap.Height, TextPermil);
  New := TBitmap.Create;
  try
    New.PixelFormat := Bitmap.PixelFormat;
    New.SetSize(Bitmap.Width + L + R, Bitmap.Height + T + B);
    if Black then
      New.Canvas.Brush.Color := clBlack
    else
      New.Canvas.Brush.Color := clWhite;
    New.Canvas.FillRect(Rect(0, 0, New.Width, New.Height));
    BitBlt(New.Canvas.Handle, L, T, Bitmap.Width, Bitmap.Height,
      Bitmap.Canvas.Handle, 0, 0, SRCCOPY);
    New.Canvas.Brush.Style := bsClear;
    New.Canvas.Font.Name := 'Segoe UI';
    // bez ClearType: kolorowe obwodki liter zostalyby w pikselach zdjecia
    New.Canvas.Font.Quality := fqAntialiased;
    MaxW := New.Width - Max(2 * L, Th * 2);
    // blok wierszy na srodku pasa pod zdjeciem
    Y := T + Bitmap.Height +
      (B - Round(Th * 1.5 * N - Th * 0.5)) div 2;
    if Black then
    begin
      DrawLine(ALine1, TColor($E8E8E8), True);
      DrawLine(ALine2, TColor($A8A8A8), False);
    end
    else
    begin
      DrawLine(ALine1, TColor($303030), True);
      DrawLine(ALine2, TColor($707070), False);
    end;
    Bitmap.Assign(New);
  finally
    New.Free;
  end;
end;

{ TExifFrameForm }

function NewLabel(AOwner: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

function NewBar(AOwner: TWinControl; AMin, AMax, APos: Integer;
  AEvent: TNotifyEvent): TTrackBar;
begin
  Result := TTrackBar.Create(AOwner);
  Result.Parent := AOwner;
  Result.Min := AMin;
  Result.Max := AMax;
  Result.Position := APos;
  Result.OnChange := AEvent;
end;

constructor TExifFrameForm.Create(AOwner: TComponent; ABmp: TBitmap;
  const ALine1, ALine2: string);
var
  Scale: Double;
  PW, PH: Integer;
begin
  inherited CreateNew(AOwner);
  FLine1 := ALine1;
  FLine2 := ALine2;
  Caption := T('EXIF data frame');
  // jak FitPreviewToDialog w oknach z .dfm: bez tego podglad migal przy
  // ruchu suwakiem (tlo kasowane przed kazdym rysowaniem)
  DoubleBuffered := True;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;

  // podglad na pomniejszonej kopii: margines i napis w procentach - ta sama
  // proporcja co na pelnym obrazie
  Scale := Min(1.0, Min(420.0 / ABmp.Width, 420.0 / ABmp.Height));
  PW := Max(1, Round(ABmp.Width * Scale));
  PH := Max(1, Round(ABmp.Height * Scale));
  FOriginal := TBitmap.Create;
  FOriginal.PixelFormat := pf24bit;
  FOriginal.SetSize(PW, PH);
  SetStretchBltMode(FOriginal.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FOriginal.Canvas.Handle, 0, 0, nil);
  FOriginal.Canvas.StretchDraw(Rect(0, 0, PW, PH), ABmp);
  FWorking := TBitmap.Create;

  pboxPreview := TPaintBox.Create(Self);
  pboxPreview.Parent := Self;
  pboxPreview.OnPaint := PreviewPaint;

  lblMargin := NewLabel(Self, T('Margin') + LabelColon);
  tbMargin := NewBar(Self, 0, 10, gExifMargin, ControlChange);
  lblMarginVal := NewLabel(Self, '');
  lblText := NewLabel(Self, T('Text size') + LabelColon);
  tbText := NewBar(Self, 10, 50, gExifText, ControlChange);
  lblTextVal := NewLabel(Self, '');

  lblColor := NewLabel(Self, T('Frame colour') + LabelColon);
  cbColor := TComboBox.Create(Self);
  cbColor.Parent := Self;
  cbColor.Style := csDropDownList;
  cbColor.Items.Add(T('White'));
  cbColor.Items.Add(T('Black'));
  cbColor.ItemIndex := Ord(gExifBlack);
  cbColor.OnChange := ControlChange;
  lblColor.FocusControl := cbColor;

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

  ApplyPreview;
end;

destructor TExifFrameForm.Destroy;
begin
  FOriginal.Free;
  FWorking.Free;
  inherited;
end;

procedure TExifFrameForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
  ActiveControl := tbMargin;
end;

procedure TExifFrameForm.ControlChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TExifFrameForm.ApplyPreview;
begin
  if (FOriginal = nil) or (FWorking = nil) then Exit;
  lblMarginVal.Caption := IntToStr(tbMargin.Position) + '%';
  lblTextVal.Caption := FormatFloat('0.0', tbText.Position / 10) + '%';
  FWorking.Assign(FOriginal);
  DoExifFrame(FWorking, tbMargin.Position, tbText.Position,
    cbColor.ItemIndex = 1, FLine1, FLine2);
  if pboxPreview <> nil then
    pboxPreview.Invalidate;
end;

procedure TExifFrameForm.PreviewPaint(Sender: TObject);
var
  TW, TH, NW, NH: Integer;
  Sc: Double;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    if (FWorking = nil) or (FWorking.Width = 0) or (FWorking.Height = 0) then
    begin
      FillRect(pboxPreview.ClientRect);
      Exit;
    end;
    TW := pboxPreview.ClientWidth;
    TH := pboxPreview.ClientHeight;
    Sc := Min(1.0, Min(TW / FWorking.Width, TH / FWorking.Height));
    NW := Round(FWorking.Width * Sc);
    NH := Round(FWorking.Height * Sc);
    SetStretchBltMode(Handle, HALFTONE);
    SetBrushOrgEx(Handle, 0, 0, nil);
    StretchDraw(Rect((TW - NW) div 2, (TH - NH) div 2,
      (TW - NW) div 2 + NW, (TH - NH) div 2 + NH), FWorking);
    // tlo tylko wokol obrazu - bez zamalowania calego pola (migniecie)
    ExcludeClipRect(Handle, (TW - NW) div 2, (TH - NH) div 2,
      (TW - NW) div 2 + NW, (TH - NH) div 2 + NH);
    FillRect(pboxPreview.ClientRect);
  end;
end;

// Uklad zwarty jak Rozmiar plotna: etykieta nad suwakiem, odczyt w wierszu
// suwaka, kolor ramki etykieta obok listy; podglad z prawej.
procedure TExifFrameForm.RefitButtons;
var
  M, Y, TH, BarW, ValW, ColW, BarH, CbX: Integer;
begin
  inherited;
  if btnCancel = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  ValW := Canvas.TextWidth('10.0%') + CtrlGap * 2;
  BarW := Canvas.TextWidth('W') * 14;
  CbX := Canvas.TextWidth(lblColor.Caption) + CtrlGap * 2;
  cbColor.Width := Max(Canvas.TextWidth(cbColor.Items[0]),
    Canvas.TextWidth(cbColor.Items[1])) + TH * 2 + CtrlGap * 2;
  ColW := Max(BarW + CtrlGap + ValW,
    Max(Max(Canvas.TextWidth(lblMargin.Caption), Canvas.TextWidth(lblText.Caption)),
    CbX + cbColor.Width));
  BarW := ColW - CtrlGap - ValW;
  BarH := TH + CtrlGap * 2;

  Y := M;
  lblMargin.SetBounds(M, Y, Canvas.TextWidth(lblMargin.Caption), TH);
  Y := Y + TH + CtrlGap;
  tbMargin.SetBounds(M, Y, BarW, BarH);
  lblMarginVal.AutoSize := False;
  lblMarginVal.Alignment := taRightJustify;
  lblMarginVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + RowGap;
  lblText.SetBounds(M, Y, Canvas.TextWidth(lblText.Caption), TH);
  Y := Y + TH + CtrlGap;
  tbText.SetBounds(M, Y, BarW, BarH);
  lblTextVal.AutoSize := False;
  lblTextVal.Alignment := taRightJustify;
  lblTextVal.SetBounds(M + ColW - ValW, Y + (BarH - TH) div 2, ValW, TH + 2);
  Y := Y + BarH + SectionGap;
  cbColor.SetBounds(M + CbX, Y, cbColor.Width, cbColor.Height);
  lblColor.SetBounds(M, Y + (cbColor.Height - TH) div 2,
    Canvas.TextWidth(lblColor.Caption), TH);
  Y := Y + cbColor.Height + SectionGap;

  pboxPreview.SetBounds(M + ColW + M * 2, M, TH * 18, TH * 15);
  FitButtonGroup([btnOK, btnCancel]);
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

function ExifFrameLastParams: string;
begin
  Result := IntToStr(gExifMargin) + '|' + IntToStr(gExifText) + '|' +
    IntToStr(Ord(gExifBlack));
end;

procedure ExifFrameFromParams(const Params: string; out MarginPct,
  TextPermil: Integer; out Black: Boolean);
var
  P: TArray<string>;
begin
  P := Params.Split(['|']);
  MarginPct := 3;
  TextPermil := 25;
  Black := False;
  if Length(P) > 0 then MarginPct := EnsureRange(StrToIntDef(P[0], 3), 0, 10);
  if Length(P) > 1 then TextPermil := EnsureRange(StrToIntDef(P[1], 25), 10, 50);
  if Length(P) > 2 then Black := P[2] = '1';
end;

function ExifFrameMacroDetails(const Params: string): TArray<string>;
var
  M, Tx: Integer;
  Bl: Boolean;
  C: string;
begin
  ExifFrameFromParams(Params, M, Tx, Bl);
  if Bl then C := T('Black') else C := T('White');
  // odczyty jak w oknie (ApplyPreview)
  Result := [T('Margin') + LabelColon + IntToStr(M) + '%',
    T('Text size') + LabelColon + FormatFloat('0.0', Tx / 10) + '%',
    T('Frame colour') + LabelColon + C];
end;

procedure PadExifFrameMask(Mask: TBitmap; MarginPct, TextPermil,
  Lines: Integer);
var
  L, T, R, B: Integer;
  New: TBitmap;
begin
  if (Mask = nil) or (Mask.Width = 0) or (Mask.Height = 0) or
    (Lines = 0) then Exit;
  ExifFrameMargins(Mask.Width, Mask.Height, MarginPct, TextPermil, Lines,
    L, T, R, B);
  New := TBitmap.Create;
  try
    New.PixelFormat := Mask.PixelFormat;
    New.SetSize(Mask.Width + L + R, Mask.Height + T + B);
    New.Canvas.Brush.Color := clWhite;
    New.Canvas.FillRect(Rect(0, 0, New.Width, New.Height));
    BitBlt(New.Canvas.Handle, L, T, Mask.Width, Mask.Height,
      Mask.Canvas.Handle, 0, 0, SRCCOPY);
    Mask.Assign(New);
  finally
    New.Free;
  end;
end;

function ShowExifFrameDlg(ABmp: TBitmap; const ALine1, ALine2: string;
  out L, T, R, B: Integer; out AElapsed: Double): Boolean;
var
  F: TExifFrameForm;
  SW: TStopwatch;
begin
  Result := False;
  L := 0; T := 0; R := 0; B := 0;
  AElapsed := 0;
  if (ABmp = nil) or (ABmp.Width = 0) or
    (LineCount(ALine1, ALine2) = 0) then Exit;
  F := TExifFrameForm.Create(nil, ABmp, ALine1, ALine2);
  try
    if F.ShowModal <> mrOk then Exit;
    gExifMargin := F.tbMargin.Position;
    gExifText := F.tbText.Position;
    gExifBlack := F.cbColor.ItemIndex = 1;
    Screen.Cursor := crHourGlass;
    try
      SW := TStopwatch.StartNew;
      ExifFrameMargins(ABmp.Width, ABmp.Height, gExifMargin, gExifText,
        LineCount(ALine1, ALine2), L, T, R, B);
      DoExifFrame(ABmp, gExifMargin, gExifText, gExifBlack, ALine1, ALine2);
      AElapsed := SW.Elapsed.TotalSeconds;
      Result := True;
    finally
      Screen.Cursor := crDefault;
    end;
  finally
    F.Free;
  end;
end;

end.
