unit uMacros;

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  uI18n;

type
  TMacroStep = record
    Code: string;      // identyfikator efektu, np. 'BLUR'
    Params: string;    // wartosci parametrow, separator '|'
  end;

  TMacro = record
    Name: string;
    Author: string;         // nieobowiazkowe, wpisywane w Zarzadzaniu makrami
    Description: string;
    SourceWidth: Integer;   // zdjecie, na ktorym nagrano makro; 0 = nieznane
    SourceHeight: Integer;
    Steps: array of TMacroStep;
  end;

  TMacroRecorder = class
  private
    FActive: Boolean;
    FSrcW, FSrcH: Integer;
    FSteps: array of TMacroStep;
    // numer kroku historii (UndoPos) kazdego nagranego kroku
    FPos: TArray<Integer>;
    // kroki wyjete z makra przez Cofnij, do przywrocenia przez Ponow
    FUndone: TArray<TMacroStep>;
    FUndonePos: TArray<Integer>;
    procedure ClearSteps;
  public
    // AW, AH: wymiary zdjecia na poczatku nagrywania
    procedure Start(AW, AH: Integer);
    procedure Stop(out M: TMacro);
    procedure Cancel;
    // APos: UndoPos po zatwierdzeniu efektu
    procedure Capture(const Code, Params: string; APos: Integer);
    // Kod nagranego kroku, ktory cofnie Cofnij z pozycji APos ('' = brak).
    function StepCodeAt(APos: Integer): string;
    // Ile nagranych krokow wypadnie po cofnieciu do pozycji APos (okno Historia).
    function CountStepsAfter(APos: Integer): Integer;
    // Wywolywac przy kazdym udanym Cofnij (APos = pozycja przed cofnieciem)
    // i Ponow (APos = pozycja po ponowieniu).
    procedure UndoStep(APos: Integer);
    procedure RedoStep(APos: Integer);
    function IsActive: Boolean;
    function StepCount: Integer;
  end;

const
  // Risografia nie wchodzi do makr (2026-12-23): przejscia moga brac oryginaly
  // z dysku. Kod zostaje dla Edycja -> Powtorz.
  cNoMacroCode = 'DUPLICATOR';

var
  // Dialog efektu ustawia ten rekord w bloku mrOk; FinishEffect (fMain) go
  // konsumuje i rejestruje krok w aktywnym rejestratorze.
  gMacroPending: TMacroStep;

function MacroRecorder: TMacroRecorder;
function MacroStepLabel(const Code: string): string;
function MacroStepDescription(const Step: TMacroStep): string;
function MacroStepDetails(const Step: TMacroStep): TArray<string>;
function MacroCodeForOpName(const OpName: string): string;
function MacroCodeKnown(const Code: string): Boolean;
// Ile wartosci czyta krok; krotszy zapis jest dopelniany pustymi (ApplyMacroStep).
function MacroMinParams(const Code: string): Integer;
// Jedno makro w JSON - wpis w macros.json i plik .fmacro (uMacroExchange).
function MacroToJson(const M: TMacro): TJSONObject;
function MacroFromJson(V: TJSONValue; out M: TMacro): Boolean;
function MacroFilePath: string;
procedure MacrosLoadFromFile;
// Zapis razem ze zmianami, ktore w tym czasie zapisal drugi uruchomiony program.
procedure MacrosSaveToFile;
// False = macros.json jest, ale nadal nie da sie go odczytac (zajety przez inny
// program). Zapis jest wtedy zablokowany, zeby nie skasowac makr z pliku.
function MacrosReady: Boolean;
function MacrosUnreadMessage: string;
// Komunikat o uszkodzonym macros.json; '' = brak, zwracany raz.
function MacrosTakeNotice: string;
procedure MacrosAdd(const M: TMacro);
procedure MacrosDelete(Index: Integer);
procedure MacroDeleteStep(MacroIndex, StepIndex: Integer);
procedure MacrosRename(Index: Integer; const NewName: string);
procedure MacrosSetInfo(Index: Integer; const AAuthor, ADescription: string);
procedure MacrosReplace(Index: Integer; const M: TMacro);
function MacrosIndexOf(const AName: string): Integer;   // -1 = brak
// Makra uzytkownika. Za nimi (Index >= MacrosCount) stoja makra z programu,
// tylko do odtwarzania i eksportu; MacrosTotal = wszystkie pokazywane na listach
// (makra z programu wedlug Prefs.MacroBuiltins).
function MacrosCount: Integer;
function MacroBuiltinCount: Integer;
function MacrosTotal: Integer;
function MacrosGet(Index: Integer): TMacro;

implementation

uses
  System.IOUtils, System.SyncObjs, uPrefs, frmComicDlg, frmReliefDlg, frmAutochromeDlg, uRiso, uWatermark, uLut3D,
  frmSelectiveColourDlg, frmCurvesDlg, frmShadowHighDlg, frmChromaAberDlg, frmGrayMixDlg, frmColorKeyDlg, frmRadialBlurDlg, frmClarityDlg, frmCanvasSizeDlg, frmExifFrameDlg, frmPhotoPrintDlg, frmAsciiArtDlg, frmColorBalanceDlg, uImageIO, uDistortOld, uPixelEngine, uScreenSetup;

type
  TLabelRec = record
    Code: string;
    LabelEN: string;
  end;

