unit frmTshirtDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTshirt, uI18n, uTitleBar,
  uPixelEngine, uScreenSetup;

type
  // Watek licznika wysp: mapa kolorow calego zdjecia i wielkosci jego plam
  // (TshirtRegionSizes) na wlasnej kopii obrazu; bez metod VCL (Canvas).
  TIslandWorker = class(TThread)
  private
    FBmp: TBitmap;
    FPalette: TShirtColors;
  public
    Gen: Integer;              // numer palety, dla ktorej liczono
    Sizes: TArray<Integer>;    // wynik (posortowane rosnaco)
    constructor Create(ASource: TBitmap; const APalette: TShirtColors; AGen: Integer);
    destructor Destroy; override;
    procedure Execute; override;
  end;

  TTshirtDlg = class(TFotoForm)
    grpStage1: TGroupBox;
    grpStage2: TGroupBox;
    grpStage3: TGroupBox;
    grpStage4: TGroupBox;
    lblColors: TLabel;
    cmbColors: TComboBox;
    swInk0: TShape;
    lblPal0: TLabel;
    btnInk0: TButton;
    lblInk0: TLabel;
    swInk1: TShape;
    lblPal1: TLabel;
    btnInk1: TButton;
    lblInk1: TLabel;
    swInk2: TShape;
    lblPal2: TLabel;
    btnInk2: TButton;
    lblInk2: TLabel;
    swInk3: TShape;
    lblPal3: TLabel;
    btnInk3: TButton;
    lblInk3: TLabel;
    swInk4: TShape;
    lblPal4: TLabel;
    btnInk4: TButton;
    lblInk4: TLabel;
    swInk5: TShape;
    lblPal5: TLabel;
    btnInk5: TButton;
    lblInk5: TLabel;
    lblMinArea: TLabel;
    tbMinArea: TTrackBar;
    lblMinVal: TLabel;
    chkRaster: TCheckBox;
    lblCellMult: TLabel;
    tbCellMult: TTrackBar;
    lblCellMultVal: TLabel;
    lblCleanCount: TLabel;
    pboxPreview: TPaintBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure cmbColorsChange(Sender: TObject);
    procedure btnInk0Click(Sender: TObject);
    procedure btnInk1Click(Sender: TObject);
    procedure btnInk2Click(Sender: TObject);
    procedure btnInk3Click(Sender: TObject);
    procedure btnInk4Click(Sender: TObject);
    procedure btnInk5Click(Sender: TObject);
    procedure tbMinAreaChange(Sender: TObject);
    procedure chkRasterClick(Sender: TObject);
    procedure tbCellMultChange(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  public
    procedure RefitButtons; override;
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FInks: TShirtColors;
    // Paleta oryginalu (TshirtExtractPalette): DZIELI obraz na plamy. FInks tylko
    // koloruje plame J farba J - wymiana farby nie zmienia podzialu (oba tryby).
    // FPaletteN = liczba kolorow, dla ktorej paleta jest policzona.
    FPalette: TShirtColors;
    FPaletteN: Integer;
    // FPicked[J]: farba J wybrana recznie (Wybierz) - tylko takie trafiaja do
    // kroku makra; pozostale to kolory palety zdjecia, na ktorym makro dziala
    FPicked: array of Boolean;
    // Wielkosci plam calego zdjecia (TshirtRegionSizes) dla licznika wysp,
    // liczone w tle (TIslandWorker) po kazdej nowej palecie. FRegionValid =
    // gotowe dla obecnej palety (FIslandGen).
    FRegionSizes: TArray<Integer>;
    FRegionValid: Boolean;
    FIslandGen: Integer;
    FIslandWorker: TIslandWorker;
    FIslandTimer: TTimer;
    FScreen: TScreenSetupBox;   // kat sita, sito w lpi, kartka (etap 4)
    procedure ScreenChange(Sender: TObject);
    procedure EnsurePalette(Bitmap: TBitmap; N: Integer);
    procedure StartIslandWork;
    procedure StopIslandWork;
    procedure IslandTimerTick(Sender: TObject);
    procedure UpdateIslandCount;
    procedure PickInk(I: Integer);
    function MacroInksStr: string;
    procedure RunPreview(Bitmap: TBitmap);
    procedure UpdateMapping;
    procedure ApplyPreview;
    procedure ApplyFull;
    procedure LayoutDialog(pw, ph: Integer);
    function GetCellMultValue: Double;
  end;

function ShowTshirtDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
// Krok makra TSHIRT: paleta liczona od nowa z miniatury 400 px (jak w oknie),
// farby = kolory palety. CellPos = pozycja suwaka mnoznika 1..16 (x0,25).
// Inks[J]: farba J wybrana recznie w oknie (liczba TColor) albo '' = kolor
// palety; brak (stare makra) = same kolory palety.
procedure DoTshirt(Bitmap: TBitmap; N: Integer; Raster: Boolean; CellPos, MinArea: Integer;
  const Setup: TScreenSetup; const Inks: TArray<string> = nil);

implementation

uses
  uMacros, uEffectScale, uColorPicker;

{$R *.dfm}

// "Min. obszar" dotyczy pikseli zdjecia (wynik jak w 1.8.0). Nawigator jest
// zmniejszony, wiec dostaje prog zmniejszony o kwadrat skali - pokazuje to,
// co da OK (2026-12-13). Wartosc <= 1 = bez czyszczenia.
function TshirtNavMinArea(NavW, SrcW, MinArea: Integer): Integer;
var
  Scale: Double;
begin
  Result := MinArea;
  if (MinArea <= 1) or (NavW <= 0) or (SrcW <= NavW) then Exit;
  Scale := NavW / SrcW;
  Result := Round(MinArea * Sqr(Scale));
end;

procedure DoTshirt(Bitmap: TBitmap; N: Integer; Raster: Boolean; CellPos, MinArea: Integer;
  const Setup: TScreenSetup; const Inks: TArray<string>);
var
  Scale: Double;
  pw, ph, J: Integer;
  Small: TBitmap;
  Pal, InkCols: TShirtColors;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
  if Scale > 1.0 then Scale := 1.0;
  pw := Max(1, Round(Bitmap.Width * Scale));
  ph := Max(1, Round(Bitmap.Height * Scale));
  Small := TBitmap.Create;
  try
    Small.PixelFormat := pf24bit;
    Small.SetSize(pw, ph);
    Small.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);
    Pal := TshirtExtractPalette(Small, N);
  finally
    Small.Free;
  end;
  if Length(Pal) = 0 then Exit;
  // farby: kolory palety, a tam gdzie w oknie wybrano recznie - ta farba
  InkCols := Copy(Pal);
  for J := 0 to Min(Length(Inks), Length(InkCols)) - 1 do
    if Inks[J] <> '' then
      InkCols[J] := TColor(StrToIntDef(Inks[J], InkCols[J]));
  if Raster then
    TshirtRender(Bitmap, Pal, InkCols, CellPos * 0.25, Setup, MinArea)
  else
  begin
    TshirtMapToInks(Bitmap, Pal);
    TshirtClean(Bitmap, MinArea);
    TshirtReplaceColors(Bitmap, Pal, InkCols);
    TshirtWhiteToFabric(Bitmap);
  end;
