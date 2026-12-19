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
    Steps: array of TMacroStep;
  end;

  TMacroRecorder = class
  private
    FActive: Boolean;
    FSteps: array of TMacroStep;
  public
    procedure Start;
    procedure Stop(out M: TMacro);
    procedure Cancel;
    procedure Capture(const Code, Params: string);
    function IsActive: Boolean;
    function StepCount: Integer;
  end;

var
  // Dialog efektu ustawia ten rekord w bloku mrOk; FinishEffect (fMain) go
  // konsumuje i rejestruje krok w aktywnym rejestratorze.
  gMacroPending: TMacroStep;

function MacroRecorder: TMacroRecorder;
function MacroStepLabel(const Code: string): string;
function MacroStepDescription(const Step: TMacroStep): string;
function MacroStepDetails(const Step: TMacroStep): TArray<string>;
function MacroCodeForOpName(const OpName: string): string;
function MacroFilePath: string;
procedure MacrosLoadFromFile;
procedure MacrosSaveToFile;
procedure MacrosAdd(const M: TMacro);
procedure MacrosDelete(Index: Integer);
procedure MacroDeleteStep(MacroIndex, StepIndex: Integer);
procedure MacrosRename(Index: Integer; const NewName: string);
function MacrosCount: Integer;
function MacrosGet(Index: Integer): TMacro;

implementation

uses
  System.IOUtils, frmComicDlg, frmReliefDlg, uRiso, uWatermark,
  frmSelectiveColourDlg, frmCurvesDlg, frmShadowHighDlg, frmChromaAberDlg, frmGrayMixDlg, frmCanvasSizeDlg, frmColorBalanceDlg, uImageIO;

type
  TLabelRec = record
    Code: string;
    LabelEN: string;
  end;