const
  cMacroLabels: array[0..136] of TLabelRec = (
    (Code: 'BLUR';          LabelEN: 'Blur'),
    (Code: 'BRIGHTNESS';    LabelEN: 'Brightness'),
    (Code: 'GAMMA';         LabelEN: 'Gamma correction'),
    (Code: 'LEVELS';        LabelEN: 'Levels'),
    (Code: 'SEPIA';         LabelEN: 'Sepia'),
    (Code: 'SOLARIZE';      LabelEN: 'Solarise'),
    (Code: 'CONTRAST';      LabelEN: 'Contrast'),
    (Code: 'SHARPEN';       LabelEN: 'Sharpen'),
    (Code: 'EMBOSS';        LabelEN: 'Emboss'),
    (Code: 'PIXELATE';      LabelEN: 'Pixelate'),
    (Code: 'VIGNETTE';      LabelEN: 'Vignette'),
    (Code: 'EDGE';          LabelEN: 'Edge detection'),
    (Code: 'FILMGRAIN';     LabelEN: 'Film grain'),
    (Code: 'AUTOCHROME';    LabelEN: 'Autochrome'),
    (Code: 'RELIEF';        LabelEN: 'Relief'),
    (Code: 'GLOW';          LabelEN: 'Glow'),
    (Code: 'OILPAINT';      LabelEN: 'Oil paint'),
    (Code: 'CROSSPROCESS';  LabelEN: 'Incorrect development'),
    (Code: 'BW';            LabelEN: 'Black & white'),
    (Code: 'GRAY';          LabelEN: 'Greyscale'),
    (Code: 'INVERT';        LabelEN: 'Negative'),
    (Code: 'FALSEIR';       LabelEN: 'False-colour infrared'),
    (Code: 'NIGHTVISION';   LabelEN: 'Night vision'),
    (Code: 'THERMAL';       LabelEN: 'Thermal'),
    (Code: 'ORTON';         LabelEN: 'Orton'),
    (Code: 'XRAY';          LabelEN: 'X-Ray'),
    (Code: 'CYANOTYPE';     LabelEN: 'Cyanotype'),
    (Code: 'SALTPRINT';     LabelEN: 'Salt print'),
    (Code: 'EQUALIZE';      LabelEN: 'Histogram equalisation'),
    (Code: 'WB1';           LabelEN: 'Workbench 1.x palette (OCS)'),
    (Code: 'WB2';           LabelEN: 'Workbench 2.x/3.x palette'),
    (Code: 'OCS32';         LabelEN: 'OCS 32-colour palette'),
    (Code: 'EHB64';         LabelEN: 'EHB 64-colour palette'),
    (Code: 'AGA256';        LabelEN: 'AGA 256-colour palette'),
    (Code: 'WB256';         LabelEN: 'Workbench 256-colour palette'),
    (Code: 'MAGICWB';       LabelEN: 'MagicWB palette (8 colours)'),
    (Code: 'HAM6';          LabelEN: 'HAM6 - 16 colours + Hold-Modify'),
    (Code: 'HAM8';          LabelEN: 'HAM8 - 64 colours + Hold-Modify'),
    (Code: 'FLIPH';         LabelEN: 'Mirror horizontally'),
    (Code: 'FLIPV';         LabelEN: 'Mirror vertically'),
    (Code: 'ROTL';          LabelEN: 'Rotate left'),
    (Code: 'ROTR';          LabelEN: 'Rotate right'),
    (Code: 'ROT180';        LabelEN: 'Rotate 180'),
    (Code: 'STRAIGHTEN';    LabelEN: 'Straighten scan'),
    (Code: 'ROTATE';        LabelEN: 'Rotate by any angle'),
    (Code: 'STEREOGRAM';    LabelEN: 'Stereogram'),
    (Code: 'CHARCOAL';      LabelEN: 'Charcoal'),
    (Code: 'QUANTIZE';      LabelEN: 'Posterise'),
    (Code: 'BOKEH';         LabelEN: 'Fake bokeh'),
    (Code: 'ENGRAVING';     LabelEN: 'Engraving'),
    (Code: 'LINERASTER';    LabelEN: 'Line raster'),
    (Code: 'CROSSHATCH';    LabelEN: 'Crosshatch'),
    (Code: 'RASTERKRZ';     LabelEN: 'Cross raster'),   // dawny sposob liczenia
    (Code: 'RASTERKRZ2';    LabelEN: 'Cross raster'),
    (Code: 'RASTERPUNKT';   LabelEN: 'Dot raster'),   // dawny sposob liczenia
    (Code: 'RASTERPUNKT2';  LabelEN: 'Dot raster'),
    (Code: 'POISSON';       LabelEN: 'Poisson raster'),   // dawny sposob liczenia
    (Code: 'POISSON2';      LabelEN: 'Poisson raster'),
    (Code: 'TSHIRT';        LabelEN: 'T-Shirt Design'),
    (Code: 'TSHIRT2';       LabelEN: 'T-Shirt Design'),   // z katem sita, sitem i kartka
    (Code: 'HALFTONE';      LabelEN: 'Halftone'),
    (Code: 'STIPPLE';       LabelEN: 'Stipple'),
    (Code: 'DICE';          LabelEN: 'Dice'),
    (Code: 'DICEIMG';       LabelEN: 'Image from dice'),
    (Code: 'RASTRCMYK';     LabelEN: 'Raster CMYK'),
    (Code: 'COLORIZE';      LabelEN: 'Colourise'),
    (Code: 'EMERGO';        LabelEN: 'Emergo'),
    (Code: 'DEHAZE';        LabelEN: 'Haze removal'),
    (Code: 'DENOISE';       LabelEN: 'Noise reduction'),
    (Code: 'WHITEBAL';      LabelEN: 'White balance'),
    (Code: 'OLDPRINT';      LabelEN: 'Restore old print'),
    (Code: 'GRADFILTER';    LabelEN: 'Graduated filter'),
    (Code: 'HSB';           LabelEN: 'HSB balance'),
    (Code: 'SELCOLOUR';     LabelEN: 'Selective colour'),
    (Code: 'CURVES';        LabelEN: 'Curves'),
    (Code: 'SHADHIGH';      LabelEN: 'Shadows and highlights'),
    (Code: 'GRAYMIX';       LabelEN: 'Greyscale with filters'),
    (Code: 'COLORKEY';      LabelEN: 'Keep one colour'),
    (Code: 'STARFILTER';    LabelEN: 'Star filter'),
    (Code: 'ASCIIART';      LabelEN: 'Image from letters'),
    (Code: 'RADIALBLUR';    LabelEN: 'Radial blur'),
    (Code: 'CLARITY';       LabelEN: 'Clarity'),
    (Code: 'SPOTLIGHT';     LabelEN: 'Spotlight'),
    (Code: 'MOTIONBLUR';    LabelEN: 'Motion blur'),
    (Code: 'WIND';          LabelEN: 'Wind'),
    (Code: 'MOSAIC';        LabelEN: 'Mosaic with grout'),
    (Code: 'AUTOTONE';      LabelEN: 'Auto tone'),
    (Code: 'AUTOCONTRAST';  LabelEN: 'Auto contrast'),
    (Code: 'AUTOCOLOR';     LabelEN: 'Auto colour'),
    (Code: 'AUTOBRIGHT';    LabelEN: 'Auto brightness'),
    (Code: 'CANVAS';        LabelEN: 'Frame and passe-partout'),
    (Code: 'EXIFFRAME';     LabelEN: 'EXIF data frame'),
    (Code: 'PHOTOPRINT';    LabelEN: 'Photo print'),
    (Code: 'SETDPI';        LabelEN: 'Change DPI'),
    (Code: 'COLORBAL';      LabelEN: 'Colour balance'),
    (Code: 'CHROMAB';       LabelEN: 'Chromatic aberration correction'),
    (Code: 'VIVID';         LabelEN: 'Vivid'),
    (Code: 'ENHANCE';       LabelEN: 'Photo enhancement'),
    (Code: 'OUTLINE';       LabelEN: 'Outline'),
    (Code: 'GLITCH';        LabelEN: 'Glitch'),
    (Code: 'CMYKMISREG';    LabelEN: 'CMYK misregistration'),
    (Code: 'MIMEOGRAPH';    LabelEN: 'Mimeograph'),
    (Code: 'C64';           LabelEN: 'C64 — Pepto / Colodore'),
    (Code: 'ZXSPECTRUM';    LabelEN: 'ZX Spectrum'),
    (Code: 'MACINTOSH';     LabelEN: 'Macintosh'),
    (Code: 'GAMEBOY';       LabelEN: 'Game Boy — DMG / Pocket'),
    (Code: 'NES';           LabelEN: 'NES (Nestopia)'),
    // BARREL, ARC, SWIRL: kroki z list wyboru sprzed 2026-10-31 (uDistortOld)
    (Code: 'BARREL';        LabelEN: 'Barrel distortion'),
    (Code: 'ARC';           LabelEN: 'Arc distortion'),
    (Code: 'SWIRL';         LabelEN: 'Swirl'),
    (Code: 'LENSDIST';      LabelEN: 'Barrel distortion'),
    (Code: 'ARC2';          LabelEN: 'Arc distortion'),
    (Code: 'SWIRL2';        LabelEN: 'Swirl'),
    (Code: 'POLAR';         LabelEN: 'Polar distortion'),
    (Code: 'FISHEYE';       LabelEN: 'Fisheye'),
    (Code: 'WATERRIPPLE';   LabelEN: 'Water ripple'),
    (Code: 'DUOTONE';       LabelEN: 'Duotone'),
    (Code: 'TRITONE';       LabelEN: 'Tritone'),
    (Code: 'QUADTONE';      LabelEN: 'Quad-tone'),
    (Code: 'SCREENPRINT';   LabelEN: 'Screen print'),
    (Code: 'MAKIETA';       LabelEN: 'Tilt-shift (miniature)'),
    (Code: 'LINOCUT';       LabelEN: 'Threshold'),
    (Code: 'LINOCUT2';      LabelEN: 'Linocut'),
    (Code: 'WATERMARK';     LabelEN: 'Watermark'),
    (Code: 'LUT3D';         LabelEN: 'Look from LUT file (.cube)'),
    (Code: 'PHOTOLOOK';     LabelEN: 'Colours from a photo'),
    (Code: 'AGONY';         LabelEN: 'Agony (gradient)'),
    (Code: 'AMIGAGRADIENT'; LabelEN: 'Copper'),
    (Code: 'AMIGABG';       LabelEN: 'Amiga background'),
    (Code: 'AMIGABGS';      LabelEN: 'Amiga background (stretched, MagicWB)'),
    (Code: 'COMIC';         LabelEN: 'Comic'),
    (Code: 'RISO1';         LabelEN: 'Multicolour screen print'),   // podzial wg jasnosci
    (Code: 'RISO2';         LabelEN: 'Multicolour screen print'),   // podzial wg barwy
    (Code: 'RISO4';         LabelEN: 'Multicolour screen print'),   // podzial wg kolorow
    (Code: 'RISO3';         LabelEN: 'Ink palette'),
    (Code: 'DUPLICATOR';    LabelEN: 'Risograph'),
    (Code: 'RESIZECROP';    LabelEN: 'Fit to size with crop')
  );

var
  gRecorder: TMacroRecorder;
  gMacros: array of TMacro;
  gMacrosUnread: Boolean = False;   // plik jest, ale odczyt sie nie udal
  // plik uszkodzony: najblizszy zapis nie robi z niego kopii .bak
  gMacrosDamaged: Boolean = False;
  gMacrosRestored: Boolean = False;  // brakujace makra wziete z .bak
  gMacrosNotice: Boolean = False;    // komunikat o uszkodzeniu do pokazania
  // zawartosc pliku przy ostatnim odczycie albo zapisie: tekst i makra w JSON
  gDiskText: string;
  gDisk: TArray<string>;

function MacroRecorder: TMacroRecorder;
begin
  if gRecorder = nil then
    gRecorder := TMacroRecorder.Create;
  Result := gRecorder;
end;

function MacroStepLabel(const Code: string): string;
var
  i: Integer;
begin
  for i := 0 to High(cMacroLabels) do
    if SameText(cMacroLabels[i].Code, Code) then
      Exit(T(cMacroLabels[i].LabelEN));
  Result := Code;
end;

// Nazwa kroku na liscie krokow Zarzadzania makrami - bez parametrow, te
// pokazuje panel szczegolow (MacroStepDetails). Komiks z nazwa stylu.
function MacroStepDescription(const Step: TMacroStep): string;
begin
  if SameText(Step.Code, 'COMIC') then
    Exit(ComicMacroName(Step.Params));
  Result := MacroStepLabel(Step.Code);
  if Result = '' then
    Result := '?';   // krok bez kodu (stare makra)
end;

// Efekty z jednym suwakiem: etykieta suwaka z .dfm okna efektu (klucz EN,
// tlumaczony przez T()), sprawdzone 2026-10-22 skryptem
// tools\tmp\makra_jeden_param2.py - kazdy klucz jest w i18n/english.tsv.
const
  cMacroParamLabels: array[0..22] of TLabelRec = (
    (Code: 'AMIGAGRADIENT'; LabelEN: 'Intensity (1-100):'),
    (Code: 'BLUR';          LabelEN: 'Intensity (1-100):'),
    (Code: 'BRIGHTNESS';    LabelEN: 'Brightness (0-200, default 100):'),
    (Code: 'CHARCOAL';      LabelEN: 'Intensity (1-100):'),
    (Code: 'DEHAZE';        LabelEN: 'Strength (0-100):'),
    (Code: 'DICE';          LabelEN: 'Cell size (4-64 px):'),
    (Code: 'DICEIMG';       LabelEN: 'Cell size (24-64 px):'),
    (Code: 'EDGE';          LabelEN: 'Detection sensitivity (1-100):'),
    (Code: 'EMBOSS';        LabelEN: 'Intensity (1-100):'),
    (Code: 'EMERGO';        LabelEN: 'Intensity (0-100):'),
    (Code: 'FILMGRAIN';     LabelEN: 'Intensity (1-50):'),
    (Code: 'GAMMA';         LabelEN: 'Gamma (100 = no change):'),
    (Code: 'GLOW';          LabelEN: 'Glow radius (1-20):'),
    (Code: 'HALFTONE';      LabelEN: 'Cell size (px):'),
    (Code: 'LINOCUT';       LabelEN: 'Threshold (1-100):'),
    (Code: 'OILPAINT';      LabelEN: 'Brush radius (1-10):'),
    (Code: 'OUTLINE';       LabelEN: 'Intensity (1-100):'),
    (Code: 'PIXELATE';      LabelEN: 'Cell size (1-100):'),
    (Code: 'SEPIA';         LabelEN: 'Intensity (0-100):'),
    (Code: 'SHARPEN';       LabelEN: 'Intensity (1-100):'),
    (Code: 'SOLARIZE';      LabelEN: 'Intensity (0-100):'),
    (Code: 'STIPPLE';       LabelEN: 'Dot sub-cell size (px):'),
    (Code: 'VIGNETTE';      LabelEN: 'Intensity (1-100):')
  );

// Tekst bez koncowego dwukropka (etykiety z .dfm, „Okres (px):”).
function StripColon(const S: string): string;
begin
  Result := StripLabelColon(S);
end;

// Etykieta suwaka bez zakresu i dwukropka: „Intensywnosc (0-100):” ->
// „Intensywnosc”.
function MacroParamLabel(const LabelEN: string): string;
var
  P: Integer;
