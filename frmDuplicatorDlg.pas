unit frmDuplicatorDlg;

// Okno symulatora duplikatora cyfrowego (silnik: uDuplicator.pas), panel
// operatora maszyny (2026-12-05):
//  - lewa kolumna: przejscia (stojak bebnow i stos oryginalow) - miniatura
//    oryginalu w szarosci, farba, nazwa oryginalu; kolejnosc ma znaczenie
//    (ostatnia farba lezy na wierzchu);
//  - srodek: arkusz - wynik, nie zdjecie zrodlowe; podglad 100% (przeciaganie
//    przesuwa wycinek), numer egzemplarza, papier i format;
//  - prawa kolumna: ustawienia aktywnego przejscia - oryginal (biezacy obraz
//    albo plik z dysku), matryca (tryb, poziom skanowania, raster,
//    oszczedzanie farby, skala), druk (beben, gestosc, polozenie druku).
// Oryginaly przygotowuje uzytkownik w Fotografiscie albo gdziekolwiek indziej;
// nad przebiegami sekcja „Przygotowanie plikow do druku” - rozdzial biezacego
// obrazu na szare pliki dla farb z bebnow (uInkSeparation, 2026-12-06).
// Ustawienia zapamietane w Prefs.DuplicatorParams przy kazdym zamknieciu okna.
// Uklad liczony z czcionki w RefitButtons - bez sztywnych wymiarow okna.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types,
  System.Math, System.Diagnostics, System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, uTitleBar, uDuplicator;