const
  cMacroLabels: array[0..111] of TLabelRec = (
    (Code: 'BLUR';          LabelEN: 'Blur'),
    (Code: 'BRIGHTNESS';    LabelEN: 'Brightness'),
    (Code: 'GAMMA';         LabelEN: 'Gamma correction'),
    (Code: 'LEVELS';        LabelEN: 'Levels'),
    (Code: 'SEPIA';         LabelEN: 'Sepia'),
    (Code: 'SOLARIZE';      LabelEN: 'Solarize'),
    (Code: 'CONTRAST';      LabelEN: 'Contrast'),
    (Code: 'SHARPEN';       LabelEN: 'Sharpen'),
    (Code: 'EMBOSS';        LabelEN: 'Emboss'),
    (Code: 'PIXELATE';      LabelEN: 'Pixelate'),
    (Code: 'VIGNETTE';      LabelEN: 'Vignette'),
    (Code: 'EDGE';          LabelEN: 'Edge detection'),
    (Code: 'FILMGRAIN';     LabelEN: 'Film grain'),
    (Code: 'RELIEF';        LabelEN: 'Relief'),
    (Code: 'GLOW';          LabelEN: 'Glow'),
    (Code: 'OILPAINT';      LabelEN: 'Oil paint'),
    (Code: 'CROSSPROCESS';  LabelEN: 'Incorrect development'),
    (Code: 'BW';            LabelEN: 'Black & white'),
    (Code: 'GRAY';          LabelEN: 'Grayscale'),
    (Code: 'INVERT';        LabelEN: 'Negative'),
    (Code: 'FALSEIR';       LabelEN: 'False-color infrared'),
    (Code: 'NIGHTVISION';   LabelEN: 'Night vision'),
    (Code: 'THERMAL';       LabelEN: 'Thermal'),
    (Code: 'ORTON';         LabelEN: 'Orton'),
    (Code: 'XRAY';          LabelEN: 'X-Ray'),
    (Code: 'CYANOTYPE';     LabelEN: 'Cyanotype'),
    (Code: 'SALTPRINT';     LabelEN: 'Salt print'),
    (Code: 'EQUALIZE';      LabelEN: 'Histogram equalization'),
    (Code: 'WB1';           LabelEN: 'Workbench 1.x palette (OCS)'),
    (Code: 'WB2';           LabelEN: 'Workbench 2.x/3.x palette'),
    (Code: 'OCS32';         LabelEN: 'OCS 32-color palette'),
    (Code: 'EHB64';         LabelEN: 'EHB 64-color palette'),
    (Code: 'AGA256';        LabelEN: 'AGA 256-color palette'),
    (Code: 'WB256';         LabelEN: 'Workbench 256-color palette'),
    (Code: 'MAGICWB';       LabelEN: 'MagicWB palette (8 colors)'),
    (Code: 'HAM6';          LabelEN: 'HAM6 - 16 colors + Hold-Modify'),
    (Code: 'HAM8';          LabelEN: 'HAM8 - 64 colors + Hold-Modify'),
    (Code: 'FLIPH';         LabelEN: 'Mirror horizontally'),
    (Code: 'FLIPV';         LabelEN: 'Mirror vertically'),
    (Code: 'ROTL';          LabelEN: 'Rotate left'),
    (Code: 'ROTR';          LabelEN: 'Rotate right'),
    (Code: 'ROT180';        LabelEN: 'Rotate 180'),
    (Code: 'STRAIGHTEN';    LabelEN: 'Straighten scan'),
    (Code: 'STEREOGRAM';    LabelEN: 'Stereogram'),
    (Code: 'CHARCOAL';      LabelEN: 'Charcoal'),
    (Code: 'QUANTIZE';      LabelEN: 'Posterize'),
    (Code: 'BOKEH';         LabelEN: 'Fake bokeh'),
    (Code: 'ENGRAVING';     LabelEN: 'Engraving'),
    (Code: 'LINERASTER';    LabelEN: 'Line raster'),
    (Code: 'CROSSHATCH';    LabelEN: 'Crosshatch'),
    (Code: 'RASTERKRZ';     LabelEN: 'Cross raster'),
    (Code: 'RASTERPUNKT';   LabelEN: 'Dot raster'),
    (Code: 'POISSON';       LabelEN: 'Dotted raster'),
    (Code: 'TSHIRT';        LabelEN: 'T-Shirt Design'),
    (Code: 'HALFTONE';      LabelEN: 'Halftone'),
    (Code: 'STIPPLE';       LabelEN: 'Stipple'),
    (Code: 'DICE';          LabelEN: 'Dice'),
    (Code: 'DICEIMG';       LabelEN: 'Image from dice'),
    (Code: 'RASTRCMYK';     LabelEN: 'Raster CMYK'),
    (Code: 'COLORIZE';      LabelEN: 'Colorize'),
    (Code: 'EMERGO';        LabelEN: 'Emergo'),
    (Code: 'DEHAZE';        LabelEN: 'Remove haze'),
    (Code: 'DENOISE';       LabelEN: 'Noise reduction'),
    (Code: 'WHITEBAL';      LabelEN: 'White balance'),
    (Code: 'GRADFILTER';    LabelEN: 'Graduated filter'),
    (Code: 'HSB';           LabelEN: 'HSB balance'),
    (Code: 'SELCOLOUR';     LabelEN: 'Selective colour'),
    (Code: 'CURVES';        LabelEN: 'Curves'),
    (Code: 'SHADHIGH';      LabelEN: 'Shadows and highlights'),
    (Code: 'GRAYMIX';       LabelEN: 'Grayscale with filters'),
    (Code: 'AUTOTONE';      LabelEN: 'Auto tone'),
    (Code: 'AUTOCONTRAST';  LabelEN: 'Auto contrast'),
    (Code: 'AUTOCOLOR';     LabelEN: 'Auto colour'),
    (Code: 'CANVAS';        LabelEN: 'Canvas size'),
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
    (Code: 'GAMEBOY';       LabelEN: 'Game Boy — DMG / Pocket'),
    (Code: 'NES';           LabelEN: 'NES (Nestopia)'),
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
    (Code: 'HALFTONE';      LabelEN: 'Cell size (4-16 px):'),
    (Code: 'LINOCUT';       LabelEN: 'Threshold (1-100):'),
    (Code: 'OILPAINT';      LabelEN: 'Brush radius (1-10):'),
    (Code: 'OUTLINE';       LabelEN: 'Intensity (1-100):'),
    (Code: 'PIXELATE';      LabelEN: 'Cell size (1-100):'),
    (Code: 'SEPIA';         LabelEN: 'Intensity (0-100):'),
    (Code: 'SHARPEN';       LabelEN: 'Intensity (1-100):'),
    (Code: 'SOLARIZE';      LabelEN: 'Intensity (0-100):'),
    (Code: 'STIPPLE';       LabelEN: 'Dot sub-cell size (3-8 px):'),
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

  // kolejne parametry od Start z etykietami suwakow
  procedure Nums(const Keys: array of string; Start: Integer = 0);
  var
    k: Integer;
  begin
    for k := 0 to High(Keys) do
      Add(MacroParamLabel(Keys[k]) + LabelColon + P[Start + k]);
  end;

  function YesNo(const S: string): string;
  begin
    if S = '1' then Result := T('Yes') else Result := T('No');
  end;

const
  cCrossPresets: array[0..4] of string = ('E-6 in C-41', 'C-41 in E-6',
    'Kodak in Fuji developer', 'Fuji in Kodak developer', 'ECN-2 in C-41');
  cRippleSources: array[0..4] of string = ('Center', 'Top-left', 'Bottom-left',
    'Top-right', 'Bottom-right');
  // Pozycje list wyboru okien C64 / Game Boy (frmC64Dlg.dfm, frmGameBoyDlg.dfm)
  cC64Palettes: array[0..1] of string = ('Pepto', 'Colodore');
  cC64Dither: array[0..2] of string = ('Floyd–Steinberg (smooth)',
    'Without dither', 'Pattern (retro)');
  cGameBoyPalettes: array[0..1] of string = ('DMG (green)', 'Pocket (gray)');
  // Naroznik Dopasuj z przycieciem - numeracja ImageResizeCrop (uTransform),
  // nie kolejnosc pozycji w oknie (frmResizeCropDlg.VisualToCorner)
  cCropCorners: array[0..3] of string = ('Top-left', 'Top-right',
    'Bottom-left', 'Bottom-right');
  // Przyciski warstw okna Risografii v3 (frmRisoV3Dlg.dfm)
  cRisoLayers: array[0..4] of string = ('Layer 1...', 'Layer 2...',
    'Layer 3...', 'Layer 4...', 'Layer 5...');
var
  N, L, Cnt, Ri, Ik: Integer;

  // pozycja listy z parametru Idx: „Etykieta: nazwa”; poza zakresem - liczba
  procedure Pick(const LabelEN: string; const List: array of string; Idx: Integer);
  begin
    N := StrToIntDef(P[Idx], -1);
    if (N >= Low(List)) and (N <= High(List)) then
      Add(StripColon(T(LabelEN)) + LabelColon + T(List[N]))
    else
      Add(StripColon(T(LabelEN)) + LabelColon + P[Idx]);
  end;

  // roztrzasanie zapisane jako 1/0 (ZX Spectrum, Game Boy, NES)
  procedure DitherOnOff(Idx: Integer);
  begin
    if P[Idx] = '0' then
      Add(T('Dithering') + LabelColon + T('Disabled'))
    else
      Add(T('Dithering') + LabelColon + T('Enabled'));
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
    Add(MacroParamLabel('Background color (MagicWB palette):') + LabelColon + MacroColorStr(P[2]));
  end
  else if SameText(Code, 'AMIGABGS') then
    Add(StripColon(T('Target resolution:')) + LabelColon + P[0] + ' × ' + P[1])
  else if SameText(Code, 'BW') then
  begin
    Nums(['Brightness before conversion (0-200):', 'Contrast before conversion (0-10):']);
    Add(T('Dithering') + LabelColon + YesNo(P[2]));
  end
  else if SameText(Code, 'BOKEH') then
    Nums(['Strength (1-100):', 'Center X (0-100):', 'Center Y (0-100):',
      'Radius (1-100):', 'Fade (0-100):'])
  else if SameText(Code, 'WHITEBAL') then
    Nums(['Red (100 = no change):', 'Green (100 = no change):', 'Blue (100 = no change):'])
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
      'Center X (0-100):', 'Center Y (0-100):']);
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
    if Length(P) > 2 then
      Add(MacroParamLabel('Min. area (px):') + LabelColon + P[2]);
  end
  else if SameText(Code, 'MIMEOGRAPH') then
  begin
    // zapis: ziarnistosc|krawedzie|toner|farba|zuzycie (frmStencilDlg)
    Nums(['Graininess:', 'Edge sensitivity:', 'Toner:']);
    Add(StripColon(T('Ink color')) + LabelColon + MacroColorStr(P[3]));
    Add(MacroParamLabel('Ink wear:') + LabelColon + P[4]);
  end
  else if SameText(Code, 'C64') then
  begin
    Pick('Palette:', cC64Palettes, 0);
    Pick('Dithering', cC64Dither, 1);
  end
  else if SameText(Code, 'ZXSPECTRUM') or SameText(Code, 'NES') then
    DitherOnOff(0)
  else if SameText(Code, 'GAMEBOY') then
  begin
    Pick('Palette:', cGameBoyPalettes, 0);
    DitherOnOff(1);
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
    Add(T('Radius') + LabelColon + P[1] + '%');
    Add(T('Hole') + LabelColon + P[2] + '%');
    Add(T('Rotation') + LabelColon + P[3] + '°');
    Add(T('Inside out') + LabelColon + YesNo(P[4]));
  end
  else if SameText(Code, 'WATERRIPPLE') then
  begin
    Pick('Anchor:', cRippleSources, 0);
    Nums(['Strength', 'Wave density'], 1);
  end
  else if SameText(Code, 'DUOTONE') then
    Colors(['Color 1 (shadows)', 'Color 2 (highlights)'])
  else if SameText(Code, 'TRITONE') then
    Colors(['Color 1 (shadows)', 'Color 2 (midtones)', 'Color 3 (highlights)'])
  else if SameText(Code, 'QUADTONE') then
    Colors(['Color 1 (shadows)', 'Color 2 (midtones)', 'Color 3 (highlights)',
      'Color 4 (extreme highlights)'])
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
    Nums(['Cell size (4-16 px):', 'Maximum line thickness (1-8):'])
  else if SameText(Code, 'ENGRAVING') then
    Nums(['Line angle (0-179):', 'Cell size (4-16 px):', 'Maximum line thickness (1-8):'])
  else if SameText(Code, 'LINERASTER') then
    Nums(['Line angle (0-179):', 'Cell size (4-16 px):', 'Maximum line thickness (1-8):',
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
    Nums(['Number of colors (2-64):']);
    Add(T('Dithering') + LabelColon + YesNo(P[1]));
  end
  else if SameText(Code, 'RASTERKRZ') then
    Nums(['Cell size (4-64 px):', 'Maximum line thickness (1-64):',
      'Line angle 1 (0-179°):', 'Line angle 2 (0-179°):'])
  else if SameText(Code, 'RASTERPUNKT') then
  begin
    Nums(['Cell size (4-64 px):', 'Dot screen angle (0-45°):',
      'Maximum dot size (10-100%):', 'Tone curve (30-300, 100 = linear):']);
    // zapis w dziesiatych czesciach px, okno pokazuje 0.0-2.0
    Add(MacroParamLabel('Edge smoothing (0.0-2.0 px):') + LabelColon +
      FormatFloat('0.0', StrToIntDef(P[4], 0) / 10.0));
  end
  else if SameText(Code, 'POISSON') then
  begin
    // zapis w dziesiatych czesciach %, okno pokazuje 0.1-10.0%
    Add(MacroParamLabel('Dot size (0.1-10.0% of short side):') + LabelColon +
      FormatFloat('0.0', StrToIntDef(P[0], 0) / 10.0) + '%');
    Nums(['Tone curve (10-500, 100 = linear):'], 1);
  end
  else if SameText(Code, 'EMERGO') and (Length(P) > 1) then
    // zapis: intensywnosc|rozjasnienie
    Nums(['Intensity (0-100):', 'Brightening (0-100):'])
  else if SameText(Code, 'TSHIRT') then
  begin
    // zapis: kolory|raster|mnoznik (pozycja suwaka 1..16, x0,25)|min. obszar
    Nums(['Number of colors:']);
    Add(T('Simulate screenprint raster') + LabelColon + YesNo(P[1]));
    Add(MacroParamLabel('Dot size multiplier:') + LabelColon +
      FormatFloat('0.00×', StrToIntDef(P[2], 4) * 0.25));
    Nums(['Min. area (px):'], 3);
    // od P[4]: farby wybrane recznie w oknie; puste = kolor palety zdjecia
    for Ik := 4 to High(P) do
      if (Ik <= 9) and (P[Ik] <> '') then
        Add(T('Assign ink ' + IntToStr(Ik - 3)) + LabelColon + MacroColorStr(P[Ik]));
  end
  else if SameText(Code, 'RASTRCMYK') then
    Nums(['Cell size (1-32 px):', 'Dot scale [%]:'])
  else if SameText(Code, 'RELIEF') then
  begin
    Nums(['Depth (1-100):']);
    Add(StripColon(T('Material:')) + LabelColon + ReliefMaterialName(StrToIntDef(P[1], -1)));
  end
  else if SameText(Code, 'SCREENPRINT') then
  begin
    Add(T('Ink color') + LabelColon + MacroColorStr(P[0]));
    Add(T('Paper color') + LabelColon + MacroColorStr(P[1]));
    Nums(['Ink amount (lighter = less):'], 2);
  end
  else if SameText(Code, 'RISO1') or SameText(Code, 'RISO2') or
    SameText(Code, 'RISO4') then
  begin
    // zapis: numer palety (frmRisoDlg, lista z uRiso); kod kroku = podzial
    // na farby (RISO1 wg jasnosci, RISO2 wg barwy, RISO4 wg kolorow)
    if SameText(Code, 'RISO1') then
      Add(StripColon(T('Ink separation:')) + LabelColon + T('By brightness'))
    else if SameText(Code, 'RISO2') then
      Add(StripColon(T('Ink separation:')) + LabelColon + T('By hue'))
    else
      Add(StripColon(T('Ink separation:')) + LabelColon + T('Operator''s choice'));
    N := StrToIntDef(P[0], -1);
    if (N >= 0) and (N < GetRisoPaletteCount) then
      Add(StripColon(T('Palette:')) + LabelColon + GetRisoPaletteName(N))
    else
      Add(StripColon(T('Palette:')) + LabelColon + P[0]);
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
  else if SameText(Code, 'EQUALIZE') then
  begin
    if SameText(P[0], 'lum') then
      Add(StripColon(T('Equalization')) + LabelColon + T('Equalize brightness'))
    else if SameText(P[0], 'rgb') then
      Add(StripColon(T('Equalization')) + LabelColon + T('Equalize RGB channels'))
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
  cAnchors: array[0..8] of string = ('Top-left', 'Top center', 'Top-right',
    'Middle-left', 'Center', 'Middle-right',
    'Bottom-left', 'Bottom center', 'Bottom-right');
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
  if SameText(Step.Code, 'WATERMARK') then
    Exit(WatermarkMacroDetails(Step.Params));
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
  if SameText(Step.Code, 'CANVAS') then
    Exit(CanvasMacroDetails(Step.Params));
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
  // palety Amigi (fMain: Params := IntToStr(Ord(UseDither))) - nie maja
  // suwaka, jedyny parametr to pole wyboru Dithering z okna palety
  if (Length(P) = 1) and (SameText(Step.Code, 'OCS32') or SameText(Step.Code, 'EHB64')
    or SameText(Step.Code, 'AGA256') or SameText(Step.Code, 'WB256')
    or SameText(Step.Code, 'MAGICWB')) then
  begin
    if P[0] = '1' then
      Result := [T('Dithering') + LabelColon + T('Yes')]
    else
      Result := [T('Dithering') + LabelColon + T('No')];
    Exit;
  end;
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
    (Code: 'FALSEIR';     LabelEN: 'False-color infrared'),   // = nazwa z FinishEffect (fMain)
    (Code: 'NIGHTVISION'; LabelEN: 'Night vision'),
    (Code: 'THERMAL';     LabelEN: 'Thermal'),
    (Code: 'ORTON';       LabelEN: 'Orton'),
    (Code: 'WB1';         LabelEN: 'Workbench 1.x palette (OCS)'),
    (Code: 'WB2';         LabelEN: 'Workbench 2.x/3.x palette'),
    (Code: 'HAM6';        LabelEN: 'HAM6 - 16 colors + Hold-Modify'),
    (Code: 'HAM8';        LabelEN: 'HAM8 - 64 colors + Hold-Modify'),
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

procedure MacrosLoadFromFile;
var
  S: TStringList;
  V: TJSONValue;
  Root, StepsArr: TJSONArray;
  Obj, StepObj: TJSONObject;
  i, k: Integer;
begin
  SetLength(gMacros, 0);
  if not FileExists(MacroFilePath) then Exit;
  S := TStringList.Create;
  try
    { Wolane z initialization: wyjatek z uszkodzonego macros.json
      (zly JSON, inny typ korzenia, brak pola) blokowalby start programu.
      Przy bledzie lista makr zostaje pusta, a plik idzie do macros.json.bad,
      bo pierwszy MacrosSaveToFile nadpisalby go pusta lista. }
    try
      S.LoadFromFile(MacroFilePath, TEncoding.UTF8);
      V := TJSONObject.ParseJSONValue(S.Text);
      if V = nil then Abort;  // zly JSON: Abort, nie Exit - ma trafic do except
      try
        if not (V is TJSONArray) then Abort;
        Root := TJSONArray(V);
        for i := 0 to Root.Count - 1 do
        begin
          Obj := Root.Items[i] as TJSONObject;
          SetLength(gMacros, Length(gMacros) + 1);
          gMacros[High(gMacros)].Name := Obj.GetValue('name').Value;
          StepsArr := Obj.GetValue('steps') as TJSONArray;
          SetLength(gMacros[High(gMacros)].Steps, StepsArr.Count);
          for k := 0 to StepsArr.Count - 1 do
          begin
            StepObj := StepsArr.Items[k] as TJSONObject;
            gMacros[High(gMacros)].Steps[k].Code := StepObj.GetValue('code').Value;
            gMacros[High(gMacros)].Steps[k].Params := StepObj.GetValue('params').Value;
          end;
        end;
      finally
        V.Free;
      end;
    except
      SetLength(gMacros, 0);
      try
        TFile.Copy(MacroFilePath, MacroFilePath + '.bad', True);
      except
      end;
    end;
  finally
    S.Free;
  end;
end;

procedure MacrosSaveToFile;
var
  Root, StepsArr: TJSONArray;
  Obj, StepObj: TJSONObject;
  S: TStringList;
  i, k: Integer;
  TmpPath: string;
begin
  Root := TJSONArray.Create;
  try
    for i := 0 to High(gMacros) do
    begin
      Obj := TJSONObject.Create;
      Obj.AddPair('name', gMacros[i].Name);
      StepsArr := TJSONArray.Create;
      for k := 0 to High(gMacros[i].Steps) do
      begin
        StepObj := TJSONObject.Create;
        StepObj.AddPair('code', gMacros[i].Steps[k].Code);
        StepObj.AddPair('params', gMacros[i].Steps[k].Params);
        StepsArr.Add(StepObj);
      end;
      Obj.AddPair('steps', StepsArr);
      Root.Add(Obj);
    end;
    ForceDirectories(ExtractFilePath(MacroFilePath));
    S := TStringList.Create;
    try
      S.Text := Root.ToJSON;
      // plik tymczasowy i podmiana - nieudany zapis nie kasuje starych makr
      TmpPath := MacroFilePath + '.tmp';
      try
        S.SaveToFile(TmpPath, TEncoding.UTF8);
        MoveOver(TmpPath, MacroFilePath);
      finally
        if FileExists(TmpPath) then
          System.SysUtils.DeleteFile(TmpPath);
      end;
    finally
      S.Free;
    end;
  finally
    Root.Free;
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

function MacrosCount: Integer;
begin
  Result := Length(gMacros);
end;

function MacrosGet(Index: Integer): TMacro;
begin
  Result := gMacros[Index];
end;

{ TMacroRecorder }

procedure TMacroRecorder.Start;
begin
  FActive := True;
  SetLength(FSteps, 0);
end;

procedure TMacroRecorder.Stop(out M: TMacro);
var
  i: Integer;
begin
  FActive := False;
  SetLength(M.Steps, Length(FSteps));
  M.Name := '';
  for i := 0 to High(FSteps) do
  begin
    M.Steps[i].Code := FSteps[i].Code;
    M.Steps[i].Params := FSteps[i].Params;
  end;
  SetLength(FSteps, 0);
end;

procedure TMacroRecorder.Cancel;
begin
  FActive := False;
  SetLength(FSteps, 0);
end;

procedure TMacroRecorder.Capture(const Code, Params: string);
begin
  if not FActive then Exit;
  if Code = '' then Exit;
  SetLength(FSteps, Length(FSteps) + 1);
  FSteps[High(FSteps)].Code := Code;
  FSteps[High(FSteps)].Params := Params;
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