begin
  // StripLabelColon: francuskie „(1–100) :” ma przed dwukropkiem U+00A0
  Result := StripLabelColon(T(LabelEN));
  if Result.EndsWith(')') then
  begin
    P := Result.LastIndexOf(' (');
    if P > 0 then
      SetLength(Result, P);
  end;
end;

// TColor zapisany w makrze jako liczba -> „R=.. G=.. B=..” (jak w oknie
// Risografii v3, bez tekstu do tlumaczenia).
function MacroColorStr(const S: string): string;
var
  C: Integer;
begin
  C := StrToIntDef(S, 0);
  Result := Format('R=%d G=%d B=%d', [C and $FF, (C shr 8) and $FF, (C shr 16) and $FF]);
end;

// Kroki z kilkoma parametrami (2026-10-22): kolejnosc parametrow jak przy
// zapisie (gMacroPending.Params w oknach efektow, spis:
// tools\tmp\makra_wiele_param.txt), etykiety z kluczy .dfm tych okien
// (sprawdzone w i18n/english.tsv: tools\tmp\makra_klucze.py). False = kod
// nieobslugiwany tutaj.
function MultiParamDetails(const Code: string; P: TArray<string>;
  out Lines: TArray<string>): Boolean;

  procedure Add(const S: string);
  begin
    Lines := Lines + [S];
  end;

  // Wiersz tylko z zapisana wartoscia: starsze makra nie maja ustawien
  // dodanych pozniej, a pusty wiersz wyglada na blad.
  procedure AddValue(const ALabel, AValue: string; const ASuffix: string = '');
  begin
    if AValue <> '' then
      Add(ALabel + LabelColon + AValue + ASuffix);
  end;

  // kolejne parametry od Start z etykietami suwakow
  procedure Nums(const Keys: array of string; Start: Integer = 0);
  var
    k: Integer;
  begin
    for k := 0 to High(Keys) do
      AddValue(MacroParamLabel(Keys[k]), P[Start + k]);
  end;

  function YesNo(const S: string): string;
  begin
    if S = '1' then Result := T('Yes') else Result := T('No');
  end;

const
  cCrossPresets: array[0..4] of string = ('E-6 in C-41', 'C-41 in E-6',
    'Kodak in Fuji developer', 'Fuji in Kodak developer', 'ECN-2 in C-41');
  cRippleSources: array[0..4] of string = ('Centre', 'Top-left', 'Bottom-left',
    'Top-right', 'Bottom-right');
  // Pozycje list wyboru okien C64 / Game Boy / Macintosh (frmC64Dlg.dfm,
  // frmGameBoyDlg.dfm, frmMacintoshDlg.dfm)
  cC64Palettes: array[0..1] of string = ('Pepto', 'Colodore');
  cC64Dither: array[0..2] of string = ('Floyd–Steinberg (smooth)',
    'Without dither', 'Pattern (retro)');
  cGameBoyPalettes: array[0..1] of string = ('DMG (green)', 'Pocket (grey)');
  cMacPalettes: array[0..2] of string = ('Black and white', '16 colours',
    '256 colours');
  // Naroznik Dopasuj z przycieciem - numeracja ImageResizeCrop (uTransform),
  // nie kolejnosc pozycji w oknie (frmResizeCropDlg.VisualToCorner)
  cCropCorners: array[0..3] of string = ('Top-left', 'Top-right',
    'Bottom-left', 'Bottom-right');
  // Przyciski warstw okna Risografii v3 (frmRisoV3Dlg.dfm)
  cRisoLayers: array[0..4] of string = ('Layer 1...', 'Layer 2...',
    'Layer 3...', 'Layer 4...', 'Layer 5...');
var
  N, L, Cnt, Ri, Ik: Integer;

  // zapis kroku bez pustych pol dopisanych przez wywolujacego
  function RawParams: string;
  begin
    Result := string.Join('|', P).TrimRight(['|']);
  end;

  // pozycja listy z parametru Idx: „Etykieta: nazwa”; poza zakresem - liczba
  procedure Pick(const LabelEN: string; const List: array of string; Idx: Integer);
  begin
    N := StrToIntDef(P[Idx], -1);
    if (N >= Low(List)) and (N <= High(List)) then
      Add(StripColon(T(LabelEN)) + LabelColon + T(List[N]))
    else
      Add(StripColon(T(LabelEN)) + LabelColon + P[Idx]);
  end;

  // roztrzasanie zapisane jako 1/0 (ZX Spectrum, Macintosh, Game Boy, NES)
  procedure DitherOnOff(Idx: Integer);
  begin
    if P[Idx] = '0' then
      Add(T('Dithering') + LabelColon + T('Disabled'))
    else
      Add(T('Dithering') + LabelColon + T('Enabled'));
  end;

  // kat sita x 10|lpi|kartka od P[Idx] (uScreenSetup); domyslne - nic
  procedure AddScreen(Idx: Integer);
  var
    S: TScreenSetup;
  begin
    S := ScreenSetupFromParams(P, Idx);
    if ScreenSetupToStr(S) = '' then Exit;
    Add(StripColon(T('Screen angle:')) + LabelColon + ScreenAngleText(S.Angle10));
    if S.Lpi = 0 then Exit;
    Add(StripColon(T('Screen ruling:')) + LabelColon + IntToStr(S.Lpi) + ' LPI');
    Add(StripColon(T('Paper size:')) + LabelColon + ScreenPaperText(S.Paper));
  end;

  procedure Colors(const Keys: array of string);
  var
    k: Integer;
  begin
    for k := 0 to High(Keys) do
      Add(StripColon(T(Keys[k])) + LabelColon + MacroColorStr(P[k]));
  end;