end;

function ShowTshirtDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TTshirtDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
  Scr: string;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  gMacroPending.Code := '';
  Dlg := TTshirtDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;
    Dlg.FScreen := TScreenSetupBox.Create(Dlg, Dlg.grpStage4, Bitmap, Dlg.ScreenChange);
    Dlg.FScreen.SetActive(Dlg.chkRaster.Checked);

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

    Dlg.LayoutDialog(pw, ph);

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      Dlg.StopIslandWork;   // bez dwoch pelnych obrazow w pamieci naraz
      Dlg.ApplyFull;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      // krok makra: kolory|raster|mnoznik (pozycja 1..16)|min. obszar|farby
      // wybrane recznie (puste = kolor palety). TSHIRT2 (od 2.1): po min.
      // obszarze kat x 10|lpi|kartka, dalej farby - tylko gdy inne niz domyslne
      Scr := '';
      if Dlg.chkRaster.Checked then Scr := ScreenSetupToStr(Dlg.FScreen.Setup);
      if Scr = '' then
        gMacroPending.Code := 'TSHIRT'
      else
        gMacroPending.Code := 'TSHIRT2';
      gMacroPending.Params := IntToStr(Dlg.cmbColors.ItemIndex + 2) + '|' +
        IntToStr(Ord(Dlg.chkRaster.Checked)) + '|' + IntToStr(Dlg.tbCellMult.Position) + '|' +
        IntToStr(Dlg.tbMinArea.Position) + Scr + Dlg.MacroInksStr;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TIslandWorker }