type
  TDuplicatorDlg = class(TFotoForm)
    grpPrepare: TGroupBox;
    pboxSource: TPaintBox;
    btnSeparate: TButton;
    lblPasses: TLabel;
    lbPasses: TListBox;
    btnAddPass: TButton;
    btnDelPass: TButton;
    btnUp: TButton;
    btnDown: TButton;
    pboxPreview: TPaintBox;
    chkZoom: TCheckBox;
    btnNextCopy: TButton;
    lblCopy: TLabel;
    btnPaper: TButton;
    shpPaper: TShape;
    lblFormat: TLabel;
    cmbFormat: TComboBox;
    grpOriginal: TGroupBox;
    rbImage: TRadioButton;
    rbFile: TRadioButton;
    btnBrowse: TButton;
    lblFile: TLabel;
    grpMaster: TGroupBox;
    lblMode: TLabel;
    cmbMode: TComboBox;
    lblScan: TLabel;
    cmbScan: TComboBox;
    lblScreen: TLabel;
    cmbScreen: TComboBox;
    chkInkSaving: TCheckBox;
    lblScale: TLabel;
    cmbScale: TComboBox;
    grpPrint: TGroupBox;
    lblDrum: TLabel;
    cmbDrum: TComboBox;
    lblDensity: TLabel;
    cmbDensity: TComboBox;
    lblPosition: TLabel;
    lblVert: TLabel;
    tbVert: TTrackBar;
    lblVertVal: TLabel;
    lblHorz: TLabel;
    tbHorz: TTrackBar;
    lblHorzVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure lbPassesClick(Sender: TObject);
    procedure lbPassesDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
      State: TOwnerDrawState);
    procedure btnAddPassClick(Sender: TObject);
    procedure btnDelPassClick(Sender: TObject);
    procedure btnUpClick(Sender: TObject);
    procedure btnDownClick(Sender: TObject);
    procedure chkZoomClick(Sender: TObject);
    procedure btnNextCopyClick(Sender: TObject);
    procedure btnPaperClick(Sender: TObject);
    procedure cmbFormatChange(Sender: TObject);
    procedure rbSourceClick(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure PassControlChange(Sender: TObject);
    procedure cmbDrumDrawItem(Control: TWinControl; Index: Integer; Rect: TRect;
      State: TOwnerDrawState);
    procedure tbPositionChange(Sender: TObject);
    procedure btnSeparateClick(Sender: TObject);
    procedure pboxSourcePaint(Sender: TObject);
  private
    FFilePath: string;            // plik obrazu: folder i poczatek nazw rozdzialu
    FDpi: Integer;                // DPI obrazu w programie (0 = z FFilePath)
    // bez otwartego obrazu: pierwszy oryginal, od ktorego arkusz ma wymiary;
    // '' - jest obraz i przebieg moze brac "biezacy wyglad"
    FSheetFile: string;
    FPasses: array of TDupPass;
    FInkIdx: array of Integer;
    FThumbs: array of TBitmap;
    FActive: Integer;
    FRowH: Integer;               // wysokosc wiersza listy przejsc
    FPaper: TColor;
    FCopyNo: Integer;
    FFilling: Boolean;
    FSourceBmp: TBitmap;          // obraz, na ktorym dziala efekt (pelny rozmiar)
    FOriginalPreview: TBitmap;    // zmniejszony obraz - arkusz w podgladzie
    FWorkingPreview: TBitmap;
    FZoomBmp: TBitmap;            // podglad 100%
    FZoomX, FZoomY: Integer;      // rog wycinka 100% w pikselach FSourceBmp
    FDragging: Boolean;
    FDragX, FDragY, FDragZX, FDragZY: Integer;
    FZoomTimer: TTimer;
    procedure ZoomTimerTick(Sender: TObject);
    procedure SetPassCount(N: Integer);
    procedure RebuildThumb(I: Integer);
    procedure FillTexts;
    procedure FillScanItems;
    procedure ShowActivePass;
    procedure UpdateReadouts;
    procedure UpdateButtons;
    function Settings: TDupSettings;
    procedure ApplyPreview;
    procedure RenderZoom;
    procedure ClampZoom;
    procedure LayoutAll;
    procedure LoadLast;
    procedure UseFilesOnly;
  public
    procedure RefitButtons; override;
  end;

// FilePath: plik obrazu (domyslny folder i poczatek nazw plikow rozdzialu na
// farby); '' - bez nazwy.
// SheetFile: uruchomienie bez obrazu - Bitmap to czysty arkusz o wymiarach tego
// pliku, a oryginaly przebiegow sa tylko z plikow.
// ADpi: DPI obrazu w programie (Zmien DPI) dla plikow Rozdziel na farby;
// 0 = DPI z FilePath.
function ShowDuplicatorDlg(Bitmap: TBitmap; const FilePath: string;
  out ElapsedSec: Double; const SheetFile: string = ''; ADpi: Integer = 0): Boolean;
// Nazwa farby z cDupInkColors w biezacym jezyku (tez okno Rozdziel na farby).
function InkName(I: Integer): string;

implementation

uses
  Vcl.FileCtrl, uI18n, uMacros, uEffectScale, uImageIO, uPrefs, uInkSeparation, uColorPicker,
  fMain;

{$R *.dfm}

const
  cFormatNames: array[0..3] of string = ('A6', 'A5', 'A4', 'A3');
  cFormatMm: array[0..3] of Double = (148, 210, 297, 420);
  // farby kolejnych nowych przejsc: niebieska, jasnoczerwona, zolta, czarna
  cDefaultInks: array[0..cDupMaxPasses - 1] of Integer = (1, 4, 11, 0);
  cPreviewMax = 440;

function InkName(I: Integer): string;
begin
  case I of
    0: Result := T('Black ink');
    1: Result := T('Blue ink');
    2: Result := T('Cobalt ink');
    3: Result := T('Navy ink');
    4: Result := T('Bright red ink');
    5: Result := T('Warm red ink');
    6: Result := T('Dark red ink');
    7: Result := T('Burgundy ink');
    8: Result := T('Fluorescent pink ink');
    9: Result := T('Fluorescent orange ink');
    10: Result := T('Orange ink');
    11: Result := T('Yellow ink');
    12: Result := T('Fluorescent green ink');
    13: Result := T('Green ink');
    14: Result := T('Dark green ink');
    15: Result := T('Teal ink');
    16: Result := T('Purple ink');
    17: Result := T('Brown ink');
    18: Result := T('Grey ink');
    19: Result := T('Gold ink');
  else
    Result := '';
  end;
end;

function ShowDuplicatorDlg(Bitmap: TBitmap; const FilePath: string;
  out ElapsedSec: Double; const SheetFile: string; ADpi: Integer): Boolean;
var
  Dlg: TDuplicatorDlg;
  Scale: Double;
  pw, ph: Integer;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TDuplicatorDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;
    Dlg.FFilePath := FilePath;
    Dlg.FDpi := ADpi;
    Scale := Min(cPreviewMax / Bitmap.Width, cPreviewMax / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Dlg.FOriginalPreview := TBitmap.Create;
    Dlg.FOriginalPreview.PixelFormat := pf24bit;
    Dlg.FOriginalPreview.SetSize(pw, ph);
    SetStretchBltMode(Dlg.FOriginalPreview.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Dlg.FOriginalPreview.Canvas.Handle, 0, 0, nil);
    StretchBlt(Dlg.FOriginalPreview.Canvas.Handle, 0, 0, pw, ph,
      Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height, SRCCOPY);
    Dlg.FWorkingPreview := TBitmap.Create;
    Dlg.FWorkingPreview.PixelFormat := pf24bit;
    Dlg.pboxPreview.Width := pw;
    Dlg.pboxPreview.Height := ph;
    // wycinek 100% tej samej wielkosci co arkusz w podgladzie, na srodku
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(Min(pw, Bitmap.Width), Min(ph, Bitmap.Height));
    Dlg.FZoomX := (Bitmap.Width - Dlg.FZoomBmp.Width) div 2;
    Dlg.FZoomY := (Bitmap.Height - Dlg.FZoomBmp.Height) div 2;

    // ustawienia z poprzedniego razu (takze po ponownym uruchomieniu programu)
    Dlg.LoadLast;
    if SheetFile <> '' then
    begin
      Dlg.FSheetFile := SheetFile;
      Dlg.UseFilesOnly;
    end;
    Dlg.ApplyPreview;

    Result := Dlg.ShowModal = mrOk;
    // zapamietane przy kazdym zamknieciu, takze przez Anuluj
    Prefs.DuplicatorParams := DupSettingsToStr(Dlg.Settings);
    SavePrefs;
    if Result then
    begin
      SW := TStopwatch.StartNew;
      gMacroPending.Code := 'DUPLICATOR';
      gMacroPending.Params := DupSettingsToStr(Dlg.Settings);
      DoDuplicator(Bitmap, Dlg.Settings);
      ElapsedSec := SW.Elapsed.TotalSeconds;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TDuplicatorDlg }

procedure TDuplicatorDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  FPaper := clWhite;
  FCopyNo := 1;
  shpPaper.Brush.Color := FPaper;
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 40;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
  tbVert.Min := -Round(cDupPosMaxYMm * 2);   // co 0,5 mm
  tbVert.Max := Round(cDupPosMaxYMm * 2);
  tbHorz.Min := -Round(cDupPosMaxXMm * 2);
  tbHorz.Max := Round(cDupPosMaxXMm * 2);

  FFilling := True;
  try
    cmbFormat.Items.Clear;
    for I := 0 to High(cFormatNames) do
      cmbFormat.Items.Add(cFormatNames[I]);
    cmbFormat.ItemIndex := 2;   // A4
  finally
    FFilling := False;
  end;

  // na start jeden beben: niebieska farba, oryginalem biezacy obraz
  SetPassCount(1);
  FActive := 0;
  FillTexts;
  ShowActivePass;
end;

procedure TDuplicatorDlg.FormDestroy(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to High(FThumbs) do
    FThumbs[I].Free;
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

procedure TDuplicatorDlg.SetPassCount(N: Integer);
var
  I, J, K: Integer;
  Used: Boolean;
begin
  N := EnsureRange(N, 1, cDupMaxPasses);
  for I := N to High(FThumbs) do
    FreeAndNil(FThumbs[I]);
  K := Length(FPasses);
  SetLength(FPasses, N);
  SetLength(FInkIdx, N);
  SetLength(FThumbs, N);
  for I := K to N - 1 do
  begin
    // pierwsza z farb domyslnych, ktorej nie ma jeszcze w uzyciu
    FInkIdx[I] := cDefaultInks[0];
    for J := 0 to High(cDefaultInks) do
    begin
      Used := False;
      for K := 0 to I - 1 do
        if FInkIdx[K] = cDefaultInks[J] then Used := True;
      if not Used then
      begin
        FInkIdx[I] := cDefaultInks[J];
        Break;
      end;
    end;
    FPasses[I] := DupDefaultPass(cDupInkColors[FInkIdx[I]]);
    if FSheetFile <> '' then
    begin
      FPasses[I].Source := dsFile;
      FPasses[I].FileName := FSheetFile;
    end;
    FThumbs[I] := nil;
    RebuildThumb(I);
  end;
end;

// Praca bez otwartego obrazu: nie ma "biezacego wygladu" ani czego rozdzielac
// na farby. Przebiegi z wlasnym plikiem zostaja, jak byly; te, ktore braly
// biezacy wyglad, dostaja plik arkusza (mozna im wybrac inny).
procedure TDuplicatorDlg.UseFilesOnly;
var
  I: Integer;
begin
  for I := 0 to High(FPasses) do
    if FPasses[I].Source = dsImage then
    begin
      FPasses[I].Source := dsFile;
      FPasses[I].FileName := FSheetFile;
    end;
  for I := 0 to High(FPasses) do
    RebuildThumb(I);
  rbImage.Enabled := False;
  btnSeparate.Enabled := False;
  FActive := 0;
  ShowActivePass;
end;

// Miniatura oryginalu tak, jak wyjdzie z bebna: szarosc, ktora widzi skaner,
// wydrukowana farba przebiegu na papierze - od razu widac, czyj to plik.
procedure TDuplicatorDlg.RebuildThumb(I: Integer);
var
  Src: TBitmap;
  Sz, W, H, X, Y, L, K: Integer;
  Line: PByte;
  Pap, Ink: TColor;
  PC, IC: array[0..2] of Integer;   // kolejnosc B, G, R jak w ScanLine
begin
  if (I < 0) or (I > High(FThumbs)) then Exit;
  FreeAndNil(FThumbs[I]);
  if FPasses[I].Source = dsFile then
    Src := DupLoadOriginal(FPasses[I].FileName)
  else
    Src := FOriginalPreview;
  if (Src = nil) or (Src.Width = 0) or (Src.Height = 0) then Exit;
  Sz := Max(16, FRowH - 6);
  if Src.Width >= Src.Height then
  begin
    W := Sz; H := Max(1, Round(Sz * Src.Height / Src.Width));
  end
  else
  begin
    H := Sz; W := Max(1, Round(Sz * Src.Width / Src.Height));
  end;
  FThumbs[I] := TBitmap.Create;
  FThumbs[I].PixelFormat := pf24bit;
  FThumbs[I].SetSize(W, H);
  SetStretchBltMode(FThumbs[I].Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FThumbs[I].Canvas.Handle, 0, 0, nil);
  StretchBlt(FThumbs[I].Canvas.Handle, 0, 0, W, H, Src.Canvas.Handle, 0, 0,
    Src.Width, Src.Height, SRCCOPY);
  Pap := ColorToRGB(FPaper);
  Ink := ColorToRGB(FPasses[I].Ink);
  PC[0] := GetBValue(Pap); PC[1] := GetGValue(Pap); PC[2] := GetRValue(Pap);
  IC[0] := GetBValue(Ink); IC[1] := GetGValue(Ink); IC[2] := GetRValue(Ink);
  for Y := 0 to H - 1 do
  begin
    Line := FThumbs[I].ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      L := (299 * Line[2] + 587 * Line[1] + 114 * Line[0]) div 1000;
      // pokrycie farba 1 - L/255, farba polprzezroczysta na papierze
      for K := 0 to 2 do
        Line[K] := PC[K] * (255 * 255 - (255 - L) * (255 - IC[K])) div (255 * 255);
      Inc(Line, 3);
    end;
  end;
end;

// Obraz, ktory rozdziela przycisk obok: obraz z glownego okna, w kolorze.
procedure TDuplicatorDlg.pboxSourcePaint(Sender: TObject);
var
  C: TCanvas;
  W, H, X, Y: Integer;
begin
  C := pboxSource.Canvas;
  if (FOriginalPreview = nil) or (FOriginalPreview.Width = 0) or
     (FOriginalPreview.Height = 0) then Exit;
  if FOriginalPreview.Width >= FOriginalPreview.Height then
  begin
    W := pboxSource.Width;
    H := Max(1, Round(W * FOriginalPreview.Height / FOriginalPreview.Width));
  end
  else
  begin
    H := pboxSource.Height;
    W := Max(1, Round(H * FOriginalPreview.Width / FOriginalPreview.Height));
  end;
  X := (pboxSource.Width - W) div 2;
  Y := (pboxSource.Height - H) div 2;
  SetStretchBltMode(C.Handle, HALFTONE);
  SetBrushOrgEx(C.Handle, 0, 0, nil);
  StretchBlt(C.Handle, X, Y, W, H, FOriginalPreview.Canvas.Handle, 0, 0,
    FOriginalPreview.Width, FOriginalPreview.Height, SRCCOPY);
end;

// Teksty list i odczytow (TranslateForm zna tylko napisy z .dfm) - przy
// starcie i po zmianie jezyka.
procedure TDuplicatorDlg.FillTexts;
var
  J, Old: Integer;
begin
  FFilling := True;
  try
    Old := cmbDrum.ItemIndex;
    cmbDrum.Items.Clear;
    for J := 0 to cDupInkCount - 1 do
      cmbDrum.Items.Add(InkName(J));
    cmbDrum.ItemIndex := Old;

    Old := cmbMode.ItemIndex;
    cmbMode.Items.Clear;
    cmbMode.Items.Add(T('Line'));
    cmbMode.Items.Add(T('Photo'));
    cmbMode.Items.Add(T('Duo'));
    cmbMode.Items.Add(T('Pencil'));
    cmbMode.ItemIndex := Old;

    Old := cmbScreen.ItemIndex;
    cmbScreen.Items.Clear;
    cmbScreen.Items.Add(T('None'));
    cmbScreen.Items.Add(T('Coarse (53 lpi)'));
    cmbScreen.Items.Add(T('Fine (106 lpi)'));
    cmbScreen.ItemIndex := Old;

    Old := cmbScale.ItemIndex;
    cmbScale.Items.Clear;
    for J := 0 to cDupScaleCount - 1 do
      cmbScale.Items.Add(IntToStr(cDupScales[J]) + '%');
    cmbScale.ItemIndex := Old;

    Old := cmbDensity.ItemIndex;
    cmbDensity.Items.Clear;
    for J := 1 to 5 do
      cmbDensity.Items.Add(IntToStr(J));
    cmbDensity.ItemIndex := Old;

    FillScanItems;
    lblFormat.Caption := T('Format') + LabelColon;
    lblCopy.Caption := Format(T('Copy %d'), [FCopyNo]);
  finally
    FFilling := False;
  end;
  UpdateReadouts;
  lbPasses.Invalidate;
end;

// Poziom skanowania: Auto tylko w trybie Kreska (instrukcja s. 32).
procedure TDuplicatorDlg.FillScanItems;
var
  J: Integer;
  Old: Boolean;
begin
  if Length(FPasses) = 0 then Exit;
  Old := FFilling;
  FFilling := True;
  try
    cmbScan.Items.Clear;
    if FPasses[FActive].Mode = dmLine then
      cmbScan.Items.Add(T('Automatic'));
    for J := 1 to 5 do
      cmbScan.Items.Add(IntToStr(J));
    if FPasses[FActive].Mode = dmLine then
      cmbScan.ItemIndex := FPasses[FActive].ScanLevel
    else
      cmbScan.ItemIndex := Max(1, FPasses[FActive].ScanLevel) - 1;
  finally
    FFilling := Old;
  end;
end;

// Kontrolki prawej kolumny z ustawien aktywnego przejscia.
procedure TDuplicatorDlg.ShowActivePass;
var
  P: TDupPass;
  J: Integer;
begin
  if Length(FPasses) = 0 then Exit;
  FActive := EnsureRange(FActive, 0, High(FPasses));
  P := FPasses[FActive];
  FFilling := True;
  try
    lbPasses.Items.BeginUpdate;
    try
      while lbPasses.Items.Count < Length(FPasses) do lbPasses.Items.Add('');
      while lbPasses.Items.Count > Length(FPasses) do
        lbPasses.Items.Delete(lbPasses.Items.Count - 1);
    finally
      lbPasses.Items.EndUpdate;
    end;
    lbPasses.ItemIndex := FActive;

    rbImage.Checked := P.Source = dsImage;
    rbFile.Checked := P.Source = dsFile;
    if P.FileName <> '' then
      lblFile.Caption := ExtractFileName(P.FileName)
    else
      lblFile.Caption := '';
    lblFile.Hint := P.FileName;
    lblFile.ShowHint := P.FileName <> '';

    cmbMode.ItemIndex := Ord(P.Mode);
    FillScanItems;
    cmbScreen.ItemIndex := Ord(P.Screen);
    cmbScreen.Enabled := P.Mode in [dmPhoto, dmDuo];
    lblScreen.Enabled := cmbScreen.Enabled;
    chkInkSaving.Checked := P.InkSaving;
    cmbScale.ItemIndex := 5;   // 100%
    for J := 0 to cDupScaleCount - 1 do
      if cDupScales[J] = P.ScalePct then cmbScale.ItemIndex := J;
    cmbDrum.ItemIndex := FInkIdx[FActive];
    cmbDensity.ItemIndex := P.Density - 1;
    tbVert.Position := Round(P.PosYMm * 2);
    tbHorz.Position := Round(P.PosXMm * 2);
  finally
    FFilling := False;
  end;
  UpdateReadouts;
  UpdateButtons;
  lbPasses.Invalidate;
end;

procedure TDuplicatorDlg.UpdateReadouts;
begin
  if Length(FPasses) = 0 then Exit;
  lblVertVal.Caption := FormatFloat('0.0', FPasses[FActive].PosYMm) + ' mm';
  lblHorzVal.Caption := FormatFloat('0.0', FPasses[FActive].PosXMm) + ' mm';
end;

procedure TDuplicatorDlg.UpdateButtons;
begin
  btnAddPass.Enabled := Length(FPasses) < cDupMaxPasses;
  btnDelPass.Enabled := Length(FPasses) > 1;
  btnUp.Enabled := FActive > 0;
  btnDown.Enabled := FActive < High(FPasses);
end;

function TDuplicatorDlg.Settings: TDupSettings;
var
  I: Integer;
begin
  SetLength(Result.Passes, Length(FPasses));
  for I := 0 to High(FPasses) do
    Result.Passes[I] := FPasses[I];
  Result.Paper := FPaper;
  Result.FormatMm := cFormatMm[EnsureRange(cmbFormat.ItemIndex, 0, High(cFormatMm))];
  Result.CopyNo := FCopyNo;
end;

// Ustawienia z poprzedniego otwarcia (Prefs.DuplicatorParams). Oryginal z pliku,
// ktorego juz nie ma na dysku, wraca do biezacego wygladu.
procedure TDuplicatorDlg.LoadLast;
var
  S: TDupSettings;
  I, J: Integer;
begin
  if (Prefs.DuplicatorParams = '') or
     not DupSettingsFromStr(Prefs.DuplicatorParams, S) then
  begin
    RebuildThumb(0);
    Exit;
  end;
  for I := 0 to High(FThumbs) do
    FreeAndNil(FThumbs[I]);
  // papier przed miniaturami - sa drukowane na nim
  FPaper := S.Paper;
  shpPaper.Brush.Color := FPaper;
  SetLength(FPasses, Length(S.Passes));
  SetLength(FInkIdx, Length(S.Passes));
  SetLength(FThumbs, Length(S.Passes));
  for I := 0 to High(S.Passes) do
  begin
    FPasses[I] := S.Passes[I];
    FInkIdx[I] := cDefaultInks[0];
    for J := 0 to cDupInkCount - 1 do
      if cDupInkColors[J] = S.Passes[I].Ink then FInkIdx[I] := J;
    FPasses[I].Ink := cDupInkColors[FInkIdx[I]];
    if (FPasses[I].Source = dsFile) and
       ((FPasses[I].FileName = '') or not FileExists(FPasses[I].FileName)) then
    begin
      FPasses[I].Source := dsImage;
      FPasses[I].FileName := '';
    end;
    FThumbs[I] := nil;
    RebuildThumb(I);
  end;
  FFilling := True;
  try
    for I := 0 to High(cFormatMm) do
      if SameValue(cFormatMm[I], S.FormatMm) then cmbFormat.ItemIndex := I;
  finally
    FFilling := False;
  end;
  FActive := 0;
  ShowActivePass;
end;

// Nazwa farby jako czesc nazwy pliku: male litery, bez spacji i znakow
// zabronionych w nazwach plikow.
function FileSafe(const S: string): string;
var
  I: Integer;
begin
  Result := AnsiLowerCase(Trim(S));
  for I := 1 to Length(Result) do
    if CharInSet(Result[I], [' ', '\', '/', ':', '*', '?', '"', '<', '>', '|']) then
      Result[I] := '_';
end;

// Przygotowanie plikow do druku: biezacy obraz rozdzielony na szare oryginaly
// dla farb z bebnow przebiegow (uInkSeparation), zapisane jako PNG
// <obraz>_<nr>_<farba>.png; kazdy przebieg dostaje swoj plik jako oryginal.
procedure TDuplicatorDlg.btnSeparateClick(Sender: TObject);
var
  Dir, Prefix: string;
  Names: TArray<string>;
  Inks: TArray<TColor>;
  Plates: TArray<TBitmap>;
  I: Integer;
begin
  if (FSourceBmp = nil) or (Length(FPasses) = 0) then Exit;
  Dir := ExcludeTrailingPathDelimiter(ExtractFilePath(FFilePath));
  if not SelectDirectory(T('Select output folder'), '', Dir, [sdNewUI]) then Exit;
  Prefix := ChangeFileExt(ExtractFileName(FFilePath), '');
  if Prefix <> '' then Prefix := Prefix + '_';
  SetLength(Names, Length(FPasses));
  SetLength(Inks, Length(FPasses));
  for I := 0 to High(FPasses) do
  begin
    Inks[I] := cDupInkColors[FInkIdx[I]];
    Names[I] := IncludeTrailingPathDelimiter(Dir) + Prefix + IntToStr(I + 1) + '_' +
      FileSafe(InkName(FInkIdx[I])) + '.png';
  end;
  for I := 0 to High(Names) do
    if FileExists(Names[I]) then
    begin
      if FotoMessageDlg(Format(T('File "%s" already exists.'), [ExtractFileName(Names[I])]) +
        #13#10 + T('Overwrite?'), mtConfirmation, [mbYes, mbNo], mbYes) <> mrYes then
        Exit;
      Break;
    end;

  Screen.Cursor := crHourGlass;
  try
    Plates := SepSeparate(FSourceBmp, Inks);
    try
      for I := 0 to High(Plates) do
        // DPI otwartego zdjecia (FDpi, bez niego z FFilePath; pliki ida do
        // druku); przy zapisie PNG EXIF nie jest przenoszony, wiec tylko DPI
        SaveImageFile(Plates[I], Names[I], FFilePath, icsNoProfile, FDpi);
    finally
      for I := 0 to High(Plates) do
        Plates[I].Free;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  DupForgetOriginals;
  for I := 0 to High(FPasses) do
  begin
    FPasses[I].Source := dsFile;
    FPasses[I].FileName := Names[I];
    RebuildThumb(I);
  end;
  ShowActivePass;
  ApplyPreview;
  MessageDlg(Format(T('Saved %d files in folder: %s'), [Length(Names), Dir]),
    mtInformation, [mbOK], 0);
end;

procedure TDuplicatorDlg.ApplyPreview;
begin
  if (FOriginalPreview = nil) or (FWorkingPreview = nil) then Exit;
  Screen.Cursor := crHourGlass;
  try
    if chkZoom.Checked then
      RenderZoom
    else
    begin
      FWorkingPreview.Assign(FOriginalPreview);
      DoDuplicator(FWorkingPreview, Settings);
    end;
  finally
    Screen.Cursor := crDefault;
  end;
  pboxPreview.Invalidate;
end;

// Podglad 100%: fragment arkusza w pelnej rozdzielczosci, z tymi samymi
// polami losowymi co pelny obraz.
procedure TDuplicatorDlg.RenderZoom;
var
  OX, OY: Integer;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  ClampZoom;
  OX := EffectOrgX(FSourceBmp.Width);
  OY := EffectOrgY(FSourceBmp.Height);
  DoDuplicatorView(FZoomBmp, Settings,
    FSourceBmp.Width * gEffectRefScale, FSourceBmp.Height * gEffectRefScaleY,
    OX + FZoomX, OY + FZoomY, FSourceBmp,
    TRectF.Create(OX, OY, OX + FSourceBmp.Width, OY + FSourceBmp.Height));
end;

procedure TDuplicatorDlg.ClampZoom;
begin
  FZoomX := EnsureRange(FZoomX, 0, Max(0, FSourceBmp.Width - FZoomBmp.Width));
  FZoomY := EnsureRange(FZoomY, 0, Max(0, FSourceBmp.Height - FZoomBmp.Height));
end;

procedure TDuplicatorDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  ApplyPreview;
  pboxPreview.Update;
end;

procedure TDuplicatorDlg.pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if not (Button in [mbLeft, mbMiddle]) then Exit;
  if chkZoom.Checked then
  begin
    // przeciaganie lewym albo srodkowym (jak w glownym oknie) przesuwa
    // wycinek 100%
    FDragging := True;
    // kursor kontrolki, nie Screen.Cursor - ApplyPreview przywraca crDefault;
    // VCL przechwytuje mysz sama tylko dla lewego przycisku
    pboxPreview.Cursor := crSizeAll;
    SetCaptureControl(pboxPreview);
    FDragX := X; FDragY := Y;
    FDragZX := FZoomX; FDragZY := FZoomY;
  end
  else if (Button = mbLeft) and (pboxPreview.Width > 0) then
  begin
    // klik na arkuszu wybiera miejsce podgladu 100%
    FZoomX := Round(X / pboxPreview.Width * FSourceBmp.Width) - FZoomBmp.Width div 2;
    FZoomY := Round(Y / pboxPreview.Height * FSourceBmp.Height) - FZoomBmp.Height div 2;
    ClampZoom;
    pboxPreview.Invalidate;
  end;
end;

procedure TDuplicatorDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if not FDragging then Exit;
  FZoomX := FDragZX - (X - FDragX);
  FZoomY := FDragZY - (Y - FDragY);
  ClampZoom;
  FZoomTimer.Enabled := False;
  FZoomTimer.Enabled := True;
end;

procedure TDuplicatorDlg.pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if FDragging then
  begin
    FDragging := False;
    pboxPreview.Cursor := crDefault;
    if GetCaptureControl = pboxPreview then SetCaptureControl(nil);
    FZoomTimer.Enabled := False;
    ApplyPreview;
  end;
end;

procedure TDuplicatorDlg.lbPassesClick(Sender: TObject);
begin
  if FFilling or (lbPasses.ItemIndex < 0) then Exit;
  FActive := lbPasses.ItemIndex;
  ShowActivePass;
end;

procedure TDuplicatorDlg.lbPassesDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  X, Y, Sz, TH: Integer;
  Sw: TRect;
  S2: string;
begin
  C := lbPasses.Canvas;
  C.FillRect(Rect);
  if (Index < 0) or (Index > High(FPasses)) then Exit;
  TH := C.TextHeight('Wg');
  Sz := Rect.Height - 6;
  // miniatura oryginalu
  X := Rect.Left + 3;
  if FThumbs[Index] <> nil then
    C.Draw(X + (Sz - FThumbs[Index].Width) div 2,
      Rect.Top + 3 + (Sz - FThumbs[Index].Height) div 2, FThumbs[Index]);
  X := X + Sz + 8;
  // farba: wstawka koloru i nazwa
  Y := Rect.Top + (Rect.Height - 2 * TH) div 2;
  Sw := TRect.Create(X, Y + 2, X + TH - 4, Y + TH - 2);
  C.Brush.Color := cDupInkColors[FInkIdx[Index]];
  C.Pen.Color := clGray;
  C.Rectangle(Sw);
  C.Brush.Style := bsClear;
  C.TextOut(Sw.Right + 6, Y, IntToStr(Index + 1) + '. ' + InkName(FInkIdx[Index]));
  // nazwa oryginalu
  if FPasses[Index].Source = dsFile then
  begin
    S2 := ExtractFileName(FPasses[Index].FileName);
    if S2 = '' then S2 := '—';
  end
  else
    S2 := T('Current appearance');
  C.TextOut(X, Y + TH, S2);
  C.Brush.Style := bsSolid;
end;

procedure TDuplicatorDlg.btnAddPassClick(Sender: TObject);
begin
  if Length(FPasses) >= cDupMaxPasses then Exit;
  SetPassCount(Length(FPasses) + 1);
  FActive := High(FPasses);
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnDelPassClick(Sender: TObject);
var
  I: Integer;
begin
  if Length(FPasses) <= 1 then Exit;
  FThumbs[FActive].Free;
  for I := FActive to High(FPasses) - 1 do
  begin
    FPasses[I] := FPasses[I + 1];
    FInkIdx[I] := FInkIdx[I + 1];
    FThumbs[I] := FThumbs[I + 1];
  end;
  FThumbs[High(FThumbs)] := nil;
  SetLength(FPasses, Length(FPasses) - 1);
  SetLength(FInkIdx, Length(FPasses));
  SetLength(FThumbs, Length(FPasses));
  FActive := Min(FActive, High(FPasses));
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnUpClick(Sender: TObject);
var
  P: TDupPass;
  K: Integer;
  B: TBitmap;
begin
  if FActive <= 0 then Exit;
  P := FPasses[FActive]; FPasses[FActive] := FPasses[FActive - 1]; FPasses[FActive - 1] := P;
  K := FInkIdx[FActive]; FInkIdx[FActive] := FInkIdx[FActive - 1]; FInkIdx[FActive - 1] := K;
  B := FThumbs[FActive]; FThumbs[FActive] := FThumbs[FActive - 1]; FThumbs[FActive - 1] := B;
  Dec(FActive);
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnDownClick(Sender: TObject);
var
  P: TDupPass;
  K: Integer;
  B: TBitmap;
begin
  if FActive >= High(FPasses) then Exit;
  P := FPasses[FActive]; FPasses[FActive] := FPasses[FActive + 1]; FPasses[FActive + 1] := P;
  K := FInkIdx[FActive]; FInkIdx[FActive] := FInkIdx[FActive + 1]; FInkIdx[FActive + 1] := K;
  B := FThumbs[FActive]; FThumbs[FActive] := FThumbs[FActive + 1]; FThumbs[FActive + 1] := B;
  Inc(FActive);
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.chkZoomClick(Sender: TObject);
begin
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnNextCopyClick(Sender: TObject);
begin
  Inc(FCopyNo);
  lblCopy.Caption := Format(T('Copy %d'), [FCopyNo]);
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnPaperClick(Sender: TObject);
var
  Col: TColor;
  I: Integer;
begin
  Col := FPaper;
  if PickColor(Col) then
  begin
    FPaper := Col;
    shpPaper.Brush.Color := FPaper;
    for I := 0 to High(FPasses) do
      RebuildThumb(I);
    lbPasses.Invalidate;
    ApplyPreview;
  end;
end;

procedure TDuplicatorDlg.cmbFormatChange(Sender: TObject);
begin
  if FFilling then Exit;
  ApplyPreview;
end;

procedure TDuplicatorDlg.rbSourceClick(Sender: TObject);
begin
  if FFilling then Exit;
  if rbFile.Checked then
  begin
    // plik bez wybranego oryginalu: od razu okno wyboru, po rezygnacji
    // zostaje biezacy obraz
    if FPasses[FActive].FileName = '' then
    begin
      btnBrowseClick(nil);
      if FPasses[FActive].FileName = '' then
      begin
        FFilling := True;
        try
          rbImage.Checked := True;
        finally
          FFilling := False;
        end;
        Exit;
      end;
    end;
    FPasses[FActive].Source := dsFile;
  end
  else
    FPasses[FActive].Source := dsImage;
  RebuildThumb(FActive);
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.btnBrowseClick(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Filter := GetImageFilter;
    Dlg.Options := Dlg.Options + [ofFileMustExist];
    if FPasses[FActive].FileName <> '' then
      Dlg.InitialDir := ExtractFilePath(FPasses[FActive].FileName);
    if not Dlg.Execute then Exit;
    if DupLoadOriginal(Dlg.FileName) = nil then
    begin
      MessageDlg(Format(T('Cannot load: %s'), [Dlg.FileName]), mtError, [mbOK], 0);
      Exit;
    end;
    FPasses[FActive].FileName := Dlg.FileName;
    FPasses[FActive].Source := dsFile;
  finally
    Dlg.Free;
  end;
  // wywolanie z rbSourceClick konczy sie tam (odswiezenie i podglad)
  if Sender = nil then Exit;
  RebuildThumb(FActive);
  ShowActivePass;
  ApplyPreview;
end;

procedure TDuplicatorDlg.PassControlChange(Sender: TObject);
begin
  if FFilling or (Length(FPasses) = 0) then Exit;
  if Sender = cmbMode then
  begin
    FPasses[FActive].Mode := TDupMode(Max(0, cmbMode.ItemIndex));
    // Auto tylko w Kresce: po zmianie trybu poziom 3, jesli byl Auto
    if (FPasses[FActive].Mode <> dmLine) and (FPasses[FActive].ScanLevel = 0) then
      FPasses[FActive].ScanLevel := 3;
    ShowActivePass;
  end
  else if Sender = cmbScan then
  begin
    if FPasses[FActive].Mode = dmLine then
      FPasses[FActive].ScanLevel := Max(0, cmbScan.ItemIndex)
    else
      FPasses[FActive].ScanLevel := Max(0, cmbScan.ItemIndex) + 1;
  end
  else if Sender = cmbScreen then
    FPasses[FActive].Screen := TDupScreen(Max(0, cmbScreen.ItemIndex))
  else if Sender = chkInkSaving then
    FPasses[FActive].InkSaving := chkInkSaving.Checked
  else if Sender = cmbScale then
    FPasses[FActive].ScalePct := cDupScales[EnsureRange(cmbScale.ItemIndex, 0, cDupScaleCount - 1)]
  else if Sender = cmbDrum then
  begin
    FInkIdx[FActive] := EnsureRange(cmbDrum.ItemIndex, 0, cDupInkCount - 1);
    FPasses[FActive].Ink := cDupInkColors[FInkIdx[FActive]];
    RebuildThumb(FActive);
    lbPasses.Invalidate;
  end
  else if Sender = cmbDensity then
    FPasses[FActive].Density := Max(0, cmbDensity.ItemIndex) + 1;
  ApplyPreview;
end;

procedure TDuplicatorDlg.tbPositionChange(Sender: TObject);
begin
  if FFilling or (Length(FPasses) = 0) then Exit;
  FPasses[FActive].PosYMm := tbVert.Position / 2;
  FPasses[FActive].PosXMm := tbHorz.Position / 2;
  UpdateReadouts;
  ApplyPreview;
end;

procedure TDuplicatorDlg.cmbDrumDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  Cb: TComboBox;
  Sw: TRect;
  Sz: Integer;
begin
  Cb := TComboBox(Control);
  Cb.Canvas.FillRect(Rect);
  if (Index < 0) or (Index >= cDupInkCount) then Exit;
  Sz := Rect.Height - 4;
  Sw := TRect.Create(Rect.Left + 2, Rect.Top + 2, Rect.Left + 2 + Sz, Rect.Top + 2 + Sz);
  Cb.Canvas.Brush.Color := cDupInkColors[Index];
  Cb.Canvas.Pen.Color := clGray;
  Cb.Canvas.Rectangle(Sw);
  Cb.Canvas.Brush.Style := bsClear;
  Cb.Canvas.TextOut(Sw.Right + 6,
    Rect.Top + (Rect.Height - Cb.Canvas.TextHeight('Wg')) div 2, Cb.Items[Index]);
  Cb.Canvas.Brush.Style := bsSolid;
end;

procedure TDuplicatorDlg.RefitButtons;
begin
  inherited;
  // zmiana czcionki moze przyjsc przed FormCreate (przejsc jeszcze nie ma)
  if Length(FPasses) = 0 then Exit;
  FillTexts;
  LayoutAll;
end;

// Uklad z czcionki: przejscia po lewej, arkusz w srodku, panel maszyny po
// prawej, OK/Anuluj na dole; rozmiar okna z zawartosci (FitToContent).
procedure TDuplicatorDlg.LayoutAll;
var
  M, G, RowH, TH, Inner, CapH, X, Y, ColL, ColC, ColR, LW, LblW, CbW, GrpW, I: Integer;

  function TW(const S: string): Integer;
  begin
    Result := Canvas.TextWidth(S);
  end;

  function ItemsW(Cb: TComboBox): Integer;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 0 to Cb.Items.Count - 1 do
      Result := Max(Result, TW(Cb.Items[K]));
    Result := Result + GetSystemMetrics(SM_CXVSCROLL) + 12;
  end;

  function CheckW(const S: string): Integer;
  begin
    Result := TW(S) + GetSystemMetrics(SM_CXMENUCHECK) + 12;
  end;

  procedure Place(C: TControl; ALeft, ATop: Integer);
  begin
    C.Left := ALeft;
    C.Top := ATop;
  end;

  // wiersz etykieta + lista w grupie
  procedure Row(L: TLabel; C: TControl; var AY: Integer);
  begin
    Place(L, Inner, AY + (RowH - L.Height) div 2);
    Place(C, Inner + LblW + G, AY);
    C.Width := CbW;
    AY := AY + RowH + G;
  end;

begin
  Canvas.Font.Assign(Font);
  M := CtrlGap * 3;
  G := CtrlGap * 2;
  Inner := CtrlGap * 2;
  RowH := cmbFormat.Height;
  TH := Canvas.TextHeight('Wg');
  CapH := TH;
  // wysokosc z czcionki, nie 17/18 px z .dfm - inaczej przy wiekszej czcionce
  // ucina ogonki liter (p, y, g, przecinek); wzorzec frmResizeDlg
  chkZoom.Height := TH + 4;
  chkInkSaving.Height := TH + 4;
  rbImage.Height := TH + 4;
  rbFile.Height := TH + 4;
  lblVertVal.Height := TH + 2;
  lblHorzVal.Height := TH + 2;

  // --- lewa kolumna: przejscia ---
  ColL := M;
  if FRowH <> Max(2 * TH + 10, 40) then
  begin
    // miniatury wielkosci wiersza listy
    FRowH := Max(2 * TH + 10, 40);
    for I := 0 to High(FPasses) do
      RebuildThumb(I);
  end;
  LW := TW('—');
  for I := 0 to cDupInkCount - 1 do
    LW := Max(LW, TW('4. ' + InkName(I)) + TH);
  LW := Max(LW, TW(T('Current appearance')));
  for I := 0 to High(FPasses) do
    if FPasses[I].FileName <> '' then
      LW := Max(LW, Min(TW(ExtractFileName(FPasses[I].FileName)), TW('W') * 16));
  LW := (FRowH - 6) + 8 + LW + 8 + GetSystemMetrics(SM_CXVSCROLL);
  FitButtonGroup([btnAddPass, btnDelPass, btnUp, btnDown]);
  LW := Max(LW, btnAddPass.Width * 2 + G);
  // przygotowanie plikow do druku - nad przebiegami (srodek wolny na podglad,
  // takze obrazow pionowych)
  // miniatura obrazu z glownego okna (tego, ktory przycisk rozdziela),
  // wielkosci miniatur przebiegow, przycisk obok niej
  FitButton(btnSeparate);
  pboxSource.SetBounds(Inner, CapH + Inner, FRowH - 6, FRowH - 6);
  LW := Max(LW, Max(Inner + pboxSource.Width + G + btnSeparate.Width + Inner,
    TW(grpPrepare.Caption) + 2 * Inner + G));
  Place(btnSeparate, pboxSource.Left + pboxSource.Width + G,
    CapH + Inner + Max(0, (pboxSource.Height - btnSeparate.Height) div 2));
  grpPrepare.SetBounds(ColL, M, LW, CapH + Inner +
    Max(pboxSource.Height, btnSeparate.Height) + Inner);
  Y := grpPrepare.Top + grpPrepare.Height + G;
  Place(lblPasses, ColL, Y);
  Y := Y + lblPasses.Height + CtrlGap;
  lbPasses.SetBounds(ColL, Y, LW, FRowH * cDupMaxPasses + 4);
  Y := Y + lbPasses.Height + G;
  btnAddPass.Width := (LW - G) div 2;
  btnDelPass.Width := btnAddPass.Width;
  btnUp.Width := btnAddPass.Width;
  btnDown.Width := btnAddPass.Width;
  Place(btnAddPass, ColL, Y);
  Place(btnDelPass, ColL + LW - btnDelPass.Width, Y);
  Y := Y + btnAddPass.Height + CtrlGap;
  Place(btnUp, ColL, Y);
  Place(btnDown, ColL + LW - btnDown.Width, Y);

  // --- srodek: arkusz (rozmiar z proporcji zdjecia, ShowDuplicatorDlg) ---
  ColC := ColL + LW + M;
  Place(pboxPreview, ColC, M);
  Y := pboxPreview.Top + pboxPreview.Height + G;
  chkZoom.Width := CheckW(chkZoom.Caption);
  Place(chkZoom, ColC, Y + (btnNextCopy.Height - chkZoom.Height) div 2);
  FitButton(btnNextCopy);
  lblCopy.AutoSize := True;
  Place(btnNextCopy, chkZoom.Left + chkZoom.Width + M, Y);
  Place(lblCopy, btnNextCopy.Left + btnNextCopy.Width + G,
    Y + (btnNextCopy.Height - lblCopy.Height) div 2);
  Y := Y + btnNextCopy.Height + G;
  FitButton(btnPaper);
  Place(btnPaper, ColC, Y);
  shpPaper.SetBounds(btnPaper.Left + btnPaper.Width + G,
    Y + (btnPaper.Height - RowH) div 2, RowH, RowH);
  Place(lblFormat, shpPaper.Left + shpPaper.Width + M,
    Y + (btnPaper.Height - lblFormat.Height) div 2);
  Place(cmbFormat, lblFormat.Left + lblFormat.Width + G, Y + (btnPaper.Height - RowH) div 2);
  cmbFormat.Width := ItemsW(cmbFormat);

  // --- prawa kolumna: panel maszyny ---
  ColR := ColC + Max(pboxPreview.Width,
    Max(lblCopy.Left + TW(Format(T('Copy %d'), [999])) - ColC,
        cmbFormat.Left + cmbFormat.Width - ColC)) + M;
  LblW := Max(TW(lblMode.Caption), Max(TW(lblScan.Caption), Max(TW(lblScreen.Caption),
    Max(TW(lblScale.Caption), Max(TW(lblDrum.Caption), Max(TW(lblDensity.Caption),
    Max(TW(lblVert.Caption), TW(lblHorz.Caption))))))));
  CbW := Max(ItemsW(cmbMode), Max(ItemsW(cmbScan), Max(ItemsW(cmbScreen),
    Max(ItemsW(cmbScale), Max(ItemsW(cmbDrum) + RowH, ItemsW(cmbDensity))))));
  GrpW := Inner + LblW + G + CbW + Inner;
  GrpW := Max(GrpW, Inner + CheckW(chkInkSaving.Caption) + Inner);

  // oryginal
  Y := CapH + Inner;
  rbImage.Width := CheckW(rbImage.Caption);
  Place(rbImage, Inner, Y);
  Y := Y + rbImage.Height + CtrlGap;
  rbFile.Width := CheckW(rbFile.Caption);
  Place(rbFile, Inner, Y + (btnBrowse.Height - rbFile.Height) div 2);
  FitButton(btnBrowse);
  Place(btnBrowse, rbFile.Left + rbFile.Width + G, Y);
  GrpW := Max(GrpW, btnBrowse.Left + btnBrowse.Width + Inner);
  Y := Y + btnBrowse.Height + CtrlGap;
  lblFile.AutoSize := False;
  lblFile.SetBounds(Inner, Y, GrpW - 2 * Inner, TH + 2);
  Y := Y + lblFile.Height + Inner;
  grpOriginal.SetBounds(ColR, M, GrpW, Y);

  // matryca
  Y := CapH + Inner;
  Row(lblMode, cmbMode, Y);
  Row(lblScan, cmbScan, Y);
  Row(lblScreen, cmbScreen, Y);
  Row(lblScale, cmbScale, Y);
  chkInkSaving.Width := CheckW(chkInkSaving.Caption);
  Place(chkInkSaving, Inner, Y);
  Y := Y + chkInkSaving.Height + Inner;
  grpMaster.SetBounds(ColR, grpOriginal.Top + grpOriginal.Height + G, GrpW, Y);

  // druk
  Y := CapH + Inner;
  cmbDrum.ItemHeight := RowH - 6;
  Row(lblDrum, cmbDrum, Y);
  Row(lblDensity, cmbDensity, Y);
  Place(lblPosition, Inner, Y);
  Y := Y + lblPosition.Height + CtrlGap;
  lblVertVal.Width := TW('-15,0 mm') + CtrlGap;
  lblHorzVal.Width := lblVertVal.Width;
  X := Inner + LblW + G;
  Place(lblVert, Inner, Y + (tbVert.Height - lblVert.Height) div 2);
  tbVert.SetBounds(X, Y, GrpW - X - lblVertVal.Width - Inner, tbVert.Height);
  Place(lblVertVal, tbVert.Left + tbVert.Width, Y + (tbVert.Height - lblVertVal.Height) div 2);
  Y := Y + tbVert.Height + CtrlGap;
  Place(lblHorz, Inner, Y + (tbHorz.Height - lblHorz.Height) div 2);
  tbHorz.SetBounds(X, Y, tbVert.Width, tbHorz.Height);
  Place(lblHorzVal, tbHorz.Left + tbHorz.Width, Y + (tbHorz.Height - lblHorzVal.Height) div 2);
  Y := Y + tbHorz.Height + Inner;
  grpPrint.SetBounds(ColR, grpMaster.Top + grpMaster.Height + G, GrpW, Y);

  // przyciski pod najnizsza kontrolka
  Y := Max(Max(btnDown.Top + btnDown.Height, btnPaper.Top + btnPaper.Height),
    grpPrint.Top + grpPrint.Height) + M;
  ButtonsToLeft([btnOK, btnCancel], M);
  btnOK.Top := Y;
  btnCancel.Top := Y;
  FitToContent(M, M);
  // FitToContent (uTitleBar.pas:163-164) daje kazdej liscie wiersz na jedna
  // linie tekstu - tu wiersz miesci miniature i dwie linie (zrzut wlasciciela
  // 2026-12-05: miniatura i teksty na sobie)
  lbPasses.ItemHeight := FRowH;
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TDuplicatorDlg.pboxPreviewPaint(Sender: TObject);
var
  R: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);
    if chkZoom.Checked then
    begin
      if (FZoomBmp = nil) or (FZoomBmp.Width = 0) then Exit;
      EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
      Draw((pboxPreview.Width - FZoomBmp.Width) div 2,
        (pboxPreview.Height - FZoomBmp.Height) div 2,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY));
    end
    else
    begin
      if (FWorkingPreview = nil) or (FWorkingPreview.Width = 0) then Exit;
      // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
      EffectMaskPreview(FWorkingPreview, FOriginalPreview);
      R := Rect(0, 0, pboxPreview.Width, pboxPreview.Height);
      StretchDraw(R, BeforeView(FWorkingPreview, FOriginalPreview));
      // ramka miejsca podgladu 100%
      if FSourceBmp.Width > FZoomBmp.Width then
      begin
        Brush.Style := bsClear;
        Pen.Color := clGray;
        Pen.Style := psDot;
        Rectangle(Round(FZoomX / FSourceBmp.Width * pboxPreview.Width),
          Round(FZoomY / FSourceBmp.Height * pboxPreview.Height),
          Round((FZoomX + FZoomBmp.Width) / FSourceBmp.Width * pboxPreview.Width),
          Round((FZoomY + FZoomBmp.Height) / FSourceBmp.Height * pboxPreview.Height));
        Pen.Style := psSolid;
        Brush.Style := bsSolid;
      end;
    end;
  end;
end;

end.