begin
  Lines := nil;
  Result := True;
  if Length(P) < 6 then SetLength(P, 6);   // brakujace pola = puste (GLITCH ma 6)
  if SameText(Code, 'AGONY') then
    Nums(['Hue top (0-360):', 'Hue bottom (0-360):', 'Number of bands (32-256):'])
  else if SameText(Code, 'AMIGABG') then
  begin
    Add(StripColon(T('Target resolution:')) + LabelColon + P[0] + ' × ' + P[1]);
    Add(MacroParamLabel('Background colour (MagicWB palette):') + LabelColon + MacroColorStr(P[2]));
  end
  else if SameText(Code, 'AMIGABGS') then
    Add(StripColon(T('Target resolution:')) + LabelColon + P[0] + ' × ' + P[1])
  else if SameText(Code, 'BW') then
  begin
    Nums(['Brightness before conversion (0-200):', 'Contrast before conversion (0-10):']);
    Add(T('Dithering') + LabelColon + YesNo(P[2]));
  end
  else if SameText(Code, 'BOKEH') then
    Nums(['Strength (1-100):', 'Centre X (0-100):', 'Centre Y (0-100):',
      'Radius (1-100):', 'Fade (0-100):'])
  // nowe efekty 2.0 (2026-12-20): etykiety z .dfm okien
  else if SameText(Code, 'STARFILTER') then
    Nums(['Number of arms (4-16):', 'Ray length (1-100):',
      'Brightness threshold (1-100):', 'Ray brightness (1-100):',
      'Star rotation (0-90°):'])
  else if SameText(Code, 'ASCIIART') then
  begin
    // wielkosc znaku: ulamek krotszego boku ze skali suwaka, jako procent
    if Length(P) > 0 then
      Add(T('Character size') + LabelColon +
        FormatFloat('0.00', AsciiRatio(StrToIntDef(P[0], 30)) * 100) + '%');
    if Length(P) > 1 then Pick('Characters', cAsciiCharSets, 1);
    if Length(P) > 2 then Pick('Colours', cAsciiColours, 2);
  end
  else if SameText(Code, 'CLARITY') then
  begin
    // sila|promien w promilach (frmClarityDlg), odczyty jak w oknie
    if Length(P) > 0 then
      Add(T('Strength') + LabelColon + ClarityStrengthText(StrToIntDef(P[0], 0)));
    if Length(P) > 1 then
      Add(T('Radius') + LabelColon + ClarityRadiusText(StrToIntDef(P[1], 30)));
  end
  else if SameText(Code, 'RADIALBLUR') then
  begin
    Pick('Blur type', cRadialKinds, 0);
    Nums(['Strength (1-100):', 'Centre X (0-100):', 'Centre Y (0-100):'], 1);
  end
  else if SameText(Code, 'SPOTLIGHT') then
  begin
    if Length(P) < 12 then SetLength(P, 12);
    Nums(['Exposure (0-200%):', 'Ambient light (0-100%):', 'Light (0-100%):',
      'Reach (1-100):', 'Edge softness (0-100):', 'Lamp height (0-90°):',
      'Direction (0-359°):', 'Centre X (0-100):', 'Centre Y (0-100):']);
    Add(MacroParamLabel('Light colour:') + LabelColon + MacroColorStr(P[9]));
    Add(MacroParamLabel('Ambient colour:') + LabelColon + MacroColorStr(P[10]));
    AddValue(MacroParamLabel('Beam spread (1-90°):'), P[11]);
  end
  else if SameText(Code, 'MOTIONBLUR') then
    Nums(['Angle (0-359°):', 'Length (1-100):'])
  else if SameText(Code, 'WIND') then
    Nums(['Angle (0-359°):', 'Length (1-100):', 'Streak density (1-100):'])
  else if SameText(Code, 'MOSAIC') then
    Nums(['Tile size (1-100):', 'Irregularity (0-100):', 'Grout width (0-100):',
      'Grout brightness (0-100):'])
  else if SameText(Code, 'OLDPRINT') then
    Nums(['Colour restoration (0-100):', 'Temperature (cooler - warmer):',
      'Brightness (0-200, default 100):'])
  else if SameText(Code, 'WHITEBAL') then
  begin
    Nums(['Red (100 = no change):', 'Green (100 = no change):', 'Blue (100 = no change):']);
    // starsze makra maja tylko R|G|B
    Nums(['Temperature (cooler - warmer):', 'Tint (green - magenta):'], 3);
  end
  else if SameText(Code, 'DENOISE') then
  begin
    if Length(P) < 5 then SetLength(P, 5);
    Nums(['Luminance noise (0-100):', 'Colour noise (0-100):', 'Detail (0-100):',
      'JPEG blocks (0-100):']);
    Add(T('Remove hot pixels') + LabelColon + YesNo(P[4]));
  end
  else if SameText(Code, 'GRADFILTER') then
  begin
    if Length(P) < 7 then SetLength(P, 7);
    Nums(['Strength (0-100):', 'Transition softness (0-100):', 'Direction (0-359°):',
      'Centre X (0-100):', 'Centre Y (0-100):']);
    if (P[5] = '') or (P[5] = '-1') then
      Add(T('Top colour') + LabelColon + T('No colour'))
    else
      Add(T('Top colour') + LabelColon + MacroColorStr(P[5]));
    if (P[6] = '') or (P[6] = '-1') then
      Add(T('Bottom colour') + LabelColon + T('No colour'))
    else
      Add(T('Bottom colour') + LabelColon + MacroColorStr(P[6]));
  end
  else if SameText(Code, 'HSB') then
    Nums(['Hue (0-200, default 100):', 'Saturation (0-200, default 100):',
      'Brightness (0-200, default 100):'])
  else if SameText(Code, 'SELCOLOUR') then
  begin
    // 24 liczby: zakres po zakresie odcien|nasycenie|jasnosc; tylko zakresy
    // ze zmianami (frmSelectiveColourDlg.SelColourParams)
    if Length(P) < cSelColourRangeCount * 3 then
      SetLength(P, cSelColourRangeCount * 3);
    for Ri := 0 to cSelColourRangeCount - 1 do
      if (StrToIntDef(P[Ri * 3], 0) <> 0) or (StrToIntDef(P[Ri * 3 + 1], 0) <> 0) or
        (StrToIntDef(P[Ri * 3 + 2], 0) <> 0) then
        Add(T(cSelColourRanges[Ri]) + LabelColon +
          MacroParamLabel('Hue:') + ' ' + IntToStr(StrToIntDef(P[Ri * 3], 0)) + ', ' +
          MacroParamLabel('Saturation:') + ' ' + IntToStr(StrToIntDef(P[Ri * 3 + 1], 0)) + ', ' +
          MacroParamLabel('Lightness:') + ' ' + IntToStr(StrToIntDef(P[Ri * 3 + 2], 0)));
  end
  else if SameText(Code, 'VIVID') then
    Nums(['Strength (0 = none, 100 = max):', 'Saturation (0-100):',
      'Contrast (0 = none, 100):', 'Shadow curve (1 = gentle, 5):'])
  else if SameText(Code, 'ENHANCE') then
    Nums(['Effect strength (0-100):', 'Smart Curves (0-100):'])
  else if SameText(Code, 'GLITCH') then
    Nums(['RGB channel shift (0-30):', 'Line jitter (0-100):', 'Noise (0-100):',
      'CRT effect (0-100):', 'Block loss (0-100):', 'Horizontal band shifts (0-100):'])
  else if SameText(Code, 'CMYKMISREG') then
    Nums(['C:', 'M:', 'Y (px):'])
  else if SameText(Code, 'LINOCUT2') then
  begin
    // prog|uproszczenie|min. powierzchnia (frmLinocut2Dlg); trzeci od 2026-10-25
    Nums(['Threshold (1-100):', 'Simplification:']);
    AddValue(MacroParamLabel('Min. area (px):'), P[2]);
  end
  else if SameText(Code, 'MIMEOGRAPH') then
  begin
    // zapis: ziarnistosc|krawedzie|toner|farba|zuzycie (frmStencilDlg)
    Nums(['Graininess:', 'Edge sensitivity:', 'Toner:']);
    Add(StripColon(T('Ink colour')) + LabelColon + MacroColorStr(P[3]));
    Add(MacroParamLabel('Ink wear:') + LabelColon + P[4]);
  end
  else if SameText(Code, 'C64') then
  begin
    Pick('Palette:', cC64Palettes, 0);
    Pick('Dithering', cC64Dither, 1);
    if (Length(P) > 2) and (P[2] = '1') then
      Add(T('Computer screen') + LabelColon + T('Yes'));
  end
  else if SameText(Code, 'ZXSPECTRUM') then
  begin
    DitherOnOff(0);
    if (Length(P) > 1) and (P[1] = '1') then
      Add(T('Computer screen') + LabelColon + T('Yes'));
  end
  else if SameText(Code, 'NES') then
  begin
    DitherOnOff(0);
    if (Length(P) > 1) and (P[1] = '1') then
      Add(T('Computer screen') + LabelColon + '256 × 240');
  end
  else if SameText(Code, 'MACINTOSH') then
  begin
    Pick('Palette:', cMacPalettes, 0);
    DitherOnOff(1);
    if Length(P) > 2 then
      if P[2] = '1' then
        Add(T('Computer screen') + LabelColon + '512 × 342')
      else if P[2] = '2' then
        Add(T('Computer screen') + LabelColon + '640 × 480');
  end
  else if SameText(Code, 'GAMEBOY') then
  begin
    Pick('Palette:', cGameBoyPalettes, 0);
    DitherOnOff(1);
    if (Length(P) > 2) and (P[2] = '1') then
      Add(T('Computer screen') + LabelColon + '160 × 144');
  end
  else if SameText(Code, 'BARREL') then
  begin
    N := cOldBarrel[OldBarrelIndex(StrToIntDef(P[0], 0))];
    if N < 0 then
      Add(T('Barrel') + LabelColon + IntToStr(-N))
    else
      Add(T('Pincushion') + LabelColon + IntToStr(N));
  end
  else if SameText(Code, 'ARC') then
  begin
    N := OldArcIndex(StrToIntDef(P[0], 0));
    Add(T('Angle') + LabelColon + IntToStr(cOldArcAngle[N]) + '°');
    if cOldArcTurn[N] <> 0 then
      Add(T('Rotation') + LabelColon + IntToStr(cOldArcTurn[N]) + '°');
  end
  else if SameText(Code, 'SWIRL') then
    Add(T('Angle') + LabelColon +
      IntToStr(cOldSwirl[OldSwirlIndex(StrToIntDef(P[0], 0))]) + '°')
  else if SameText(Code, 'POLAR') and IsOldPolar(RawParams, N) then
  begin
    Add(T('Angle') + LabelColon + IntToStr(cOldPolar[N].Angle) + '°');
    Add(T('Radius') + LabelColon + IntToStr(cOldPolar[N].Radius) + '%');
    Add(T('Hole') + LabelColon + IntToStr(cOldPolar[N].Hole) + '%');
  end
  else if SameText(Code, 'WATERRIPPLE') and IsOldRipple(RawParams) then
  begin
    if P[0] = '4' then N := 1 else N := 0;
    Add(StripColon(T('Anchor:')) + LabelColon + T(cRippleSources[N]));
    Add(T('Strength') + LabelColon + P[1] + '%');
    Add(T('Wave density') + LabelColon + P[2] + '%');
  end
  else if SameText(Code, 'LENSDIST') then
  begin
    if StrToIntDef(P[0], 0) < 0 then
      Add(T('Barrel') + LabelColon + IntToStr(Abs(StrToIntDef(P[0], 0))))
    else
      Add(T('Pincushion') + LabelColon + P[0]);
  end
  else if SameText(Code, 'ARC2') then
    Add(T('Angle') + LabelColon + P[0] + '°')
  else if SameText(Code, 'SWIRL2') then
  begin
    Add(T('Angle') + LabelColon + P[0] + '°');
    Add(T('Radius') + LabelColon + P[1] + '%');
  end
  else if SameText(Code, 'FISHEYE') then
  begin
    Add(T('Strength') + LabelColon + P[0] + '%');
    Add(T('Circle') + LabelColon + YesNo(P[1]));
  end
  else if SameText(Code, 'POLAR') then
  begin
    Add(T('Angle') + LabelColon + P[0] + '°');
    AddValue(T('Radius'), P[1], '%');
    AddValue(T('Hole'), P[2], '%');
    AddValue(T('Rotation'), P[3], '°');
    Add(T('Inside out') + LabelColon + YesNo(P[4]));
  end
  else if SameText(Code, 'WATERRIPPLE') then
  begin
    Pick('Anchor:', cRippleSources, 0);
    Nums(['Strength', 'Wave density'], 1);
  end
  else if SameText(Code, 'DUOTONE') then
    Colors(['Colour 1 (shadows)', 'Colour 2 (highlights)'])
  else if SameText(Code, 'TRITONE') then
    Colors(['Colour 1 (shadows)', 'Colour 2 (midtones)', 'Colour 3 (highlights)'])
  else if SameText(Code, 'QUADTONE') then
    Colors(['Colour 1 (shadows)', 'Colour 2 (midtones)', 'Colour 3 (highlights)',
      'Colour 4 (extreme highlights)'])
  else if SameText(Code, 'CONTRAST') then
  begin
    if P[0] = '1' then
      Add(StripColon(T('Mode:')) + LabelColon + T('Increase'))
    else
      Add(StripColon(T('Mode:')) + LabelColon + T('Decrease'));
    Nums(['Intensity (1-10):'], 1);
  end
  else if SameText(Code, 'CROSSPROCESS') then
  begin
    N := StrToIntDef(P[0], -1);
    if (N >= Low(cCrossPresets)) and (N <= High(cCrossPresets)) then
      Add(StripColon(T('Preset:')) + LabelColon + T(cCrossPresets[N]))
    else
      Result := False;
  end
  else if SameText(Code, 'CROSSHATCH') then
    Nums(['Cell size (px):', 'Maximum line thickness (px):'])
  else if SameText(Code, 'ENGRAVING') then
    Nums(['Line angle (0-179):', 'Cell size (px):', 'Maximum line thickness (px):'])
  else if SameText(Code, 'LINERASTER') then
    Nums(['Line angle (0-179):', 'Cell size (px):', 'Maximum line thickness (px):',
      'Follow shape (0-100):'])
  else if SameText(Code, 'COLORIZE') then
  begin
    Add(MacroColorStr(P[0]));
    Nums(['Intensity (0-100):'], 1);
  end
  else if SameText(Code, 'LEVELS') then
    // zapis: czern|biel|gamma (frmLevelsDlg) - inna kolejnosc niz w oknie
    Nums(['Black point (0-255):', 'White point (0-255):', 'Gamma (10-500, 100=1.0):'])
  else if SameText(Code, 'MAKIETA') then
    Nums(['Strength (1-100):', 'Band position (0-100):', 'Band height (1-100):', 'Fade (0-100):'])
  else if SameText(Code, 'QUANTIZE') then
  begin
    Nums(['Number of colours (2-64):']);
    Add(T('Dithering') + LabelColon + YesNo(P[1]));
  end
  else if SameText(Code, 'RASTERKRZ') or SameText(Code, 'RASTERKRZ2') then
    Nums(['Cell size (4-64 px):', 'Maximum line thickness (1-64):',
      'Line angle 1 (0-179°):', 'Line angle 2 (0-179°):'])
  else if SameText(Code, 'RASTERPUNKT') or SameText(Code, 'RASTERPUNKT2') then
  begin
    Nums(['Cell size (4-64 px):', 'Dot screen angle (0-45°):',
      'Maximum dot size (10-100%):', 'Tone curve (30-300, 100 = linear):']);
    // zapis w dziesiatych czesciach px, okno pokazuje 0.0-2.0
    Add(MacroParamLabel('Edge smoothing (0.0-2.0 px):') + LabelColon +
      FormatFloat('0.0', StrToIntDef(P[4], 0) / 10.0));
  end
  else if SameText(Code, 'POISSON') or SameText(Code, 'POISSON2') then
  begin
    // zapis w dziesiatych czesciach %
    Add(MacroParamLabel('Dot size (% of short side):') + LabelColon +
      FormatFloat('0.0', StrToIntDef(P[0], 0) / 10.0) + '%');
    if SameText(Code, 'POISSON2') then
      Nums(['Brightness:'], 1)
    else
      Nums(['Tone curve (10-500, 100 = linear):'], 1);
  end
  else if SameText(Code, 'EMERGO') and (Length(P) > 1) then
    // zapis: intensywnosc|rozjasnienie
    Nums(['Intensity (0-100):', 'Brightening (0-100):'])
  else if SameText(Code, 'TSHIRT') or SameText(Code, 'TSHIRT2') then
  begin
    // zapis: kolory|raster|mnoznik (pozycja suwaka 1..16, x0,25)|min. obszar
    Nums(['Number of colours:']);
    Add(T('Simulate screenprint raster') + LabelColon + YesNo(P[1]));
    Add(MacroParamLabel('Dot size multiplier:') + LabelColon +
      FormatFloat('0.00×', StrToIntDef(P[2], 4) * 0.25));
    Nums(['Min. area (px):'], 3);
    // od P[4] (TSHIRT2: od P[7], przed nimi kat x 10|lpi|kartka): farby
    // wybrane recznie w oknie; puste = kolor palety zdjecia
    N := 4;
    if SameText(Code, 'TSHIRT2') then
    begin
      AddScreen(4);
      N := 7;
    end;
    for Ik := N to High(P) do
      if (Ik <= N + 5) and (P[Ik] <> '') then
        Add(T('Assign ink ' + IntToStr(Ik - N + 1)) + LabelColon + MacroColorStr(P[Ik]));
  end
  else if SameText(Code, 'RASTRCMYK') then
    Nums(['Cell size (px):', 'Dot scale (%):'])
  else if SameText(Code, 'AUTOCHROME') then
  begin
    Add(StripColon(T('Plate condition:')) + LabelColon + AutochromeLookName(StrToIntDef(P[0], -1)));
    Nums(['Saturation:', 'Grain size (%):', 'Graininess:'], 1);
  end
  else if SameText(Code, 'RELIEF') then
  begin
    Nums(['Depth (1-100):']);
    Add(StripColon(T('Material:')) + LabelColon + ReliefMaterialName(StrToIntDef(P[1], -1)));
  end
  else if SameText(Code, 'SCREENPRINT') then
  begin
    Add(T('Ink colour') + LabelColon + MacroColorStr(P[0]));
    Add(T('Paper colour') + LabelColon + MacroColorStr(P[1]));
    Nums(['Ink amount (lighter = less):'], 2);
    AddScreen(3);
  end
  else if SameText(Code, 'RISO1') or SameText(Code, 'RISO2') or
    SameText(Code, 'RISO4') then
  begin
    // zapis: numer palety (CMYK albo para farb, uRiso.RisoPairIndex)|odwrotna kolejnosc
    // farb 0/1 (od 2.1, brak = 0); kod kroku = podzial
    // na farby (RISO1 wg jasnosci, RISO2 wg barwy, RISO4 wg kolorow)
    if SameText(Code, 'RISO1') then
      Add(StripColon(T('Ink separation:')) + LabelColon + T('By brightness'))
    else if SameText(Code, 'RISO2') then
      Add(StripColon(T('Ink separation:')) + LabelColon + T('By hue'))
    else
      Add(StripColon(T('Ink separation:')) + LabelColon + T('Operator''s choice'));
    N := StrToIntDef(P[0], -1);
    if RisoPaletteValid(N) then
      Add(StripColon(T('Palette:')) + LabelColon + GetRisoPaletteName(N))
    else
      Add(StripColon(T('Palette:')) + LabelColon + P[0]);
    if P[1] = '1' then
      Add(T('Reverse ink order') + LabelColon + T('Yes'));
    AddScreen(2);
  end
  else if SameText(Code, 'RISO3') then
  begin
    // zapis: liczba warstw|kolor 1|...|kolor N (frmRisoV3Dlg); etykiety
    // przyciskow okna bez wielokropka („Warstwa 1...”, FR „Calque 1…”)
    Cnt := StrToIntDef(P[0], 0);
    if Cnt > 5 then Cnt := 5;
    Add(StripColon(T('Number of layers:')) + LabelColon + P[0]);
    for L := 1 to Cnt do
      Add(T(cRisoLayers[L - 1]).TrimRight(['.', '…']) + LabelColon + MacroColorStr(P[L]));
  end
  else if SameText(Code, 'RESIZECROP') then
  begin
    // zapis: szerokosc|wysokosc|naroznik (fMain.mnuResizeCropClick)
    Add(StripColon(T('Width (px):')) + LabelColon + P[0]);
    Add(StripColon(T('Height (px):')) + LabelColon + P[1]);
    Pick('Anchor:', cCropCorners, 2);
  end
  else if SameText(Code, 'STRAIGHTEN') then
    Add(MacroParamLabel('Straightening angle (-10 to +10 degrees):') + LabelColon +
      FloatToStr(StrToFloatDef(P[0], 0, TFormatSettings.Invariant)) + '°')
  else if SameText(Code, 'ROTATE') then
  begin
    // kat|rogi (fMain.mnuStraightenClick)
    Add(T('Angle') + LabelColon +
      FloatToStr(StrToFloatDef(P[0], 0, TFormatSettings.Invariant)) + '°');
    if (Length(P) > 1) and (P[1] = '1') then
      Add(T('Whole image (transparent corners)'))
    else
      Add(T('Crop to rectangle'));
  end
  else if SameText(Code, 'EQUALIZE') then
  begin
    if SameText(P[0], 'lum') then
      Add(StripColon(T('Equalisation')) + LabelColon + T('Equalise brightness'))
    else if SameText(P[0], 'rgb') then
      Add(StripColon(T('Equalisation')) + LabelColon + T('Equalise RGB channels'))
    else
      Result := False;
  end
  else
    Result := False;