constructor TIslandWorker.Create(ASource: TBitmap; const APalette: TShirtColors;
  AGen: Integer);
begin
  inherited Create(True);   // wstrzymany; Start po przypisaniu do FIslandWorker
  FBmp := TBitmap.Create;
  FBmp.Assign(ASource);
  FBmp.PixelFormat := pf24bit;
  FPalette := Copy(APalette);
  Gen := AGen;
end;

destructor TIslandWorker.Destroy;
begin
  FBmp.Free;
  inherited;
end;

procedure TIslandWorker.Execute;
begin
  // ta sama mapa, na ktorej po OK dziala TshirtClean (oba tryby)
  TshirtMapToInks(FBmp, FPalette);
  Sizes := TshirtRegionSizes(FBmp);
  FreeAndNil(FBmp);   // kopia zbedna - pamiec oddana od razu
end;

{ TTshirtDlg }

procedure TTshirtDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  DoubleBuffered := True;
  cmbColors.Items.Add('2');
  cmbColors.Items.Add('3');
  cmbColors.Items.Add('4');
  cmbColors.Items.Add('5');
  cmbColors.Items.Add('6');
  cmbColors.ItemIndex := 0;

  tbMinArea.Min := 0;
  tbMinArea.Max := 50;
  tbMinArea.Position := 0;
  lblMinVal.Caption := IntToStr(tbMinArea.Position);

  tbCellMult.Min := 1;
  tbCellMult.Max := 16; // krok = 0.25: 1..16 -> 0.25..4.0 (pozycja 4 = 1.0)
  tbCellMult.Position := 4;
  lblCellMultVal.Caption := FormatFloat('0.00×', GetCellMultValue);
  tbCellMult.Enabled := chkRaster.Checked;

  lblCleanCount.Caption := T('Islands removed:') + ' 0';

  // licznik wysp liczony w tle (TIslandWorker): sprawdzanie co 100 ms
  FIslandTimer := TTimer.Create(Self);
  FIslandTimer.Enabled := False;
  FIslandTimer.Interval := 100;
  FIslandTimer.OnTimer := IslandTimerTick;

  for I := 0 to 5 do
  begin
    TShape(FindComponent('swInk' + IntToStr(I))).Brush.Color := clWhite;
    TShape(FindComponent('swInk' + IntToStr(I))).Pen.Style := psClear;
  end;
end;

procedure TTshirtDlg.FormDestroy(Sender: TObject);
begin
  StopIslandWork;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
end;

procedure TTshirtDlg.LayoutDialog(pw, ph: Integer);
// Podgląd standardowy (max 400 px na dłuższym boku) po prawej stronie
// kolumny etapów. GroupBoxy i ich zawartość skalowane fontem.
var
  Scale: Double;
  PrevW, PrevH, ColTop, ColW, ColH, ButtonTop: Integer;
  Gap, SecGap, CapH, RowTop, RowPitch, MaxH: Integer;
  NeedW, SliderLeft, SliderRight: Integer;
  I: Integer;
  SW: TShape;
  LblPal, LblInk: TLabel;
  Btn: TButton;