end;

// Znak wodny: etykiety z okna (frmWatermarkDlg); czcionka i kolor pominiete -
// ich jedyne klucze to napisy przyciskow.
function WatermarkMacroDetails(const Params: string): TArray<string>;
const
  cAnchors: array[0..8] of string = ('Top-left', 'Top centre', 'Top-right',
    'Middle-left', 'Centre', 'Middle-right',
    'Bottom-left', 'Bottom centre', 'Bottom-right');
var
  W: TWatermarkParams;
begin
  W := StrToWatermarkParams(Params);
  if W.Kind = wkLogo then
    Result := [T('Logo (PNG image)') + LabelColon + ExtractFileName(W.LogoPath)]
  else
    Result := [T('Text') + LabelColon + W.Text];
  if W.Tiled then
    Result := Result + [T('Repeat across the whole photo')]
  else
    Result := Result + [StripColon(T('Position:')) + LabelColon + T(cAnchors[W.Anchor])];
  Result := Result + [StripColon(T('Size:')) + LabelColon + IntToStr(W.SizePct) + '%',
    StripColon(T('Margin:')) + LabelColon + IntToStr(W.MarginPct) + '%',
    StripColon(T('Opacity:')) + LabelColon + IntToStr(W.Opacity) + '%'];
  if W.Kind = wkText then
    if W.Shadow then
      Result := Result + [T('Shadow under text') + LabelColon + T('Yes')]
    else
      Result := Result + [T('Shadow under text') + LabelColon + T('No')];
end;

// „Ekran komputera” w krokach amigowych; wylaczony = bez wiersza
function AmigaScreenDetails(const S: string): TArray<string>;
begin
  Result := nil;
  if S = '1' then
    Result := [T('Computer screen') + LabelColon + '320 × 256']
  else if S = '2' then
    Result := [T('Computer screen') + LabelColon + '640 × 512'];
end;

// Wiersze panelu szczegolow wybranego kroku: Komiks z etykietami
// (frmComicDlg), efekty z jednym suwakiem z etykieta suwaka, kroki z kilkoma
// parametrami (MultiParamDetails); nieznane - parametry numerowane.
function MacroStepDetails(const Step: TMacroStep): TArray<string>;
var
  P, Lines: TArray<string>;
  i: Integer;