begin
  if (pw <= 0) or (ph <= 0) then Exit;

  UpdateMapping;

  Gap := RowGap;
  SecGap := SectionGap;
  CapH := Self.Canvas.TextHeight('Wg') + 8;

  Scale := Min(400.0 / pw, 400.0 / ph);
  if Scale > 1.0 then Scale := 1.0;
  PrevW := Max(1, Round(pw * Scale));
  PrevH := Max(1, Round(ph * Scale));

  ColW := grpStage1.Width;

  // --- grpStage1: etykieta + combobox obok siebie ---
  lblColors.Left := 10;
  lblColors.Top := CapH;
  cmbColors.Left := lblColors.Left + lblColors.Width + Gap * 2;
  cmbColors.Top := lblColors.Top + (lblColors.Height - cmbColors.Height) div 2;
  grpStage1.Height := cmbColors.Top + cmbColors.Height + Gap + 4;

  // --- grpStage2: 6 wierszy atramentów (pozycje stałe, z najdłuższego możliwego tekstu) ---
  RowTop := CapH;
  RowPitch := 24 + Gap;
  for I := 0 to 5 do
  begin
    SW := TShape(FindComponent('swInk' + IntToStr(I)));
    LblPal := TLabel(FindComponent('lblPal' + IntToStr(I)));
    Btn := TButton(FindComponent('btnInk' + IntToStr(I)));
    LblInk := TLabel(FindComponent('lblInk' + IntToStr(I)));

    SW.Top := RowTop;
    LblPal.Left := SW.Left + SW.Width + Gap;
    LblPal.Top := RowTop + (24 - LblPal.Height) div 2;
    Btn.Left := LblPal.Left + Self.Canvas.TextWidth(T('Assign ink 6') + ':') + Gap * 3;
    Btn.Top := RowTop;
    LblInk.Left := Btn.Left + Btn.Width + Gap * 2;
    LblInk.AutoSize := False;
    LblInk.Height := Self.Canvas.TextHeight('Wg');
    // przetlumaczone 'Ink:' (DE 'Farbe:', PL 'Farba:' dluzsze niz EN - ucinalo
    // ostatnia cyfre; 2026-11-08)
    LblInk.Width := Self.Canvas.TextWidth(T('Ink:') + ' R=255 G=255 B=255') + 10;
    LblInk.Top := RowTop + (24 - LblInk.Height) div 2;

    RowTop := RowTop + RowPitch;
  end;

  NeedW := LblInk.Left + LblInk.Width + 10;
  if NeedW > ColW then
  begin
    ColW := NeedW;
    grpStage1.Width := ColW;
    grpStage2.Width := ColW;
    grpStage3.Width := ColW;
    grpStage4.Width := ColW;
  end;

  grpStage2.Height := RowTop - Gap + Gap + 4;

  // --- grpStage3: etykieta + suwak obok siebie, odczyt poniżej ---
  SliderLeft := 15 + Max(lblMinArea.Width, lblCellMult.Width) + Gap * 8;
  SliderRight := LblInk.Left + LblInk.Width - 15;
  RowTop := CapH;
  lblMinArea.Left := 10;
  lblMinArea.Top := RowTop;
  tbMinArea.Left := SliderLeft;
  tbMinArea.Top := RowTop + (lblMinArea.Height - tbMinArea.Height) div 2;
  tbMinArea.Width := SliderRight - SliderLeft;
  MaxH := Max(lblMinArea.Height, tbMinArea.Height);
  RowTop := RowTop + MaxH + Gap;
  lblMinVal.Left := tbMinArea.Left;
  lblMinVal.Width := tbMinArea.Width;
  lblMinVal.Top := RowTop;
  RowTop := RowTop + lblMinVal.Height + Gap;
  lblCleanCount.Left := 10;
  lblCleanCount.Top := RowTop;
  grpStage3.Height := RowTop + lblCleanCount.Height + Gap + 4;

  // --- grpStage4: checkbox, etykieta + suwak, odczyt ---
  RowTop := CapH;
  chkRaster.Left := 10;
  // wysokosc z czcionki - w .dfm 17 px, przy 12 pt tekst ma 21 px (kontrola
  // ukladu 2026-11-08)
  Self.Canvas.Font.Assign(chkRaster.Font);
  chkRaster.Height := Self.Canvas.TextHeight('Wg') + 4;
  chkRaster.Top := RowTop;
  RowTop := RowTop + chkRaster.Height + Gap;
  lblCellMult.Left := 10;
  lblCellMult.Top := RowTop;
  tbCellMult.Left := SliderLeft;
  tbCellMult.Top := RowTop + (lblCellMult.Height - tbCellMult.Height) div 2;
  tbCellMult.Width := SliderRight - SliderLeft;
  MaxH := Max(lblCellMult.Height, tbCellMult.Height);
  RowTop := RowTop + MaxH + Gap;
  lblCellMultVal.Left := tbCellMult.Left;
  lblCellMultVal.Width := tbCellMult.Width;
  lblCellMultVal.Top := RowTop;
  RowTop := RowTop + lblCellMultVal.Height + Gap;
  // kat sita, sito, kartka i ostrzezenie (2026-12-28)
  RowTop := FScreen.PlaceRow(10, RowTop, ColW - 20);
  grpStage4.Height := RowTop + Gap + 4;

  // --- Układ pionowy GroupBoxów ---
  grpStage1.Top := 15;
  grpStage2.Top := grpStage1.Top + grpStage1.Height + SecGap;
  grpStage3.Top := grpStage2.Top + grpStage2.Height + SecGap;
  grpStage4.Top := grpStage3.Top + grpStage3.Height + SecGap;

  ColTop := grpStage1.Top;
  ColH := (grpStage4.Top + grpStage4.Height) - ColTop;

  // Podgląd
  pboxPreview.Width := PrevW;
  pboxPreview.Height := PrevH;
  pboxPreview.Left := ColW + 30;
  pboxPreview.Top := ColTop + ((ColH - PrevH) div 2);
  if pboxPreview.Top < ColTop then pboxPreview.Top := ColTop;

  // Przyciski
  ClientWidth := pboxPreview.Left + PrevW + 15;
  ButtonTop := ColTop + ColH + SecGap;
  btnOK.Top := ButtonTop;
  btnCancel.Top := ButtonTop;
  // z rzeczywistej szerokosci przyciskow (wczesniej sztywne 85 px - AF
  // „Kanselleer” jest szerszy i dochodzil do prawej krawedzi okna)
  AlignButtonsRight([btnOK, btnCancel], 15);
  ClientHeight := ButtonTop + 25 + 15;
end;

procedure TTshirtDlg.EnsurePalette(Bitmap: TBitmap; N: Integer);
begin
  // Farby startowe = kolory palety zdjecia, zawsze - bez wzgledu na pole
  // rastra (raster zmienia tylko sposob druku). Dawniej przy zaznaczonym
  // rastrze farby domyslne, wiec kolory zalezaly od kolejnosci klikniec
  // (2026-12-13). Nowa paleta tylko przy zmianie liczby kolorow - wtedy i farby
  // od nowa; farby wybrane recznie zostaja przy rastrze i suwakach.
  if FPaletteN <> N then
  begin
    FPalette := TshirtExtractPalette(Bitmap, N);
    FPaletteN := N;
    FInks := Copy(FPalette);
    SetLength(FPicked, 0);
    SetLength(FPicked, Length(FInks));
    // nowa paleta - plamy calego zdjecia od nowa, w tle
    FRegionValid := False;
    Inc(FIslandGen);
    StartIslandWork;
  end;
end;

// Licznik wysp, ktore OK usunie na calym zdjeciu (FSourceBmp). Nawigator
// (ok. 400 px) nie ma pikseli mniejszych niz 1, wiec jego licznik skakal
// (np. 0 przy 34, tysiace przy 35). Wielkosci plam calego zdjecia liczy
// watek w tle raz na palete; tu tylko zliczanie plam mniejszych od progu.
// Do czasu wyniku watku licznik pokazuje wielokropek (2026-12-13).
procedure TTshirtDlg.UpdateIslandCount;
var
  MinArea, Lo, Hi, Mid: Integer;
begin
  MinArea := tbMinArea.Position;
  if MinArea <= 1 then
  begin
    lblCleanCount.Caption := T('Islands removed:') + ' 0';
    Exit;
  end;
  if not FRegionValid then
  begin
    lblCleanCount.Caption := T('Islands removed:') + ' …';
    Exit;
  end;
  // plamy posortowane rosnaco: liczba tych < MinArea
  Lo := 0;
  Hi := Length(FRegionSizes);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if FRegionSizes[Mid] < MinArea then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  lblCleanCount.Caption := T('Islands removed:') + ' ' + IntToStr(Lo);
end;

// Uruchamia liczenie plam dla obecnej palety. Gdy watek jeszcze liczy stara
// palete, nowy startuje po jego koncu (IslandTimerTick) - naraz najwyzej
// jedna kopia zdjecia.
procedure TTshirtDlg.StartIslandWork;
begin
  if (FSourceBmp = nil) or (Length(FPalette) = 0) then Exit;
  if FIslandWorker <> nil then Exit;
  // kopia obrazu tworzona w watku glownym (VCL)
  FIslandWorker := TIslandWorker.Create(FSourceBmp, FPalette, FIslandGen);
  FIslandWorker.Start;
  FIslandTimer.Enabled := True;
end;