begin
  if SameText(Step.Code, 'COMIC') then
    Exit(ComicMacroDetails(Step.Params));
  Result := nil;
  if Step.Params = '' then Exit;
  // parametr rozroznia tylko dawne i nowe obliczenia (uAutoCorrect)
  if SameText(Step.Code, 'AUTOBRIGHT') or SameText(Step.Code, 'AUTOTONE') or
    SameText(Step.Code, 'AUTOCOLOR') then Exit;
  if SameText(Step.Code, 'WATERMARK') then
    Exit(WatermarkMacroDetails(Step.Params));
  // Wyglad z pliku LUT: sciezka|sila (frmLutDlg)
  if SameText(Step.Code, 'LUT3D') then
  begin
    P := Step.Params.Split(['|']);
    if Length(P) > 0 then
      Result := [T('File') + LabelColon + LutDisplayName(LutUnesc(P[0]))];
    if Length(P) > 1 then
      Result := Result + [StripColon(T('Strength:')) + LabelColon + P[1] + '%'];
    Exit;
  end;
  // Kolorystyka ze zdjecia: same suwaki, pomiar wzorca pominiety (uPhotoLook)
  if SameText(Step.Code, 'PHOTOLOOK') then
  begin
    P := Step.Params.Split(['|']);
    if Length(P) > 2 then
      Result := [StripColon(T('Brightness:')) + LabelColon + P[0],
        StripColon(T('Saturation:')) + LabelColon + P[1],
        StripColon(T('Colour tint:')) + LabelColon + P[2]];
    Exit;
  end;
  if SameText(Step.Code, 'CURVES') then
    Exit(CurvesMacroDetails(Step.Params));
  // Cienie i swiatla: swiatla|poltony|cienie dla RGB, R, G, B (frmShadowHighDlg)
  if SameText(Step.Code, 'SHADHIGH') then
    Exit(ShadHighMacroDetails(Step.Params));
  // Korekta aberracji chromatycznej: poziom|kolory (frmChromaAberDlg)
  if SameText(Step.Code, 'CHROMAB') then
    Exit(ChromaMacroDetails(Step.Params));
  if SameText(Step.Code, 'GRAYMIX') then
    Exit(GrayMixMacroDetails(Step.Params));
  // Zostaw jeden kolor: kolor|tolerancja|miekkosc|... (frmColorKeyDlg)
  if SameText(Step.Code, 'COLORKEY') then
    Exit(ColorKeyMacroDetails(Step.Params));
  if SameText(Step.Code, 'CANVAS') then
    Exit(CanvasMacroDetails(Step.Params));
  // Ramka z danymi EXIF: margines|napis|czarna (frmExifFrameDlg)
  if SameText(Step.Code, 'EXIFFRAME') then
    Exit(ExifFrameMacroDetails(Step.Params));
  // Odbitka: format|papier|brzeg|ciecie (frmPhotoPrintDlg)
  if SameText(Step.Code, 'PHOTOPRINT') then
    Exit(PhotoPrintMacroDetails(Step.Params));
  // Zmien DPI: sama liczba (fMain.mnuChangeDpiClick)
  if SameText(Step.Code, 'SETDPI') then
  begin
    // nie Exit([...]) - kompilator bierze nawias za zbior (E2001)
    Result := [T('Resolution') + ' (DPI)' + LabelColon + Step.Params];
    Exit;
  end;
  if SameText(Step.Code, 'COLORBAL') then
    Exit(ColorBalMacroDetails(Step.Params));
  P := Step.Params.Split(['|']);
  // Ziarno filmowe: sila|wielkosc w % (frmFilmGrainDlg); sama sila - makra
  // z 1.9.0, z tabeli cMacroParamLabels
  if SameText(Step.Code, 'FILMGRAIN') and (Length(P) >= 2) then
  begin
    Result := [MacroParamLabel('Intensity (1-50):') + LabelColon + P[0],
      StripColon(T('Grain size (%):')) + LabelColon + P[1]];
    Exit;
  end;
  // Usuwanie mgly z ochrona jasnego nieba: sila|1 (frmUsunMgleDlg); sama
  // sila - jak dotad, z tabeli cMacroParamLabels
  if SameText(Step.Code, 'DEHAZE') and (Length(P) >= 2) then
  begin
    Result := [MacroParamLabel('Strength (0-100):') + LabelColon + P[0]];
    if P[1] = '1' then
      Result := Result + [T('Protect bright sky') + LabelColon + T('Yes')]
    else
      Result := Result + [T('Protect bright sky') + LabelColon + T('No')];
    Exit;
  end;
  // Obraz z kostek: mm|cm|zamalowane jedynki (frmDiceImgDlg); sama komorka
  // w px - dawne makra, z tabeli cMacroParamLabels
  if SameText(Step.Code, 'DICEIMG') and (Length(P) >= 3) then
  begin
    Result := [StripColon(T('Die size:')) + LabelColon + P[0] + ' mm',
      MacroParamLabel('Longer side of the picture (30-200 cm):') + LabelColon + P[1] + ' cm'];
    if P[2] = '1' then
      Result := Result + [T('Black out the ones') + LabelColon + T('Yes')]
    else
      Result := Result + [T('Black out the ones') + LabelColon + T('No')];
    Exit;
  end;
  // Wyostrzenie z sila i progiem: promien|sila|prog (frmSharpenDlg); sam
  // promien - jak dotad, z tabeli cMacroParamLabels
  if SameText(Step.Code, 'SHARPEN') and (Length(P) >= 3) then
  begin
    Result := [T('Radius') + LabelColon + P[0],
      T('Strength') + LabelColon + P[1] + '%',
      T('Threshold') + LabelColon + P[2]];
    Exit;
  end;
  P := Step.Params.Split(['|']);
  if MultiParamDetails(Step.Code, P, Lines) then
  begin
    Result := Lines;
    Exit;
  end;
  // Stereogram: tryb|okres|glebokosc|zasiew (frmStereogramDlg.pas:98-100);
  // etykiety z kluczy okna (bez dwukropka, z jednostka), zasiew -1 = losowy
  if SameText(Step.Code, 'STEREOGRAM') then
  begin
    if Length(P) < 4 then SetLength(P, 4);
    if P[0] = '1' then
      Result := [StripColon(T('Output mode:')) + LabelColon + T('Anaglyph (red-cyan glasses)')]
    else
      Result := [StripColon(T('Output mode:')) + LabelColon + T('Autostereogram (SIRDS)')];
    Result := Result + [StripColon(T('Period (px):')) + LabelColon + P[1],
      StripColon(T('Depth (px):')) + LabelColon + P[2]];
    if P[3] = '-1' then
      Result := Result + [T('Random seed') + LabelColon + T('Yes')]
    else
      Result := Result + [T('Random seed') + LabelColon + T('No') + ' (' + P[3] + ')'];
    Exit;
  end;
  // palety i HAM Amigi (fMain.RunAmigaEffect): roztrzasanie|ekran, a efekty
  // bez roztrzasania sam ekran; ekran 0 albo brak (makra sprzed 2.1) = wylaczony
  if SameText(Step.Code, 'OCS32') or SameText(Step.Code, 'EHB64')
    or SameText(Step.Code, 'AGA256') or SameText(Step.Code, 'WB256')
    or SameText(Step.Code, 'MAGICWB') then
  begin
    if P[0] = '1' then
      Result := [T('Dithering') + LabelColon + T('Yes')]
    else
      Result := [T('Dithering') + LabelColon + T('No')];
    if Length(P) > 1 then
      Result := Result + AmigaScreenDetails(P[1]);
    Exit;
  end;
  if SameText(Step.Code, 'WB1') or SameText(Step.Code, 'WB2')
    or SameText(Step.Code, 'HAM6') or SameText(Step.Code, 'HAM8') then
    Exit(AmigaScreenDetails(P[0]));
  if Length(P) = 1 then
    for i := 0 to High(cMacroParamLabels) do
      if SameText(cMacroParamLabels[i].Code, Step.Code) then
      begin
        Result := [MacroParamLabel(cMacroParamLabels[i].LabelEN) + LabelColon + P[0]];
        Exit;
      end;
  for i := 0 to High(P) do
    Result := Result + [IntToStr(i + 1) + '. ' + P[i]];
end;

function MacroCodeForOpName(const OpName: string): string;
const
  cOpMap: array[0..15] of TLabelRec = (
    (Code: 'CYANOTYPE';   LabelEN: 'Cyanotype'),
    (Code: 'SALTPRINT';   LabelEN: 'Salt print'),
    (Code: 'XRAY';        LabelEN: 'X-Ray'),
    (Code: 'FALSEIR';     LabelEN: 'False-colour infrared'),   // = nazwa z FinishEffect (fMain)
    (Code: 'NIGHTVISION'; LabelEN: 'Night vision'),
    (Code: 'THERMAL';     LabelEN: 'Thermal'),
    (Code: 'ORTON';       LabelEN: 'Orton'),
    (Code: 'WB1';         LabelEN: 'Workbench 1.x palette (OCS)'),
    (Code: 'WB2';         LabelEN: 'Workbench 2.x/3.x palette'),
    (Code: 'HAM6';        LabelEN: 'HAM6 - 16 colours + Hold-Modify'),
    (Code: 'HAM8';        LabelEN: 'HAM8 - 64 colours + Hold-Modify'),
    (Code: 'FLIPH';       LabelEN: 'Mirror horizontally'),
    (Code: 'FLIPV';       LabelEN: 'Mirror vertically'),
    (Code: 'ROTL';        LabelEN: 'Rotate left'),
    (Code: 'ROTR';        LabelEN: 'Rotate right'),
    (Code: 'ROT180';      LabelEN: 'Rotate 180')
  );
var
  i: Integer;
begin
  for i := 0 to High(cOpMap) do
    if SameText(T(cOpMap[i].LabelEN), OpName) then
      Exit(cOpMap[i].Code);
  Result := '';
end;

function MacroFilePath: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA'))
    + 'Fotografista\macros.json';
end;

function MacroCodeKnown(const Code: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(cMacroLabels) do
    if SameText(cMacroLabels[i].Code, Code) then
      Exit(True);
  Result := False;
end;

type
  TMinParams = record
    Code: string;
    Count: Integer;
  end;

const
  cMinParams: array[0..36] of TMinParams = (
    (Code: 'AUTOCHROME'; Count: 4),
    (Code: 'AGONY'; Count: 3),
    (Code: 'AMIGABG'; Count: 3),
    (Code: 'AMIGABGS'; Count: 2),
    (Code: 'BOKEH'; Count: 5),
    (Code: 'BW'; Count: 3),
    (Code: 'C64'; Count: 2),
    (Code: 'CMYKMISREG'; Count: 3),
    (Code: 'COLORIZE'; Count: 2),
    (Code: 'CONTRAST'; Count: 2),
    (Code: 'CROSSHATCH'; Count: 2),
    (Code: 'DUOTONE'; Count: 2),
    (Code: 'ENGRAVING'; Count: 3),
    (Code: 'ENHANCE'; Count: 2),
    (Code: 'GAMEBOY'; Count: 2),
    (Code: 'GLITCH'; Count: 6),
    (Code: 'HSB'; Count: 3),
    (Code: 'LEVELS'; Count: 3),
    (Code: 'MACINTOSH'; Count: 2),
    (Code: 'MAKIETA'; Count: 4),
    (Code: 'MIMEOGRAPH'; Count: 5),
    (Code: 'POISSON2'; Count: 2),
    (Code: 'RISO1'; Count: 2),
    (Code: 'RISO2'; Count: 2),
    (Code: 'RISO4'; Count: 2),
    (Code: 'QUADTONE'; Count: 4),
    (Code: 'QUANTIZE'; Count: 2),
    (Code: 'RASTERKRZ2'; Count: 4),
    (Code: 'RASTERPUNKT2'; Count: 5),
    (Code: 'RASTRCMYK'; Count: 2),
    (Code: 'RELIEF'; Count: 2),
    (Code: 'SCREENPRINT'; Count: 3),
    (Code: 'STEREOGRAM'; Count: 4),
    (Code: 'SWIRL2'; Count: 2),
    (Code: 'TRITONE'; Count: 3),
    (Code: 'TSHIRT2'; Count: 7),
    (Code: 'VIVID'; Count: 4)
  );

function MacroMinParams(const Code: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(cMinParams) do
    if SameText(cMinParams[i].Code, Code) then
      Exit(cMinParams[i].Count);
  Result := 1;
end;

function MacroToJson(const M: TMacro): TJSONObject;
var
  Arr: TJSONArray;
  Obj: TJSONObject;
  k: Integer;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', M.Name);
  if M.Author <> '' then
    Result.AddPair('author', M.Author);
  if M.Description <> '' then
    Result.AddPair('description', M.Description);
  if (M.SourceWidth > 0) and (M.SourceHeight > 0) then
  begin
    Result.AddPair('sourceWidth', TJSONNumber.Create(M.SourceWidth));
    Result.AddPair('sourceHeight', TJSONNumber.Create(M.SourceHeight));
  end;
  Arr := TJSONArray.Create;
  for k := 0 to High(M.Steps) do
  begin
    Obj := TJSONObject.Create;
    Obj.AddPair('code', M.Steps[k].Code);
    Obj.AddPair('params', M.Steps[k].Params);
    Arr.Add(Obj);
  end;
  Result.AddPair('steps', Arr);
end;

function JsonStr(Obj: TJSONObject; const AName: string): string;
var
  V: TJSONValue;
begin
  V := Obj.GetValue(AName);
  if V is TJSONString then
    Result := V.Value
  else
    Result := '';
end;

function MacroFromJson(V: TJSONValue; out M: TMacro): Boolean;
var
  Obj: TJSONObject;
  Arr: TJSONArray;
  k: Integer;
begin
  Result := False;
  M := Default(TMacro);
  if not (V is TJSONObject) then Exit;
  Obj := TJSONObject(V);
  M.Name := JsonStr(Obj, 'name');
  M.Author := JsonStr(Obj, 'author');
  M.Description := JsonStr(Obj, 'description');
  M.SourceWidth := StrToIntDef(JsonStr(Obj, 'sourceWidth'), 0);
  M.SourceHeight := StrToIntDef(JsonStr(Obj, 'sourceHeight'), 0);
  if (M.Name = '') or not (Obj.GetValue('steps') is TJSONArray) then Exit;
  Arr := TJSONArray(Obj.GetValue('steps'));
  SetLength(M.Steps, Arr.Count);
  for k := 0 to Arr.Count - 1 do
  begin
    if not (Arr.Items[k] is TJSONObject) then Exit;
    M.Steps[k].Code := JsonStr(TJSONObject(Arr.Items[k]), 'code');
    M.Steps[k].Params := JsonStr(TJSONObject(Arr.Items[k]), 'params');
    if M.Steps[k].Code = '' then Exit;
  end;
  Result := True;
end;

type
  TMacroRead = (mrdOK, mrdBusy, mrdDamaged);

function MacroJsonText(const M: TMacro): string;
var
  Obj: TJSONObject;
begin
  Obj := MacroToJson(M);
  try
    Result := Obj.ToJSON;
  finally
    Obj.Free;
  end;
end;

function MacroJsonList(const L: array of TMacro): TArray<string>;
var
  i: Integer;
begin
  SetLength(Result, Length(L));
  for i := 0 to High(L) do
    Result[i] := MacroJsonText(L[i]);
end;

// Makra z pliku. mrdBusy = plik zajety albo niedostepny, mimo ponowien przez
// ok. sekunde. mrdDamaged = zle kodowanie, JSON albo wpis; w L makra, ktore
// dalo sie odczytac.
function ReadMacroList(const APath: string; out AText: string;
  out L: TArray<TMacro>): TMacroRead;
var
  S: TStringList;
  V: TJSONValue;
  M: TMacro;
  Attempt, i: Integer;
  Loaded: Boolean;
begin
  AText := '';
  L := nil;
  Result := mrdDamaged;
  S := TStringList.Create;
  try
    try
      Loaded := False;
      for Attempt := 1 to 10 do
      begin
        try
          S.LoadFromFile(APath, TEncoding.UTF8);
          Loaded := True;
          Break;
        except
          on EStreamError do
            Sleep(100);
        end;
      end;
      if not Loaded then Exit(mrdBusy);
      AText := S.Text;
      V := TJSONObject.ParseJSONValue(AText);
      try
        if not (V is TJSONArray) then Exit;
        Result := mrdOK;
        for i := 0 to TJSONArray(V).Count - 1 do
          if MacroFromJson(TJSONArray(V).Items[i], M) then
            L := L + [M]
          else
            Result := mrdDamaged;
      finally
        V.Free;
      end;
    except
      Result := mrdDamaged;
    end;
  finally
    S.Free;
  end;
end;

procedure KeepDamagedFile;
begin
  gMacrosDamaged := True;
  try
    TFile.Copy(MacroFilePath, MacroFilePath + '.bad', True);
  except
  end;
end;

{ Wolane z initialization: wyjatek z uszkodzonego macros.json blokowalby start
  programu. Uszkodzony wpis jest pomijany, reszta makr sie wczytuje; caly plik
  idzie do macros.json.bad, a brakujace makra sa brane z kopii .bak. }
procedure MacrosLoadFromFile;
var
  L, Bak: TArray<TMacro>;
  Txt: string;
  Res: TMacroRead;
  i, k: Integer;
  Known: Boolean;
begin
  SetLength(gMacros, 0);
  gMacrosUnread := False;
  gDiskText := '';
  gDisk := nil;
  if not FileExists(MacroFilePath) then Exit;
  Res := ReadMacroList(MacroFilePath, Txt, L);
  if Res = mrdBusy then
  begin
    gMacrosUnread := True;
    Exit;
  end;
  gDiskText := Txt;
  gDisk := MacroJsonList(L);
  for i := 0 to High(L) do
    MacrosAdd(L[i]);
  if Res = mrdOK then Exit;

  KeepDamagedFile;
  gMacrosNotice := True;
  gMacrosRestored := False;
  if not FileExists(MacroFilePath + '.bak') then Exit;
  ReadMacroList(MacroFilePath + '.bak', Txt, Bak);
  for i := 0 to High(Bak) do
  begin
    Known := False;
    for k := 0 to High(L) do
      if AnsiSameText(L[k].Name, Bak[i].Name) then
        Known := True;
    if Known then Continue;
    MacrosAdd(Bak[i]);
    gMacrosRestored := True;
  end;
end;

function MacrosTakeNotice: string;
begin
  Result := '';
  if not gMacrosNotice then Exit;
  gMacrosNotice := False;
  if gMacrosRestored then
    Result := T('The macro file was damaged. The macros were restored from a backup copy; the most recent changes may be missing.')
  else
    Result := T('The macro file was damaged and some macros could not be read.');
  if FileExists(MacroFilePath + '.bad') then
    Result := Result + sLineBreak + MacroFilePath + '.bad';
end;

function MacrosUnreadMessage: string;
begin
  Result := T('The saved macros could not be read. The file has not been changed. Please try again in a moment.') +
    sLineBreak + MacroFilePath;
end;

// Wyjmuje S z listy. False = nie ma.
function TakeText(var A: TArray<string>; const S: string): Boolean;
var
  i: Integer;
begin
  for i := 0 to High(A) do
    if A[i] = S then
    begin
      Delete(A, i, 1);
      Exit(True);
    end;
  Result := False;
end;

// Zmiany zapisane w pliku przez drugi uruchomiony program (gDisk = plik, jaki
// znal ten program): makra tam usuniete znikaja, o ile tutaj ich nie zmieniono,
// makra tam dodane albo zmienione dochodza na koncu. To samo makro zmienione
// w obu programach zostaje w obu wersjach.
procedure MergeFromDisk(const L: TArray<TMacro>);
var
  Theirs, New, Gone, Mine: TArray<string>;
  i, N: Integer;
begin
  Theirs := MacroJsonList(L);
  New := Copy(Theirs);
  Gone := nil;
  for i := 0 to High(gDisk) do
    if not TakeText(New, gDisk[i]) then
      Gone := Gone + [gDisk[i]];
  Mine := MacroJsonList(gMacros);
  N := 0;
  for i := 0 to High(gMacros) do
    if not TakeText(Gone, Mine[i]) then
    begin
      gMacros[N] := gMacros[i];
      Inc(N);
    end;
  SetLength(gMacros, N);
  for i := 0 to High(L) do
    if TakeText(New, Theirs[i]) and not TakeText(Mine, Theirs[i]) then
      MacrosAdd(L[i]);
  gDisk := Theirs;
end;

// Lista w pamieci zgodna z plikiem. False = plik zajety. AAdded = sa makra
// dodane, gdy pliku nie dalo sie odczytac; ida za makra z pliku.
function SyncMacros(out AAdded: Boolean): Boolean;
var
  Added, L: TArray<TMacro>;
  Txt: string;
  i: Integer;
begin
  AAdded := False;
  if gMacrosUnread then
  begin
    SetLength(Added, Length(gMacros));
    for i := 0 to High(gMacros) do
      Added[i] := gMacros[i];
    MacrosLoadFromFile;
    for i := 0 to High(Added) do
      MacrosAdd(Added[i]);
    AAdded := Length(Added) > 0;
    Exit(not gMacrosUnread);
  end;
  // skasowany plik: makra z pamieci zostaja i wroca przy zapisie
  if not FileExists(MacroFilePath) then Exit(True);
  case ReadMacroList(MacroFilePath, Txt, L) of
    mrdBusy: Exit(False);
    mrdDamaged:
      if not gMacrosDamaged then
        KeepDamagedFile;     // makra z pamieci sa pelniejsze
  else
    if Txt <> gDiskText then
      MergeFromDisk(L);
    gMacrosDamaged := False;
  end;
  gDiskText := Txt;
  Result := True;
end;

function MacrosReady: Boolean;
var
  Added, WasUnread: Boolean;
begin
  WasUnread := gMacrosUnread;
  // plik zajety na chwile: wystarcza makra z pamieci, o ile byly odczytane
  Result := SyncMacros(Added) or not WasUnread;
  if Result and Added then
    MacrosSaveToFile;
end;

procedure MacrosSaveToFile;
var
  Root: TJSONArray;
  S: TStringList;
  i: Integer;
  TmpPath: string;
  Lock: TMutex;
  Added: Boolean;
begin
  // drugi uruchomiony program nie moze zapisac miedzy odczytem a zapisem
  try
    Lock := TMutex.Create(nil, False, 'Fotografista_macros_json');
  except
    Lock := nil;
  end;
  if Lock <> nil then
    if not (Lock.WaitFor(5000) in [TWaitResult.wrSignaled,
      TWaitResult.wrAbandoned]) then
      FreeAndNil(Lock);
  Root := TJSONArray.Create;
  S := TStringList.Create;
  try
    if not SyncMacros(Added) then
      raise Exception.Create(MacrosUnreadMessage);
    for i := 0 to High(gMacros) do
      Root.Add(MacroToJson(gMacros[i]));
    ForceDirectories(ExtractFilePath(MacroFilePath));
    S.Text := Root.ToJSON;
    // plik tymczasowy i podmiana - nieudany zapis nie kasuje starych makr
    TmpPath := TempBeside(MacroFilePath, '.tmp');
    try
      S.SaveToFile(TmpPath, TEncoding.UTF8);
      // poprzednia wersja makr; nieudana kopia nie blokuje zapisu, a plik
      // uszkodzony nie zastepuje dobrej kopii
      if FileExists(MacroFilePath) and not gMacrosDamaged then
        try
          TFile.Copy(MacroFilePath, MacroFilePath + '.bak', True);
        except
        end;
      MoveOver(TmpPath, MacroFilePath);
    finally
      if FileExists(TmpPath) then
        System.SysUtils.DeleteFile(TmpPath);
    end;
    gMacrosDamaged := False;
    gDiskText := S.Text;
    gDisk := MacroJsonList(gMacros);
  finally
    S.Free;
    Root.Free;
    if Lock <> nil then
    begin
      Lock.Release;
      Lock.Free;
    end;
  end;
end;

procedure MacrosAdd(const M: TMacro);
begin
  SetLength(gMacros, Length(gMacros) + 1);
  gMacros[High(gMacros)] := M;
end;

procedure MacrosDelete(Index: Integer);
var
  i: Integer;
begin
  if (Index < 0) or (Index > High(gMacros)) then Exit;
  for i := Index to High(gMacros) - 1 do
    gMacros[i] := gMacros[i + 1];
  SetLength(gMacros, Length(gMacros) - 1);
end;

procedure MacroDeleteStep(MacroIndex, StepIndex: Integer);
var
  i: Integer;
begin
  if (MacroIndex < 0) or (MacroIndex > High(gMacros)) then Exit;
  if (StepIndex < 0) or (StepIndex > High(gMacros[MacroIndex].Steps)) then Exit;
  for i := StepIndex to High(gMacros[MacroIndex].Steps) - 1 do
    gMacros[MacroIndex].Steps[i] := gMacros[MacroIndex].Steps[i + 1];
  SetLength(gMacros[MacroIndex].Steps, Length(gMacros[MacroIndex].Steps) - 1);
end;

procedure MacrosRename(Index: Integer; const NewName: string);
begin
  if (Index < 0) or (Index > High(gMacros)) then Exit;
  gMacros[Index].Name := NewName;
end;

procedure MacrosSetInfo(Index: Integer; const AAuthor, ADescription: string);
begin
  if (Index < 0) or (Index > High(gMacros)) then Exit;
  gMacros[Index].Author := AAuthor;
  gMacros[Index].Description := ADescription;
end;

procedure MacrosReplace(Index: Integer; const M: TMacro);
begin
  if (Index < 0) or (Index > High(gMacros)) then Exit;
  gMacros[Index] := M;
end;

function MacrosIndexOf(const AName: string): Integer;
var
  i: Integer;
begin
  for i := 0 to High(gMacros) do
    if AnsiSameText(gMacros[i].Name, AName) then
      Exit(i);
  Result := -1;
end;

function MacrosCount: Integer;
begin
  Result := Length(gMacros);
end;

type
  TBuiltinMacro = record
    NameEN: string;    // klucz T()
    DescEN: string;    // klucz T()
    Steps: string;     // KOD=parametry;KOD=parametry
  end;

const
  // Przykladowe makra (2026-12-23). Pierwsze dwa ustawil autor programu.
  // Tylko kroki, ktore dzialaja podobnie na malym i duzym zdjeciu.
  cBuiltinMacros: array[0..7] of TBuiltinMacro = (
    (NameEN: 'Boost for old smartphone photos';
     DescEN: 'Brings out detail in the shadows and removes the milky veil from photos taken with an older phone.';
     Steps: 'EMERGO=20|80;DEHAZE=80'),
    (NameEN: 'T-shirt print';
     DescEN: 'Six ink colours and a fine raster, as in screen printing on fabric.';
     Steps: 'TSHIRT=6|1|4|0'),
    (NameEN: 'Refresh an old print';
     DescEN: 'Restores the colours and contrast of a faded scan, then gently brings out detail.';
     Steps: 'OLDPRINT=100|0|100;CLARITY=15|30'),
    (NameEN: 'Black and white print';
     DescEN: 'Black and white through a yellow filter, with a darker sky and delicate grain.';
     Steps: 'GRAYMIX=15|25|35|0|-20|-35|-25|0;CLARITY=15|40;FILMGRAIN=12|100'),
    (NameEN: 'Photo from an old album';
     DescEN: 'Warm sepia, grain and darkened corners.';
     Steps: 'SEPIA=45;FILMGRAIN=15|120;VIGNETTE=35'),
    (NameEN: 'Landscape without haze';
     DescEN: 'Removes haze in the distance and slightly strengthens the colours.';
     Steps: 'DEHAZE=60;CLARITY=20|40;HSB=100|112|100'),
    (NameEN: 'Holiday slide';
     DescEN: 'The rich colours of a slide with fine grain.';
     Steps: 'LUT3D=builtin:SLIDE|80;FILMGRAIN=8|80'),
    (NameEN: 'Photo for the wall';
     DescEN: 'A white margin like a passe-partout, wider at the bottom.';
     Steps: 'CANVAS=8|4|FFFFFF')
  );

function MacroBuiltinCount: Integer;
begin
  Result := Length(cBuiltinMacros);
end;

function MacrosTotal: Integer;
begin
  Result := MacrosCount;
  if Prefs.MacroBuiltins then
    Inc(Result, MacroBuiltinCount);
end;

function MacrosGet(Index: Integer): TMacro;
var
  S: TArray<string>;
  k, N: Integer;
begin
  if Index < Length(gMacros) then
    Exit(gMacros[Index]);
  Dec(Index, Length(gMacros));
  Result := Default(TMacro);
  Result.Name := T(cBuiltinMacros[Index].NameEN);
  Result.Description := T(cBuiltinMacros[Index].DescEN);
  S := cBuiltinMacros[Index].Steps.Split([';']);
  SetLength(Result.Steps, Length(S));
  for k := 0 to High(S) do
  begin
    N := Pos('=', S[k]);
    Result.Steps[k].Code := Copy(S[k], 1, N - 1);
    Result.Steps[k].Params := Copy(S[k], N + 1, MaxInt);
  end;
end;

{ TMacroRecorder }

procedure TMacroRecorder.ClearSteps;
begin
  SetLength(FSteps, 0);
  FPos := nil;
  FUndone := nil;
  FUndonePos := nil;
end;

procedure TMacroRecorder.Start(AW, AH: Integer);
begin
  FActive := True;
  FSrcW := AW;
  FSrcH := AH;
  ClearSteps;
end;

procedure TMacroRecorder.Stop(out M: TMacro);
var
  i: Integer;
begin
  FActive := False;
  M := Default(TMacro);
  M.SourceWidth := FSrcW;
  M.SourceHeight := FSrcH;
  SetLength(M.Steps, Length(FSteps));
  for i := 0 to High(FSteps) do
  begin
    M.Steps[i].Code := FSteps[i].Code;
    M.Steps[i].Params := FSteps[i].Params;
  end;
  ClearSteps;
end;

procedure TMacroRecorder.Cancel;
begin
  FActive := False;
  ClearSteps;
end;

procedure TMacroRecorder.Capture(const Code, Params: string; APos: Integer);
begin
  if not FActive then Exit;
  if Code = '' then Exit;
  SetLength(FSteps, Length(FSteps) + 1);
  FSteps[High(FSteps)].Code := Code;
  FSteps[High(FSteps)].Params := Params;
  FPos := FPos + [APos];
end;

function TMacroRecorder.StepCodeAt(APos: Integer): string;
begin
  Result := '';
  if FActive and (Length(FSteps) > 0) and (FPos[High(FPos)] = APos) then
    Result := FSteps[High(FSteps)].Code;
end;

function TMacroRecorder.CountStepsAfter(APos: Integer): Integer;
var
  i: Integer;
begin
  Result := 0;
  if not FActive then Exit;
  for i := 0 to High(FPos) do
    if FPos[i] > APos then
      Inc(Result);
end;

procedure TMacroRecorder.UndoStep(APos: Integer);
var
  i, N: Integer;
begin
  if not FActive then Exit;
  // Cofniecie z APos: wyjete wczesniej kroki o tym samym lub nizszym numerze
  // naleza do porzuconej galezi (po Cofnij byla nowa zmiana) - Ponow ich nie wroci
  N := 0;
  for i := 0 to High(FUndone) do
    if FUndonePos[i] > APos then
    begin
      FUndone[N] := FUndone[i];
      FUndonePos[N] := FUndonePos[i];
      Inc(N);
    end;
  SetLength(FUndone, N);
  SetLength(FUndonePos, N);
  if StepCodeAt(APos) = '' then Exit;
  FUndone := FUndone + [FSteps[High(FSteps)]];
  FUndonePos := FUndonePos + [APos];
  SetLength(FSteps, Length(FSteps) - 1);
  SetLength(FPos, Length(FPos) - 1);
end;

procedure TMacroRecorder.RedoStep(APos: Integer);
begin
  if not FActive then Exit;
  if (Length(FUndone) = 0) or (FUndonePos[High(FUndonePos)] <> APos) then Exit;
  Capture(FUndone[High(FUndone)].Code, FUndone[High(FUndone)].Params, APos);
  SetLength(FUndone, Length(FUndone) - 1);
  SetLength(FUndonePos, Length(FUndonePos) - 1);
end;

function TMacroRecorder.IsActive: Boolean;
begin
  Result := FActive;
end;

function TMacroRecorder.StepCount: Integer;
begin
  Result := Length(FSteps);
end;

initialization
  MacrosLoadFromFile;

finalization
  gRecorder.Free;

end.