// Przed OK i przy zamknieciu: czeka na watek (liczenie nie da sie przerwac
// w polowie kwantyzacji), zeby nie liczyc dwoch pelnych obrazow naraz.
procedure TTshirtDlg.StopIslandWork;
begin
  FIslandTimer.Enabled := False;
  if FIslandWorker <> nil then
  begin
    FIslandWorker.WaitFor;
    FreeAndNil(FIslandWorker);
  end;
end;

procedure TTshirtDlg.IslandTimerTick(Sender: TObject);
var
  W: TIslandWorker;
begin
  if (FIslandWorker = nil) or not FIslandWorker.Finished then Exit;
  W := FIslandWorker;
  FIslandWorker := nil;
  FIslandTimer.Enabled := False;
  W.WaitFor;
  try
    if W.Gen = FIslandGen then
    begin
      FRegionSizes := W.Sizes;
      FRegionValid := True;
      UpdateIslandCount;
    end
    else
      StartIslandWork;   // w miedzyczasie zmieniono liczbe kolorow
  finally
    W.Free;
  end;
end;

procedure TTshirtDlg.PickInk(I: Integer);
var
  Col: TColor;
begin
  if (I < 0) or (I >= Length(FInks)) then Exit;
  Col := FInks[I];
  if PickColor(Col) then
  begin
    FInks[I] := Col;
    FPicked[I] := True;
    ApplyPreview;
  end;
end;

// Farby wybrane recznie do kroku makra: '|' + kolor albo puste pole na farbe;
// bez recznych wyborow nic (makro wezmie kolory palety, jak dotad).
function TTshirtDlg.MacroInksStr: string;
var
  J, Last: Integer;
begin
  Result := '';
  Last := -1;
  for J := 0 to Length(FPicked) - 1 do
    if FPicked[J] then Last := J;
  for J := 0 to Last do
    if FPicked[J] then
      Result := Result + '|' + IntToStr(Integer(FInks[J]))
    else
      Result := Result + '|';
end;
procedure TTshirtDlg.UpdateMapping;
var
  I, N: Integer;
  SW: TShape;
  LblPal, LblInk: TLabel;
  Btn: TButton;
  Active: Boolean;
begin
  N := cmbColors.ItemIndex + 2;
  for I := 0 to 5 do
  begin
    SW := TShape(FindComponent('swInk' + IntToStr(I)));
    LblPal := TLabel(FindComponent('lblPal' + IntToStr(I)));
    LblInk := TLabel(FindComponent('lblInk' + IntToStr(I)));
    Btn := TButton(FindComponent('btnInk' + IntToStr(I)));

    // paleta moze miec mniej kolorow niz N (malo barw w zdjeciu)
    Active := (I < N) and (I < Length(FInks));
    Btn.Enabled := Active;
    LblInk.Enabled := Active;

    LblPal.Caption := T('Assign ink ' + IntToStr(I + 1));

    if Active then
    begin
      LblInk.Caption := T('Ink:') + ' ' + TshirtColorStr(FInks[I]);
      SW.Brush.Style := bsSolid;
      SW.Brush.Color := FInks[I];
    end
    else
    begin
      // wylaczony wiersz bez koloru (dawniej zostawala stara farba)
      LblInk.Caption := T('Ink:');
      SW.Brush.Style := bsClear;
    end;
  end;
end;

procedure TTshirtDlg.RunPreview(Bitmap: TBitmap);
var
  N, MinArea: Integer;
begin
  N := cmbColors.ItemIndex + 2;
  // nawigator zmniejszony: prog przeliczony, zeby pokazal to, co da OK
  MinArea := TshirtNavMinArea(Bitmap.Width, FSourceBmp.Width, tbMinArea.Position);

  if chkRaster.Checked then
  begin
    EnsurePalette(Bitmap, N);
    // czyszczenie wysp na mapie farb przed rastrem (wewnatrz TshirtRender)
    TshirtRender(Bitmap, FPalette, FInks, GetCellMultValue, FScreen.Setup, MinArea);
  end
  else
  begin
    // podzial wg palety oryginalu, czyszczenie wysp na kolorach palety,
    // dopiero potem kolor plamy J -> farba J
    EnsurePalette(Bitmap, N);
    TshirtMapToInks(Bitmap, FPalette);
    TshirtClean(Bitmap, MinArea);
    TshirtReplaceColors(Bitmap, FPalette, FInks);
    TshirtWhiteToFabric(Bitmap);
  end;
  // licznik z calego zdjecia (to, co usunie OK), nie z nawigatora; dawniej
  // podawal liczbe pikseli nawigatora, choc etykieta mowi o wyspach
  UpdateIslandCount;

  UpdateMapping;
end;

procedure TTshirtDlg.ApplyPreview;
begin
  if (FWorkingPreview = nil) or (FOriginalPreview = nil) then Exit;
  if chkRaster.Checked then
  begin
    // paleta zawsze z miniatury (jak w makrze), nie z wiekszej kopii do podgladu
    EnsurePalette(FOriginalPreview, cmbColors.ItemIndex + 2);
    FScreen.RunPreview(FWorkingPreview, FOriginalPreview, RunPreview);
  end
  else
  begin
    FWorkingPreview.Assign(FOriginalPreview);
    RunPreview(FWorkingPreview);
  end;
  pboxPreview.Invalidate;
end;

procedure TTshirtDlg.ApplyFull;
var
  MinArea: Integer;
begin
  MinArea := tbMinArea.Position;   // piksele zdjecia (jak w 1.8.0)
  if chkRaster.Checked then
  begin
    EnsurePalette(FSourceBmp, cmbColors.ItemIndex + 2);
    TshirtRender(FSourceBmp, FPalette, FInks, GetCellMultValue, FScreen.Setup, MinArea);
  end
  else
  begin
    EnsurePalette(FSourceBmp, cmbColors.ItemIndex + 2);
    TshirtMapToInks(FSourceBmp, FPalette);
    TshirtClean(FSourceBmp, MinArea);
    TshirtReplaceColors(FSourceBmp, FPalette, FInks);
    TshirtWhiteToFabric(FSourceBmp);
  end;
end;

procedure TTshirtDlg.cmbColorsChange(Sender: TObject);
begin
  SetLength(FInks, 0);
  FPaletteN := 0;   // nowa liczba kolorow -> paleta i farby od nowa
  ApplyPreview;
end;

procedure TTshirtDlg.tbMinAreaChange(Sender: TObject);
begin
  lblMinVal.Caption := IntToStr(tbMinArea.Position);
  ApplyPreview;
end;

procedure TTshirtDlg.ScreenChange(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TTshirtDlg.chkRasterClick(Sender: TObject);
begin
  tbCellMult.Enabled := chkRaster.Checked;
  FScreen.SetActive(chkRaster.Checked);
  ApplyPreview;
end;

function TTshirtDlg.GetCellMultValue: Double;
begin
  // Suwak trzyma integer 1..16 (krok = 0.25); wartość rzeczywista = position*0.25
  // (pos. 4 => 1.0, pos. 1 => 0.25, pos. 16 => 4.0). Czysto integerowy TTrackBar.
  Result := tbCellMult.Position * 0.25;
end;

procedure TTshirtDlg.tbCellMultChange(Sender: TObject);
begin
  lblCellMultVal.Caption := FormatFloat('0.00×', GetCellMultValue);
  ApplyPreview;
end;

procedure TTshirtDlg.btnInk0Click(Sender: TObject);
begin
  PickInk(0);
end;

procedure TTshirtDlg.btnInk1Click(Sender: TObject);
begin
  PickInk(1);
end;

procedure TTshirtDlg.btnInk2Click(Sender: TObject);
begin
  PickInk(2);
end;

procedure TTshirtDlg.btnInk3Click(Sender: TObject);
begin
  PickInk(3);
end;

procedure TTshirtDlg.btnInk4Click(Sender: TObject);
begin
  PickInk(4);
end;

procedure TTshirtDlg.btnInk5Click(Sender: TObject);
begin
  PickInk(5);
end;

procedure TTshirtDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH: Integer;
  NewW, NewH: Integer;
  TargetW, TargetH: Integer;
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
        (TargetW - NewW) div 2,
        (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW,
        (TargetH - NewH) div 2 + NewH
      );

      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;
  end;
end;

procedure TTshirtDlg.RefitButtons;
begin
  inherited;
  FitButtonGroup([btnInk0, btnInk1, btnInk2, btnInk3, btnInk4, btnInk5]);
end;

end.
