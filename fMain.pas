unit fMain;

interface

uses
  Vcl.FileCtrl,   // przed System.SysUtils: ma przestarzale DirectoryExists i ForceDirectories (W1000)
  Winapi.Windows, Winapi.Messages, Winapi.ShellAPI, Winapi.ShLwApi, Winapi.ActiveX,
  Winapi.GDIPAPI, Winapi.GDIPOBJ, Winapi.GDIPUTIL,
  System.SysUtils, System.Classes, System.Math, System.UITypes, System.Diagnostics, System.Types, System.IOUtils,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.ExtCtrls,
  Vcl.Menus, Vcl.ComCtrls, Vcl.Clipbrd, Vcl.AppEvnts,
   Vcl.StdCtrls, Vcl.Imaging.jpeg, Vcl.Themes, fpdf, uImageIO, uPrefs, uTransform, uUndo, frmInterfaceDlg, frmFileInfoDlg, frmKolorowanieDlg, uI18n, frmLanguageDlg,
  frmQualityDlg, frmPerformanceDlg, frmStraightenDlg, frmPerspectiveDlg, frmHistogramDlg, frmContrastDlg,
  frmCmykDlg,
  uColorICM, frmPrintPreviewDlg, uOpenImageDlg, frmPartialLoadDlg,
  frmLinocutDlg,
  frmLinocut2Dlg, uLinocut, frmWatermarkDlg, uWatermark, frmHiddenMessageDlg, frmExifFrameDlg, frmPhotoPrintDlg, uPhotoPrint, uPict, uRetro, uPreviewRecovery, uPreviewFill, frmRecoverDlg, frmClarityDlg,
  uPoissonStipple,
  frmStencilDlg,
  frmEngravingDlg,
  frmLineRasterDlg,
  frmCrosshatchDlg,
  frmRasterKrzyzowyDlg,
  frmRasterPunktowyDlg,
  frmPoissonDlg,
  frmHalftoneDlg,
  frmStippleDlg,
  frmDiceDlg,
  frmDiceImgDlg,
  frmScreenPrintDlg,
  frmRastrCmykDlg,
  frmBatchDlg,
  frmTimelapseDlg,
  frmCompareDlg,
  uQuantize, uRiso, uRastrCMYK, frmRisoDlg, frmRisoV3Dlg, uDuplicator, frmDuplicatorDlg,
  uTshirt, frmTshirtDlg, uPixelEngine, uScreenSetup,
  frmBrightnessDlg, frmGammaDlg, frmLevelsDlg, frmCurvesDlg, frmShadowHighDlg, frmChromaAberDlg, frmGrayMixDlg, frmColorKeyDlg, frmSelectColorRangeDlg, frmStarDlg, frmAsciiArtDlg, frmRadialBlurDlg, frmSpotlightDlg, frmMotionBlurDlg, frmMosaicDlg, frmWBDlg, frmHSBDlg, frmSelectiveColourDlg, uSVG, frmSvgSizeDlg,
   frmSharpenDlg, frmDenoiseDlg, frmHDR1Dlg, frmGradFilterDlg,frmWzmocnienieDlg, frmEmergoDlg, frmUsunMgleDlg,
   uSelection, frmSelSizeDlg, uAutoCorrect, uHealBrush, uObjectRemoval, uShadowRemoval, uShadowPaint, uDateMask, uPrintRestore, frmAutoCorrectDlg, frmOldPrintDlg, frmFingerDlg, frmCanvasSizeDlg, frmDpiDlg, frmHistoryDlg, frmColorBalanceDlg, uLut3D, uMacroExchange, frmLutDlg, uPhotoLook, frmPhotoLookDlg, frmAssignProfileDlg, uAmiga, uRetroScreen, frmResizeDlg, frmResizeCropDlg,
    frmTileDlg, AboutBoxUnit, uDuotone, frmDuotoneDlg, frmSepiaDlg,
    frmSolarizeDlg, frmBWDlg, frmFilmGrainDlg, uAutochrome, frmAutochromeDlg, frmOleoDlg, frmCharcoalDlg, frmObrysDlg, frmBlurDlg,
     frmEmbossDlg, frmPixelateDlg, frmStereogramDlg, uStereogram, frmVignetteDlg, frmBokehDlg, frmMakietaDlg, frmEdgeDlg, frmReliefDlg, frmQuantizeDlg, frmComicDlg, frmGlowDlg, frmCrossProcessDlg, frmGlitchDlg, uConvolution, frmBlendDlg, frmPaletteDlg, GR32, uMipMap, uMacros,
     frmAmigaGradientDlg, frmAgonyDlg, frmAmigaBGDlg, frmAmigaBGSDlg,
      frmC64Dlg, frmZXSpectrumDlg, frmMacintoshDlg, frmGameBoyDlg, frmNESDlg, uDistort, uDistortOld, frmDistortDlg,
      frmWaterRippleDlg, frmLauncherDlg, frmShortcutsDlg, frmBenchmarkDlg, uTitleBar,
      uCanvasTools, frmToolsDlg, frmUsunTloDlg, frmSelDlg, uEffectScale
      {$IFDEF DEBUG}, uLayoutCheck, uParamCheck{$ENDIF};

type
  { Narzędzia kanwy dostępne w panelu Narzędzi. Rozszerzany przy dodawaniu
    nowych narzędzi (wiadro, lasso, pędzle...). }
  TToolKind = (tkSelection, tkEraser, tkBucket, tkBrush, tkProtect,
    tkObjectRemove, tkShadowRemove, tkEffect);

  // Krok historii, za ktorym idzie Pedzel efektu: nie ma go, zrobiony,
  // cofniety (czeka w Ponow)
  TEffectStep = (effNone, effDone, effUndone);

  { Tryb pędzla RGB (narzędzie tkBrush): rodzaj przekształcenia pikseli w
    dysku pędzla. Wybór mieszka w frmMain (FBrushMode), panel ma combo. }
  TBrushMode = (bmPaint, bmClone, bmHeal, bmDodge, bmBurn, bmSharpen, bmBlur,
    bmColorReplace, bmSaturate, bmDesaturate, bmWarm, bmCool);

  // Zrodlo obrazu sprzed Wklej / Porownaj dwa obrazy (TfrmMain.KeepSource)
  TImageSource = record
    Pos: Integer;               // numer kroku historii (UndoPos)
    Undone: Boolean;            // krok cofniety: tu lezy zrodlo nowszego obrazu
    FilePath, FragmentOf: string;
    Original: TBitmap;
    OrigICC: TICCState;
    HasAlpha, HasProt: Boolean;
  end;

  TfrmMain = class(TFotoForm)
    MainMenu: TMainMenu;
    StatusBar: TStatusBar;
    ScrollBox: TScrollBox;
    PaintBox: TPaintBox;

    { Plik }
    mnuFile: TMenuItem;
    mnuFileOpen: TMenuItem;
    mnuFileNextPhoto: TMenuItem;
    mnuFilePrevPhoto: TMenuItem;
    mnuFileSaveAs: TMenuItem;
    N1: TMenuItem;
    mnuFileExportPDF: TMenuItem;
    mnuFileExportCMYK: TMenuItem;
    mnuFileExportComparison: TMenuItem;
    N2: TMenuItem;
    mnuFileWallpaper: TMenuItem;
    mnuFileInfo: TMenuItem;
    mnuFileSepRecent: TMenuItem;
    mnuFileClose: TMenuItem;
    N4: TMenuItem;
    mnuFileExit: TMenuItem;

    { Edycja }
    mnuEdit: TMenuItem;
    mnuEditUndo: TMenuItem;
    mnuEditRedo: TMenuItem;
    mnuEditRepeat: TMenuItem;
    N5: TMenuItem;
    mnuEditCopy: TMenuItem;
    mnuEditPaste: TMenuItem;
    N6: TMenuItem;
    mnuEditRevert: TMenuItem;
    mnuEditHistory: TMenuItem;
    mnuEditClearHistory: TMenuItem;

    { Widok }
    mnuView: TMenuItem;
    mnuViewZoomIn: TMenuItem;
    mnuViewZoomOut: TMenuItem;
    N7: TMenuItem;
    mnuViewFit: TMenuItem;
    mnuViewZoomSub: TMenuItem;
    mnuView5: TMenuItem;
    mnuView10: TMenuItem;
    mnuView25: TMenuItem;
    mnuView50: TMenuItem;
    mnuView100: TMenuItem;
    mnuView200: TMenuItem;
    mnuView400: TMenuItem;
    mnuView800: TMenuItem;
    mnuView1600: TMenuItem;
    mnuViewSepShow: TMenuItem;
    mnuViewFullScreen: TMenuItem;
    mnuViewShowSel: TMenuItem;
    mnuViewProtMask: TMenuItem;
    mnuViewSepSmooth: TMenuItem;
    mnuViewSmooth: TMenuItem;
    mnuViewPixelGrid: TMenuItem;
    mnuViewSepProof: TMenuItem;
    mnuViewPrintPreview: TMenuItem;

    { Korektor }
    mnuCorrector: TMenuItem;
    mnuFlipH: TMenuItem;
    mnuFlipV: TMenuItem;
    N8: TMenuItem;
    mnuRotateLeft: TMenuItem;
    mnuRotateRight: TMenuItem;
    mnuRotate180: TMenuItem;
    mnuStraighten: TMenuItem;
    mnuPerspective: TMenuItem;
    N9: TMenuItem;
    mnuHistogram: TMenuItem;
    mnuAutoSep: TMenuItem;
    mnuCanvasSize: TMenuItem;
    mnuExifFrame: TMenuItem;
    mnuPhotoPrint: TMenuItem;
    mnuChangeDpi: TMenuItem;
    mnuColorBalance: TMenuItem;
    mnuLut: TMenuItem;
    mnuPhotoLook: TMenuItem;
    mnuAssignProfile: TMenuItem;
    mnuChromaAber: TMenuItem;
    mnuRotMirror: TMenuItem;
    mnuAutoCorrect: TMenuItem;
    mnuOldPrint: TMenuItem;
    mnuFinger: TMenuItem;
    N10: TMenuItem;
    mnuContrast: TMenuItem;
    mnuBrightness: TMenuItem;
    mnuGamma: TMenuItem;
    mnuLevels: TMenuItem;
    mnuCurves: TMenuItem;
    mnuShadowHigh: TMenuItem;
    mnuWB: TMenuItem;
    mnuGradFilter: TMenuItem;
    mnuHSB: TMenuItem;
    mnuSelectiveColour: TMenuItem;
    mnuSharpen: TMenuItem;
    mnuClarity: TMenuItem;
    mnuDenoise: TMenuItem;
    N11: TMenuItem;
    mnuHDR1: TMenuItem;
    mnuHDR2: TMenuItem;
    mnuEmergo: TMenuItem;
    mnuRemoveHaze: TMenuItem;
    mnuSelSize: TMenuItem;
    mnuSelColorRange: TMenuItem;
    mnuCropToSel: TMenuItem;
    N13: TMenuItem;
    mnuResize: TMenuItem;
    mnuResizeCrop: TMenuItem;
    mnuTiles: TMenuItem;
    mnuImageFromDice: TMenuItem;

    { Efekty }
    mnuEffects: TMenuItem;
    mnuPhotography: TMenuItem;
    mnuTint: TMenuItem;
    mnuDuotone: TMenuItem;
    mnuTritone: TMenuItem;
    mnuQuadtone: TMenuItem;
    mnuSepia: TMenuItem;
    mnuCyanotype: TMenuItem;
    mnuSaltprint: TMenuItem;
    mnuXray: TMenuItem;
    mnuFalseIR: TMenuItem;
    mnuNightVision: TMenuItem;
    mnuThermal: TMenuItem;
    mnuCrossProcess: TMenuItem;
    mnuOrton: TMenuItem;
    mnuFilmGrain: TMenuItem;
    mnuAutochrome: TMenuItem;
    mnuSolarize: TMenuItem;
    mnuGray: TMenuItem;
    mnuGrayMix: TMenuItem;
    mnuColorKey: TMenuItem;
    mnuStarFilter: TMenuItem;
    mnuRadialBlur: TMenuItem;
    mnuMotionBlur: TMenuItem;
    mnuWind: TMenuItem;
    mnuMosaic: TMenuItem;
    mnuAsciiArt: TMenuItem;
    mnuInvert: TMenuItem;
    N30: TMenuItem;
    N31: TMenuItem;
    N32: TMenuItem;
    N33: TMenuItem;
    N34: TMenuItem;
    N35: TMenuItem;
    N36: TMenuItem;
    N37: TMenuItem;
    N38: TMenuItem;
    N39: TMenuItem;
    N40: TMenuItem;
    mnuBW: TMenuItem;
    mnuOleo: TMenuItem;
    mnuCharcoal: TMenuItem;
    mnuComic: TMenuItem;
    mnuObrys: TMenuItem;
    mnuEdge: TMenuItem;
    mnuBlur: TMenuItem;
    mnuEmboss: TMenuItem;
    mnuRelief: TMenuItem;
    mnuGlow: TMenuItem;
    mnuQuantize: TMenuItem;
    mnuPixelate: TMenuItem;
    mnuVignette: TMenuItem;
    mnuSpotlight: TMenuItem;
    mnuBokeh: TMenuItem;
    mnuMakieta: TMenuItem;
    mnuGlitch: TMenuItem;
    N15: TMenuItem;
    mnuBlend: TMenuItem;

    { Druk }
    mnuPrint: TMenuItem;
    mnuCMYK: TMenuItem;
    N16: TMenuItem;
    mnuLinocut2: TMenuItem;
    N17: TMenuItem;
    mnuLinocut: TMenuItem;
    mnuStencil: TMenuItem;
    N18: TMenuItem;
    mnuEngraving: TMenuItem;
    mnuLineRaster: TMenuItem;
    mnuCrosshatch: TMenuItem;
    mnuRasterKrzyzowy: TMenuItem;
    mnuRasterPunktowy: TMenuItem;
    mnuPoisson: TMenuItem;
    mnuHalftone: TMenuItem;
    mnuStipple: TMenuItem;
    mnuDice: TMenuItem;
    N19: TMenuItem;
    mnuScreenPrint: TMenuItem;
    mnuRiso: TMenuItem;
    mnuRisoV3: TMenuItem;
    mnuDuplicator: TMenuItem;
    mnuTshirt: TMenuItem;
    mnuRastrCMYK: TMenuItem;

    { Makro }
    mnuMacro: TMenuItem;
    mnuMacroStart: TMenuItem;
    mnuMacroStop: TMenuItem;
    mnuMacroCancel: TMenuItem;
    N20: TMenuItem;
    mnuBatch: TMenuItem;
    mnuMacroManage: TMenuItem;

    { Narzędzia }
    mnuTools: TMenuItem;
    mnuTimelapse: TMenuItem;
    mnuStereogram: TMenuItem;
    mnuRemoveBackground: TMenuItem;
    mnuRemoveRedEye: TMenuItem;
    mnuWatermark: TMenuItem;
    mnuHideMessage: TMenuItem;
    mnuRecover: TMenuItem;
    mnuCompareTwoImages: TMenuItem;
    mnuToolsPanel: TMenuItem;
    mnuBlemishRemoval: TMenuItem;
    mnuRetouch: TMenuItem;
    mnuObjectRemoval: TMenuItem;
    mnuShadowRemoval: TMenuItem;
    mnuCloneBrush: TMenuItem;
    N28: TMenuItem;
    N29: TMenuItem;
    mnuPaintBrush: TMenuItem;
    mnuBrightBrush: TMenuItem;
    mnuFocusBrush: TMenuItem;
    mnuSatBrush: TMenuItem;
    mnuTempBrush: TMenuItem;
    mnuReplaceBrush: TMenuItem;
    mnuEffectBrush: TMenuItem;
    mnuEraser: TMenuItem;
    mnuBucket: TMenuItem;
    mnuProtectBrush: TMenuItem;
    mnuHelpSelection: TMenuItem;
    mnuSelPanel: TMenuItem;

    { Zniekształcenia }
    mnuDistort: TMenuItem;
    mnuBarrel: TMenuItem;
    mnuArc: TMenuItem;
    mnuSwirl: TMenuItem;
    mnuWaterRipple: TMenuItem;
    mnuPolar: TMenuItem;
    mnuFisheye: TMenuItem;

    { Amigowe }
    mnuAmiga: TMenuItem;
    mnuWB1: TMenuItem;
    mnuWB2: TMenuItem;
    mnuOCS32: TMenuItem;
    mnuEHB: TMenuItem;
    mnuAGA256: TMenuItem;
    mnuWB256: TMenuItem;
    mnuMagicWB: TMenuItem;
    mnuHAM6: TMenuItem;
    mnuHAM8: TMenuItem;
    mnuAmigaGradient: TMenuItem;
    mnuAmigaGradientAgony: TMenuItem;
    N23: TMenuItem;
    mnuAmigaBG: TMenuItem;
    mnuAmigaBGS: TMenuItem;

    { Inne retrokomputery }
    mnuRetro: TMenuItem;
    mnuC64: TMenuItem;
    mnuZXSpectrum: TMenuItem;
    mnuMacintosh: TMenuItem;
    mnuGameBoy: TMenuItem;
    mnuNES: TMenuItem;

    { Ustawienia }
    mnuSettings: TMenuItem;
    mnuSettingsLang: TMenuItem;
    mnuSettingsQuality: TMenuItem;
    mnuSettingsInterface: TMenuItem;
    mnuSettingsPerformance: TMenuItem;

    { Pomoc }
    mnuHelp: TMenuItem;
    mnuLauncher: TMenuItem;
    N24: TMenuItem;
    mnuHelpAbout: TMenuItem;
    N25: TMenuItem;
    mnuHelpShortcuts: TMenuItem;
    N26: TMenuItem;
    mnuHelpBenchmark: TMenuItem;
    N27: TMenuItem;
    mnuHelpOnlineDocs: TMenuItem;
    mnuHelpGuide: TMenuItem;

    { Form }
    procedure FormCreate(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormMouseWheelDown(Sender: TObject; Shift: TShiftState;
      MousePos: TPoint; var Handled: Boolean);
    procedure FormMouseWheelUp(Sender: TObject; Shift: TShiftState;
      MousePos: TPoint; var Handled: Boolean);
    procedure ScrollBoxMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ScrollBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure ScrollBoxMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ScrollBoxMouseWheelDown(Sender: TObject; Shift: TShiftState;
      MousePos: TPoint; var Handled: Boolean);
    procedure ScrollBoxMouseWheelUp(Sender: TObject; Shift: TShiftState;
      MousePos: TPoint; var Handled: Boolean);
    procedure PaintBoxPaint(Sender: TObject);
    procedure PaintBoxMouseLeave(Sender: TObject);
    procedure PaintBoxMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PaintBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure PaintBoxMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);

    { Plik }
    procedure mnuFileOpenClick(Sender: TObject);
    procedure mnuFileNextPhotoClick(Sender: TObject);
    procedure mnuFilePrevPhotoClick(Sender: TObject);
    procedure mnuFileSaveAsClick(Sender: TObject);
    procedure mnuFileExportPDFClick(Sender: TObject);
    procedure mnuFileExportCMYKClick(Sender: TObject);
    procedure mnuFileWallpaperClick(Sender: TObject);
    procedure mnuFileExportComparisonClick(Sender: TObject);
    procedure mnuFileInfoClick(Sender: TObject);
    procedure mnuFileCloseClick(Sender: TObject);
    procedure mnuFileExitClick(Sender: TObject);

    { Edycja }
    procedure mnuEditUndoClick(Sender: TObject);
    procedure mnuEditRedoClick(Sender: TObject);
    procedure mnuEditRepeatClick(Sender: TObject);
    procedure mnuEditCopyClick(Sender: TObject);
    procedure mnuEditPasteClick(Sender: TObject);
    procedure mnuEditClick(Sender: TObject);
    procedure mnuToolsClick(Sender: TObject);
    procedure mnuEditRevertClick(Sender: TObject);
    procedure mnuEditHistoryClick(Sender: TObject);
    procedure mnuEditClearHistoryClick(Sender: TObject);

    { Widok }
    procedure mnuViewZoomInClick(Sender: TObject);
    procedure mnuViewZoomOutClick(Sender: TObject);
    procedure mnuViewFitClick(Sender: TObject);
    procedure mnuViewClick(Sender: TObject);
    procedure mnuViewPctClick(Sender: TObject);
    procedure mnuViewFullScreenClick(Sender: TObject);
    procedure mnuViewShowSelClick(Sender: TObject);
    procedure mnuViewSmoothClick(Sender: TObject);
    procedure mnuViewPixelGridClick(Sender: TObject);
    procedure mnuViewPrintPreviewClick(Sender: TObject);

    { Korektor }
    procedure mnuFlipHClick(Sender: TObject);
    procedure mnuFlipVClick(Sender: TObject);
    procedure mnuRotateLeftClick(Sender: TObject);
    procedure mnuRotateRightClick(Sender: TObject);
    procedure mnuRotate180Click(Sender: TObject);
    procedure mnuStraightenClick(Sender: TObject);
    procedure mnuPerspectiveClick(Sender: TObject);
    procedure mnuHistogramClick(Sender: TObject);
    procedure mnuAutoCorrectClick(Sender: TObject);
    procedure mnuOldPrintClick(Sender: TObject);
    procedure mnuFingerClick(Sender: TObject);
    procedure mnuCanvasSizeClick(Sender: TObject);
    procedure mnuExifFrameClick(Sender: TObject);
    procedure mnuPhotoPrintClick(Sender: TObject);
    procedure mnuChangeDpiClick(Sender: TObject);
    procedure PadMasks(L, T, R, B: Integer);
    procedure mnuContrastClick(Sender: TObject);
    procedure mnuBrightnessClick(Sender: TObject);
    procedure mnuGammaClick(Sender: TObject);
    procedure mnuLevelsClick(Sender: TObject);
    procedure mnuCurvesClick(Sender: TObject);
    procedure mnuShadowHighClick(Sender: TObject);
    procedure mnuWBClick(Sender: TObject);
    procedure mnuGradFilterClick(Sender: TObject);
    procedure mnuHSBClick(Sender: TObject);
    procedure mnuSelectiveColourClick(Sender: TObject);
    procedure mnuColorBalanceClick(Sender: TObject);
    procedure mnuLutClick(Sender: TObject);
    procedure mnuPhotoLookClick(Sender: TObject);
    procedure mnuAssignProfileClick(Sender: TObject);
    procedure mnuChromaAberClick(Sender: TObject);
    procedure mnuSharpenClick(Sender: TObject);
    procedure mnuClarityClick(Sender: TObject);
    procedure mnuDenoiseClick(Sender: TObject);
    procedure mnuHDR1Click(Sender: TObject);
    procedure mnuHDR2Click(Sender: TObject);
    procedure mnuEmergoClick(Sender: TObject);
    procedure mnuRemoveHazeClick(Sender: TObject);
    procedure mnuSelSizeClick(Sender: TObject);
    procedure mnuSelColorRangeClick(Sender: TObject);
    procedure mnuCropToSelClick(Sender: TObject);
    procedure mnuResizeClick(Sender: TObject);
    procedure mnuResizeCropClick(Sender: TObject);
    procedure mnuTilesClick(Sender: TObject);
    procedure mnuTimelapseClick(Sender: TObject);
    procedure mnuToolsPanelClick(Sender: TObject);
    procedure mnuSelPanelClick(Sender: TObject);
    procedure mnuRemoveBackgroundClick(Sender: TObject);
    procedure mnuRemoveRedEyeClick(Sender: TObject);
    procedure mnuBlemishRemovalClick(Sender: TObject);
    procedure mnuObjectRemovalClick(Sender: TObject);
    procedure mnuShadowRemovalClick(Sender: TObject);
    procedure mnuCloneBrushClick(Sender: TObject);
    procedure mnuRetouchToolClick(Sender: TObject);
    procedure mnuWatermarkClick(Sender: TObject);
    procedure mnuHideMessageClick(Sender: TObject);
    procedure mnuRecoverClick(Sender: TObject);
    procedure mnuCompareTwoImagesClick(Sender: TObject);
    procedure mnuProtShowClick(Sender: TObject);
    procedure mnuProtClearClick(Sender: TObject);
    procedure mnuProtFromSelClick(Sender: TObject);
    procedure mnuProtUnprotSelClick(Sender: TObject);

    { Efekty }
    procedure mnuTintClick(Sender: TObject);
    procedure mnuDuotoneClick(Sender: TObject);
    procedure mnuTritoneClick(Sender: TObject);
    procedure mnuQuadtoneClick(Sender: TObject);
    procedure mnuSepiaClick(Sender: TObject);
    procedure mnuCyanotypeClick(Sender: TObject);
    procedure mnuSaltprintClick(Sender: TObject);
    procedure mnuXrayClick(Sender: TObject);
    procedure mnuFalseIRClick(Sender: TObject);
    procedure mnuNightVisionClick(Sender: TObject);
    procedure mnuThermalClick(Sender: TObject);
    procedure mnuOrtonClick(Sender: TObject);
    procedure mnuBWClick(Sender: TObject);
    procedure mnuGrayClick(Sender: TObject);
    procedure mnuGrayMixClick(Sender: TObject);
    procedure mnuColorKeyClick(Sender: TObject);
    procedure mnuStarFilterClick(Sender: TObject);
    procedure mnuRadialBlurClick(Sender: TObject);
    procedure mnuMotionBlurClick(Sender: TObject);
    procedure mnuWindClick(Sender: TObject);
    procedure mnuMosaicClick(Sender: TObject);
    procedure mnuAsciiArtClick(Sender: TObject);
    procedure mnuInvertClick(Sender: TObject);
    procedure mnuSolarizeClick(Sender: TObject);
    procedure mnuFilmGrainClick(Sender: TObject);
    procedure mnuAutochromeClick(Sender: TObject);
    procedure mnuOleoClick(Sender: TObject);
    procedure mnuCharcoalClick(Sender: TObject);
    procedure mnuComicClick(Sender: TObject);
    procedure mnuObrysClick(Sender: TObject);
    procedure mnuBlurClick(Sender: TObject);
    procedure mnuEmbossClick(Sender: TObject);
    procedure mnuReliefClick(Sender: TObject);
    procedure mnuPixelateClick(Sender: TObject);
    procedure mnuStereogramClick(Sender: TObject);
    procedure mnuVignetteClick(Sender: TObject);
    procedure mnuSpotlightClick(Sender: TObject);
    procedure mnuBokehClick(Sender: TObject);
    procedure mnuMakietaClick(Sender: TObject);
    procedure mnuQuantizeClick(Sender: TObject);
    procedure mnuEdgeClick(Sender: TObject);
    procedure mnuGlowClick(Sender: TObject);
    procedure mnuCrossProcessClick(Sender: TObject);
    procedure mnuGlitchClick(Sender: TObject);
    procedure mnuBlendClick(Sender: TObject);

    { Druk }
    procedure mnuCMYKClick(Sender: TObject);
    procedure mnuLinocutClick(Sender: TObject);
    procedure mnuLinocut2Click(Sender: TObject);
    procedure mnuStencilClick(Sender: TObject);
    procedure mnuEngravingClick(Sender: TObject);
    procedure mnuLineRasterClick(Sender: TObject);
    procedure mnuCrosshatchClick(Sender: TObject);
    procedure mnuRasterKrzyzowyClick(Sender: TObject);
    procedure mnuRasterPunktowyClick(Sender: TObject);
    procedure mnuPoissonClick(Sender: TObject);
    procedure mnuHalftoneClick(Sender: TObject);
    procedure mnuStippleClick(Sender: TObject);
    procedure mnuDiceClick(Sender: TObject);
    procedure mnuImageFromDiceClick(Sender: TObject);
    procedure mnuScreenPrintClick(Sender: TObject);
    procedure mnuRastrCMYKClick(Sender: TObject);
    procedure mnuRisoClick(Sender: TObject);
    procedure mnuRisoV3Click(Sender: TObject);
    procedure mnuDuplicatorClick(Sender: TObject);
    procedure RisographFromFiles;
    procedure mnuTshirtClick(Sender: TObject);

    { Makro }
    procedure mnuMacroStartClick(Sender: TObject);
    procedure mnuMacroStopClick(Sender: TObject);
    procedure mnuMacroCancelClick(Sender: TObject);
    procedure mnuBatchClick(Sender: TObject);
    procedure mnuMacroManageClick(Sender: TObject);

    { Zniekształcenia }
    procedure mnuBarrelClick(Sender: TObject);
    procedure mnuArcClick(Sender: TObject);
    procedure mnuSwirlClick(Sender: TObject);
    procedure mnuWaterRippleClick(Sender: TObject);
    procedure mnuPolarClick(Sender: TObject);
    procedure mnuFisheyeClick(Sender: TObject);

    { Amigowe }
    procedure mnuWB1Click(Sender: TObject);
    procedure mnuWB2Click(Sender: TObject);
    procedure mnuOCS32Click(Sender: TObject);
    procedure mnuEHBClick(Sender: TObject);
    procedure mnuAGA256Click(Sender: TObject);
    procedure mnuWB256Click(Sender: TObject);
    procedure mnuMagicWBClick(Sender: TObject);
    procedure mnuHAM6Click(Sender: TObject);
    procedure mnuHAM8Click(Sender: TObject);
    procedure mnuAmigaGradientClick(Sender: TObject);
    procedure mnuAmigaGradientAgonyClick(Sender: TObject);
    procedure mnuAmigaBGClick(Sender: TObject);
    procedure mnuAmigaBGSClick(Sender: TObject);

    { Inne retrokomputery }
    procedure mnuC64Click(Sender: TObject);
    procedure mnuZXSpectrumClick(Sender: TObject);
    procedure mnuMacintoshClick(Sender: TObject);
    procedure mnuGameBoyClick(Sender: TObject);
    procedure mnuNESClick(Sender: TObject);

    { Ustawienia }
    procedure mnuSettingsLangClick(Sender: TObject);
    procedure mnuSettingsQualityClick(Sender: TObject);
    procedure mnuSettingsInterfaceClick(Sender: TObject);
    procedure mnuSettingsPerformanceClick(Sender: TObject);

    { Pomoc }
    procedure mnuLauncherClick(Sender: TObject);
    procedure mnuHelpAboutClick(Sender: TObject);
    procedure mnuHelpShortcutsClick(Sender: TObject);
    procedure mnuHelpBenchmarkClick(Sender: TObject);
    procedure mnuHelpOnlineDocsClick(Sender: TObject);
    procedure mnuHelpGuideClick(Sender: TObject);

    { Do paska statusu }
    procedure SetOperationInfo(const OpName: string; Seconds: Double);
    procedure SetImageDpi(ADpi: Integer);
    // Stan profilu ICC obrazu - z zapisem do historii Cofnij (BR-16).
    // AOriginal: stan obrazu wyjsciowego (otwarcie, wklejenie, nowy obraz),
    // ktory wraca przy Przywroc oryginal obrazu bez pliku.
    procedure SetLoadedICCState(AState: TICCState; AOriginal: Boolean = False);
    procedure UpdateUndoStatus;
    procedure FitStatusBarHeight;
    procedure EnsureMipPyramid;
    procedure BuildSmoothPreview;
    procedure BuildPlainPreview;
    procedure InvalidatePreviewCache;
    procedure ProofBitmapRows(B: TBitmap);
    procedure EnsureProofBmp;
    procedure ShowRetouchTool(ASingle: Boolean = True);

  private
    FBitmap: TBitmap;
    FHistOrig: TBitmap;            // obraz sprzed okna Histogramu (podglad wyrownania / Anuluj)
    FMipPyramid: TMipPyramid;      // pre-filter rastra: piramida mip-map, klucz: SourceHandle
    FMipLevelBmp: TBitmap;         // konwersja wybranego poziomu (TBitmap32) do TBitmap24 do StretchDraw
    FMipLevelKey: THandle;         // klucz konwersji: handle źródła
    FMipLevelIdx: Integer;         // klucz konwersji: indeks poziomu (0 = ostry FBitmap)
    FScaleCache: TBitmap;          // rozmyte+skalowane do disp (per zoom), klucz: (handle, zoom)
    FScaleCacheHandle: THandle;
    FScaleCacheZoom: Double;
    FScaleCacheProof: Integer;     // klucz: FProofVersion przy budowie, 0 = bez podgladu wydruku
    // Podglad wydruku (2026-12-05): tylko na ekranie, FBitmap sie nie zmienia
    FProofer: TICMProofer;         // nil = podglad wylaczony
    FProofVersion: Integer;        // +1 przy kazdej zmianie ustawien podgladu
    FProofName: string;            // nazwa pliku profilu na pasek stanu
    FProofBmp: TBitmap;            // pelny obraz przeliczony (zoom >= 100%)
    FProofBmpHandle: THandle;      // klucz FProofBmp: uchwyt FBitmap
    FProofBmpVersion: Integer;     // klucz FProofBmp: FProofVersion
    FRasterPreview: Boolean;       // podgląd = periodyczny raster (riso/sitodruk/nadruk) -> pre-blur przy zoom<100%
    FZoomFactor: Double;
    FWheelAnchor: TPoint;
    FWheelAnchorOn: Boolean;
    FFilePath: string;
    // DPI obrazu w programie (Korektor > Zmien DPI): z pliku przy otwarciu,
    // 96 dla obrazu bez pliku; przekazywane do zapisu, eksportu i Informacji.
    // Zmieniac tylko przez SetImageDpi (historia Cofnij zapisuje je z krokiem).
    FImageDpi: Integer;
    // Profil ICC: ustawienie zapamietane przy otwarciu pliku (Przywroc oryginal
    // i eksport porownania wczytuja plik tak samo, nawet po zmianie opcji)
    // oraz stan konwersji dla okna informacji o pliku.
    FLoadedUseICM: Boolean;
    FLoadedICCState: TICCState;
    FOriginalICCState: TICCState;
    FFolderFiles: TArray<string>;  // zdjecia z folderu FFilePath, kolejnosc jak w Eksploratorze
    FFolderIdx: Integer;           // pozycja w FFolderFiles, -1 = brak
    FFolderBad: Integer;           // ostatni plik, ktorego nie dalo sie wczytac, -1 = brak
    FFolderKey: string;            // FFilePath, dla ktorego liczono liste
    FSources: TArray<TImageSource>;   // zrodla sprzed Wklej i Porownaj (KeepSource)
    FPasteOriginal: TBitmap;       // kopia obrazu wklejonego ze schowka - Przywróć oryginał bez pliku
    // plik, z ktorego wczytano fragment (Ladowanie czesciowe); fragment ma
    // FFilePath = '' jak obraz ze schowka, wiec zapis zawsze pyta o nazwe
    FFragmentOf: string;
    // gdzie ostatnio zapisano zdjecia z danego folderu (SaveStartDir), do
    // zamkniecia programu: 'rodzaj zapisu + folder zdjecia|folder zapisu'
    FSaveDirs: TStringList;
    FDirtyFlag: Boolean;           // przez property FDirty (niezapisane zmiany)
    // obraz rozni sie od oryginalu (pliku, schowka, fragmentu) - Przywroc
    // oryginal wyszarzony bez zmian; ustawia SetDirty, zeruje otwarcie,
    // zapis, wklejenie i samo Przywroc oryginal
    FModified: Boolean;
    FWandDebounceTimer: TTimer;
    FSelecting: Boolean;
    FSelMode: string;
    // glebokosc historii Cofnij w chwili powstania zaznaczenia - Cofnij kroku
    // sprzed zaznaczenia najpierw usuwa samo zaznaczenie (2026-11-24)
    FSelUndoDepth: Integer;
    // Dodawanie i odejmowanie zaznaczen (2026-12-22): tryb z panelu,
    // przytrzymane A (dodaj) / S (odejmij) ma pierwszenstwo. Rysowany kawalek
    // prostokata / elipsy jest osobno, zaznaczenie zmienia sie po puszczeniu.
    FSelPanelOp: TSelectionOp;
    FSelActiveOp: TSelectionOp;    // tryb z chwili zaczecia kawalka
    FSelOpTimer: TTimer;           // puszczenie A / S (WM_KEYUP bywa gubione)
    FCombineActive: Boolean;
    FCombineShape: THitShape;
    FCombineX1, FCombineY1, FCombineX2, FCombineY2: Double;
    // zaznaczenie uzyte do kadrowania - wraca po Cofnij tego kadrowania
    FCropSelValid: Boolean;
    FCropSelX1, FCropSelY1, FCropSelX2, FCropSelY2: Double;
    FCropSelShape: THitShape;
    FCropUndoDepth: Integer;
    FSelHandle: THitHandle;
    FSelMoveOx, FSelMoveOy: Double;
    FSelMoveW, FSelMoveH: Double;
    FLassoPts: TArray<TPoint>;     // bieżąca ścieżka lassa (koord. obrazu)
    FLassoDrawing: Boolean;        // trwa rysowanie lassa (podgląd polilinii)
    // Lasso jak w PhotoImpakcie (2026-12-20): przeciaganie rysuje odrecznie,
    // klikniecie po puszczeniu dodaje prosty odcinek; dwuklik, klik w punkt
    // startowy albo Enter zamyka, Backspace cofa do poprzedniego punktu, Esc
    // przerywa.
    FLassoDragging: Boolean;       // trwa odreczny odcinek (wcisniety LPM)
    FLassoAnchors: TArray<Integer>; // indeksy punktow postawionych kliknieciem
    FLassoCursor: TPoint;          // koniec gumki do kursora (koord. obrazu)
    FLassoCursorOn: Boolean;
    FLassoHover: Boolean;          // kursor nad punktem startowym: kwadracik
    FLassoSmart: Boolean;                  // True = biezace otwarte lasso to Smart lasso
    FLassoSmartPreview: TArray<TPoint>;    // podglad drogi po krawedzi do kursora
    FLassoSegKinds: TArray<TSegmentKind>;  // rodzaj odcinka za kazda kotwica (skSmart / skStraight)
    FPanning: Boolean;
    FPanOrgX, FPanOrgY: Integer;
    FPanOrgSX, FPanOrgSY: Integer;
    FMacroMgrForm: TForm;
    FMacroMgrList: TListBox;
    FMacroMgrSteps: TListBox;
    FMacroMgrDetails: TListBox;   // panel szczegolow wybranego kroku
    FMacroMgrAuthor: TEdit;
    FMacroMgrDesc: TMemo;
    FMacroMgrBuiltins: TCheckBox;
    FMacroMgrExportAll: TButton;
    FMacroMgrOwnBtns: TArray<TButton>;   // tylko dla makr uzytkownika
    FMacroMgrSource: TLabel;      // wymiary zdjecia z nagrywania
    FMacroMgrLoading: Boolean;    // pola wypelnia program, nie uzytkownik
    FMacroMgrDirty: Boolean;      // autor / opis do zapisania przy zamknieciu
    FLastStep: TMacroStep;        // ostatni efekt do Edycja -> Powtorz
    FKeepLastStep: Boolean;       // krok odtwarzany: FinishEffect go nie zapamietuje
    FExifCapKey: string;          // plik, dla ktorego odczytano podpis EXIF
    FExifCap1, FExifCap2: string; // podpis do Ramki z danymi EXIF
    FBatchSrcPath: string;        // wsad: plik w obrobce (krok EXIFFRAME)
    FBatchAlpha: TBitmap;         // wsad: maska pliku (szara 24-bit) na czas kroku
    FBatchPrintMask: TBitmap;     // wsad: przezroczystosc po kroku PHOTOPRINT
    FBatchPrintDpi: Integer;      // wsad: DPI odbitki po kroku PHOTOPRINT
    FBatchCapKey: string;         // wsad: plik, dla ktorego odczytano podpis
    FBatchCap1, FBatchCap2: string;
    FLauncherDlg: TLauncherDlg;
    FToolsDlg: TToolsDlg;
    FRetouchBrushSize: Integer;
    FRetouchStrength: Integer;
    FRetouchTolerance: Integer;
    FRetouchSoftness: Integer;   // miekkosc krawedzi pedzli, 0 = twarda
    FBrushMode: TBrushMode;
    FReplaceColor: TColor;
    FReplaceRetainShading: Boolean;   // zamiana koloru: 0 = pelna podmiana, 1 = zachowaj modelunek cieni
    FProtectCover: Boolean;
    FHealSpotMode: Boolean;   // usuwanie skaz: True = plamy i pryszcze, False = rysy i pekniecia
    FForeColor: TColor;
    FActiveToolKind: TToolKind;
    FActiveTool: ICanvasTool;
    FAlphaMask: TBitmap;
    FAlphaDirtyRect: TRect;
    FProtMask: TBitmap;           // maska ochronna (255 = zakryte/chronione, 0 = wolne)
    FProtDirtyRect: TRect;        // unia rectów pędzla maski ochronnej (koord. obrazu)
    FProtCoverCount: Int64;       // liczba pikseli FProtMask = 255 (szybki NeedEffectBackup)
    FObjMask: TBytes;             // Usuwanie obiektow: zamalowanie (0/1), wiersz po wierszu
    FObjMaskW, FObjMaskH: Integer;
    FObjMaskRect: TRect;          // unia rectow pedzla (koord. obrazu)
    FObjMaskHasPixels: Boolean;
    FObjDateOnly: Boolean;        // Usuwanie obiektow: pole "Tylko data"
    FObjRemoving: Boolean;        // trwa liczenie wypelnienia
    // Usuwanie cienia: zamalowanie to samo FObjMask. Malowanie i probki niczego
    // nie licza. Pokaz efekt liczy na oryginale (FShadow, ostatni krok
    // historii); do Zastosuj (Enter) FShadow, zamalowanie i probki zostaja.
    // Suwaki licza sie na kopii wielkosci ekranu (FShadowSmall, FShadowView)
    // i nie zmieniaja FBitmap.
    FShadow: TShadowRemover;
    FShadowPos: Integer;          // UndoPos kroku, ktory suwaki poprawiaja
    // suwak "Szerokosc brzegu" 1..100, osobno zamalowanie (False) i probki
    FShadowEdges: array[Boolean] of Integer;
    FShadowEdgeDirty: Boolean;    // zmieniony brzeg: policzyc od nowa
    // drugi sposob: probki (pary punktow swiatlo, cien) i odcinki linii
    // granicznej, w pikselach obrazu FShadowPtsW x FShadowPtsH
    FShadowBySamples: Boolean;
    FShadowPts: TArray<TPoint>;   // parzyste: swiatlo, nieparzyste: cien
    FShadowLines: TArray<TPoint>; // po dwa konce odcinka
    FShadowPtsW, FShadowPtsH: Integer;
    FShadowDrag: Boolean;         // ciagniety jest ostatni odcinek
    FShadowReach: Integer;        // suwak "Zasieg" 1..100
    FShadowMarksDirty: Boolean;   // zmienione zamalowanie albo probki
    FShadowPowerDirty: Boolean;   // zmieniona sila
    FShadowMarksNew: Boolean;     // zamalowania nie widac jeszcze w wyniku
    FShadowSmall: TShadowRemover;
    FShadowSmallSrc: TBitmap;     // zdjecie z cieniem w wielkosci ekranu
    FShadowSmallPos: Integer;     // UndoPos zdjecia z cieniem
    FShadowSmallMarks: Boolean;   // jak dwa Dirty wyzej, dla malej kopii
    FShadowSmallEdge: Boolean;
    FShadowView: TBitmap;         // wynik z malej kopii pokazany na ekranie
    FShadowViewPos: Integer;      // UndoPos, przy ktorym powstal
    FShadowTimer: TTimer;
    FObjStop: Boolean;            // Esc w trakcie liczenia
    // Pedzel efektu: obraz sprzed ostatniego efektu i po nim, niezaleznie od
    // stosow Cofnij/Ponow (CaptureLastEffect, ClearLastEffect). Assign dzieli
    // piksele z krokiem historii, wlasna kopia powstaje dopiero przy malowaniu.
    FLastEffectBefore: TBitmap;
    FLastEffectAfter: TBitmap;
    FLastEffectName: string;
    FLastEffectUndoStamp: Integer;      // numer kroku efektu (UndoPos)
    FLastEffectStep: TEffectStep;
    FEffectRevertStamp: Integer;        // krok "Cofnij efekt z calosci"
    FEffectRevertStep: TEffectStep;
    FEffectNoMemory: Boolean;           // na zapamietanie zabraklo pamieci
    FEffectPaintIn: Boolean;            // True = wmaluj, False = zetrzyj
    // Pedzel temperatury: obraz sprzed pierwszego z kolejnych pociagniec, do
    // scierania prawym przyciskiem (PrepareTempBase). Wlasna kopia, bo limit
    // historii moze usunac ten krok z Cofnij.
    FTempBase: TBitmap;
    FTempBasePos: Integer;              // UndoPos tego obrazu
    FShowProtMask: Boolean;       // overlay maski widoczny (Widok, okna Zaznaczenie i Narzędzia)
    FShowSelection: Boolean;      // kontur zaznaczenia widoczny (Widok)
    FFullScreen: Boolean;         // Widok -> Pelny ekran: okno bez ramki na calym monitorze
    FPreFSBounds: TRect;          // polozenie i stan okna sprzed pelnego ekranu
    FPreFSState: TWindowState;
    FBrushCursorOn: Boolean;
    FBrushCursorX, FBrushCursorY: Integer;
    FBrushCursorRect: TRect;
    FBacking: TBitmap;         // czysty kadr widocznej części PaintBoxa: obraz+szachownica+overlay, BEZ pierścienia
    FBackingRect: TRect;       // która to część (współrzędne PaintBoxa)
    FPanelErase: Boolean;
    FAppEvents: TApplicationEvents;
    FBatchAbort: Boolean;
    FHandedFile: string;   // plik od drugiego uruchomienia (uSingleInstance)
    FSeriesRunning: Boolean;      // trwa wsad albo zapis filmu Timelapse
    FCloseAfterSeries: Boolean;   // zamknac program po przerwaniu serii
    // kolor piksela pod kursorem w dymku, dopoki trzymany jest klawisz I
    FPeek: THintWindow;
    FPeekTimer: TTimer;
    FPeekText: string;
    FPeekAt: TPoint;
    // poprzedni stan obrazu na ekranie, dopoki trzymany jest klawisz P
    // (wlasna kopia wierzchu Cofnij; nil = zwykly widok)
    FPrevPeekBmp: TBitmap;
    FPrevTimer: TTimer;
    FPrevDepth: Integer;
    // podpowiedz pozycji menu w dymku obok podmenu (nie na pasku stanu)
    FMenuTip: THintWindow;
    FMenuTipTimer: TTimer;
    FMenuTipText: string;
    FMenuTipItemR: TRect;      // podswietlona pozycja (wspolrzedne ekranu)
    FMenuTipWinR: TRect;       // okno podmenu z ta pozycja
    FMenuTipLeft: Boolean;     // pozycja otwiera podmenu - dymek po lewej
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    procedure WMMenuSelect(var Msg: TWMMenuSelect); message WM_MENUSELECT;
    procedure WMExitMenuLoop(var Msg: TMessage); message WM_EXITMENULOOP;
    procedure MenuTipShow;
    procedure MenuTipHide;
    procedure MenuTipTick(Sender: TObject);
    procedure PeekStart;
    procedure PeekStop;
    procedure PeekTick(Sender: TObject);
    procedure PrevStart;
    procedure PrevStop;
    procedure PrevTick(Sender: TObject);
    procedure InvalidateLassoPath;
    function LassoCloseHover: Boolean;
    procedure UpdateLassoHover;
    procedure FinishLassoDrawing;
    procedure CancelLassoDrawing;
    procedure LassoBackspace;
    function EffectiveSelOp: TSelectionOp;
    procedure UpdateSelectionCursor;
    procedure SelOpTimerTick(Sender: TObject);
    function CombineScreenRect: TRect;
    procedure CancelCombine;
    procedure FormActiveChanged(Sender: TObject);
    procedure PrepareForm(AForm: TForm);
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure WMOpenStartFile(var Msg: TMessage); message WM_APP + 1;
    procedure WMStartFullScreen(var Msg: TMessage); message WM_APP + 2;
    procedure WMMacrosNotice(var Msg: TMessage); message WM_APP + 3;
    procedure WMCopyData(var Msg: TWMCopyData); message WM_COPYDATA;
    procedure WMOpenHandedFile(var Msg: TMessage); message WM_APP + 4;
    procedure OfferExtensionFix;
    procedure OpenRecovered(const APath: string; AConfirm: Boolean);
    procedure UseFilledPhoto(AFilled, AMask: TBitmap);
    procedure LoadImage(const APath: string; AddToRecent: Boolean = True;
      APartial: Boolean = False; AFillMissing: Boolean = False);
    function ConfirmUnsavedChanges: Boolean;
    procedure RefreshFolderList;
    procedure GoToFolderPhoto(Delta: Integer);
    procedure SaveImage(const APath: string);
    function SaveSourceDir: string;
    function SaveStartDir(const AKind, ASource: string): string;
    procedure RememberSaveDir(const AKind, ASource, AFileName: string);
    procedure CloseImage;
    procedure HandleRecentFileClick(Sender: TObject);
    procedure InterfacePreview(AColor: TColor; AFontSize: Integer);
    procedure UpdateZoomFit;
    procedure UpdateZoom(Value: Double);
    procedure WheelZoom(ZoomIn: Boolean);
    function WheelBrushSize(ABigger: Boolean): Boolean;
    procedure UpdateLayout;
    procedure FitStatusPanels;
    procedure UndoOneStep;
    procedure CaptureLastEffect(const OpName: string);
    procedure RunAmigaEffect(const Title, OpName, Code: string);
    procedure ClearLastEffect;
    function TempBaseValid: Boolean;
    function PrepareTempBase(AErase: Boolean): Boolean;
    function TempBrushActive: Boolean;
    procedure PruneEffectSteps;
    procedure EffectHistoryMoved(APos: Integer; AUndone: Boolean;
      const AOpName: string);
    procedure RefreshEffectBrush;
    procedure UpdateEffectItem;
    procedure FinishEffectStroke;
    procedure RefreshStrokeRect(const R: TRect);
    procedure UpdateSelectionStatus(Sender: TObject);
    procedure UpdateStatusBar(const OpName: string = ''; ExecutionTimeSec: Double = 0);
    procedure UpdateCaption;
    procedure UpdateMenuState;
    procedure UpdateRepeatItem;
    procedure FinishEffect(const OpName: string; Seconds: Double);
    procedure RunMacro(const M: TMacro);
    function RunMacroStep(const Step: TMacroStep): Double;   // czas w sekundach
    function ApplyMacroStep(const Step: TMacroStep; Bitmap: TBitmap): string;
    procedure ApplyPhotoPrint(Bitmap: TBitmap; const AParams: TPhotoPrintParams);
    function StepAlpha(Bitmap: TBitmap): TBitmap;
    procedure BatchProcess(const Opts: TBatchOptions);
    procedure BatchAbortClick(Sender: TObject);
    procedure BatchProgClose(Sender: TObject; var Action: TCloseAction);
    procedure BeginSeries;
    procedure EndSeries;
    procedure DoEqualize(const Mode: string);
    procedure HistogramPreview(const Mode: string);
    procedure DoFlipH(Bitmap: TBitmap);
    procedure WandDebounceTimerProc(Sender: TObject);
    procedure DoFlipV(Bitmap: TBitmap);
    procedure DoRotateLeft(Bitmap: TBitmap);
    procedure DoRotateRight(Bitmap: TBitmap);
    procedure DoRotate180(Bitmap: TBitmap);
    procedure SelectionRepaint(Sender: TObject);
    function SelectionScreenRect: TRect;
    procedure SetSelectionShape(AShape: THitShape);
    procedure RecomputeWandFromSeed;
    function NeedEffectBackup: Boolean;
    function RunWithPreviewMask(const Run: TFunc<TBitmap, Boolean>): Boolean;
    function RunOnSelectionCrop(const Run: TFunc<TBitmap, Boolean>;
      AtSelection: Boolean = False; Margin: Integer = -1;
      FreeOutside: Boolean = False): Boolean;
    procedure RestoreOutsideSelection(Backup: TBitmap; ProtOnly: Boolean = False);
    // Przywraca piksele poza zaznaczeniem (z wtapianiem Feather) i pod maska
    // ochronna wylacznie w prostokacie DirtyR (Right/Bottom wylaczne).
    procedure RestoreOutsideSelectionRect(Dst, Backup: TBitmap; const DirtyR: TRect);
    // Wersja dla 8-bitowej maski alfa (Gumka), ograniczona do DirtyR.
    procedure RestoreOutsideSelectionMaskRect(DstMask, BackupMask: TBitmap;
      const DirtyR: TRect);
    procedure InvalidatePaintRect(R: TRect);
    procedure EnsureAlphaMask;
    procedure EnsureProtMask;
    procedure KeepSource(AHadAlpha, AHadProt: Boolean);
    procedure PruneSources;
    procedure ClearSources;
    function SwapSource(APos: Integer; AUndo, AHadAlpha, AHadProt: Boolean): Boolean;
    // zwolnienie maski bez tworzenia nowej (maska powstaje przy pierwszym uzyciu)
    procedure ResetAlphaMask;
    // przezroczystosc z pliku (LoadImageFile, AAlpha) jako FAlphaMask
    procedure InstallLoadedAlpha(var AAlpha: TBitmap);
    procedure ResetProtMask;
    procedure RecalcProtCoverCount;
    procedure RecalcAlphaDirtyRect;
    procedure ProtFlipH;
    procedure ProtFlipV;
    procedure AlphaFlipH;
    procedure AlphaFlipV;
    procedure ProtRotateLeft;
    procedure ProtRotateRight;
    procedure ProtRotate180;
    procedure ProtCrop(const R: TRect);
    procedure ProtResize(NewW, NewH: Integer);
    procedure ProtResizeCrop(TargetW, TargetH, Corner: Integer);
    procedure ProtRotateAngle(AngleDeg: Double);
    procedure NotifyBitmapResized;
    { Maska alfa (FAlphaMask) - te same przeksztalcenia co FProtMask wyzej.
      Obie maski maja wspolne wartowniki rozmiaru przy renderze
      (DrawCheckerRect / DrawProtMaskOverlay) i przy niezgodnosci cicho koncza
      rysowanie. Brak odpowiednika dla FProtMask = cicha utrata nakladki,
      a nie widoczny blad. }
    // Proc na FBitmap i razem z nim na FAlphaMask (uTransform.TransformMasked)
    procedure TransformWithAlpha(Radius: Integer; const Proc: TProc<TBitmap>);
    procedure StraightenWithAlpha(AngleDeg: Double);
    procedure ResizeCropWithAlpha(TargetW, TargetH, Corner: Integer);
    procedure ApplyRotate(Bitmap: TBitmap; AngleDeg: Double; Expand, IsAlpha: Boolean);
    procedure AlphaRotateLeft;
    procedure AlphaRotateRight;
    procedure AlphaRotate180;
    procedure AlphaCrop(const R: TRect);
    procedure AlphaResize(NewW, NewH: Integer);
    // zaznaczenie-czworokat (4 wezly, odcinki proste) -> rogi dla PerspectiveWarp
    function SelectionQuad(out Quad: TQuad): Boolean;
    // prostowanie Quad na caly obraz: Cofnij, maski, czyszczenie zaznaczenia
    procedure ApplyPerspective(const Quad: TQuad; const OpName: string);
    // ViewR: czesc PaintBoxa, ktora rysuje Canvas od swojego punktu (0, 0)
    procedure DrawTransparencyChecker(Canvas: TCanvas; const ViewR: TRect);
    procedure DrawProtMaskOverlay(Canvas: TCanvas; const ViewR: TRect);
    procedure EnsureObjMask;
    procedure DrawObjMaskOverlay(Canvas: TCanvas; const ViewR: TRect);
    function ObjRemoveStopped: Boolean;
    function ShadowHalf(AWidth, AHeight: Integer): Double;
    function ShadowLive: Boolean;
    procedure ApplyShadow(ARemover: TShadowRemover; ABmp: TBitmap);
    function ShadowFresh: Boolean;
    function ShadowViewShown: Boolean;
    procedure DropShadowSmall;
    function MeasureShadowSmall(ABefore: TBitmap): TShadowResult;
    procedure UpdateShadowView;
    procedure DrawShadowView(const VisR: TRect);
    procedure DropShadow;
    procedure ShowShadowProblem(ARes: TShadowResult);
    function MeasureShadowSamples(ARemover: TShadowRemover;
      AWidth, AHeight: Integer): TShadowResult;
    function MeasureShadowPaint(ALive: Boolean): TShadowResult;
    function UpdateShadow: Boolean;
    procedure ShadowMarksChanged;
    procedure RevertShadow;
    function ShadowStale: Boolean;
    function ObjMaskPending: Boolean;
    function ObjMaskShown: Boolean;
    procedure DrawShadowSamples(Canvas: TCanvas; const ViewR: TRect);
    procedure ClearShadowSamples;
    procedure SetShadowReach(AValue: Integer);
    procedure SetShadowBySamples(AValue: Boolean);
    function GetShadowEdge: Integer;
    function GetShadowReady: Boolean;
    function GetShadowMarked: Boolean;
    procedure ShadowTimerTick(Sender: TObject);
    procedure DrawSelectionGrid(Canvas: TCanvas; const ViewR: TRect);
    procedure DrawCropShade(Canvas: TCanvas; const ViewR: TRect);
    function HasExifCaption: Boolean;
    function ExifCaptionFor(Bitmap: TBitmap; out ALine1, ALine2: string): Boolean;
    procedure DrawCheckerRect(Canvas: TCanvas; const ScreenR: TRect;
      OffsetX, OffsetY: Integer);
    procedure RedrawRingBackdrop(ARect: TRect);
    procedure DrawRing;
    procedure UpdateBrushCursor(AX, AY: Integer);
    procedure ClearBrushCursor;
    procedure DrawBrushCursor;
    function RetouchEffectiveRadius: Integer;
    procedure MacroMgrPlayClick(Sender: TObject);
    procedure MacroMgrRenameClick(Sender: TObject);
    procedure MacroMgrDeleteClick(Sender: TObject);
    procedure MacroMgrSelectClick(Sender: TObject);
    procedure MacroMgrDeleteStepClick(Sender: TObject);
    procedure MacroMgrStepClick(Sender: TObject);
    procedure MacroMgrInfoChange(Sender: TObject);
    procedure MacroMgrFill(AIndex: Integer);
    procedure MacroMgrSave(AIndex: Integer);
    procedure MacroMgrBuiltinsClick(Sender: TObject);
    procedure MacroMgrImportClick(Sender: TObject);
    procedure MacroMgrExportClick(Sender: TObject);
    procedure MacroMgrExportAllClick(Sender: TObject);
    procedure ImportMacro(const APath: string);
    procedure ImportMacros(const APaths: TArray<string>);
    function LocateMacroFiles(var M: TMacro; const ADir: string): Boolean;
    procedure UpdateMacroMenu;
    procedure MenuBarDrawItem(Sender: TObject; ACanvas: TCanvas;
      ARect: TRect; State: TOwnerDrawState);
    procedure UpdateMenuBarDraw;
    procedure MenuItemMeasure(Sender: TObject; ACanvas: TCanvas;
      var Width, Height: Integer);
    procedure AssignMenuMeasure(AItem: TMenuItem);
    procedure InitMenuMeasure;
    procedure ApplyCanvasGap;
    procedure SetDirty(Value: Boolean);
    property FDirty: Boolean read FDirtyFlag write SetDirty;
    {$IFDEF DEBUG}
  private
    // kontrola ukladu, etap 2: otwieranie po kolei wszystkich okien
    FWalkTimer: TTimer;
    FWalkClosed: Integer;
    FWalkParams: Boolean;  // przejscie z kontrola parametrow (uParamCheck.pas)
    FWalkTime: Boolean;    // pomiar czasu: OK z domyslnymi ustawieniami, potem Cofnij
    FTimeLog: TStringList; // czasy z FinishEffect podczas pomiaru
    FWalkTheme: string;    // motyw biezacego przejscia; '' = bez kontroli kolorow
    FWalkStop: Boolean;    // Esc przerywa przejscie
    FWalkAll: Boolean;     // kontrola ukladu we wszystkich motywach
    procedure LayoutWalkAllClick(Sender: TObject);
    function WalkStopped: Boolean;
    procedure SetWalkTheme(const AName: string);
    procedure AddLayoutWalkItem;
    procedure LayoutWalkClick(Sender: TObject);
    procedure ParamWalkClick(Sender: TObject);
    procedure TimeWalkClick(Sender: TObject);
    procedure LayoutWalkTimer(Sender: TObject);
    procedure LayoutWalkOne(AItem: TMenuItem);
    procedure LayoutWalkMenu(AItem: TMenuItem; Names, Done: TStringList;
      var Clicked, Skipped: Integer);
    {$ENDIF}
  public
    FSelection: TSelection;
    FSelectionView: TSelectionView;
    property Bitmap: TBitmap read FBitmap;
    // czy polecenia mozna teraz uzyc: menu Edycja i Wyrzutnia (te same warunki)
    function HasPicture: Boolean;
    function CanUndoNow: Boolean;
    function CanRevertNow: Boolean;
    function CanCompareNow: Boolean;
    function CanPasteNow: Boolean;
    function CanZoomInNow: Boolean;
    function CanZoomOutNow: Boolean;
    function ActivateTool(ATool: TToolKind): ICanvasTool;
    function GetActiveToolKind: TToolKind;
    function GetSelectionShape: THitShape;
    function GetSelectionOp: TSelectionOp;
    procedure SetSelectionOp(AOp: TSelectionOp);
    function GetSelectionView: TSelectionView;
    procedure SetSelectionView(AView: TSelectionView);
    // dla panelu Zaznaczenie (przyciski i pole ochrony, frmSelDlg)
    function ProtMaskShown: Boolean;
    function ProtMaskCovered: Boolean;
    procedure MaskToSelection;   // maska ochronna -> zaznaczenie (Odwolaj bez zaznaczenia)
    procedure ClearSelection;    // usun samo zaznaczenie (PPM, panel Zaznaczenie)
    procedure EraseSelectionPixels;  // Del: obszar zaznaczenia przezroczysty
    // panel Zaznaczenie i Ctrl+Shift+I
    procedure InvertSelection;
    procedure GrowSelection(Delta: Integer);   // < 0 = zmniejsz
    procedure SelectionReshaped;
    procedure SetSelectionAspect(Value: Double);
    procedure DebouncedWandFromSeed(ADelayMs: Integer);
    function GetRetouchEraseMode: Boolean;
    procedure SetRetouchEraseMode(AErase: Boolean);
    function GetRetouchBrushSize: Integer;
    procedure SetRetouchBrushSize(AValue: Integer);
    // najwiekszy pedzel: 1/10 dluzszego boku obrazu, co najmniej 100 px
    function RetouchBrushMax: Integer;
    function GetRetouchStrength: Integer;
    procedure SetRetouchStrength(AValue: Integer);
    function GetRetouchTolerance: Integer;
    procedure SetRetouchTolerance(AValue: Integer);
    function GetRetouchSoftness: Integer;
    procedure SetRetouchSoftness(AValue: Integer);
    function GetRetouchBrushMode: TBrushMode;
    procedure SetRetouchBrushMode(AMode: TBrushMode);
    function GetReplaceColor: TColor;
    procedure SetReplaceColor(AColor: TColor);
    function GetRetouchProtectMode: Boolean;
    procedure SetRetouchProtectMode(ACover: Boolean);
    // Usuwanie obiektow (panel Retusz): wypelnienie zamalowanego miejsca tlem
    // i skasowanie samego zamalowania
    procedure RunObjectRemoval;
    procedure ClearObjMask;
    property ObjMaskPainted: Boolean read FObjMaskHasPixels;
    property ObjDateOnly: Boolean read FObjDateOnly write FObjDateOnly;
    // Usuwanie cienia (panel Retusz): Pokaz efekt, Zastosuj, Wyczysc;
    // ShadowChanged: ruszony suwak
    procedure ShowShadowEffect;
    procedure RunShadowRemoval;
    procedure CancelShadow;
    procedure ShadowChanged;
    procedure SetShadowEdge(AValue: Integer);
    property ShadowEdge: Integer read GetShadowEdge write SetShadowEdge;
    property ShadowReach: Integer read FShadowReach write SetShadowReach;
    property ShadowBySamples: Boolean read FShadowBySamples write SetShadowBySamples;
    // jest co zastosowac / jest co wyczyscic / na ekranie nie ma jeszcze wyniku
    // z oryginalu (przyciski panelu)
    function ShadowCanShow: Boolean;
    property ShadowReady: Boolean read GetShadowReady;
    property ShadowMarked: Boolean read GetShadowMarked;
    property HealSpotMode: Boolean read FHealSpotMode write FHealSpotMode;
    // Pedzel efektu (panel Retusz)
    function LastEffectReady: Boolean;
    function LastEffectApplied: Boolean;
    procedure RevertLastEffect;
    property LastEffectName: string read FLastEffectName;
    property EffectNoMemory: Boolean read FEffectNoMemory;
    property EffectPaintIn: Boolean read FEffectPaintIn write FEffectPaintIn;
    function GetForeColor: TColor;
    procedure SetForeColor(AColor: TColor);
    procedure DoSetSelectionShape(AShape: THitShape);
    function GetReplaceRetainShading: Boolean;
    procedure SetReplaceRetainShading(AValue: Boolean);
  protected
    function UseCustomTitleBar: Boolean; override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
  end;

// dla okna wsadu (kontrola nazw przy kopiowaniu w tym samym folderze)
function BatchExtSupported(const AName: string): Boolean;
function BatchDstPath(const Opts: TBatchOptions; const AName: string): string;
// MessageDlg z tytulem "Fotografista" i przetlumaczonymi przyciskami.
function FotoMessageDlg(const Msg: string; DlgType: TMsgDlgType;
  Buttons: TMsgDlgButtons; DefaultButton: TMsgDlgBtn): Integer;

var
  frmMain: TfrmMain;

implementation

uses
  Vcl.Consts,   // SMsgDlg* (FotoLoadResString)
  uSingleInstance;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

{$R *.dfm}
{$R instrukcja.res}

procedure ApplyThemeLabelColors(AContainer: TComponent); forward;
procedure ShowLoadError(E: Exception); forward;

type
  TRetouchMode = (rmErase, rmRestore);

  { TSelectionTool — logika zaznaczenia przeniesiona BEZ zmian z dawnych
    handlerów PaintBoxMouseDown/Move/Up (fMain). Domyślne narzędzie. }

  TSelectionTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    // Przesuwanie plamy maski ochronnej przeciagnieciem (2026-10-24)
    FMaskMoving: Boolean;
    FMaskUndone: Boolean;          // krok Cofnij zapisany (przy pierwszym ruchu)
    FMaskOrig: TBitmap;            // maska sprzed przesuwania
    FMaskRows, FOrigRows: TArray<PByte>;
    FMaskComp: TArray<Integer>;    // piksele chwyconej plamy (Y * W + X)
    FMaskCompRect: TRect;          // zasieg plamy (Right/Bottom wylaczne)
    FMaskOx, FMaskOy, FMaskDx, FMaskDy: Integer;
    function BeginMaskMove(IX, IY: Integer): Boolean;
    procedure PreviewMaskMove(Dx, Dy: Integer);
    procedure EndMaskMove;
  public
    constructor Create(AOwner: TfrmMain);
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TEraserTool — narzędzie Gumka: Wymaż / Przywróć. Operuje wyłącznie na
    masce alfa FAlphaMask (0 = przezroczyste, 255 = kryjące); piksele RGB
    nie są modyfikowane, a szachownicę rysuje renderer pod mask=0. Jeden
    stroke = jedno UndoPushMasked na MouseDown, commit na MouseUp.
    Tryb (erase/restore) i rozmiar pędzla pochodzą z frmMain (FPanelErase /
    FRetouchBrushSize), nie mają już własnych kontrolek. }

  TEraserTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    FMode: TRetouchMode;
    FBrushSize: Integer;
    FStrokeActive: Boolean;
    FPrevX, FPrevY: Integer;
    FStrokeMaskWork: TBitmap;      // robocza kopia maski; wymazanie widoczne po MouseUp
    FStrokeDirtyRect: TRect;       // unia rectów pędzla tego stroke'u (koord. obrazu)
    procedure Stamp(Cx, Cy: Integer);
    procedure DrawSegment(X1, Y1, X2, Y2: Integer);
    procedure CommitStroke;
  public
    constructor Create(AOwner: TfrmMain);
    destructor Destroy; override;
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TProtectTool — maska ochronna: Zakryj / Odkryj. Działa na FProtMask
    (pf8bit; 255 = zakryte/chronione, 0 = wolne). Jeden stroke = jedno
    UndoPushMasked z protem (trzeci kompan). Tryb (cover/uncover) i rozmiar
    pędzla z frmMain (FProtectCover / FRetouchBrushSize). Widoczne dopiero
    po MouseUp (wzorzec pozostałych narzędzi). }

  TProtectTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    FBrushSize: Integer;
    FStrokeActive: Boolean;
    FPrevX, FPrevY: Integer;
    FStrokeMaskWork: TBitmap;      // robocza kopia maski; wynik widoczny po MouseUp
    FStrokeDirtyRect: TRect;       // unia rectów pędzla tego stroke'u (koord. obrazu)
    procedure Stamp(Cx, Cy: Integer);
    procedure DrawSegment(X1, Y1, X2, Y2: Integer);
    procedure CommitStroke;
  public
    constructor Create(AOwner: TfrmMain);
    destructor Destroy; override;
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TObjectRemoveTool — usuwanie obiektów: lewy przycisk zamalowuje obiekt
    (FObjMask), prawy ściera zamalowanie. Obraz zmienia dopiero
    TfrmMain.RunObjectRemoval (Enter albo przycisk w panelu Retusz).
    Tak samo zamalowuje się cień w Usuwaniu cienia (UpdateShadow). }

  TObjectRemoveTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    FStrokeActive: Boolean;
    FErasing: Boolean;
    FBrushSize: Integer;
    FPrevX, FPrevY: Integer;
    procedure Stamp(Cx, Cy: Integer);
    procedure DrawSegment(X1, Y1, X2, Y2: Integer);
  public
    constructor Create(AOwner: TfrmMain);
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TShadowSampleTool — usuwanie cienia próbkami: klik zaznacza na przemian
    miejsce w świetle i to samo tło w cieniu, przeciągnięcie rysuje odcinek,
    za który cień nie przechodzi. Prawy przycisk usuwa najbliższą parę albo
    odcinek. Liczy TfrmMain.UpdateShadow. }

  TShadowSampleTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    FPressed: Boolean;
    FStartX, FStartY: Integer;    // piksele widoku
    function ImagePoint(X, Y: Integer): TPoint;
    procedure RemoveNearest(X, Y: Integer);
  public
    constructor Create(AOwner: TfrmMain);
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TEffectBrushTool — pędzel efektu: wmalowuje ostatni efekt w wybrane
    miejsca albo go ściera (bufory FLastEffectBefore / FLastEffectAfter
    w TfrmMain). Lewy przycisk maluje wg trybu, prawy odwrotnie. Waga piksela
    to największa z całego pociągnięcia, wynik liczony zawsze z FStrokeStart,
    więc jedno pociągnięcie się nie sumuje. Wynik widać w trakcie malowania. }

  TEffectBrushTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    FStrokeActive: Boolean;
    FStrokeRight: Boolean;         // pociągnięcie prawym przyciskiem
    FUseAfter: Boolean;            // źródło: True = po efekcie, False = sprzed
    FPrevX, FPrevY: Integer;
    FStrength: Integer;
    FRadius: Integer;
    FHardR, FFallW: Double;        // promień pełnej siły, szerokość zanikania
    FStrokeStart: TBitmap;         // obraz z początku pociągnięcia
    FStrokeAlpha: TBytes;          // waga 0..255, wiersz po wierszu
    FStrokeDirtyRect: TRect;       // Right/Bottom wyłączne
    FStrokeUndoPos: Integer;
    FLastShown: Cardinal;
    procedure PaintSegment(X1, Y1, X2, Y2: Integer);
    procedure ComposeRect(const R: TRect);
    function StrokeChanged: Boolean;
  public
    constructor Create(AOwner: TfrmMain);
    destructor Destroy; override;
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    procedure EndStroke;
    function GetOptionsPanel: TWinControl;
  end;

  { TBrushTool — klasa bazowa narzędzi malujących na pikselach RGB.
    Wzorzec jak TEraserTool, ale zamiast maski modyfikuje roboczą kopię
    bitmapy (FStrokeBmpWork) i dopiero na MouseUp podmienia FOwner.FBitmap
    (jeden UndoPush na MouseDown). Potomek nadpisuje ApplyPixel — modyfikuje
    pojedynczy piksel wewnątrz definiującego dysku pędzla. FRetouchStrength
    (0..100) dostępny przez potomka. Narzędzia fazy dalszej: klon, dodge/burn,
    wyostrzanie/rozmywanie. }

  TBrushTool = class(TInterfacedObject, ICanvasTool)
  private
    FStrokeActive: Boolean;
    FPrevX, FPrevY: Integer;
    procedure DrawSegment(X1, Y1, X2, Y2: Integer);
  protected
    FOwner: TfrmMain;
    FBrushSize: Integer;
    FStrokeBmpWork: TBitmap;       // robocza kopia bitmapy; wynik widoczny po MouseUp
    FStrokeDirtyRect: TRect;       // unia rectów pędzla tego stroke'u (koord. obrazu)
    FStrokeRight: Boolean;         // prawy przycisk: ścieranie (pędzel temperatury)
    procedure StampDisk(Cx, Cy: Integer); virtual;
    procedure CommitStroke; virtual;
  protected
    FStrokeSrc: TBitmap;   // pf24 snapshot oryginału z początku stroke'u -
    //  deterministyczne próbkowanie pędzli przekształcających (klon/dodge/burn/ostrz/rozmycie)
    procedure ApplyPixel(Work: TBitmap; X, Y: Integer); virtual; abstract;
  public
    constructor Create(AOwner: TfrmMain);
    destructor Destroy; override;
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer); virtual;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer); virtual;   // potomek zwalnia maske po strok'u
    function GetOptionsPanel: TWinControl;
  end;

  { TFloodFillTool — wiaderko: zalewanie spójnego obszaru kolorem FForeColor.
    Tolerancja per-kanał liczona z FRetouchTolerance (0..100 -> 0..255),
    algorytm 4-sąsiedztwa ze stosem wg wzorca RemoveBackgroundFlood
    (frmUsunTloDlg). Jeden klik = jedno undo; bez zaznaczenia (jak gumka). }
  TFloodFillTool = class(TInterfacedObject, ICanvasTool)
  private
    FOwner: TfrmMain;
    procedure FloodFill(Bmp: TBitmap; SX, SY, SR, SG, SB, Tol: Integer;
      TargetR, TargetG, TargetB: Byte; var R: TRect);
  public
    constructor Create(AOwner: TfrmMain);
    procedure Activate;
    procedure Deactivate;
    procedure MouseDown(Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Shift: TShiftState; X, Y: Integer);
    function GetOptionsPanel: TWinControl;
  end;

  { TRetouchBrushTool — pędzle RGB (faza 2): malowanie kolorem, klon, dodge,
    burn, wyostrzanie, rozmycie. Tryb z frmMain (FBrushMode) - jak gumka czyta
    FPanelErase. Alt+lewy klik w trybie klonu = ustalenie punktu ziarna;
    stroke kopiuje oryginał (FStrokeSrc) z przesunięciem względem początku.
    Próbkowanie deterministyczne z snapshotu, więc nakładające się stempl nie
    podwajają efektu; malowanie kumuluje krycie na roboczej kopii. }
  TRetouchBrushTool = class(TBrushTool)
  private
    FCloneSrcX, FCloneSrcY: Integer;   // punkt ziarna (Alt+klik)
    FCloneReady: Boolean;              // ziarno ustawione w tej sesji
    FCloneOffX, FCloneOffY: Integer;   // offset ziarna względem początku stroke
    // Prekalkulacja raz na pociągnięcie dla bmColorReplace
    FRepTargetR, FRepTargetG, FRepTargetB: Integer;
    FRepNewR, FRepNewG, FRepNewB: Integer;
    FRepTargetH, FRepTargetS: Double;
    FRepGrayKey: Boolean;
    FRepFull: Boolean;
    FRepTolDeg, FRepHardTol: Double;
    // bmWarm / bmCool: tablice kanalow R, G, B liczone raz na pociagniecie
    FTempLut: array[0..255] of TRGBTriple;
    // Usuwanie skaz (bmHeal): stemple tylko zbieraja punkty pociagniecia,
    // obraz liczy HealBrushStroke (uHealBrush) po puszczeniu przycisku.
    FHealPts: TArray<TPoint>;
    // Miekka krawedz: tak samo, obraz liczy ApplySoftStroke
    FSoftPts: TArray<TPoint>;
    function ClampByte(V: Integer): Byte;
    procedure BuildTempLut;
    procedure ApplySoftStroke;
  protected
    procedure ApplyPixel(Work: TBitmap; X, Y: Integer); override;
    procedure StampDisk(Cx, Cy: Integer); override;
    procedure CommitStroke; override;
  public
    procedure MouseDown(Shift: TShiftState; X, Y: Integer); override;
  end;

const
  // kursory dodawania i odejmowania zaznaczen (Screen.Cursors)
  crSelAdd = TCursor(21);
  crSelSub = TCursor(22);

// Maly celownik i duzy, gruby znak + albo - obok (program takze dla
// slabowidzacych); rozmiar kursora z ustawien Windows.
function CreateSelOpCursor(IsAdd: Boolean): HCURSOR;
var
  Sz, Mid, Arm, SignX, SignY, SignArm, Thick, SignThick: Integer;
  ColorBmp, MaskBmp: TBitmap;
  II: TIconInfo;
begin
  Sz := GetSystemMetrics(SM_CXCURSOR);
  if Sz < 32 then Sz := 32;
  Mid := Sz div 3;
  Arm := Max(4, Sz div 6);
  Thick := Max(1, Sz div 24);
  SignX := Sz - Max(9, Sz div 3);
  SignY := Sz - Max(9, Sz div 3);
  SignArm := Max(6, Sz div 4 - 1);   // obwodka miesci sie w kursorze
  SignThick := Max(3, Sz div 10);

  ColorBmp := TBitmap.Create;
  MaskBmp := TBitmap.Create;
  try
    ColorBmp.PixelFormat := pf32bit;
    ColorBmp.SetSize(Sz, Sz);
    ColorBmp.Canvas.Brush.Color := clBlack;
    ColorBmp.Canvas.FillRect(Rect(0, 0, Sz, Sz));

    MaskBmp.Monochrome := True;
    MaskBmp.SetSize(Sz, Sz);
    MaskBmp.Canvas.Brush.Color := clWhite;
    MaskBmp.Canvas.FillRect(Rect(0, 0, Sz, Sz));

    // Maly celownik w (Mid, Mid)
    MaskBmp.Canvas.Pen.Color := clBlack;
    MaskBmp.Canvas.Pen.Width := Thick + 2;
    MaskBmp.Canvas.MoveTo(Mid - Arm, Mid); MaskBmp.Canvas.LineTo(Mid + Arm + 1, Mid);
    MaskBmp.Canvas.MoveTo(Mid, Mid - Arm); MaskBmp.Canvas.LineTo(Mid, Mid + Arm + 1);

    ColorBmp.Canvas.Pen.Color := clWhite;
    ColorBmp.Canvas.Pen.Width := Thick + 2;
    ColorBmp.Canvas.MoveTo(Mid - Arm, Mid); ColorBmp.Canvas.LineTo(Mid + Arm + 1, Mid);
    ColorBmp.Canvas.MoveTo(Mid, Mid - Arm); ColorBmp.Canvas.LineTo(Mid, Mid + Arm + 1);

    ColorBmp.Canvas.Pen.Color := clBlack;
    ColorBmp.Canvas.Pen.Width := Thick;
    ColorBmp.Canvas.MoveTo(Mid - Arm + 1, Mid); ColorBmp.Canvas.LineTo(Mid + Arm, Mid);
    ColorBmp.Canvas.MoveTo(Mid, Mid - Arm + 1); ColorBmp.Canvas.LineTo(Mid, Mid + Arm);

    // Duzy, gruby znak '+' lub '-' w prawym dolnym rogu
    MaskBmp.Canvas.Pen.Width := SignThick + 2;
    MaskBmp.Canvas.MoveTo(SignX - SignArm, SignY);
    MaskBmp.Canvas.LineTo(SignX + SignArm + 1, SignY);
    if IsAdd then
    begin
      MaskBmp.Canvas.MoveTo(SignX, SignY - SignArm);
      MaskBmp.Canvas.LineTo(SignX, SignY + SignArm + 1);
    end;

    ColorBmp.Canvas.Pen.Color := clWhite;
    ColorBmp.Canvas.Pen.Width := SignThick + 2;
    ColorBmp.Canvas.MoveTo(SignX - SignArm, SignY);
    ColorBmp.Canvas.LineTo(SignX + SignArm + 1, SignY);
    if IsAdd then
    begin
      ColorBmp.Canvas.MoveTo(SignX, SignY - SignArm);
      ColorBmp.Canvas.LineTo(SignX, SignY + SignArm + 1);
    end;

    ColorBmp.Canvas.Pen.Color := clBlack;
    ColorBmp.Canvas.Pen.Width := SignThick;
    ColorBmp.Canvas.MoveTo(SignX - SignArm + 1, SignY);
    ColorBmp.Canvas.LineTo(SignX + SignArm, SignY);
    if IsAdd then
    begin
      ColorBmp.Canvas.MoveTo(SignX, SignY - SignArm + 1);
      ColorBmp.Canvas.LineTo(SignX, SignY + SignArm);
    end;

    II.fIcon := False;
    II.xHotspot := Mid;
    II.yHotspot := Mid;
    II.hbmMask := MaskBmp.Handle;
    II.hbmColor := ColorBmp.Handle;
    Result := CreateIconIndirect(II);
  finally
    MaskBmp.Free;
    ColorBmp.Free;
  end;
end;

{ TSelectionTool }

constructor TSelectionTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TSelectionTool.Activate;
begin
end;

// Maska ochronna jako obiekt (2026-10-24, wzorzec PhotoImpact): przeciagniecie
// LPM po widocznej masce chwyta spojna plame pod kursorem (4-sasiedztwo -
// stykajace sie plamy sa jednym obiektem) i przesuwa ja; inne plamy zostaja.
// Maska nie zmienia obrazu, dopoki efekt jej nie uzyje - przesuwane sa tylko
// jej piksele. Zaznaczenie pod kursorem ma pierwszenstwo; Alt + przeciagniecie
// rysuje zaznaczenie jak dotad (np. w srodku maski, do Odwolaj ochrone).
function TSelectionTool.BeginMaskMove(IX, IY: Integer): Boolean;
var
  W, H, I, K, Sp, Px, Py, Q, D: Integer;
  Stack: TArray<Integer>;
  Seen: TArray<Boolean>;
  MinX, MinY, MaxX, MaxY: Integer;
begin
  Result := False;
  with FOwner do
  begin
    if not FShowProtMask then Exit;
    if (FProtMask = nil) or (FProtCoverCount = 0) then Exit;
    if (FProtMask.Width <> FBitmap.Width) or (FProtMask.Height <> FBitmap.Height) then Exit;
    W := FProtMask.Width;
    H := FProtMask.Height;
    if (IX < 0) or (IY < 0) or (IX >= W) or (IY >= H) then Exit;
    if FSelection.Active and FSelection.Contains(IX + 0.5, IY + 0.5) then Exit;
    SetLength(FMaskRows, H);
    for I := 0 to H - 1 do
      FMaskRows[I] := FProtMask.ScanLine[I];
  end;
  if FMaskRows[IY][IX] = 0 then
  begin
    FMaskRows := nil;
    Exit;
  end;
  // spojna plama pod kursorem
  SetLength(Seen, W * H);
  SetLength(Stack, 1);
  Stack[0] := IY * W + IX;
  Seen[Stack[0]] := True;
  Sp := 1;
  SetLength(FMaskComp, 0);
  K := 0;
  MinX := IX; MaxX := IX; MinY := IY; MaxY := IY;
  while Sp > 0 do
  begin
    Dec(Sp);
    Q := Stack[Sp];
    if K >= Length(FMaskComp) then
      SetLength(FMaskComp, Max(1024, K * 2));
    FMaskComp[K] := Q;
    Inc(K);
    Px := Q mod W;
    Py := Q div W;
    if Px < MinX then MinX := Px;
    if Px > MaxX then MaxX := Px;
    if Py < MinY then MinY := Py;
    if Py > MaxY then MaxY := Py;
    for D := 0 to 3 do
    begin
      case D of
        0: if Px > 0 then I := Q - 1 else Continue;
        1: if Px < W - 1 then I := Q + 1 else Continue;
        2: if Py > 0 then I := Q - W else Continue;
      else
        if Py < H - 1 then I := Q + W else Continue;
      end;
      if Seen[I] or (FMaskRows[I div W][I mod W] = 0) then Continue;
      Seen[I] := True;
      if Sp >= Length(Stack) then
        SetLength(Stack, Max(1024, Sp * 2));
      Stack[Sp] := I;
      Inc(Sp);
    end;
  end;
  SetLength(FMaskComp, K);
  FMaskCompRect := Rect(MinX, MinY, MaxX + 1, MaxY + 1);
  FMaskOrig := TBitmap.Create;
  FMaskOrig.Assign(FOwner.FProtMask);
  FMaskOrig.PixelFormat := pf8bit;
  SetLength(FOrigRows, H);
  for I := 0 to H - 1 do
    FOrigRows[I] := FMaskOrig.ScanLine[I];
  FMaskOx := IX;
  FMaskOy := IY;
  FMaskDx := 0;
  FMaskDy := 0;
  FMaskUndone := False;
  FMaskMoving := True;
  Result := True;
end;

procedure TSelectionTool.PreviewMaskMove(Dx, Dy: Integer);
var
  W, H, X, Y, I, Q, Nx, Ny: Integer;
  A: TRect;
  Z: Double;
begin
  if not FMaskMoving then Exit;
  if (Dx = FMaskDx) and (Dy = FMaskDy) then Exit;
  W := FOwner.FProtMask.Width;
  H := FOwner.FProtMask.Height;
  // krok Cofnij dopiero przy pierwszym ruchu (samo klikniecie go nie tworzy)
  if not FMaskUndone then
  begin
    UndoPushMasked(FOwner.FBitmap, FOwner.FAlphaMask, FOwner.FProtMask, T('Protection mask'));
    FOwner.UpdateUndoStatus;
    FMaskUndone := True;
    // kopia w Cofnij (Assign) wspoldzieli piksele z maska - ScanLine robi
    // maske wlasna kopia, wiec wskazniki wierszy pobierane od nowa (inaczej
    // przesuniecie trafialoby tez do zapisanego kroku Cofnij)
    for I := 0 to H - 1 do
      FMaskRows[I] := FOwner.FProtMask.ScanLine[I];
  end;
  // obszar do odswiezenia: plama w starym i nowym polozeniu
  A := FMaskCompRect;
  System.Types.OffsetRect(A, FMaskDx, FMaskDy);
  System.Types.UnionRect(A, A, Rect(FMaskCompRect.Left + Dx, FMaskCompRect.Top + Dy,
    FMaskCompRect.Right + Dx, FMaskCompRect.Bottom + Dy));
  System.Types.IntersectRect(A, A, Rect(0, 0, W, H));
  // przywroc oryginal w tym obszarze, usun plame z miejsca wyjsciowego,
  // odbij ja w nowym polozeniu (poza obrazem obcinana)
  for Y := A.Top to A.Bottom - 1 do
    Move(FOrigRows[Y][A.Left], FMaskRows[Y][A.Left], A.Right - A.Left);
  for I := 0 to High(FMaskComp) do
  begin
    Q := FMaskComp[I];
    X := Q mod W;
    Y := Q div W;
    if (X >= A.Left) and (X < A.Right) and (Y >= A.Top) and (Y < A.Bottom) then
      FMaskRows[Y][X] := 0;
  end;
  for I := 0 to High(FMaskComp) do
  begin
    Q := FMaskComp[I];
    Nx := Q mod W + Dx;
    Ny := Q div W + Dy;
    if (Nx >= 0) and (Ny >= 0) and (Nx < W) and (Ny < H) then
      FMaskRows[Ny][Nx] := 255;
  end;
  FMaskDx := Dx;
  FMaskDy := Dy;
  // zasieg rysowania maski musi objac nowe polozenie
  System.Types.UnionRect(FOwner.FProtDirtyRect, FOwner.FProtDirtyRect, A);
  Z := FOwner.FZoomFactor;
  FOwner.InvalidatePaintRect(Rect(Floor(A.Left * Z) - 1, Floor(A.Top * Z) - 1,
    Ceil(A.Right * Z) + 1, Ceil(A.Bottom * Z) + 1));
end;

procedure TSelectionTool.EndMaskMove;
begin
  if not FMaskMoving then Exit;
  FMaskMoving := False;
  FMaskOrig.Free;
  FMaskOrig := nil;
  FMaskRows := nil;
  FOrigRows := nil;
  FMaskComp := nil;
  if FMaskUndone then
  begin
    FOwner.RecalcProtCoverCount;
    FOwner.FDirty := True;
    FOwner.UpdateCaption;
    FOwner.PaintBox.Invalidate;
  end;
end;

procedure TSelectionTool.Deactivate;
var
  R: TRect;
begin
  EndMaskMove;
  // Porządek przy zmianie narzędzia w trakcie przeciągania: niedokończona
  // selekcja nie może zostać "sierotą" (stale FSelecting=True).
  if (FOwner.FSelMode = 'lmove') or (FOwner.FSelMode = 'rscale') or
     (FOwner.FSelMode = 'node') then
  begin
    R := FOwner.SelectionScreenRect;
    FOwner.FSelection.CancelRegionMove;
    FOwner.FSelection.CancelRegionScale;
    FOwner.FSelection.CancelNodeDrag;
    FOwner.FSelMode := 'new';
    FOwner.InvalidatePaintRect(R);
    FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
  end;
  FOwner.CancelCombine;
  // niedokonczone lasso (otwarta sciezka) znika jak przy Esc
  FOwner.CancelLassoDrawing;
  FOwner.FSelecting := False;
  Screen.Cursor := crDefault;
end;

function TSelectionTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

procedure TSelectionTool.MouseDown(Shift: TShiftState; X, Y: Integer);
var
  IX, IY: Double;
  Handle: THitHandle;
  Dw, Dh, N, NewIdx: Integer;
  P: TPoint;
  OldScr: TRect;
  Op: TSelectionOp;
begin
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  Dw := Round(FOwner.FBitmap.Width * FOwner.FZoomFactor);
  Dh := Round(FOwner.FBitmap.Height * FOwner.FZoomFactor);
  if (Dw < 1) or (Dh < 1) then Exit;

  IX := X / FOwner.FZoomFactor;
  IY := Y / FOwner.FZoomFactor;

  // Lasso otwarte (przycisk puszczony): klikniecie dodaje prosty odcinek
  // i zaczyna nastepny odreczny; dwuklik albo klikniecie w punkt startowy
  // (8 px na ekranie) zamyka.
  if FOwner.FLassoDrawing then
  begin
    N := Length(FOwner.FLassoPts);
    P := System.Types.Point(Round(IX), Round(IY));
    if (ssDouble in Shift) and (N >= 3) then
    begin
      FOwner.FinishLassoDrawing;
      Exit;
    end;
    if (N >= 3) and
       (Hypot((P.X - FOwner.FLassoPts[0].X) * FOwner.FZoomFactor,
              (P.Y - FOwner.FLassoPts[0].Y) * FOwner.FZoomFactor) <= 8) then
    begin
      FOwner.FinishLassoDrawing;
      Exit;
    end;
    FOwner.InvalidateLassoPath;
    if FOwner.FLassoSmart then
    begin
      // Zatwierdzenie odcinka po krawedzi (z Shift: odcinek prosty)
      if not (ssShift in Shift) and (Length(FOwner.FLassoSmartPreview) > 0) then
      begin
        SetLength(FOwner.FLassoPts, N + Length(FOwner.FLassoSmartPreview));
        for Dw := 0 to High(FOwner.FLassoSmartPreview) do
          FOwner.FLassoPts[N + Dw] := FOwner.FLassoSmartPreview[Dw];
        N := Length(FOwner.FLassoPts);
        FOwner.FLassoSegKinds[High(FOwner.FLassoSegKinds)] := skSmart;
      end
      else
        FOwner.FLassoSegKinds[High(FOwner.FLassoSegKinds)] := skStraight;
      FOwner.FLassoSmartPreview := nil;
      if (N = 0) or (FOwner.FLassoPts[N - 1].X <> P.X) or
         (FOwner.FLassoPts[N - 1].Y <> P.Y) then
      begin
        SetLength(FOwner.FLassoPts, N + 1);
        FOwner.FLassoPts[N] := P;
      end;
      SetLength(FOwner.FLassoAnchors, Length(FOwner.FLassoAnchors) + 1);
      FOwner.FLassoAnchors[High(FOwner.FLassoAnchors)] := High(FOwner.FLassoPts);
      SetLength(FOwner.FLassoSegKinds, Length(FOwner.FLassoAnchors));
      FOwner.FLassoSegKinds[High(FOwner.FLassoSegKinds)] := skSmart;
      FOwner.FLassoDragging := False;
      FOwner.FLassoCursor := P;
      FOwner.FLassoCursorOn := True;
      FOwner.UpdateLassoHover;
      FOwner.InvalidateLassoPath;
      Exit;
    end;
    if (N = 0) or (FOwner.FLassoPts[N - 1].X <> P.X) or
       (FOwner.FLassoPts[N - 1].Y <> P.Y) then
    begin
      SetLength(FOwner.FLassoPts, N + 1);
      FOwner.FLassoPts[N] := P;
    end;
    SetLength(FOwner.FLassoAnchors, Length(FOwner.FLassoAnchors) + 1);
    FOwner.FLassoAnchors[High(FOwner.FLassoAnchors)] := High(FOwner.FLassoPts);
    FOwner.FLassoDragging := True;
    FOwner.FLassoCursorOn := False;
    FOwner.UpdateLassoHover;
    FOwner.InvalidateLassoPath;
    Exit;
  end;

  // Dodawanie / odejmowanie: zawsze nowy kawalek, takze na uchwycie i we
  // wnetrzu zaznaczenia. Nie ma od czego odejmowac = nic (kursor crNo).
  Op := FOwner.EffectiveSelOp;
  FOwner.FSelActiveOp := Op;
  if (Op = soSub) and not FOwner.FSelection.Active then Exit;

  // Przeciagniecie po widocznej masce ochronnej = przesuwanie jej plamy;
  // Alt + przeciagniecie = zaznaczenie jak dotad.
  if (Op = soNew) and not (ssAlt in Shift) and not FOwner.FSelecting and
     BeginMaskMove(Floor(IX), Floor(IY)) then
    Exit;

  // Region (lasso, rozdzka, region z maski ochronnej) - niezaleznie od
  // ksztaltu wybranego na liscie: uchwyt ramki = skalowanie, wnetrze =
  // przesuwanie. Poza nim dopiero nowe zaznaczenie wybranym ksztaltem.
  if (Op = soNew) and not FOwner.FSelecting and FOwner.FSelection.Active and
     FOwner.FSelection.HasRegion then
  begin
    Handle := FOwner.FSelection.HitTest(IX, IY, FOwner.FZoomFactor);
    // Alt + klik w wezel: usuniecie wezla (zostaja co najmniej 3)
    if (Handle = hhNode) and (ssAlt in Shift) then
    begin
      OldScr := FOwner.SelectionScreenRect;
      if FOwner.FSelection.DeleteNode(FOwner.FSelection.HitNode,
        FOwner.FBitmap) then
      begin
        FOwner.InvalidatePaintRect(OldScr);
        FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
        FOwner.UpdateStatusBar;
      end;
      Exit;
    end;
    // wezel wielokata / lassa: przeciaganie samego wierzcholka
    if Handle = hhNode then
    begin
      FOwner.FSelMode := 'node';
      FOwner.FSelection.BeginNodeDrag(FOwner.FSelection.HitNode,
        IX, IY, FOwner.FZoomFactor);
      FOwner.FSelecting := True;
      Exit;
    end;
    // krawedz: odreczna -> zamiana na wezly; prosta -> nowy wezel i przeciaganie
    if Handle = hhSegment then
    begin
      if FOwner.FSelection.HitSegmentKind = skFreehand then
      begin
        if FOwner.FSelection.ConvertFreehandToNodes(
          FOwner.FSelection.HitSegment, 1.5,
          FOwner.FBitmap.Width, FOwner.FBitmap.Height) then
        begin
          FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
          FOwner.UpdateStatusBar;
        end;
      end
      else
      begin
        NewIdx := FOwner.FSelection.InsertNodeOnSegment(
          FOwner.FSelection.HitSegment, FOwner.FSelection.HitSegPt);
        if NewIdx >= 0 then
        begin
          FOwner.FSelMode := 'node';
          FOwner.FSelection.BeginNodeDrag(NewIdx, IX, IY, FOwner.FZoomFactor);
          FOwner.FSelecting := True;
          FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
        end;
      end;
      Exit;
    end;
    if Handle in [hhTL, hhTM, hhTR, hhML, hhMR, hhBL, hhBM, hhBR] then
    begin
      FOwner.FSelMode := 'rscale';
      FOwner.FSelection.BeginRegionScale(Handle);
      FOwner.FSelecting := True;
      Exit;
    end;
    if FOwner.FSelection.Contains(IX, IY) then
    begin
      FOwner.FSelMode := 'lmove';
      FOwner.FSelMoveOx := IX;
      FOwner.FSelMoveOy := IY;
      FOwner.FSelection.BeginRegionMove;
      FOwner.FSelecting := True;
      Exit;
    end;
  end;

  // Różdżka: klik = nowe zaznaczenie wg tolerancji (przenikanie z wiaderka),
  // bez przeciągania i bez przesuwania. Tolerancja: 0..100 -> 0..255.
  if FOwner.FSelection.Shape = hsWand then
  begin
    if FOwner.FSelecting then Exit;
    if FOwner.FSelection.Active then
      FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
    FOwner.FSelection.CombineWithSeed(FOwner.FBitmap, Floor(IX), Floor(IY),
      FOwner.FRetouchTolerance * 51 div 20, Op);
    FOwner.FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
    if FOwner.FSelection.Active then
      FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
    FOwner.UpdateStatusBar;
    Exit;
  end;

  // Lasso / Smart lasso: nowy obrys (przesuwanie / skalowanie regionu obsluzone wyzej).
  if FOwner.FSelection.Shape in [hsLasso, hsSmartLasso] then
  begin
    if FOwner.FSelecting then Exit;
    if (Op = soNew) or not FOwner.FSelection.Active then
    begin
      if FOwner.FSelection.Active then
        FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
      FOwner.FSelection.Clear;
    end;
    SetLength(FOwner.FLassoPts, 1);
    FOwner.FLassoPts[0] := System.Types.Point(Round(IX), Round(IY));
    SetLength(FOwner.FLassoAnchors, 1);
    FOwner.FLassoAnchors[0] := 0;
    FOwner.FLassoSmart := (FOwner.FSelection.Shape = hsSmartLasso);
    FOwner.FLassoSmartPreview := nil;
    if FOwner.FLassoSmart then
    begin
      SetLength(FOwner.FLassoSegKinds, 1);
      FOwner.FLassoSegKinds[0] := skSmart;
    end
    else
      FOwner.FLassoSegKinds := nil;
    FOwner.FLassoDrawing := True;
    FOwner.FLassoDragging := not FOwner.FLassoSmart;
    FOwner.FLassoCursor := FOwner.FLassoPts[0];
    FOwner.FLassoCursorOn := FOwner.FLassoSmart;
    FOwner.FLassoHover := False;
    FOwner.FSelecting := True;
    Exit;
  end;

  if not FOwner.FSelecting then
  begin
    if (Op in [soAdd, soSub]) and FOwner.FSelection.Active then
    begin
      FOwner.FCombineActive := True;
      FOwner.FCombineShape := FOwner.FSelection.Shape;
      FOwner.FCombineX1 := SnapToPixelEdge(IX);
      FOwner.FCombineY1 := SnapToPixelEdge(IY);
      FOwner.FCombineX2 := SnapToPixelEdge(IX);
      FOwner.FCombineY2 := SnapToPixelEdge(IY);
      FOwner.FSelecting := True;
      Exit;
    end;

    Handle := FOwner.FSelection.HitTest(IX, IY, FOwner.FZoomFactor);
    // Ctrl + narozny uchwyt prostokata: czworokat, narożnik przesuwany sam
    // (np. obraz na scianie w perspektywie); dalej wezly bez Ctrl
    if (ssCtrl in Shift) and (Handle in [hhTL, hhTR, hhBL, hhBR]) and
       FOwner.FSelection.MakeQuad(FOwner.FBitmap.Width, FOwner.FBitmap.Height) then
    begin
      FOwner.FSelMode := 'node';
      FOwner.FSelection.BeginNodeDrag(FOwner.FSelection.CornerNode(Handle),
        IX, IY, FOwner.FZoomFactor);
      FOwner.FSelecting := True;
      FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
      Exit;
    end;
    if Handle in [hhTL, hhTM, hhTR, hhML, hhMR, hhBL, hhBM, hhBR] then
    begin
      FOwner.FSelMode := 'resize';
      FOwner.FSelHandle := Handle;
      FOwner.FSelection.NoteResizeStart;
      FOwner.FSelecting := True;
    end
    else if FOwner.FSelection.Contains(IX, IY) then
    begin
      FOwner.FSelMode := 'move';
      // Punkt zaczepienia = znormalizowany lewy-górny róg (Hollywood: nix1/niy1,
      // events.hws:563-567). Delta bazuje na surowych, nieklamowanych współrzędnych
      // kursora — punkt chwytu może być ujemny lub poza wymiarami bitmapy.
      FOwner.FSelMoveOx := Min(FOwner.FSelection.X1, FOwner.FSelection.X2) - IX;
      FOwner.FSelMoveOy := Min(FOwner.FSelection.Y1, FOwner.FSelection.Y2) - IY;
      FOwner.FSelMoveW := FOwner.FSelection.W;
      FOwner.FSelMoveH := FOwner.FSelection.H;
      FOwner.FSelecting := True;
    end
    else
    begin
      // Nowe zaznaczenie może zaczynać się poza obrazem (ujemne lub
      // przekraczające wymiary bitmapy) — zgodnie z Hollywood, bez blokady.
      // Najpierw unieważnij obszar starego zaznaczenia, potem wyczyść.
      FOwner.FSelMode := 'new';
      if FOwner.FSelection.Active then
        FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
      FOwner.FSelection.Clear;
      FOwner.FSelection.ActiveShape := FOwner.FSelection.Shape;
      FOwner.FSelection.SetRect(IX, IY, IX, IY);
      FOwner.FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
      FOwner.FSelecting := True;
    end;
  end;
end;

procedure TSelectionTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  IX, IY: Double;
  OldR, NewR: TRect;
  N, OldX, OldY: Integer;
  P: TPoint;
begin
  IX := X / FOwner.FZoomFactor;
  IY := Y / FOwner.FZoomFactor;

  // przesuwanie plamy maski ochronnej
  if FMaskMoving then
  begin
    PreviewMaskMove(Floor(IX) - FMaskOx, Floor(IY) - FMaskOy);
    Exit;
  end;

  // rysowany kawalek do dodania / odjecia
  if FOwner.FCombineActive then
  begin
    OldR := FOwner.CombineScreenRect;
    FOwner.FCombineX2 := SnapToPixelEdge(IX);
    FOwner.FCombineY2 := SnapToPixelEdge(IY);
    FOwner.FSelection.KeepAspectRect(FOwner.FCombineX1, FOwner.FCombineY1,
      FOwner.FCombineX2, FOwner.FCombineY2,
      FOwner.FBitmap.Width, FOwner.FBitmap.Height);
    NewR := FOwner.CombineScreenRect;
    FOwner.InvalidatePaintRect(OldR);
    FOwner.InvalidatePaintRect(NewR);
    Exit;
  end;

  // Lasso — przesuwanie zaznaczenia (podgląd: obrys w nowym położeniu).
  if FOwner.FSelecting and (FOwner.FSelMode = 'lmove') then
  begin
    OldR := FOwner.SelectionScreenRect;
    FOwner.FSelection.PreviewRegionMove(
      Round(IX - FOwner.FSelMoveOx), Round(IY - FOwner.FSelMoveOy));
    NewR := FOwner.SelectionScreenRect;
    FOwner.InvalidatePaintRect(OldR);
    FOwner.InvalidatePaintRect(NewR);
    Exit;
  end;

  // Wezel czworokata (podglad: sama sciezka, region przy puszczeniu).
  if FOwner.FSelecting and (FOwner.FSelMode = 'node') then
  begin
    OldR := FOwner.SelectionScreenRect;
    FOwner.FSelection.PreviewNodeDrag(IX, IY);
    NewR := FOwner.SelectionScreenRect;
    FOwner.InvalidatePaintRect(OldR);
    FOwner.InvalidatePaintRect(NewR);
    Exit;
  end;

  // Region — skalowanie uchwytem (podgląd: ramka / przeskalowana ścieżka).
  if FOwner.FSelecting and (FOwner.FSelMode = 'rscale') then
  begin
    OldR := FOwner.SelectionScreenRect;
    FOwner.FSelection.PreviewRegionScale(IX, IY);
    NewR := FOwner.SelectionScreenRect;
    FOwner.InvalidatePaintRect(OldR);
    FOwner.InvalidatePaintRect(NewR);
    Exit;
  end;

  // Lasso otwarte (przycisk puszczony): gumka od ostatniego punktu do kursora.
  // Brak LPM przy odrecznym odcinku = puszczenie zgubione poza obrazem.
  if FOwner.FSelecting and FOwner.FLassoDrawing and FOwner.FLassoDragging and
     not (ssLeft in Shift) then
    FOwner.FLassoDragging := False;
  if FOwner.FSelecting and FOwner.FLassoDrawing and not FOwner.FLassoDragging then
  begin
    N := Length(FOwner.FLassoPts);
    if N = 0 then Exit;
    P := System.Types.Point(Round(IX), Round(IY));
    if FOwner.FLassoSmart then
    begin
      FOwner.InvalidateLassoPath;
      FOwner.FLassoCursor := P;
      FOwner.FLassoCursorOn := True;
      if ssShift in Shift then
        FOwner.FLassoSmartPreview := nil
      else
        FOwner.FLassoSmartPreview := ComputeSmartPath(FOwner.FBitmap,
          FOwner.FLassoPts[N - 1], P, FOwner.FSelection.SmartRange);
      FOwner.InvalidateLassoPath;
      FOwner.UpdateLassoHover;
      Exit;
    end;
    OldX := FOwner.FLassoPts[N - 1].X;
    OldY := FOwner.FLassoPts[N - 1].Y;
    // stara gumka i nowa: prostokaty od ostatniego punktu do obu koncow
    if FOwner.FLassoCursorOn then
      FOwner.InvalidatePaintRect(Rect(
        Round(Min(OldX, FOwner.FLassoCursor.X) * FOwner.FZoomFactor) - 4,
        Round(Min(OldY, FOwner.FLassoCursor.Y) * FOwner.FZoomFactor) - 4,
        Round(Max(OldX, FOwner.FLassoCursor.X) * FOwner.FZoomFactor) + 5,
        Round(Max(OldY, FOwner.FLassoCursor.Y) * FOwner.FZoomFactor) + 5));
    FOwner.FLassoCursor := P;
    FOwner.FLassoCursorOn := True;
    FOwner.InvalidatePaintRect(Rect(
      Round(Min(OldX, P.X) * FOwner.FZoomFactor) - 4,
      Round(Min(OldY, P.Y) * FOwner.FZoomFactor) - 4,
      Round(Max(OldX, P.X) * FOwner.FZoomFactor) + 5,
      Round(Max(OldY, P.Y) * FOwner.FZoomFactor) + 5));
    FOwner.UpdateLassoHover;
    Exit;
  end;

  // Lasso: dopisujemy punkt ścieżki i unieważniamy tylko odcinek, który doszedł.
  if FOwner.FSelecting and FOwner.FLassoDrawing then
  begin
    N := Length(FOwner.FLassoPts);
    P := System.Types.Point(Round(IX), Round(IY));
    if (N = 0) or (FOwner.FLassoPts[N - 1].X <> P.X) or (FOwner.FLassoPts[N - 1].Y <> P.Y) then
    begin
      if N > 0 then
      begin
        OldX := FOwner.FLassoPts[N - 1].X;
        OldY := FOwner.FLassoPts[N - 1].Y;
        FOwner.InvalidatePaintRect(Rect(
          Round(Min(OldX, P.X) * FOwner.FZoomFactor) - 4,
          Round(Min(OldY, P.Y) * FOwner.FZoomFactor) - 4,
          Round(Max(OldX, P.X) * FOwner.FZoomFactor) + 5,
          Round(Max(OldY, P.Y) * FOwner.FZoomFactor) + 5));
      end;
      SetLength(FOwner.FLassoPts, N + 1);
      FOwner.FLassoPts[N] := P;
      FOwner.UpdateLassoHover;
    end;
    Exit;
  end;

  if FOwner.FSelecting then
  begin
    OldR := FOwner.SelectionScreenRect;
    if FOwner.FSelMode = 'move' then
    begin
      // Delta = surowe, nieklamowane współrzędne kursora względem punktu chwytu
      // (Hollywood: sel_x1 = nx + ox; sel_x2 = sel_x1 + w). Cały prostokąt może
      // wędrować poza wymiary bitmapy — klampowanie tylko w ClampedRect (efekt/crop).
      // Lewy gorny rog na granicy pikseli, rozmiar dodany potem - nie zmienia
      // sie w czasie przesuwania.
      IX := SnapToPixelEdge(IX + FOwner.FSelMoveOx);
      IY := SnapToPixelEdge(IY + FOwner.FSelMoveOy);
      FOwner.FSelection.SetRect(IX, IY, IX + FOwner.FSelMoveW, IY + FOwner.FSelMoveH);
    end
    else if FOwner.FSelMode = 'resize' then
    begin
      FOwner.FSelection.ResizeHandle(FOwner.FSelHandle, IX, IY, Shift);
      FOwner.FSelection.KeepAspect(FOwner.FSelHandle,
        FOwner.FBitmap.Width, FOwner.FBitmap.Height);
    end
    else
    begin
      FOwner.FSelection.SetRect(FOwner.FSelection.X1, FOwner.FSelection.Y1, IX, IY);
      FOwner.FSelection.KeepAspect(hhBR,
        FOwner.FBitmap.Width, FOwner.FBitmap.Height);
    end;
    FOwner.UpdateSelectionStatus(nil);
    NewR := FOwner.SelectionScreenRect;
    // Unieważnij OBA obszary osobno: UnionRect zwraca FALSE przy rozłącznych
    // prostokątach (szybki ruch myszy) i zostawia niezdefiniowany wynik → widma.
    FOwner.InvalidatePaintRect(OldR);
    FOwner.InvalidatePaintRect(NewR);
  end
  else
    FOwner.UpdateSelectionCursor;
end;

procedure TSelectionTool.MouseUp(Shift: TShiftState; X, Y: Integer);
var
  W, H: Integer;
  R, OldSelR: TRect;
  N: Integer;
begin
  if FMaskMoving then
  begin
    EndMaskMove;
    Exit;
  end;
  if not FOwner.FSelecting then Exit;

  // kawalek gotowy: dodanie do zaznaczenia albo odjecie
  if FOwner.FCombineActive then
  begin
    R := FOwner.CombineScreenRect;
    OldSelR := FOwner.SelectionScreenRect;
    FOwner.FCombineActive := False;
    FOwner.FSelecting := False;
    FOwner.FSelMode := 'new';
    FOwner.FSelection.CombineWithRect(FOwner.FCombineX1, FOwner.FCombineY1,
      FOwner.FCombineX2, FOwner.FCombineY2, FOwner.FCombineShape,
      FOwner.FBitmap.Width, FOwner.FBitmap.Height, FOwner.FSelActiveOp);
    FOwner.FSelUndoDepth := UndoPos;
    FOwner.InvalidatePaintRect(R);
    FOwner.InvalidatePaintRect(OldSelR);
    if FOwner.FSelection.Active then
      FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
    FOwner.UpdateStatusBar;
    FOwner.UpdateSelectionCursor;
    Exit;
  end;

  // Region — zakończenie przesuwania / skalowania: przeliczenie regionu.
  if (FOwner.FSelMode = 'lmove') or (FOwner.FSelMode = 'rscale') or
     (FOwner.FSelMode = 'node') then
  begin
    R := FOwner.SelectionScreenRect;
    if FOwner.FSelMode = 'lmove' then
      FOwner.FSelection.CommitRegionMove
    else if FOwner.FSelMode = 'node' then
      FOwner.FSelection.CommitNodeDrag(FOwner.FBitmap)
    else
      FOwner.FSelection.CommitRegionScale;
    FOwner.FSelecting := False;
    FOwner.FSelMode := 'new';
    FOwner.InvalidatePaintRect(R);
    FOwner.InvalidatePaintRect(FOwner.SelectionScreenRect);
    FOwner.UpdateStatusBar;
    Exit;
  end;

  // Lasso: puszczenie konczy odreczny odcinek, ale nie zamyka lassa (jak
  // w PhotoImpakcie). Wyjatek: petla odreczna puszczona przy punkcie
  // startowym (8 px na ekranie), ktora wczesniej sie od niego oddalila.
  if FOwner.FLassoDrawing then
  begin
    if FOwner.FLassoDragging and FOwner.LassoCloseHover then
    begin
      FOwner.FinishLassoDrawing;
      Exit;
    end;
    FOwner.FLassoDragging := False;
    N := Length(FOwner.FLassoPts);
    FOwner.FLassoCursor := FOwner.FLassoPts[N - 1];
    FOwner.FLassoCursorOn := True;
    FOwner.UpdateLassoHover;
    Exit;
  end;

  R := FOwner.SelectionScreenRect; // obszar do odświeżenia PRZED mutacją (Clear zeruje do -1)
  FOwner.FSelMode := 'new';
  FOwner.FSelecting := False;
  W := Round(FOwner.FSelection.W);
  H := Round(FOwner.FSelection.H);
  if (W > 2) and (H > 2) then
  begin
    FOwner.FSelection.Active := True;
    FOwner.FSelection.SetRect(FOwner.FSelection.X1, FOwner.FSelection.Y1,
      FOwner.FSelection.X2, FOwner.FSelection.Y2); // restart timer
    FOwner.UpdateStatusBar;
  end
  else
    FOwner.FSelection.Clear;
  FOwner.InvalidatePaintRect(R);
end;

{ TEraserTool }

constructor TEraserTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
  FMode := rmErase;
  FBrushSize := FOwner.FRetouchBrushSize;
  FStrokeActive := False;
  FStrokeMaskWork := nil;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
end;

destructor TEraserTool.Destroy;
begin
  FStrokeMaskWork.Free;
  inherited;
end;

procedure TEraserTool.Activate;
var
  P: TPoint;
begin
  if Prefs.BrushCursorMode = 1 then
  begin
    if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
    FOwner.PaintBox.Cursor := crCross;
    Exit;
  end;
  // Ukryj kursor systemowy - zamiast niego renderer rysuje kółko pędzla
  // (wzorzec Hollywood: przezroczysty okrąg zamiast wskaźnika myszy).
  FOwner.FBrushCursorOn := False;
  FOwner.PaintBox.Cursor := crNone;
  // Kółko od razu w bieżącej pozycji kursora (jeśli jest nad obrazem), żeby
  // nie było okna bez wskaźnika do pierwszego MouseMove.
  if (FOwner.FBitmap.Width > 0) and (FOwner.FBitmap.Height > 0) then
  begin
    P := FOwner.PaintBox.ScreenToClient(Mouse.CursorPos);
    if (P.X >= 0) and (P.Y >= 0) and
       (P.X < FOwner.PaintBox.Width) and (P.Y < FOwner.PaintBox.Height) then
      FOwner.UpdateBrushCursor(P.X, P.Y);
  end;
end;

procedure TEraserTool.Deactivate;
begin
  if FStrokeActive then CommitStroke;
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TEraserTool.GetOptionsPanel: TWinControl;
begin
  // Panel opcji mieszka w .dfm (frmToolsDlg) - narzędzie nie ma własnego tree.
  Result := nil;
end;

procedure TEraserTool.CommitStroke;
var
  RRect: TRect;
begin
  FStrokeActive := False;
  if FStrokeMaskWork <> nil then
  begin
    FOwner.RestoreOutsideSelectionMaskRect(FStrokeMaskWork, FOwner.FAlphaMask,
      FStrokeDirtyRect);
    FOwner.FAlphaMask.Free;
    FOwner.FAlphaMask := FStrokeMaskWork;
    FStrokeMaskWork := nil;
  end;
  // Wzorzec Hollywood: wymazanie pojawia się po puszczeniu przycisku - cały
  // stroke unieważniany raz, zamiast repaintu w pętli MouseMove.
  RRect := FStrokeDirtyRect;
  if (RRect.Right > RRect.Left) and (RRect.Bottom > RRect.Top) then
    FOwner.InvalidatePaintRect(Rect(
      Round(RRect.Left * FOwner.FZoomFactor) - 2,
      Round(RRect.Top * FOwner.FZoomFactor) - 2,
      Round(RRect.Right * FOwner.FZoomFactor) + 2,
      Round(RRect.Bottom * FOwner.FZoomFactor) + 2));
  FOwner.FDirty := True;
  FOwner.UpdateCaption;
end;

procedure TEraserTool.Stamp(Cx, Cy: Integer);
var
  W, H, R2, Dx, Dy, X, Y: Integer;
  Mask: TBitmap;
  P: PByte;
  V: Byte;
begin
  Mask := FStrokeMaskWork;
  if Mask = nil then Mask := FOwner.FAlphaMask;
  if Mask = nil then Exit;
  W := Mask.Width;
  H := Mask.Height;
  R2 := Max(1, FBrushSize div 2);
  if FMode = rmErase then
    V := 0
  else
    V := 255;
  // Mazanie rozszerza obszar oznaczony do rysowania szachownicy
  // (FAlphaDirtyRect); przywracanie nie zwęża rectu - zostaje konserwatywnie
  // (zero kosztu renderowania, gdy w rectu nie ma już mask=0).
  if FMode = rmErase then
  begin
    with FOwner.FAlphaDirtyRect do
    begin
      if (Right <= Left) or (Bottom <= Top) then
      begin
        Left := Cx - R2;
        Top := Cy - R2;
        Right := Cx + R2 + 1;
        Bottom := Cy + R2 + 1;
      end
      else
      begin
        if Cx - R2 < Left then Left := Cx - R2;
        if Cy - R2 < Top then Top := Cy - R2;
        if Cx + R2 + 1 > Right then Right := Cx + R2 + 1;
        if Cy + R2 + 1 > Bottom then Bottom := Cy + R2 + 1;
      end;
    end;
  end;
  // Unia rectów pędzla danego stroke'u - obszar invalidowany przy commicie.
  if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
    FStrokeDirtyRect := Rect(Cx - R2, Cy - R2, Cx + R2 + 1, Cy + R2 + 1)
  else
    with FStrokeDirtyRect do
    begin
      if Cx - R2 < Left then Left := Cx - R2;
      if Cy - R2 < Top then Top := Cy - R2;
      if Cx + R2 + 1 > Right then Right := Cx + R2 + 1;
      if Cy + R2 + 1 > Bottom then Bottom := Cy + R2 + 1;
    end;
  for Dy := -R2 to R2 do
  begin
    Y := Cy + Dy;
    if (Y < 0) or (Y >= H) then Continue;
    P := Mask.ScanLine[Y];
    for Dx := -R2 to R2 do
    begin
      if (Dx * Dx + Dy * Dy) > R2 * R2 then Continue;
      X := Cx + Dx;
      if (X < 0) or (X >= W) then Continue;
      P[X] := V;
    end;
  end;
end;

procedure TEraserTool.DrawSegment(X1, Y1, X2, Y2: Integer);
var
  R, N, I: Integer;
  Dist: Double;
begin
  R := Max(1, FBrushSize div 2);
  Dist := Hypot(X2 - X1, Y2 - Y1);
  N := Round(Dist / R);
  if N = 0 then
    Stamp(X1, Y1)
  else
    for I := 0 to N do
      Stamp(Round(X1 + (X2 - X1) * I / N), Round(Y1 + (Y2 - Y1) * I / N));
end;

procedure TEraserTool.MouseDown(Shift: TShiftState; X, Y: Integer);
begin
  if FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  // maska alfa powstaje przy pierwszym uzyciu Gumki
  if (FOwner.FAlphaMask = nil) or
     (FOwner.FAlphaMask.Width <> FOwner.FBitmap.Width) or
     (FOwner.FAlphaMask.Height <> FOwner.FBitmap.Height) then
    FOwner.EnsureAlphaMask;
  if FOwner.FAlphaMask = nil then Exit;
  FStrokeActive := True;
  FBrushSize := FOwner.FRetouchBrushSize;
  if FOwner.FPanelErase then
    FMode := rmErase
  else
    FMode := rmRestore;
  // Jeden stroke = jedno undo (bitmapa + maska alfa + maska ochronna, UndoPushMasked).
  UndoPushMasked(FOwner.FBitmap, FOwner.FAlphaMask, FOwner.FProtMask, T('Eraser'));
  FOwner.UpdateUndoStatus;
  // Robocza kopia maski: stemplujemy do niej, a renderer pokazuje ją dopiero
  // po MouseUp. Dzięki temu podczas ruchu nie ma odświeżania wymazywania -
  // tylko kółko pędzla podąża za kursorem (wzorzec Hollywood).
  FStrokeMaskWork := TBitmap.Create;
  FStrokeMaskWork.Assign(FOwner.FAlphaMask);
  FStrokeMaskWork.PixelFormat := pf8bit;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
  FPrevX := Round(X / FOwner.FZoomFactor);
  FPrevY := Round(Y / FOwner.FZoomFactor);
  Stamp(FPrevX, FPrevY);
  FOwner.UpdateBrushCursor(X, Y);
end;

procedure TEraserTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
begin
  // Kółko pędzla podąża za kursorem zawsze, gdy narzędzie aktywne - nawet bez
  // pociągnięcia (repaint tylko rectu pierścienia, nie ścieżki wymazywania).
  FOwner.UpdateBrushCursor(X, Y);
  if not FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  DrawSegment(FPrevX, FPrevY, Cx, Cy);
  FPrevX := Cx;
  FPrevY := Cy;
end;

procedure TEraserTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FStrokeActive then Exit;
  CommitStroke;
end;

{ TProtectTool }

constructor TProtectTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
  FBrushSize := FOwner.FRetouchBrushSize;
  FStrokeActive := False;
  FStrokeMaskWork := nil;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
end;

destructor TProtectTool.Destroy;
begin
  FStrokeMaskWork.Free;
  inherited;
end;

procedure TProtectTool.Activate;
var
  P: TPoint;
begin
  if Prefs.BrushCursorMode = 1 then
  begin
    if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
    FOwner.PaintBox.Cursor := crCross;
    Exit;
  end;
  FOwner.FBrushCursorOn := False;
  FOwner.PaintBox.Cursor := crNone;
  if (FOwner.FBitmap.Width > 0) and (FOwner.FBitmap.Height > 0) then
  begin
    P := FOwner.PaintBox.ScreenToClient(Mouse.CursorPos);
    if (P.X >= 0) and (P.Y >= 0) and
       (P.X < FOwner.PaintBox.Width) and (P.Y < FOwner.PaintBox.Height) then
      FOwner.UpdateBrushCursor(P.X, P.Y);
  end;
end;

procedure TProtectTool.Deactivate;
begin
  if FStrokeActive then CommitStroke;
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TProtectTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

procedure TProtectTool.CommitStroke;
var
  RRect: TRect;
begin
  FStrokeActive := False;
  if FStrokeMaskWork <> nil then
  begin
    FOwner.FProtMask.Free;
    FOwner.FProtMask := FStrokeMaskWork;
    FStrokeMaskWork := nil;
    FOwner.RecalcProtCoverCount;
    // podglad maski wlaczony, jak po Chron zaznaczenie - bez tego pociagniecie
    // dzialalo, ale nie zostawialo kreskowania na obrazie
    // (cale odrysowanie, gdy podglad byl wylaczony: wczesniejsze slady tez)
    if not FOwner.FShowProtMask then
    begin
      FOwner.FShowProtMask := True;
      FOwner.PaintBox.Invalidate;
    end;
  end;
  RRect := FStrokeDirtyRect;
  if (RRect.Right > RRect.Left) and (RRect.Bottom > RRect.Top) then
    FOwner.InvalidatePaintRect(Rect(
      Round(RRect.Left * FOwner.FZoomFactor) - 2,
      Round(RRect.Top * FOwner.FZoomFactor) - 2,
      Round(RRect.Right * FOwner.FZoomFactor) + 2,
      Round(RRect.Bottom * FOwner.FZoomFactor) + 2));
  FOwner.FDirty := True;
  FOwner.UpdateCaption;
end;

procedure TProtectTool.Stamp(Cx, Cy: Integer);
var
  W, H, R2, Dx, Dy, X, Y: Integer;
  Mask: TBitmap;
  P: PByte;
  V: Byte;
begin
  Mask := FStrokeMaskWork;
  if Mask = nil then Mask := FOwner.FProtMask;
  if Mask = nil then Exit;
  W := Mask.Width;
  H := Mask.Height;
  R2 := Max(1, FBrushSize div 2);
  if FOwner.FProtectCover then
    V := 255
  else
    V := 0;
  if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
    FStrokeDirtyRect := Rect(Cx - R2, Cy - R2, Cx + R2 + 1, Cy + R2 + 1)
  else
    with FStrokeDirtyRect do
    begin
      if Cx - R2 < Left then Left := Cx - R2;
      if Cy - R2 < Top then Top := Cy - R2;
      if Cx + R2 + 1 > Right then Right := Cx + R2 + 1;
      if Cy + R2 + 1 > Bottom then Bottom := Cy + R2 + 1;
    end;
  for Dy := -R2 to R2 do
  begin
    Y := Cy + Dy;
    if (Y < 0) or (Y >= H) then Continue;
    P := Mask.ScanLine[Y];
    for Dx := -R2 to R2 do
    begin
      if (Dx * Dx + Dy * Dy) > R2 * R2 then Continue;
      X := Cx + Dx;
      if (X < 0) or (X >= W) then Continue;
      P[X] := V;
    end;
  end;
end;

procedure TProtectTool.DrawSegment(X1, Y1, X2, Y2: Integer);
var
  R, N, I: Integer;
  Dist: Double;
begin
  R := Max(1, FBrushSize div 2);
  Dist := Hypot(X2 - X1, Y2 - Y1);
  N := Round(Dist / R);
  if N = 0 then
    Stamp(X1, Y1)
  else
    for I := 0 to N do
      Stamp(Round(X1 + (X2 - X1) * I / N), Round(Y1 + (Y2 - Y1) * I / N));
end;

procedure TProtectTool.MouseDown(Shift: TShiftState; X, Y: Integer);
begin
  if FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  if (FOwner.FProtMask = nil) or
     (FOwner.FProtMask.Width <> FOwner.FBitmap.Width) or
     (FOwner.FProtMask.Height <> FOwner.FBitmap.Height) then
    FOwner.EnsureProtMask;
  if FOwner.FProtMask = nil then Exit;
  FStrokeActive := True;
  FBrushSize := FOwner.FRetouchBrushSize;
  UndoPushMasked(FOwner.FBitmap, FOwner.FAlphaMask, FOwner.FProtMask, T('Protection mask'));
  FOwner.UpdateUndoStatus;
  FStrokeMaskWork := TBitmap.Create;
  FStrokeMaskWork.Assign(FOwner.FProtMask);
  FStrokeMaskWork.PixelFormat := pf8bit;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
  FPrevX := Round(X / FOwner.FZoomFactor);
  FPrevY := Round(Y / FOwner.FZoomFactor);
  Stamp(FPrevX, FPrevY);
  FOwner.UpdateBrushCursor(X, Y);
end;

procedure TProtectTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
begin
  FOwner.UpdateBrushCursor(X, Y);
  if not FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  DrawSegment(FPrevX, FPrevY, Cx, Cy);
  FPrevX := Cx;
  FPrevY := Cy;
end;

procedure TProtectTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FStrokeActive then Exit;
  CommitStroke;
end;

{ TObjectRemoveTool }

constructor TObjectRemoveTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TObjectRemoveTool.Activate;
var
  P: TPoint;
begin
  if Prefs.BrushCursorMode = 1 then
  begin
    if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
    FOwner.PaintBox.Cursor := crCross;
    Exit;
  end;
  FOwner.FBrushCursorOn := False;
  FOwner.PaintBox.Cursor := crNone;
  if (FOwner.FBitmap.Width > 0) and (FOwner.FBitmap.Height > 0) then
  begin
    P := FOwner.PaintBox.ScreenToClient(Mouse.CursorPos);
    if (P.X >= 0) and (P.Y >= 0) and
       (P.X < FOwner.PaintBox.Width) and (P.Y < FOwner.PaintBox.Height) then
      FOwner.UpdateBrushCursor(P.X, P.Y);
  end;
end;

procedure TObjectRemoveTool.Deactivate;
begin
  FStrokeActive := False;
  FOwner.ClearObjMask;
  FOwner.DropShadow;
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

procedure TObjectRemoveTool.Stamp(Cx, Cy: Integer);
var
  R, R2, Y, X, X1, Y1, X2, Y2: Integer;
  Val: Byte;
begin
  R := Max(1, FBrushSize div 2);
  R2 := R * R;
  X1 := Max(0, Cx - R);
  Y1 := Max(0, Cy - R);
  X2 := Min(FOwner.FObjMaskW - 1, Cx + R);
  Y2 := Min(FOwner.FObjMaskH - 1, Cy + R);
  if (X2 < X1) or (Y2 < Y1) then Exit;   // pedzel w calosci poza obrazem
  if FErasing then
    Val := 0
  else
    Val := 1;

  for Y := Y1 to Y2 do
    for X := X1 to X2 do
      if (X - Cx) * (X - Cx) + (Y - Cy) * (Y - Cy) <= R2 then
        FOwner.FObjMask[Y * FOwner.FObjMaskW + X] := Val;

  if not FErasing then
  begin
    FOwner.FObjMaskHasPixels := True;
    if FOwner.FObjMaskRect.Right <= FOwner.FObjMaskRect.Left then
      FOwner.FObjMaskRect := Rect(X1, Y1, X2 + 1, Y2 + 1)
    else
    begin
      if X1 < FOwner.FObjMaskRect.Left then FOwner.FObjMaskRect.Left := X1;
      if Y1 < FOwner.FObjMaskRect.Top then FOwner.FObjMaskRect.Top := Y1;
      if X2 + 1 > FOwner.FObjMaskRect.Right then FOwner.FObjMaskRect.Right := X2 + 1;
      if Y2 + 1 > FOwner.FObjMaskRect.Bottom then FOwner.FObjMaskRect.Bottom := Y2 + 1;
    end;
  end;

  FOwner.InvalidatePaintRect(Rect(
    Round((X1 - 2) * FOwner.FZoomFactor) - 3,
    Round((Y1 - 2) * FOwner.FZoomFactor) - 3,
    Round((X2 + 3) * FOwner.FZoomFactor) + 3,
    Round((Y2 + 3) * FOwner.FZoomFactor) + 3));
end;

procedure TObjectRemoveTool.DrawSegment(X1, Y1, X2, Y2: Integer);
var
  R, N, I: Integer;
  Dist: Double;
begin
  R := Max(1, FBrushSize div 4);
  Dist := Hypot(X2 - X1, Y2 - Y1);
  N := Round(Dist / R);
  if N = 0 then
    Stamp(X1, Y1)
  else
    for I := 0 to N do
      Stamp(Round(X1 + (X2 - X1) * I / N), Round(Y1 + (Y2 - Y1) * I / N));
end;

procedure TObjectRemoveTool.MouseDown(Shift: TShiftState; X, Y: Integer);
begin
  if FStrokeActive or FOwner.FObjRemoving then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  if FOwner.FActiveToolKind = tkShadowRemove then
  begin
    if FOwner.ShadowStale then
      FOwner.ClearObjMask;   // po innej poprawce to juz nastepny cien
    if FOwner.FShadowTimer <> nil then
      FOwner.FShadowTimer.Enabled := False;   // malowania nic nie przerywa
    FOwner.PaintBox.Invalidate;   // zamalowanie znow widoczne
  end;
  FOwner.EnsureObjMask;
  FStrokeActive := True;
  FErasing := ssRight in Shift;
  FBrushSize := FOwner.FRetouchBrushSize;
  FPrevX := Round(X / FOwner.FZoomFactor);
  FPrevY := Round(Y / FOwner.FZoomFactor);
  Stamp(FPrevX, FPrevY);
  FOwner.UpdateBrushCursor(X, Y);
end;

procedure TObjectRemoveTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
begin
  FOwner.UpdateBrushCursor(X, Y);
  // przycisk puszczony poza obrazem (prawy nie ma przechwycenia myszy)
  if FStrokeActive and (Shift * [ssLeft, ssRight] = []) then
    MouseUp(Shift, X, Y);
  if not FStrokeActive then Exit;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  DrawSegment(FPrevX, FPrevY, Cx, Cy);
  FPrevX := Cx;
  FPrevY := Cy;
end;

procedure TObjectRemoveTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FStrokeActive then Exit;
  FStrokeActive := False;
  if FOwner.FActiveToolKind = tkShadowRemove then
    FOwner.ShadowMarksChanged;
end;

function TObjectRemoveTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

{ TShadowSampleTool }

constructor TShadowSampleTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TShadowSampleTool.Activate;
begin
  if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crCross;
end;

procedure TShadowSampleTool.Deactivate;
begin
  FPressed := False;
  FOwner.ClearShadowSamples;
  FOwner.DropShadow;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TShadowSampleTool.ImagePoint(X, Y: Integer): TPoint;
begin
  Result.X := EnsureRange(Trunc(X / FOwner.FZoomFactor), 0, FOwner.FBitmap.Width - 1);
  Result.Y := EnsureRange(Trunc(Y / FOwner.FZoomFactor), 0, FOwner.FBitmap.Height - 1);
end;

// Znika cala para, zeby reszta nie zamienila sie miejscami.
procedure TShadowSampleTool.RemoveNearest(X, Y: Integer);
const
  cGrab = 12;   // piksele widoku
var
  Best, D, T, L2, AX, AY, BX, BY: Double;
  I, Hit: Integer;
  OnLine: Boolean;
begin
  Best := cGrab;
  Hit := -1;
  OnLine := False;
  for I := 0 to High(FOwner.FShadowPts) do
  begin
    D := Hypot((FOwner.FShadowPts[I].X + 0.5) * FOwner.FZoomFactor - X,
      (FOwner.FShadowPts[I].Y + 0.5) * FOwner.FZoomFactor - Y);
    if D <= Best then
    begin
      Best := D;
      Hit := I;
    end;
  end;
  for I := 0 to Length(FOwner.FShadowLines) div 2 - 1 do
  begin
    AX := (FOwner.FShadowLines[I * 2].X + 0.5) * FOwner.FZoomFactor;
    AY := (FOwner.FShadowLines[I * 2].Y + 0.5) * FOwner.FZoomFactor;
    BX := (FOwner.FShadowLines[I * 2 + 1].X + 0.5) * FOwner.FZoomFactor;
    BY := (FOwner.FShadowLines[I * 2 + 1].Y + 0.5) * FOwner.FZoomFactor;
    L2 := Sqr(BX - AX) + Sqr(BY - AY);
    T := 0;
    if L2 > 0 then
      T := EnsureRange(((X - AX) * (BX - AX) + (Y - AY) * (BY - AY)) / L2, 0.0, 1.0);
    D := Hypot(AX + T * (BX - AX) - X, AY + T * (BY - AY) - Y);
    if D < Best then
    begin
      Best := D;
      Hit := I;
      OnLine := True;
    end;
  end;
  if Hit < 0 then Exit;
  if OnLine then
    Delete(FOwner.FShadowLines, Hit * 2, 2)
  else
    Delete(FOwner.FShadowPts, Hit div 2 * 2, 2);
  FOwner.ShadowMarksChanged;
end;

procedure TShadowSampleTool.MouseDown(Shift: TShiftState; X, Y: Integer);
begin
  if FPressed or FOwner.FObjRemoving then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  // obraz ma inna wielkosc niz przy zaznaczaniu (cofniete kadrowanie) albo
  // zmienila go juz inna poprawka
  if FOwner.ShadowStale or (FOwner.FShadowPtsW <> FOwner.FBitmap.Width) or
     (FOwner.FShadowPtsH <> FOwner.FBitmap.Height) then
    FOwner.ClearShadowSamples;
  FOwner.FShadowPtsW := FOwner.FBitmap.Width;
  FOwner.FShadowPtsH := FOwner.FBitmap.Height;
  if ssRight in Shift then
  begin
    RemoveNearest(X, Y);
    Exit;
  end;
  FPressed := True;
  FStartX := X;
  FStartY := Y;
end;

procedure TShadowSampleTool.MouseMove(Shift: TShiftState; X, Y: Integer);
const
  cDragStart = 6;   // mniejszy ruch to jeszcze klikniecie
begin
  if not FPressed then Exit;
  if not FOwner.FShadowDrag then
  begin
    if Hypot(X - FStartX, Y - FStartY) < cDragStart then Exit;
    FOwner.FShadowDrag := True;
    FOwner.FShadowLines := FOwner.FShadowLines +
      [ImagePoint(FStartX, FStartY), ImagePoint(X, Y)];
  end
  else
    FOwner.FShadowLines[High(FOwner.FShadowLines)] := ImagePoint(X, Y);
  FOwner.PaintBox.Invalidate;
end;

procedure TShadowSampleTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FPressed then Exit;
  FPressed := False;
  if not FOwner.FShadowDrag then
    FOwner.FShadowPts := FOwner.FShadowPts + [ImagePoint(FStartX, FStartY)];
  FOwner.FShadowDrag := False;
  FOwner.ShadowMarksChanged;
end;

function TShadowSampleTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

// Maksymalny skok jasności (poziomy 0..255) jednego stempla pędzla jasności
// (dodge/burn). Ogranicza efekt nawet przy Siła=100, żeby jeden ruch nie
// wybielał/nie zacieniał całego obszaru; budowa efektu przez wielokrotne
// przeciągnięcia + akumulacja.
const
  cRetouchMaxStep = 30;

{ TBrushTool }

constructor TBrushTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
  FBrushSize := FOwner.FRetouchBrushSize;
  FStrokeActive := False;
  FStrokeBmpWork := nil;
  FStrokeSrc := nil;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
end;

destructor TBrushTool.Destroy;
begin
  FStrokeBmpWork.Free;
  FStrokeSrc.Free;
  inherited;
end;

procedure TBrushTool.Activate;
begin
  if Prefs.BrushCursorMode = 1 then
  begin
    if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
    FOwner.PaintBox.Cursor := crCross;
    Exit;
  end;
  // Kursor kółka jak w gumce: renderer rysuje okrąg pędzla zamiast kursora.
  FOwner.FBrushCursorOn := False;
  FOwner.PaintBox.Cursor := crNone;
end;

procedure TBrushTool.Deactivate;
begin
  // Niewykończony stroke (zmiana narzędzia w trakcie przeciągania) commit.
  if FStrokeActive then CommitStroke;
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TBrushTool.GetOptionsPanel: TWinControl;
begin
  // Opcje narzędzi mieszają w panelu frmToolsDlg - narzędzie nie ma własnego tree.
  Result := nil;
end;

procedure TBrushTool.StampDisk(Cx, Cy: Integer);
var
  W, H, R2, Dx, Dy, X, Y: Integer;
  Bmp: TBitmap;
begin
  Bmp := FStrokeBmpWork;
  if Bmp = nil then Exit;
  W := Bmp.Width;
  H := Bmp.Height;
  R2 := FOwner.RetouchEffectiveRadius;
  // Unia rectów pędzla danego stroke'u - obszar invalidowany przy commicie.
  if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
    FStrokeDirtyRect := Rect(Cx - R2, Cy - R2, Cx + R2 + 1, Cy + R2 + 1)
  else
    with FStrokeDirtyRect do
    begin
      if Cx - R2 < Left then Left := Cx - R2;
      if Cy - R2 < Top then Top := Cy - R2;
      if Cx + R2 + 1 > Right then Right := Cx + R2 + 1;
      if Cy + R2 + 1 > Bottom then Bottom := Cy + R2 + 1;
    end;
  for Dy := -R2 to R2 do
  begin
    Y := Cy + Dy;
    if (Y < 0) or (Y >= H) then Continue;
    for Dx := -R2 to R2 do
    begin
      if (Dx * Dx + Dy * Dy) > R2 * R2 then Continue;
      X := Cx + Dx;
      if (X < 0) or (X >= W) then Continue;
      ApplyPixel(Bmp, X, Y);
    end;
  end;
end;

procedure TBrushTool.DrawSegment(X1, Y1, X2, Y2: Integer);
var
  R, N, I: Integer;
  Dist: Double;
begin
  // Krok = faktycznie malowany promień, inaczej przy małej sile stemple byłyby
  // rozstawione szerzej niż ich średnica i ślad rozpadłby się na kropki.
  R := FOwner.RetouchEffectiveRadius;
  Dist := Hypot(X2 - X1, Y2 - Y1);
  N := Round(Dist / R);
  if N = 0 then
    StampDisk(X1, Y1)
  else
    for I := 0 to N do
      StampDisk(Round(X1 + (X2 - X1) * I / N), Round(Y1 + (Y2 - Y1) * I / N));
end;

// Nazwa pedzla do historii Cofnij - te same klucze co lista narzedzi
// w Retuszu (frmToolsDlg.FillTools, FamilyFromState).
function BrushModeName(M: TBrushMode): string;
begin
  case M of
    bmClone:           Result := T('Clone brush');
    bmHeal:            Result := T('Blemish removal');
    bmDodge, bmBurn:   Result := T('Brightness brush');
    bmSharpen, bmBlur: Result := T('Focus brush');
    bmColorReplace:    Result := T('Colour replacement brush');
    bmSaturate, bmDesaturate: Result := T('Saturation brush');
    bmWarm, bmCool:    Result := T('Temperature brush');
  else
    Result := T('Paint brush');
  end;
end;

procedure TBrushTool.MouseDown(Shift: TShiftState; X, Y: Integer);
begin
  if FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  FStrokeActive := True;
  FBrushSize := FOwner.FRetouchBrushSize;
  // Jeden stroke = jedno undo (tylko bitmapa RGB; maska alfa bez zmian).
  UndoPush(FOwner.FBitmap, BrushModeName(FOwner.FBrushMode));
  FOwner.UpdateUndoStatus;
  FStrokeBmpWork := TBitmap.Create;
  FStrokeBmpWork.Assign(FOwner.FBitmap);
  FStrokeBmpWork.PixelFormat := pf24bit;
  FStrokeSrc := TBitmap.Create;
  FStrokeSrc.Assign(FOwner.FBitmap);
  FStrokeSrc.PixelFormat := pf24bit;
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
  FPrevX := Round(X / FOwner.FZoomFactor);
  FPrevY := Round(Y / FOwner.FZoomFactor);
  StampDisk(FPrevX, FPrevY);
  FOwner.UpdateBrushCursor(X, Y);
end;

procedure TBrushTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
begin
  FOwner.UpdateBrushCursor(X, Y);
  if not FStrokeActive then Exit;
  // przycisk puszczony poza obrazem (prawy nie ma przechwycenia myszy)
  if FStrokeRight and not (ssRight in Shift) then
  begin
    CommitStroke;
    Exit;
  end;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  DrawSegment(FPrevX, FPrevY, Cx, Cy);
  FPrevX := Cx;
  FPrevY := Cy;
end;

procedure TBrushTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FStrokeActive then Exit;
  // puszczony inny przycisk niz ten, ktorym sie maluje
  if (FStrokeRight and (ssRight in Shift)) or
     (not FStrokeRight and (ssLeft in Shift)) then Exit;
  CommitStroke;
end;

procedure TBrushTool.CommitStroke;
var
  RRect: TRect;
begin
  FStrokeActive := False;
  if FStrokeBmpWork <> nil then
  begin
    FOwner.RestoreOutsideSelectionRect(FStrokeBmpWork, FStrokeSrc, FStrokeDirtyRect);
    FOwner.FBitmap.Free;
    FOwner.FBitmap := FStrokeBmpWork;
    FStrokeBmpWork := nil;
  end;
  FStrokeSrc.Free;
  FStrokeSrc := nil;
  // Stroke unieważniany raz po puszczeniu przycisku (wzorzec Hollywood).
  RRect := FStrokeDirtyRect;
  if (RRect.Right > RRect.Left) and (RRect.Bottom > RRect.Top) then
    FOwner.InvalidatePaintRect(Rect(
      Round(RRect.Left * FOwner.FZoomFactor) - 2,
      Round(RRect.Top * FOwner.FZoomFactor) - 2,
      Round(RRect.Right * FOwner.FZoomFactor) + 2,
      Round(RRect.Bottom * FOwner.FZoomFactor) + 2));
  // Nowa bitmapa = nowy uchwyt -> cache próbki zoomu nieaktualny.
  FOwner.InvalidatePreviewCache;
  FOwner.FDirty := True;
  FOwner.UpdateCaption;
end;

{ TFloodFillTool }

constructor TFloodFillTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
end;

procedure TFloodFillTool.Activate;
begin
  FOwner.PaintBox.Cursor := crCross;
end;

procedure TFloodFillTool.Deactivate;
begin
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TFloodFillTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

procedure TFloodFillTool.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
end;

procedure TFloodFillTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
end;

procedure TFloodFillTool.FloodFill(Bmp: TBitmap; SX, SY, SR, SG, SB, Tol: Integer;
  TargetR, TargetG, TargetB: Byte; var R: TRect);
// Wypelnianie odcinkami poziomymi (scanline): na stosie lezy jeden punkt na
// ciagly odcinek pasujacych pikseli, a nie kazdy piksel, wiec stos rosnie
// tylko tyle, ile trzeba. Visited to bit na piksel. Wczesniej Visited (bajt na
// piksel) i Stack (4 bajty na piksel) brane z gory dla calego obrazu - przy
// 12000 x 8000 ok. 480 MB naraz, w wersji 32-bitowej brak pamieci (przeglad
// Neona, 2026-12-13).
var
  W, H, Y, X, L, Rt, XX, NY, Pass, SP, Cur: Integer;
  Rows: array of PRGBTripleArray;
  ProtRows: array of PByte;
  Visited: array of Byte;
  Stack: array of Integer;
  InRun, HasProt, HasSel, UseFeatherRect: Boolean;
  EffR: TRect;
  MinX, MinY, MaxX, MaxY: Integer;

  function IsVisited(AX, AY: Integer): Boolean;
  var
    I: Integer;
  begin
    I := AY * W + AX;
    Result := Visited[I shr 3] and (1 shl (I and 7)) <> 0;
  end;

  procedure MarkVisited(AX, AY: Integer);
  var
    I: Integer;
  begin
    I := AY * W + AX;
    Visited[I shr 3] := Byte(Visited[I shr 3] or (1 shl (I and 7)));
  end;

  function AllowedAt(AX, AY: Integer): Boolean;
  begin
    if HasProt and (ProtRows[AY][AX] <> 0) then
      Exit(False);
    if HasSel then
    begin
      if UseFeatherRect then
      begin
        if (AX < EffR.Left) or (AX > EffR.Right) or
           (AY < EffR.Top) or (AY > EffR.Bottom) then
          Exit(False);
      end
      else if not FOwner.FSelection.Contains(AX + 0.5, AY + 0.5) then
        Exit(False);
    end;
    Result := True;
  end;

  // Piksel pasuje (lezy w regionie), gdy nie byl jeszcze odwiedzony, a wszystkie
  // kanaly mieszcza sie w tolerancji wzgledem ziarna (SR/SG/SB).
  function Fits(AX, AY: Integer): Boolean;
  begin
    Result := (not IsVisited(AX, AY)) and
      AllowedAt(AX, AY) and
      (Abs(Rows[AY][AX].R - SR) <= Tol) and
      (Abs(Rows[AY][AX].G - SG) <= Tol) and
      (Abs(Rows[AY][AX].B - SB) <= Tol);
  end;

  procedure Push(AValue: Integer);
  begin
    if SP = Length(Stack) then
      SetLength(Stack, Max(1024, Length(Stack) * 2));
    Stack[SP] := AValue;
    Inc(SP);
  end;

begin
  R := Rect(0, 0, 0, 0);
  if Bmp = nil then Exit;
  W := Bmp.Width;
  H := Bmp.Height;
  if (W = 0) or (H = 0) then Exit;

  HasProt := (FOwner.FProtCoverCount > 0) and (FOwner.FProtMask <> nil) and
    (FOwner.FProtMask.Width = W) and (FOwner.FProtMask.Height = H);
  HasSel := FOwner.FSelection.IsValid;
  UseFeatherRect := HasSel and ((FOwner.FSelection.Feather > 0) or
    FOwner.FSelection.HasSoftRegion);
  if UseFeatherRect then
    EffR := FOwner.FSelection.EffectRect(W, H)
  else
    EffR := Rect(0, 0, W - 1, H - 1);

  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bmp.ScanLine[Y];
  if HasProt then
  begin
    SetLength(ProtRows, H);
    for Y := 0 to H - 1 do
      ProtRows[Y] := FOwner.FProtMask.ScanLine[Y];
  end;

  if not AllowedAt(SX, SY) then Exit;

  SetLength(Visited, (Int64(W) * H + 7) shr 3);   // zerowane przez SetLength
  SP := 0;
  MinX := SX;
  MinY := SY;
  MaxX := SX;
  MaxY := SY;

  // ziarno zawsze czescia regionu (pasuje samo do siebie)
  Push(SY * W + SX);
  while SP > 0 do
  begin
    Dec(SP);
    Cur := Stack[SP];
    X := Cur mod W;
    Y := Cur div W;
    if not Fits(X, Y) then Continue;

    // caly ciagly odcinek w wierszu Y
    L := X;
    while (L > 0) and Fits(L - 1, Y) do
      Dec(L);
    Rt := X;
    while (Rt < W - 1) and Fits(Rt + 1, Y) do
      Inc(Rt);
    for XX := L to Rt do
    begin
      MarkVisited(XX, Y);
      Rows[Y][XX].R := TargetR;
      Rows[Y][XX].G := TargetG;
      Rows[Y][XX].B := TargetB;
    end;
    if L < MinX then MinX := L;
    if Rt > MaxX then MaxX := Rt;
    if Y < MinY then MinY := Y;
    if Y > MaxY then MaxY := Y;

    // wiersz wyzej i nizej: jeden punkt na kazdy ciagly kawalek pasujacych
    for Pass := 0 to 1 do
    begin
      NY := Y - 1 + Pass * 2;
      if (NY < 0) or (NY >= H) then Continue;
      InRun := False;
      for XX := L to Rt do
        if Fits(XX, NY) then
        begin
          if not InRun then
            Push(NY * W + XX);
          InRun := True;
        end
        else
          InRun := False;
    end;
  end;

  R := Rect(MinX, MinY, MaxX + 1, MaxY + 1);
end;

procedure TFloodFillTool.MouseDown(Shift: TShiftState; X, Y: Integer);
var
  IX, IY: Integer;
  SeedCl, TargetCl: COLORREF;
  SR, SG, SB, TR, TG, TB: Byte;
  R, EffR: TRect;
  Tol: Integer;
  MP: PByte;
  Backup: TBitmap;
begin
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  IX := Floor(X / FOwner.FZoomFactor);  // piksel pod kursorem, nie najblizszy rog
  IY := Floor(Y / FOwner.FZoomFactor);
  if IX < 0 then IX := 0;
  if IY < 0 then IY := 0;
  if IX >= FOwner.FBitmap.Width then IX := FOwner.FBitmap.Width - 1;
  if IY >= FOwner.FBitmap.Height then IY := FOwner.FBitmap.Height - 1;

  // Klikniecie w piksel chroniony albo poza zaznaczeniem: bez wpisu w Cofnij.
  if (FOwner.FProtCoverCount > 0) and (FOwner.FProtMask <> nil) and
     (FOwner.FProtMask.Width = FOwner.FBitmap.Width) and
     (FOwner.FProtMask.Height = FOwner.FBitmap.Height) then
  begin
    MP := FOwner.FProtMask.ScanLine[IY];
    if MP[IX] <> 0 then Exit;
  end;
  if FOwner.FSelection.IsValid then
  begin
    if (FOwner.FSelection.Feather > 0) or FOwner.FSelection.HasSoftRegion then
    begin
      EffR := FOwner.FSelection.EffectRect(FOwner.FBitmap.Width, FOwner.FBitmap.Height);
      if (IX < EffR.Left) or (IX > EffR.Right) or
         (IY < EffR.Top) or (IY > EffR.Bottom) then
        Exit;
    end
    else if not FOwner.FSelection.Contains(IX + 0.5, IY + 0.5) then
      Exit;
  end;

  // Próbka ziarna format-niezależna (Canvas.Pixels) - bez zmiany PixelFormat.
  SeedCl := ColorToRGB(FOwner.FBitmap.Canvas.Pixels[IX, IY]);
  SR := SeedCl and $FF;
  SG := (SeedCl shr 8) and $FF;
  SB := (SeedCl shr 16) and $FF;

  TargetCl := ColorToRGB(FOwner.FForeColor);
  TR := TargetCl and $FF;
  TG := (TargetCl shr 8) and $FF;
  TB := (TargetCl shr 16) and $FF;

  // Tolerancja panelu 0..100 -> maksymalna różnica per-kanał 0..255.
  Tol := FOwner.FRetouchTolerance * 51 div 20;

  // Cel == kolor ziarna: region (piksele w tolerancji ziarna) nie zmieni
  // zawartości - bez śmieciowego wpisu w historii undo.
  if (SR = TR) and (SG = TG) and (SB = TB) then Exit;

  UndoPush(FOwner.FBitmap, T('Bucket'));
  FOwner.UpdateUndoStatus;
  // Ulewa wymaga TRGBTriple (3 bajty/piksel) - konwersja (np. 32->24)
  // bezstratna dla obrazu bez alfy; tylko gdy realnie coś zmieniamy.
  if FOwner.FBitmap.PixelFormat <> pf24bit then
    FOwner.FBitmap.PixelFormat := pf24bit;

  Backup := nil;
  try
    if FOwner.FSelection.IsValid and ((FOwner.FSelection.Feather > 0) or
       FOwner.FSelection.HasSoftRegion) then
    begin
      Backup := TBitmap.Create;
      Backup.Assign(FOwner.FBitmap);
      Backup.PixelFormat := pf24bit;
    end;
    FloodFill(FOwner.FBitmap, IX, IY, SR, SG, SB, Tol, TR, TG, TB, R);
    if (R.Right <= R.Left) or (R.Bottom <= R.Top) then Exit;
    if Backup <> nil then
      FOwner.RestoreOutsideSelectionRect(FOwner.FBitmap, Backup, R);
  finally
    Backup.Free;
  end;

  FOwner.InvalidatePaintRect(Rect(
    Round(R.Left * FOwner.FZoomFactor) - 2,
    Round(R.Top * FOwner.FZoomFactor) - 2,
    Round(R.Right * FOwner.FZoomFactor) + 2,
    Round(R.Bottom * FOwner.FZoomFactor) + 2));
  FOwner.InvalidatePreviewCache;
  FOwner.FDirty := True;
  FOwner.UpdateCaption;
end;

{ TRetouchBrushTool }

function TRetouchBrushTool.ClampByte(V: Integer): Byte;
begin
  if V < 0 then Result := 0
  else if V > 255 then Result := 255
  else Result := V;
end;

// Ocieplanie / ochladzanie: to samo co suwak Temperatura w Balansie bieli
// (DoWhiteBalance w frmWBDlg dziala na kazdy kanal osobno, wiec skala szarosci
// daje gotowe tablice). Sila 100 = skraj suwaka.
procedure TRetouchBrushTool.BuildTempLut;
var
  Ramp: TBitmap;
  Row: PRGBTripleArray;
  I, Temp: Integer;
begin
  Temp := FOwner.FRetouchStrength;
  if FOwner.FBrushMode = bmCool then
    Temp := -Temp;
  Ramp := TBitmap.Create;
  try
    Ramp.PixelFormat := pf24bit;
    Ramp.SetSize(256, 1);
    Row := Ramp.ScanLine[0];
    for I := 0 to 255 do
    begin
      Row[I].R := I;
      Row[I].G := I;
      Row[I].B := I;
    end;
    DoWhiteBalance(Ramp, 100, 100, 100, Temp);
    Row := Ramp.ScanLine[0];
    for I := 0 to 255 do
      FTempLut[I] := Row[I];
  finally
    Ramp.Free;
  end;
end;

procedure TRetouchBrushTool.MouseDown(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
  TargetC, NewC: Cardinal;
  TL, TC: Double;
begin
  if FStrokeActive then Exit;
  if (FOwner.FBitmap.Width = 0) or (FOwner.FBitmap.Height = 0) then Exit;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  // Alt+klik = pobranie punktu ziarna klonu (bez malowania).
  if ssAlt in Shift then
  begin
    FCloneSrcX := Cx;
    FCloneSrcY := Cy;
    FCloneReady := True;
    Exit;
  end;
  FStrokeRight := False;
  if FOwner.FBrushMode in [bmWarm, bmCool] then
  begin
    // prawy przycisk sciera; gdy nie ma czego, obraz i historia bez zmian
    if (ssRight in Shift) and not (ssLeft in Shift) then
    begin
      if (FOwner.FRetouchStrength <= 0) or not FOwner.PrepareTempBase(True) then
        Exit;
      FStrokeRight := True;
    end
    else
      FOwner.PrepareTempBase(False);
  end;
  FCloneOffX := 0;
  FCloneOffY := 0;
  if FCloneReady then
  begin
    FCloneOffX := FCloneSrcX - Cx;
    FCloneOffY := FCloneSrcY - Cy;
  end;
  if FOwner.FBrushMode = bmHeal then
    SetLength(FHealPts, 0)
  else if FOwner.FRetouchSoftness > 0 then
    SetLength(FSoftPts, 0);
  if FOwner.FBrushMode in [bmWarm, bmCool] then
    BuildTempLut;
  if FOwner.FBrushMode = bmColorReplace then
  begin
    TargetC := ColorToRGB(FOwner.FForeColor);
    FRepTargetR := TargetC and $FF;
    FRepTargetG := (TargetC shr 8) and $FF;
    FRepTargetB := (TargetC shr 16) and $FF;
    NewC := ColorToRGB(FOwner.FReplaceColor);
    FRepNewR := NewC and $FF;
    FRepNewG := (NewC shr 8) and $FF;
    FRepNewB := (NewC shr 16) and $FF;
    // z nazwa modulu: GR32 (dalej w uses) ma wlasne RGBtoHSL
    frmSelectiveColourDlg.RgbToHsl(FRepTargetR, FRepTargetG, FRepTargetB,
      FRepTargetH, FRepTargetS, TL, TC);
    FRepGrayKey := TC < 0.08;
    FRepFull := FOwner.FRetouchTolerance >= 100;
    FRepTolDeg := Max(0.5, FOwner.FRetouchTolerance * 0.9);
    FRepHardTol := FRepTolDeg * 0.75;
  end;
  inherited MouseDown(Shift, X, Y);
end;

procedure TRetouchBrushTool.StampDisk(Cx, Cy: Integer);
var
  R2, OuterR, N: Integer;
begin
  if FOwner.FBrushMode = bmHeal then
  begin
    R2 := FOwner.RetouchEffectiveRadius;
    OuterR := HealBrushOuterRadius(R2) + 2;
    if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
      FStrokeDirtyRect := Rect(Cx - OuterR, Cy - OuterR, Cx + OuterR + 1, Cy + OuterR + 1)
    else
      with FStrokeDirtyRect do
      begin
        if Cx - OuterR < Left then Left := Cx - OuterR;
        if Cy - OuterR < Top then Top := Cy - OuterR;
        if Cx + OuterR + 1 > Right then Right := Cx + OuterR + 1;
        if Cy + OuterR + 1 > Bottom then Bottom := Cy + OuterR + 1;
      end;
    N := Length(FHealPts);
    SetLength(FHealPts, N + 1);
    // z nazwa modulu: GR32 (dalej w uses) ma wlasne Point
    FHealPts[N] := System.Types.Point(Cx, Cy);
    Exit;
  end;

  if FOwner.FRetouchSoftness > 0 then
  begin
    R2 := FOwner.RetouchEffectiveRadius;
    if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
      FStrokeDirtyRect := Rect(Cx - R2, Cy - R2, Cx + R2 + 1, Cy + R2 + 1)
    else
      with FStrokeDirtyRect do
      begin
        if Cx - R2 < Left then Left := Cx - R2;
        if Cy - R2 < Top then Top := Cy - R2;
        if Cx + R2 + 1 > Right then Right := Cx + R2 + 1;
        if Cy + R2 + 1 > Bottom then Bottom := Cy + R2 + 1;
      end;
    N := Length(FSoftPts);
    if (N = 0) or (FSoftPts[N - 1].X <> Cx) or (FSoftPts[N - 1].Y <> Cy) then
    begin
      SetLength(FSoftPts, N + 1);
      FSoftPts[N] := System.Types.Point(Cx, Cy);
    end;
    Exit;
  end;

  inherited StampDisk(Cx, Cy);
end;

procedure TRetouchBrushTool.CommitStroke;
begin
  if (FOwner.FBrushMode = bmHeal) and (FStrokeBmpWork <> nil) and
     (FStrokeSrc <> nil) and (Length(FHealPts) > 0) then
  begin
    // finally: gdy zabraknie pamieci (32-bit, dlugie pociagniecie na duzym
    // zdjeciu), pociagniecie i tak musi sie zakonczyc, inaczej pedzel staje
    try
      HealBrushStroke(FStrokeSrc, FStrokeBmpWork, FHealPts,
        FOwner.RetouchEffectiveRadius, FOwner.FRetouchStrength,
        FOwner.FHealSpotMode, FOwner.FProtMask, FOwner.FAlphaMask);
    finally
      SetLength(FHealPts, 0);
      inherited CommitStroke;
    end;
    Exit;
  end;
  if (FOwner.FBrushMode <> bmHeal) and (FOwner.FRetouchSoftness > 0) and
     (Length(FSoftPts) > 0) then
  begin
    try
      ApplySoftStroke;
    finally
      SetLength(FSoftPts, 0);
      inherited CommitStroke;
    end;
    Exit;
  end;
  inherited CommitStroke;
end;

{ Ustawia percepcyjna jasnosc (luma Rec. 709) koloru pedzla na TargetY,
  przycinajac kanaly poza 0..255 w strone TargetY (ISO/PDF ClipColor) -
  zachowuje dokladna jasnosc i odcien, bez ciemnienia czerwieni i niebieskiego. }
procedure ColorizeWithLuma(ColR, ColG, ColB: Integer; TargetY: Double;
  out OutR, OutG, OutB: Integer);
var
  BrushY, D, R, G, B, MinC, MaxC, Scale: Double;

  // ClampByte z TRetouchBrushTool jest metoda prywatna - tu wlasna kopia
  function ClampByte(V: Integer): Byte;
  begin
    if V < 0 then Result := 0
    else if V > 255 then Result := 255
    else Result := V;
  end;

begin
  BrushY := 0.2126 * ColR + 0.7152 * ColG + 0.0722 * ColB;
  D := TargetY - BrushY;
  R := ColR + D;
  G := ColG + D;
  B := ColB + D;
  MinC := Min(R, Min(G, B));
  MaxC := Max(R, Max(G, B));
  if MinC < 0.0 then
  begin
    Scale := TargetY / (TargetY - MinC);
    R := TargetY + (R - TargetY) * Scale;
    G := TargetY + (G - TargetY) * Scale;
    B := TargetY + (B - TargetY) * Scale;
  end;
  if MaxC > 255.0 then
  begin
    Scale := (255.0 - TargetY) / (MaxC - TargetY);
    R := TargetY + (R - TargetY) * Scale;
    G := TargetY + (G - TargetY) * Scale;
    B := TargetY + (B - TargetY) * Scale;
  end;
  OutR := ClampByte(Round(R));
  OutG := ClampByte(Round(G));
  OutB := ClampByte(Round(B));
end;

function SmoothStep01(T: Double): Double; inline;
begin
  if T <= 0.0 then Exit(0.0);
  if T >= 1.0 then Exit(1.0);
  Result := T * T * (3.0 - 2.0 * T);
end;

// Scieranie: kanal blizej obrazu sprzed malowania o czesc AShare roznicy, co
// najmniej o 1 - inaczej mala sila nigdy nie doszlaby do poczatkowego koloru.
function EraseStep(ACur, ABase: Integer; AShare: Double): Byte;
var
  D: Integer;
begin
  D := Round((ABase - ACur) * AShare);
  if D = 0 then
    D := Sign(ABase - ACur);
  Result := ACur + D;
end;

procedure TRetouchBrushTool.ApplyPixel(Work: TBitmap; X, Y: Integer);
var
  W, H, Str, Sx, Sy, I, SumR, SumG, SumB, ColR, ColG, ColB: Integer;
  C: Cardinal;
  P, Pb, BaseP: PRGBTripleArray;
  Neighb: array[0..8] of TRGBTriple;
  MixR, MixG, MixB: Integer;
  EffStr: Integer;
  PH, PS, PL, PC, D, K, CW: Double;
  SatY, SatF: Double;

  // nasycanie: mnożnik F nie większy niż ten, przy którym kanał (odchylenie
  // D od jasności Y) dochodzi do 0 albo 255; nie mniejszy niż 1
  procedure SatLimit(ADev, ALum: Double; var AF: Double);
  begin
    if ADev > 0.5 then
      AF := Max(1, Min(AF, (255 - ALum) / ADev))
    else if ADev < -0.5 then
      AF := Max(1, Min(AF, ALum / -ADev));
  end;

begin
  W := Work.Width;
  H := Work.Height;
  Str := FOwner.FRetouchStrength;
  P := Work.ScanLine[Y];
  case FOwner.FBrushMode of
    bmPaint:
      begin
        // Kumulujące krycie na roboczej kopii - nakładające się stempl
        // stopniowo dochodzą do pełnego koloru (jak spray).
        C := ColorToRGB(FOwner.FForeColor);
        ColR := C and $FF;            // TRGBTriple trzyma kanały B,G,R
        ColG := (C shr 8) and $FF;
        ColB := (C shr 16) and $FF;
        P[X].R := ClampByte((P[X].R * (100 - Str) + ColR * Str) div 100);
        P[X].G := ClampByte((P[X].G * (100 - Str) + ColG * Str) div 100);
        P[X].B := ClampByte((P[X].B * (100 - Str) + ColB * Str) div 100);
      end;
    bmClone:
      begin
        // Kopiowanie oryginału z przesunięciem (FCloneOffX/Y), mikstura z
        // aktualną treścią wg siły - baza = robocza kopia (kumulacja).
        Sx := X + FCloneOffX;
        Sy := Y + FCloneOffY;
        if Sx < 0 then Sx := 0;
        if Sy < 0 then Sy := 0;
        if Sx >= W then Sx := W - 1;
        if Sy >= H then Sy := H - 1;
        Pb := FStrokeSrc.ScanLine[Sy];
        P[X].R := ClampByte((P[X].R * (100 - Str) + Pb[Sx].R * Str) div 100);
        P[X].G := ClampByte((P[X].G * (100 - Str) + Pb[Sx].G * Str) div 100);
        P[X].B := ClampByte((P[X].B * (100 - Str) + Pb[Sx].B * Str) div 100);
      end;
    bmDodge:
      begin
        // Rozjaśnianie: przesunięcie ku 255 o siłę; kumulatywne (baza = roboczy
        // piksel P), nakładające stempl budują efekt. Skok jednego stempla
        // ograniczony cRetouchMaxStep, żeby Siła=100 nie dawała jednorazowej
        // bieli - pełnego rozjaśnienia dochodzi się kolejnymi przejściami.
        P[X].R := ClampByte(P[X].R + Min(cRetouchMaxStep, ((255 - P[X].R) * Str) div 100));
        P[X].G := ClampByte(P[X].G + Min(cRetouchMaxStep, ((255 - P[X].G) * Str) div 100));
        P[X].B := ClampByte(P[X].B + Min(cRetouchMaxStep, ((255 - P[X].B) * Str) div 100));
      end;
    bmBurn:
      begin
        // Ściemnianie: przesunięcie ku 0 o siłę; kumulatywne jak dodge,
        // skok stempla ograniczony cRetouchMaxStep.
        P[X].R := ClampByte(P[X].R - Min(cRetouchMaxStep, (P[X].R * Str) div 100));
        P[X].G := ClampByte(P[X].G - Min(cRetouchMaxStep, (P[X].G * Str) div 100));
        P[X].B := ClampByte(P[X].B - Min(cRetouchMaxStep, (P[X].B * Str) div 100));
      end;
    bmSaturate, bmDesaturate:
      begin
        // Nasycanie / odbarwianie: kanały oddalane od jasności piksela (luma
        // Rec. 601) albo do niej przybliżane; jasność i odcień zostają.
        // Liczone ze snapshotu początku stroke'u (FStrokeSrc, jak ostrość),
        // więc wiele stempli w jednym pociągnięciu nie sumuje się - mocniej
        // działa dopiero następne pociągnięcie. Siła 100: nasycenie x2 albo
        // szarość. Nasycanie zatrzymuje się, zanim kanał dojdzie do 0 lub 255
        // (wcześniej, kumulatywnie, kolory uciekały w czyste R/G/B).
        Pb := FStrokeSrc.ScanLine[Y];
        SatY := (Pb[X].R * 77 + Pb[X].G * 150 + Pb[X].B * 29) / 256;
        if FOwner.FBrushMode = bmSaturate then
        begin
          SatF := 1 + Str / 100;
          SatLimit(Pb[X].R - SatY, SatY, SatF);
          SatLimit(Pb[X].G - SatY, SatY, SatF);
          SatLimit(Pb[X].B - SatY, SatY, SatF);
        end
        else
          SatF := 1 - Str / 100;
        P[X].R := ClampByte(Round(SatY + (Pb[X].R - SatY) * SatF));
        P[X].G := ClampByte(Round(SatY + (Pb[X].G - SatY) * SatF));
        P[X].B := ClampByte(Round(SatY + (Pb[X].B - SatY) * SatF));
      end;
    bmWarm, bmCool:
      begin
        // ze snapshotu, jak nasycenie: jedno pociagniecie nie sumuje sie
        Pb := FStrokeSrc.ScanLine[Y];
        if FStrokeRight then
        begin
          if FOwner.FTempBase = nil then Exit;
          BaseP := FOwner.FTempBase.ScanLine[Y];
          P[X].R := EraseStep(Pb[X].R, BaseP[X].R, Str / 100);
          P[X].G := EraseStep(Pb[X].G, BaseP[X].G, Str / 100);
          P[X].B := EraseStep(Pb[X].B, BaseP[X].B, Str / 100);
          Exit;
        end;
        P[X].R := FTempLut[Pb[X].R].R;
        P[X].G := FTempLut[Pb[X].G].G;
        P[X].B := FTempLut[Pb[X].B].B;
      end;
    bmSharpen, bmBlur:
      begin
        // 3x3 z snapshotu (krawędzie klampowane) - deterministyczne.
        SumR := 0;
        SumG := 0;
        SumB := 0;
        for I := 0 to 8 do
        begin
          Sx := X + (I mod 3) - 1;
          Sy := Y + (I div 3) - 1;
          if Sx < 0 then Sx := 0;
          if Sy < 0 then Sy := 0;
          if Sx >= W then Sx := W - 1;
          if Sy >= H then Sy := H - 1;
          Pb := FStrokeSrc.ScanLine[Sy];
          Neighb[I] := Pb[Sx];
        end;
        if FOwner.FBrushMode = bmSharpen then
        begin
          // Laplacjan 4-sąsiedni: now = 5*c - (N+E+W+S), mikstura z siłą.
          SumR := Neighb[1].R + Neighb[3].R + Neighb[5].R + Neighb[7].R;
          SumG := Neighb[1].G + Neighb[3].G + Neighb[5].G + Neighb[7].G;
          SumB := Neighb[1].B + Neighb[3].B + Neighb[5].B + Neighb[7].B;
          ColR := ClampByte(5 * Neighb[4].R - SumR);
          ColG := ClampByte(5 * Neighb[4].G - SumG);
          ColB := ClampByte(5 * Neighb[4].B - SumB);
        end
        else
        begin
          // Rozmycie 3x3: średnia wszystkich dziewięciu, mikstura z siłą.
          for I := 0 to 8 do
          begin
            SumR := SumR + Neighb[I].R;
            SumG := SumG + Neighb[I].G;
            SumB := SumB + Neighb[I].B;
          end;
          ColR := SumR div 9;
          ColG := SumG div 9;
          ColB := SumB div 9;
        end;
        P[X].R := ClampByte(Neighb[4].R + ((ColR - Neighb[4].R) * Str) div 100);
        P[X].G := ClampByte(Neighb[4].G + ((ColG - Neighb[4].G) * Str) div 100);
        P[X].B := ClampByte(Neighb[4].B + ((ColB - Neighb[4].B) * Str) div 100);
      end;
    bmColorReplace:
      begin
        // Zamiana koloru / barwienie: liczone ze snapshotu FStrokeSrc, wiec
        // wielokrotne przejscie w jednym pociagnieciu nie kumuluje farby.
        // Tolerancja = 100 obejmuje kazdy piksel (barwienie calosci).
        // Tolerancja < 100: kolorowy cel porownywany po odcieniu i nasyceniu
        // HSL (niezaleznie od jasnosci - lapie tez refleksy i cienie tkaniny),
        // szary cel po odleglosci RGB (zdjecia czarno-biale).
        if Str = 0 then Exit;
        Pb := FStrokeSrc.ScanLine[Y];
        if FRepFull then
          EffStr := Str
        else
        begin
          if FRepGrayKey then
          begin
            D := Sqrt(Sqr(Pb[X].R - FRepTargetR) + Sqr(Pb[X].G - FRepTargetG) +
              Sqr(Pb[X].B - FRepTargetB)) / 441.68 * 180.0;
            CW := 1.0;
          end
          else
          begin
            frmSelectiveColourDlg.RgbToHsl(Pb[X].R, Pb[X].G, Pb[X].B,
              PH, PS, PL, PC);
            D := Abs(PH - FRepTargetH);
            if D > 180.0 then D := 360.0 - D;
            D := Sqrt(Sqr(D) + Sqr((PS - FRepTargetS) * 120.0));
            // Lagodny prog czystosci barwy (0.02..0.08): refleksy i cienie
            // tkaniny nadal sie lapia, a neutralne tlo zostaje bezpieczne.
            CW := SmoothStep01((PC - 0.02) / 0.06);
          end;
          if (D >= FRepTolDeg) or (CW <= 0.0) then Exit;
          if D <= FRepHardTol then
            K := 1.0
          else
            K := 1.0 - SmoothStep01((D - FRepHardTol) / (FRepTolDeg - FRepHardTol));
          EffStr := Round(Str * K * CW);
          if EffStr <= 0 then Exit;
        end;
        if FOwner.FReplaceRetainShading then
        begin
          SatY := 0.2126 * Pb[X].R + 0.7152 * Pb[X].G + 0.0722 * Pb[X].B;
          ColorizeWithLuma(FRepNewR, FRepNewG, FRepNewB, SatY, MixR, MixG, MixB);
        end
        else
        begin
          MixR := FRepNewR;
          MixG := FRepNewG;
          MixB := FRepNewB;
        end;
        P[X].R := ClampByte((Pb[X].R * (100 - EffStr) + MixR * EffStr) div 100);
        P[X].G := ClampByte((Pb[X].G * (100 - EffStr) + MixG * EffStr) div 100);
        P[X].B := ClampByte((Pb[X].B * (100 - EffStr) + MixB * EffStr) div 100);
      end;
  end;
end;

// Miekka krawedz (suwak Miekkosc krawedzi > 0): cale pociagniecie liczone po
// puszczeniu przycisku ze snapshotu FStrokeSrc. Waga piksela zalezy od
// odleglosci od drogi myszy, wiec brzeg nie twardnieje przy wolnym ruchu,
// a jedno pociagniecie nie sumuje sie. Pasy po 256 wierszy: malo pamieci
// takze przy 100 Mpx (32-bit). Wzory pedzli jak w ApplyPixel - zmiana tam
// wymaga zmiany tutaj.
procedure TRetouchBrushTool.ApplySoftStroke;
const
  cStripH = 256;
var
  W, H, R, Str, Soft, X0, Y0, X1, Y1, RW, StripY0, StripY1, StripH: Integer;
  StripMask: TBytes;
  I, X, Y, BX0, BX1, BY0, BY1, Sx, Sy, K, SumR, SumG, SumB: Integer;
  ColR, ColG, ColB, ResR, ResG, ResB, MixR, MixG, MixB, EffStr: Integer;
  C: Cardinal;
  HardR, FallW, RadSq, HardSq, DistSq, Dist, T, WgtD: Double;
  PH, PS, PL, PC, D, KD, CW, SatY, SatF: Double;
  Wgt: Byte;
  P, Pb, SrcP, BaseP: PRGBTripleArray;
  Neighb: array[0..8] of TRGBTriple;

  procedure SatLimit(ADev, ALum: Double; var AF: Double);
  begin
    if ADev > 0.5 then
      AF := Max(1, Min(AF, (255 - ALum) / ADev))
    else if ADev < -0.5 then
      AF := Max(1, Min(AF, ALum / -ADev));
  end;

begin
  if (FStrokeBmpWork = nil) or (FStrokeSrc = nil) or (Length(FSoftPts) = 0) then Exit;
  Str := FOwner.FRetouchStrength;
  if Str <= 0 then Exit;

  W := FStrokeBmpWork.Width;
  H := FStrokeBmpWork.Height;
  R := FOwner.RetouchEffectiveRadius;
  Soft := EnsureRange(FOwner.FRetouchSoftness, 1, 100);

  X0 := Max(0, FStrokeDirtyRect.Left);
  Y0 := Max(0, FStrokeDirtyRect.Top);
  X1 := Min(W - 1, FStrokeDirtyRect.Right - 1);
  Y1 := Min(H - 1, FStrokeDirtyRect.Bottom - 1);
  if (X1 < X0) or (Y1 < Y0) then Exit;

  RW := X1 - X0 + 1;
  HardR := R * (1.0 - Soft / 100.0);
  FallW := Max(0.5, R - HardR);
  RadSq := Sqr(Double(R));
  HardSq := Sqr(HardR);

  C := ColorToRGB(FOwner.FForeColor);
  ColR := C and $FF;
  ColG := (C shr 8) and $FF;
  ColB := (C shr 16) and $FF;

  SetLength(StripMask, RW * cStripH);
  StripY0 := Y0;
  while StripY0 <= Y1 do
  begin
    StripY1 := Min(Y1, StripY0 + cStripH - 1);
    StripH := StripY1 - StripY0 + 1;
    FillChar(StripMask[0], RW * StripH, 0);

    // 1. Wagi 0..255 w pasie: najwieksza ze wszystkich odcinkow
    if Length(FSoftPts) = 1 then
    begin
      BX0 := Max(X0, FSoftPts[0].X - R);
      BX1 := Min(X1, FSoftPts[0].X + R);
      BY0 := Max(StripY0, FSoftPts[0].Y - R);
      BY1 := Min(StripY1, FSoftPts[0].Y + R);
      for Y := BY0 to BY1 do
        for X := BX0 to BX1 do
        begin
          DistSq := Sqr(Double(X - FSoftPts[0].X)) + Sqr(Double(Y - FSoftPts[0].Y));
          if DistSq > RadSq then Continue;
          if DistSq <= HardSq then
            Wgt := 255
          else
          begin
            Dist := Sqrt(DistSq);
            T := 1.0 - (Dist - HardR) / FallW;
            Wgt := ClampByte(Round(255.0 * SmoothStep01(T)));
          end;
          if Wgt > StripMask[(Y - StripY0) * RW + (X - X0)] then
            StripMask[(Y - StripY0) * RW + (X - X0)] := Wgt;
        end;
    end
    else
    begin
      for I := 0 to High(FSoftPts) - 1 do
      begin
        BY0 := Max(StripY0, Min(FSoftPts[I].Y, FSoftPts[I + 1].Y) - R);
        BY1 := Min(StripY1, Max(FSoftPts[I].Y, FSoftPts[I + 1].Y) + R);
        if BY1 < BY0 then Continue;
        BX0 := Max(X0, Min(FSoftPts[I].X, FSoftPts[I + 1].X) - R);
        BX1 := Min(X1, Max(FSoftPts[I].X, FSoftPts[I + 1].X) + R);
        if BX1 < BX0 then Continue;
        for Y := BY0 to BY1 do
          for X := BX0 to BX1 do
          begin
            if StripMask[(Y - StripY0) * RW + (X - X0)] = 255 then Continue;
            DistSq := DistToSegmentSq(X, Y,
              FSoftPts[I].X, FSoftPts[I].Y, FSoftPts[I + 1].X, FSoftPts[I + 1].Y);
            if DistSq > RadSq then Continue;
            if DistSq <= HardSq then
              Wgt := 255
            else
            begin
              Dist := Sqrt(DistSq);
              T := 1.0 - (Dist - HardR) / FallW;
              Wgt := ClampByte(Round(255.0 * SmoothStep01(T)));
            end;
            if Wgt > StripMask[(Y - StripY0) * RW + (X - X0)] then
              StripMask[(Y - StripY0) * RW + (X - X0)] := Wgt;
          end;
      end;
    end;

    // 2. Pedzel liczony z FStrokeSrc, zmieszany wg wagi
    for Y := StripY0 to StripY1 do
    begin
      P := FStrokeBmpWork.ScanLine[Y];
      SrcP := FStrokeSrc.ScanLine[Y];
      for X := X0 to X1 do
      begin
        Wgt := StripMask[(Y - StripY0) * RW + (X - X0)];
        if Wgt = 0 then Continue;
        WgtD := Wgt / 255.0;

        case FOwner.FBrushMode of
          bmPaint:
            begin
              ResR := ClampByte((SrcP[X].R * (100 - Str) + ColR * Str) div 100);
              ResG := ClampByte((SrcP[X].G * (100 - Str) + ColG * Str) div 100);
              ResB := ClampByte((SrcP[X].B * (100 - Str) + ColB * Str) div 100);
            end;
          bmClone:
            begin
              Sx := EnsureRange(X + FCloneOffX, 0, W - 1);
              Sy := EnsureRange(Y + FCloneOffY, 0, H - 1);
              Pb := FStrokeSrc.ScanLine[Sy];
              ResR := ClampByte((SrcP[X].R * (100 - Str) + Pb[Sx].R * Str) div 100);
              ResG := ClampByte((SrcP[X].G * (100 - Str) + Pb[Sx].G * Str) div 100);
              ResB := ClampByte((SrcP[X].B * (100 - Str) + Pb[Sx].B * Str) div 100);
            end;
          bmDodge:
            begin
              ResR := ClampByte(SrcP[X].R + Min(cRetouchMaxStep, ((255 - SrcP[X].R) * Str) div 100));
              ResG := ClampByte(SrcP[X].G + Min(cRetouchMaxStep, ((255 - SrcP[X].G) * Str) div 100));
              ResB := ClampByte(SrcP[X].B + Min(cRetouchMaxStep, ((255 - SrcP[X].B) * Str) div 100));
            end;
          bmBurn:
            begin
              ResR := ClampByte(SrcP[X].R - Min(cRetouchMaxStep, (SrcP[X].R * Str) div 100));
              ResG := ClampByte(SrcP[X].G - Min(cRetouchMaxStep, (SrcP[X].G * Str) div 100));
              ResB := ClampByte(SrcP[X].B - Min(cRetouchMaxStep, (SrcP[X].B * Str) div 100));
            end;
          bmSaturate, bmDesaturate:
            begin
              SatY := (SrcP[X].R * 77 + SrcP[X].G * 150 + SrcP[X].B * 29) / 256;
              if FOwner.FBrushMode = bmSaturate then
              begin
                SatF := 1 + Str / 100;
                SatLimit(SrcP[X].R - SatY, SatY, SatF);
                SatLimit(SrcP[X].G - SatY, SatY, SatF);
                SatLimit(SrcP[X].B - SatY, SatY, SatF);
              end
              else
                SatF := 1 - Str / 100;
              ResR := ClampByte(Round(SatY + (SrcP[X].R - SatY) * SatF));
              ResG := ClampByte(Round(SatY + (SrcP[X].G - SatY) * SatF));
              ResB := ClampByte(Round(SatY + (SrcP[X].B - SatY) * SatF));
            end;
          bmWarm, bmCool:
            begin
              if FStrokeRight then
              begin
                if FOwner.FTempBase = nil then Exit;
                BaseP := FOwner.FTempBase.ScanLine[Y];
                P[X].R := EraseStep(SrcP[X].R, BaseP[X].R, WgtD * Str / 100);
                P[X].G := EraseStep(SrcP[X].G, BaseP[X].G, WgtD * Str / 100);
                P[X].B := EraseStep(SrcP[X].B, BaseP[X].B, WgtD * Str / 100);
                Continue;
              end;
              ResR := FTempLut[SrcP[X].R].R;
              ResG := FTempLut[SrcP[X].G].G;
              ResB := FTempLut[SrcP[X].B].B;
            end;
          bmSharpen, bmBlur:
            begin
              SumR := 0; SumG := 0; SumB := 0;
              for K := 0 to 8 do
              begin
                Sx := EnsureRange(X + (K mod 3) - 1, 0, W - 1);
                Sy := EnsureRange(Y + (K div 3) - 1, 0, H - 1);
                Pb := FStrokeSrc.ScanLine[Sy];
                Neighb[K] := Pb[Sx];
              end;
              if FOwner.FBrushMode = bmSharpen then
              begin
                SumR := Neighb[1].R + Neighb[3].R + Neighb[5].R + Neighb[7].R;
                SumG := Neighb[1].G + Neighb[3].G + Neighb[5].G + Neighb[7].G;
                SumB := Neighb[1].B + Neighb[3].B + Neighb[5].B + Neighb[7].B;
                MixR := ClampByte(5 * Neighb[4].R - SumR);
                MixG := ClampByte(5 * Neighb[4].G - SumG);
                MixB := ClampByte(5 * Neighb[4].B - SumB);
              end
              else
              begin
                for K := 0 to 8 do
                begin
                  Inc(SumR, Neighb[K].R);
                  Inc(SumG, Neighb[K].G);
                  Inc(SumB, Neighb[K].B);
                end;
                MixR := SumR div 9;
                MixG := SumG div 9;
                MixB := SumB div 9;
              end;
              ResR := ClampByte(Neighb[4].R + ((MixR - Neighb[4].R) * Str) div 100);
              ResG := ClampByte(Neighb[4].G + ((MixG - Neighb[4].G) * Str) div 100);
              ResB := ClampByte(Neighb[4].B + ((MixB - Neighb[4].B) * Str) div 100);
            end;
          bmColorReplace:
            begin
              if FRepFull then
                EffStr := Str
              else
              begin
                if FRepGrayKey then
                begin
                  D := Sqrt(Sqr(SrcP[X].R - FRepTargetR) + Sqr(SrcP[X].G - FRepTargetG) +
                    Sqr(SrcP[X].B - FRepTargetB)) / 441.68 * 180.0;
                  CW := 1.0;
                end
                else
                begin
                  frmSelectiveColourDlg.RgbToHsl(SrcP[X].R, SrcP[X].G, SrcP[X].B,
                    PH, PS, PL, PC);
                  D := Abs(PH - FRepTargetH);
                  if D > 180.0 then D := 360.0 - D;
                  D := Sqrt(Sqr(D) + Sqr((PS - FRepTargetS) * 120.0));
                  CW := SmoothStep01((PC - 0.02) / 0.06);
                end;
                if (D >= FRepTolDeg) or (CW <= 0.0) then Continue;
                if D <= FRepHardTol then KD := 1.0
                else KD := 1.0 - SmoothStep01((D - FRepHardTol) / (FRepTolDeg - FRepHardTol));
                EffStr := Round(Str * KD * CW);
                if EffStr <= 0 then Continue;
              end;
              if FOwner.FReplaceRetainShading then
              begin
                SatY := 0.2126 * SrcP[X].R + 0.7152 * SrcP[X].G + 0.0722 * SrcP[X].B;
                ColorizeWithLuma(FRepNewR, FRepNewG, FRepNewB, SatY, MixR, MixG, MixB);
              end
              else
              begin
                MixR := FRepNewR; MixG := FRepNewG; MixB := FRepNewB;
              end;
              ResR := ClampByte((SrcP[X].R * (100 - EffStr) + MixR * EffStr) div 100);
              ResG := ClampByte((SrcP[X].G * (100 - EffStr) + MixG * EffStr) div 100);
              ResB := ClampByte((SrcP[X].B * (100 - EffStr) + MixB * EffStr) div 100);
            end;
        else
          Continue;
        end;

        P[X].R := ClampByte(Round(SrcP[X].R + (ResR - SrcP[X].R) * WgtD));
        P[X].G := ClampByte(Round(SrcP[X].G + (ResG - SrcP[X].G) * WgtD));
        P[X].B := ClampByte(Round(SrcP[X].B + (ResB - SrcP[X].B) * WgtD));
      end;
    end;

    Inc(StripY0, cStripH);
  end;
end;

{ TEffectBrushTool }

constructor TEffectBrushTool.Create(AOwner: TfrmMain);
begin
  inherited Create;
  FOwner := AOwner;
end;

destructor TEffectBrushTool.Destroy;
begin
  FStrokeStart.Free;
  inherited;
end;

procedure TEffectBrushTool.Activate;
begin
  if Prefs.BrushCursorMode = 1 then
  begin
    if FOwner.FBrushCursorOn then FOwner.ClearBrushCursor;
    FOwner.PaintBox.Cursor := crCross;
    Exit;
  end;
  FOwner.FBrushCursorOn := False;
  FOwner.PaintBox.Cursor := crNone;
end;

procedure TEffectBrushTool.Deactivate;
begin
  EndStroke;
  FOwner.ClearBrushCursor;
  FOwner.PaintBox.Cursor := crDefault;
end;

function TEffectBrushTool.GetOptionsPanel: TWinControl;
begin
  Result := nil;
end;

procedure TEffectBrushTool.MouseDown(Shift: TShiftState; X, Y: Integer);
var
  Src: TBitmap;
  CacheValid: Boolean;
begin
  if FStrokeActive or not FOwner.LastEffectReady then Exit;
  FStrength := FOwner.FRetouchStrength;
  if FStrength <= 0 then Exit;
  FStrokeRight := ssRight in Shift;
  FUseAfter := FOwner.FEffectPaintIn xor FStrokeRight;
  if FUseAfter then
    Src := FOwner.FLastEffectAfter
  else
    Src := FOwner.FLastEffectBefore;

  // Cala pamiec brana tutaj, zanim zmieni sie choc jeden piksel: ScanLine
  // rozdziela bitmapy, ktore po Assign dziela piksele.
  if Src.PixelFormat <> pf24bit then
    Src.PixelFormat := pf24bit;
  if Src.ScanLine[0] = nil then Exit;
  if FOwner.FBitmap.PixelFormat <> pf24bit then
    FOwner.FBitmap.PixelFormat := pf24bit;
  CacheValid := (FOwner.FScaleCache <> nil) and
    (FOwner.FScaleCacheHandle = FOwner.FBitmap.Handle);
  SetLength(FStrokeAlpha, 0);
  SetLength(FStrokeAlpha, NativeInt(FOwner.FBitmap.Width) * FOwner.FBitmap.Height);
  FreeAndNil(FStrokeStart);
  FStrokeStart := TBitmap.Create;
  FStrokeStart.Assign(FOwner.FBitmap);
  if FOwner.FBitmap.ScanLine[0] = nil then Exit;
  // te same piksele pod nowym uchwytem: pomniejszony podglad dalej aktualny
  if CacheValid then
    FOwner.FScaleCacheHandle := FOwner.FBitmap.Handle;

  FRadius := FOwner.RetouchEffectiveRadius;
  FHardR := FRadius * (1.0 - FOwner.FRetouchSoftness / 100.0);
  FFallW := Max(0.5, FRadius - FHardR);
  FStrokeDirtyRect := Rect(0, 0, 0, 0);
  FStrokeUndoPos := UndoPos;
  FLastShown := GetTickCount;
  FStrokeActive := True;
  FPrevX := Round(X / FOwner.FZoomFactor);
  FPrevY := Round(Y / FOwner.FZoomFactor);
  PaintSegment(FPrevX, FPrevY, FPrevX, FPrevY);
  FOwner.UpdateBrushCursor(X, Y);
end;

procedure TEffectBrushTool.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Cx, Cy: Integer;
begin
  FOwner.UpdateBrushCursor(X, Y);
  if not FStrokeActive then Exit;
  // przycisk puszczony poza obrazem (prawy nie ma przechwycenia myszy)
  if (FStrokeRight and not (ssRight in Shift)) or
     (not FStrokeRight and not (ssLeft in Shift)) then
  begin
    EndStroke;
    Exit;
  end;
  Cx := Round(X / FOwner.FZoomFactor);
  Cy := Round(Y / FOwner.FZoomFactor);
  if (Cx = FPrevX) and (Cy = FPrevY) then Exit;
  PaintSegment(FPrevX, FPrevY, Cx, Cy);
  FPrevX := Cx;
  FPrevY := Cy;
  // przy ciaglym ruchu odrysowanie czeka na koniec kolejki myszy
  if GetTickCount - FLastShown > 30 then
  begin
    FOwner.ScrollBox.Update;
    FLastShown := GetTickCount;
  end;
end;

procedure TEffectBrushTool.MouseUp(Shift: TShiftState; X, Y: Integer);
begin
  if not FStrokeActive then Exit;
  // puszczony inny przycisk niz ten, ktorym sie maluje
  if (FStrokeRight and (ssRight in Shift)) or
     (not FStrokeRight and (ssLeft in Shift)) then Exit;
  EndStroke;
end;

// Waga wg odleglosci od odcinka drogi myszy (jak ApplySoftStroke): to samo co
// stemple ustawione gesto jeden przy drugim, bez zabkow na brzegu.
procedure TEffectBrushTool.PaintSegment(X1, Y1, X2, Y2: Integer);
var
  W, H, X, Y, Idx: Integer;
  R: TRect;
  RadSq, HardSq, DistSq: Double;
  Wgt: Byte;
begin
  W := FStrokeStart.Width;
  H := FStrokeStart.Height;
  // obraz podmieniony w trakcie pociagniecia
  if (FOwner.FBitmap.Width <> W) or (FOwner.FBitmap.Height <> H) or
     not FOwner.LastEffectReady then Exit;
  R := Rect(Max(0, Min(X1, X2) - FRadius), Max(0, Min(Y1, Y2) - FRadius),
    Min(W, Max(X1, X2) + FRadius + 1), Min(H, Max(Y1, Y2) + FRadius + 1));
  if (R.Right <= R.Left) or (R.Bottom <= R.Top) then Exit;
  RadSq := Sqr(Double(FRadius));
  HardSq := Sqr(FHardR);
  for Y := R.Top to R.Bottom - 1 do
    for X := R.Left to R.Right - 1 do
    begin
      Idx := Y * W + X;
      if FStrokeAlpha[Idx] = 255 then Continue;
      DistSq := DistToSegmentSq(X, Y, X1, Y1, X2, Y2);
      if DistSq > RadSq then Continue;
      if DistSq <= HardSq then
        Wgt := 255
      else
        Wgt := Round(255.0 * SmoothStep01(1.0 - (Sqrt(DistSq) - FHardR) / FFallW));
      if Wgt > FStrokeAlpha[Idx] then
        FStrokeAlpha[Idx] := Wgt;
    end;

  if FStrokeDirtyRect.Right <= FStrokeDirtyRect.Left then
    FStrokeDirtyRect := R
  else
    FStrokeDirtyRect := Rect(Min(FStrokeDirtyRect.Left, R.Left),
      Min(FStrokeDirtyRect.Top, R.Top), Max(FStrokeDirtyRect.Right, R.Right),
      Max(FStrokeDirtyRect.Bottom, R.Bottom));
  ComposeRect(R);
  FOwner.RefreshStrokeRect(R);
end;

// Prostokat liczony od nowa z obrazu z poczatku pociagniecia; zaznaczenie
// (z wtopieniem) i maska ochronna jak w pozostalych pedzlach.
procedure TEffectBrushTool.ComposeRect(const R: TRect);
const
  cFull = 255 * 100;
var
  Src: TBitmap;
  X, Y, W, K: Integer;
  P, S, E: PRGBTripleArray;
begin
  if FUseAfter then
    Src := FOwner.FLastEffectAfter
  else
    Src := FOwner.FLastEffectBefore;
  W := FStrokeStart.Width;
  for Y := R.Top to R.Bottom - 1 do
  begin
    P := FOwner.FBitmap.ScanLine[Y];
    S := FStrokeStart.ScanLine[Y];
    E := Src.ScanLine[Y];
    for X := R.Left to R.Right - 1 do
    begin
      K := FStrokeAlpha[Y * W + X] * FStrength;
      if K = 0 then Continue;
      P[X].R := (S[X].R * (cFull - K) + E[X].R * K + cFull div 2) div cFull;
      P[X].G := (S[X].G * (cFull - K) + E[X].G * K + cFull div 2) div cFull;
      P[X].B := (S[X].B * (cFull - K) + E[X].B * K + cFull div 2) div cFull;
    end;
  end;
  FOwner.RestoreOutsideSelectionRect(FOwner.FBitmap, FStrokeStart, R);
end;

function TEffectBrushTool.StrokeChanged: Boolean;
var
  Y, N: Integer;
  P, S: PRGBTripleArray;
begin
  Result := False;
  N := (FStrokeDirtyRect.Right - FStrokeDirtyRect.Left) * SizeOf(TRGBTriple);
  if N <= 0 then Exit;
  for Y := FStrokeDirtyRect.Top to FStrokeDirtyRect.Bottom - 1 do
  begin
    P := FOwner.FBitmap.ScanLine[Y];
    S := FStrokeStart.ScanLine[Y];
    if not CompareMem(@P[FStrokeDirtyRect.Left], @S[FStrokeDirtyRect.Left], N) then
      Exit(True);
  end;
end;

// Jedno pociagniecie = jeden krok Cofnij. Pociagniecie, ktore nic nie
// zmienilo (np. wmalowanie tam, gdzie efekt juz jest), nie zostawia kroku.
procedure TEffectBrushTool.EndStroke;
begin
  if not FStrokeActive then Exit;
  FStrokeActive := False;
  try
    if (UndoPos = FStrokeUndoPos) and
       (FOwner.FBitmap.Width = FStrokeStart.Width) and
       (FOwner.FBitmap.Height = FStrokeStart.Height) and StrokeChanged then
    begin
      try
        UndoPush(FStrokeStart, T('Effect brush') + LabelColon + FOwner.FLastEffectName);
      except
        // brak pamieci na krok historii: bez niego nie dalo by sie cofnac
        FOwner.FBitmap.Assign(FStrokeStart);
        FOwner.InvalidatePreviewCache;
        FOwner.PaintBox.Invalidate;
        raise;
      end;
      FOwner.FDirty := True;
      FOwner.InvalidatePreviewCache;
      FOwner.InvalidatePaintRect(Rect(
        Round(FStrokeDirtyRect.Left * FOwner.FZoomFactor) - 2,
        Round(FStrokeDirtyRect.Top * FOwner.FZoomFactor) - 2,
        Round(FStrokeDirtyRect.Right * FOwner.FZoomFactor) + 2,
        Round(FStrokeDirtyRect.Bottom * FOwner.FZoomFactor) + 2));
      FOwner.UpdateCaption;
      FOwner.UpdateUndoStatus;
    end;
  finally
    FreeAndNil(FStrokeStart);
    SetLength(FStrokeAlpha, 0);
  end;
end;

{ Pedzel efektu: bufor ostatniego efektu }

// Operacje, po ktorych piksel o tych samych wspolrzednych pokazuje inne miejsce
// albo inny obraz, takze gdy wymiary zostaja (odbicie, obrot o 180 stopni).
function OpMovesPixels(const AName: string): Boolean;
const
  cOps: array[0..20] of string = ('Mirror horizontally', 'Mirror vertically',
    'Rotate left', 'Rotate right', 'Rotate 180', 'Rotate by any angle',
    'Straighten scan', 'Perspective correction', 'Crop', 'Crop to selection',
    'Resize', 'Fit to size with crop', 'Frame and passe-partout',
    'EXIF data frame', 'Photo print', 'Amiga background',
    'Amiga background (stretched, MagicWB)', 'Assign colour profile', 'Paste',
    'Compare two images', 'Revert to original');
var
  I: Integer;
begin
  Result := True;
  for I := Low(cOps) to High(cOps) do
    if AName = T(cOps[I]) then Exit;
  Result := False;
end;

function TfrmMain.LastEffectReady: Boolean;
begin
  Result := (FBitmap <> nil) and (FBitmap.Width > 0) and
    Assigned(FLastEffectBefore) and Assigned(FLastEffectAfter) and
    (FLastEffectBefore.Width = FBitmap.Width) and
    (FLastEffectBefore.Height = FBitmap.Height) and
    (FLastEffectAfter.Width = FBitmap.Width) and
    (FLastEffectAfter.Height = FBitmap.Height);
end;

// Czy efekt jest teraz na obrazie: nie cofnal go ani Cofnij, ani przycisk
// "Cofnij efekt z calosci".
function TfrmMain.LastEffectApplied: Boolean;
begin
  Result := LastEffectReady and (FLastEffectStep = effDone) and
    (FEffectRevertStep <> effDone);
end;

{ Pedzel temperatury: obraz do scierania }

function TfrmMain.TempBrushActive: Boolean;
begin
  Result := (FActiveToolKind = tkBrush) and (FBrushMode in [bmWarm, bmCool]);
end;

// Czy od zapamietania FTempBase byly same pociagniecia tego pedzla. Krokow
// moze byc na stosie mniej, gdy najstarsze usunal limit historii: wtedy caly
// stos to te pociagniecia.
function TfrmMain.TempBaseValid: Boolean;
var
  Run: Integer;
  Before: TBitmap;
begin
  Result := False;
  if (FTempBase = nil) or (FTempBase.Width <> FBitmap.Width) or
     (FTempBase.Height <> FBitmap.Height) or (UndoPos <= FTempBasePos) then Exit;
  Run := UndoTopRun(BrushModeName(bmWarm), Before);
  Result := (UndoPos - FTempBasePos <= Run) or (Run = UndoDepth);
end;

// Przed pociagnieciem: ustala obraz sprzed malowania. Gdy zapamietany nie
// pasuje (inna poprawka po drodze, Cofnij), bierze go z historii. False = nie
// ma czego scierac.
function TfrmMain.PrepareTempBase(AErase: Boolean): Boolean;
var
  Run: Integer;
  Before: TBitmap;
begin
  if not TempBaseValid then
  begin
    FreeAndNil(FTempBase);
    Run := UndoTopRun(BrushModeName(bmWarm), Before);
    if Run = 0 then
    begin
      if AErase then Exit(False);
      Before := FBitmap;
    end;
    if (Before.Width <> FBitmap.Width) or (Before.Height <> FBitmap.Height) then
      Exit(False);
    FTempBase := TBitmap.Create;
    FTempBase.Assign(Before);
    FTempBasePos := UndoPos - Run;
  end;
  Result := True;
  if AErase then
  begin
    // pamiec brana tutaj, przed pociagnieciem: ScanLine rozdziela bitmapy,
    // ktore po Assign dziela piksele
    if FTempBase.PixelFormat <> pf24bit then
      FTempBase.PixelFormat := pf24bit;
    Result := FTempBase.ScanLine[0] <> nil;
  end;
end;

procedure TfrmMain.ClearLastEffect;
begin
  FreeAndNil(FTempBase);
  FreeAndNil(FLastEffectBefore);
  FreeAndNil(FLastEffectAfter);
  FLastEffectName := '';
  FLastEffectStep := effNone;
  FEffectRevertStep := effNone;
  FEffectNoMemory := False;
  RefreshEffectBrush;
end;

// Z FinishEffect, zaraz po UndoCommit: krok na wierzchu historii to obraz
// sprzed efektu. Narzedzia panelu Retusz nie przechodza przez FinishEffect,
// wiec bufora nie nadpisuja.
procedure TfrmMain.CaptureLastEffect(const OpName: string);
var
  Prev: TBitmap;
begin
  // piksele bez zmian: tylko maska przezroczystosci albo DPI
  if (OpName = T('Background removal')) or (OpName = T('Change DPI')) then Exit;
  Prev := UndoPeekTop;
  if (Prev = nil) or (Prev.Width <> FBitmap.Width) or
     (Prev.Height <> FBitmap.Height) or OpMovesPixels(OpName) then
  begin
    ClearLastEffect;
    Exit;
  end;
  FreeAndNil(FLastEffectBefore);
  FreeAndNil(FLastEffectAfter);
  // zapas na malowanie: dwa bufory, obraz z poczatku pociagniecia, maska wag
  // i krok historii; bez niego (duze zdjecie, 32-bit) bufor wypychalby
  // z pamieci kroki Cofnij
  FEffectNoMemory := UndoFreeMemory <
    Int64(FBitmap.Width) * FBitmap.Height * 15 + Int64(128) * 1024 * 1024;
  if FEffectNoMemory then
  begin
    ClearLastEffect;
    FEffectNoMemory := True;
    RefreshEffectBrush;
    Exit;
  end;
  FLastEffectBefore := TBitmap.Create;
  FLastEffectBefore.Assign(Prev);
  FLastEffectAfter := TBitmap.Create;
  FLastEffectAfter.Assign(FBitmap);
  FLastEffectName := OpName;
  FLastEffectUndoStamp := UndoPos;
  FLastEffectStep := effDone;
  FEffectRevertStep := effNone;
  FEffectPaintIn := False;
  RefreshEffectBrush;
end;

// Nowy krok po Cofnij kasuje Ponow, wiec cofniety efekt juz nie wroci (jak
// PruneSources). Wolac, zanim Cofnij znow zapelni Ponow.
procedure TfrmMain.PruneEffectSteps;
begin
  if UndoCanRedo then Exit;
  if FLastEffectStep = effUndone then FLastEffectStep := effNone;
  if FEffectRevertStep = effUndone then FEffectRevertStep := effNone;
end;

// Po Cofnij i Ponow: APos i AOpName to numer i nazwa przestawionego kroku.
procedure TfrmMain.EffectHistoryMoved(APos: Integer; AUndone: Boolean;
  const AOpName: string);
const
  cStep: array[Boolean] of TEffectStep = (effDone, effUndone);
var
  WasApplied: Boolean;
begin
  if FLastEffectBefore = nil then Exit;
  if not LastEffectReady or OpMovesPixels(AOpName) then
  begin
    ClearLastEffect;
    Exit;
  end;
  WasApplied := LastEffectApplied;
  if (FLastEffectStep <> effNone) and (APos = FLastEffectUndoStamp) then
    FLastEffectStep := cStep[AUndone];
  if (FEffectRevertStep <> effNone) and (APos = FEffectRevertStamp) then
    FEffectRevertStep := cStep[AUndone];
  if LastEffectApplied <> WasApplied then
    FEffectPaintIn := WasApplied;
  RefreshEffectBrush;
end;

// Przycisk "Cofnij efekt z calosci": obraz sprzed efektu jako zwykly krok
// historii; bufor zostaje, pedzel przechodzi na wmalowywanie.
procedure TfrmMain.RevertLastEffect;
begin
  FinishEffectStroke;
  if not LastEffectApplied then Exit;
  UndoPush(FBitmap, T('Effect brush') + LabelColon + FLastEffectName);
  PruneEffectSteps;
  FBitmap.Assign(FLastEffectBefore);
  FEffectRevertStamp := UndoPos;
  FEffectRevertStep := effDone;
  FEffectPaintIn := True;
  FRasterPreview := False;
  InvalidatePreviewCache;
  FDirty := True;
  UpdateCaption;
  UpdateUndoStatus;
  RefreshEffectBrush;
  PaintBox.Invalidate;
end;

// Pociagniecie w toku konczy sie przed Cofnij / Ponow z klawiatury.
procedure TfrmMain.FinishEffectStroke;
begin
  if FActiveToolKind = tkEffect then
    (FActiveTool as TEffectBrushTool).EndStroke;
end;

procedure TfrmMain.UpdateEffectItem;
begin
  mnuEffectBrush.Enabled := LastEffectReady;
  if LastEffectReady then
    mnuEffectBrush.Caption := T('Effect brush') + ' (' +
      StringReplace(FLastEffectName, '&', '&&', [rfReplaceAll]) + ')'
  else
    mnuEffectBrush.Caption := T('Effect brush');
end;

procedure TfrmMain.RefreshEffectBrush;
begin
  UpdateEffectItem;
  if (FToolsDlg <> nil) and FToolsDlg.Visible then
    FToolsDlg.RefreshEffect;
end;

// Kawalek obrazu zmieniony w trakcie pociagniecia: poprawiony takze
// w pomniejszonym podgladzie, zeby nie budowac go od nowa przy kazdym ruchu.
// Przy podgladzie wydruku wynik widac po puszczeniu przycisku.
procedure TfrmMain.RefreshStrokeRect(const R: TRect);
var
  S, D: TRect;
  M: Integer;
begin
  if FProofer <> nil then Exit;
  M := Ceil(2 / FZoomFactor);
  S := Rect(Max(0, R.Left - M), Max(0, R.Top - M),
    Min(FBitmap.Width, R.Right + M), Min(FBitmap.Height, R.Bottom + M));
  D := Rect(Round(S.Left * FZoomFactor), Round(S.Top * FZoomFactor),
    Round(S.Right * FZoomFactor), Round(S.Bottom * FZoomFactor));
  if (FScaleCache <> nil) and (FScaleCacheZoom = FZoomFactor) and
     (FScaleCacheHandle = FBitmap.Handle) and
     (D.Right > D.Left) and (D.Bottom > D.Top) then
  begin
    SetStretchBltMode(FScaleCache.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(FScaleCache.Canvas.Handle, 0, 0, nil);
    Winapi.Windows.StretchBlt(FScaleCache.Canvas.Handle, D.Left, D.Top,
      D.Right - D.Left, D.Bottom - D.Top, FBitmap.Canvas.Handle, S.Left, S.Top,
      S.Right - S.Left, S.Bottom - S.Top, SRCCOPY);
  end;
  InvalidatePaintRect(Rect(D.Left - 2, D.Top - 2, D.Right + 2, D.Bottom + 2));
end;

function TfrmMain.UseCustomTitleBar: Boolean;
begin
  Result := False;
end;

function ConfirmSaveDlg(const Msg: string): Integer;
var
  Frm: TForm;
  I: Integer;
begin
  Frm := CreateMessageDialog(Msg, mtConfirmation, [mbYes, mbNo, mbCancel]);
  try
    Frm.Caption := 'Fotografista';
    for I := 0 to Frm.ComponentCount - 1 do
      if Frm.Components[I] is TButton then
        case TButton(Frm.Components[I]).ModalResult of
          mrYes:    TButton(Frm.Components[I]).Caption := T('Yes');
          mrNo:     TButton(Frm.Components[I]).Caption := T('No');
          mrCancel: TButton(Frm.Components[I]).Caption := T('Cancel');
        end;
    Result := Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

// MessageDlg z tytulem "Fotografista" zamiast angielskiego "Warning"/"Confirm"
// z Vcl.Consts i z przetlumaczonymi przyciskami (jak ConfirmSaveDlg).
// Tytul okien MessageDlg: nazwa programu zamiast angielskich slow z Vcl.Consts
// (Information, Error...). Reszta jak System.LoadResString.
function FotoLoadResString(ResStringRec: PResStringRec): string;
var
  Buffer: array[0..4095] of Char;
begin
  if (ResStringRec = @SMsgDlgInformation) or (ResStringRec = @SMsgDlgWarning) or
     (ResStringRec = @SMsgDlgError) or (ResStringRec = @SMsgDlgConfirm) then
    Exit('Fotografista');
  if ResStringRec.Identifier < 64 * 1024 then
    SetString(Result, Buffer,
      LoadString(FindResourceHInstance(ResStringRec.Module^),
        ResStringRec.Identifier, Buffer, Length(Buffer)))
  else
    Result := PChar(ResStringRec.Identifier);
end;

function FotoMessageDlg(const Msg: string; DlgType: TMsgDlgType;
  Buttons: TMsgDlgButtons; DefaultButton: TMsgDlgBtn): Integer;
var
  Frm: TForm;
  I: Integer;
begin
  Frm := CreateMessageDialog(Msg, DlgType, Buttons, DefaultButton);
  try
    Frm.Caption := 'Fotografista';
    for I := 0 to Frm.ComponentCount - 1 do
      if Frm.Components[I] is TButton then
        case TButton(Frm.Components[I]).ModalResult of
          mrYes:    TButton(Frm.Components[I]).Caption := T('Yes');
          mrNo:     TButton(Frm.Components[I]).Caption := T('No');
          mrCancel: TButton(Frm.Components[I]).Caption := T('Cancel');
        end;
    Result := Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

// Blad wczytania obrazu. Brak kodeka: przycisk otwiera w Sklepie Microsoft
// strone tego kodeka (bez Sklepu - te sama strone w przegladarce).
procedure ShowLoadError(E: Exception);
var
  Frm: TForm;
  Id: string;
begin
  if not (E is ENoCodec) then
  begin
    MessageDlg(T('Cannot load image:') + sLineBreak + E.Message, mtError, [mbOK], 0);
    Exit;
  end;
  Id := ENoCodec(E).StoreId;
  Frm := CreateMessageDialog(E.Message, mtInformation, [mbOK, mbCancel], mbOK,
    [T('Open Microsoft Store'), T('Cancel')]);
  try
    Frm.Caption := 'Fotografista';
    if Frm.ShowModal <> mrOk then Exit;
  finally
    Frm.Free;
  end;
  if ShellExecute(0, 'open', PChar('ms-windows-store://pdp/?ProductId=' + Id),
    nil, nil, SW_SHOWNORMAL) <= 32 then
    ShellExecute(0, 'open', PChar('https://apps.microsoft.com/detail/' + Id),
      nil, nil, SW_SHOWNORMAL);
end;

// Uszkodzony plik przy zwyklym otwieraniu (RecoveryNotice, frmRecoverDlg).
// True: komunikat pokazany; ARecover: wybrano Pokaz, co znaleziono. AFilled, AMask: wybrano
// uzupelnienie brakujacej czesci (FillDamagedPhoto), inaczej nil.
function ShowRecoveryNotice(const APath: string; AOpened, AGrayCorner: Boolean;
  out ARecover: Boolean; out AFilled, AMask: TBitmap): Boolean;
var
  Frm: TForm;
  Found, CanFill: Boolean;
  Msg, Leave: string;
  Choice: Integer;
begin
  ARecover := False;
  AFilled := nil;
  AMask := nil;
  CanFill := False;
  Screen.Cursor := crHourGlass;
  try
    if AOpened then
      CanFill := FillDamagedPhoto(APath, Prefs.LoadICCProfile, AGrayCorner,
        AFilled, AMask);
    Found := RecoveryNotice(APath, AOpened, Msg, CanFill);
  finally
    Screen.Cursor := crDefault;
  end;
  Result := Msg <> '';
  if not Found then
  begin
    FreeAndNil(AFilled);
    FreeAndNil(AMask);
  end;
  if not Result then Exit;
  if not Found then
  begin
    MessageDlg(Msg, mtWarning, [mbOK], 0);
    Exit;
  end;
  // otwarte zdjecie zostaje, wiec Anuluj byloby niejasne
  if AOpened then
    Leave := T('Leave unchanged')
  else
    Leave := T('Cancel');
  if CanFill then
    Frm := CreateMessageDialog(Msg + ' ' +
      T('You can fill in the missing part (it will be blurry) or see what was found.'),
      mtWarning, [mbYes, mbOK, mbCancel], mbYes,
      [T('Fill in missing part'), T('Show what was found...'), Leave])
  else
    Frm := CreateMessageDialog(Msg, mtWarning, [mbOK, mbCancel], mbOK,
      [T('Show what was found...'), Leave]);
  try
    Frm.Caption := 'Fotografista';
    Choice := Frm.ShowModal;
  finally
    Frm.Free;
  end;
  ARecover := Choice = mrOk;
  if Choice <> mrYes then
  begin
    FreeAndNil(AFilled);
    FreeAndNil(AMask);
  end;
end;

function SaveExtSupported(const AName: string): Boolean;
var
  E: string;
begin
  E := LowerCase(ExtractFileExt(AName));
  Result := (E = '.bmp') or (E = '.jpg') or (E = '.jpeg') or (E = '.png') or
    (E = '.gif') or (E = '.tif') or (E = '.tiff') or (E = '.webp') or
    (E = '.jpe') or (E = '.jfif') or (E = '.dib');
end;

// Pliki wczytywane przez przetwarzanie wsadowe: formaty zapisu plus
// HEIC/HEIF/AVIF (zdjecia z iPhone'a), RAW i IFF ILBM, zapisywane jako JPEG.
function BatchExtSupported(const AName: string): Boolean;
var
  E: string;
begin
  if IsMacSidecar(AName) then Exit(False);
  E := LowerCase(ExtractFileExt(AName));
  Result := SaveExtSupported(AName) or (E = '.heic') or (E = '.heif') or
    (E = '.avif') or (E = '.jxl') or (E = '.iff') or (E = '.ilbm') or (E = '.lbm') or
    (E = '.tga') or (E = '.scr') or (E = '.koa') or IsDegasExt(E) or
    (E = '.neo') or (E = '.svg') or (E = '.pcd') or (E = '.pcx') or
    (E = '.pcc') or (E = '.pct') or (E = '.pict') or (E = '.pic') or
    IsMacPaintExt(E) or IsRawFile(AName);
end;

// Plik wynikowy wsadu: nazwa (z dopiskami) w folderze docelowym; formaty bez
// zapisu (HEIC/HEIF/AVIF, JPEG XL, RAW, IFF ILBM) jako JPEG. Format wybrany w oknie ma
// pierwszenstwo. Samo kopiowanie nie zmienia formatu.
function BatchDstPath(const Opts: TBatchOptions; const AName: string): string;
var
  E: string;
begin
  Result := IncludeTrailingPathDelimiter(Opts.DstDir) + Opts.Prefix +
    ChangeFileExt(AName, '') + Opts.Suffix + ExtractFileExt(AName);
  if Opts.CopyOnly then Exit;
  E := LowerCase(ExtractFileExt(AName));
  // wybrany format; plik, ktory juz go ma, zostaje przy swoim rozszerzeniu
  // (.jpeg, .jpe, .jfif, .tiff)
  case Opts.OutFormat of
    bfJpeg:
      begin
        if (E <> '.jpg') and (E <> '.jpeg') and (E <> '.jpe') and (E <> '.jfif') then
          Result := ChangeFileExt(Result, '.jpg');
        Exit;
      end;
    bfPng:
      Exit(ChangeFileExt(Result, '.png'));
    bfTiff:
      begin
        if (E <> '.tif') and (E <> '.tiff') then
          Result := ChangeFileExt(Result, '.tif');
        Exit;
      end;
    bfWebP:
      Exit(ChangeFileExt(Result, '.webp'));
  end;
  // SVG, TGA i obrazy retro: PNG (przezroczystosc SVG, ostre piksele retro)
  if (E = '.svg') or (E = '.tga') or (E = '.scr') or (E = '.koa') or
     IsDegasExt(E) or (E = '.neo') or IsMacPaintExt(E) then
    Result := ChangeFileExt(Result, '.png')
  else if not SaveExtSupported(Result) then
    Result := ChangeFileExt(Result, '.jpg');
end;

function PixelFormatBits(pf: TPixelFormat): Integer;
begin
  case pf of
    pf1bit:  Result := 1;
    pf4bit:  Result := 4;
    pf8bit:  Result := 8;
    pf15bit: Result := 15;
    pf16bit: Result := 16;
    pf24bit: Result := 24;
    pf32bit: Result := 32;
  else
    Result := 0;
  end;
end;

procedure LoadExternalStyles;
var
  StyleDir, FileName: string;
  SR: TSearchRec;
begin
  StyleDir := ExtractFilePath(ParamStr(0)) + 'Styles\';
  if not DirectoryExists(StyleDir) then Exit;
  if FindFirst(StyleDir + '*.vsf', faAnyFile, SR) <> 0 then Exit;
  try
    repeat
      FileName := StyleDir + SR.Name;
      try
        TStyleManager.LoadFromFile(FileName);
      except
        // uszkodzony plik lub duplikat nazwy — pomiń, aplikacja startuje dalej
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

const
  // kroki kolka i Powieksz / Pomniejsz (2026-12-16): gesciej niz podmenu,
  // powyzej 100% tylko calkowite krotnosci (piksel = rowny kwadrat)
  ZOOM_STEPS: array[0..14] of Double = (0.05, 0.10, 0.15, 0.25, 1 / 3, 0.5,
    2 / 3, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 12.0, 16.0);

{ ========================================================================= }
{  Theme label colors }
{  Etykiety z usunietym seFont (StyleElements=[seClient,seBorder]) rysuja
{  tekst przez DoDrawNormalText (Vcl.StdCtrls.pas:2842), wiec motyw nie
{  nadaje koloru — zostaje czarny clWindowText. Ustawiamy kolor z motywu
{  recznie, zeby nie tracic kontroli nad rozmiarem fontu. }
{ ========================================================================= }

var
  // kolor, ktory ApplyThemeLabelColors nadaje etykietom w biezacym motywie
  gThemeLabelColor: TColor = clWindowText;
  // tlo, ktore MakeReadoutsOpaque (uTitleBar) nadaje etykietom w biezacym motywie
  gThemeFaceColor: TColor = clBtnFace;

procedure ApplyThemeLabelColors(AContainer: TComponent);
var
  I: Integer;
  C: TComponent;
  Lbl: TLabel;
begin
  if not StyleServices.Enabled then Exit;
  for I := 0 to AContainer.ComponentCount - 1 do
  begin
    C := AContainer.Components[I];
    if C is TLabel then
    begin
      Lbl := TLabel(C);
      if (not (seFont in Lbl.StyleElements)) and (Lbl.Font.Color = clWindowText) then
        Lbl.Font.Color := StyleServices.GetStyleFontColor(sfTextLabelNormal);
    end
    else
      ApplyThemeLabelColors(C);
  end;
end;

// Po zmianie motywu: etykiety z kolorem poprzedniego motywu wracaja do
// clWindowText i dostaja kolor nowego. Wszystkie okna, takze schowane (Retusz,
// Zaznaczenie, okno startowe) - wczesniej napis zostawal np. bialy na jasnym tle.
// Tak samo tlo etykiet nieprzezroczystych (podpowiedz w Retuszu).
procedure RecolorThemeLabels;

  procedure ResetLabels(AContainer: TComponent);
  var
    K: Integer;
    Lbl: TLabel;
  begin
    for K := 0 to AContainer.ComponentCount - 1 do
      if AContainer.Components[K] is TLabel then
      begin
        Lbl := TLabel(AContainer.Components[K]);
        if (not (seFont in Lbl.StyleElements)) and
           (Lbl.Font.Color = gThemeLabelColor) then
          Lbl.Font.Color := clWindowText;
        if (not Lbl.Transparent) and (Lbl.Color = gThemeFaceColor) then
          Lbl.Color := ThemeFace;
      end
      else
        ResetLabels(AContainer.Components[K]);
  end;

var
  I: Integer;
begin
  for I := 0 to Screen.FormCount - 1 do
  begin
    ResetLabels(Screen.Forms[I]);
    ApplyThemeLabelColors(Screen.Forms[I]);
  end;
  gThemeLabelColor := StyleServices.GetStyleFontColor(sfTextLabelNormal);
  gThemeFaceColor := ThemeFace;
  // otwarty panel Zaznaczenie: kreska pod trybem w kolorze nowego motywu
  // i uklad wg nowego rozmiaru czcionki
  if SelDlgInst <> nil then
    SelDlgInst.SyncStatus;
end;

// Komunikaty VCL (MessageDlg, ConfirmSaveDlg - TMessageForm; InputQuery -
// TInputQueryForm) licza wysokosc przyciskow z czcionki komunikatow: 14
// jednostek dialogu (Vcl.Dialogs.pas:6334, 7113), wiec przy Screen.MessageFont
// 12 pt przyciski byly wyzsze niz w reszcie programu. Przycisk dostaje
// domyslna wysokosc TButton (25 px przy 96 DPI, Vcl.StdCtrls.pas:5946), okno
// jest nizsze o roznice; szerokosc i polozenie przyciskow bez zmian.
procedure NormalizeDialogButtons(F: TForm);
var
  I, StdH, D: Integer;
begin
  if (F.ClassName <> 'TMessageForm') and (F.ClassName <> 'TInputQueryForm') then Exit;
  StdH := MulDiv(25, F.CurrentPPI, 96);
  D := 0;
  for I := 0 to F.ControlCount - 1 do
    if (F.Controls[I] is TButton) and (F.Controls[I].Height > StdH) then
    begin
      D := Max(D, F.Controls[I].Height - StdH);
      F.Controls[I].Height := StdH;
    end;
  if D > 0 then
  begin
    F.ClientHeight := F.ClientHeight - D;
    F.Top := F.Top + D div 2;   // okno zostaje wysrodkowane
  end;
end;

procedure TfrmMain.FormActiveChanged(Sender: TObject);
begin
  if Screen.ActiveForm <> nil then
    PrepareForm(Screen.ActiveForm);
end;

procedure TfrmMain.PrepareForm(AForm: TForm);
begin
  NormalizeDialogButtons(AForm);
  ApplyThemeLabelColors(AForm);
  TranslateForm(AForm);
  // uklad z przetlumaczonych tekstow (jak uI18n.TI18nEvents.ActiveFormChanged,
  // ktore ten handler zastepuje) - bez tego okna zostawaly z ukladem
  // policzonym w DoShow dla tekstow EN, a dluzsze tlumaczenia byly obcinane
  if AForm is TFotoForm then
    TFotoForm(AForm).RefitButtons;
  {$IFDEF DEBUG}
  // kontrola ukladu okna po tlumaczeniu i przeliczeniu (uLayoutCheck.pas,
  // wynik w kontrola_ukladu.txt obok EXE); nie przy pomiarze czasu
  if not FWalkTime then
    CheckFormLayout(AForm);
  {$ENDIF}
end;

{ ========================================================================= }
{  Form lifecycle }
{ ========================================================================= }

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  LoadResStringFunc := FotoLoadResString;   // tytuly okien MessageDlg
  Randomize;
  FBitmap := TBitmap.Create;
  FBitmap.PixelFormat := pf24bit;
  FShowSelection := True;
  FMipPyramid := nil;
  FMipLevelBmp := nil;
  FMipLevelIdx := -1;
  FScaleCache := nil;
  FRasterPreview := False;
  FZoomFactor := 1.0;
  FFilePath := '';
  SetImageDpi(96);
  FDirty := False;
  FSelection := TSelection.Create;
  FSelection.OnRepaintReq := SelectionRepaint;
  FSelection.OnCleared := UpdateSelectionStatus;
  FSelPanelOp := soNew;
  FSelActiveOp := soNew;
  FSelOpTimer := TTimer.Create(Self);
  FSelOpTimer.Enabled := False;
  FSelOpTimer.Interval := 30;
  FSelOpTimer.OnTimer := SelOpTimerTick;
  Screen.Cursors[crSelAdd] := CreateSelOpCursor(True);
  Screen.Cursors[crSelSub] := CreateSelOpCursor(False);
  FSelecting := False;
  FSelMode := 'new';
  FSelHandle := hhNone;
  FPanning := False;
  FRetouchBrushSize := 10;
  FRetouchStrength := 100;
  FRetouchTolerance := 20;
  FRetouchSoftness := 0;
  FShadowEdges[False] := 25;   // zamalowane z grubsza
  FShadowEdges[True] := 10;    // probki trafiaja blizej brzegu
  FShadowReach := 50;
  FBrushMode := bmPaint;
  FHealSpotMode := True;
  FProtectCover := True;   // maska ochronna zaczyna od Zakryj
  FForeColor := clBlack;
  FReplaceColor := clYellow;
  FReplaceRetainShading := True;
  FActiveToolKind := tkSelection;
  FPanelErase := True;
  FBrushCursorOn := False;
  FAlphaMask := nil;
  FAlphaDirtyRect := Rect(0, 0, 0, 0);
  FActiveTool := TSelectionTool.Create(Self);
  OnCloseQuery := FormCloseQuery;
  DoubleBuffered := True;
  // PaintBox nieprzezroczysty: Invalidate bez wymazywania tla pod obrazem -
  // po efekcie stary obraz zostaje, az nowy podglad bedzie gotowy (wczesniej
  // tlo migalo na czas przeliczania podgladu, Vcl.Controls.pas:7199-7200).
  // PaintBox = dokladnie wymiary obrazu, PaintBoxPaint wypelnia go w calosci.
  PaintBox.ControlStyle := PaintBox.ControlStyle + [csOpaque];

  UndoInit;
  LoadPrefs;
  UndoSetLimit(Prefs.UndoLimit);
  LoadExternalStyles;
  // zapisanego motywu moze juz nie byc (usuniety z programu albo z folderu
  // Styles): bez komunikatu wyglad Windows, zapamietany zamiast tamtego
  if not TStyleManager.TrySetStyle(ResolveThemeName(Prefs.ThemeName), False) and
     (Prefs.ThemeName <> cThemeAuto) then
    Prefs.ThemeName := 'Windows';
  gThemeLabelColor := StyleServices.GetStyleFontColor(sfTextLabelNormal);
  gThemeFaceColor := ThemeFace;
  Screen.OnActiveFormChange := FormActiveChanged;
  if Prefs.RememberWin and (Prefs.WinLeft >= 0) then
    Position := poDesigned;
  Self.Color := Prefs.CanvasBG;
  StatusBar.UseSystemFont := False;
  StatusBar.Font.Size := Application.DefaultFont.Size;
  FitStatusBarHeight;
  MainMenu.OwnerDraw := True;
  MainMenu.AutoHotkeys := maManual;
  mnuViewSmooth.Checked := Prefs.SmoothPreview;
  mnuViewPixelGrid.Checked := Prefs.PixelGrid;
  RestoreWindowPos(Self);
  RebuildRecentMenu(mnuFile, mnuFileSepRecent, HandleRecentFileClick);
  {$IFDEF DEBUG}
  AddLayoutWalkItem;  // przed InitMenuMeasure - pomiar jak inne pozycje
  {$ENDIF}
  InitMenuMeasure;
  UpdateMenuBarDraw;
  ApplyCanvasGap;
  UpdateStatusBar;
  UpdateMenuState;

  FAppEvents := TApplicationEvents.Create(Self);
  FAppEvents.OnMessage := AppMessage;
  // Plik podany przy uruchomieniu (dwuklik w Eksploratorze, "Otworz za
  // pomoca", przeciagniecie na ikone): wczytany dopiero po pokazaniu okna -
  // komunikat czeka w kolejce, az Application.Run pokaze okno glowne, wiec
  // dopasowanie powiekszenia liczy sie na prawdziwym rozmiarze okna.
  // Pelny ekran z poprzedniego uruchomienia - tez po pokazaniu okna
  // i przed plikiem startowym (dopasowanie na calym ekranie).
  if Prefs.RememberWin and Prefs.WinFullScreen then
    PostMessage(Handle, WM_APP + 2, 0, 0);
  if ParamCount >= 1 then
    PostMessage(Handle, WM_APP + 1, 0, 0);
  PostMessage(Handle, WM_APP + 3, 0, 0);
end;

// Uszkodzony macros.json: komunikat po starcie i od razu zapis makr, ktore
// udalo sie odzyskac.
procedure TfrmMain.WMMacrosNotice(var Msg: TMessage);
var
  S: string;
begin
  S := MacrosTakeNotice;
  if S = '' then Exit;
  MessageDlg(S, mtWarning, [mbOK], 0);
  MacrosSaveToFile;
end;

procedure TfrmMain.WMStartFullScreen(var Msg: TMessage);
begin
  if not FFullScreen then
    mnuViewFullScreenClick(nil);
end;

procedure TfrmMain.WMOpenStartFile(var Msg: TMessage);
var
  P: string;
begin
  P := ExpandFileName(ParamStr(1));
  if SameText(ExtractFileExt(P), cMacroExt) then
    ImportMacro(P)
  else if FileExists(P) then
    LoadImage(P);
end;

// Jedno okno programu (uSingleInstance): drugie uruchomienie przekazuje plik.
// Tu tylko zapis sciezki i odpowiedz - tamten program czeka, a wczytanie i
// pytanie o niezapisane zmiany moga trwac dlugo. Kilka plikow naraz = ostatni.
procedure TfrmMain.WMCopyData(var Msg: TWMCopyData);
var
  P: string;
begin
  if not ReadOpenFileMsg(Msg, P) then
  begin
    inherited;
    Exit;
  end;
  if P <> '' then
    FHandedFile := P;
  PostMessage(Handle, WM_APP + 4, 0, 0);
  Msg.Result := 1;
end;

procedure TfrmMain.WMOpenHandedFile(var Msg: TMessage);
var
  P: string;
begin
  P := FHandedFile;
  FHandedFile := '';
  if IsIconic(Handle) then
    Application.Restore;
  SetForegroundWindow(GetLastActivePopup(Handle));
  // otwarte okno efektu albo pytanie (jak w WMDropFiles) i trwajaca seria:
  // program tylko wychodzi na wierzch, obraz zostaje
  if (P = '') or not IsWindowEnabled(Handle) or FSeriesRunning then Exit;
  if SameText(ExtractFileExt(P), cMacroExt) then
    ImportMacro(P)
  else if FileExists(P) and ConfirmUnsavedChanges then
    LoadImage(P);
end;

// Odstep pierwszej pozycji menu od lewej krawedzi okna.
function MenuBarMargin(ACanvas: TCanvas): Integer;
begin
  Result := ACanvas.TextWidth('0');
end;

// Pozycje paska menu (2026-12-23). Wysokosc paska narzuca system (SM_CYMENU:
// 20 px przy 96 DPI), wiersz czcionki 12 pt jest wyzszy i domyslne rysowanie
// (Vcl.Forms, TMainMenuBarStyleHook.DrawItem) ucinalo dol liter g, y, p, e, a
// z ogonkiem. Nad literami jest zapas, wiec za wysoki wiersz jest dosuniety
// do dolu paska. Kolory przez SetTextColor, nie Font.Color: VCL po zdarzeniu
// wola RestoreDC, a TCanvas uznalby kolor za ustawiony i nastepna pozycja
// bylaby czarna.
procedure TfrmMain.MenuBarDrawItem(Sender: TObject; ACanvas: TCanvas;
  ARect: TRect; State: TOwnerDrawState);
var
  Item: TMenuItem;
  Style: TCustomStyleServices;
  Details: TThemedElementDetails;
  Part: TThemedMenu;
  Gui: TGUIThreadInfo;
  TextCol: TColor;
  R: TRect;
  DC: HDC;
  SaveIdx, LineH: Integer;
  Flags: Cardinal;
begin
  Item := TMenuItem(Sender);
  R := ARect;
  if Item = mnuFile then
    Inc(R.Left, MenuBarMargin(ACanvas));
  LineH := ACanvas.TextHeight('Wg');

  if odDisabled in State then
    Part := tmMenuBarItemDisabled
  else if odSelected in State then
  begin
    // zdarzenie nie rozroznia wskazania i otwartego menu
    Gui := Default(TGUIThreadInfo);
    Gui.cbSize := SizeOf(Gui);
    if (GetKeyState(VK_LBUTTON) < 0) or (GetGUIThreadInfo(GetCurrentThreadId, Gui) and
      (Gui.flags and GUI_POPUPMENUMODE <> 0)) then
      Part := tmMenuBarItemPushed
    else
      Part := tmMenuBarItemHot;
  end
  else
    Part := tmMenuBarItemNormal;

  Style := StyleServices;
  Details := Style.GetElementDetails(Part);
  DC := ACanvas.Handle;
  SaveIdx := SaveDC(DC);
  try
    Style.DrawElement(DC, Details, R);
  finally
    RestoreDC(DC, SaveIdx);
  end;

  if not Style.GetElementColor(Details, ecTextColor, TextCol) then
    TextCol := Style.GetSystemColor(clMenuText);
  SetTextColor(DC, ColorToRGB(TextCol));
  SetBkMode(DC, TRANSPARENT);
  if LineH > R.Height then
    R.Top := R.Bottom - LineH;
  Flags := DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOCLIP;
  if odNoAccel in State then
    Flags := Flags or DT_HIDEPREFIX;
  DrawText(DC, PChar(Item.Caption), Length(Item.Caption), R, Flags);
end;

// Wlasne rysowanie tylko pod motywem; w stylu "Windows" pasek rysuje system.
// Wolane po kazdej zmianie motywu.
procedure TfrmMain.UpdateMenuBarDraw;
var
  I: Integer;
begin
  for I := 0 to MainMenu.Items.Count - 1 do
    if StyleServices.IsSystemStyle then
      MainMenu.Items[I].OnAdvancedDrawItem := nil
    else
      MainMenu.Items[I].OnAdvancedDrawItem := MenuBarDrawItem;
  if HandleAllocated then
    DrawMenuBar(Handle);
end;

procedure TfrmMain.MenuItemMeasure(Sender: TObject; ACanvas: TCanvas;
  var Width, Height: Integer);
begin
  if TMenuItem(Sender).GetParentComponent is TMainMenu then
  begin
    if (Sender = mnuFile) and not StyleServices.IsSystemStyle then
      Inc(Width, MenuBarMargin(ACanvas));
    Exit;
  end;
  if TMenuItem(Sender).IsLine then Exit;
  if TMenuItem(Sender).ShortCut <> scNone then Exit;
  Width := Width + 12 + MulDiv(12, Screen.PixelsPerInch, 96) - 1;
end;

procedure TfrmMain.AssignMenuMeasure(AItem: TMenuItem);
var
  I: Integer;
begin
  if AItem = nil then Exit;
  AItem.OnMeasureItem := MenuItemMeasure;
  for I := 0 to AItem.Count - 1 do
    AssignMenuMeasure(AItem[I]);
end;

procedure TfrmMain.InitMenuMeasure;
begin
  AssignMenuMeasure(MainMenu.Items);
end;

{$IFDEF DEBUG}
// Kontrola ukladu, etap 2 (ZADANIA.md) - tylko build Debug, bez klucza i18n.
// Pozycja w menu Pomoc klika po kolei pozycje menu z listy (kolejnosc jak w
// menu). Okno modalne zamyka timer przez Anuluj (ModalResult = mrCancel) po
// aktywacji, czyli po zapisie kontroli do kontrola_ukladu.txt
// (FormActiveChanged -> CheckFormLayout); okno niemodalne (Wyrzutnia, panele)
// jest chowane po otwarciu. Efekty nie sa stosowane, preferencje zapisuja sie
// tylko po OK. Jezyk i czcionke ustawia sie przed uruchomieniem.
// Kontrola ukladu przechodzi po oknach w kilku motywach i sprawdza tez kolory
// (CheckFormColors); kazde przejscie mozna przerwac klawiszem Esc.
procedure TfrmMain.AddLayoutWalkItem;
var
  Item: TMenuItem;
begin
  Item := TMenuItem.Create(Self);
  Item.Caption := 'Kontrola układu – kilka motywów, około 6 minut';
  Item.OnClick := LayoutWalkClick;
  mnuHelp.Add(Item);
  Item := TMenuItem.Create(Self);
  Item.Caption := 'Kontrola układu – wszystkie motywy, około godziny';
  Item.OnClick := LayoutWalkAllClick;
  mnuHelp.Add(Item);
  Item := TMenuItem.Create(Self);
  Item.Caption := 'Kontrola parametrów – zmień po kolei każdą kontrolkę';
  Item.OnClick := ParamWalkClick;
  mnuHelp.Add(Item);
  Item := TMenuItem.Create(Self);
  Item.Caption := 'Pomiar czasu – zastosuj po kolei każdy efekt';
  Item.OnClick := TimeWalkClick;
  mnuHelp.Add(Item);
end;

// to samo przejscie, ale kazde okno zamyka OK z ustawieniami domyslnymi;
// FinishEffect zapisuje czas efektu, po kazdym efekcie Cofnij. Wynik od
// najwolniejszego w pomiar_czasu.txt obok EXE. Pomijane okna ustawien,
// informacyjne i takie, ktore po OK zapisuja pliki lub preferencje.
procedure TfrmMain.TimeWalkClick(Sender: TObject);
var
  Path: string;
  Sorted: TStringList;
  I: Integer;
begin
  Path := ExtractFilePath(Application.ExeName) + 'pomiar_czasu.txt';
  FTimeLog := TStringList.Create;
  Sorted := TStringList.Create;
  FWalkTime := True;
  try
    LayoutWalkClick(Sender);
    FTimeLog.Sort;  // czasy dopelnione spacjami do stalej szerokosci
    Sorted.Add(Format('Obraz %d x %d, %s', [FBitmap.Width, FBitmap.Height,
      FormatDateTime('yyyy-mm-dd hh:nn', Now)]));
    for I := FTimeLog.Count - 1 downto 0 do
      if not FTimeLog[I].StartsWith('#') then
        Sorted.Add(FTimeLog[I]);
    Sorted.Add('');
    Sorted.Add('Bez pomiaru - przy ustawieniach domyślnych efekt nic nie zmienia ' +
      '(trzeba zmierzyć ręcznie, z przesuniętym suwakiem):');
    for I := 0 to FTimeLog.Count - 1 do
      if FTimeLog[I].StartsWith('#') then
        Sorted.Add('  ' + Copy(FTimeLog[I], 2, MaxInt));
    Sorted.SaveToFile(Path, TEncoding.UTF8);
    MessageDlg(Format('Pomiar czasu: %d efektów.'#13#10'Wynik: %s',
      [FTimeLog.Count, Path]), mtInformation, [mbOK], 0);
  finally
    FWalkTime := False;
    Sorted.Free;
    FreeAndNil(FTimeLog);
  end;
end;

procedure TfrmMain.LayoutWalkAllClick(Sender: TObject);
begin
  FWalkAll := True;
  try
    LayoutWalkClick(Sender);
  finally
    FWalkAll := False;
  end;
end;

// to samo przejscie, ale w kazdym oknie z podgladem przed Anuluj zmieniane sa
// po kolei kontrolki (uParamCheck.pas, wynik w kontrola_parametrow.txt)
procedure TfrmMain.ParamWalkClick(Sender: TObject);
begin
  FWalkParams := True;
  try
    LayoutWalkClick(Sender);
  finally
    FWalkParams := False;
  end;
end;

// Esc przy aktywnym programie przerywa przejscie. Najmlodszy bit = klawisz
// nacisniety od poprzedniego pytania (okno modalne moglo juz zuzyc komunikat).
function TfrmMain.WalkStopped: Boolean;
begin
  if (GetAsyncKeyState(VK_ESCAPE) <> 0) and Application.Active then
    FWalkStop := True;
  Result := FWalkStop;
end;

// zmiana motywu na czas kontroli, bez zapisu w preferencjach
procedure TfrmMain.SetWalkTheme(const AName: string);
begin
  if TStyleManager.ActiveStyle.Name = AName then Exit;
  TStyleManager.TrySetStyle(AName, False);
  RecolorThemeLabels;
  UpdateMenuBarDraw;
  Application.ProcessMessages;
end;

procedure TfrmMain.LayoutWalkTimer(Sender: TObject);
var
  F: TCustomForm;
  I: Integer;
begin
  WalkStopped;
  F := Screen.ActiveForm;
  // Uzytkownik pracuje w innym programie: nowe okno modalne nie dostaje
  // aktywacji i ActiveForm zostaje przy poprzednim - znalezc je i przygotowac
  // tak jak przy aktywacji (tlumaczenie, uklad, kontrola ukladu).
  if (F = nil) or not (fsModal in F.FormState) then
    for I := 0 to Screen.FormCount - 1 do
      if Screen.Forms[I].Visible and (fsModal in Screen.Forms[I].FormState) then
      begin
        F := Screen.Forms[I];
        PrepareForm(Screen.Forms[I]);
        Break;
      end;
  if (F <> nil) and (F <> Self) and (fsModal in F.FormState) then
  begin
    if FWalkParams then
    begin
      FWalkTimer.Enabled := False;  // kontrola trwa sekundy i pompuje komunikaty
      try
        CheckFormParams(F);
      finally
        FWalkTimer.Enabled := True;
      end;
    end;
    if FWalkTheme <> '' then
      CheckFormColors(F);
    if FWalkTime then
      F.ModalResult := mrOk
    else
      F.ModalResult := mrCancel;
    Inc(FWalkClosed);
  end;
end;

procedure TfrmMain.LayoutWalkOne(AItem: TMenuItem);
var
  Before: TList;
  F: TCustomForm;
  J, Depth: Integer;
begin
  Before := TList.Create;
  try
    for J := 0 to Screen.FormCount - 1 do
      if Screen.Forms[J].Visible then
        Before.Add(Screen.Forms[J]);
    Depth := UndoDepth;
    FWalkTimer.Enabled := True;
    try
      AItem.Click;
    finally
      FWalkTimer.Enabled := False;
    end;
    Application.ProcessMessages;
    // pomiar czasu: efekt zastosowany - przywrocic obraz przed nastepnym
    if FWalkTime and (UndoDepth > Depth) then
      mnuEditUndoClick(nil);
    // okno niemodalne otwarte przez pozycje - schowac (sprawdzone przy aktywacji)
    for J := Screen.FormCount - 1 downto 0 do
    begin
      F := Screen.Forms[J];
      if (F <> Self) and F.Visible and (Before.IndexOf(F) < 0) then
      begin
        if FWalkTheme <> '' then
          CheckFormColors(F);
        F.Hide;
        Inc(FWalkClosed);
      end;
    end;
  finally
    Before.Free;
  end;
end;

procedure TfrmMain.LayoutWalkMenu(AItem: TMenuItem; Names, Done: TStringList;
  var Clicked, Skipped: Integer);
var
  I: Integer;
  It: TMenuItem;
  N: string;
begin
  for I := 0 to AItem.Count - 1 do
  begin
    if WalkStopped then Exit;
    It := AItem[I];
    if It.Count > 0 then
    begin
      LayoutWalkMenu(It, Names, Done, Clicked, Skipped);
      Continue;
    end;
    if not Assigned(It.OnClick) then Continue;
    N := MethodName(TMethod(It.OnClick).Code);
    if (N = '') or (Names.IndexOf(N) < 0) or (Done.IndexOf(N) >= 0) then Continue;
    // pomiar czasu: bez okien ustawien, informacyjnych i zapisujacych pliki
    if FWalkTime and (N.StartsWith('mnuSettings', True) or
      (Pos(',' + LowerCase(N) + ',', ',mnubatchclick,mnufileinfoclick,' +
       'mnuhistogramclick,mnuhelpaboutclick,mnuhelpshortcutsclick,' +
       'mnulauncherclick,mnutoolspanelclick,mnuselpanelclick,' +
       'mnuselsizeclick,mnutimelapseclick,mnuwatermarkclick,') > 0)) then Continue;
    Done.Add(N);
    if not It.Enabled then
    begin
      Inc(Skipped);
      Continue;
    end;
    Inc(Clicked);
    LayoutWalkOne(It);
    // okno Interfejs po Anuluj przywraca motyw z preferencji
    if FWalkTheme <> '' then
      SetWalkTheme(FWalkTheme);
  end;
end;

procedure TfrmMain.LayoutWalkClick(Sender: TObject);
var
  Names, Done, Log: TStringList;
  Clicked, Skipped, LogBefore, OkCnt, BadCnt, I: Integer;
  Path, Missing, Msg, OldTheme, OldCaption, Theme, ThemesDone: string;
  Themes: TArray<string>;
  ThemeNo: Integer;
  Started, PerTheme: TDateTime;
begin
  if (FBitmap = nil) or (FBitmap.Width = 0) then
  begin
    MessageDlg('Kontrola układu: najpierw otwórz zdjęcie.', mtInformation, [mbOK], 0);
    Exit;
  end;
  Path := ExtractFilePath(Application.ExeName) + 'kontrola_ukladu.txt';
  Names := TStringList.Create;
  Done := TStringList.Create;
  Log := TStringList.Create;
  try
    if FileExists(Path) then
      Log.LoadFromFile(Path, TEncoding.UTF8);
    LogBefore := Log.Count;

    Names.CaseSensitive := False;
    Names.Sorted := True;
    Names.Duplicates := dupIgnore;
    // pozycje menu z oknami (lista zaakceptowana 2026-11-08; bez Testu
    // wydajnosci - uruchamia pomiar)
    Names.CommaText :=
      'mnuAGA256Click,mnuAmigaBGClick,mnuAmigaBGSClick,mnuAmigaGradientAgonyClick,' +
      'mnuAmigaGradientClick,mnuArcClick,mnuBWClick,mnuBarrelClick,' +
      'mnuBatchClick,mnuBlendClick,mnuBlurClick,mnuBokehClick,' +
      'mnuBrightnessClick,mnuC64Click,mnuCMYKClick,mnuCharcoalClick,' +
      'mnuComicClick,mnuContrastClick,mnuCrossProcessClick,mnuCrosshatchClick,' +
      'mnuDiceClick,mnuDuotoneClick,mnuEHBClick,mnuEdgeClick,' +
      'mnuEmbossClick,mnuEmergoClick,mnuEngravingClick,mnuFilmGrainClick,mnuAutochromeClick,' +
      'mnuFisheyeClick,mnuMacintoshClick,mnuGameBoyClick,mnuGammaClick,mnuGlitchClick,' +
      'mnuGlowClick,mnuHDR1Click,mnuHDR2Click,mnuHSBClick,mnuSelectiveColourClick,' +
      'mnuHalftoneClick,mnuImageFromDiceClick,mnuLevelsClick,mnuCurvesClick,mnuShadowHighClick,mnuLineRasterClick,' +
      'mnuLinocut2Click,mnuLinocutClick,mnuMagicWBClick,mnuMakietaClick,' +
      'mnuNESClick,mnuOCS32Click,mnuObrysClick,mnuOleoClick,' +
      'mnuPerspectiveClick,mnuPixelateClick,mnuPoissonClick,mnuPolarClick,' +
      'mnuQuadtoneClick,mnuQuantizeClick,mnuRasterKrzyzowyClick,mnuRasterPunktowyClick,' +
      'mnuRastrCMYKClick,mnuReliefClick,mnuRemoveBackgroundClick,mnuRemoveHazeClick,mnuResizeClick,' +
      'mnuResizeCropClick,mnuRisoClick,mnuRisoV3Click,mnuDuplicatorClick,' +
      'mnuScreenPrintClick,mnuSelSizeClick,mnuSelColorRangeClick,mnuSepiaClick,mnuSettingsInterfaceClick,' +
      'mnuSettingsLangClick,mnuSettingsPerformanceClick,mnuSettingsQualityClick,mnuSharpenClick,mnuClarityClick,' +
      'mnuSolarizeClick,mnuStencilClick,mnuStereogramClick,mnuStippleClick,' +
      'mnuStraightenClick,mnuSwirlClick,mnuTilesClick,mnuTimelapseClick,' +
      'mnuTintClick,mnuTritoneClick,mnuTshirtClick,mnuVignetteClick,mnuSpotlightClick,mnuGrayMixClick,mnuColorKeyClick,mnuWB1Click,mnuWB2Click,mnuHAM6Click,mnuHAM8Click,mnuStarFilterClick,mnuAsciiArtClick,mnuRadialBlurClick,mnuMotionBlurClick,mnuWindClick,mnuMosaicClick,mnuAutoCorrectClick,mnuOldPrintClick,mnuFingerClick,mnuCanvasSizeClick,mnuChangeDpiClick,mnuColorBalanceClick,mnuLutClick,mnuPhotoLookClick,mnuAssignProfileClick,mnuChromaAberClick,' +
      'mnuWB256Click,mnuWBClick,mnuWaterRippleClick,mnuWatermarkClick,' +
      'mnuHideMessageClick,mnuRecoverClick,mnuExifFrameClick,mnuPhotoPrintClick,' +
      'mnuZXSpectrumClick,mnuFileInfoClick,mnuHistogramClick,mnuHelpAboutClick,' +
      'mnuHelpShortcutsClick,mnuLauncherClick,mnuToolsPanelClick,mnuSelPanelClick';
    Done.CaseSensitive := False;
    Done.Sorted := True;
    Done.Duplicates := dupIgnore;

    if FWalkParams then
      ParamCheckStart;
    FWalkClosed := 0;
    Clicked := 0;
    Skipped := 0;
    WalkStopped;          // zuzywa Esc nacisniety przed startem
    FWalkStop := False;
    ThemesDone := '';
    OldTheme := TStyleManager.ActiveStyle.Name;
    // Kontrola ukladu: motyw biezacy, potem ciemny, jasny i kolorowy (kazdy raz);
    // kontrola parametrow i pomiar czasu tylko w biezacym, bez kolorow
    if FWalkParams or FWalkTime then
      Themes := ['']
    else if FWalkAll then
      Themes := TStyleManager.StyleNames
    else
    begin
      Themes := [OldTheme];
      for Theme in TArray<string>.Create('Windows11 Modern Dark',
        'Windows11 Modern Light', 'Stellar') do
        if Theme <> OldTheme then
          Themes := Themes + [Theme];
    end;
    OldCaption := Caption;
    ThemeNo := 0;
    Started := Now;
    PerTheme := 90 / SecsPerDay;   // zmierzone: 84 s na motyw; potem srednia
    // komputer nie usypia i nie wygasza ekranu w trakcie testu
    SetThreadExecutionState(ES_CONTINUOUS or ES_SYSTEM_REQUIRED or ES_DISPLAY_REQUIRED);
    FWalkTimer := TTimer.Create(nil);
    try
      FWalkTimer.Enabled := False;
      FWalkTimer.Interval := 700;
      FWalkTimer.OnTimer := LayoutWalkTimer;
      for Theme in Themes do
      begin
        if FWalkStop then Break;
        if Theme <> '' then
        begin
          Inc(ThemeNo);
          // na pasku tytulu i na pasku zadan: ile zostalo, razem z biezacym
          Caption := Format('Zostało motywów: %d z %d, około %d min (Esc przerywa)',
            [Length(Themes) - ThemeNo + 1, Length(Themes),
             Ceil(PerTheme * (Length(Themes) - ThemeNo + 1) * MinsPerDay)]);
          SetWalkTheme(Theme);
          if TStyleManager.ActiveStyle.Name <> Theme then Continue;
          ThemesDone := ThemesDone + '|' + Theme + '|';
          FWalkTheme := Theme;
          // panele otwarte podczas zmiany motywu
          for I := 0 to Screen.FormCount - 1 do
            CheckFormColors(Screen.Forms[I]);
        end;
        Done.Clear;
        LayoutWalkMenu(MainMenu.Items, Names, Done, Clicked, Skipped);
        if ThemeNo > 0 then
          PerTheme := (Now - Started) / ThemeNo;
      end;
    finally
      SetThreadExecutionState(ES_CONTINUOUS);
      Caption := OldCaption;
      FreeAndNil(FWalkTimer);
      FWalkTheme := '';
      SetWalkTheme(OldTheme);
    end;

    Missing := '';
    for I := 0 to Names.Count - 1 do
      if (not FWalkStop) and (Done.IndexOf(Names[I]) < 0) then
        Missing := Missing + ' ' + Names[I];

    Log.Clear;
    if FileExists(Path) then
      Log.LoadFromFile(Path, TEncoding.UTF8);
    OkCnt := 0;
    BadCnt := 0;
    for I := LogBefore to Log.Count - 1 do
      if Copy(Log[I], 1, 4) = '[OK]' then
        Inc(OkCnt)
      else if Copy(Log[I], 1, 1) = '[' then
        Inc(BadCnt);

    Msg := Format('Kontrola układu: kliknięte pozycje %d, wyłączone (pominięte) %d, ' +
      'zamknięte okna %d.'#13#10'Nowe wpisy w logu: bez uwag %d, z uwagami %d.' +
      #13#10'Log: %s', [Clicked, Skipped, FWalkClosed, OkCnt, BadCnt, Path]);
    if ThemesDone <> '' then
      Msg := Msg + #13#10'Motywy: ' +
        ThemesDone.Trim(['|']).Replace('||', ', ');
    if FWalkStop then
      Msg := 'Przerwane klawiszem Esc.'#13#10 + Msg;
    if Missing <> '' then
      Msg := Msg + #13#10'Nie znalezione w menu:' + Missing;
    if FWalkParams then
      Msg := ParamCheckSummary + #13#10#13#10 + Msg;
    if not FWalkTime then  // pomiar czasu ma wlasne podsumowanie
      MessageDlg(Msg, mtInformation, [mbOK], 0);
  finally
    Log.Free;
    Done.Free;
    Names.Free;
  end;
end;
{$ENDIF}

// Odstep miedzy paskiem menu a polem obrazu (wczesniej obraz zaczynal sie
// tuz pod paskiem i litery menu stykaly sie ze zdjeciem). Pas ma kolor tla
// okna = tla pola obrazu (Prefs.CanvasBG); wysokosc z czcionki.
procedure TfrmMain.ApplyCanvasGap;
begin
  ScrollBox.AlignWithMargins := True;
  ScrollBox.Margins.SetBounds(0, RowGap, 0, 0);
end;

procedure TfrmMain.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
var
  Res: Integer;
begin
  // zamkniecie dopiero po wyjsciu z petli serii (EndSeries)
  if FSeriesRunning then
  begin
    CanClose := False;
    if FotoMessageDlg(T('Photos are still being processed. Stop and close the program?'),
      mtConfirmation, [mbYes, mbNo], mbNo) = mrYes then
    begin
      FCloseAfterSeries := True;
      FBatchAbort := True;
      AbortTimelapse;
    end;
    Exit;
  end;
  if not FDirty then Exit;
  Res := ConfirmSaveDlg(T('The image has not been saved.') + #13#10 +
    T('Do you want to save your changes before closing?'));
  case Res of
    mrYes:
      begin
        mnuFileSaveAsClick(Self);
        CanClose := not FDirty;
      end;
    mrNo:
      CanClose := True;
    mrCancel:
      CanClose := False;
  end;
end;

procedure TfrmMain.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Prefs.WinFullScreen := FFullScreen;
  if FFullScreen then
  begin
    // zapamietac okno sprzed pelnego ekranu, nie caly ekran bez ramki
    Prefs.WinMaximized := FPreFSState = wsMaximized;
    Prefs.WinLeft := FPreFSBounds.Left;
    Prefs.WinTop := FPreFSBounds.Top;
    Prefs.WinWidth := FPreFSBounds.Width;
    Prefs.WinHeight := FPreFSBounds.Height;
    SavePrefs;
  end
  else
    SaveWindowPos(Self);
  Action := caFree;
end;

procedure TfrmMain.FormDestroy(Sender: TObject);
begin
  // Od tej chwili nic nie moze siegnac po obraz: spozniona zmiana rozmiaru
  // odswiezala pasek stanu ze zwolnionej bitmapy (2026-12-23, blad przy
  // zamykaniu programu).
  OnResize := nil;
  Screen.OnActiveFormChange := nil;
  if HandleAllocated then
    DragAcceptFiles(Handle, False);
  if FMenuTipTimer <> nil then
    FMenuTipTimer.Enabled := False;
  FScaleCache.Free;
  FPrevPeekBmp.Free;
  FProofBmp.Free;
  FProofer.Free;
  FBacking.Free;
  FMipLevelBmp.Free;
  FMipPyramid.Free;
  FActiveTool := nil;
  FAlphaMask.Free;
  FBatchPrintMask.Free;
  FProtMask.Free;
  FreeAndNil(FBitmap);
  FreeAndNil(FLastEffectBefore);
  FreeAndNil(FLastEffectAfter);
  FreeAndNil(FTempBase);
  DropShadow;
  ClearSources;
  FPasteOriginal.Free;
  FSelection.Free;
  FSaveDirs.Free;
end;

// Dymek nie zalezy od zdarzen myszy ani od WM_KEYUP (gubionego, gdy w tym
// czasie zmieni sie okno): zegar sam sprawdza klawisz i polozenie kursora.
procedure TfrmMain.PeekStart;
begin
  if FPeekTimer = nil then
  begin
    FPeek := THintWindow.Create(Self);
    FPeekTimer := TTimer.Create(Self);
    FPeekTimer.Interval := 30;
    FPeekTimer.OnTimer := PeekTick;
  end;
  FPeekTimer.Enabled := True;
  PeekTick(nil);
end;

// Poprzedni stan pod klawiszem P (2026-12-20): sam widok, bez Cofnij/Ponow -
// historia, zaznaczenie i znacznik zmian zostaja nietkniete. Kopia przez
// Assign (VCL dzieli obraz do pierwszej zmiany, wiec tania), zeby Cofnij
// w trakcie nie zostawilo wskaznika na zwolniona bitmape. Tylko gdy
// poprzedni stan ma ten sam rozmiar (po kadrowaniu czy obrocie nie ma
// czego nalozyc w tym samym miejscu). Mysz nad obrazem wylaczona, zeby
// narzedzie nie dzialalo na niewidocznym obrazie. Koniec jak przy I: zegar
// sam sprawdza klawisz (WM_KEYUP bywa gubione).
procedure TfrmMain.PrevStart;
var
  B: TBitmap;
begin
  if FPrevPeekBmp <> nil then Exit;
  if (FBitmap = nil) or (FBitmap.Width = 0) then Exit;
  B := UndoPeekTop;
  if (B = nil) or (B.Width <> FBitmap.Width) or (B.Height <> FBitmap.Height) then
    Exit;
  FPrevPeekBmp := TBitmap.Create;
  FPrevPeekBmp.Assign(B);
  FPrevDepth := UndoDepth;
  if FPrevTimer = nil then
  begin
    FPrevTimer := TTimer.Create(Self);
    FPrevTimer.Interval := 30;
    FPrevTimer.OnTimer := PrevTick;
  end;
  FPrevTimer.Enabled := True;
  PaintBox.Enabled := False;
  PaintBox.Invalidate;
end;

procedure TfrmMain.PrevStop;
begin
  if FPrevTimer <> nil then
    FPrevTimer.Enabled := False;
  if FPrevPeekBmp = nil then Exit;
  FreeAndNil(FPrevPeekBmp);
  PaintBox.Enabled := True;
  PaintBox.Invalidate;
end;

procedure TfrmMain.PrevTick(Sender: TObject);
begin
  if (GetAsyncKeyState(Ord('P')) >= 0) or not Application.Active or
     (Application.ModalLevel <> 0) or (UndoDepth <> FPrevDepth) or
     (FPrevPeekBmp = nil) or (FPrevPeekBmp.Width <> FBitmap.Width) or
     (FPrevPeekBmp.Height <> FBitmap.Height) then
    PrevStop;
end;

procedure TfrmMain.InvalidateLassoPath;
var
  I, MinX, MinY, MaxX, MaxY: Integer;
begin
  if Length(FLassoPts) = 0 then Exit;
  MinX := FLassoPts[0].X; MaxX := MinX;
  MinY := FLassoPts[0].Y; MaxY := MinY;
  for I := 1 to High(FLassoPts) do
  begin
    if FLassoPts[I].X < MinX then MinX := FLassoPts[I].X;
    if FLassoPts[I].X > MaxX then MaxX := FLassoPts[I].X;
    if FLassoPts[I].Y < MinY then MinY := FLassoPts[I].Y;
    if FLassoPts[I].Y > MaxY then MaxY := FLassoPts[I].Y;
  end;
  for I := 0 to High(FLassoSmartPreview) do
  begin
    if FLassoSmartPreview[I].X < MinX then MinX := FLassoSmartPreview[I].X;
    if FLassoSmartPreview[I].X > MaxX then MaxX := FLassoSmartPreview[I].X;
    if FLassoSmartPreview[I].Y < MinY then MinY := FLassoSmartPreview[I].Y;
    if FLassoSmartPreview[I].Y > MaxY then MaxY := FLassoSmartPreview[I].Y;
  end;
  if FLassoCursorOn then
  begin
    MinX := Min(MinX, FLassoCursor.X); MaxX := Max(MaxX, FLassoCursor.X);
    MinY := Min(MinY, FLassoCursor.Y); MaxY := Max(MaxY, FLassoCursor.Y);
  end;
  InvalidatePaintRect(Rect(
    Round(MinX * FZoomFactor) - 10, Round(MinY * FZoomFactor) - 10,
    Round(MaxX * FZoomFactor) + 11, Round(MaxY * FZoomFactor) + 11));
end;

// True, gdy klikniecie (sciezka otwarta) albo puszczenie przycisku (odreczna
// petla) zamknie lasso: koniec do 8 px na ekranie od punktu startowego.
// Petla odreczna musi sie przedtem oddalic od startu o 24 px - inaczej
// zamykalby ja juz pierwszy ruch myszy.
function TfrmMain.LassoCloseHover: Boolean;
var
  I, N: Integer;
  Pt: TPoint;
  Away: Boolean;
begin
  Result := False;
  N := Length(FLassoPts);
  if not FLassoDrawing or (N < 3) then Exit;
  if FLassoDragging then
  begin
    Away := False;
    for I := 1 to N - 1 do
      if Hypot((FLassoPts[I].X - FLassoPts[0].X) * FZoomFactor,
               (FLassoPts[I].Y - FLassoPts[0].Y) * FZoomFactor) > 24 then
      begin
        Away := True;
        Break;
      end;
    if not Away then Exit;
    Pt := FLassoPts[N - 1];
  end
  else
  begin
    if not FLassoCursorOn then Exit;
    Pt := FLassoCursor;
  end;
  Result := Hypot((Pt.X - FLassoPts[0].X) * FZoomFactor,
                  (Pt.Y - FLassoPts[0].Y) * FZoomFactor) <= 8;
end;

// Kwadracik nad punktem startowym jak w PhotoImpakcie: widoczny tylko wtedy,
// gdy klikniecie / puszczenie zamknie lasso; odrysowanie tylko przy zmianie.
procedure TfrmMain.UpdateLassoHover;
var
  NowHover: Boolean;
  SX, SY: Integer;
begin
  NowHover := LassoCloseHover;
  if NowHover = FLassoHover then Exit;
  FLassoHover := NowHover;
  if Length(FLassoPts) = 0 then Exit;
  SX := Round(FLassoPts[0].X * FZoomFactor);
  SY := Round(FLassoPts[0].Y * FZoomFactor);
  InvalidatePaintRect(Rect(SX - 10, SY - 10, SX + 11, SY + 11));
end;

// Zamkniecie lassa: rasteryzacja wielokata do regionu (dawniej w MouseUp).
procedure TfrmMain.FinishLassoDrawing;
var
  Anchors: TArray<Integer>;
  Segs: TArray<TPathSegment>;
  ClosePath: TArray<TPoint>;
  I, J, AnchorCount, StartIdx, EndIdx, MidCount: Integer;
  IsSmart: Boolean;
  OldSelR: TRect;
begin
  if not FLassoDrawing then Exit;
  InvalidateLassoPath;
  OldSelR := SelectionScreenRect;
  IsSmart := FLassoSmart;
  FLassoDrawing := False;
  FLassoDragging := False;
  FLassoCursorOn := False;
  FLassoHover := False;
  FLassoSmart := False;
  FLassoSmartPreview := nil;
  FSelecting := False;
  FSelMode := 'new';

  if IsSmart and (Length(FLassoAnchors) >= 2) then
  begin
    // Domkniecie Smart lasso: odcinek po krawedzi z ostatniej kotwicy do startu
    ClosePath := ComputeSmartPath(FBitmap,
      FLassoPts[High(FLassoPts)], FLassoPts[0], FSelection.SmartRange);
    if Length(ClosePath) > 0 then
    begin
      StartIdx := Length(FLassoPts);
      SetLength(FLassoPts, StartIdx + Length(ClosePath));
      for I := 0 to High(ClosePath) do
        FLassoPts[StartIdx + I] := ClosePath[I];
    end;
  end;

  if Length(FLassoPts) >= 3 then
  begin
    if (FSelActiveOp in [soAdd, soSub]) and FSelection.Active then
    begin
      FSelection.CombineWithPolygon(FLassoPts, FBitmap.Width, FBitmap.Height,
        FSelActiveOp);
      FSelUndoDepth := UndoPos;
    end
    else
    begin
      // Odfiltrowanie duplikatow i blednych indeksow kotwic (np. podwojny klik
      // w ten sam piksel, gdzie punkt nie byl dopisany, a kotwica tak).
      SetLength(Anchors, Length(FLassoAnchors));
      AnchorCount := 0;
      for I := 0 to High(FLassoAnchors) do
      begin
        if (FLassoAnchors[I] < 0) or (FLassoAnchors[I] > High(FLassoPts)) then
          Continue;
        if (AnchorCount > 0) and (Anchors[AnchorCount - 1] = FLassoAnchors[I]) then
          Continue;
        Anchors[AnchorCount] := FLassoAnchors[I];
        Inc(AnchorCount);
      end;
      if AnchorCount = 0 then
      begin
        SetLength(Anchors, 1);
        Anchors[0] := 0;
        AnchorCount := 1;
      end
      else
        SetLength(Anchors, AnchorCount);

      SetLength(Segs, AnchorCount);
      for I := 0 to AnchorCount - 1 do
      begin
        StartIdx := Anchors[I];
        if I < AnchorCount - 1 then
          EndIdx := Anchors[I + 1]
        else
          EndIdx := Length(FLassoPts);
        Segs[I].Anchor := FLassoPts[StartIdx];
        MidCount := EndIdx - StartIdx - 1;
        if MidCount > 0 then
        begin
          if IsSmart and (I < Length(FLassoSegKinds)) and
             (FLassoSegKinds[I] = skSmart) then
            Segs[I].Kind := skSmart
          else
            Segs[I].Kind := skFreehand;
          SetLength(Segs[I].MidPts, MidCount);
          for J := 0 to MidCount - 1 do
            Segs[I].MidPts[J] := FLassoPts[StartIdx + 1 + J];
        end
        else
        begin
          if IsSmart and (I < Length(FLassoSegKinds)) and
             (FLassoSegKinds[I] = skSmart) then
            Segs[I].Kind := skSmart
          else
            Segs[I].Kind := skStraight;
          Segs[I].MidPts := nil;
        end;
      end;

      FSelection.SetRegionFromSegments(Segs, FBitmap.Width, FBitmap.Height);
      FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
    end;
  end;
  FLassoPts := nil;
  FLassoAnchors := nil;
  FLassoSegKinds := nil;
  InvalidatePaintRect(OldSelR);
  if FSelection.Active and FSelection.IsValid then
    InvalidatePaintRect(SelectionScreenRect);
  UpdateStatusBar;
  UpdateSelectionCursor;
end;

// Esc, PPM, zmiana narzedzia albo ksztaltu w trakcie rysowania lassa.
procedure TfrmMain.CancelLassoDrawing;
begin
  if not FLassoDrawing then Exit;
  InvalidateLassoPath;
  FLassoDrawing := False;
  FLassoDragging := False;
  FLassoCursorOn := False;
  FLassoHover := False;
  FLassoSmart := False;
  FLassoSmartPreview := nil;
  FSelecting := False;
  FSelMode := 'new';
  FLassoPts := nil;
  FLassoAnchors := nil;
  FLassoSegKinds := nil;
end;

// Backspace: najpierw odreczny kawalek za ostatnim punktem, potem sam punkt.
procedure TfrmMain.LassoBackspace;
var
  Last: Integer;
begin
  if not FLassoDrawing or FLassoDragging then Exit;
  if Length(FLassoAnchors) = 0 then
  begin
    CancelLassoDrawing;
    Exit;
  end;
  InvalidateLassoPath;
  FLassoSmartPreview := nil;
  if FLassoSmart then
  begin
    if Length(FLassoAnchors) <= 1 then
    begin
      CancelLassoDrawing;
      Exit;
    end;
    // Cofniecie do poprzedniej kotwicy razem z odcinkiem smart
    SetLength(FLassoAnchors, Length(FLassoAnchors) - 1);
    SetLength(FLassoSegKinds, Length(FLassoAnchors));
    Last := FLassoAnchors[High(FLassoAnchors)];
    SetLength(FLassoPts, Last + 1);
    UpdateLassoHover;
    Exit;
  end;
  Last := FLassoAnchors[High(FLassoAnchors)];
  if High(FLassoPts) > Last then
    SetLength(FLassoPts, Last + 1)
  else
  begin
    SetLength(FLassoPts, Last);
    SetLength(FLassoAnchors, Length(FLassoAnchors) - 1);
  end;
  if Length(FLassoPts) = 0 then
    CancelLassoDrawing
  else
    UpdateLassoHover;
end;

// Tryb dla zaczynanego kawalka: przytrzymane A / S, inaczej wybor z panelu.
function TfrmMain.EffectiveSelOp: TSelectionOp;
var
  CtrlDown, AltDown: Boolean;
begin
  CtrlDown := GetAsyncKeyState(VK_CONTROL) < 0;
  AltDown := GetAsyncKeyState(VK_MENU) < 0;
  if (not CtrlDown) and (not AltDown) and Application.Active and
     (Application.ModalLevel = 0) and not (Screen.ActiveControl is TCustomEdit) then
  begin
    if GetAsyncKeyState(Ord('A')) < 0 then Exit(soAdd);
    if GetAsyncKeyState(Ord('S')) < 0 then Exit(soSub);
  end;
  Result := FSelPanelOp;
end;

function TfrmMain.GetSelectionOp: TSelectionOp;
begin
  Result := FSelPanelOp;
end;

procedure TfrmMain.SetSelectionOp(AOp: TSelectionOp);
begin
  FSelPanelOp := AOp;
  UpdateSelectionCursor;
end;

// Screen.Cursor, bo nad zaznaczeniem zaslania PaintBox.Cursor.
procedure TfrmMain.UpdateSelectionCursor;
var
  Op: TSelectionOp;
  Scr, Pt: TPoint;
  IX, IY: Double;
begin
  if FPanning or (FActiveToolKind <> tkSelection) then Exit;
  if FSelecting or FLassoDrawing then Exit;
  Scr := Mouse.CursorPos;
  Pt := PaintBox.ScreenToClient(Scr);
  // tylko nad widoczna czescia obrazu, nie nad panelem lezacym na nim
  if (FindVCLWindow(Scr) <> PaintBox.Parent) or
     not System.Types.PtInRect(PaintBox.ClientRect, Pt) then
  begin
    Screen.Cursor := crDefault;
    Exit;
  end;
  Op := EffectiveSelOp;
  if Op = soAdd then
    Screen.Cursor := crSelAdd
  else if Op = soSub then
  begin
    if FSelection.Active then
      Screen.Cursor := crSelSub
    else
      Screen.Cursor := crNo;
  end
  else if FSelection.Active and (FZoomFactor > 0) then
  begin
    IX := Pt.X / FZoomFactor;
    IY := Pt.Y / FZoomFactor;
    Screen.Cursor := FSelection.CursorForHandle(
      FSelection.HitTest(IX, IY, FZoomFactor));
  end
  else
    Screen.Cursor := crDefault;
end;

procedure TfrmMain.SelOpTimerTick(Sender: TObject);
begin
  if (not Application.Active) or (Application.ModalLevel <> 0) or
     ((GetAsyncKeyState(Ord('A')) >= 0) and (GetAsyncKeyState(Ord('S')) >= 0)) then
  begin
    FSelOpTimer.Enabled := False;
    UpdateSelectionCursor;
  end;
end;

// Screen.Cursor dziala w calym programie: poza obrazem zwykla strzalka, inaczej
// plus / minus zostawalby nad menu i panelami.
procedure TfrmMain.PaintBoxMouseLeave(Sender: TObject);
begin
  if not FPanning then
    Screen.Cursor := crDefault;
end;

function TfrmMain.CombineScreenRect: TRect;
var
  L, T, R, B: Integer;
begin
  L := Round(Min(FCombineX1, FCombineX2) * FZoomFactor);
  T := Round(Min(FCombineY1, FCombineY2) * FZoomFactor);
  R := Round(Max(FCombineX1, FCombineX2) * FZoomFactor);
  B := Round(Max(FCombineY1, FCombineY2) * FZoomFactor);
  Result := Rect(L - 4, T - 4, R + 5, B + 5);
end;

// Esc, PPM, Cofnij, zmiana narzedzia: znika tylko rysowany kawalek.
procedure TfrmMain.CancelCombine;
var
  R: TRect;
begin
  if not FCombineActive then Exit;
  R := CombineScreenRect;
  FCombineActive := False;
  FSelecting := False;
  FSelMode := 'new';
  InvalidatePaintRect(R);
end;

procedure TfrmMain.PeekStop;
begin
  if FPeekTimer <> nil then
    FPeekTimer.Enabled := False;
  if FPeek <> nil then
    FPeek.ReleaseHandle;
  FPeekText := '';
end;

procedure TfrmMain.PeekTick(Sender: TObject);
var
  Pt, P: TPoint;
  IX, IY: Integer;
  C: TColor;
  A: Byte;
  S: string;
  R: TRect;
begin
  if (GetAsyncKeyState(Ord('I')) >= 0) or not Application.Active or
     (Application.ModalLevel <> 0) then
  begin
    PeekStop;
    Exit;
  end;

  // tylko nad widoczna czescia obrazu (nie nad panelem lezacym na nim)
  Pt := Mouse.CursorPos;
  P := PaintBox.ScreenToClient(Pt);
  IX := -1;
  IY := -1;
  if (FBitmap.Width > 0) and (FindVCLWindow(Pt) = PaintBox.Parent) and
     (P.X >= 0) and (P.Y >= 0) and (P.X < PaintBox.Width) and
     (P.Y < PaintBox.Height) then
  begin
    IX := Trunc(P.X / FZoomFactor);
    IY := Trunc(P.Y / FZoomFactor);
  end;
  if (IX < 0) or (IX >= FBitmap.Width) or (IY < 0) or (IY >= FBitmap.Height) then
  begin
    FPeek.ReleaseHandle;
    FPeekText := '';
    Exit;
  end;

  // wartosc piksela obrazu, nie pomniejszonego widoku na ekranie
  C := ColorToRGB(FBitmap.Canvas.Pixels[IX, IY]);
  S := Format('R %d  G %d  B %d   #%.2X%.2X%.2X', [GetRValue(C), GetGValue(C),
    GetBValue(C), GetRValue(C), GetGValue(C), GetBValue(C)]);
  if (FAlphaMask <> nil) and (FAlphaMask.Width = FBitmap.Width) and
     (FAlphaMask.Height = FBitmap.Height) then
  begin
    A := PByte(FAlphaMask.ScanLine[IY])[IX];
    if A < 255 then
      S := S + Format('   A %d', [A]);
  end;
  if (S = FPeekText) and (Pt = FPeekAt) then Exit;
  FPeekText := S;
  FPeekAt := Pt;

  // czcionka programu, nie systemowa dymkow
  FPeek.Canvas.Font.Assign(Application.DefaultFont);
  FPeek.Color := Application.HintColor;
  R := FPeek.CalcHintRect(Screen.Width, S, nil);
  R.Offset(Pt.X + 16, Pt.Y + 20);
  FPeek.ActivateHint(R, S);
end;

// Podpowiedz pozycji menu w dymku obok podswietlonej pozycji (2026-12-19;
// wczesniej panel paska stanu - trzeba bylo patrzec naraz na menu i na dol
// okna). Pierwszy dymek po 1 s postoju (0,5 s za szybko), potem przy kolejnych pozycjach od
// razu. Polozenie z pozycji, nie z kursora - dziala tez przy strzalkach.
procedure TfrmMain.WMMenuSelect(var Msg: TWMMenuSelect);
var
  Item: TMenuItem;
  ItemPos, I, N: Integer;
  Sub: Boolean;
begin
  inherited;
  // menu zamkniete, menu systemowe albo pasek menu (Plik, Edycja...)
  if ((Msg.MenuFlag = $FFFF) and (Msg.Menu = 0)) or
     (Msg.MenuFlag and MF_SYSMENU <> 0) or (Menu = nil) or
     (Msg.Menu = Menu.Handle) then
  begin
    MenuTipHide;
    Exit;
  end;

  Sub := Msg.MenuFlag and MF_POPUP <> 0;
  ItemPos := -1;
  if Sub then
  begin
    ItemPos := Msg.IDItem;   // dla podmenu IDItem to numer pozycji
    Item := Menu.FindItem(GetSubMenu(Msg.Menu, ItemPos), fkHandle);
  end
  else
  begin
    Item := Menu.FindItem(Msg.IDItem, fkCommand);
    N := GetMenuItemCount(Msg.Menu);
    for I := 0 to N - 1 do
      if GetMenuItemID(Msg.Menu, I) = Msg.IDItem then
      begin
        ItemPos := I;
        Break;
      end;
  end;
  if (Item = nil) or (ItemPos < 0) then
  begin
    MenuTipHide;
    Exit;
  end;
  FMenuTipText := GetLongHint(Item.Hint);
  if (FMenuTipText = '') or
     not GetMenuItemRect(0, Msg.Menu, ItemPos, FMenuTipItemR) then
  begin
    MenuTipHide;
    Exit;
  end;
  // krawedzie menu z samej pozycji (ma szerokosc menu) plus ramka;
  // WindowFromPoint przy motywie zwracal okno programu - dymek na menu
  FMenuTipWinR := FMenuTipItemR;
  FMenuTipWinR.Inflate(MulDiv(3, Screen.PixelsPerInch, 96), 0);
  FMenuTipLeft := Sub;   // podmenu otwiera sie w prawo - dymek nie zaslania

  if FMenuTipTimer = nil then
  begin
    FMenuTip := THintWindow.Create(Self);
    FMenuTipTimer := TTimer.Create(Self);
    FMenuTipTimer.Enabled := False;
    FMenuTipTimer.Interval := 1000;
    FMenuTipTimer.OnTimer := MenuTipTick;
  end;
  FMenuTipTimer.Enabled := False;
  if FMenuTip.HandleAllocated and IsWindowVisible(FMenuTip.Handle) then
    MenuTipShow
  else
    FMenuTipTimer.Enabled := True;
end;

procedure TfrmMain.WMExitMenuLoop(var Msg: TMessage);
begin
  inherited;
  MenuTipHide;
end;

procedure TfrmMain.MenuTipTick(Sender: TObject);
begin
  FMenuTipTimer.Enabled := False;
  MenuTipShow;
end;

procedure TfrmMain.MenuTipShow;
var
  R, WA: TRect;
  Wd, Ht, Gap, X, Y: Integer;
  OnLeft: Boolean;
begin
  if (FMenuTip = nil) or (FMenuTipText = '') then Exit;
  WA := Screen.MonitorFromRect(FMenuTipWinR).WorkareaRect;
  Gap := MulDiv(4, Screen.PixelsPerInch, 96);

  // czcionka programu (12 pt), nie systemowa dymkow
  FMenuTip.Canvas.Font.Assign(Application.DefaultFont);
  FMenuTip.Color := Application.HintColor;
  R := FMenuTip.CalcHintRect(Max(200, WA.Width div 3), FMenuTipText, nil);
  Wd := R.Width;
  Ht := R.Height;

  // obok okna podmenu; gdy po tej stronie brak miejsca - po drugiej
  OnLeft := FMenuTipLeft;
  if OnLeft and (FMenuTipWinR.Left - Gap - Wd < WA.Left) then
    OnLeft := False
  else if not OnLeft and (FMenuTipWinR.Right + Gap + Wd > WA.Right) then
    OnLeft := True;
  if OnLeft then
    X := FMenuTipWinR.Left - Gap - Wd
  else
    X := FMenuTipWinR.Right + Gap;
  Y := FMenuTipItemR.Top + (FMenuTipItemR.Height - Ht) div 2;
  // nie miesci sie z zadnej strony - wiersz nizej, pod pozycja
  if (X < WA.Left) or (X + Wd > WA.Right) then
  begin
    X := FMenuTipItemR.Left;
    Y := FMenuTipItemR.Bottom + Gap;
  end;
  X := Max(WA.Left, Min(X, WA.Right - Wd));
  Y := Max(WA.Top, Min(Y, WA.Bottom - Ht));
  FMenuTip.ActivateHint(Rect(X, Y, X + Wd, Y + Ht), FMenuTipText);
end;

procedure TfrmMain.MenuTipHide;
begin
  if FMenuTipTimer <> nil then
    FMenuTipTimer.Enabled := False;
  if (FMenuTip <> nil) and FMenuTip.HandleAllocated then
    FMenuTip.ReleaseHandle;
  FMenuTipText := '';
end;

procedure TfrmMain.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  PlainKey: Boolean;
begin
  // A / S (przytrzymane) = dodaj do zaznaczenia / odejmij. Na zwinietej liscie
  // litera zmienialaby jej pozycje, wiec tam jest przejmowana.
  if (Msg.message = WM_KEYDOWN) and
     ((Msg.wParam = Ord('A')) or (Msg.wParam = Ord('S'))) and
     (Application.ModalLevel = 0) and (FActiveToolKind = tkSelection) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     not (Screen.ActiveControl is TCustomEdit) then
  begin
    if (Screen.ActiveControl is TCustomComboBox) and
       not TCustomComboBox(Screen.ActiveControl).DroppedDown then
      Handled := True;
    UpdateSelectionCursor;
    FSelOpTimer.Enabled := True;
  end;
  // Esc w trakcie rysowania kawalka
  if FCombineActive and (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_ESCAPE) and
     (Application.ModalLevel = 0) then
  begin
    CancelCombine;
    Handled := True;
    Exit;
  end;
  // Skroty jednoliterowe W/R/Z - tylko sama litera: bez Ctrl i Alt (2026-12-06:
  // bez tego W i R przejmowaly Ctrl+W = Zamknij i Ctrl+Shift+R = Rozmiar
  // zaznaczenia, a Z zabraloby Ctrl+Z = Cofnij) i nie w polu tekstowym /
  // liscie (jak Del nizej). Nie przechwytuj tez przy otwartym modalu ani
  // w trakcie panningu.
  PlainKey := (Msg.message = WM_KEYDOWN) and
    (Application.ModalLevel = 0) and (not FPanning) and
    (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
    not (Screen.ActiveControl is TCustomEdit) and
    not (Screen.ActiveControl is TCustomComboBox);
  // W = pokaz/ukryj wyrzutnie (odpowiednik shortcut="w" z menu Hollywood).
  // Spacja jest zarezerwowana dla spacja+LPM = przewijanie obrazu, więc
  // nie jest już skrótem wyrzutni.
  if PlainKey and (Msg.wParam = Ord('W')) then
  begin
    mnuLauncherClick(Self);
    Handled := True;
  end;
  // R = pokaz/ukryj panel Narzędzi (odpowiednik shortcut="r" z menu Hollywood).
  if PlainKey and (Msg.wParam = Ord('R')) then
  begin
    mnuToolsPanelClick(Self);
    Handled := True;
  end;
  // Z = pokaz/ukryj panel Zaznaczenie. Chowanie przez Close, zeby zadzialalo
  // TSelDlg.FormClose (powrot do zwyklego zaznaczania), jak krzyzyk okna.
  if PlainKey and (Msg.wParam = Ord('Z')) then
  begin
    if (SelDlgInst <> nil) and SelDlgInst.Visible then
      SelDlgInst.Close
    else
      mnuSelPanelClick(Self);
    Handled := True;
  end;
  // C = Przytnij do zaznaczenia (2026-12-21, dawniej Ctrl+X - w innych
  // programach Ctrl+X wycina do schowka, wiec przycinal zdjecie przez pomylke)
  if PlainKey and (Msg.wParam = Ord('C')) then
  begin
    mnuCropToSelClick(Self);
    Handled := True;
  end;
  // Ctrl+Shift+I = odwroc zaznaczenie
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = Ord('I')) and
     (Application.ModalLevel = 0) and (not FPanning) and
     (GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_SHIFT) < 0) and
     (GetKeyState(VK_MENU) >= 0) then
  begin
    InvertSelection;
    Handled := True;
  end;
  // I (przytrzymane) = dymek z kolorem piksela pod kursorem
  if PlainKey and (Msg.wParam = Ord('I')) then
  begin
    PeekStart;
    Handled := True;
  end;
  // Usuwanie obiektow: Enter wypelnia zamalowane miejsce, Esc kasuje
  // zamalowanie. Bez powtorzen klawisza (bit 30): Esc przytrzymany po
  // przerwaniu liczenia ma zostawic zamalowanie.
  // Usuwanie cienia: Enter zatwierdza podglad, Esc z niego rezygnuje.
  if (FActiveToolKind in [tkObjectRemove, tkShadowRemove]) and
     (FObjMaskHasPixels or ShadowMarked) and
     (Msg.message = WM_KEYDOWN) and (Application.ModalLevel = 0) and
     not (Screen.ActiveControl is TCustomEdit) and
     not (Screen.ActiveControl is TCustomComboBox) and
     ((Msg.wParam = VK_RETURN) or (Msg.wParam = VK_ESCAPE)) then
  begin
    if (Msg.lParam and (1 shl 30)) = 0 then
    begin
      if FActiveToolKind = tkShadowRemove then
      begin
        if Msg.wParam = VK_ESCAPE then
          CancelShadow
        else
          RunShadowRemoval;
      end
      else if Msg.wParam = VK_ESCAPE then
        ClearObjMask
      else
        RunObjectRemoval;
    end;
    Handled := True;
    Exit;
  end;
  // Otwarte lasso: Enter zamyka, Esc przerywa, Backspace cofa do poprzedniego
  // punktu (jak w PhotoImpakcie). Nie w polu tekstowym / liscie.
  if FLassoDrawing and (Msg.message = WM_KEYDOWN) and
     (Application.ModalLevel = 0) and
     not (Screen.ActiveControl is TCustomEdit) and
     not (Screen.ActiveControl is TCustomComboBox) and
     ((Msg.wParam = VK_RETURN) or (Msg.wParam = VK_ESCAPE) or
      (Msg.wParam = VK_BACK)) then
  begin
    if Msg.wParam = VK_RETURN then
      FinishLassoDrawing
    else if Msg.wParam = VK_ESCAPE then
      CancelLassoDrawing
    else
      LassoBackspace;
    Handled := True;
    Exit;
  end;
  // P (przytrzymane) = obraz sprzed ostatniej zmiany; puszczenie wraca
  // (powtorzenia klawisza przy trzymaniu nic nie robia)
  if PlainKey and (Msg.wParam = Ord('P')) then
  begin
    PrevStart;
    Handled := True;
  end;
  // Del = obszar zaznaczenia przezroczysty, jak Gumka (2026-12-08; wczesniej
  // Del usuwal sam obrys - to robi PPM). Nie w polu tekstowym / liscie (tam
  // Del edytuje tekst).
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_DELETE) and
     (Application.ModalLevel = 0) and (not FPanning) and FSelection.Active and
     (not FLassoDrawing) and (not FCombineActive) and
     not (Screen.ActiveControl is TCustomEdit) and
     not (Screen.ActiveControl is TCustomComboBox) then
  begin
    EraseSelectionPixels;
    Handled := True;
  end;
end;

// Wzorzec mnuProtFromSelClick: wiersze zaznaczenia (RowMask, takze region
// rozdzki/lassa), jedno Cofnij (bitmapa + maska alfa + maska ochronna).
// Maska alfa przy pierwszym uzyciu, jak w Gumce; istniejaca - dopisywana
// (EnsureAlphaMask kasuje cala maske). Obrys zostaje - usuwa go PPM.
procedure TfrmMain.EraseSelectionPixels;
var
  R: TRect;
  Y, X: Integer;
  MP: PByte;
  SelRow: TBytes;  // przynaleznosc wiersza do zaznaczenia (RowMask)
  Alpha: TBytes;   // wtapianie krawedzi: krycie calego prostokata R
  AW: Integer;
begin
  if (FBitmap = nil) or (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  if not FSelection.IsValid then Exit;
  R := FSelection.EffectRect(FBitmap.Width, FBitmap.Height);
  if (R.Right < R.Left) or (R.Bottom < R.Top) then Exit;
  // maska PRZED zapisem do historii, jak w Gumce (2026-12-15): wczesniej
  // pierwsze Del na obrazie bez maski zapisywalo krok bez maski, a Cofnij
  // przy braku maski w kroku zostawia biezaca - wymazanie nie dawalo sie cofnac
  if (FAlphaMask = nil) or (FAlphaMask.Width <> FBitmap.Width) or
     (FAlphaMask.Height <> FBitmap.Height) then
    EnsureAlphaMask;
  if FAlphaMask = nil then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Eraser'));
  AW := R.Right - R.Left + 1;
  SetLength(SelRow, AW);
  Alpha := nil;
  if (FSelection.Feather > 0) or FSelection.HasSoftRegion then
    Alpha := FSelection.AlphaMap(R, FBitmap.Width, FBitmap.Height);
  for Y := R.Top to R.Bottom do
  begin
    MP := FAlphaMask.ScanLine[Y];
    if Alpha <> nil then
    begin
      for X := R.Left to R.Right do
        MP[X] := (MP[X] * (255 - Alpha[(Y - R.Top) * AW + X - R.Left]) + 127) div 255;
    end
    else
    begin
      FSelection.RowMask(Y, R.Left, R.Right, @SelRow[0]);
      for X := R.Left to R.Right do
        if SelRow[X - R.Left] <> 0 then
          MP[X] := 0;
    end;
  end;
  // prostokat szachownicy z maski - bez tego wymazanie jest niewidoczne
  RecalcAlphaDirtyRect;
  FDirty := True;
  UpdateCaption;
  UpdateUndoStatus;
  PaintBox.Invalidate;
end;

procedure TfrmMain.ClearSelection;
var
  R: TRect;
begin
  CancelLassoDrawing;
  CancelCombine;
  if not FSelection.Active then Exit;
  R := SelectionScreenRect;
  FSelecting := False;
  FSelMode := 'new';
  FSelection.Clear;
  InvalidatePaintRect(R);
end;

procedure TfrmMain.InvertSelection;
begin
  if (FBitmap = nil) or FSelecting then Exit;
  if FSelection.Invert(FBitmap.Width, FBitmap.Height) then
    SelectionReshaped;
end;

procedure TfrmMain.GrowSelection(Delta: Integer);
begin
  if (FBitmap = nil) or FSelecting then Exit;
  if FSelection.Grow(Delta, FBitmap.Width, FBitmap.Height) then
    SelectionReshaped;
end;

procedure TfrmMain.SetSelectionAspect(Value: Double);
begin
  FSelection.Aspect := Value;
  if (FBitmap = nil) or FSelecting then Exit;
  FSelection.ApplyAspect(FBitmap.Width, FBitmap.Height);
  UpdateStatusBar;
  PaintBox.Invalidate;
end;

procedure TfrmMain.SelectionReshaped;
begin
  FSelMode := 'new';
  UpdateStatusBar;
  PaintBox.Invalidate;
  if (SelDlgInst <> nil) and SelDlgInst.Visible then
    SelDlgInst.SyncStatus;
end;

// Pomniejszenie podgladu z usrednianiem pikseli (HALFTONE). Nie przez
// Canvas.StretchDraw: TBitmap.Draw przy ekranie 24/32-bit sam przestawia tryb
// na STRETCH_DELETESCANS (Vcl.Graphics.pas:8459-8461) - wyrzucanie kolumn bez
// usredniania, prazki (moire) przy nierownej skali (np. dopasowanie do okna).
procedure HalftoneStretch(Dst: TCanvas; const R: TRect; Src: TBitmap);
begin
  SetStretchBltMode(Dst.Handle, HALFTONE);
  SetBrushOrgEx(Dst.Handle, 0, 0, nil);
  Winapi.Windows.StretchBlt(Dst.Handle, R.Left, R.Top, R.Right - R.Left,
    R.Bottom - R.Top, Src.Canvas.Handle, 0, 0, Src.Width, Src.Height, SRCCOPY);
end;

const
  // Siatka pikseli (Widok) od tego powiekszenia: przy 800% linia zakrywa
  // 1/8 piksela, nizej siatka zaslanialaby obraz.
  cPixelGridMinZoom = 8.0;

// Siatka pikseli w buforze widoku (pf24bit), tylko na ekranie. Linia
// przyciemnia jasne piksele i rozjasnia ciemne - widoczna na kazdym tle.
// VisR: widoczna czesc obrazu w skali Z (wspolrzedne PaintBoxa).
procedure DrawPixelGrid(B: TBitmap; const VisR: TRect; Z: Double;
  ImgW, ImgH: Integer);
var
  GridCols: array of Integer;
  GridRows: array of Boolean;
  X, Y, K, NCols, BW, BH: Integer;
  Row: PByte;

  procedure GridPx(Q: PByte);
  begin
    if (Q[2] * 77 + Q[1] * 150 + Q[0] * 29) shr 8 >= 128 then
    begin
      Q[0] := Q[0] * 5 div 8;
      Q[1] := Q[1] * 5 div 8;
      Q[2] := Q[2] * 5 div 8;
    end
    else
    begin
      Q[0] := Q[0] + (255 - Q[0]) * 3 div 8;
      Q[1] := Q[1] + (255 - Q[1]) * 3 div 8;
      Q[2] := Q[2] + (255 - Q[2]) * 3 div 8;
    end;
  end;

begin
  BW := B.Width;
  BH := B.Height;
  if (BW <= 0) or (BH <= 0) or (B.PixelFormat <> pf24bit) then Exit;
  // granice miedzy pikselami 1..W-1 (bez krawedzi obrazu), w miejscu,
  // w ktorym PaintBoxPaint stawia piksele (Round(K * Z))
  SetLength(GridCols, BW);
  NCols := 0;
  for K := Max(1, Floor(VisR.Left / Z)) to Min(ImgW - 1, Ceil(VisR.Right / Z)) do
  begin
    X := Round(K * Z) - VisR.Left;
    if (X >= 0) and (X < BW) and (NCols < BW) then
    begin
      GridCols[NCols] := X;
      Inc(NCols);
    end;
  end;
  SetLength(GridRows, BH);
  for K := Max(1, Floor(VisR.Top / Z)) to Min(ImgH - 1, Ceil(VisR.Bottom / Z)) do
  begin
    Y := Round(K * Z) - VisR.Top;
    if (Y >= 0) and (Y < BH) then
      GridRows[Y] := True;
  end;
  for Y := 0 to BH - 1 do
  begin
    Row := B.ScanLine[Y];
    if GridRows[Y] then
      for X := 0 to BW - 1 do
        GridPx(Row + X * 3)
    else
      for K := 0 to NCols - 1 do
        GridPx(Row + GridCols[K] * 3);
  end;
end;

{$IFDEF DEBUG}
procedure ZoomLog(const S: string); forward;
function ZoomRectStr(const R: TRect): string; forward;
{$ENDIF}

procedure TfrmMain.PaintBoxPaint(Sender: TObject);
var
  VisR, SrcRect, DestRect: TRect;
  VisW, VisH, DispW, DispH: Integer;
  I, Pass, ProofKey, StretchMode: Integer;
  LX, LY: Integer;   // wezel startowy lassa w buforze
  Src: TBitmap;
  {$IFDEF DEBUG}
  DbgClip: TRect;
  DbgOrg: TPoint;
  DbgX, DbgY: Integer;
  DbgWarn: string;
  {$ENDIF}
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then
    Exit;

  // Podglad wydruku: klucz cache = wersja ustawien, 0 = wylaczony
  if FProofer <> nil then
    ProofKey := FProofVersion
  else
    ProofKey := 0;

  DispW := Round(FBitmap.Width * FZoomFactor);
  DispH := Round(FBitmap.Height * FZoomFactor);

  if (DispW < 1) or (DispH < 1) then
    Exit;

  // PaintBox jest ustawiony dokładnie na obrazie — współrzędne lokalne = obraz w skali.
  // Ma rozmiar całego powiększonego obrazu, ale bufor tylko widocznej części:
  // pełny przy 12198 x 8197 i 200% to 1,2 GB ("Out of system resources",
  // 2026-12-12).
  VisR := Rect(Max(0, -PaintBox.Left), Max(0, -PaintBox.Top),
    Min(PaintBox.Width, ScrollBox.ClientWidth - PaintBox.Left),
    Min(PaintBox.Height, ScrollBox.ClientHeight - PaintBox.Top));
  VisW := VisR.Right - VisR.Left;
  VisH := VisR.Bottom - VisR.Top;
  if (VisW <= 0) or (VisH <= 0) then
    Exit;

  // FBacking = "czysty kadr" PaintBoxa (obraz + szachownica + overlay, BEZ
  // pierścienia). Pierścień w MouseMove kopiuje stare tło 1:1 z tego bufora,
  // więc każdy piksel ma DOKŁADNIE jedno źródło — koniec migotania kwadratu
  // pod pędzlem (wcześniej pierścień rysował z FBitmap/FScaleCache, a przelotny
  // repaint formy DoubleBuffered przywracał inny stan tego samego piksela).
  if FBacking = nil then
    FBacking := TBitmap.Create;
  FBacking.PixelFormat := pf24bit;
  if (FBacking.Width <> VisW) or (FBacking.Height <> VisH) then
    FBacking.SetSize(VisW, VisH);
  FBackingRect := VisR;

  // Wycinek obrazu pod widoczna czescia, w calych pikselach obrazu, i jego
  // miejsce w buforze (ujemne na lewej i gornej krawedzi) - piksele stoja tam
  // samo przy kazdym polozeniu suwakow.
  SrcRect := Rect(Floor(VisR.Left / FZoomFactor), Floor(VisR.Top / FZoomFactor),
    Min(FBitmap.Width, Ceil(VisR.Right / FZoomFactor)),
    Min(FBitmap.Height, Ceil(VisR.Bottom / FZoomFactor)));
  DestRect := Rect(Round(SrcRect.Left * FZoomFactor) - VisR.Left,
    Round(SrcRect.Top * FZoomFactor) - VisR.Top,
    Round(SrcRect.Right * FZoomFactor) - VisR.Left,
    Round(SrcRect.Bottom * FZoomFactor) - VisR.Top);
  Src := nil;   // nil: obraz juz gotowy w buforze (FScaleCache)
  StretchMode := COLORONCOLOR;

  // Płynne skalowanie podglądu (prefs): gładkie przy pomniejszaniu, szybkie przy powiększaniu.
  // Pre-blur (piramida mip-map FMipPyramid) tylko gdy podgląd jest periodycznym rastrem
  // (FRasterPreview) — zwykłe zdjęcia rysowane ostro, bez rozmycia.
  // Poprzedni stan (klawisz P): wprost z kopii, z pominieciem cache i podgladu
  // wydruku - pokaz trwa tylko, dopoki klawisz jest wcisniety
  if FPrevPeekBmp <> nil then
  begin
    Src := FPrevPeekBmp;
    if Prefs.SmoothPreview and (FZoomFactor < 1.0) then
      StretchMode := HALFTONE;
  end
  else if ShadowViewShown then
  begin
    DrawShadowView(VisR);
    if ProofKey <> 0 then
      ProofBitmapRows(FBacking);
  end
  else if Prefs.SmoothPreview and (FZoomFactor < 1.0) then
  begin
    // Cache skalowanego podglądu także dla zwykłych zdjęć (nie tylko rastra):
    // pociągnięcie gumki nie przebudowuje pełnego HALFTONE StretchDraw całego
    // obrazka przy każdym WM_PAINT, a jedynie rysuje cache + szachownicę maski.
    // Klucz (handle, zoom); maska alfa nie unieważnia cache.
    if (FScaleCache = nil) or (FScaleCacheZoom <> FZoomFactor) or
       (FScaleCacheHandle <> FBitmap.Handle) or (FScaleCacheProof <> ProofKey) then
    begin
      if FRasterPreview then
        BuildSmoothPreview
      else
        BuildPlainPreview;
      // podglad wydruku na pomniejszonym obrazie (pf24bit z Build*Preview)
      if (ProofKey <> 0) and (FScaleCache <> nil) then
        ProofBitmapRows(FScaleCache);
      FScaleCacheProof := ProofKey;
    end;
    if FScaleCache <> nil then
      Winapi.Windows.BitBlt(FBacking.Canvas.Handle, 0, 0, VisW, VisH,
        FScaleCache.Canvas.Handle, VisR.Left, VisR.Top, SRCCOPY)
    else
    begin
      Src := FBitmap;
      StretchMode := HALFTONE;
    end;
  end
  else
  begin
    Src := FBitmap;
    if ProofKey <> 0 then
    begin
      EnsureProofBmp;
      if FProofBmp <> nil then
        Src := FProofBmp;
    end;
  end;

  if Src <> nil then
  begin
    SetStretchBltMode(FBacking.Canvas.Handle, StretchMode);
    if StretchMode = HALFTONE then
      SetBrushOrgEx(FBacking.Canvas.Handle, 0, 0, nil);
    Winapi.Windows.StretchBlt(FBacking.Canvas.Handle,
      DestRect.Left, DestRect.Top, DestRect.Width, DestRect.Height,
      Src.Canvas.Handle, SrcRect.Left, SrcRect.Top,
      SrcRect.Width, SrcRect.Height, SRCCOPY);
  end;

  // Szachownica jako znak przezroczystości (maska alfa); zero kosztu bez dziur.
  // Przy poprzednim stanie bez niej: biezaca maska nie pasuje do tamtego obrazu.
  if FPrevPeekBmp = nil then
    DrawTransparencyChecker(FBacking.Canvas, VisR);

  // Siatka pikseli (Widok) - pod konturem zaznaczenia i nakladkami
  if Prefs.PixelGrid and (FZoomFactor >= cPixelGridMinZoom - 0.001) then
    DrawPixelGrid(FBacking, VisR, FZoomFactor, FBitmap.Width, FBitmap.Height);

  // Selection overlay (also drawn during drag). Ukryty z Widoku kontur wraca
  // przy rysowaniu nowego zaznaczenia - inaczej nowe byloby niewidoczne.
  if FSelecting then
    FShowSelection := True;
  // Przyciemnienie poza kadrem (2026-12-21, jak oslona narzedzia kadrowania
  // w PhotoImpakcie 12, s. 54): przy wlaczonej siatce kompozycyjnej to, co
  // obetnie Przytnij do zaznaczenia (C), jest przykryte polprzezroczysta
  // czernia. Sam widok.
  if (gSelGrid > 0) and (FSelection.W > 0) and (FSelection.H > 0) and FShowSelection then
    DrawCropShade(FBacking.Canvas, VisR);

  if (FSelection.W > 0) and (FSelection.H > 0) and FShowSelection then
    FSelection.Draw(FBacking.Canvas, FZoomFactor, -VisR.Left, -VisR.Top,
      FSelection.Active, FBitmap.Width, FBitmap.Height, FBacking);

  // kawalek do dodania / odjecia, w trakcie rysowania
  if FCombineActive then
  begin
    if FCombineShape = hsEllipse then
      MarchingAntsEllipse(FBacking.Canvas, Rect(
        Round(Min(FCombineX1, FCombineX2) * FZoomFactor) - VisR.Left,
        Round(Min(FCombineY1, FCombineY2) * FZoomFactor) - VisR.Top,
        Round(Max(FCombineX1, FCombineX2) * FZoomFactor) - VisR.Left,
        Round(Max(FCombineY1, FCombineY2) * FZoomFactor) - VisR.Top), 0)
    else
      MarchingAntsRect(FBacking.Canvas, Rect(
        Round(Min(FCombineX1, FCombineX2) * FZoomFactor) - VisR.Left,
        Round(Min(FCombineY1, FCombineY2) * FZoomFactor) - VisR.Top,
        Round(Max(FCombineX1, FCombineX2) * FZoomFactor) - VisR.Left,
        Round(Max(FCombineY1, FCombineY2) * FZoomFactor) - VisR.Top), 0);
  end;

  // Siatka kompozycyjna w ramce (prostokat i elipsa, nie region): czarna
  // linia + biala kropkowana na wierzchu, jak kontur - widoczna na kazdym tle
  if (gSelGrid > 0) and (FSelection.W > 0) and (FSelection.H > 0) and FShowSelection and
    (FSelection.ActiveShape in [hsRect, hsEllipse]) and not FSelection.HasRegion then
    DrawSelectionGrid(FBacking.Canvas, VisR);

  // Podgląd lassa w trakcie rysowania: czarna linia + biała kropkowana na wierzchu.
  // Sciezka otwarta, jak w PhotoImpakcie: po puszczeniu przycisku gumka do
  // kursora; punkt startowy zaznaczony kwadratem (klikniecie w niego zamyka).
  if FLassoDrawing and (Length(FLassoPts) >= 1) then
  begin
    FBacking.Canvas.Brush.Style := bsClear;
    FBacking.Canvas.Pen.Width := 1;
    for Pass := 0 to 1 do
    begin
      if Pass = 0 then
      begin
        FBacking.Canvas.Pen.Color := clBlack;
        FBacking.Canvas.Pen.Style := psSolid;
      end
      else
      begin
        FBacking.Canvas.Pen.Color := clWhite;
        FBacking.Canvas.Pen.Style := psDot;
      end;
      FBacking.Canvas.MoveTo(Round(FLassoPts[0].X * FZoomFactor) - VisR.Left,
        Round(FLassoPts[0].Y * FZoomFactor) - VisR.Top);
      for I := 1 to High(FLassoPts) do
        FBacking.Canvas.LineTo(Round(FLassoPts[I].X * FZoomFactor) - VisR.Left,
          Round(FLassoPts[I].Y * FZoomFactor) - VisR.Top);
      if FLassoCursorOn and not FLassoDragging then
      begin
        if FLassoSmart then
          for I := 0 to High(FLassoSmartPreview) do
            FBacking.Canvas.LineTo(
              Round(FLassoSmartPreview[I].X * FZoomFactor) - VisR.Left,
              Round(FLassoSmartPreview[I].Y * FZoomFactor) - VisR.Top);
        FBacking.Canvas.LineTo(Round(FLassoCursor.X * FZoomFactor) - VisR.Left,
          Round(FLassoCursor.Y * FZoomFactor) - VisR.Top);
      end;
    end;
    // wezel startowy (zawsze) i - jak w PhotoImpakcie - wiekszy prostokacik
    // wokol niego, gdy klikniecie / puszczenie zamknie lasso
    LX := Round(FLassoPts[0].X * FZoomFactor) - VisR.Left;
    LY := Round(FLassoPts[0].Y * FZoomFactor) - VisR.Top;
    FBacking.Canvas.Pen.Style := psSolid;
    FBacking.Canvas.Pen.Color := clBlack;
    FBacking.Canvas.Brush.Style := bsSolid;
    FBacking.Canvas.Brush.Color := clWhite;
    FBacking.Canvas.Rectangle(LX - 3, LY - 3, LX + 4, LY + 4);
    if FLassoHover then
    begin
      FBacking.Canvas.Brush.Style := bsClear;
      FBacking.Canvas.Pen.Color := clBlack;
      FBacking.Canvas.Rectangle(LX - 8, LY - 8, LX + 9, LY + 9);
      FBacking.Canvas.Pen.Color := clWhite;
      FBacking.Canvas.Rectangle(LX - 7, LY - 7, LX + 8, LY + 8);
      FBacking.Canvas.Brush.Style := bsSolid;
    end;
  end;

  // Overlay maski ochronnej (kreskowanie, tylko gdy włączone)
  if FShowProtMask then
    DrawProtMaskOverlay(FBacking.Canvas, VisR);

  // Zamalowanie do usuniecia (Usuwanie obiektow)
  if ObjMaskShown then
    DrawObjMaskOverlay(FBacking.Canvas, VisR);
  if ShadowMarked and not ShadowStale then
    DrawShadowSamples(FBacking.Canvas, VisR);

  // Atomowa publikacja czystego kadru do widoku (pod pierścieniem leży zawsze
  // ten sam spójny stan).
  PaintBox.Canvas.CopyRect(VisR, FBacking.Canvas, Rect(0, 0, VisW, VisH));
  {$IFDEF DEBUG}
  // UWAGA = obraz rysowany nie tam, gdzie wynika z zoomu, okna i suwakow
  GetClipBox(PaintBox.Canvas.Handle, DbgClip);
  DbgOrg := System.Types.Point(0, 0);
  LPtoDP(PaintBox.Canvas.Handle, DbgOrg, 1);
  if DispW < ScrollBox.ClientWidth then
    DbgX := (ScrollBox.ClientWidth - DispW) div 2
  else
    DbgX := -ScrollBox.HorzScrollBar.Position;
  if DispH < ScrollBox.ClientHeight then
    DbgY := (ScrollBox.ClientHeight - DispH) div 2
  else
    DbgY := -ScrollBox.VertScrollBar.Position;
  DbgWarn := '';
  if (PaintBox.Left <> DbgX) or (PaintBox.Top <> DbgY) or
     (PaintBox.Width <> DispW) or (PaintBox.Height <> DispH) then
    DbgWarn := Format('  UWAGA: powinno byc %s',
      [ZoomRectStr(Rect(DbgX, DbgY, DbgX + DispW, DbgY + DispH))]);
  ZoomLog(Format('  rysunek zoom %.4f obraz %s czesc %s obciecie %s poczatek %d,%d%s',
    [FZoomFactor, ZoomRectStr(PaintBox.BoundsRect), ZoomRectStr(VisR),
    ZoomRectStr(DbgClip), DbgOrg.X, DbgOrg.Y, DbgWarn]));
  {$ENDIF}

  // Kółko pędzla zamiast wskaźnika myszy (aktywna gumka, crNone).
  DrawBrushCursor;

  // Przyciski ochrony w panelu Zaznaczenie wg biezacego zaznaczenia i maski.
  // Kazda zmiana zaznaczenia (narzedzia, Cofnij, wyczyszczenie) konczy sie
  // odrysowaniem obrazu, a TSelection.OnChanged nie jest wolane przy kazdej
  // zmianie. Samo ustawienie Enabled/Checked - koszt pomijalny.
  if (SelDlgInst <> nil) and SelDlgInst.Visible then
    SelDlgInst.UpdateProtControls;
  // to samo dla Wyczysc maske ochronna w panelu Retusz (pedzel maski)
  if (FToolsDlg <> nil) and FToolsDlg.Visible then
  begin
    FToolsDlg.UpdateProtControls;
    FToolsDlg.SyncBrushRange;   // zakres pedzla wg rozmiaru obrazu
  end;
end;

procedure TfrmMain.InvalidatePreviewCache;
begin
  FScaleCache.Free;
  FScaleCache := nil;
  FScaleCacheHandle := 0;
  FScaleCacheZoom := 0;
  FScaleCacheProof := 0;
  FProofBmp.Free;
  FProofBmp := nil;
  FProofBmpHandle := 0;
  FProofBmpVersion := 0;
  FMipLevelBmp.Free;
  FMipLevelBmp := nil;
  FMipLevelKey := 0;
  FMipLevelIdx := -1;
  if FMipPyramid <> nil then
    FMipPyramid.Invalidate;
end;

// Podglad wydruku: wiersze bitmapy pf24bit przeliczone w miejscu.
procedure TfrmMain.ProofBitmapRows(B: TBitmap);
var
  Y: Integer;
begin
  if (FProofer = nil) or (B = nil) or (B.PixelFormat <> pf24bit) then Exit;
  for Y := 0 to B.Height - 1 do
    FProofer.ProofRow(B.ScanLine[Y], B.Width);
end;

// Pelny obraz przez profil druku dla zoomu >= 100% (klucz: uchwyt + wersja
// ustawien). Tylko pf24bit; inny format zostaje bez podgladu (FProofBmp = nil).
procedure TfrmMain.EnsureProofBmp;
var
  Y: Integer;
begin
  if (FProofBmp <> nil) and (FProofBmpHandle = FBitmap.Handle) and
     (FProofBmpVersion = FProofVersion) then
    Exit;
  FreeAndNil(FProofBmp);
  if (FProofer = nil) or (FBitmap.PixelFormat <> pf24bit) then Exit;
  FProofBmp := TBitmap.Create;
  FProofBmp.PixelFormat := pf24bit;
  FProofBmp.SetSize(FBitmap.Width, FBitmap.Height);
  for Y := 0 to FBitmap.Height - 1 do
    Move(FBitmap.ScanLine[Y]^, FProofBmp.ScanLine[Y]^, FBitmap.Width * 3);
  ProofBitmapRows(FProofBmp);
  FProofBmpHandle := FBitmap.Handle;
  FProofBmpVersion := FProofVersion;
end;

// ⚠️ WYDAJNOŚĆ (2026-08): pierworodna wersja blurowała PEŁNE źródło przy każdym kroku
// zoomu (klucz cache (handle, zoom) -> BoxBlur w pętli zooma = zawieszenia UI). Obecnie:
// blur liczy się RAZ na zmianę zawartości (klucz: handle) do piramidy mip-map (uMipMap.pas),
// a każda zmiana zoomu przebudowuje tylko mały FScaleCache tanim StretchDraw (bez blura).
//
// Uwaga: GR32 Blur32 to filtr IIR Younga-van Vliet — koszt O(W*H) NIEZALEŻNY od radiusu
// (patrz GR32.Blur.RecursiveGaussian.pas:94-103), stan lokalny per call. Jednorazowy blur
// 48 MP to ~100-300 ms przy loadzie/edycji, a nie per krok zoomu.
//
// Nyquist (rozwiązane piramidą): jeden stały radius (kalibrowany do DispW=1000) nie był
// poprawny dla wszystkich poziomów zoom-out — dawał za mocny blur przy zoom ~0.88 i za słaby
// przy głębokim zoom-out (moiré rastra). TMipPyramid: level0=ostre źródło, każdy następny
// poziom = blur+½; przy zoomie wybór poziomu daje decymację resztkową <= 2x. level0 używane
// tylko dla zoom >= MinZoomForL0 (zapas Nyquista), niżej wybrany poziom konwertowany do
// FMipLevelBmp (klucz: handle+indeks) i StretchDraw do FScaleCache.
// Unieważnianie (InvalidatePreviewCache) pokrywa wszystkie 7 punktów zmiany zawartości:
// FinishEffect, undo, redo, paste, revert, load, close.
//
// FRasterPreview (gate): blur ścieżki wykonuje się TYLKO gdy podgląd jest periodycznym
// rastrem (Riso V1/V2/V3, Sitodruk, Nadruk) — patrz PaintBoxPaint. Zwykłe zdjęcia rysowane
// ostro (HALFTONE na źródle, bez rozmycia). Flagę ustawiają handlerzy tych 5 efektów PO
// FinishEffect (inaczej zostałaby skasowana), a czyści 7 punktów jak wyżej — w tym
// FinishEffect, więc "kolor po riso" wyłącza blur (znane ograniczenie, moiré wtedy wraca).
procedure TfrmMain.EnsureMipPyramid;
begin
  if FMipPyramid = nil then
    FMipPyramid := TMipPyramid.Create;
  if FMipPyramid.SourceHandle <> FBitmap.Handle then
    FMipPyramid.Build(FBitmap);
end;

procedure TfrmMain.BuildSmoothPreview;
var
  DispW, DispH, LvlIdx: Integer;
  DrawSource: TBitmap;
  Level: TBitmap32;
begin
  DispW := Round(FBitmap.Width * FZoomFactor);
  DispH := Round(FBitmap.Height * FZoomFactor);
  if (DispW < 1) or (DispH < 1) then
  begin
    InvalidatePreviewCache;
    Exit;
  end;

  EnsureMipPyramid;
  if FMipPyramid.Source = nil then Exit;

  LvlIdx := FMipPyramid.LevelIndexForZoom(FZoomFactor);
  if LvlIdx = 0 then
  begin
    // L=0 (zoom >= MinZoomForL0): poniżej 100% miękka kopia źródła zamiast ostrego,
    // inaczej mora rastra przy dopasowaniu do okna (2026-10-26)
    DrawSource := FMipPyramid.SoftLevel0(FMipPyramid.SoftBandForZoom(FZoomFactor));
    if DrawSource = nil then
      DrawSource := FBitmap;
  end
  else
  begin
    Level := FMipPyramid.Level(LvlIdx);
    if Level = nil then Exit;
    if (FMipLevelBmp = nil) or (FMipLevelKey <> FBitmap.Handle) or
       (FMipLevelIdx <> LvlIdx) then
    begin
      if FMipLevelBmp = nil then
        FMipLevelBmp := TBitmap.Create;
      FMipLevelBmp.Assign(Level);      // adapter GR32 -> pf32bit
      FMipLevelBmp.PixelFormat := pf24bit;  // konsumenci czytają ScanLine 3 bajty/piksel
      FMipLevelKey := FBitmap.Handle;
      FMipLevelIdx := LvlIdx;
    end;
    DrawSource := FMipLevelBmp;
  end;

  if FScaleCache = nil then
    FScaleCache := TBitmap.Create;
  FScaleCache.PixelFormat := pf24bit;
  FScaleCache.SetSize(DispW, DispH);
  HalftoneStretch(FScaleCache.Canvas, Rect(0, 0, DispW, DispH), DrawSource);
  FScaleCacheHandle := FBitmap.Handle;
  FScaleCacheZoom := FZoomFactor;
end;

// Zwykłe zdjęcia (FRasterPreview = False): ten sam cache co BuildSmoothPreview
// (klucz: handle+zoom), ale bez piramidy mip-map - czyste HALFTONE skalowanie
// źródła, identyczne wizualnie z poprzednim bezpośrednim StretchDraw w PaintBoxPaint.
procedure TfrmMain.BuildPlainPreview;
var
  DispW, DispH: Integer;
begin
  DispW := Round(FBitmap.Width * FZoomFactor);
  DispH := Round(FBitmap.Height * FZoomFactor);
  if (DispW < 1) or (DispH < 1) then
  begin
    InvalidatePreviewCache;
    Exit;
  end;
  if FScaleCache = nil then
    FScaleCache := TBitmap.Create;
  FScaleCache.PixelFormat := pf24bit;
  FScaleCache.SetSize(DispW, DispH);
  HalftoneStretch(FScaleCache.Canvas, Rect(0, 0, DispW, DispH), FBitmap);
  FScaleCacheHandle := FBitmap.Handle;
  FScaleCacheZoom := FZoomFactor;
end;

procedure TfrmMain.FormResize(Sender: TObject);
begin
  if csDestroying in ComponentState then Exit;
  if FBitmap.Width > 0 then
    UpdateZoomFit;
end;

// Shift + kolko: wielkosc pedzla, krok ok. 1/10 biezacej. False = czynne
// narzedzie nie ma pedzla (zaznaczanie, wiaderko, probki cienia). W trakcie
// pociagniecia bez zmian: narzedzie wzielo wielkosc na jego poczatku.
function TfrmMain.WheelBrushSize(ABigger: Boolean): Boolean;
var
  Step: Integer;
begin
  Result := (FBitmap.Width > 0) and
    (FActiveToolKind in [tkEraser, tkBrush, tkProtect, tkObjectRemove,
      tkShadowRemove, tkEffect]) and
    not ((FActiveToolKind = tkShadowRemove) and FShadowBySamples);
  if not Result then Exit;
  if (GetKeyState(VK_LBUTTON) < 0) or (GetKeyState(VK_RBUTTON) < 0) then Exit;
  Step := Max(1, FRetouchBrushSize div 10);
  if not ABigger then
    Step := -Step;
  SetRetouchBrushSize(FRetouchBrushSize + Step);
  if (FToolsDlg <> nil) and FToolsDlg.Visible then
    FToolsDlg.SyncBrushSize;
  if FBrushCursorOn then
    UpdateBrushCursor(FBrushCursorX, FBrushCursorY);
end;

// Kolko: punkt pod kursorem zostaje pod kursorem; kursor poza widokiem = srodek.
procedure TfrmMain.WheelZoom(ZoomIn: Boolean);
begin
  if (GetKeyState(VK_SHIFT) < 0) and WheelBrushSize(ZoomIn) then Exit;
  FWheelAnchor := ScrollBox.ScreenToClient(Mouse.CursorPos);
  FWheelAnchorOn := System.Types.PtInRect(ScrollBox.ClientRect, FWheelAnchor);
  try
    if ZoomIn then mnuViewZoomInClick(Self) else mnuViewZoomOutClick(Self);
  finally
    FWheelAnchorOn := False;
  end;
end;

procedure TfrmMain.FormMouseWheelDown(Sender: TObject; Shift: TShiftState;
  MousePos: TPoint; var Handled: Boolean);
begin
  WheelZoom(False);
  Handled := True;
end;

procedure TfrmMain.FormMouseWheelUp(Sender: TObject; Shift: TShiftState;
  MousePos: TPoint; var Handled: Boolean);
begin
  WheelZoom(True);
  Handled := True;
end;

procedure TfrmMain.ScrollBoxMouseWheelDown(Sender: TObject; Shift: TShiftState;
  MousePos: TPoint; var Handled: Boolean);
begin
  WheelZoom(False);
  Handled := True;
end;

procedure TfrmMain.ScrollBoxMouseWheelUp(Sender: TObject; Shift: TShiftState;
  MousePos: TPoint; var Handled: Boolean);
begin
  WheelZoom(True);
  Handled := True;
end;

procedure TfrmMain.ScrollBoxMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
begin
  // PPM czyści zaznaczenie niezależnie od miejsca kliknięcia (cały viewport),
  // zgodnie z Hollywood (events.hws MouseRight). Obszar ramki unieważniany PRZED Clear.
  if Button <> mbRight then Exit;
  if FLassoDrawing then
  begin
    CancelLassoDrawing;
    Exit;
  end;
  if FCombineActive then
  begin
    CancelCombine;
    Exit;
  end;
  if FSelecting then
  begin
    R := SelectionScreenRect;
    FSelecting := False;
    FSelMode := 'new';
    FSelection.Clear;
    InvalidatePaintRect(R);
  end
    else if FSelection.Active then
    begin
      R := SelectionScreenRect;
      FSelection.Clear;
      InvalidatePaintRect(R);
    end;
end;

procedure TfrmMain.ScrollBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
  SpaceDown: Boolean;
begin
  if not FPanning then Exit;
  SpaceDown := (GetAsyncKeyState(VK_SPACE) and $8000) <> 0;
  // Zabezpieczenie: przycisk/spacja puszczone bez ScrollBoxMouseUp (np. capture
  // przerwany) - kończymy panning, zamiast zostawiać go zablokowanego.
  if not ((ssMiddle in Shift) or ((ssLeft in Shift) and SpaceDown)) then
  begin
    FPanning := False;
    Mouse.Capture := 0;
    PaintBox.Cursor := crDefault;
    Screen.Cursor := crDefault;
    Exit;
  end;
  P := Mouse.CursorPos;
  // Współrzędne ekranowe: niezależne od przesuwającego się PaintBoxa, więc zero
  // sprzężenia - obraz płynie 1:1 za kursorem.
  ScrollBox.HorzScrollBar.Position := FPanOrgSX - (P.X - FPanOrgX);
  ScrollBox.VertScrollBar.Position := FPanOrgSY - (P.Y - FPanOrgY);
end;

procedure TfrmMain.ScrollBoxMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if not FPanning then Exit;
  FPanning := False;
  Mouse.Capture := 0;
  PaintBox.Cursor := crDefault;
  Screen.Cursor := crDefault;
end;

procedure TfrmMain.PaintBoxMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  R: TRect;
  IX, IY: Integer;
begin
  // Pan: środkowy przycisk lub spacja+LPM (konwencja Photoshop). Stan spacji
  // sprawdzany przez GetAsyncKeyState - nie zależy od fokusa klawiatury.
  // LPM bez spacji trafia w normalną gałąź selekcji poniżej.
  if (Button = mbMiddle) or
     ((Button = mbLeft) and ((GetAsyncKeyState(VK_SPACE) and $8000) <> 0)) then
  begin
    FPanning := True;
    FPanOrgX := Mouse.CursorPos.X;
    FPanOrgY := Mouse.CursorPos.Y;
    FPanOrgSX := ScrollBox.HorzScrollBar.Position;
    FPanOrgSY := ScrollBox.VertScrollBar.Position;
    PaintBox.Cursor := crSizeAll;
    Screen.Cursor := crSizeAll;
    Mouse.Capture := ScrollBox.Handle;
    Exit;
  end;

  // PPM czyści zaznaczenie — obszar ramki unieważniany PRZED Clear.
  // W pędzlu zamiany koloru PPM zamiast tego pobiera kolor do zamiany,
  // a w pędzlu malowania i wiaderku kolor rysowania — zaznaczenie nietknięte.
  if Button = mbRight then
  begin
    if ((FActiveToolKind = tkBucket) or
        ((FActiveToolKind = tkBrush) and (FBrushMode in [bmPaint, bmColorReplace]))) and
       (FBitmap.Width > 0) and (FBitmap.Height > 0) then
    begin
      IX := Floor(X / FZoomFactor);
      IY := Floor(Y / FZoomFactor);
      if IX < 0 then IX := 0;
      if IY < 0 then IY := 0;
      if IX >= FBitmap.Width then IX := FBitmap.Width - 1;
      if IY >= FBitmap.Height then IY := FBitmap.Height - 1;
      SetForeColor(FBitmap.Canvas.Pixels[IX, IY]);
      Exit;
    end;
    // usuwanie obiektow: PPM sciera zamalowanie, zaznaczenie zostaje
    // pedzel efektu: PPM maluje w druga strone, zaznaczenie tez zostaje
    // pedzel temperatury: PPM sciera
    if (FActiveToolKind in [tkObjectRemove, tkShadowRemove, tkEffect]) or
       TempBrushActive then
    begin
      FActiveTool.MouseDown(Shift + [ssRight], X, Y);
      Exit;
    end;
    // otwarte lasso: PPM tylko je przerywa
    if FLassoDrawing then
    begin
      CancelLassoDrawing;
      Exit;
    end;
    if FCombineActive then
    begin
      CancelCombine;
      Exit;
    end;
    if FSelecting then
    begin
      R := SelectionScreenRect;
      FSelecting := False;
      FSelMode := 'new';
      FSelection.Clear;
      InvalidatePaintRect(R);
    end
    else if FSelection.Active then
    begin
      R := SelectionScreenRect;
      FSelection.Clear;
      InvalidatePaintRect(R);
    end;
    Exit;
  end;

  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;

  // LPM: delegacja do aktywnego narzędzia (domyślnie TSelectionTool —
  // jej przeniesiona logika zaznaczenia jest w sekcji implementation).
  // Pan i PPM obsłużone wyżej, tutaj już tylko narzędzie.
  if Button = mbLeft then
  begin
    if FActiveTool <> nil then
      FActiveTool.MouseDown(Shift, X, Y);
    Exit;
  end;
end;

procedure TfrmMain.PaintBoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
begin
  // Pan: WM_MOUSEMOVE przy aktywnym capture na ScrollBox jest routowany przez VCL
  // do PaintBox (kontrolka pod kursorem), więc pan obsługujemy tutaj, a delta
  // liczona we współrzędnych EKRANOWYCH (Mouse.CursorPos) - niezależna od
  // przesuwającego się PaintBoxa, zero sprzężenia (w przeciwieństwie do
  // pozycji lokalnych X/Y z v2, które dawały drganie).
  if FPanning then
  begin
    P := Mouse.CursorPos;
    ScrollBox.HorzScrollBar.Position := FPanOrgSX - (P.X - FPanOrgX);
    ScrollBox.VertScrollBar.Position := FPanOrgSY - (P.Y - FPanOrgY);
    Exit;
  end;

  if FBitmap.Width = 0 then Exit;

  // Delegacja do aktywnego narzędzia (logika kursora i przeciągania
  // zaznaczenia mieszka w TSelectionTool, rysowanie - w TEraserTool).
  if FActiveTool <> nil then
    FActiveTool.MouseMove(Shift, X, Y);
end;

procedure TfrmMain.PaintBoxMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbRight) and
     ((FActiveToolKind in [tkObjectRemove, tkShadowRemove, tkEffect]) or
      TempBrushActive) then
    FActiveTool.MouseUp(Shift, X, Y);
  if (Button <> mbLeft) and (Button <> mbMiddle) then Exit;

  // Koniec pana. WM_*BUTTONUP przy capture na ScrollBox trafia do PaintBox
  // (kontrolka pod kursorem) lub do ScrollBox (gdy puszczono poza obrazem) -
  // oba handlery sprzątają, żeby FPanning nigdy nie został zablokowany.
  if FPanning then
  begin
    FPanning := False;
    Mouse.Capture := 0;
    if FActiveTool is TEraserTool then
      PaintBox.Cursor := crNone
    else if FActiveToolKind in [tkObjectRemove, tkShadowRemove, tkEffect] then
      FActiveTool.Activate
    else
      PaintBox.Cursor := crDefault;
    Screen.Cursor := crDefault;
    Exit;
  end;

  if Button <> mbLeft then Exit;

  // Delegacja do aktywnego narzędzia (commit selekcji/retuszu).
  if FActiveTool <> nil then
    FActiveTool.MouseUp(Shift, X, Y);
end;

{ ========================================================================= }
{  Plik }
{ ========================================================================= }

procedure TfrmMain.mnuFileOpenClick(Sender: TObject);
var
  Dlg: TOpenImageDialog;
begin
  // stare okno plikow z informacjami o pliku i polem Ladowanie czesciowe
  // (uOpenImageDlg.pas) - przy kazdym motywie
  Dlg := TOpenImageDialog.Create(nil);
  try
    // wszystkie pliki: PICT i MacPaint z Macintosha zwykle nie ma rozszerzenia
    Dlg.Filter := GetImageFilter + '|' + T('All files') + '|*.*';
    Dlg.FilterIndex := 1;
    // ofEnableSizing: bez tej opcji stare okno plikow jest bez chwytakow
    // i ma staly rozmiar
    Dlg.Options := [ofFileMustExist, ofHideReadOnly, ofEnableSizing];
    if Dlg.Execute and ConfirmUnsavedChanges then
      LoadImage(Dlg.FileName, True, Dlg.PartialLoad);
  finally
    Dlg.Free;
  end;
end;

// Pytanie przed porzuceniem obrazu (Zamknij, kazde wczytanie innego pliku).
// False = zostac przy obecnym obrazie.
function TfrmMain.ConfirmUnsavedChanges: Boolean;
begin
  Result := True;
  if not FDirty then Exit;
  case ConfirmSaveDlg(T('The image has not been saved.') + #13#10 +
    T('Do you want to save your changes before closing?')) of
    mrYes:
      begin
        mnuFileSaveAsClick(Self);
        Result := not FDirty;
      end;
    mrCancel:
      Result := False;
  end;
end;

function CompareLikeExplorer(List: TStringList; I, J: Integer): Integer;
begin
  Result := StrCmpLogicalW(PChar(List[I]), PChar(List[J]));
end;

// Lista zdjec z folderu biezacego pliku (te same rozszerzenia co okno Otworz),
// liczona raz na plik - wolana przy kazdym odswiezeniu menu i paska stanu.
procedure TfrmMain.RefreshFolderList;
var
  SR: TSearchRec;
  Dir, Pattern: string;
  L: TStringList;
  I: Integer;
begin
  if FFilePath = FFolderKey then Exit;
  FFolderKey := FFilePath;
  FFolderFiles := nil;
  FFolderIdx := -1;
  FFolderBad := -1;
  if FFilePath = '' then Exit;
  Dir := ExtractFilePath(FFilePath);
  Pattern := LowerCase(GetImageFilter.Split(['|'])[1]) + ';';
  L := TStringList.Create;
  try
    if FindFirst(Dir + '*.*', faAnyFile, SR) = 0 then
    try
      repeat
        if ((SR.Attr and faDirectory) = 0) and not IsMacSidecar(SR.Name) and
           ((Pos('*' + LowerCase(ExtractFileExt(SR.Name)) + ';', Pattern) > 0) or
            // PICT i MacPaint z Macintosha bez rozszerzenia
            ((ExtractFileExt(SR.Name) = '') and (IsPictFile(Dir + SR.Name) or
              IsMacPaintFile(Dir + SR.Name)))) and
           // aparat zapisuje RAW obok JPEG: RAW tylko wsrod RAW, bez dubli
           (IsRawFile(SR.Name) = IsRawFile(FFilePath)) then
          L.Add(SR.Name);
      until FindNext(SR) <> 0;
    finally
      FindClose(SR);
    end;
    L.CustomSort(CompareLikeExplorer);
    SetLength(FFolderFiles, L.Count);
    for I := 0 to L.Count - 1 do
    begin
      FFolderFiles[I] := Dir + L[I];
      if SameText(L[I], ExtractFileName(FFilePath)) then
        FFolderIdx := I;
    end;
  finally
    L.Free;
  end;
end;

// Plik usuniety z folderu w trakcie przegladania jest pomijany. Plik, ktorego
// nie da sie wczytac: LoadImage pokazuje blad, na ekranie i w liczniku zostaje
// poprzednie zdjecie, a kolejne nacisniecie w te sama strone idzie za ten plik.
// FFolderIdx to zawsze zdjecie widoczne (dawniej przesuwal sie na zly plik
// i Page Up nie wracal do poprzednich, 2026-12-23).
procedure TfrmMain.GoToFolderPhoto(Delta: Integer);
var
  I: Integer;
  Target: string;
begin
  RefreshFolderList;
  if FFolderIdx < 0 then Exit;
  I := FFolderIdx + Delta;
  if (FFolderBad >= 0) and (Sign(FFolderBad - FFolderIdx) = Sign(Delta)) then
    I := FFolderBad + Delta;
  while (I >= 0) and (I <= High(FFolderFiles)) and not FileExists(FFolderFiles[I]) do
    Inc(I, Delta);
  if (I < 0) or (I > High(FFolderFiles)) then Exit;
  if not ConfirmUnsavedChanges then Exit;
  Target := FFolderFiles[I];   // LoadImage liczy liste od nowa
  LoadImage(Target, False);
  if not SameText(FFilePath, Target) then
  begin
    FFolderBad := I;
    UpdateMenuState;
  end;
end;

procedure TfrmMain.mnuFileNextPhotoClick(Sender: TObject);
begin
  GoToFolderPhoto(1);
end;

procedure TfrmMain.mnuFilePrevPhotoClick(Sender: TObject);
begin
  GoToFolderPhoto(-1);
end;

procedure TfrmMain.CreateWnd;
begin
  inherited CreateWnd;
  DragAcceptFiles(Handle, True);
  MarkMainWindow(Handle);
end;

procedure TfrmMain.DestroyWnd;
begin
  if HandleAllocated then
    UnmarkMainWindow(Handle);
  inherited DestroyWnd;
end;

procedure TfrmMain.WMDropFiles(var Msg: TWMDropFiles);
var
  Cnt, I: Integer;
  FileName: string;
  MacroPaths: TArray<string>;

  function DroppedName(AIndex: Integer): string;
  var
    Len: Integer;
  begin
    Result := '';
    Len := DragQueryFile(Msg.Drop, AIndex, nil, 0);
    if Len <= 0 then Exit;
    SetLength(Result, Len);
    DragQueryFile(Msg.Drop, AIndex, PChar(Result), Len + 1);
    SetLength(Result, StrLen(PChar(Result)));
  end;

begin
  try
    // otwarte okno efektu albo pytanie: Windows i tak dostarcza upuszczony plik,
    // a wczytanie zwolniloby obraz, na ktorym to okno pracuje (2026-12-24)
    Cnt := 0;
    if IsWindowEnabled(Handle) then
      Cnt := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
    if Cnt > 0 then
    begin
      FileName := DroppedName(0);
      if SameText(ExtractFileExt(FileName), cMacroExt) then
      begin
        // makra: wszystkie upuszczone pliki .fmacro; obraz: pierwszy plik
        MacroPaths := [FileName];
        for I := 1 to Cnt - 1 do
        begin
          FileName := DroppedName(I);
          if SameText(ExtractFileExt(FileName), cMacroExt) then
            MacroPaths := MacroPaths + [FileName];
        end;
        ImportMacros(MacroPaths);
      end
      else if (FileName <> '') and ConfirmUnsavedChanges then
        LoadImage(FileName);
    end;
  finally
    DragFinish(Msg.Drop);
  end;
  Msg.Result := 0;
end;

// Maska alfa (pf8bit, 255 = widoczne, 0 = wymazane Gumka / Usun tlo) nie
// zmienia pikseli obrazu - bez niej zapis dawalby oryginal. True, gdy maska
// pasuje do obrazu i ma choc jeden piksel ponizej 255.
function AlphaMaskHasErased(ABmp, AMask: TBitmap): Boolean;
var
  X, Y: Integer;
  P: PByte;
begin
  Result := False;
  if (ABmp = nil) or (AMask = nil) then Exit;
  if (AMask.Width <> ABmp.Width) or (AMask.Height <> ABmp.Height) then Exit;
  for Y := 0 to AMask.Height - 1 do
  begin
    P := AMask.ScanLine[Y];
    for X := 0 to AMask.Width - 1 do
      if P[X] < 255 then
        Exit(True);
  end;
end;

// Kopia do zapisu: AKeepAlpha = pf32bit z maska w kanale alfa (PNG, WebP,
// TIFF bez JPEG, GIF - SaveFormatKeepsAlpha), inaczej pf24bit z wymazanymi
// miejscami na bialym tle (formaty bez alfy, PDF, porownanie, schowek).
function BuildMaskedSaveBitmap(ABmp, AMask: TBitmap; AKeepAlpha: Boolean): TBitmap;
var
  X, Y, A: Integer;
  Src, M, Dst: PByte;
begin
  Result := TBitmap.Create;
  try
    if AKeepAlpha then
      Result.PixelFormat := pf32bit
    else
      Result.PixelFormat := pf24bit;
    Result.SetSize(ABmp.Width, ABmp.Height);
    for Y := 0 to ABmp.Height - 1 do
    begin
      Src := ABmp.ScanLine[Y];
      M := AMask.ScanLine[Y];
      Dst := Result.ScanLine[Y];
      for X := 0 to ABmp.Width - 1 do
      begin
        A := M[X];
        if AKeepAlpha then
        begin
          Dst[0] := Src[0];
          Dst[1] := Src[1];
          Dst[2] := Src[2];
          Dst[3] := A;
          Inc(Dst, 4);
        end
        else
        begin
          Dst[0] := (Src[0] * A + 255 * (255 - A)) div 255;
          Dst[1] := (Src[1] * A + 255 * (255 - A)) div 255;
          Dst[2] := (Src[2] * A + 255 * (255 - A)) div 255;
          Inc(Dst, 3);
        end;
        Inc(Src, 3);
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// Nazwa z rozszerzeniem wybranego formatu. Zamieniane jest tylko rozszerzenie
// obrazu: w 'Wakacje 12.05.2024' ChangeFileExt ucinalo '.2024'.
function WithSaveExt(const AName, AExt: string): string;
var
  E: string;
begin
  E := LowerCase(ExtractFileExt(AName));
  if (E = '.') or ((E <> '') and
     (Pos('*' + E + ';', LowerCase(GetImageFilter.Split(['|'])[1]) + ';') > 0)) then
    Result := ChangeFileExt(AName, AExt)
  else
    Result := AName + AExt;
end;

// Folder, z ktorego pochodzi obraz; '' = obraz ze schowka
function TfrmMain.SaveSourceDir: string;
begin
  if FFilePath <> '' then
    Result := ExtractFilePath(FFilePath)
  else
    Result := ExtractFilePath(FFragmentOf);
end;

// Folder na otwarcie okna zapisu: tam, gdzie ostatnio zapisano zdjecie z tego
// samego folderu, a za pierwszym razem folder zdjecia. AKind: osobna pamiec
// dla Zapisz jako, CMYK i PDF.
function TfrmMain.SaveStartDir(const AKind, ASource: string): string;
begin
  Result := '';
  if ASource = '' then Exit;
  if FSaveDirs <> nil then
    Result := FSaveDirs.Values[AKind + ASource];
  if (Result = '') or not DirectoryExists(Result) then
    Result := ASource;
end;

procedure TfrmMain.RememberSaveDir(const AKind, ASource, AFileName: string);
begin
  if ASource = '' then Exit;
  if FSaveDirs = nil then
  begin
    FSaveDirs := TStringList.Create;
    FSaveDirs.NameValueSeparator := '|';   // znak niedozwolony w sciezce
  end;
  FSaveDirs.Values[AKind + ASource] := ExtractFilePath(AFileName);
end;

procedure TfrmMain.mnuFileSaveAsClick(Sender: TObject);
const
  SaveExts: array[1..7] of string = ('.png', '.jpg', '.bmp', '.gif', '.tiff', '.webp', '.svg');
  SaveNames: array[1..7] of string = ('PNG', 'JPEG', 'BMP', 'GIF', 'TIFF', 'WebP', 'SVG');
var
  Dlg: TSaveDialog;
  SvgCheck: TSVGCheck;
  Source: string;
begin
  if FBitmap.Width = 0 then
    Exit;
  // na ekranie wynik z malej kopii: do pliku idzie taki sam z oryginalu
  if ShadowViewShown and not UpdateShadow then
    Exit;

  Dlg := TSaveDialog.Create(nil);
  try
    Dlg.Filter := GetSaveImageFilter;
    Dlg.FilterIndex := 1;
    Dlg.Options := [ofHideReadOnly, ofPathMustExist, ofEnableSizing];
    // folder wprost: sama sciezka w FileName nie wystarcza, okno otwieralo
    // sie w folderze uzywanym ostatnio (2026-12-24)
    Source := SaveSourceDir;   // przed zapisem, SaveImage zmienia FFilePath
    Dlg.InitialDir := SaveStartDir('S', Source);
    // fragment: folder oryginalu, bez jego nazwy
    if FFilePath <> '' then
      Dlg.FileName := ChangeFileExt(ExtractFileName(FFilePath), '');
    while Dlg.Execute do
    begin
      Dlg.FileName := WithSaveExt(Dlg.FileName, SaveExts[Dlg.FilterIndex]);
      Dlg.InitialDir := ExtractFilePath(Dlg.FileName);   // po odmowie nadpisania
      // SVG (2026-12-15): tylko obraz czarno-bialy - komunikat od razu, bez
      // pytan o nadpisanie; wymazane miejsca w SVG to brak ksztaltu
      if SaveExts[Dlg.FilterIndex] = '.svg' then
      begin
        SvgCheck := CheckSVGImage(FBitmap);
        if SvgCheck <> svgOK then
        begin
          FotoMessageDlg(SVGCheckMessage(SvgCheck), mtInformation, [mbOK], mbOK);
          Exit;
        end;
      end
      // przezroczystosc z maski zapisuja PNG, WebP, TIFF bez JPEG i GIF; w innych
      // formatach wymazane miejsca wychodza biale (BuildMaskedSaveBitmap)
      else if (not SaveFormatKeepsAlpha(Dlg.FileName)) and
         AlphaMaskHasErased(FBitmap, FAlphaMask) then
        if FotoMessageDlg(Format(T('In %s format, erased areas will be saved as white. Continue?'),
          [SaveNames[Dlg.FilterIndex]]), mtWarning, [mbOK, mbCancel], mbOK) <> mrOk then
          Continue;
      if FileExists(Dlg.FileName) then
        if FotoMessageDlg(Format(T('File "%s" already exists.'), [ExtractFileName(Dlg.FileName)]) + #13#10 +
          T('Overwrite?'), mtConfirmation, [mbYes, mbNo], mbYes) <> mrYes then
          Continue;
      SaveImage(Dlg.FileName);
      RememberSaveDir('S', Source, Dlg.FileName);
      Break;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure ExportToPdf(ABitmap: TBitmap; const AFilePath: string);
var
  JpgStream: TMemoryStream;
  JpgImg: TJPEGImage;
  Pdf: TFPDF;
  Scale, ImgW, ImgH, X, Y: Double;
  TmpPath: string;
begin
  if (ABitmap.Width = 0) or (ABitmap.Height = 0) then Exit;

  JpgImg := TJPEGImage.Create;
  try
    JpgImg.Assign(ABitmap);
    JpgImg.CompressionQuality := 95;
    JpgStream := TMemoryStream.Create;
    try
      JpgImg.SaveToStream(JpgStream);
      JpgStream.Position := 0;

      // zdjecie poziome na stronie poziomej (na pionowej zajmowalo pol kartki)
      if ABitmap.Width > ABitmap.Height then
        Pdf := TFPDF.Create(poLandscape, puPT, pfA4)
      else
        Pdf := TFPDF.Create(poPortrait, puPT, pfA4);
      try
        Pdf.AddPage;

        Scale := Min(Pdf.GetPageWidth / ABitmap.Width, Pdf.GetPageHeight / ABitmap.Height);
        ImgW := ABitmap.Width * Scale;
        ImgH := ABitmap.Height * Scale;
        X := (Pdf.GetPageWidth - ImgW) / 2;
        Y := (Pdf.GetPageHeight - ImgH) / 2;

        Pdf.Image(JpgStream, 'JPG', X, Y, ImgW, ImgH);
        // jak SaveImageFile: plik tymczasowy obok, potem podmiana - nieudany
        // zapis nie niszczy istniejacego PDF
        TmpPath := TempBeside(AFilePath, '.tmp');
        try
          Pdf.SaveToFile(TmpPath);
          MoveOver(TmpPath, AFilePath);
        finally
          if FileExists(TmpPath) then
            System.SysUtils.DeleteFile(TmpPath);
        end;
      finally
        Pdf.Free;
      end;
    finally
      JpgStream.Free;
    end;
  finally
    JpgImg.Free;
  end;
end;

// Pytanie o zastapienie jak w "Zapisz jako": okno programu (kolory motywu),
// nie systemowe z ofOverwritePrompt, ktore zostaje biale. False - wybierz inny.
function ConfirmOverwrite(const APath: string): Boolean;
begin
  Result := not FileExists(APath) or
    (FotoMessageDlg(Format(T('File "%s" already exists.'), [ExtractFileName(APath)]) + #13#10 +
      T('Overwrite?'), mtConfirmation, [mbYes, mbNo], mbYes) = mrYes);
end;

type
  // Tapeta w Windows 8 i nowszych (shobjidl_core.h), brak w Winapi.ShlObj;
  // zadeklarowana tylko pierwsza metoda interfejsu, dalsze niepotrzebne
  IDesktopWallpaperSet = interface(IUnknown)
    ['{B92B56A9-8B55-4E14-9A89-0199BBB6F93B}']
    function SetWallpaper(AMonitor, APath: PWideChar): HRESULT; stdcall;
  end;

// Ulozenie (wypelnienie, dopasowanie...) zostaje takie, jakie uzytkownik ma
// w ustawieniach Windows.
function SetDesktopWallpaper(const APath: string): Boolean;
const
  CLSID_DesktopWallpaper: TGUID = '{C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD}';
var
  Wall: IDesktopWallpaperSet;
begin
  Result := Succeeded(CoCreateInstance(CLSID_DesktopWallpaper, nil, CLSCTX_ALL,
    IDesktopWallpaperSet, Wall)) and Succeeded(Wall.SetWallpaper(nil, PChar(APath)));
  // Windows 7 nie ma tego interfejsu
  if not Result then
    Result := SystemParametersInfo(SPI_SETDESKWALLPAPER, 0, PChar(APath),
      SPIF_UPDATEINIFILE or SPIF_SENDCHANGE);
end;

// Kopia w folderze Obrazy, nie w danych programu: folder danych programu ze
// Sklepu jest niewidoczny dla Windows. Bez EXIF (takze bez lokalizacji).
// Windows 7: BMP, bo SystemParametersInfo moze tam nie przyjac PNG.
procedure TfrmMain.mnuFileWallpaperClick(Sender: TObject);
var
  Path, FileName: string;
  Masked: TBitmap;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  FileName := 'Fotografista_wallpaper.png';
  if not TOSVersion.Check(6, 2) then
    FileName := ChangeFileExt(FileName, '.bmp');
  if FotoMessageDlg(T('Set this image as the desktop wallpaper?') + sLineBreak +
    Format(T('A copy will be saved in the Pictures folder: %s'), [FileName]),
    mtConfirmation, [mbYes, mbNo], mbYes) <> mrYes then Exit;
  try
    Screen.Cursor := crHourGlass;
    try
      Path := TPath.GetPicturesPath;
      ForceDirectories(Path);
      Path := IncludeTrailingPathDelimiter(Path) + FileName;
      if AlphaMaskHasErased(FBitmap, FAlphaMask) then
      begin
        Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask, False);
        try
          SaveImageFile(Masked, Path);
        finally
          Masked.Free;
        end;
      end
      else
        SaveImageFile(FBitmap, Path);
      if not SetDesktopWallpaper(Path) then
        raise Exception.Create(T('Could not set the wallpaper.'));
      // okno programu zaslania pulpit, wiec potwierdzenie na pasku stanu
      SetOperationInfo(T('Wallpaper set'), 0);
    finally
      Screen.Cursor := crDefault;
    end;
  except
    on E: Exception do
      FotoMessageDlg(E.Message, mtError, [mbOK], mbOK);
  end;
end;

procedure TfrmMain.mnuFileExportPDFClick(Sender: TObject);
var
  SaveDlg: TSaveDialog;
  Masked: TBitmap;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then
  begin
    MessageDlg(T('No image loaded.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  SaveDlg := TSaveDialog.Create(nil);
  try
    SaveDlg.Title := T('Export PDF');
    SaveDlg.DefaultExt := '.pdf';
    SaveDlg.Filter := 'PDF|*.pdf';
    // folder i nazwa zdjecia, jak w "Zapisz jako"
    SaveDlg.InitialDir := SaveStartDir('P', SaveSourceDir);
    if FFilePath <> '' then
      SaveDlg.FileName := ChangeFileExt(ExtractFileName(FFilePath), '');
    while SaveDlg.Execute do
    begin
      SaveDlg.InitialDir := ExtractFilePath(SaveDlg.FileName);   // po odmowie nadpisania
      if not ConfirmOverwrite(SaveDlg.FileName) then
        Continue;
      // wymazania (maska alfa) na bialym tle, jak przy zapisie JPEG
      if AlphaMaskHasErased(FBitmap, FAlphaMask) then
      begin
        Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask, False);
        try
          ExportToPdf(Masked, SaveDlg.FileName);
        finally
          Masked.Free;
        end;
      end
      else
        ExportToPdf(FBitmap, SaveDlg.FileName);
      RememberSaveDir('P', SaveSourceDir, SaveDlg.FileName);
      MessageDlg(T('PDF saved successfully.'), mtInformation, [mbOK], 0);
      Break;
    end;
  finally
    SaveDlg.Free;
  end;
end;

// Eksport CMYK do druku (BR-20, 2026-12-15): profil druku wspolny z
// Podgladem wydruku (Prefs.ProofProfile), potem TIFF albo JPEG w CMYK.
// Wymazania na bialym tle - CMYK nie ma kanalu alfa.
procedure TfrmMain.mnuFileExportCMYKClick(Sender: TObject);
const
  CMYKExts: array[1..2] of string = ('.tif', '.jpg');
var
  Path: string;
  Intent: Integer;
  BPC: Boolean;
  SaveDlg: TSaveDialog;
  Masked: TBitmap;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  Path := Prefs.ProofProfile;
  Intent := Prefs.ICCIntent;
  BPC := Prefs.ICCBPC;
  if not ShowCMYKExportDlg(Path, Intent, BPC) then Exit;
  Prefs.ProofProfile := Path;
  Prefs.ICCIntent := Intent;
  Prefs.ICCBPC := BPC;
  SavePrefs;
  SaveDlg := TSaveDialog.Create(nil);
  try
    SaveDlg.Title := T('CMYK export for print');
    SaveDlg.Filter := 'TIFF (CMYK)|*.tif;*.tiff|JPEG (CMYK)|*.jpg;*.jpeg';
    SaveDlg.FilterIndex := 1;
    SaveDlg.Options := [ofHideReadOnly, ofPathMustExist, ofEnableSizing];
    SaveDlg.InitialDir := SaveStartDir('C', SaveSourceDir);
    if FFilePath <> '' then
      SaveDlg.FileName := ChangeFileExt(ExtractFileName(FFilePath), '') + '_CMYK';
    while SaveDlg.Execute do
    begin
      SaveDlg.FileName := WithSaveExt(SaveDlg.FileName, CMYKExts[SaveDlg.FilterIndex]);
      SaveDlg.InitialDir := ExtractFilePath(SaveDlg.FileName);
      if not ConfirmOverwrite(SaveDlg.FileName) then
        Continue;
      Screen.Cursor := crHourGlass;
      try
        try
          if AlphaMaskHasErased(FBitmap, FAlphaMask) then
          begin
            Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask, False);
            try
              ExportCMYKFile(Masked, SaveDlg.FileName, Path, FFilePath, FImageDpi, Intent, BPC);
            finally
              Masked.Free;
            end;
          end
          else
            ExportCMYKFile(FBitmap, SaveDlg.FileName, Path, FFilePath, FImageDpi, Intent, BPC);
        finally
          Screen.Cursor := crDefault;
        end;
      except
        on E: Exception do
        begin
          FotoMessageDlg(E.Message, mtError, [mbOK], mbOK);
          Exit;
        end;
      end;
      RememberSaveDir('C', SaveSourceDir, SaveDlg.FileName);
      Break;
    end;
  finally
    SaveDlg.Free;
  end;
end;

// Dwa obrazy obok siebie na bialym tle, rozdzielone pionowa szara kreska.
// Wspolna wysokosc: wyzszy z obu, najwyzej 1080 px. Skalowanie z usrednianiem
// (HalftoneStretch), nie StretchDraw - bez prazkow przy pomniejszaniu.
// Wynik pf24bit, zwalnia wolajacy. Uzywane przez Eksport porownania
// i Porownaj dwa obrazy.
function ComposeSideBySide(Left, Right: TBitmap): TBitmap;
const
  Margin = 4;
  SepW = 2;
var
  DstH, LW, RW, TotalW: Integer;
begin
  DstH := Min(cCompareMaxHeight, Max(Left.Height, Right.Height));
  if DstH < 1 then DstH := 1;
  LW := Max(1, Round(Left.Width / Max(1, Left.Height) * DstH));
  RW := Max(1, Round(Right.Width / Max(1, Right.Height) * DstH));
  TotalW := LW + Margin + SepW + Margin + RW;

  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(TotalW, DstH);
    Result.Canvas.Brush.Color := clWhite;
    Result.Canvas.FillRect(Rect(0, 0, TotalW, DstH));
    HalftoneStretch(Result.Canvas, Rect(0, 0, LW, DstH), Left);
    Result.Canvas.Brush.Color := clSilver;
    Result.Canvas.FillRect(Rect(LW + Margin, 0, LW + Margin + SepW, DstH));
    HalftoneStretch(Result.Canvas,
      Rect(LW + Margin + SepW + Margin, 0, TotalW, DstH), Right);
  except
    Result.Free;
    raise;
  end;
end;

// Porownaj dwa obrazy z kratka "Jeden pod drugim": jak ComposeSideBySide,
// tylko wspolna jest szerokosc (szerszy z obu, najwyzej cCompareMaxWidth),
// a obrazy rozdziela pozioma szara kreska. Wynik pf24bit, zwalnia wolajacy.
function ComposeStacked(ATop, ABottom: TBitmap): TBitmap;
const
  Margin = 4;
  SepH = 2;
var
  DstW, TH, BH, TotalH: Integer;
begin
  DstW := Min(cCompareMaxWidth, Max(ATop.Width, ABottom.Width));
  if DstW < 1 then DstW := 1;
  TH := Max(1, Round(ATop.Height / Max(1, ATop.Width) * DstW));
  BH := Max(1, Round(ABottom.Height / Max(1, ABottom.Width) * DstW));
  TotalH := TH + Margin + SepH + Margin + BH;

  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(DstW, TotalH);
    Result.Canvas.Brush.Color := clWhite;
    Result.Canvas.FillRect(Rect(0, 0, DstW, TotalH));
    HalftoneStretch(Result.Canvas, Rect(0, 0, DstW, TH), ATop);
    Result.Canvas.Brush.Color := clSilver;
    Result.Canvas.FillRect(Rect(0, TH + Margin, DstW, TH + Margin + SepH));
    HalftoneStretch(Result.Canvas,
      Rect(0, TH + Margin + SepH + Margin, DstW, TotalH), ABottom);
  except
    Result.Free;
    raise;
  end;
end;

// Porownaj dwa obrazy z kratka "Zachowaj pierwotne rozmiary obrazow": oba
// obrazy w tej samej skali (1, chyba ze wiekszy przekracza cCompareMaxHeight
// obok siebie / cCompareMaxWidth jeden pod drugim), mniejszy nie jest
// powiekszany. Obok siebie wyrownane do gory, jeden pod drugim do lewej.
// RA, RB - prostokaty obrazow, RGap - szczelina z kreska (na cala wysokosc
// albo szerokosc); reszta wyniku to wolne miejsce (biale, w masce alfa
// przezroczyste). Wynik pf24bit, zwalnia wolajacy.
function ComposeKeepSizes(A, B: TBitmap; Stacked: Boolean;
  out RA, RB, RGap: TRect): TBitmap;
const
  Margin = 4;
  SepW = 2;
var
  S: Double;
  AW, AH, BW, BH, W, H, G: Integer;
begin
  if Stacked then
    S := Min(1.0, cCompareMaxWidth / Max(1, Max(A.Width, B.Width)))
  else
    S := Min(1.0, cCompareMaxHeight / Max(1, Max(A.Height, B.Height)));
  AW := Max(1, Round(A.Width * S));
  AH := Max(1, Round(A.Height * S));
  BW := Max(1, Round(B.Width * S));
  BH := Max(1, Round(B.Height * S));
  G := Margin + SepW + Margin;
  if Stacked then
  begin
    W := Max(AW, BW);
    H := AH + G + BH;
    RA := Rect(0, 0, AW, AH);
    RGap := Rect(0, AH, W, AH + G);
    RB := Rect(0, AH + G, BW, H);
  end
  else
  begin
    W := AW + G + BW;
    H := Max(AH, BH);
    RA := Rect(0, 0, AW, AH);
    RGap := Rect(AW, 0, AW + G, H);
    RB := Rect(AW + G, 0, W, BH);
  end;

  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(W, H);
    Result.Canvas.Brush.Color := clWhite;
    Result.Canvas.FillRect(Rect(0, 0, W, H));
    HalftoneStretch(Result.Canvas, RA, A);
    HalftoneStretch(Result.Canvas, RB, B);
    Result.Canvas.Brush.Color := clSilver;
    if Stacked then
      Result.Canvas.FillRect(Rect(0, RGap.Top + Margin, W, RGap.Top + Margin + SepW))
    else
      Result.Canvas.FillRect(Rect(RGap.Left + Margin, 0, RGap.Left + Margin + SepW, H));
  except
    Result.Free;
    raise;
  end;
end;

procedure TfrmMain.mnuFileExportComparisonClick(Sender: TObject);
var
  Orig, Combined, Masked: TBitmap;
  SaveDlg: TSaveDialog;
  FromPaste: Boolean;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then
  begin
    MessageDlg(T('No image loaded.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  // obraz bez pliku (ze schowka, fragment, odbitka): kopia zapamietana jako
  // oryginal, ta sama co w Przywroc oryginal
  FromPaste := (FFilePath = '') and (FPasteOriginal <> nil);
  if (not FromPaste) and ((FFilePath = '') or (not FileExists(FFilePath))) then
  begin
    MessageDlg(T('Cannot compare - image was not opened from a file.'), mtInformation, [mbOK], 0);
    Exit;
  end;

  if FromPaste then
  begin
    Orig := TBitmap.Create;
    Orig.Assign(FPasteOriginal);
  end
  else
    Orig := LoadImageFile(FFilePath, FLoadedUseICM);
  if Orig = nil then
  begin
    MessageDlg(T('Unsupported file format.'), mtError, [mbOK], 0);
    Exit;
  end;
  try
    // wymazania (maska alfa) na bialym tle, jak przy zapisie JPEG
    if AlphaMaskHasErased(FBitmap, FAlphaMask) then
    begin
      Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask, False);
      try
        Combined := ComposeSideBySide(Orig, Masked);
      finally
        Masked.Free;
      end;
    end
    else
      Combined := ComposeSideBySide(Orig, FBitmap);
    try
      SaveDlg := TSaveDialog.Create(nil);
      try
        SaveDlg.Title := T('Export comparison');
        SaveDlg.DefaultExt := '.png';
        SaveDlg.Filter := 'PNG|*.png';
        // folder i nazwa zdjecia z dopiskiem (sama nazwa pliku PNG wskazywalaby
        // oryginal); obraz ze schowka: bez podpowiedzi, jak w "Zapisz jako"
        SaveDlg.InitialDir := SaveStartDir('W', SaveSourceDir);
        if FFilePath <> '' then
          SaveDlg.FileName := ChangeFileExt(ExtractFileName(FFilePath), '') +
            '_' + AnsiLowerCase(T('Comparison'));
        while SaveDlg.Execute do
        begin
          SaveDlg.InitialDir := ExtractFilePath(SaveDlg.FileName);   // po odmowie nadpisania
          if not ConfirmOverwrite(SaveDlg.FileName) then
            Continue;
          SaveImageFile(Combined, SaveDlg.FileName);
          RememberSaveDir('W', SaveSourceDir, SaveDlg.FileName);
          MessageDlg(T('Comparison saved successfully.'), mtInformation, [mbOK], 0);
          Break;
        end;
      finally
        SaveDlg.Free;
      end;
    finally
      Combined.Free;
    end;
  finally
    Orig.Free;
  end;
end;

// Narzedzia -> Porownaj dwa obrazy: okno z polami Lewy obraz / Prawy obraz
// (frmCompareDlg), dostepne takze bez wczytanego obrazu. Wynik zastepuje
// biezacy obraz jak wklejenie ze schowka: poprzedni w Cofnij, Przywroc
// oryginal wraca do wyniku, obraz niezapisany i bez pliku.
procedure TfrmMain.mnuCompareTwoImagesClick(Sender: TObject);
var
  LeftPath, RightPath: string;
  A, B, Combined: TBitmap;
  UseICM, Stacked, KeepSizes: Boolean;
  RA, RB, RGap: TRect;
  X, Y: Integer;
  P: PByte;
  Pt: TPoint;
begin
  if not ShowCompareDlg(LeftPath, RightPath, Stacked, KeepSizes) then Exit;
  RA := Rect(0, 0, 0, 0);
  RB := RA;
  RGap := RA;

  A := nil;
  B := nil;
  UseICM := Prefs.LoadICCProfile;   // jedno ustawienie dla obu polowek
  try
    try
      A := LoadImageFile(LeftPath, UseICM);
      B := LoadImageFile(RightPath, UseICM);
      if KeepSizes then
        Combined := ComposeKeepSizes(A, B, Stacked, RA, RB, RGap)
      else if Stacked then
        Combined := ComposeStacked(A, B)
      else
        Combined := ComposeSideBySide(A, B);
    except
      on E: Exception do
      begin
        ShowLoadError(E);
        Exit;
      end;
    end;
  finally
    A.Free;
    B.Free;
  end;

  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Compare two images'));
  KeepSource(FAlphaMask <> nil, FProtMask <> nil);
  FBitmap.Free;
  FBitmap := Combined;
  FPasteOriginal := TBitmap.Create;
  FPasteOriginal.Assign(Combined);
  ResetAlphaMask;
  // pierwotne rozmiary: wolne miejsce obok mniejszego obrazu przezroczyste
  // (maska alfa jak po Gumce; JPEG zapisze je na bialo), obrazy i szczelina
  // z kreska kryjace
  if KeepSizes and ((RA.Width <> RB.Width) or (RA.Height <> RB.Height)) then
  begin
    EnsureAlphaMask;
    if FAlphaMask <> nil then
    begin
      for Y := 0 to FAlphaMask.Height - 1 do
      begin
        P := FAlphaMask.ScanLine[Y];
        for X := 0 to FAlphaMask.Width - 1 do
        begin
          Pt := TPoint.Create(X, Y);
          if not (RA.Contains(Pt) or RB.Contains(Pt) or RGap.Contains(Pt)) then
            P[X] := 0;
        end;
      end;
      RecalcAlphaDirtyRect;
    end;
  end;
  ResetProtMask;
  FDirty := True;
  FModified := False;   // wklejony obraz jest oryginalem (FPasteOriginal)
  FFilePath := '';
  SetImageDpi(96);
  FFragmentOf := '';
  SetLoadedICCState(icsNoProfile, True);
  FCropSelValid := False;
  FSelection.Clear;
  FSelecting := False;
  UpdateCaption;
  UpdateZoomFit;
  UpdateStatusBar;
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  PaintBox.Invalidate;
  UpdateMenuState;
  if Assigned(SelDlgInst) then
    SelDlgInst.SyncStatus;
  SetOperationInfo(T('Compare two images'), 0);
end;

procedure TfrmMain.mnuFileInfoClick(Sender: TObject);
var
  Dlg: TfrmFileInfo;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then
  begin
    MessageDlg(T('No image loaded.'), mtInformation, [mbOK], 0);
    Exit;
  end;

  Dlg := TfrmFileInfo.Create(nil);
  try
    Dlg.ShowFileInfo(FFilePath, FBitmap, FLoadedICCState, FFragmentOf, FImageDpi);
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

procedure TfrmMain.mnuFileCloseClick(Sender: TObject);
begin
  if ConfirmUnsavedChanges then
    CloseImage;
end;

procedure TfrmMain.mnuFileExitClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmMain.HandleRecentFileClick(Sender: TObject);
var
  Item: TMenuItem;
  Idx, J: Integer;
  Path, Drive: string;
begin
  Item := TMenuItem(Sender);
  Idx := Item.Tag;
  if (Idx < 0) or (Idx >= MAX_RECENT) then
    Exit;
  Path := Prefs.RecentFiles[Idx];
  if Path = '' then
    Exit;
  if FileExists(Path) then
  begin
    if ConfirmUnsavedChanges then
      LoadImage(Path);
    Exit;
  end;
  // Brak calego dysku (odlaczony dysk zewnetrzny, niedostepny udzial
  // sieciowy) - wpis zostaje, plik wroci po podlaczeniu.
  Drive := ExtractFileDrive(Path);
  if (Drive <> '') and not DirectoryExists(IncludeTrailingPathDelimiter(Drive)) then
  begin
    FotoMessageDlg(Format(T('Drive %s is not available. Connect it and try again.'),
      [IncludeTrailingPathDelimiter(Drive)]), mtWarning, [mbOK], mbOK);
    Exit;
  end;
  // Dysk jest, pliku nie ma - plik usuniety lub przeniesiony.
  if FotoMessageDlg(T('File does not exist:') + sLineBreak + Path + sLineBreak +
    sLineBreak + T('Remove it from the recent files list?'),
    mtConfirmation, [mbYes, mbNo], mbYes) = mrYes then
  begin
    for J := Idx to Prefs.RecentFilesCount - 2 do
      Prefs.RecentFiles[J] := Prefs.RecentFiles[J + 1];
    if Prefs.RecentFilesCount > 0 then
      Prefs.RecentFiles[Prefs.RecentFilesCount - 1] := '';
    SavePrefs;
    RebuildRecentMenu(mnuFile, mnuFileSepRecent, HandleRecentFileClick);
  end;
end;

{ ========================================================================= }
{  Edycja }
{ ========================================================================= }

procedure TfrmMain.mnuEditUndoClick(Sender: TObject);
var
  StepCode: string;
begin
  if FBitmap.Width = 0 then Exit;
  FinishEffectStroke;
  // w trakcie rysowania znika sam rysowany kawalek
  if FLassoDrawing then
  begin
    CancelLassoDrawing;
    Exit;
  end;
  if FCombineActive then
  begin
    CancelCombine;
    Exit;
  end;
  // zamalowanie w Usuwaniu obiektow: najpierw znika ono, obraz bez zmian
  // (podglad usunietego cienia to juz krok historii: cofa sie krok)
  if ObjMaskPending then
  begin
    ClearObjMask;
    Exit;
  end;
  // zaznaczenie zrobione po ostatnim kroku historii znika jako osobny krok,
  // zanim Cofnij cofnie krok sprzed niego (np. obrot) - bez wpisu w historii
  // (przy pustej historii zawsze: nie ma juz nic innego do cofniecia)
  if FSelection.Active and ((UndoPos <= FSelUndoDepth) or not UndoCanUndo) then
  begin
    InvalidatePaintRect(SelectionScreenRect);
    FSelection.Clear;
    FSelecting := False;
    FSelMode := 'new';
    PaintBox.Invalidate;
    UpdateStatusBar;
    UpdateUndoStatus;
    Exit;
  end;
  // nagrywanie makra: cofniety efekt wypada tez z makra, po potwierdzeniu
  if UndoCanUndo then
  begin
    StepCode := MacroRecorder.StepCodeAt(UndoPos);
    if (StepCode <> '') and
       (FotoMessageDlg(Format(T('Undo will also remove "%s" from the macro being recorded.'),
         [MacroStepLabel(StepCode)]), mtConfirmation, mbOKCancel, mbOK) <> mrOk) then
      Exit;
  end;
  UndoOneStep;
end;

// Zrodlo obrazu (plik, fragment, oryginal ze schowka) nie jest w historii
// Cofnij. Wklej i Porownaj dwa obrazy podmieniaja je razem z obrazem, wiec
// zapamietuja poprzednie pod numerem swojego kroku; Cofnij i Ponow zamieniaja
// je miejscami. Wolac zaraz po zapisie kroku; przejmuje FPasteOriginal.
procedure TfrmMain.KeepSource(AHadAlpha, AHadProt: Boolean);
var
  S: TImageSource;
begin
  ClearLastEffect;   // inny obraz: Pedzel efektu nie ma czego wmalowac
  PruneSources;
  S.Pos := UndoPos;
  S.Undone := False;
  S.FilePath := FFilePath;
  S.FragmentOf := FFragmentOf;
  S.Original := FPasteOriginal;
  S.OrigICC := FOriginalICCState;
  S.HasAlpha := AHadAlpha;
  S.HasProt := AHadProt;
  FPasteOriginal := nil;
  FSources := FSources + [S];
end;

// Nowy krok po Cofnij kasuje Ponow, wiec cofniete podmiany przepadaja.
procedure TfrmMain.PruneSources;
var
  I: Integer;
begin
  if UndoCanRedo then Exit;
  for I := High(FSources) downto 0 do
    if FSources[I].Undone then
    begin
      FSources[I].Original.Free;
      Delete(FSources, I, 1);
    end;
end;

procedure TfrmMain.ClearSources;
var
  I: Integer;
begin
  for I := 0 to High(FSources) do
    FSources[I].Original.Free;
  FSources := nil;
end;

// APos - numer cofnietego albo ponowionego kroku. Krok bez maski znaczy
// w uUndo "maska bez zmian", wiec maska drugiego obrazu jest tu usuwana.
function TfrmMain.SwapSource(APos: Integer; AUndo, AHadAlpha, AHadProt: Boolean): Boolean;
var
  I: Integer;
  S: TImageSource;
begin
  Result := False;
  for I := 0 to High(FSources) do
    if (FSources[I].Pos = APos) and (FSources[I].Undone <> AUndo) then
    begin
      S := FSources[I];
      FSources[I].Undone := AUndo;
      FSources[I].FilePath := FFilePath;
      FSources[I].FragmentOf := FFragmentOf;
      FSources[I].Original := FPasteOriginal;
      FSources[I].OrigICC := FOriginalICCState;
      FSources[I].HasAlpha := AHadAlpha;
      FSources[I].HasProt := AHadProt;
      FFilePath := S.FilePath;
      FFragmentOf := S.FragmentOf;
      FPasteOriginal := S.Original;
      FOriginalICCState := S.OrigICC;
      if not S.HasAlpha then ResetAlphaMask;
      if not S.HasProt then ResetProtMask;
      Exit(True);
    end;
end;

// Cofniecie jednego kroku historii, bez pytan: Cofnij i okno Historia.
procedure TfrmMain.UndoOneStep;
var
  OldW, OldH, StepPos: Integer;
  HadAlpha, HadProt, NewSource: Boolean;
begin
  PruneSources;
  PruneEffectSteps;
  DropShadowSmall;
  HadAlpha := FAlphaMask <> nil;
  HadProt := FProtMask <> nil;
  StepPos := UndoPos;
  OldW := FBitmap.Width;
  OldH := FBitmap.Height;
  if Undo(FBitmap, FAlphaMask, FProtMask, FImageDpi) then
  begin
    MacroRecorder.UndoStep(StepPos);
    NewSource := SwapSource(StepPos, True, HadAlpha, HadProt);
    EffectHistoryMoved(StepPos, True, RedoTopName);
    // stan profilu ICC wraca razem z pikselami (BR-16)
    FLoadedICCState := TICCState(UndoCurrentICCState);
    if (FAlphaMask <> nil) and
       ((FAlphaMask.Width <> FBitmap.Width) or (FAlphaMask.Height <> FBitmap.Height)) then
      ResetAlphaMask;
    if (FProtMask <> nil) and
       ((FProtMask.Width <> FBitmap.Width) or (FProtMask.Height <> FBitmap.Height)) then
      ResetProtMask;
    RecalcProtCoverCount;
    RecalcAlphaDirtyRect;
    // Zmiana rozmiaru (np. cofniete kadrowanie) = dopasowanie do okna, jak po kadrowaniu;
    // ten sam rozmiar = samo odrysowanie, widok zostaje w miejscu (2026-10-27)
    if (FBitmap.Width <> OldW) or (FBitmap.Height <> OldH) then
    begin
      // inne wymiary (cofniety obrot, kadrowanie, rozmiar): zaznaczenie nie
      // jest krokiem historii i nie pasowaloby do obrazu - jak przy obrocie
      FSelection.Clear;
      // cofniete wlasnie kadrowanie: wraca jego zaznaczenie, do poprawienia
      if FCropSelValid and (UndoPos = FCropUndoDepth - 1) then
      begin
        FSelection.ActiveShape := FCropSelShape;
        FSelection.Active := True;
        FSelection.SetRect(FCropSelX1, FCropSelY1, FCropSelX2, FCropSelY2);
        FSelUndoDepth := UndoPos;  // kolejne Cofnij najpierw je usuwa
      end;
      NotifyBitmapResized;
    end
    else
      PaintBox.Invalidate;
    FRasterPreview := False;
    InvalidatePreviewCache;
    // obraz inny niz zapisany - pytanie o zapis przy zamknieciu, gwiazdka
    // w tytule; Przywroc oryginal znow dostepne (np. cofniete przywrocenie)
    FDirty := FBitmap.Width > 0;
    UpdateCaption;
    if NewSource then
    begin
      ClearObjMask;
      UpdateMenuState;
      UpdateStatusBar;
    end;
  end;
  UpdateUndoStatus;
end;

procedure TfrmMain.mnuEditRedoClick(Sender: TObject);
var
  OldW, OldH: Integer;
  HadAlpha, HadProt, NewSource: Boolean;
begin
  // bez obrazu tez: po cofnieciu pierwszego Wklej obraz musi dac sie przywrocic
  if (FBitmap.Width = 0) and not UndoCanRedo then Exit;
  FinishEffectStroke;
  DropShadowSmall;
  HadAlpha := FAlphaMask <> nil;
  HadProt := FProtMask <> nil;
  OldW := FBitmap.Width;
  OldH := FBitmap.Height;
  if Redo(FBitmap, FAlphaMask, FProtMask, FImageDpi) then
  begin
    MacroRecorder.RedoStep(UndoPos);   // krok wyjety z makra przez Cofnij wraca
    NewSource := SwapSource(UndoPos, False, HadAlpha, HadProt);
    EffectHistoryMoved(UndoPos, False, UndoTopName);
    FLoadedICCState := TICCState(UndoCurrentICCState);
    if (FAlphaMask <> nil) and
       ((FAlphaMask.Width <> FBitmap.Width) or (FAlphaMask.Height <> FBitmap.Height)) then
      ResetAlphaMask;
    if (FProtMask <> nil) and
       ((FProtMask.Width <> FBitmap.Width) or (FProtMask.Height <> FBitmap.Height)) then
      ResetProtMask;
    RecalcProtCoverCount;
    RecalcAlphaDirtyRect;
    // jak w mnuEditUndoClick: UpdateLayout tylko przy zmianie rozmiaru
    if (FBitmap.Width <> OldW) or (FBitmap.Height <> OldH) then
    begin
      // inne wymiary (cofniety obrot, kadrowanie, rozmiar): zaznaczenie nie
      // jest krokiem historii i nie pasowaloby do obrazu - jak przy obrocie
      FSelection.Clear;
      NotifyBitmapResized;
    end
    else
      PaintBox.Invalidate;
    FRasterPreview := False;
    InvalidatePreviewCache;
    ClearObjMask;
    FDirty := True;   // jak w mnuEditUndoClick
    UpdateCaption;
    if NewSource then
    begin
      UpdateMenuState;
      UpdateStatusBar;
    end;
  end;
  UpdateUndoStatus;
end;

procedure TfrmMain.mnuEditCopyClick(Sender: TObject);
var
  Masked, Part, Src: TBitmap;
begin
  if FBitmap.Width = 0 then Exit;
  Masked := nil;
  try
    // wymazania (maska alfa) na bialym tle, jak przy zapisie JPEG
    if AlphaMaskHasErased(FBitmap, FAlphaMask) then
    begin
      Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask, False);
      Src := Masked;
    end
    else
      Src := FBitmap;
    // z zaznaczeniem tylko jego prostokat, jak Przytnij do zaznaczenia, ale
    // bez zmiany obrazu (2026-12-21: autor szukal tego po pol roku)
    Part := nil;
    if FSelection.IsValid then
      Part := SelectionCrop(Src, FSelection);
    if Part <> nil then
    try
      Clipboard.Assign(Part);
    finally
      Part.Free;
    end
    else
      Clipboard.Assign(Src);
  finally
    Masked.Free;
  end;
end;

procedure TfrmMain.mnuEditPasteClick(Sender: TObject);
var
  Bmp, Tmp: TBitmap;
begin
  // bez obrazu w schowku (np. skopiowany plik w Eksploratorze) Wklej po cichu
  // nic nie robilo (2026-12-02)
  if not Clipboard.HasFormat(CF_BITMAP) then
  begin
    MessageDlg(T('The clipboard does not contain an image.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Bmp := TBitmap.Create;
  try
    Bmp.LoadFromClipboardFormat(CF_BITMAP, Clipboard.GetAsHandle(CF_BITMAP), 0);

    // Obraz ze schowka bywa pf32bit (4 bajty/piksel). Silnik (SelectionCrop,
    // efekty) czyta ScanLine jako 3 bajty/piksel, a StretchDraw z kanałem alfa
    // przekłamuje kolory — normalizuj do pf24bit zaraz po wczytaniu.
    if Bmp.PixelFormat <> pf24bit then
    begin
      Tmp := TBitmap.Create;
      try
        Tmp.PixelFormat := pf24bit;
        Tmp.Width := Bmp.Width;
        Tmp.Height := Bmp.Height;
        Tmp.Canvas.Draw(0, 0, Bmp);
        Bmp.Assign(Tmp);
      finally
        Tmp.Free;
      end;
    end;
  except
    Bmp.Free;
    raise;
  end;
  // z maskami: Cofnij przywraca wymazania i ochrone poprzedniego obrazu
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Paste'));
  KeepSource(FAlphaMask <> nil, FProtMask <> nil);
  FBitmap.Free;
  FBitmap := Bmp;
  // oryginal dla Przywroc oryginal - obraz ze schowka nie ma pliku na dysku
  FPasteOriginal := TBitmap.Create;
  FPasteOriginal.Assign(Bmp);
  ResetAlphaMask;
  ResetProtMask;
  FDirty := True;
  FModified := False;   // wklejony obraz jest oryginalem (FPasteOriginal)
  FFilePath := '';
  SetImageDpi(96);
  FFragmentOf := '';
  SetLoadedICCState(icsNoProfile, True);
  // zaznaczenie poprzedniego obrazu nie przechodzi na wklejony
  FCropSelValid := False;
  FSelection.Clear;
  FSelecting := False;
  UpdateCaption;
  UpdateZoomFit;
  UpdateStatusBar;
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  PaintBox.Invalidate;
  UpdateMenuState;
end;

procedure TfrmMain.mnuEditRevertClick(Sender: TObject);
var
  SW: TStopwatch;
  Loaded, LoadedAlpha: TBitmap;
  FromPaste: Boolean;
  OldW, OldH: Integer;
  NewState: TICCState;
begin
  LoadedAlpha := nil;
  // obraz ze schowka (brak pliku): kopia zapamietana przy wklejeniu
  FromPaste := (FFilePath = '') and (FPasteOriginal <> nil);
  if (not FromPaste) and ((FFilePath = '') or (not FileExists(FFilePath))) then
  begin
    MessageDlg(T('Source file not found on disk to restore the original.'), mtWarning, [mbOK], 0);
    Exit;
  end;

  SW := TStopwatch.StartNew;

  // najpierw odczyt: gdy pliku nie da sie wczytac, obraz i historia Cofnij
  // zostaja bez zmian. Ustawienie ICC z chwili otwarcia, nie biezaca opcja
  // (patrz FLoadedUseICM)
  Loaded := nil;
  NewState := icsNoProfile;
  if not FromPaste then
  try
    Loaded := LoadImageFile(FFilePath, FLoadedUseICM, NewState, LoadedAlpha);
  except
    on E: Exception do
    begin
      ShowLoadError(E);
      Exit;
    end;
  end;

  try
  // z maskami: Cofnij przywraca wymazania sprzed przywrocenia (krok bez maski
  // zostawilby maske z pliku na starym obrazie)
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Revert to original'));
  ClearLastEffect;
  OldW := FBitmap.Width;
  OldH := FBitmap.Height;

  if FromPaste then
  begin
    FBitmap.Assign(FPasteOriginal);
    // stan ICC obrazu wyjsciowego (np. sprzed Przypisz profil kolorow)
    SetLoadedICCState(FOriginalICCState);
  end
  else
  begin
    FBitmap.Assign(Loaded);
    // stan z pliku do historii Cofnij (BR-16)
    SetLoadedICCState(NewState);
    ApplyMaxResolution(FBitmap);
  end;
  finally
    Loaded.Free;
  end;
  ResetAlphaMask;
  ResetProtMask;
  // DPI jak przy otwarciu: z pliku, obraz ze schowka (fragment) - 96
  if FromPaste then
    SetImageDpi(96)
  else
    SetImageDpi(ReadSourceDpi(FFilePath));
  // przezroczystosc pliku wraca razem z obrazem
  InstallLoadedAlpha(LoadedAlpha);
  // inne wymiary (przywrocenie sprzed obrotu, kadrowania, rozmiaru): zaznaczenie
  // nie pasowaloby do obrazu - jak przy Cofnij zmieniajacym wymiary
  if (FBitmap.Width <> OldW) or (FBitmap.Height <> OldH) then
  begin
    FSelection.Clear;
    FSelecting := False;
  end;

  // obraz ze schowka nie jest zapisany - po przywroceniu dalej niezapisany
  FDirty := FromPaste;
  FModified := False;
  UpdateCaption;
  UpdateZoomFit;
  UpdateStatusBar;
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  PaintBox.Invalidate;

  SetOperationInfo(T('Revert to original'), SW.Elapsed.TotalSeconds);
end;

// Edycja > Historia: przejscie do wybranego kroku to po kolei Cofnij albo Ponow,
// z jednym pytaniem przy nagrywaniu makra (2026-12-23).
procedure TfrmMain.mnuEditHistoryClick(Sender: TObject);
var
  Target, Before, N: Integer;
begin
  if FBitmap.Width = 0 then Exit;
  if not ShowHistoryDlg(Target) or (Target = UndoDepth) then Exit;
  N := MacroRecorder.CountStepsAfter(UndoPos - UndoDepth + Target);
  if (N > 0) and
     (FotoMessageDlg(Format(T('Going back will also remove steps from the macro being recorded. Number of steps: %d.'),
       [N]), mtConfirmation, mbOKCancel, mbOK) <> mrOk) then
    Exit;
  CancelLassoDrawing;
  CancelCombine;
  if FObjMaskHasPixels then ClearObjMask;
  Screen.Cursor := crHourGlass;
  try
    while UndoDepth > Target do
    begin
      Before := UndoDepth;
      // zaznaczenie nowsze niz cofany krok znika, jak przy Cofnij
      if FSelection.Active and (UndoPos <= FSelUndoDepth) then
      begin
        FSelection.Clear;
        FSelecting := False;
        FSelMode := 'new';
      end;
      UndoOneStep;
      if UndoDepth >= Before then Break;
    end;
    while UndoDepth < Target do
    begin
      Before := UndoDepth;
      mnuEditRedoClick(nil);
      if UndoDepth <= Before then Break;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TfrmMain.mnuEditClearHistoryClick(Sender: TObject);
begin
  // Czyszczenie historii w uUndo (czyści UndoStack i RedoStack)
  UndoClear(True);
  ClearSources;

  // Aktualizacja dostępności elementów menu na podstawie funkcji z uUndo
  mnuEditUndo.Enabled := UndoCanUndo;
  mnuEditRedo.Enabled := UndoCanRedo;

  // Informacja na pasek statusu (panel 7; SetOperationInfo odswieza tez
  // pole Cofnij/Ponow)
  SetOperationInfo(T('Clear history'), 0);
end;

// Kazda zmiana obrazu oznacza tez roznice od oryginalu; FDirty := False
// (otwarcie, zapis, zamkniecie) - oryginalem jest znow plik.
procedure TfrmMain.SetDirty(Value: Boolean);
begin
  FDirtyFlag := Value;
  FModified := Value;
end;

// Nazwa operacji w poleceniu menu, np. "Cofnij: Winieta" (& w nazwie podwojone,
// inaczej podkreslaloby nastepna litere).
function StepCaption(const ACommand, AName: string): string;
begin
  Result := ACommand;
  if AName <> '' then
    Result := Result + LabelColon + StringReplace(AName, '&', '&&', [rfReplaceAll]);
end;

function TfrmMain.HasPicture: Boolean;
begin
  Result := (FBitmap <> nil) and (FBitmap.Width > 0);
end;

// Tez przy pustej historii: Cofnij usuwa zaznaczenie, rysowany kawalek
// albo zamalowanie.
function TfrmMain.CanUndoNow: Boolean;
begin
  Result := HasPicture and
    (UndoCanUndo or FSelection.Active or
     FLassoDrawing or FCombineActive or ObjMaskPending);
end;

function TfrmMain.CanRevertNow: Boolean;
begin
  Result := HasPicture and FModified and
    ((FFilePath <> '') or (FPasteOriginal <> nil));
end;

function TfrmMain.CanCompareNow: Boolean;
begin
  Result := HasPicture and ((FFilePath <> '') or (FPasteOriginal <> nil));
end;

function TfrmMain.CanPasteNow: Boolean;
begin
  Result := Clipboard.HasFormat(CF_BITMAP);
end;

function TfrmMain.CanZoomInNow: Boolean;
begin
  Result := HasPicture and (FZoomFactor < ZOOM_STEPS[High(ZOOM_STEPS)] - 0.001);
end;

// Ponizej najmniejszej skali jeszcze powrot do calego obrazu w oknie, jak
// w mnuViewZoomOutClick.
function TfrmMain.CanZoomOutNow: Boolean;
begin
  Result := HasPicture and ((FZoomFactor > ZOOM_STEPS[Low(ZOOM_STEPS)] + 0.001) or
    (Min(ScrollBox.Width / FBitmap.Width,
      ScrollBox.Height / FBitmap.Height) < FZoomFactor - 0.001));
end;

// Menu Edycja: Przywroc oryginal i Wyczysc historie wg stanu faktycznego,
// liczone przy otwarciu menu (UpdateMenuState wlacza wszystko przy obrazie).
procedure TfrmMain.mnuEditClick(Sender: TObject);
var
  HasImage: Boolean;
begin
  HasImage := HasPicture;
  mnuEditUndo.Enabled := CanUndoNow;
  mnuEditRedo.Enabled := UndoCanRedo;   // takze po cofnieciu pierwszego Wklej
  // polecenie, ktorego nie da sie uzyc, jest wyszarzone (2026-12-29)
  mnuEditPaste.Enabled := CanPasteNow;
  mnuEditRevert.Enabled := CanRevertNow;
  mnuEditClearHistory.Enabled := HasImage and (UndoCanUndo or UndoCanRedo);
  mnuEditHistory.Enabled := mnuEditClearHistory.Enabled;
  // najpierw znika rysowany kawalek, zamalowanie albo nowsze zaznaczenie -
  // wtedy bez nazwy kroku (kolejnosc jak w mnuEditUndoClick)
  if FLassoDrawing or FCombineActive or ObjMaskPending or
     (FSelection.Active and ((UndoPos <= FSelUndoDepth) or not UndoCanUndo)) then
    mnuEditUndo.Caption := T('Undo')
  else
    mnuEditUndo.Caption := StepCaption(T('Undo'), UndoTopName);
end;

// Przed otwarciem menu i przed skrotem: po polaczeniu kawalkow (i dla kazdego
// regionu) nie ma jednych wymiarow do ustawienia.
procedure TfrmMain.mnuToolsClick(Sender: TObject);
begin
  mnuSelSize.Enabled := (FBitmap <> nil) and (FBitmap.Width > 0) and
    not (FSelection.Active and FSelection.HasRegion);
  mnuCropToSel.Enabled := (FBitmap <> nil) and (FBitmap.Width > 0) and
    FSelection.IsValid;
end;

{ ========================================================================= }
{  Widok }
{ ========================================================================= }

procedure TfrmMain.mnuViewZoomInClick(Sender: TObject);
var
  I: Integer;
begin
  for I := Low(ZOOM_STEPS) to High(ZOOM_STEPS) do
    if ZOOM_STEPS[I] > FZoomFactor + 0.001 then
    begin
      UpdateZoom(ZOOM_STEPS[I]);
      Exit;
    end;
end;

procedure TfrmMain.mnuViewZoomOutClick(Sender: TObject);
var
  I: Integer;
begin
  for I := High(ZOOM_STEPS) downto Low(ZOOM_STEPS) do
    if ZOOM_STEPS[I] < FZoomFactor - 0.001 then
    begin
      UpdateZoom(ZOOM_STEPS[I]);
      Exit;
    end;
  // ponizej 5%: powrot do calego obrazu w oknie (bardzo duze zdjecia).
  // Dwa razy - pierwsze liczy jeszcze z miejscem zajetym przez suwaki.
  if (FBitmap.Width > 0) and (FBitmap.Height > 0) and
     (Min(ScrollBox.Width / FBitmap.Width,
       ScrollBox.Height / FBitmap.Height) < FZoomFactor - 0.001) then
  begin
    UpdateZoomFit;
    UpdateZoomFit;
  end;
end;

procedure TfrmMain.mnuViewFitClick(Sender: TObject);
begin
  UpdateZoomFit;
end;

// Podmenu Powiekszenie (2026-12-16): Tag = procent.
procedure TfrmMain.mnuViewPctClick(Sender: TObject);
begin
  UpdateZoom((Sender as TMenuItem).Tag / 100);
end;

// Otwarcie menu Widok: ptaszki i dostepnosc przelacznikow wedlug stanu.
procedure TfrmMain.mnuViewClick(Sender: TObject);
begin
  mnuViewZoomIn.Enabled := CanZoomInNow;
  mnuViewZoomOut.Enabled := CanZoomOutNow;
  mnuViewFullScreen.Checked := FFullScreen;
  mnuViewShowSel.Enabled := (FSelection.W > 0) and (FSelection.H > 0);
  mnuViewShowSel.Checked := FShowSelection;
  mnuViewProtMask.Enabled := (FProtMask <> nil) and (FProtCoverCount > 0);
  mnuViewProtMask.Checked := FShowProtMask;
end;

// Pelny ekran (2026-12-16): caly program bez ramki i paska tytulu na calym
// monitorze (zaslania pasek zadan); menu i pasek stanu zostaja, wszystko
// dziala jak zwykle. To samo polecenie wraca do poprzedniego okna.
procedure TfrmMain.mnuViewFullScreenClick(Sender: TObject);
var
  R: TRect;
begin
  if not FFullScreen then
  begin
    R := Monitor.BoundsRect;
    FPreFSState := WindowState;
    if WindowState = wsMaximized then
      WindowState := wsNormal;
    FPreFSBounds := BoundsRect;
    FFullScreen := True;
    BorderStyle := bsNone;
    BoundsRect := R;
  end
  else
  begin
    FFullScreen := False;
    BorderStyle := bsSizeable;
    BoundsRect := FPreFSBounds;
    if FPreFSState = wsMaximized then
      WindowState := wsMaximized;
  end;
end;

// Pokaz zaznaczenie (Show Marquee z PhotoImpacta): chowa sam kontur,
// zaznaczenie zostaje i efekty dalej dzialaja tylko w nim. Nowe zaznaczenie
// znow pokazuje kontur (PaintBoxPaint).
procedure TfrmMain.mnuViewShowSelClick(Sender: TObject);
begin
  FShowSelection := not FShowSelection;
  PaintBox.Invalidate;
end;

// Wybor wygladu pomniejszonego podgladu (wczesniej Ustawienia -> Wydajnosc):
// przy efektach rastrowych tony (wlaczone) albo faktura kropek (wylaczone).
procedure TfrmMain.mnuViewSmoothClick(Sender: TObject);
begin
  Prefs.SmoothPreview := mnuViewSmooth.Checked;
  SavePrefs;
  InvalidatePreviewCache;
  PaintBox.Invalidate;
end;

procedure TfrmMain.mnuViewPixelGridClick(Sender: TObject);
begin
  Prefs.PixelGrid := mnuViewPixelGrid.Checked;
  SavePrefs;
  PaintBox.Invalidate;
end;

// Podglad wydruku (2026-12-05): profil i kontrola gamy zapamietane w
// ustawieniach, sam podglad po starcie programu zawsze wylaczony.
procedure TfrmMain.mnuViewPrintPreviewClick(Sender: TObject);
var
  Show, Gamut: Boolean;
  Path: string;
  Intent: Integer;
  BPC: Boolean;
begin
  Show := FProofer <> nil;
  Path := Prefs.ProofProfile;
  Gamut := Prefs.ProofGamut;
  Intent := Prefs.ICCIntent;
  BPC := Prefs.ICCBPC;
  if not ShowPrintPreviewDlg(Show, Path, Gamut, Intent, BPC) then Exit;
  Prefs.ProofProfile := Path;
  Prefs.ProofGamut := Gamut;
  Prefs.ICCIntent := Intent;
  Prefs.ICCBPC := BPC;
  SavePrefs;
  FreeAndNil(FProofer);
  if Show then
  begin
    FProofer := TICMProofer.CreateFor(Path, Gamut, Intent, BPC);
    if FProofer = nil then
    begin
      if not ColorEngineAvailable then
        MessageDlg(T('The lcms2.dll file is missing from the program folder.'),
          mtError, [mbOK], 0)
      else
        MessageDlg(Format(T('Cannot load: %s'), [Path]), mtError, [mbOK], 0);
    end;
  end;
  Inc(FProofVersion);
  FProofName := ChangeFileExt(ExtractFileName(Path), '');
  mnuViewPrintPreview.Checked := FProofer <> nil;
  InvalidatePreviewCache;
  PaintBox.Invalidate;
  UpdateStatusBar;
end;

{ ========================================================================= }
{  Korektor }
{ ========================================================================= }

procedure TfrmMain.DoFlipH(Bitmap: TBitmap);
var
  Y, X: Integer;
  Row: PByte;
  Tmp: array[0..2] of Byte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  for Y := 0 to Bitmap.Height - 1 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to (Bitmap.Width div 2) - 1 do
    begin
      Move(Row[X * 3], Tmp, 3);
      Move(Row[(Bitmap.Width - 1 - X) * 3], Row[X * 3], 3);
      Move(Tmp, Row[(Bitmap.Width - 1 - X) * 3], 3);
    end;
  end;
end;

procedure TfrmMain.DoFlipV(Bitmap: TBitmap);
var
  Y, RowSize: Integer;
  TmpRow: array of Byte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  RowSize := Bitmap.Width * 3;
  SetLength(TmpRow, RowSize);
  for Y := 0 to (Bitmap.Height div 2) - 1 do
  begin
    Move(Bitmap.ScanLine[Y]^, TmpRow[0], RowSize);
    Move(Bitmap.ScanLine[Bitmap.Height - 1 - Y]^, Bitmap.ScanLine[Y]^, RowSize);
    Move(TmpRow[0], Bitmap.ScanLine[Bitmap.Height - 1 - Y]^, RowSize);
  end;
end;

procedure TfrmMain.DoRotateLeft(Bitmap: TBitmap);
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow: PByte;
  DstScanlines: array of PByte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Src := TBitmap.Create;
  try
    Src.Assign(Bitmap);
    W := Src.Width;
    H := Src.Height;

    Bitmap.Width := H;
    Bitmap.Height := W;
    Bitmap.PixelFormat := pf24bit;

    SetLength(DstScanlines, W);
    for X := 0 to W - 1 do
      DstScanlines[X] := Bitmap.ScanLine[X];

    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Move(SrcRow[X * 3], DstScanlines[W - 1 - X][Y * 3], 3);
      end;
    end;
  finally
    Src.Free;
  end;
end;

procedure TfrmMain.DoRotateRight(Bitmap: TBitmap);
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow: PByte;
  DstScanlines: array of PByte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Src := TBitmap.Create;
  try
    Src.Assign(Bitmap);
    W := Src.Width;
    H := Src.Height;

    Bitmap.Width := H;
    Bitmap.Height := W;
    Bitmap.PixelFormat := pf24bit;

    SetLength(DstScanlines, W);
    for X := 0 to W - 1 do
      DstScanlines[X] := Bitmap.ScanLine[X];

    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Move(SrcRow[X * 3], DstScanlines[X][(H - 1 - Y) * 3], 3);
      end;
    end;
  finally
    Src.Free;
  end;
end;

procedure TfrmMain.DoRotate180(Bitmap: TBitmap);
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow, DstRow: PByte;
begin
  if (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  Src := TBitmap.Create;
  try
    Src.Assign(Bitmap);
    W := Src.Width;
    H := Src.Height;
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      DstRow := Bitmap.ScanLine[H - 1 - Y];
      for X := 0 to W - 1 do
        Move(SrcRow[X * 3], DstRow[(W - 1 - X) * 3], 3);
    end;
  finally
    Src.Free;
  end;
end;

procedure TfrmMain.mnuFlipHClick(Sender: TObject);
var
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  FDirty := True;
  UpdateCaption;
  DoFlipH(FBitmap);
  ProtFlipH;
  AlphaFlipH;
  FSelection.Clear;
  FinishEffect(T('Mirror horizontally'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuFlipVClick(Sender: TObject);
var
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  FDirty := True;
  UpdateCaption;
  DoFlipV(FBitmap);
  ProtFlipV;
  AlphaFlipV;
  FSelection.Clear;
  FinishEffect(T('Mirror vertically'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuRotateLeftClick(Sender: TObject);
var
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  FDirty := True;
  UpdateCaption;

  DoRotateLeft(FBitmap);
  ProtRotateLeft;
  AlphaRotateLeft;
  FSelection.Clear;

  NotifyBitmapResized;
  SW.Stop;
  FinishEffect(T('Rotate left'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuRotateRightClick(Sender: TObject);
var
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  FDirty := True;
  UpdateCaption;

  DoRotateRight(FBitmap);
  ProtRotateRight;
  AlphaRotateRight;
  FSelection.Clear;

  NotifyBitmapResized;
  SW.Stop;
  FinishEffect(T('Rotate right'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuRotate180Click(Sender: TObject);
var
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  FDirty := True;
  UpdateCaption;
  DoRotate180(FBitmap);
  ProtRotate180;
  AlphaRotate180;
  FSelection.Clear;
  FinishEffect(T('Rotate 180'), SW.Elapsed.TotalSeconds);
end;

// Obrot o dowolny kat (2026-12-20; dawniej Prostuj skan +/-10 stopni)
procedure TfrmMain.mnuStraightenClick(Sender: TObject);
var
  Angle: Double;
  Expand: Boolean;
  SW: TStopwatch; // Nasz stoper
begin
  if FBitmap.Width = 0 then Exit;
  StraightenSourceBmp := FBitmap;
  if not ShowStraightenDlg(Angle, Expand) then Exit;
  if Angle = 0 then Exit;

  Screen.Cursor := crHourGlass;
  SW := TStopwatch.StartNew; // 1. Włączamy stoper
  try
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    FDirty := True;
    UpdateCaption;
    ApplyRotate(FBitmap, Angle, Expand, False);
    NotifyBitmapResized;
    UpdateStatusBar; // Odświeża wymiary (1440x1920)
  finally
    SW.Stop; // 2. Zatrzymujemy stoper
    Screen.Cursor := crDefault;
  end;

  // 3. Rejestrujemy krok makra (kat|rogi) i konczymy efekt: kat z kropka
  // niezaleznie od ustawien Windows; rogi 0 = przyciecie, 1 = caly obraz.
  // Stare makra STRAIGHTEN (sam kat) odtwarzaja sie jak dawniej.
  gMacroPending.Code := 'ROTATE';
  gMacroPending.Params := FloatToStr(Angle, TFormatSettings.Invariant) + '|' +
    IntToStr(Ord(Expand));
  FinishEffect(T('Rotate by any angle'), SW.Elapsed.TotalSeconds);
end;

// Obrot o dowolny kat: obraz, a dla FBitmap takze maska ochronna, maska alfa
// i zaznaczenie. Przyciecie przy kacie do 10 stopni starym RotateAndCrop -
// wynik jak dawniej (makra STRAIGHTEN). Expand: przezroczyste rogi (maska alfa
// z pokrycia, miekka krawedz), pod nimi bialy. IsAlpha: szara bitmapa alfy
// wsadu - rogi czarne (przezroczyste), krawedz bez odbicia.
// Rowne 90 i 180 stopni: przestawienie pikseli jak Obrot w lewo / w prawo /
// o 180 (GDI+ w 64-bit rozmywal obraz przy 180 stopniach).
procedure TfrmMain.ApplyRotate(Bitmap: TBitmap; AngleDeg: Double; Expand, IsAlpha: Boolean);
var
  W, H, OW, OH, X, Y: Integer;
  Crop: TRect;
  NewBmp, NewMask, Cov, Filled: TBitmap;
  PC, PA: PByte;
begin
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) or (AngleDeg = 0) then Exit;
  if (Abs(Abs(AngleDeg) - 180) < 1e-6) or (Abs(Abs(AngleDeg) - 90) < 1e-6) then
  begin
    Bitmap.PixelFormat := pf24bit;
    if Abs(AngleDeg) > 135 then
      DoRotate180(Bitmap)
    else if AngleDeg > 0 then
      DoRotateRight(Bitmap)
    else
      DoRotateLeft(Bitmap);
    if Bitmap = FBitmap then
    begin
      if Abs(AngleDeg) > 135 then
      begin
        ProtRotate180;
        AlphaRotate180;
      end
      else if AngleDeg > 0 then
      begin
        ProtRotateRight;
        AlphaRotateRight;
      end
      else
      begin
        ProtRotateLeft;
        AlphaRotateLeft;
      end;
      FSelection.Clear;
    end;
    Exit;
  end;
  if not Expand and (Abs(AngleDeg) <= 10) then
  begin
    if Bitmap = FBitmap then
    begin
      StraightenWithAlpha(AngleDeg);
      ProtRotateAngle(AngleDeg);
      FSelection.Clear;
    end
    else
      RotateAndCrop(Bitmap, AngleDeg);
    Exit;
  end;
  W := Bitmap.Width;
  H := Bitmap.Height;
  RotateGeometry(W, H, AngleDeg, Expand, OW, OH, Crop);
  if IsAlpha then
    NewBmp := RotateRender(Bitmap, AngleDeg, OW, OH, Crop, clBlack, not Expand)
  else if (Bitmap = FBitmap) and (FAlphaMask <> nil) then
  begin
    // brzeg wymazania bez domieszki koloru, ktory jest pod nim
    Filled := TBitmap.Create;
    try
      Filled.Assign(Bitmap);
      FillErasedEdge(Filled, FAlphaMask, 2);
      NewBmp := RotateRender(Filled, AngleDeg, OW, OH, Crop, clWhite, True);
    finally
      Filled.Free;
    end;
  end
  else
    NewBmp := RotateRender(Bitmap, AngleDeg, OW, OH, Crop, clWhite, True);
  try
    if Bitmap = FBitmap then
    begin
      if FProtMask <> nil then
      begin
        NewMask := RotateMask8(FProtMask, W, H, AngleDeg, OW, OH, Crop, True, False);
        FProtMask.Free;
        FProtMask := NewMask;
        RecalcProtCoverCount;
      end;
      if Expand or (FAlphaMask <> nil) then
      begin
        NewMask := nil;
        if FAlphaMask <> nil then
          NewMask := RotateMask8(FAlphaMask, W, H, AngleDeg, OW, OH, Crop, False, True);
        if Expand then
        begin
          // pokrycie obrazu (0 w rogach), polaczone z dawna alfa
          Cov := RotateMask8(nil, W, H, AngleDeg, OW, OH, Crop, False, False);
          if NewMask <> nil then
          begin
            for Y := 0 to Cov.Height - 1 do
            begin
              PC := Cov.ScanLine[Y];
              PA := NewMask.ScanLine[Y];
              for X := 0 to Cov.Width - 1 do
                if PA[X] < PC[X] then PC[X] := PA[X];
            end;
            NewMask.Free;
          end;
          NewMask := Cov;
        end;
        FAlphaMask.Free;
        FAlphaMask := NewMask;
        FAlphaDirtyRect := Rect(0, 0, NewMask.Width, NewMask.Height);
      end;
      FSelection.Clear;
    end;
    Bitmap.Assign(NewBmp);
  finally
    NewBmp.Free;
  end;
end;

// Wezly sa na srodkach skrajnych pikseli (jak MakeQuad), PerspectiveWarp liczy
// na krawedziach pikseli: rogi prawe i dolne o piksel dalej, jak przy
// prostokacie (R + 1, B + 1).
function TfrmMain.SelectionQuad(out Quad: TQuad): Boolean;
var
  Pts: TArray<TPoint>;
  I: Integer;
begin
  Result := False;
  if (FBitmap.Width = 0) or not FSelection.IsValid then Exit;
  if not FSelection.TryGetQuadPoints(Pts) then Exit;
  Quad[0] := TPointF.Create(Pts[0].X, Pts[0].Y);
  Quad[1] := TPointF.Create(Pts[1].X + 1, Pts[1].Y);
  Quad[2] := TPointF.Create(Pts[2].X + 1, Pts[2].Y + 1);
  Quad[3] := TPointF.Create(Pts[3].X, Pts[3].Y + 1);
  for I := 0 to 3 do
  begin
    if Quad[I].X < 0 then Quad[I].X := 0
    else if Quad[I].X > FBitmap.Width then Quad[I].X := FBitmap.Width;
    if Quad[I].Y < 0 then Quad[I].Y := 0
    else if Quad[I].Y > FBitmap.Height then Quad[I].Y := FBitmap.Height;
  end;
  Result := QuadIsConvex(Quad);
end;

procedure TfrmMain.mnuPerspectiveClick(Sender: TObject);
var
  Quad: TQuad;
begin
  if FBitmap.Width = 0 then Exit;

  PerspectiveSourceBmp := FBitmap;
  PerspectiveHasStartQuad := SelectionQuad(PerspectiveStartQuad);
  try
    if not ShowPerspectiveDlg(Quad) then Exit;
  finally
    PerspectiveSourceBmp := nil;
    PerspectiveHasStartQuad := False;
  end;

  ApplyPerspective(Quad, T('Perspective correction'));
end;

procedure TfrmMain.ApplyPerspective(const Quad: TQuad; const OpName: string);
var
  OutW, OutH: Integer;
  SW: TStopwatch;
  Q: TQuad;
begin
  Q := Quad;
  PerspectiveOutputSize(Quad, OutW, OutH);
  if (OutW < 1) or (OutH < 1) then Exit;

  Screen.Cursor := crHourGlass;
  SW := TStopwatch.StartNew;
  try
    if not QuadIsConvex(Quad) then Exit;

    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    // Maska alfa (wytarte miejsca) przechodzi razem z obrazem; maska ochronna
    // jest odtwarzana jako pusta. Cofniecie przywraca obie maski razem
    // z obrazem (snapshot w UndoPushMasked).
    TransformWithAlpha(2,
      procedure(B: TBitmap)
      var
        Warped: TBitmap;
      begin
        Warped := PerspectiveWarp(B, Q, OutW, OutH);
        if Warped = nil then Exit;
        try
          B.Assign(Warped);
        finally
          Warped.Free;
        end;
      end);
    FDirty := True;
    UpdateCaption;
    if (FAlphaMask = nil) or
       (FAlphaMask.Width <> FBitmap.Width) or
       (FAlphaMask.Height <> FBitmap.Height) then
      ResetAlphaMask;
    ResetProtMask;
    FSelection.Clear;

    NotifyBitmapResized;
    UpdateStatusBar;
  finally
    SW.Stop;
    Screen.Cursor := crDefault;
  end;

  FinishEffect(OpName, SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuHistogramClick(Sender: TObject);
var
  Dlg: THistogramDlg;
begin
  if FBitmap.Width = 0 then Exit;
  HistogramSourceBmp := FBitmap;
  // Wybor trybu w oknie = podglad na obrazie (HistogramPreview, bez Cofnij i
  // makra). Po zamknieciu obraz wraca do stanu sprzed okna; OK z trybem
  // stosuje wyrownanie raz przez DoEqualize (jeden wpis w Cofnij i krok makra),
  // Anuluj zostawia oryginal.
  FHistOrig := TBitmap.Create;
  Dlg := nil;
  try
    FHistOrig.Assign(FBitmap);
    Dlg := THistogramDlg.Create(Application);
    Dlg.OnPreview := HistogramPreview;
    Dlg.CalcHistogram;
    Dlg.SetChannel('all');
    if Dlg.ShowModal = mrOk then
    begin
      HistogramPreview('');
      if Dlg.EqMode <> '' then
        DoEqualize(Dlg.EqMode);
    end
    else
      HistogramPreview('');
  finally
    Dlg.Free;
    FreeAndNil(FHistOrig);
  end;
end;

procedure TfrmMain.HistogramPreview(const Mode: string);
begin
  if FHistOrig = nil then Exit;
  FBitmap.Assign(FHistOrig);
  if Mode <> '' then
  begin
    EqualizeHistogram(FBitmap, Mode);
    if NeedEffectBackup then
      RestoreOutsideSelection(FHistOrig);
  end;
  InvalidatePreviewCache;
  PaintBox.Invalidate;
end;

procedure TfrmMain.DoEqualize(const Mode: string);
var
  SW: TStopwatch;
  Backup: TBitmap;
begin
  SW := TStopwatch.StartNew;
  Backup := nil;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  EqualizeHistogram(FBitmap, Mode);
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  gMacroPending.Code := 'EQUALIZE';
  gMacroPending.Params := Mode;
  FinishEffect(T('Histogram equalisation'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.SelectionRepaint(Sender: TObject);
begin
  if (FSelection.W > 0) and (FSelection.H > 0) then
    InvalidatePaintRect(SelectionScreenRect);
end;

function TfrmMain.SelectionScreenRect: TRect;
var
  L, T, R, B, M: Integer;
begin
  L := Round(Min(FSelection.X1, FSelection.X2) * FZoomFactor);
  T := Round(Min(FSelection.Y1, FSelection.Y2) * FZoomFactor);
  R := Round(Max(FSelection.X1, FSelection.X2) * FZoomFactor);
  B := Round(Max(FSelection.Y1, FSelection.Y2) * FZoomFactor);
  Result := Rect(L, T, R, B);
  M := 6;   // margines na uchwyty (8px) i kreski
  // widok Maska: zanikajace krycie siega Feather poza ramke
  if FSelectionView = svMask then
    Inc(M, Ceil(FSelection.Feather * FZoomFactor));
  System.Types.InflateRect(Result, M, M);
  // przyciemnienie poza kadrem (DrawCropShade) zmienia caly obraz - samo
  // otoczenie ramki zostawialo przyciemnione pasy wzdluz jej krawedzi
  if (gSelGrid > 0) and FShowSelection and (FBitmap <> nil) then
    Result := Rect(0, 0, Round(FBitmap.Width * FZoomFactor) + M,
      Round(FBitmap.Height * FZoomFactor) + M);
end;

// ProtOnly: wraca tylko pod maska ochronna (efekt wychodzacy poza zaznaczenie)
procedure TfrmMain.RestoreOutsideSelection(Backup: TBitmap; ProtOnly: Boolean);
var
  R: TRect;
  Y, X: Integer;
  DstRow, SrcRow: PRGBTripleArray;
  MP: PByte;
  SelValid, Coverage, ShapeSel: Boolean;
  SelRow: TBytes;  // przynaleznosc wiersza do zaznaczenia (RowMask)
  Alpha: TBytes;   // wtapianie krawedzi: krycie calego prostokata R
  AW: Integer;
begin
  if (Backup = nil) or (Backup.Width <> FBitmap.Width) or (Backup.Height <> FBitmap.Height) then
    Exit;
  SelValid := FSelection.IsValid and not ProtOnly;
  Coverage := (FProtCoverCount > 0) and (FProtMask <> nil) and
    (FProtMask.Width = FBitmap.Width) and (FProtMask.Height = FBitmap.Height);
  // ksztalt z samego zaznaczenia: region albo elipsa (nie z listy ksztaltow)
  ShapeSel := SelValid and (FSelection.HasRegion or (FSelection.ActiveShape = hsEllipse));
  if SelValid then
    R := FSelection.EffectRect(FBitmap.Width, FBitmap.Height)
  else
    R := Rect(0, 0, -1, -1);
  AW := R.Right - R.Left + 1;
  Alpha := nil;
  if SelValid and ((FSelection.Feather > 0) or FSelection.HasSoftRegion) then
    Alpha := FSelection.AlphaMap(R, FBitmap.Width, FBitmap.Height);
  if ShapeSel and (R.Right >= R.Left) then
    SetLength(SelRow, R.Right - R.Left + 1);
  for Y := 0 to FBitmap.Height - 1 do
  begin
    DstRow := FBitmap.ScanLine[Y];
    SrcRow := Backup.ScanLine[Y];
    if SelValid and (Y >= R.Top) and (Y <= R.Bottom) then
    begin
      // left side
      if R.Left > 0 then
        Move(SrcRow[0], DstRow[0], R.Left * 3);
      // right side
      X := R.Right + 1;
      if X < FBitmap.Width then
        Move(SrcRow[X], DstRow[X], (FBitmap.Width - X) * 3);
      // eliptyczne/lasso/różdżka: piksele wewnątrz bboxa, ale poza kształtem,
      // przywracane z Backup (efekt działa tylko w obrębie kształtu)
      if Alpha <> nil then
      begin
        for X := R.Left to R.Right do
          BlendPixel(@DstRow[X], @SrcRow[X], Alpha[(Y - R.Top) * AW + X - R.Left]);
      end
      else if ShapeSel and (Length(SelRow) > 0) then
      begin
        FSelection.RowMask(Y, R.Left, R.Right, @SelRow[0]);
        for X := R.Left to R.Right do
          if SelRow[X - R.Left] = 0 then
            DstRow[X] := SrcRow[X];
      end;
    end
    else if SelValid then
      Move(SrcRow[0], DstRow[0], FBitmap.Width * 3);
    // maska ochronna: piksele zakryte (255) przywracane z Backup niezależnie od selekcji
    if Coverage then
    begin
      MP := FProtMask.ScanLine[Y];
      for X := 0 to FBitmap.Width - 1 do
        if MP[X] <> 0 then
          DstRow[X] := SrcRow[X];
    end;
  end;
end;

procedure TfrmMain.RestoreOutsideSelectionRect(Dst, Backup: TBitmap;
  const DirtyR: TRect);
var
  W, H, DLeft, DTop, DRight, DBottom: Integer;
  EffR, InterR: TRect;
  Y, X, AW: Integer;
  DstRow, SrcRow: PRGBTripleArray;
  MP: PByte;
  SelValid, Coverage, ShapeSel, HasInter: Boolean;
  SelRow: TBytes;
  Alpha: TBytes;
begin
  if (Dst = nil) or (Backup = nil) or
     (Dst.Width <> Backup.Width) or (Dst.Height <> Backup.Height) then
    Exit;
  SelValid := FSelection.IsValid;
  Coverage := (FProtCoverCount > 0) and (FProtMask <> nil) and
    (FProtMask.Width = Dst.Width) and (FProtMask.Height = Dst.Height);
  if (not SelValid) and (not Coverage) then Exit;

  W := Dst.Width;
  H := Dst.Height;
  DLeft := Max(0, DirtyR.Left);
  DTop := Max(0, DirtyR.Top);
  DRight := Min(W - 1, DirtyR.Right - 1);
  DBottom := Min(H - 1, DirtyR.Bottom - 1);
  if (DRight < DLeft) or (DBottom < DTop) then Exit;

  ShapeSel := SelValid and (FSelection.HasRegion or (FSelection.ActiveShape = hsEllipse));
  HasInter := False;
  InterR := Rect(0, 0, -1, -1);
  Alpha := nil;
  AW := 0;
  if SelValid then
  begin
    EffR := FSelection.EffectRect(W, H);
    InterR := Rect(Max(DLeft, EffR.Left), Max(DTop, EffR.Top),
      Min(DRight, EffR.Right), Min(DBottom, EffR.Bottom));
    HasInter := (InterR.Right >= InterR.Left) and (InterR.Bottom >= InterR.Top);
    if HasInter then
    begin
      AW := InterR.Right - InterR.Left + 1;
      if (FSelection.Feather > 0) or FSelection.HasSoftRegion then
        Alpha := FSelection.AlphaMap(InterR, W, H)
      else if ShapeSel then
        SetLength(SelRow, AW);
    end;
  end;

  for Y := DTop to DBottom do
  begin
    DstRow := Dst.ScanLine[Y];
    SrcRow := Backup.ScanLine[Y];
    if SelValid then
    begin
      if HasInter and (Y >= InterR.Top) and (Y <= InterR.Bottom) then
      begin
        if InterR.Left > DLeft then
          Move(SrcRow[DLeft], DstRow[DLeft], (InterR.Left - DLeft) * 3);
        if InterR.Right < DRight then
          Move(SrcRow[InterR.Right + 1], DstRow[InterR.Right + 1],
            (DRight - InterR.Right) * 3);
        if Alpha <> nil then
        begin
          for X := InterR.Left to InterR.Right do
            BlendPixel(@DstRow[X], @SrcRow[X],
              Alpha[(Y - InterR.Top) * AW + X - InterR.Left]);
        end
        else if ShapeSel then
        begin
          FSelection.RowMask(Y, InterR.Left, InterR.Right, @SelRow[0]);
          for X := InterR.Left to InterR.Right do
            if SelRow[X - InterR.Left] = 0 then
              DstRow[X] := SrcRow[X];
        end;
      end
      else
        Move(SrcRow[DLeft], DstRow[DLeft], (DRight - DLeft + 1) * 3);
    end;
    if Coverage then
    begin
      MP := FProtMask.ScanLine[Y];
      for X := DLeft to DRight do
        if MP[X] <> 0 then
          DstRow[X] := SrcRow[X];
    end;
  end;
end;

procedure TfrmMain.RestoreOutsideSelectionMaskRect(DstMask, BackupMask: TBitmap;
  const DirtyR: TRect);
var
  W, H, DLeft, DTop, DRight, DBottom: Integer;
  EffR, InterR: TRect;
  Y, X, AW: Integer;
  DstRow, SrcRow, MP: PByte;
  A: Byte;
  SelValid, Coverage, ShapeSel, HasInter: Boolean;
  SelRow: TBytes;
  Alpha: TBytes;
begin
  if (DstMask = nil) or (BackupMask = nil) or
     (DstMask.Width <> BackupMask.Width) or (DstMask.Height <> BackupMask.Height) then
    Exit;
  SelValid := FSelection.IsValid;
  Coverage := (FProtCoverCount > 0) and (FProtMask <> nil) and
    (FProtMask.Width = DstMask.Width) and (FProtMask.Height = DstMask.Height);
  if (not SelValid) and (not Coverage) then Exit;

  W := DstMask.Width;
  H := DstMask.Height;
  DLeft := Max(0, DirtyR.Left);
  DTop := Max(0, DirtyR.Top);
  DRight := Min(W - 1, DirtyR.Right - 1);
  DBottom := Min(H - 1, DirtyR.Bottom - 1);
  if (DRight < DLeft) or (DBottom < DTop) then Exit;

  ShapeSel := SelValid and (FSelection.HasRegion or (FSelection.ActiveShape = hsEllipse));
  HasInter := False;
  InterR := Rect(0, 0, -1, -1);
  Alpha := nil;
  AW := 0;
  if SelValid then
  begin
    EffR := FSelection.EffectRect(W, H);
    InterR := Rect(Max(DLeft, EffR.Left), Max(DTop, EffR.Top),
      Min(DRight, EffR.Right), Min(DBottom, EffR.Bottom));
    HasInter := (InterR.Right >= InterR.Left) and (InterR.Bottom >= InterR.Top);
    if HasInter then
    begin
      AW := InterR.Right - InterR.Left + 1;
      if (FSelection.Feather > 0) or FSelection.HasSoftRegion then
        Alpha := FSelection.AlphaMap(InterR, W, H)
      else if ShapeSel then
        SetLength(SelRow, AW);
    end;
  end;

  for Y := DTop to DBottom do
  begin
    DstRow := DstMask.ScanLine[Y];
    SrcRow := BackupMask.ScanLine[Y];
    if SelValid then
    begin
      if HasInter and (Y >= InterR.Top) and (Y <= InterR.Bottom) then
      begin
        if InterR.Left > DLeft then
          Move(SrcRow[DLeft], DstRow[DLeft], InterR.Left - DLeft);
        if InterR.Right < DRight then
          Move(SrcRow[InterR.Right + 1], DstRow[InterR.Right + 1],
            DRight - InterR.Right);
        if Alpha <> nil then
        begin
          for X := InterR.Left to InterR.Right do
          begin
            A := Alpha[(Y - InterR.Top) * AW + X - InterR.Left];
            if A < 255 then
              DstRow[X] := (DstRow[X] * A + SrcRow[X] * (255 - A) + 127) div 255;
          end;
        end
        else if ShapeSel then
        begin
          FSelection.RowMask(Y, InterR.Left, InterR.Right, @SelRow[0]);
          for X := InterR.Left to InterR.Right do
            if SelRow[X - InterR.Left] = 0 then
              DstRow[X] := SrcRow[X];
        end;
      end
      else
        Move(SrcRow[DLeft], DstRow[DLeft], DRight - DLeft + 1);
    end;
    if Coverage then
    begin
      MP := FProtMask.ScanLine[Y];
      for X := DLeft to DRight do
        if MP[X] <> 0 then
          DstRow[X] := SrcRow[X];
    end;
  end;
end;

// Okno efektu na calym zdjeciu: maska samego podgladu z zaznaczenia i ochrony,
// zeby miejsca, ktore RestoreOutsideSelection przywroci, od razu wygladaly jak
// w oryginale. Na wynik nie wplywa.
function TfrmMain.RunWithPreviewMask(const Run: TFunc<TBitmap, Boolean>): Boolean;
var
  X, Y: Integer;
  P, MP: PByte;
  Prot: Boolean;

  procedure ClearMask;
  begin
    gEffectSelMask := nil;
    gEffectSelW := 0;
    gEffectSelH := 0;
    EffectMaskReset;
  end;

begin
  Prot := (FProtCoverCount > 0) and (FProtMask <> nil) and
    (FProtMask.Width = FBitmap.Width) and (FProtMask.Height = FBitmap.Height);
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) or
     not (Prot or FSelection.IsValid) then
    Exit(Run(FBitmap));
  try
    try
      if FSelection.IsValid then
        gEffectSelMask := FSelection.AlphaMap(
          Rect(0, 0, FBitmap.Width - 1, FBitmap.Height - 1),
          FBitmap.Width, FBitmap.Height)
      else
      begin
        SetLength(gEffectSelMask, FBitmap.Width * FBitmap.Height);
        FillChar(gEffectSelMask[0], Length(gEffectSelMask), 255);
      end;
      gEffectSelW := FBitmap.Width;
      gEffectSelH := FBitmap.Height;
      if Prot then
        for Y := 0 to FBitmap.Height - 1 do
        begin
          MP := FProtMask.ScanLine[Y];
          P := @gEffectSelMask[Y * FBitmap.Width];
          for X := 0 to FBitmap.Width - 1 do
            if MP[X] <> 0 then
              P[X] := 0;
        end;
    except
      // brak pamieci na maske: okno dziala dalej, podglad bez ochrony
      on EOutOfMemory do ClearMask;
    end;
    Result := Run(FBitmap);
  finally
    ClearMask;
  end;
end;

// Efekt przy zaznaczeniu liczony tylko na prostokacie zaznaczenia ze stalym
// marginesem (sasiedztwo pikseli: krawedzie, wytlaczanie, blask do 20 px).
// Run dostaje wycinek; po True wycinek wraca na miejsce, a piksele poza
// ksztaltem i chronione przywraca jak dotad RestoreOutsideSelection w handlerze.
// Bez zaznaczenia Run dostaje cale zdjecie. Tylko efekty, ktorych ustawienia
// nie zaleza od wymiarow obrazu (etap 1, 2026-11-24).
// AtSelection (etap 2, grupa 4): efekty zalezne od polozenia (winieta,
// znieksztalcenia, gradienty, Bokeh, Makieta) - wycinek bez marginesu, wiec
// srodek, pas i promien licza sie wzgledem zaznaczenia.
// Margin (2026-11-28, jak w Photoshopie): zasieg sasiedztwa efektu w pikselach
// calego zdjecia, z najwiekszej wartosci suwaka - piksele spoza zaznaczenia sa
// dostepne, wiec wynik w zaznaczeniu jak na calym zdjeciu. Bez AtSelection co
// najmniej cMargin; -1 = domyslnie (cMargin, przy AtSelection 0). AtSelection z
// marginesem: polozenie zaznaczenia w wycinku w gEffectGeom* (Bokeh, Makieta).
// FreeOutside: wynik wychodzi poza zaznaczenie w obrebie wycinka, zatrzymuje go
// tylko maska ochronna; zaznaczenie dostaje efekt w gEffectSrcMask.
function TfrmMain.RunOnSelectionCrop(const Run: TFunc<TBitmap, Boolean>;
  AtSelection: Boolean; Margin: Integer; FreeOutside: Boolean): Boolean;
const
  cMargin = 64;
var
  R: TRect;
  M, X0, Y0, X1, Y1, X, Y: Integer;
  Sub: TBitmap;
  P, MP: PByte;
  Prot: Boolean;
  Alpha: TBytes;
  AW: Integer;
begin
  if not FSelection.IsValid then
    Exit(RunWithPreviewMask(Run));
  // z wtapianiem prostokat poszerzony o Feather
  R := FSelection.EffectRect(FBitmap.Width, FBitmap.Height);
  if Margin >= 0 then M := Margin
  else if AtSelection then M := 0
  else M := cMargin;
  if not AtSelection then M := Max(M, cMargin);
  X0 := Max(0, R.Left - M);
  Y0 := Max(0, R.Top - M);
  X1 := Min(FBitmap.Width - 1, R.Right + M);
  Y1 := Min(FBitmap.Height - 1, R.Bottom + M);
  if (X1 < X0) or (Y1 < Y0) then
  begin
    // zaznaczenie w calosci poza zdjeciem: nie ma w nim zadnego swiatla
    if FreeOutside then Exit(False);
    Exit(Run(FBitmap));
  end;
  Sub := TBitmap.Create;
  try
    Sub.PixelFormat := pf24bit;
    Sub.SetSize(X1 - X0 + 1, Y1 - Y0 + 1);
    Sub.Canvas.CopyRect(Rect(0, 0, Sub.Width, Sub.Height), FBitmap.Canvas,
      Rect(X0, Y0, X1 + 1, Y1 + 1));
    // efekty z promieniem liczonym z szerokosci licza go wzgledem calego zdjecia
    gEffectRefScale := FBitmap.Width / Sub.Width;
    gEffectRefScaleY := FBitmap.Height / Sub.Height;
    // maska podgladu: ksztalt zaznaczenia i ochrona (jak RestoreOutsideSelection)
    gEffectSelW := Sub.Width;
    gEffectSelH := Sub.Height;
    SetLength(gEffectSelMask, Sub.Width * Sub.Height);   // zera
    Prot := (FProtCoverCount > 0) and (FProtMask <> nil) and
      (FProtMask.Width = FBitmap.Width) and (FProtMask.Height = FBitmap.Height);
    Alpha := FSelection.AlphaMap(R, FBitmap.Width, FBitmap.Height);
    AW := R.Right - R.Left + 1;
    for Y := Max(Y0, R.Top) to Min(Y1, R.Bottom) do
      Move(Alpha[(Y - R.Top) * AW],
        gEffectSelMask[(Y - Y0) * Sub.Width + (R.Left - X0)], AW);
    if FreeOutside then
    begin
      gEffectSrcMask := gEffectSelMask;
      gEffectSelMask := nil;
      SetLength(gEffectSelMask, Sub.Width * Sub.Height);
      FillChar(gEffectSelMask[0], Length(gEffectSelMask), 255);
    end;
    if Prot then
      for Y := Y0 to Y1 do
      begin
        MP := FProtMask.ScanLine[Y];
        P := @gEffectSelMask[(Y - Y0) * Sub.Width];
        for X := X0 to X1 do
          if MP[X] <> 0 then
            P[X - X0] := 0;
      end;
    // siatki rastrow od rogu zdjecia (uEffectScale.EffectOrgX/Y)
    gEffectOrgFX := X0 / Sub.Width;
    gEffectOrgFY := Y0 / Sub.Height;
    if AtSelection then
    begin
      gEffectGeomL := (R.Left - X0) / Sub.Width;
      gEffectGeomT := (R.Top - Y0) / Sub.Height;
      gEffectGeomR := (R.Right + 1 - X0) / Sub.Width;
      gEffectGeomB := (R.Bottom + 1 - Y0) / Sub.Height;
    end;
    try
      Result := Run(Sub);
    finally
      gEffectRefScale := 1.0;
      gEffectRefScaleY := 1.0;
      gEffectGeomL := 0.0;  gEffectGeomT := 0.0;
      gEffectGeomR := 1.0;  gEffectGeomB := 1.0;
      gEffectSelMask := nil;
      gEffectSrcMask := nil;
      EffectMaskReset;
      gEffectSelW := 0;
      gEffectSelH := 0;
      gEffectOrgFX := 0.0;
      gEffectOrgFY := 0.0;
    end;
    if Result then
      FBitmap.Canvas.Draw(X0, Y0, Sub);
  finally
    Sub.Free;
  end;
end;

function TfrmMain.NeedEffectBackup: Boolean;
begin
  Result := FSelection.IsValid or (FProtCoverCount > 0);
end;

procedure TfrmMain.mnuContrastClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowContrastDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Contrast'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuBrightnessClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowBrightnessDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Brightness'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGammaClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGammaDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Gamma correction'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuLevelsClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLevelsDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Levels'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuCurvesClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowCurvesDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Curves'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuShadowHighClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowShadowHighDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Shadows and highlights'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuWBClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowWBDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('White balance'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGradFilterClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGradFilterDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Graduated filter'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuHSBClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowHSBDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('HSB balance'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuSelectiveColourClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSelectiveColourDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Selective colour'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// BR-29: gotowy wyglad kolorow z pliku .cube (uLut3D, frmLutDlg)
procedure TfrmMain.mnuLutClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLutDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Look from LUT file (.cube)'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Kolorystyka ze zdjecia wzorcowego (uPhotoLook, frmPhotoLookDlg)
procedure TfrmMain.mnuPhotoLookClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowPhotoLookDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Colours from a photo'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuColorBalanceClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowColorBalanceDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Colour balance'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// BR-16: obraz zapisany w innej przestrzeni barw bez osadzonego profilu -
// przeliczenie wybranego profilu do sRGB, zawsze calego obrazu (zaznaczenie
// i maska ochronna bez znaczenia: profil dotyczy pliku). Obraz juz przeliczony
// z profilu osadzonego (albo po wczesniejszym przypisaniu) - blokada, bo druga
// konwersja znieksztalcilaby kolory; inny wybor = Cofnij i ponownie.
procedure TfrmMain.mnuAssignProfileClick(Sender: TObject);
var
  Elapsed: Double;
  Pre: Integer;
begin
  if FBitmap.Width = 0 then Exit;
  if FLoadedICCState = icsConverted then
  begin
    MessageDlg(T('This image has already been converted to sRGB from the profile embedded in the file. Assigning another profile would distort the colours.'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  if not ColorEngineAvailable then
  begin
    MessageDlg(T('The lcms2.dll file is missing from the program folder.'),
      mtError, [mbOK], 0);
    Exit;
  end;
  // plik bez profilu z EXIF Adobe RGB (R03): ta pozycja zaznaczona na starcie
  Pre := -1;
  if (FLoadedICCState = icsNoProfile) and (FFilePath <> '') and
     ExifSaysAdobeRGB(FFilePath) then
    Pre := Ord(rsAdobeRGB);
  UndoPush(FBitmap);
  if ShowAssignProfileDlg(FBitmap, Pre, Elapsed) then
  begin
    // piksele sa juz w sRGB: zapis osadzi sRGB (nie profil zrodla), a Cofnij
    // przywroci poprzedni stan razem z pikselami (uUndo)
    SetLoadedICCState(icsConverted);
    FinishEffect(T('Assign colour profile'), Elapsed);
  end;
end;

procedure TfrmMain.mnuChromaAberClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowChromaAberDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Chromatic aberration correction'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuSharpenClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSharpenDlg(B, Elapsed); end, False,
    Round(30 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Sharpen'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuDenoiseClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  // margines 32 px: filtr korzysta z sasiedztwa (zasieg do 24 px)
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowDenoiseDlg(B, Elapsed); end, False, 32) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Noise reduction'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuHDR1Click(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowHDR1Dlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Vivid'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuHDR2Click(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowWzmocnienieDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Photo enhancement'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuEmergoClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowEmergoDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Emergo'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRemoveHazeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowUsunMgleDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Haze removal'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuSelSizeClick(Sender: TObject);
var
  W, H: Integer;
begin
  if FBitmap.Width = 0 then Exit;
  // region nie ma swoich wymiarow (pozycja wyszarzona w mnuToolsClick)
  if FSelection.Active and FSelection.HasRegion then Exit;
  if FSelection.Active then
  begin
    W := Round(FSelection.W);
    H := Round(FSelection.H);
  end
  else
  begin
    W := FBitmap.Width div 2;
    H := FBitmap.Height div 2;
  end;
  if ShowSelSizeDlg(W, H) then
  begin
    if (W > 0) and (H > 0) then
    begin
      if FSelection.Active then
        FSelection.SetSizeKeepTopLeft(W, H, FBitmap.Width, FBitmap.Height)
      else
      begin
        FSelection.SetSizeCentered(W, H, FBitmap.Width, FBitmap.Height);
        FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
      end;
      UpdateStatusBar;
      PaintBox.Invalidate;
    end;
  end;
end;

// Zaznacz kolor lub tony (2026-12-22): miekka maska z okna zastepuje biezace
// zaznaczenie. Pusta maska - poprzednie zaznaczenie zostaje.
procedure TfrmMain.mnuSelColorRangeClick(Sender: TObject);
var
  Mask: TBitmap;
  Elapsed: Double;
  X, Y: Integer;
  Row: PByte;
  HasAny: Boolean;
begin
  if (FBitmap = nil) or (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  Mask := ShowSelectColorRangeDlg(FBitmap, Elapsed);
  if Mask = nil then Exit;
  try
    HasAny := False;
    for Y := 0 to Mask.Height - 1 do
    begin
      Row := Mask.ScanLine[Y];
      for X := 0 to Mask.Width - 1 do
        if Row[X] <> 0 then
        begin
          HasAny := True;
          Break;
        end;
      if HasAny then Break;
    end;
    if not HasAny then Exit;
    if FSelection.Active then
      InvalidatePaintRect(SelectionScreenRect);
    FSelecting := False;
    FSelMode := 'new';
    if FActiveToolKind <> tkSelection then
      ActivateTool(tkSelection);
    if (FSelPanelOp in [soAdd, soSub]) and FSelection.Active then
      FSelection.CombineWithMask(Mask, FSelPanelOp)
    else
      FSelection.SetRegionFromMask(Mask);
    FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
    UpdateStatusBar;
    UpdateUndoStatus;
    PaintBox.Invalidate;
    if (SelDlgInst <> nil) and SelDlgInst.Visible then
      SelDlgInst.SyncStatus;
  finally
    Mask.Free;
  end;
end;

procedure TfrmMain.mnuCropToSelClick(Sender: TObject);
var
  Cropped: TBitmap;
  R: TRect;
  Quad: TQuad;
  SW: TStopwatch;
begin
  if FLassoDrawing or FCombineActive then Exit;   // trwa rysowanie kawalka
  if (FBitmap.Width = 0) or (not FSelection.IsValid) then Exit;
  // czworokat z 4 wezlow: wytnij i wyprostuj (Korekta perspektywy); prostokat
  // z wezlami w osiach zostaje zwyklym kadrowaniem
  if SelectionQuad(Quad) and
     not ((Quad[0].Y = Quad[1].Y) and (Quad[2].Y = Quad[3].Y) and
          (Quad[0].X = Quad[3].X) and (Quad[1].X = Quad[2].X)) then
  begin
    FCropSelValid := False;   // Cofnij nie odtwarza prostokata kadru
    ApplyPerspective(Quad, T('Crop to selection'));
    Exit;
  end;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  Cropped := SelectionCrop(FBitmap, FSelection);
  if Cropped <> nil then
  begin
    R := FSelection.ClampedRect(FBitmap.Width, FBitmap.Height);
    // zaznaczenie kadru do przywrocenia po Cofnij (rozdzka/lasso -> prostokat kadru)
    if FSelection.HasRegion then
    begin
      FCropSelX1 := R.Left;  FCropSelY1 := R.Top;
      FCropSelX2 := R.Right + 1;  FCropSelY2 := R.Bottom + 1;
      FCropSelShape := hsRect;
    end
    else
    begin
      FCropSelX1 := FSelection.X1;  FCropSelY1 := FSelection.Y1;
      FCropSelX2 := FSelection.X2;  FCropSelY2 := FSelection.Y2;
      FCropSelShape := FSelection.ActiveShape;
    end;
    ProtCrop(R);
    AlphaCrop(R);
    FSelection.Clear;
    FBitmap.Assign(Cropped);
    Cropped.Free;
    NotifyBitmapResized;
    UpdateStatusBar;
    FinishEffect(T('Crop to selection'), SW.Elapsed.TotalSeconds);
    FCropUndoDepth := UndoPos;   // krok kadrowania po zatwierdzeniu
    FCropSelValid := True;
  end;
end;

procedure TfrmMain.SetSelectionShape(AShape: THitShape);
begin
  CancelLassoDrawing;
  FSelection.Shape := AShape;
  if FActiveToolKind <> tkSelection then
    ActivateTool(tkSelection);
  if FSelection.Active and FSelection.IsValid then
    InvalidatePaintRect(SelectionScreenRect);
  if (FToolsDlg <> nil) and FToolsDlg.Visible then
    FToolsDlg.RefreshToleranceVisibility;
end;

procedure TfrmMain.DoSetSelectionShape(AShape: THitShape);
begin
  SetSelectionShape(AShape);
end;

procedure TfrmMain.RecomputeWandFromSeed;
begin
  // Ponowne zalewanie od zapamiętanego punktu (bez nowego kliknięcia) po
  // zmianie tolerancji. Parametr tolerancji: 0..100 -> 0..255 (jak różdżka).
  if FBitmap = nil then Exit;
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  if FSelection.Shape <> hsWand then Exit;
  if not FSelection.HasValidSeed then Exit;
  if FSelection.Active then
    InvalidatePaintRect(SelectionScreenRect);
  FSelection.RecomputeFromSeed(FBitmap, FRetouchTolerance * 51 div 20);
  if FSelection.Active then
  begin
    InvalidatePaintRect(SelectionScreenRect);
    UpdateStatusBar;
  end;
end;

procedure TfrmMain.WandDebounceTimerProc(Sender: TObject);
begin
  if FWandDebounceTimer <> nil then
    FWandDebounceTimer.Enabled := False;
  RecomputeWandFromSeed;
end;

function TfrmMain.GetSelectionView: TSelectionView;
begin
  Result := FSelectionView;
end;

function TfrmMain.ProtMaskShown: Boolean;
begin
  Result := FShowProtMask;
end;

function TfrmMain.ProtMaskCovered: Boolean;
begin
  Result := (FProtMask <> nil) and (FProtCoverCount > 0);
end;

procedure TfrmMain.SetSelectionView(AView: TSelectionView);
begin
  FSelectionView := AView;
  FSelection.View := AView;   // silnik rysuje wg TSelection.FView
  if FSelection.Active then
    PaintBox.Invalidate;      // zanikajace krycie siega poza ramke
end;

procedure TfrmMain.DebouncedWandFromSeed(ADelayMs: Integer);
begin
  if FWandDebounceTimer = nil then
  begin
    FWandDebounceTimer := TTimer.Create(Self);
    FWandDebounceTimer.OnTimer := WandDebounceTimerProc;
  end;
  FWandDebounceTimer.Enabled := False;
  FWandDebounceTimer.Interval := ADelayMs;
  FWandDebounceTimer.Enabled := True;
end;

procedure TfrmMain.mnuResizeClick(Sender: TObject);
var
  NewW, NewH: Integer;
  Sampling: TResampleMethod;
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  ResizeSourceBmp := FBitmap;
  if ShowResizeDlg(NewW, NewH, Sampling) then
  begin
    SW := TStopwatch.StartNew;
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    TransformWithAlpha(ResizeRadius(FBitmap.Width, FBitmap.Height, NewW, NewH),
      procedure(B: TBitmap)
      begin
        ImageResizeSampled(B, NewW, NewH, Sampling);
      end);
    ProtResize(NewW, NewH);
    FSelection.Clear;
    NotifyBitmapResized; FinishEffect(T('Resize'), SW.Elapsed.TotalSeconds);
  end;
  ResizeSourceBmp := nil;
end;

procedure TfrmMain.mnuResizeCropClick(Sender: TObject);
var
  NewW, NewH, Corner: Integer;
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  ResizeCropSourceBmp := FBitmap;
  if ShowResizeCropDlg(NewW, NewH, Corner) then
  begin
    SW := TStopwatch.StartNew;
    gMacroPending.Code := 'RESIZECROP';
    gMacroPending.Params := IntToStr(NewW) + '|' + IntToStr(NewH) + '|' + IntToStr(Corner);
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    ResizeCropWithAlpha(NewW, NewH, Corner);
    ProtResizeCrop(NewW, NewH, Corner);
    FSelection.Clear;
    NotifyBitmapResized; FinishEffect(T('Fit to size with crop'), SW.Elapsed.TotalSeconds);
  end;
  ResizeCropSourceBmp := nil;
end;

// Rozmiar plotna (frmCanvasSizeDlg): pas wokol zdjecia; zawsze caly obraz,
// zaznaczenie usuwane jak przy innych zmianach wymiarow.
procedure TfrmMain.mnuCanvasSizeClick(Sender: TObject);
var
  MarginPct, BottomPct, L, T, R, B: Integer;
  Color: TColor;
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  if ShowCanvasSizeDlg(FBitmap, MarginPct, BottomPct, Color) then
  begin
    gMacroPending.Code := 'CANVAS';
    gMacroPending.Params := CanvasParams(MarginPct, BottomPct, Color);
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    SW := TStopwatch.StartNew;
    CanvasMargins(FBitmap.Width, FBitmap.Height, MarginPct, BottomPct,
      L, T, R, B);
    DoCanvasSize(FBitmap, MarginPct, BottomPct, Color);
    PadMasks(L, T, R, B);
    FSelection.Clear;
    NotifyBitmapResized;
    FinishEffect(uI18n.T('Frame and passe-partout'), SW.Elapsed.TotalSeconds);
  end;
end;

// Podpis z EXIF pliku zrodlowego; odczyt raz na plik (menu odswiezane czesto).
function TfrmMain.HasExifCaption: Boolean;
var
  Key: string;
begin
  if (FFilePath = '') or (FFragmentOf <> '') then
    Key := ''
  else
    Key := FFilePath;
  if Key <> FExifCapKey then
  begin
    FExifCapKey := Key;
    FExifCap1 := '';
    FExifCap2 := '';
    if Key <> '' then
      ReadExifCaption(Key, FExifCap1, FExifCap2);
  end;
  Result := (FExifCap1 <> '') or (FExifCap2 <> '');
end;

// Podpis dla kroku EXIFFRAME: obraz w edytorze - z jego pliku (HasExifCaption),
// wsad - z pliku w obrobce (FBatchSrcPath), odczyt raz na plik.
function TfrmMain.ExifCaptionFor(Bitmap: TBitmap; out ALine1, ALine2: string): Boolean;
begin
  if Bitmap = FBitmap then
  begin
    Result := HasExifCaption;
    ALine1 := FExifCap1;
    ALine2 := FExifCap2;
    Exit;
  end;
  if FBatchSrcPath <> FBatchCapKey then
  begin
    FBatchCapKey := FBatchSrcPath;
    FBatchCap1 := '';
    FBatchCap2 := '';
    if FBatchSrcPath <> '' then
      ReadExifCaption(FBatchSrcPath, FBatchCap1, FBatchCap2);
  end;
  ALine1 := FBatchCap1;
  ALine2 := FBatchCap2;
  Result := (ALine1 <> '') or (ALine2 <> '');
end;

// Ramka z danymi EXIF (frmExifFrameDlg): pas wokol zdjecia z podpisem aparatu
// i ekspozycji. Makro (EXIFFRAME) zapisuje sam styl ramki; podpis jest
// czytany osobno z kazdego pliku (ExifCaptionFor), bez EXIF krok jest pomijany.
procedure TfrmMain.mnuExifFrameClick(Sender: TObject);
var
  L, T, R, B: Integer;
  Elapsed: Double;
begin
  if (FBitmap.Width = 0) or not HasExifCaption then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  if ShowExifFrameDlg(FBitmap, FExifCap1, FExifCap2, L, T, R, B, Elapsed) then
  begin
    gMacroPending.Code := 'EXIFFRAME';
    gMacroPending.Params := ExifFrameLastParams;
    PadMasks(L, T, R, B);
    FSelection.Clear;
    NotifyBitmapResized;
    FinishEffect(uI18n.T('EXIF data frame'), Elapsed);
  end;
end;

// Odbitka (frmPhotoPrintDlg, uPhotoPrint): zdjecie na dawnym papierze, brzeg
// prosty albo zabkowany; zawsze caly obraz, poza zabkami przezroczystosc.
procedure TfrmMain.mnuPhotoPrintClick(Sender: TObject);
var
  Params: TPhotoPrintParams;
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  if not ShowPhotoPrintDlg(FBitmap, FAlphaMask, Params) then Exit;
  gMacroPending.Code := 'PHOTOPRINT';
  gMacroPending.Params := PhotoPrintToParams(Params);
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  Screen.Cursor := crHourGlass;
  SW := TStopwatch.StartNew;
  try
    ApplyPhotoPrint(FBitmap, Params);
  finally
    Screen.Cursor := crDefault;
  end;
  NotifyBitmapResized;
  FinishEffect(uI18n.T('Photo print'), SW.Elapsed.TotalSeconds);
end;

// Odbitka z okna, z makra i we wsadzie. W edytorze: maska przezroczystosci
// = zabki (wymazane miejsca sa juz bialym papierem), maska ochronna jedzie
// ze zdjeciem, DPI odpowiada rozmiarowi odbitki w centymetrach. We wsadzie maske
// i DPI odbiera BatchProcess.
procedure TfrmMain.ApplyPhotoPrint(Bitmap: TBitmap;
  const AParams: TPhotoPrintParams);
var
  Mask, Prot: TBitmap;
  Place: TPhotoPrintPlace;
  Y: Integer;
begin
  DoPhotoPrint(Bitmap, StepAlpha(Bitmap), AParams, Mask, Place);
  if Bitmap <> FBitmap then
  begin
    FBatchPrintMask.Free;
    FBatchPrintMask := Mask;
    FBatchPrintDpi := Place.Dpi;
    Exit;
  end;
  FAlphaMask.Free;
  FAlphaMask := Mask;
  RecalcAlphaDirtyRect;
  if FProtMask <> nil then
  begin
    Prot := TBitmap.Create;
    Prot.PixelFormat := pf8bit;
    Prot.SetSize(Place.FullW, Place.FullH);
    for Y := 0 to Prot.Height - 1 do
      FillChar(Prot.ScanLine[Y]^, Prot.Width, 0);
    for Y := 0 to Place.PicH - 1 do
      Move((PByte(FProtMask.ScanLine[Y + Place.CropY]) + Place.CropX)^,
        (PByte(Prot.ScanLine[Y + Place.PicY]) + Place.PicX)^, Place.PicW);
    FProtMask.Free;
    FProtMask := Prot;
    RecalcProtCoverCount;
  end;
  FSelection.Clear;
  SetImageDpi(Place.Dpi);
end;

// Zmien DPI (frmDpiDlg): gestosc do zapisu i druku, piksele bez zmian.
// Krok Cofnij (DPI wraca z historii), obraz oznaczony jako zmieniony.
procedure TfrmMain.mnuChangeDpiClick(Sender: TObject);
var
  NewDpi: Integer;
begin
  if FBitmap.Width = 0 then Exit;
  NewDpi := FImageDpi;
  if not ShowDpiDlg(FBitmap.Width, FBitmap.Height, NewDpi) then Exit;
  if NewDpi = FImageDpi then Exit;
  gMacroPending.Code := 'SETDPI';
  gMacroPending.Params := IntToStr(NewDpi);
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  SetImageDpi(NewDpi);
  FinishEffect(uI18n.T('Change DPI'), 0);
  SetOperationInfo(uI18n.T('Change DPI') + LabelColon + IntToStr(NewDpi) + ' DPI', 0);
end;

procedure TfrmMain.SetImageDpi(ADpi: Integer);
begin
  if ADpi <= 0 then
    ADpi := 96;
  FImageDpi := ADpi;
  UndoSetCurrentDpi(ADpi);
end;

procedure TfrmMain.SetLoadedICCState(AState: TICCState; AOriginal: Boolean);
begin
  FLoadedICCState := AState;
  if AOriginal then
    FOriginalICCState := AState;
  UndoSetCurrentICCState(Ord(AState));
end;

// Maski po dodaniu pasa wokol obrazu: przezroczystosc - nowy pas kryjacy
// (255), maska ochronna - nowy pas wolny (0).
procedure TfrmMain.PadMasks(L, T, R, B: Integer);

  function Pad(Src: TBitmap; Fill: Byte): TBitmap;
  var
    Y: Integer;
  begin
    Result := TBitmap.Create;
    Result.PixelFormat := pf8bit;
    Result.SetSize(Src.Width + L + R, Src.Height + T + B);
    for Y := 0 to Result.Height - 1 do
      FillChar(Result.ScanLine[Y]^, Result.Width, Fill);
    for Y := 0 to Src.Height - 1 do
      Move(Src.ScanLine[Y]^, (PByte(Result.ScanLine[Y + T]) + L)^, Src.Width);
  end;

var
  N: TBitmap;
begin
  if L + T + R + B = 0 then Exit;
  if FAlphaMask <> nil then
  begin
    N := Pad(FAlphaMask, 255);
    FAlphaMask.Free;
    FAlphaMask := N;
    RecalcAlphaDirtyRect;
  end;
  if FProtMask <> nil then
  begin
    N := Pad(FProtMask, 0);
    FProtMask.Free;
    FProtMask := N;
    if not FProtDirtyRect.IsEmpty then
      FProtDirtyRect.Offset(L, T);
  end;
end;

procedure TfrmMain.mnuTilesClick(Sender: TObject);
var
  NewW, NewH, TileW, TileH: Integer;
  SW: TStopwatch;
begin
  if FBitmap.Width = 0 then Exit;
  TileSourceBmp := FBitmap;
  if ShowTileDlg(NewW, NewH, TileW, TileH) then
  begin
    SW := TStopwatch.StartNew;
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    ImageTile(FBitmap, NewW, NewH, TileW, TileH);
    ResetAlphaMask;
    ResetProtMask;
    FSelection.Clear;
    UpdateZoomFit; FinishEffect(T('Tiling'), SW.Elapsed.TotalSeconds);
  end;
  TileSourceBmp := nil;
end;

{ ========================================================================= }
{  Efekty }
{ ========================================================================= }

procedure TfrmMain.mnuTintClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowKolorowanieDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Colourise'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuDuotoneClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowDuotoneDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Duotone'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuTritoneClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowTritoneDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Tritone'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuQuadtoneClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowQuadToneDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Quad-tone'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuSepiaClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSepiaDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Sepia'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuCyanotypeClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoDuotone(FBitmap, RGB(0, 20, 60), RGB(200, 225, 255));
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Cyanotype'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuSaltprintClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoDuotone(FBitmap, RGB(61, 26, 0), RGB(255, 245, 224));
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Salt print'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuXrayClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoXray(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('X-Ray'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuFalseIRClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoFalseIR(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('False-colour infrared'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuNightVisionClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoNightVision(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Night vision'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuThermalClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  DoThermal(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Thermal'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuOrtonClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin DoOrton(B); Result := True; end, False,
    Min(FBitmap.Width, FBitmap.Height) div 20 + 2);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Orton'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuBWClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowBWDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Black & white'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGrayClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  // ta sama procedura co w makrze i w Mieszaniu efektow (frmBlendDlg)
  DoGray(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  gMacroPending.Code := 'GRAY';
  gMacroPending.Params := '';
  FinishEffect(T('Greyscale'), SW.Elapsed.TotalSeconds);
end;

// Odnawianie starej odbitki (frmOldPrintDlg). Przy zaznaczeniu kolory liczone
// tylko z niego: margines wycinka (biala ramka skanera) nie jest mierzony.
procedure TfrmMain.mnuOldPrintClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowOldPrintDlg(B, Elapsed, FSelection.IsValid); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Restore old print'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Palec na obiektywie (frmFingerDlg). Palec szukany na calym zdjeciu, poza
// zaznaczeniem i pod maska ochronna wraca oryginal. Uciecie zaslonietej czesci
// na koncu, razem z maskami.
procedure TfrmMain.mnuFingerClick(Sender: TObject);
var
  Elapsed: Double;
  Backup, Cropped: TBitmap;
  Crop, R: TRect;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  if RunWithPreviewMask(function(B: TBitmap): Boolean
    begin Result := ShowFingerDlg(B, Crop, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    // krok historii przed kadrowaniem: Cofnij ma wrocic do zdjecia bez palca,
    // a nie od razu do palca
    FinishEffect(T('Finger over the lens'), Elapsed);
    if (Crop.Right - Crop.Left < FBitmap.Width) or
       (Crop.Bottom - Crop.Top < FBitmap.Height) then
    begin
      SW := TStopwatch.StartNew;
      UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
      Cropped := TBitmap.Create;
      try
        Cropped.PixelFormat := pf24bit;
        Cropped.SetSize(Crop.Right - Crop.Left, Crop.Bottom - Crop.Top);
        BitBlt(Cropped.Canvas.Handle, 0, 0, Cropped.Width, Cropped.Height,
          FBitmap.Canvas.Handle, Crop.Left, Crop.Top, SRCCOPY);
        // maski licza z prawa i dolna krawedzia wlacznie
        R := Rect(Crop.Left, Crop.Top, Crop.Right - 1, Crop.Bottom - 1);
        ProtCrop(R);
        AlphaCrop(R);
        FSelection.Clear;
        FBitmap.Assign(Cropped);
      finally
        Cropped.Free;
      end;
      NotifyBitmapResized;
      UpdateStatusBar;
      FinishEffect(T('Crop'), SW.Elapsed.TotalSeconds);
    end;
  end
  else if Backup <> nil then Backup.Free;
end;

// Automatyczna korekta (frmAutoCorrectDlg): okno z podgladem, wybor tonow,
// kontrastu albo kolorow. Liczone z calego zdjecia, poza zaznaczeniem
// przywrocony oryginal (zasada "przez okienko"), jak Szarosc.
procedure TfrmMain.mnuAutoCorrectClick(Sender: TObject);
const
  cNames: array[0..3] of string = ('Auto tone', 'Auto contrast', 'Auto colour',
    'Auto brightness');
var
  Backup: TBitmap;
  Elapsed: Double;
  Kind: Integer;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunWithPreviewMask(function(B: TBitmap): Boolean
    begin Result := ShowAutoCorrectDlg(B, FAlphaMask, Elapsed, Kind); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T(cNames[Kind]), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGrayMixClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGrayMixDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Greyscale with filters'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuColorKeyClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowColorKeyDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Keep one colour'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Filtr gwiazdkowy: promienie od swiatel spoza zaznaczenia tez wchodza
// w zaznaczenie - margines = najdluzszy promien (30% krotszego boku).
// Zaznaczenie wskazuje swiatla, promienie wychodza poza nie. Margines: najdluzszy
// promien (cStarLenMax = 0,30 krotszego boku) z zapasem na srodek plamy swiatla.
procedure TfrmMain.mnuStarFilterClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowStarDlg(B, Elapsed); end, False,
    Round(0.40 * Min(FBitmap.Width, FBitmap.Height)) + 2, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup, True); Backup.Free; end;
    FinishEffect(T('Star filter'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Obraz z liter (frmAsciiArtDlg): siatka znakow od rogu zaznaczenia, wielkosc
// znaku wzgledem zaznaczenia - jak efekty zalezne od polozenia.
procedure TfrmMain.mnuAsciiArtClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowAsciiArtDlg(B, Elapsed); end, True, 0) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Image from letters'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Rozmycie promieniste: srodek wzgledem zaznaczenia jak w Sztucznym bokeh.
// Przejrzystosc (frmClarityDlg): lokalny kontrast w poltonach; margines
// wycinka = rozmycie (do 10% krotszego boku) z zapasem.
procedure TfrmMain.mnuClarityClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowClarityDlg(B, Elapsed); end, True,
    Round(0.12 * Min(FBitmap.Width, FBitmap.Height)) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Clarity'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRadialBlurClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRadialBlurDlg(B, Elapsed); end, True,
    Round(0.15 * Max(FBitmap.Width, FBitmap.Height)) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Radial blur'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuMotionBlurClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowMotionBlurDlg(B, False, Elapsed); end, False,
    MotionMaxLenPx(FBitmap.Width, FBitmap.Height)) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Motion blur'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuWindClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowMotionBlurDlg(B, True, Elapsed); end, False,
    MotionMaxLenPx(FBitmap.Width, FBitmap.Height)) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Wind'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuMosaicClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowMosaicDlg(B, Elapsed); end, False,
    MosaicMaxTilePx(FBitmap.Width, FBitmap.Height)) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Mosaic with grout'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuInvertClick(Sender: TObject);
var
  Backup: TBitmap;
  SW: TStopwatch;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  SW := TStopwatch.StartNew;
  // ta sama procedura co w makrze i w Mieszaniu efektow (frmBlendDlg)
  DoInvert(FBitmap);
  SW.Stop;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  gMacroPending.Code := 'INVERT';
  gMacroPending.Params := '';
  FinishEffect(T('Negative'), SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuSolarizeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSolarizeDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Solarise'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuFilmGrainClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowFilmGrainDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Film grain'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuAutochromeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowAutochromeDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Autochrome'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuOleoClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowOleoDlg(B, Elapsed); end, False,
    Round(10 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Oil paint'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuCharcoalClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
  OK: Boolean;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  // Zaznaczenie: Wegiel na wycinku z marginesem (najgrubsza kreska + rozmycie
  // + zapas), kreska wg szerokosci calego zdjecia (RefWidth)
  OK := RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowCharcoalDlg(B, Elapsed, FBitmap.Width); end, False,
    Round(30 * FBitmap.Width / 1000) + Max(1, Round(2 * FBitmap.Width / 1000)) + 32);
  if OK then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Charcoal'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuObrysClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowObrysDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Outline'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuBlurClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowBlurDlg(B, Elapsed); end, False,
    Round(30 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Blur'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuEmbossClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowEmbossDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Emboss'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuReliefClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowReliefDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Relief'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuPixelateClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowPixelateDlg(B, Elapsed); end, False,
    Round(50 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Pixelate'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuStereogramClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if ShowStereogramDlg(FBitmap, Elapsed) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Stereogram'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuVignetteClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowVignetteDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Vignette'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Reflektor: srodek swiatla wzgledem zaznaczenia jak w Winietowaniu.
procedure TfrmMain.mnuSpotlightClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSpotlightDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Spotlight'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuBokehClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowBokehDlg(B, Elapsed); end, True,
    Round(50 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Fake bokeh'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuMakietaClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowMakietaDlg(B, Elapsed); end, True,
    Round(50 * FBitmap.Width / 1000) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Tilt-shift (miniature)'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuComicClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowComicDlg(B, Elapsed); end, False,
    Round(Sqrt(Int64(FBitmap.Width) * FBitmap.Height) * (40 / 600 + 1 / 120)) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    // nazwa stylu z tabeli stylow okna Komiksu (frmComicDlg.cComicStyles)
    FinishEffect(T('Comic') + LabelColon + ComicLastStyleName, Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuQuantizeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowQuantizeDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Posterise'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuEdgeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowEdgeDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Edge detection'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGlowClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGlowDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Glow'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuCrossProcessClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowCrossProcessDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Incorrect development'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGlitchClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGlitchDlg(B, Elapsed); end, False,
    Round(0.17 * FBitmap.Width) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Glitch'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Efekt bez kroku makra: bez komunikatu brakowaloby go w makrze po cichu.
procedure TellNotRecorded(const EffectName: string);
begin
  if MacroRecorder.IsActive then
    MessageDlg(Format(T('The "%s" function is not saved in macros.'), [EffectName]) + #13#10 +
      T('Recording has not been interrupted.'), mtInformation, [mbOK], 0);
end;

procedure TfrmMain.mnuBlendClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowBlendDlg(B, Elapsed); end, False,
    Min(FBitmap.Width, FBitmap.Height) div 20 + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Effect Blend'), Elapsed);
    TellNotRecorded(T('Effect Blend'));
  end
  else if Backup <> nil then Backup.Free;
end;

{ ========================================================================= }
{  Druk }
{ ========================================================================= }

procedure TfrmMain.mnuCMYKClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowCmykDlg(B, Elapsed); end, False,
    Round(0.02 * Max(FBitmap.Width, FBitmap.Height)) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('CMYK misregistration'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuLinocutClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLinocutDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Threshold'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuLinocut2Click(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLinocut2Dlg(B, Elapsed); end, False,
    Round(0.12 * Max(FBitmap.Width, FBitmap.Height)) + 2) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Linocut'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuStencilClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowStencilDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Mimeograph'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuEngravingClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowEngravingDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Engraving'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuLineRasterClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLineRasterDlg(B, Elapsed); end, False,
    200) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Line raster'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRasterPunktowyClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRasterPunktowyDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Dot raster'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuPoissonClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowPoissonDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Poisson raster'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRasterKrzyzowyClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRasterKrzyzowyDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Cross raster'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuCrosshatchClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowCrosshatchDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Crosshatch'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuHalftoneClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowHalftoneDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Halftone'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuStippleClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowStippleDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Stipple'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuDiceClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowDiceDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Dice'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Wymiary wyniku zaleza od liczby kostek, wiec zawsze caly obraz; maski
// i zaznaczenie jak przy innych zmianach wymiarow (mnuResizeClick).
procedure TfrmMain.mnuImageFromDiceClick(Sender: TObject);
var
  Elapsed: Double;
begin
  if FBitmap.Width = 0 then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  if ShowDiceImgDlg(FBitmap, Elapsed) then
  begin
    ProtResize(FBitmap.Width, FBitmap.Height);
    AlphaResize(FBitmap.Width, FBitmap.Height);
    FSelection.Clear;
    NotifyBitmapResized;
    FinishEffect(T('Image from dice'), Elapsed);
  end;
end;

procedure TfrmMain.mnuScreenPrintClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowScreenPrintDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Screen print'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRastrCMYKClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRastrCmykDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Raster CMYK'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRisoClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRisoDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Multicolour screen print'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuRisoV3Click(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowRisoV3Dlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Ink palette'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
  end
  else if Backup <> nil then Backup.Free;
end;

// Risografia bez otwartego obrazu: oryginaly tylko z plikow. Otwiera sie z
// zapamietanymi przebiegami, a arkusz ma wymiary pierwszego z ich plikow; o plik
// pyta tylko, gdy zadnego zapamietanego nie ma. Odbitka otwiera sie jako nowy,
// niezapisany obraz (jak Wklej).
procedure TfrmMain.RisographFromFiles;
var
  Pick: TOpenDialog;
  FileName: string;
  Src, Sheet: TBitmap;
  Elapsed: Double;
  Last: TDupSettings;
  I: Integer;
begin
  Src := nil;
  FileName := '';
  if (Prefs.DuplicatorParams <> '') and
     DupSettingsFromStr(Prefs.DuplicatorParams, Last) then
    for I := 0 to High(Last.Passes) do
      if Last.Passes[I].Source = dsFile then
      begin
        FileName := Last.Passes[I].FileName;
        Src := DupLoadOriginal(FileName);
        if Src <> nil then Break;
      end;

  if Src = nil then
  begin
    Pick := TOpenDialog.Create(nil);
    try
      Pick.Title := T('Risograph') + ' ' + #$2014 + ' ' + T('Original');
      Pick.Filter := GetImageFilter;
      Pick.Options := Pick.Options + [ofFileMustExist];
      if not Pick.Execute then Exit;
      FileName := Pick.FileName;
    finally
      Pick.Free;
    end;
    Src := DupLoadOriginal(FileName);
    if Src = nil then
    begin
      MessageDlg(Format(T('Cannot load: %s'), [FileName]), mtError, [mbOK], 0);
      Exit;
    end;
  end;

  Sheet := TBitmap.Create;
  try
    Sheet.PixelFormat := pf24bit;
    Sheet.SetSize(Src.Width, Src.Height);
    Sheet.Canvas.Brush.Color := clWhite;
    Sheet.Canvas.FillRect(Rect(0, 0, Sheet.Width, Sheet.Height));
    if not ShowDuplicatorDlg(Sheet, '', Elapsed, FileName) then Exit;

    UndoPush(FBitmap, T('Risograph'));
    FBitmap.Free;
    FBitmap := Sheet;
    Sheet := nil;
    // dla Przywroc oryginal - odbitka nie ma pliku na dysku
    FPasteOriginal.Free;
    FPasteOriginal := TBitmap.Create;
    FPasteOriginal.Assign(FBitmap);
    ResetAlphaMask;
    ResetProtMask;
    FDirty := True;
    FModified := False;   // odbitka jest oryginalem (FPasteOriginal)
    FFilePath := '';
    SetImageDpi(96);
    FFragmentOf := '';
    SetLoadedICCState(icsNoProfile, True);
    UpdateCaption;
    UpdateZoomFit;
    InvalidatePreviewCache;
    UpdateMenuState;
    FinishEffect(T('Risograph'), Elapsed);
    // PO FinishEffect (on czysci flage) - zachowac kolejnosc
    FRasterPreview := True;
    PaintBox.Invalidate;
    TellNotRecorded(T('Risograph'));
  finally
    Sheet.Free;
  end;
end;

procedure TfrmMain.mnuDuplicatorClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then
  begin
    RisographFromFiles;
    Exit;
  end;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowDuplicatorDlg(B, FFilePath, Elapsed, '', FImageDpi); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Risograph'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
    TellNotRecorded(T('Risograph'));
  end
  else if Backup <> nil then Backup.Free;
end;
procedure TfrmMain.mnuTshirtClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowTshirtDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('T-Shirt Design'), Elapsed);
    // PO FinishEffect (on czyści flagę) — zachować kolejność, patrz FinishEffect.
    FRasterPreview := True;
  end
  else if Backup <> nil then Backup.Free;
end;

{ ========================================================================= }
{  Makro }
{ ========================================================================= }

procedure TfrmMain.UpdateMacroMenu;
begin
  mnuMacroStart.Enabled := HasPicture and not MacroRecorder.IsActive;
  mnuMacroStop.Enabled := MacroRecorder.IsActive;
  mnuMacroCancel.Enabled := MacroRecorder.IsActive;
  { Odtworzenie innego makra w trakcie nagrywania zapisaloby tylko kroki
    z cOpMap - reszta by przepadla, wiec menedzer jest wtedy niedostepny. }
  mnuMacroManage.Enabled := HasPicture and not MacroRecorder.IsActive;
end;

procedure TfrmMain.mnuMacroStartClick(Sender: TObject);
begin
  if FBitmap.Width = 0 then
  begin
    MessageDlg(T('Open an image first.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  MacroRecorder.Start(FBitmap.Width, FBitmap.Height);
  gMacroPending.Code := '';
  UpdateMacroMenu;
  UpdateCaption;
  UpdateStatusBar;   // napis nagrywania zamiast nazwy pliku
end;

procedure TfrmMain.mnuMacroStopClick(Sender: TObject);
var
  M: TMacro;
  Name: string;
begin
  if not MacroRecorder.IsActive then Exit;
  MacroRecorder.Stop(M);
  UpdateMacroMenu;
  UpdateCaption;
  UpdateStatusBar;   // nazwa pliku wraca na pasek
  if Length(M.Steps) = 0 then
  begin
    MessageDlg(T('Macro is empty - not saved.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Name := '';
  if not InputQuery(T('Macro name'), T('Enter macro name:'), Name) then
  begin
    MessageDlg(T('Cancelled - macro was not saved.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if Trim(Name) = '' then Name := T('Macro') + ' ' + IntToStr(MacrosCount + 1);
  M.Name := Trim(Name);
  MacrosAdd(M);
  MacrosSaveToFile;
end;

procedure TfrmMain.mnuMacroCancelClick(Sender: TObject);
begin
  if not MacroRecorder.IsActive then Exit;
  MacroRecorder.Cancel;
  gMacroPending.Code := '';
  UpdateMacroMenu;
  UpdateCaption;
  UpdateStatusBar;
end;

// Druga seria w trakcie pierwszej wstrzymywalaby ja i przerywala razem z soba.
// Reszta programu dziala w trakcie serii.
procedure TfrmMain.BeginSeries;
begin
  FSeriesRunning := True;
  FCloseAfterSeries := False;
  mnuBatch.Enabled := False;
  mnuTimelapse.Enabled := False;
  mnuRecover.Enabled := False;   // folder ma wlasny postep i przerywanie
end;

procedure TfrmMain.EndSeries;
begin
  FSeriesRunning := False;
  mnuBatch.Enabled := True;
  mnuTimelapse.Enabled := True;
  mnuRecover.Enabled := True;
  if FCloseAfterSeries then
    PostMessage(Handle, WM_CLOSE, 0, 0);
end;

procedure TfrmMain.mnuBatchClick(Sender: TObject);
var
  Opts: TBatchOptions;
begin
  if FSeriesRunning then Exit;
  // makro jest opcjonalne ("Bez makra"): okno otwiera sie takze bez makr
  // bez makr z pliku seria i tak moze ruszyc (makra z programu, skalowanie)
  if not MacrosReady then
    MessageDlg(MacrosUnreadMessage, mtError, [mbOK], 0);
  if ShowBatchDlg(Opts) then
  begin
    BeginSeries;
    try
      BatchProcess(Opts);
    finally
      EndSeries;
    end;
  end;
end;

procedure TfrmMain.mnuTimelapseClick(Sender: TObject);
var
  Opts: TTimelapseOptions;
  Elapsed: Double;
  Encoder, OpName: string;
begin
  if FSeriesRunning then Exit;
  if ShowTimelapseDlg(Opts) then
  begin
    BeginSeries;
    try
      RunTimelapse(Opts, Elapsed, Encoder);
    finally
      EndSeries;
    end;
    // Timelapse nie zmienia obrazu (bez FinishEffect) - tylko czas na pasku,
    // z koderem, ktory faktycznie zapisal film (np. "NVIDIA H.264 Encoder MFT")
    if Elapsed > 0 then
    begin
      OpName := T('Timelapse');
      if Encoder <> '' then
        OpName := OpName + ' (' + Encoder + ')';
      SetOperationInfo(OpName, Elapsed);
    end;
  end;
end;

// Wynik serii juz jest w folderze docelowym: mrYes = nadpisac, mrNo = pominac
// (dokonczenie przerwanej serii), mrCancel = nie zaczynac.
function AskBatchExists(ACount: Integer): Integer;
var
  Frm: TForm;
begin
  Frm := CreateMessageDialog(Format(
    T('%d files already exist in the output folder. What should be done with them?'),
    [ACount]), mtConfirmation, [mbYes, mbNo, mbCancel], mbNo,
    [T('Overwrite'), T('Skip'), T('Cancel')]);
  try
    Frm.Caption := 'Fotografista';
    Result := Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

// Podsumowanie serii z bledami: przycisk zapisuje pelna liste do pliku .txt
// (w oknie jest najwyzej 10). Po rezygnacji z zapisu albo bledzie zapisu
// podsumowanie wraca.
procedure ShowBatchErrors(const AMsg, AList, ADir: string);
var
  Frm: TForm;
  Dlg: TSaveDialog;
  Choice: Integer;
  ListName: string;
begin
  repeat
    Frm := CreateMessageDialog(AMsg, mtWarning, [mbYes, mbOK], mbOK,
      [T('Save list...'), T('OK')]);
    try
      Frm.Caption := 'Fotografista';
      Choice := Frm.ShowModal;
    finally
      Frm.Free;
    end;
    if Choice <> mrYes then Exit;

    Dlg := TSaveDialog.Create(nil);
    try
      Dlg.Filter := T('Text files') + ' (*.txt)|*.txt';
      Dlg.DefaultExt := 'txt';
      Dlg.Options := Dlg.Options + [ofOverwritePrompt];
      Dlg.InitialDir := ADir;
      ListName := ExtractFileName(ExcludeTrailingPathDelimiter(ADir));
      if ListName = '' then
        ListName := 'Fotografista';
      Dlg.FileName := ListName + '.txt';
      if Dlg.Execute then
      try
        TFile.WriteAllText(Dlg.FileName, AList, TEncoding.UTF8);
        Exit;
      except
        on E: Exception do
          MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
    finally
      Dlg.Free;
    end;
  until False;
end;

procedure TfrmMain.BatchProcess(const Opts: TBatchOptions);
var
  SR: TSearchRec;
  Files: TArray<string>;
  i, j, OkCount, ErrCount, NoExifCount, NW, NH, Res: Integer;
  NoExif: Boolean;
  Bmp: TBitmap;
  SrcPath, DstPath, Msg: string;
  M: TMacro;
  Prog: TForm;
  Lbl: TLabel;
  BtnAbort: TButton;
  LblW, TH, Margin, BtnW, BtnH: Integer;
  Counter: string;
  UseICM: Boolean;
  SrcDate: TDateTime;
  Planned: TStringList;
  Conflicts: Integer;
  ICCState: TICCState;
  Alpha, AlphaBmp, Masked: TBitmap;
  CanvM, CanvB: Integer;
  ExBlack: Boolean;
  CanvC: TColor;
  BatchDpi, N: Integer;
  RotP: TArray<string>;
  LutErr: string;
  DstPaths: TArray<string>;
  Names: TStringList;
  RawSkipped: Integer;
  Ext, Stem, NoCodecMsg, NoCodecId: string;
  NoCodec: ENoCodec;
  ErrLines, ErrFull, TmpCopy: string;
  DoneSkipped: Integer;

  // Nieudany plik do podsumowania: nazwa i powod (2026-12-23; wczesniej sam
  // licznik). Najwyzej cMaxErrLines wierszy, zeby okno zmiescilo sie na ekranie;
  // ErrFull - wszystkie, z pelna sciezka, do pliku (Zapisz liste).
  procedure AddError(const AName, AReason: string);
  const
    cMaxErrLines = 10;
  var
    ErrLine: string;
  begin
    Inc(ErrCount);
    ErrLine := AName + ' ' + Char($2014) + ' ' +
      Trim(StringReplace(AReason, sLineBreak, ' ', [rfReplaceAll]));
    ErrFull := ErrFull + IncludeTrailingPathDelimiter(Opts.SrcDir) + ErrLine + sLineBreak;
    if ErrCount <= cMaxErrLines then
      ErrLines := ErrLines + sLineBreak + ErrLine
    else if ErrCount = cMaxErrLines + 1 then
      ErrLines := ErrLines + sLineBreak + Char($2026);
  end;

  // powod z wyjatku, tylko wewnatrz except
  function ExceptReason: string;
  begin
    if ExceptObject is Exception then
      Result := Exception(ExceptObject).Message
    else
      Result := '';
  end;

  // maska pf8bit -> szara bitmapa pf24bit (R = G = B = alfa), bo procedury
  // geometrii (DoFlipH, DoRotateLeft, RotateAndCrop, ImageResize...) dzialaja
  // na 24 bitach
  function MaskToGray(AMask: TBitmap): TBitmap;
  var
    X, Y: Integer;
    S, D: PByte;
  begin
    Result := TBitmap.Create;
    try
      Result.PixelFormat := pf24bit;
      Result.SetSize(AMask.Width, AMask.Height);
      for Y := 0 to AMask.Height - 1 do
      begin
        S := AMask.ScanLine[Y];
        D := Result.ScanLine[Y];
        for X := 0 to AMask.Width - 1 do
        begin
          D[0] := S[X];
          D[1] := S[X];
          D[2] := S[X];
          Inc(D, 3);
        end;
      end;
    except
      Result.Free;
      raise;
    end;
  end;

  // szara bitmapa pf24bit -> maska pf8bit (kanal zielony)
  function GrayToMask(AGray: TBitmap): TBitmap;
  var
    X, Y: Integer;
    S, D: PByte;
  begin
    Result := TBitmap.Create;
    try
      Result.PixelFormat := pf8bit;
      Result.SetSize(AGray.Width, AGray.Height);
      for Y := 0 to AGray.Height - 1 do
      begin
        S := AGray.ScanLine[Y];
        D := Result.ScanLine[Y];
        for X := 0 to AGray.Width - 1 do
          D[X] := S[X * 3 + 1];
      end;
    except
      Result.Free;
      raise;
    end;
  end;

begin
  UseICM := Prefs.LoadICCProfile;   // raz na caly przebieg wsadowy
  FBatchAbort := False;
  OkCount := 0;
  ErrCount := 0;
  SetLength(Files, 0);

  Res := FindFirst(IncludeTrailingPathDelimiter(Opts.SrcDir) + '*.*', faAnyFile, SR);
  if Res = 0 then
  begin
    try
      repeat
        if (SR.Attr and faDirectory) = 0 then
          if BatchExtSupported(SR.Name) then
          begin
            SetLength(Files, Length(Files) + 1);
            Files[High(Files)] := SR.Name;
          end;
        Res := FindNext(SR);
      until Res <> 0;
    finally
      FindClose(SR);
    end;
  end;
  // folder niedostepny albo odczyt listy urwany w polowie: powod zamiast
  // "brak zdjec" i seria nie rusza z niepelna lista
  if (Res <> ERROR_FILE_NOT_FOUND) and (Res <> ERROR_NO_MORE_FILES) then
  begin
    MessageDlg(Opts.SrcDir + sLineBreak + SysErrorMessage(Res), mtError, [mbOK], 0);
    Exit;
  end;

  if Length(Files) = 0 then
  begin
    MessageDlg(T('No images in the source folder.'), mtInformation, [mbOK], 0);
    Exit;
  end;

  // Aparat zapisuje RAW obok JPEG: przy przeliczaniu wystarczy jedno z nich,
  // RAW jest pomijany. Samo kopiowanie bierze oba pliki.
  RawSkipped := 0;
  if not Opts.CopyOnly then
  begin
    Names := TStringList.Create;
    try
      Names.CaseSensitive := False;
      Names.Sorted := True;
      Names.Duplicates := dupIgnore;
      for i := 0 to High(Files) do
        if not IsRawFile(Files[i]) then
          Names.Add(ChangeFileExt(Files[i], ''));
      j := 0;
      for i := 0 to High(Files) do
        if IsRawFile(Files[i]) and
          (Names.IndexOf(ChangeFileExt(Files[i], '')) >= 0) then
          Inc(RawSkipped)
        else
        begin
          Files[j] := Files[i];
          Inc(j);
        end;
      SetLength(Files, j);
    finally
      Names.Free;
    end;
  end;

  // Folder docelowy wpisany recznie moze nie istniec - zakladany przed
  // startem. Bez tego kazdy zapis konczyl sie bledem (2026-12-02: 15/18).
  // Nieudane zalozenie: jeden komunikat zamiast bledu przy kazdym zdjeciu.
  if not DirectoryExists(Opts.DstDir) then
    if not ForceDirectories(Opts.DstDir) then
    begin
      Res := GetLastError;
      if Res = 0 then
        Res := ERROR_PATH_NOT_FOUND;
      MessageDlg(Opts.DstDir + sLineBreak + SysErrorMessage(Res), mtError, [mbOK], 0);
      Exit;
    end;

  // Zapis ma byc swiadomy: istniejace pliki, ktore zostana nadpisane, trzeba
  // potwierdzic przed startem. Dwa zrodla o tej samej nazwie wyniku (np.
  // IMG_1.HEIC i IMG_1.JPG) nie nadpisuja sie: drugie dostaje " (2)".
  Planned := TStringList.Create;
  try
    Planned.CaseSensitive := False;
    Conflicts := 0;
    for i := 0 to High(Files) do
    begin
      DstPath := BatchDstPath(Opts, Files[i]);
      Ext := ExtractFileExt(DstPath);
      Stem := Copy(DstPath, 1, Length(DstPath) - Length(Ext));
      j := 2;
      while Planned.IndexOf(DstPath) >= 0 do
      begin
        DstPath := Stem + ' (' + IntToStr(j) + ')' + Ext;
        Inc(j);
      end;
      if FileExists(DstPath) then
        Inc(Conflicts);
      Planned.Add(DstPath);
    end;
    DstPaths := Planned.ToStringArray;
  finally
    Planned.Free;
  end;
  DoneSkipped := 0;
  if Conflicts > 0 then
    case AskBatchExists(Conflicts) of
      mrYes: ;
      mrNo:
        begin
          // zostaja tylko zdjecia bez gotowego wyniku; nazwy wynikow ustalone
          // wyzej dla calej serii, wiec " (2)" wypada tak samo jak poprzednio
          j := 0;
          for i := 0 to High(Files) do
            if FileExists(DstPaths[i]) then
              Inc(DoneSkipped)
            else
            begin
              Files[j] := Files[i];
              DstPaths[j] := DstPaths[i];
              Inc(j);
            end;
          SetLength(Files, j);
          SetLength(DstPaths, j);
        end;
    else
      Exit;
    end;

  // bez makra lista makr moze byc pusta - wtedy MacrosGet(-1) wyszedlby poza tablice
  M := Default(TMacro);
  if not Opts.NoMacro then
  begin
    M := MacrosGet(Opts.MacroIndex);
    // brak albo uszkodzony plik .cube / logo: seria sie nie zaczyna
    if not ValidateMacroFiles(M.Steps, LutErr) then
    begin
      MessageDlg(LutErr, mtError, [mbOK], 0);
      Exit;
    end;
  end;

  Prog := TForm.CreateNew(Self);
  try
    // Uklad z zawartosci (2026-10-21; wczesniej sztywne 340x90 i domyslna
    // czcionka systemowa): czcionka programu (ParentFont), szerokosc z
    // najdluzszej nazwy pliku tej serii (limit polowy ekranu, dalej skracanie
    // wielokropkiem w srodku), okno nie zmienia rozmiaru w trakcie.
    // czcionka programu: samo ParentFont := True nic nie daje formie bez
    // rodzica (Vcl.Controls.pas:6979-6980), stad Font.Assign
    Prog.Font.Assign(Application.DefaultFont);
    Prog.ParentFont := True;
    Prog.Caption := T('Batch processing');
    Prog.Position := poScreenCenter;
    Prog.BorderStyle := bsDialog;
    Prog.Canvas.Font.Assign(Prog.Font);
    TH := Prog.Canvas.TextHeight('Wg');
    Margin := TH * 2 div 3;

    Counter := ' (' + IntToStr(Length(Files)) + '/' + IntToStr(Length(Files)) + ')';
    LblW := Prog.Canvas.TextWidth(T('Processing...') + ' 0/' + IntToStr(Length(Files)));
    for i := 0 to High(Files) do
      LblW := Max(LblW, Prog.Canvas.TextWidth(Files[i] + Counter));
    LblW := Min(LblW, Screen.WorkAreaWidth div 2);

    Lbl := TLabel.Create(Prog);
    Lbl.Parent := Prog;
    Lbl.AutoSize := False;
    Lbl.EllipsisPosition := epPathEllipsis;
    Lbl.SetBounds(Margin, Margin, LblW, TH);
    Lbl.Caption := T('Processing...') + ' 0/' + IntToStr(Length(Files));

    BtnAbort := TButton.Create(Prog);
    BtnAbort.Parent := Prog;
    BtnAbort.Caption := T('Cancel');
    // szerokosc jak FitButton (tekst + 2 x 'W', min. 85), wysokosc domyslna
    // przycisku - jak we wszystkich oknach (FitButton zmienia tylko szerokosc)
    BtnW := Max(85, Prog.Canvas.TextWidth(BtnAbort.Caption) + 2 * Prog.Canvas.TextWidth('W'));
    BtnH := BtnAbort.Height;
    Prog.ClientWidth := Max(LblW, BtnW) + Margin * 2;
    BtnAbort.SetBounds(Prog.ClientWidth - Margin - BtnW, Lbl.Top + TH + TH, BtnW, BtnH);
    Prog.ClientHeight := BtnAbort.Top + BtnH + Margin;
    BtnAbort.OnClick := BatchAbortClick;
    Prog.OnClose := BatchProgClose;

    Prog.Show;
    Application.ProcessMessages;

    NoExifCount := 0;
    for i := 0 to High(Files) do
    begin
      if FBatchAbort then Break;

      Lbl.Caption := Files[i] + ' (' + IntToStr(i + 1) + '/' + IntToStr(Length(Files)) + ')';
      Application.ProcessMessages;
      if FBatchAbort then Break;

      SrcPath := IncludeTrailingPathDelimiter(Opts.SrcDir) + Files[i];
      FBatchSrcPath := SrcPath;   // podpis EXIF dla kroku EXIFFRAME
      FBatchCapKey := '';         // odczyt od nowa (plik mogl sie zmienic)
      DstPath := DstPaths[i];

      if Opts.CopyOnly then
      begin
        // przez plik tymczasowy jak SaveImageFile: przerwana kopia nie zostaje
        // pod wlasciwa nazwa, bo przy Pomin uchodzilaby za gotowa
        TmpCopy := TempBeside(DstPath, ExtractFileExt(DstPath));
        try
          if not Winapi.Windows.CopyFile(PChar(SrcPath), PChar(TmpCopy), False) then
            raise Exception.Create(SysErrorMessage(GetLastError));
          MoveOver(TmpCopy, DstPath);
          Inc(OkCount);
        except
          AddError(Files[i], ExceptReason);
          if FileExists(TmpCopy) then
          begin
            // kopia pliku tylko do odczytu nie dalaby sie usunac
            SetFileAttributes(PChar(TmpCopy), FILE_ATTRIBUTE_NORMAL);
            Winapi.Windows.DeleteFile(PChar(TmpCopy));
          end;
        end;
        Continue;
      end;

      // Przezroczystosc PNG/GIF/TIFF/WebP/AVIF (2026-12-02; wczesniej wsad
      // czytal bez maski i zapisywal pliki bez kanalu alfa): maska jak
      // FAlphaMask w edytorze. Idzie za obrazem w tych samych krokach co
      // FAlphaMask w ApplyMacroStep (odbicia, obroty, prostowanie, RESIZECROP)
      // i przy skalowaniu wsadu; inne kroki jej nie zmieniaja, AMIGABG/AMIGABGS
      // ja odrzucaja (jak ResetAlphaMask). Zapis jak SaveImage: PNG/WebP/TIFF
      // z kanalem alfa, inne formaty - wymazane miejsca na bialym tle.
      Alpha := nil;
      try
        Bmp := LoadImageFile(SrcPath, UseICM, ICCState, Alpha);
      except
        AddError(Files[i], ExceptReason);
        // brak kodeka (RAW, HEIC, AVIF, JPEG XL): propozycja Sklepu raz, po serii
        if (NoCodecMsg = '') and (ExceptObject is ENoCodec) then
        begin
          NoCodecMsg := ENoCodec(ExceptObject).Message;
          NoCodecId := ENoCodec(ExceptObject).StoreId;
        end;
        Continue;
      end;

      AlphaBmp := nil;
      try
        try
          if Alpha <> nil then
            AlphaBmp := MaskToGray(Alpha);
          FreeAndNil(Alpha);

          // DPI pliku wynikowego: z pliku zrodlowego (0), krok SETDPI makra
          // nadpisuje; obraz otwarty w edytorze bez zmian
          BatchDpi := 0;
          FBatchPrintDpi := 0;
          NoExif := False;
          if not Opts.NoMacro then
            for j := 0 to High(M.Steps) do
            begin
              if SameText(M.Steps[j].Code, 'SETDPI') then
              begin
                N := StrToIntDef(M.Steps[j].Params, 0);
                if (N >= cDpiMin) and (N <= cDpiMax) then
                  BatchDpi := N;
                Continue;
              end;
              if Opts.Scale and
                (SameText(M.Steps[j].Code, 'RESIZE') or SameText(M.Steps[j].Code, 'RESIZECROP')) then
                Continue;
              // maska pliku: brzeg wymazania bez domieszki koloru pod nim
              // (kolor pod wymazaniem nie idzie do pliku) i Automatyczna korekta
              if AlphaBmp <> nil then
                if SameText(M.Steps[j].Code, 'STRAIGHTEN') or SameText(M.Steps[j].Code, 'ROTATE') then
                  FillErasedEdge(Bmp, AlphaBmp, 2)
                else if SameText(M.Steps[j].Code, 'RESIZECROP') then
                begin
                  RotP := M.Steps[j].Params.Split(['|']);
                  if Length(RotP) < 2 then SetLength(RotP, 2);
                  FillErasedEdge(Bmp, AlphaBmp, ResizeRadius(Bmp.Width, Bmp.Height,
                    StrToIntDef(RotP[0], 0), StrToIntDef(RotP[1], 0)));
                end;
              FBatchAlpha := AlphaBmp;
              try
                ApplyMacroStep(M.Steps[j], Bmp);
              finally
                FBatchAlpha := nil;
              end;
              // podpis odczytany w tym kroku (ExifCaptionFor); pusty = bez ramki
              if SameText(M.Steps[j].Code, 'EXIFFRAME') and
                (FBatchCap1 = '') and (FBatchCap2 = '') then
                NoExif := True;
              // odbitka: nowa maska (zabki) zamiast dawnej, nil = brzeg prosty
              if SameText(M.Steps[j].Code, 'PHOTOPRINT') then
              begin
                FreeAndNil(AlphaBmp);
                if FBatchPrintMask <> nil then
                  AlphaBmp := MaskToGray(FBatchPrintMask);
                FreeAndNil(FBatchPrintMask);
                BatchDpi := FBatchPrintDpi;
              end;
              if AlphaBmp <> nil then
              begin
                if SameText(M.Steps[j].Code, 'FLIPH') or SameText(M.Steps[j].Code, 'FLIPV') or
                   SameText(M.Steps[j].Code, 'ROTL') or SameText(M.Steps[j].Code, 'ROTR') or
                   SameText(M.Steps[j].Code, 'ROT180') or SameText(M.Steps[j].Code, 'STRAIGHTEN') or
                   SameText(M.Steps[j].Code, 'RESIZECROP') then
                  ApplyMacroStep(M.Steps[j], AlphaBmp)
                else if SameText(M.Steps[j].Code, 'ROTATE') then
                begin
                  // alfa wsadu: rogi przezroczyste przy calym obrazie
                  RotP := M.Steps[j].Params.Split(['|']);
                  if Length(RotP) < 2 then SetLength(RotP, 2);
                  ApplyRotate(AlphaBmp, StrToFloatDef(RotP[0], 0, TFormatSettings.Invariant),
                    StrToIntDef(RotP[1], 0) = 1, True);
                end
                else if SameText(M.Steps[j].Code, 'CANVAS') then
                begin
                  // nowy pas kryjacy: ten sam margines, kolor bialy (alfa 255)
                  CanvasFromParams(M.Steps[j].Params, CanvM, CanvB, CanvC);
                  DoCanvasSize(AlphaBmp, CanvM, CanvB, clWhite);
                end
                else if SameText(M.Steps[j].Code, 'EXIFFRAME') then
                begin
                  // pasy ramki kryjace; podpis odczytany przy kroku na Bmp,
                  // bez EXIF (0 wierszy) maska bez zmian jak obraz
                  ExifFrameFromParams(M.Steps[j].Params, CanvM, CanvB, ExBlack);
                  PadExifFrameMask(AlphaBmp, CanvM, CanvB,
                    Ord(FBatchCap1 <> '') + Ord(FBatchCap2 <> ''));
                end
                else if SameText(M.Steps[j].Code, 'DICEIMG') then
                  // zmienia rozmiar obrazu; w edytorze to samo robi AlphaResize
                  ImageResize(AlphaBmp, Bmp.Width, Bmp.Height, True)
                else if SameText(M.Steps[j].Code, 'AMIGABG') or
                   SameText(M.Steps[j].Code, 'AMIGABGS') then
                  FreeAndNil(AlphaBmp);
              end;
            end;

          if Opts.Scale and (Opts.TargetEdge > 0) and
            (Max(Bmp.Width, Bmp.Height) <> Opts.TargetEdge) then
          begin
            // Round, nie Trunc: np. 2148 * (1920 / 2148) daje 1919.999...
            NW := Max(1, Round(Bmp.Width * (Opts.TargetEdge / Max(Bmp.Width, Bmp.Height))));
            NH := Max(1, Round(Bmp.Height * (Opts.TargetEdge / Max(Bmp.Width, Bmp.Height))));
            if AlphaBmp <> nil then
              FillErasedEdge(Bmp, AlphaBmp, ResizeRadius(Bmp.Width, Bmp.Height, NW, NH));
            // odbitka zachowuje rozmiar w centymetrach
            if (FBatchPrintDpi > 0) and (BatchDpi = FBatchPrintDpi) then
              BatchDpi := Max(1, Round(BatchDpi * NW / Bmp.Width));
            ImageResize(Bmp, NW, NH, True);
            if AlphaBmp <> nil then
              ImageResize(AlphaBmp, NW, NH, True);
          end;

          // maska o innym rozmiarze niz obraz (krok spoza listy wyzej zmienil
          // wymiary) - zapis bez przezroczystosci, jak przed 2026-12-02
          if (AlphaBmp <> nil) and (AlphaBmp.Width = Bmp.Width) and
             (AlphaBmp.Height = Bmp.Height) then
            Alpha := GrayToMask(AlphaBmp);
          if AlphaMaskHasErased(Bmp, Alpha) then
          begin
            Masked := BuildMaskedSaveBitmap(Bmp, Alpha, SaveFormatKeepsAlpha(DstPath));
            try
              SaveImageFile(Masked, DstPath, SrcPath, ICCState, BatchDpi);
            finally
              Masked.Free;
            end;
          end
          else
            SaveImageFile(Bmp, DstPath, SrcPath, ICCState, BatchDpi);
          // Zmiana formatu (HEIC, RAW, wybrany w oknie): data pliku jak
          // w oryginale, zeby galerie ukladaly zdjecia chronologicznie
          // (EXIF przenosi SaveImageFile, gdy wlaczone)
          if not SameText(ExtractFileExt(SrcPath), ExtractFileExt(DstPath)) and
            FileAge(SrcPath, SrcDate) then
            FileSetDate(DstPath, DateTimeToFileDate(SrcDate));
          Inc(OkCount);
          if NoExif then
            Inc(NoExifCount);
        finally
          Bmp.Free;
          AlphaBmp.Free;
          Alpha.Free;
        end;
      except
        AddError(Files[i], ExceptReason);
      end;
    end;

    Prog.Hide;   // nie Close: BatchProgClose przerywa serie
  finally
    Prog.Free;
  end;

  Msg := T('Processed') + LabelColon + IntToStr(OkCount) + '/' + IntToStr(Length(Files));
  if ErrCount > 0 then
    Msg := Msg + sLineBreak + T('errors') + LabelColon + IntToStr(ErrCount);
  if NoExifCount > 0 then
    Msg := Msg + sLineBreak + T('Photos without the frame (no EXIF data)') +
      LabelColon + IntToStr(NoExifCount);
  if RawSkipped > 0 then
    Msg := Msg + sLineBreak + T('Skipped RAW files (same photo in another format)') +
      LabelColon + IntToStr(RawSkipped);
  if DoneSkipped > 0 then
    Msg := Msg + sLineBreak + T('Skipped (already in the output folder)') +
      LabelColon + IntToStr(DoneSkipped);
  if FBatchAbort then
    Msg := T('Cancelled') + sLineBreak + Msg;
  // do pliku to samo podsumowanie, a pod nim wszystkie nieudane zdjecia
  ErrFull := Msg + sLineBreak + sLineBreak + ErrFull;
  if ErrLines <> '' then
    Msg := Msg + sLineBreak + ErrLines;
  if ErrCount > 0 then
    ShowBatchErrors(Msg, ErrFull, Opts.DstDir)
  else
    MessageDlg(Msg, mtInformation, [mbOK], 0);

  if NoCodecMsg <> '' then
  begin
    NoCodec := ENoCodec.Create(NoCodecMsg);
    try
      NoCodec.StoreId := NoCodecId;
      ShowLoadError(NoCodec);
    finally
      NoCodec.Free;
    end;
  end;
end;

procedure TfrmMain.BatchAbortClick(Sender: TObject);
begin
  FBatchAbort := True;
end;

// Krzyzyk i Alt+F4 w oknie postepu dzialaja jak Anuluj; okno znika, gdy petla
// skonczy biezace zdjecie.
procedure TfrmMain.BatchProgClose(Sender: TObject; var Action: TCloseAction);
begin
  FBatchAbort := True;
  Action := caNone;
end;

procedure TfrmMain.mnuMacroManageClick(Sender: TObject);
var
  btnPlay, btnRename, btnDelete, btnDeleteStep, btnImport, btnExport,
  btnClose: TButton;
  Btns: TArray<TButton>;
  Btn: TButton;
  lblAuthor, lblDesc: TLabel;
  i, k, TH, Margin, Gap, ListW, MidW, LblW, BtnW, X, Y: Integer;
  M: TMacro;
  Line: string;

  function NewButton(const ACaption: string; AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(FMacroMgrForm);
    Result.Parent := FMacroMgrForm;
    Result.Caption := ACaption;
    Result.OnClick := AClick;
  end;

  function NewLabel(const ACaption: string): TLabel;
  begin
    Result := TLabel.Create(FMacroMgrForm);
    Result.Parent := FMacroMgrForm;
    Result.StyleElements := [seClient, seBorder];
    Result.Caption := ACaption;
  end;

  function TextW(const S: string): Integer;
  begin
    Result := FMacroMgrForm.Canvas.TextWidth(S);
  end;

begin
  if not MacrosReady then
  begin
    MessageDlg(MacrosUnreadMessage, mtError, [mbOK], 0);
    Exit;
  end;
  FMacroMgrForm := TForm.CreateNew(Self);
  try
    // Uklad z zawartosci (2026-10-21, trzy kolumny od 2026-12-23): lista makr
    // na cala wysokosc | kroki, ustawienia kroku, autor i opis | przyciski.
    // czcionka programu (jak okno postepu: Font.Assign, bo ParentFont bez
    // rodzica nie dziala)
    FMacroMgrForm.Font.Assign(Application.DefaultFont);
    FMacroMgrForm.ParentFont := True;
    FMacroMgrForm.Caption := T('Manage macros');
    FMacroMgrForm.Position := poScreenCenter;
    FMacroMgrForm.BorderStyle := bsDialog;
    FMacroMgrForm.Canvas.Font.Assign(FMacroMgrForm.Font);
    TH := FMacroMgrForm.Canvas.TextHeight('Wg');
    Margin := TH * 2 div 3;
    Gap := TH div 3;
    FMacroMgrDirty := False;

    FMacroMgrList := TListBox.Create(FMacroMgrForm);
    FMacroMgrList.Parent := FMacroMgrForm;
    FMacroMgrList.OnClick := MacroMgrSelectClick;

    FMacroMgrBuiltins := TCheckBox.Create(FMacroMgrForm);
    FMacroMgrBuiltins.Parent := FMacroMgrForm;
    FMacroMgrBuiltins.Caption := T('Built-in macros');
    FMacroMgrBuiltins.Checked := Prefs.MacroBuiltins;
    FMacroMgrBuiltins.OnClick := MacroMgrBuiltinsClick;

    FMacroMgrSteps := TListBox.Create(FMacroMgrForm);
    FMacroMgrSteps.Parent := FMacroMgrForm;
    FMacroMgrSteps.OnClick := MacroMgrStepClick;

    FMacroMgrDetails := TListBox.Create(FMacroMgrForm);
    FMacroMgrDetails.Parent := FMacroMgrForm;
    FMacroMgrDetails.TabStop := False;

    lblAuthor := NewLabel(Trim(T('Author') + LabelColon));
    FMacroMgrAuthor := TEdit.Create(FMacroMgrForm);
    FMacroMgrAuthor.Parent := FMacroMgrForm;
    FMacroMgrAuthor.MaxLength := cMacroAuthorMax;
    FMacroMgrAuthor.OnChange := MacroMgrInfoChange;

    lblDesc := NewLabel(Trim(T('Description') + LabelColon));
    FMacroMgrDesc := TMemo.Create(FMacroMgrForm);
    FMacroMgrDesc.Parent := FMacroMgrForm;
    FMacroMgrDesc.MaxLength := cMacroDescMax;
    FMacroMgrDesc.ScrollBars := ssVertical;
    FMacroMgrDesc.OnChange := MacroMgrInfoChange;

    FMacroMgrSource := NewLabel('');

    btnPlay := NewButton(T('Play'), MacroMgrPlayClick);
    btnRename := NewButton(T('Rename'), MacroMgrRenameClick);
    btnDelete := NewButton(T('Delete'), MacroMgrDeleteClick);
    btnDeleteStep := NewButton(T('Remove step'), MacroMgrDeleteStepClick);
    btnImport := NewButton(T('Import...'), MacroMgrImportClick);
    btnExport := NewButton(T('Export...'), MacroMgrExportClick);
    FMacroMgrExportAll := NewButton(T('Export all...'), MacroMgrExportAllClick);
    btnClose := NewButton(T('Close'), nil);
    btnClose.ModalResult := mrOk;
    Btns := [btnPlay, btnRename, btnDelete, btnDeleteStep, btnImport, btnExport,
      FMacroMgrExportAll];
    FMacroMgrOwnBtns := [btnRename, btnDelete, btnDeleteStep];

    // lista makr: najdluzsza nazwa, od 24 do 40 znakow
    ListW := Max(TextW('0') * 24, TextW(FMacroMgrBuiltins.Caption) +
      GetSystemMetrics(SM_CXMENUCHECK) + Gap * 3);
    // srodek: najdluzszy wiersz ustawien wszystkich makr, od 40 znakow do 1/3 ekranu
    MidW := TextW('0') * 40;
    // takze makra z programu, gdy ptaszek jest wylaczony (okno sie nie zmienia)
    for i := 0 to MacrosCount + MacroBuiltinCount - 1 do
    begin
      M := MacrosGet(i);
      ListW := Max(ListW, TextW(M.Name) + GetSystemMetrics(SM_CXVSCROLL) + Gap * 2);
      for k := 0 to High(M.Steps) do
        for Line in MacroStepDetails(M.Steps[k]) do
          MidW := Max(MidW, TextW(Line) + Gap * 4);
    end;
    ListW := Min(ListW, TextW('0') * 40);
    MidW := Max(MidW, TextW(Format(T('Recorded on a %d × %d px photo'), [99999, 99999])));
    MidW := Min(MidW, Screen.WorkAreaWidth div 3);

    X := Margin + ListW + Margin;
    Y := Margin;
    FMacroMgrSteps.SetBounds(X, Y, MidW, TH);
    FMacroMgrSteps.ClientHeight := TH * 6;
    Inc(Y, FMacroMgrSteps.Height + Gap * 2);
    FMacroMgrDetails.SetBounds(X, Y, MidW, TH);
    FMacroMgrDetails.ClientHeight := TH * 6;
    Inc(Y, FMacroMgrDetails.Height + Gap * 2);

    // etykiety obok pol, wspolna szerokosc
    LblW := Max(TextW(lblAuthor.Caption), TextW(lblDesc.Caption)) + Gap * 2;
    FMacroMgrAuthor.SetBounds(X + LblW, Y, MidW - LblW, FMacroMgrAuthor.Height);
    lblAuthor.SetBounds(X, Y + (FMacroMgrAuthor.Height - TH) div 2, LblW, TH);
    Inc(Y, FMacroMgrAuthor.Height + Gap);
    FMacroMgrDesc.SetBounds(X + LblW, Y, MidW - LblW, TH);
    FMacroMgrDesc.ClientHeight := TH * 3 + Gap;
    lblDesc.SetBounds(X, Y + Gap div 2, LblW, TH);
    Inc(Y, FMacroMgrDesc.Height + Gap);
    FMacroMgrSource.SetBounds(X, Y, MidW, TH);
    Inc(Y, TH);

    // ptaszek pod lista, rowno z dolem okna
    FMacroMgrBuiltins.SetBounds(Margin, Y - TH - 4, ListW, TH + 4);
    FMacroMgrList.SetBounds(Margin, Margin, ListW,
      FMacroMgrBuiltins.Top - Gap - Margin);

    // kolumna przyciskow: wspolna szerokosc jak FitButtonGroup (tekst + 2 x 'W',
    // min. 85), wysokosc domyslna przycisku - jak we wszystkich oknach
    // (FitButton zmienia tylko szerokosc)
    BtnW := TextW(btnClose.Caption);
    for Btn in Btns do
      BtnW := Max(BtnW, TextW(Btn.Caption));
    BtnW := Max(85, BtnW + 2 * TextW('W'));
    FMacroMgrForm.ClientHeight := Y + Margin;
    X := X + MidW + Margin;
    // Zamknij na dole kolumny, rowno z dolem listy makr
    btnClose.SetBounds(X, Y - btnClose.Height, BtnW, btnClose.Height);
    Y := Margin;
    for Btn in Btns do
    begin
      Btn.SetBounds(X, Y, BtnW, Btn.Height);
      Inc(Y, Btn.Height + Gap * 2);
    end;
    FMacroMgrForm.ClientWidth := X + BtnW + Margin;

    MacroMgrFill(0);
    FMacroMgrForm.ShowModal;
  finally
    FMacroMgrForm.Free;
    FMacroMgrForm := nil;
    FMacroMgrList := nil;
    FMacroMgrSteps := nil;
    FMacroMgrDetails := nil;
    FMacroMgrAuthor := nil;
    FMacroMgrDesc := nil;
    FMacroMgrSource := nil;
    FMacroMgrBuiltins := nil;
    FMacroMgrExportAll := nil;
    FMacroMgrOwnBtns := nil;
    if FMacroMgrDirty then
    begin
      FMacroMgrDirty := False;
      MacrosSaveToFile;
    end;
  end;
end;

// Lista: makra uzytkownika, za nimi makra z programu (kolejnosc jak MacrosGet).
procedure TfrmMain.MacroMgrFill(AIndex: Integer);
var
  i: Integer;
begin
  FMacroMgrList.Items.BeginUpdate;
  try
    FMacroMgrList.Items.Clear;
    for i := 0 to MacrosTotal - 1 do
      FMacroMgrList.Items.Add(MacrosGet(i).Name);
  finally
    FMacroMgrList.Items.EndUpdate;
  end;
  FMacroMgrList.ItemIndex := Min(AIndex, FMacroMgrList.Items.Count - 1);
  MacroMgrSelectClick(nil);
end;

// Zapis i odswiezenie listy, takze po nieudanym zapisie i gdy doszly makra
// z drugiego uruchomionego programu: okno pokazuje dokladnie to, co w pamieci.
procedure TfrmMain.MacroMgrSave(AIndex: Integer);
begin
  try
    MacrosSaveToFile;
  finally
    MacroMgrFill(AIndex);
  end;
end;

procedure TfrmMain.MacroMgrBuiltinsClick(Sender: TObject);
begin
  Prefs.MacroBuiltins := FMacroMgrBuiltins.Checked;
  MacroMgrFill(Max(0, FMacroMgrList.ItemIndex));
end;

// Autor i opis: od razu w pamieci, na dysk przy zamknieciu okna.
procedure TfrmMain.MacroMgrInfoChange(Sender: TObject);
begin
  if FMacroMgrLoading or (FMacroMgrList.ItemIndex < 0) or
    (FMacroMgrList.ItemIndex >= MacrosCount) then Exit;
  MacrosSetInfo(FMacroMgrList.ItemIndex, Trim(FMacroMgrAuthor.Text),
    Trim(FMacroMgrDesc.Text));
  FMacroMgrDirty := True;
end;

procedure TfrmMain.MacroMgrExportClick(Sender: TObject);
var
  M: TMacro;
  Dlg: TSaveDialog;
begin
  if FMacroMgrList.ItemIndex < 0 then Exit;
  M := MacrosGet(FMacroMgrList.ItemIndex);
  if Length(M.Steps) = 0 then
  begin
    MessageDlg(T('Macro is empty - not saved.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  Dlg := TSaveDialog.Create(nil);
  try
    Dlg.Title := T('Export macro');
    Dlg.Filter := T('Macro') + ' (*' + cMacroExt + ')|*' + cMacroExt;
    Dlg.DefaultExt := Copy(cMacroExt, 2, MaxInt);
    Dlg.FileName := MacroFileName(M.Name) + cMacroExt;
    Dlg.Options := Dlg.Options + [ofPathMustExist];
    repeat
      if not Dlg.Execute(FMacroMgrForm.Handle) then Exit;
    until ConfirmOverwrite(Dlg.FileName);
    try
      SaveMacroFile(Dlg.FileName, M);
      MessageDlg(T('Macro exported successfully.'), mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  finally
    Dlg.Free;
  end;
end;

// Wszystkie makra uzytkownika (bez makr z programu), kazde w swoim pliku.
procedure TfrmMain.MacroMgrExportAllClick(Sender: TObject);
var
  Dir, Base, Path: string;
  Names: TStringList;
  M: TMacro;
  I, N, Exists: Integer;
begin
  Dir := '';
  if not SelectDirectory(T('Select output folder'), '', Dir, [sdNewUI]) then Exit;
  Names := TStringList.Create;
  try
    Names.CaseSensitive := False;
    Exists := 0;
    for I := 0 to MacrosCount - 1 do
    begin
      // dwa makra o tej samej nazwie pliku: drugie dostaje (2)
      Base := IncludeTrailingPathDelimiter(Dir) + MacroFileName(MacrosGet(I).Name);
      Path := Base + cMacroExt;
      N := 2;
      while Names.IndexOf(Path) >= 0 do
      begin
        Path := Base + ' (' + IntToStr(N) + ')' + cMacroExt;
        Inc(N);
      end;
      Names.Add(Path);
      if FileExists(Path) then
        Inc(Exists);
    end;
    if (Exists > 0) and (FotoMessageDlg(Format(
        T('%d files in the output folder will be overwritten. Continue?'), [Exists]),
        mtConfirmation, [mbYes, mbNo], mbYes) <> mrYes) then
      Exit;
    N := 0;
    try
      for I := 0 to Names.Count - 1 do
      begin
        M := MacrosGet(I);
        if Length(M.Steps) = 0 then Continue;
        SaveMacroFile(Names[I], M);
        Inc(N);
      end;
      MessageDlg(Format(T('Saved %d files in folder: %s'), [N, Dir]),
        mtInformation, [mbOK], 0);
    except
      on E: Exception do
        MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  finally
    Names.Free;
  end;
end;

procedure TfrmMain.MacroMgrImportClick(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(nil);
  try
    Dlg.Title := T('Import macro');
    Dlg.Filter := T('Macro') + ' (*' + cMacroExt + ')|*' + cMacroExt;
    Dlg.Options := Dlg.Options + [ofFileMustExist, ofAllowMultiSelect];
    if Dlg.Execute(FMacroMgrForm.Handle) then
      ImportMacros(Dlg.Files.ToStringArray);
  finally
    Dlg.Free;
  end;
end;

// Makro o tej nazwie juz jest: mrYes = nadpisac, mrNo = zmienic nazwe.
// AMany (import wielu plikow, jedno pytanie o wszystkie powtorzone nazwy):
// mrYes = nadpisac, mrNo = zachowac oba, mrIgnore = pominac.
function AskMacroExists(AMany: Boolean): Integer;
var
  Frm: TForm;
  Btns: TArray<TButton>;
  Btn, CancelBtn: TButton;
  I, W, Gap, X: Integer;
begin
  if AMany then
    Frm := CreateMessageDialog(T('Some of these macros already exist under the same names. What should be done with them?'),
      mtConfirmation, [mbYes, mbNo, mbIgnore, mbCancel], mbNo)
  else
    Frm := CreateMessageDialog(T('A macro with this name already exists. Overwrite?'),
      mtConfirmation, [mbYes, mbNo, mbCancel], mbNo);
  try
    Frm.Caption := 'Fotografista';
    Btns := nil;
    CancelBtn := nil;
    for I := 0 to Frm.ComponentCount - 1 do
      if Frm.Components[I] is TButton then
      begin
        Btn := TButton(Frm.Components[I]);
        case Btn.ModalResult of
          mrYes:    Btn.Caption := T('Overwrite');
          mrNo:
            if AMany then
              Btn.Caption := T('Keep both')
            else
              Btn.Caption := T('Rename');
          mrIgnore: Btn.Caption := T('Skip');
          mrCancel: Btn.Caption := T('Cancel');
        end;
        if Btn.ModalResult = mrCancel then
          CancelBtn := Btn
        else
          Btns := Btns + [Btn];
      end;
    // Anuluj na koncu (Delphi stawia Ignore za Cancel)
    if CancelBtn <> nil then
    begin
      Btns := Btns + [CancelBtn];
      CancelBtn.TabOrder := High(Btns);
    end;
    // szerokosc przyciskow liczona przez Delphi dla Yes / No / Cancel
    Frm.Canvas.Font.Assign(Frm.Font);
    W := 0;
    for Btn in Btns do
      W := Max(W, Max(Btn.Width, Frm.Canvas.TextWidth(Btn.Caption) +
        2 * Frm.Canvas.TextWidth('W')));
    Gap := Frm.Canvas.TextHeight('W') div 2;
    X := Length(Btns) * (W + Gap) + Gap;
    if Frm.ClientWidth < X then
      Frm.ClientWidth := X;
    X := (Frm.ClientWidth - X) div 2 + Gap;
    for Btn in Btns do
    begin
      Btn.SetBounds(X, Btn.Top, W, Btn.Height);
      Inc(X, W + Gap);
    end;
    Result := Frm.ShowModal;
  finally
    Frm.Free;
  end;
end;

// Logo i pliki .cube z makra maja sama nazwe. Najpierw katalog makra i ostatni
// katalog LUT, potem pytanie. False = uzytkownik zrezygnowal z importu.
function TfrmMain.LocateMacroFiles(var M: TMacro; const ADir: string): Boolean;
var
  I, K: Integer;
  Name, Path, Err: string;
  IsLut: Boolean;
  Dlg: TOpenDialog;

  function Fits(const APath: string): Boolean;
  var
    S: TMacroStep;
  begin
    Result := FileExists(APath);
    if not Result then Exit;
    S := M.Steps[I];
    SetMacroStepFile(S, APath);
    Result := ValidateMacroFiles([S], Err);
  end;

begin
  for I := 0 to High(M.Steps) do
  begin
    Name := MacroStepFile(M.Steps[I]);
    if not MacroStepNeedsFile(M.Steps[I]) or (ExtractFilePath(Name) <> '') then
      Continue;
    IsLut := SameText(M.Steps[I].Code, 'LUT3D');
    Path := ADir + Name;
    if not Fits(Path) and IsLut and (gLutLastDir <> '') then
      Path := IncludeTrailingPathDelimiter(gLutLastDir) + Name;
    while not Fits(Path) do
    begin
      if FotoMessageDlg(Format(T('File "%s" was not found. Please locate it.'), [Name]),
        mtInformation, mbOKCancel, mbOK) <> mrOk then Exit(False);
      Dlg := TOpenDialog.Create(nil);
      try
        Dlg.Title := Name;
        if IsLut then
          Dlg.Filter := '3D LUT (*.cube)|*.cube'
        else
          Dlg.Filter := 'PNG (*.png)|*.png';
        Dlg.InitialDir := ADir;
        Dlg.Options := Dlg.Options + [ofFileMustExist];
        if not Dlg.Execute then Exit(False);
        Path := Dlg.FileName;
      finally
        Dlg.Free;
      end;
      if not Fits(Path) then
      begin
        MessageDlg(Err, mtError, [mbOK], 0);
        Path := '';
      end;
    end;
    // ten sam plik w dalszych krokach bez ponownego pytania
    for K := I to High(M.Steps) do
      if SameText(M.Steps[K].Code, M.Steps[I].Code) and
        SameText(MacroStepFile(M.Steps[K]), Name) then
        SetMacroStepFile(M.Steps[K], Path);
  end;
  Result := True;
end;

// Z okna Zarzadzanie makrami, przeciagniecia na program i z wiersza polecen.
procedure TfrmMain.ImportMacro(const APath: string);
var
  M: TMacro;
  Err: string;
  Idx: Integer;
begin
  if not MacrosReady then
  begin
    MessageDlg(MacrosUnreadMessage, mtError, [mbOK], 0);
    Exit;
  end;
  if not LoadMacroFile(APath, M, Err) then
  begin
    MessageDlg(Err, mtError, [mbOK], 0);
    Exit;
  end;
  Idx := MacrosIndexOf(M.Name);
  while Idx >= 0 do
  begin
    case AskMacroExists(False) of
      mrYes: Break;
      mrNo:
        begin
          if not InputQuery(T('Rename'), T('New macro name:'), M.Name) then Exit;
          M.Name := Trim(Copy(Trim(M.Name), 1, cMacroNameMax));
          if M.Name = '' then Exit;
          Idx := MacrosIndexOf(M.Name);
        end;
    else
      Exit;
    end;
  end;
  if not LocateMacroFiles(M, ExtractFilePath(ExpandFileName(APath))) then Exit;
  if Idx >= 0 then
    MacrosReplace(Idx, M)
  else
  begin
    MacrosAdd(M);
    Idx := MacrosCount - 1;
  end;
  if FMacroMgrList <> nil then
    // okno otwarte: nowe makro od razu wybrane na liscie
    MacroMgrSave(Idx)
  else
  begin
    MacrosSaveToFile;
    MessageDlg(T('Macro imported successfully.'), mtInformation, [mbOK], 0);
  end;
end;

// Wiele plikow naraz: jedno pytanie o powtorzone nazwy przed importem i jedno
// podsumowanie po nim. Makro identyczne z juz zapisanym jest pomijane.
procedure TfrmMain.ImportMacros(const APaths: TArray<string>);
const
  cMaxErrLines = 10;
var
  List: TArray<TMacro>;
  Errs: TArray<string>;
  Msg, Base, Suffix: string;
  I, N, Idx, Last, Mode, Added, Skipped, Failed: Integer;
begin
  if Length(APaths) = 0 then Exit;
  if Length(APaths) = 1 then
  begin
    ImportMacro(APaths[0]);
    Exit;
  end;
  if not MacrosReady then
  begin
    MessageDlg(MacrosUnreadMessage, mtError, [mbOK], 0);
    Exit;
  end;

  SetLength(List, Length(APaths));
  SetLength(Errs, Length(APaths));
  Mode := mrNone;
  for I := 0 to High(APaths) do
  begin
    if not LoadMacroFile(APaths[I], List[I], Errs[I]) then
    begin
      if Errs[I] = '' then
        Errs[I] := T('Invalid macro file.');
      Continue;
    end;
    Errs[I] := '';
    Idx := MacrosIndexOf(List[I].Name);
    if (Mode = mrNone) and (Idx >= 0) and not SameMacro(MacrosGet(Idx), List[I]) then
    begin
      Mode := AskMacroExists(True);
      if (Mode <> mrYes) and (Mode <> mrNo) and (Mode <> mrIgnore) then Exit;
    end;
  end;

  Added := 0;
  Skipped := 0;
  Failed := 0;
  Last := -1;
  Msg := '';
  for I := 0 to High(APaths) do
  begin
    if Errs[I] <> '' then
    begin
      Inc(Failed);
      if Failed <= cMaxErrLines then
        Msg := Msg + sLineBreak + ExtractFileName(APaths[I]) + LabelColon + Errs[I]
      else if Failed = cMaxErrLines + 1 then
        Msg := Msg + sLineBreak + '...';
      Continue;
    end;
    Idx := MacrosIndexOf(List[I].Name);
    if (Idx >= 0) and ((Mode = mrIgnore) or SameMacro(MacrosGet(Idx), List[I])) then
    begin
      Inc(Skipped);
      Continue;
    end;
    // brak pliku LUT albo logo i rezygnacja ze wskazania go
    if not LocateMacroFiles(List[I], ExtractFilePath(ExpandFileName(APaths[I]))) then
    begin
      Inc(Skipped);
      Continue;
    end;
    if (Idx >= 0) and (Mode = mrYes) then
      MacrosReplace(Idx, List[I])
    else
    begin
      Base := List[I].Name;
      N := 2;
      while MacrosIndexOf(List[I].Name) >= 0 do
      begin
        Suffix := ' (' + IntToStr(N) + ')';
        List[I].Name := Trim(Copy(Base, 1, cMacroNameMax - Length(Suffix))) + Suffix;
        Inc(N);
      end;
      MacrosAdd(List[I]);
      Idx := MacrosCount - 1;
    end;
    Last := Idx;
    Inc(Added);
  end;

  if Added > 0 then
  begin
    if FMacroMgrList <> nil then
      MacroMgrSave(Last)
    else
      MacrosSaveToFile;
  end;
  if Failed > 0 then
    Msg := sLineBreak + T('errors') + LabelColon + IntToStr(Failed) + Msg;
  if Skipped > 0 then
    Msg := sLineBreak + T('Skipped') + LabelColon + IntToStr(Skipped) + Msg;
  MessageDlg(T('Imported macros') + LabelColon + IntToStr(Added) + Msg,
    mtInformation, [mbOK], 0);
end;

procedure TfrmMain.MacroMgrPlayClick(Sender: TObject);
begin
  if FMacroMgrList.ItemIndex < 0 then Exit;
  FMacroMgrForm.ModalResult := mrOk;
  RunMacro(MacrosGet(FMacroMgrList.ItemIndex));
end;

procedure TfrmMain.MacroMgrRenameClick(Sender: TObject);
var
  NewName: string;
begin
  if FMacroMgrList.ItemIndex < 0 then Exit;
  NewName := FMacroMgrList.Items[FMacroMgrList.ItemIndex];
  if InputQuery(T('Rename'), T('New macro name:'), NewName) then
  begin
    if Trim(NewName) = '' then NewName := FMacroMgrList.Items[FMacroMgrList.ItemIndex];
    NewName := Trim(NewName);
    MacrosRename(FMacroMgrList.ItemIndex, NewName);
    MacroMgrSave(FMacroMgrList.ItemIndex);
  end;
end;

procedure TfrmMain.MacroMgrDeleteClick(Sender: TObject);
begin
  if FMacroMgrList.ItemIndex < 0 then Exit;
  if FotoMessageDlg(Format(T('Delete macro "%s"?'), [FMacroMgrList.Items[FMacroMgrList.ItemIndex]]),
    mtConfirmation, mbOKCancel, mbOK) = mrOk then
  begin
    MacrosDelete(FMacroMgrList.ItemIndex);
    MacroMgrSave(FMacroMgrList.ItemIndex);
  end;
end;

procedure TfrmMain.MacroMgrSelectClick(Sender: TObject);
var
  M: TMacro;
  i: Integer;
  Own: Boolean;
  Btn: TButton;
begin
  FMacroMgrSteps.Items.Clear;
  M := Default(TMacro);
  if FMacroMgrList.ItemIndex >= 0 then
  begin
    M := MacrosGet(FMacroMgrList.ItemIndex);
    for i := 0 to High(M.Steps) do
      FMacroMgrSteps.Items.Add(MacroStepDescription(M.Steps[i]));
    if FMacroMgrSteps.Items.Count > 0 then
      FMacroMgrSteps.ItemIndex := 0;
  end;
  FMacroMgrLoading := True;
  try
    FMacroMgrAuthor.Text := M.Author;
    FMacroMgrDesc.Text := M.Description;
  finally
    FMacroMgrLoading := False;
  end;
  FMacroMgrAuthor.Enabled := FMacroMgrList.ItemIndex >= 0;
  FMacroMgrDesc.Enabled := FMacroMgrAuthor.Enabled;
  // makro z programu: tylko odtwarzanie i eksport
  Own := FMacroMgrAuthor.Enabled and (FMacroMgrList.ItemIndex < MacrosCount);
  FMacroMgrAuthor.ReadOnly := not Own;
  FMacroMgrDesc.ReadOnly := not Own;
  for Btn in FMacroMgrOwnBtns do
    Btn.Enabled := Own;
  FMacroMgrExportAll.Enabled := MacrosCount > 0;
  if (M.SourceWidth > 0) and (M.SourceHeight > 0) then
    FMacroMgrSource.Caption := Format(T('Recorded on a %d × %d px photo'),
      [M.SourceWidth, M.SourceHeight])
  else
    FMacroMgrSource.Caption := '';
  MacroMgrStepClick(nil);
end;

// Panel szczegolow: parametry kroku wybranego na liscie krokow.
procedure TfrmMain.MacroMgrStepClick(Sender: TObject);
var
  Mi, Si: Integer;
  M: TMacro;
begin
  FMacroMgrDetails.Items.Clear;
  Mi := FMacroMgrList.ItemIndex;
  Si := FMacroMgrSteps.ItemIndex;
  if (Mi < 0) or (Si < 0) then Exit;
  M := MacrosGet(Mi);
  if Si > High(M.Steps) then Exit;
  FMacroMgrDetails.Items.AddStrings(MacroStepDetails(M.Steps[Si]));
end;

procedure TfrmMain.MacroMgrDeleteStepClick(Sender: TObject);
var
  Mi, Si: Integer;
begin
  Mi := FMacroMgrList.ItemIndex;
  Si := FMacroMgrSteps.ItemIndex;
  if (Mi < 0) or (Si < 0) then Exit;
  if FotoMessageDlg(Format(T('Delete step "%s"?'), [FMacroMgrSteps.Items[Si]]),
    mtConfirmation, mbOKCancel, mbOK) = mrOk then
  begin
    MacroDeleteStep(Mi, Si);
    MacroMgrSave(Mi);
    FMacroMgrSteps.ItemIndex := Min(Si, FMacroMgrSteps.Items.Count - 1);
    MacroMgrStepClick(nil);
  end;
end;

procedure TfrmMain.RunMacro(const M: TMacro);
var
  i: Integer;
  W0, H0, Done: Integer;
  Total: Double;
  LutErr: string;
begin
  if FBitmap.Width = 0 then
  begin
    MessageDlg(T('No image to process.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if Length(M.Steps) = 0 then Exit;
  // brak albo uszkodzony plik .cube / logo: komunikat przed startem, nie w polowie
  if not ValidateMacroFiles(M.Steps, LutErr) then
  begin
    MessageDlg(LutErr, mtError, [mbOK], 0);
    Exit;
  end;
  W0 := FBitmap.Width;
  H0 := FBitmap.Height;
  { UndoPushMasked, nie UndoPush: kroki makra potrafia przeksztalcic maski
    (ROTL/ROTR/ROT180/STRAIGHTEN). Przy zwyklym UndoPush maski nie trafiaja
    na stos, a cofniecie przywraca tylko bitmape i zostawia maske w nowym
    rozmiarze - stan gorszy niz brak maski. UUndoPushMasked przyjmuje nil dla
    obu masek (uUndo.pas:79-91), wiec kroki ktore ich nie dotykaja nie placi
    za to zadnym kosztem.
    Stan przed KAZDYM krokiem (2026-10-22): Cofnij cofa po jednym kroku
    makra, nie cale makro naraz. }
  Done := 0;
  Total := 0;
  for i := 0 to High(M.Steps) do
  begin
    // ramka EXIF bez danych w pliku: krok pominiety takze w Cofnij,
    // komunikat na koncu (2026-12-23; wczesniej po cichu)
    if SameText(M.Steps[i].Code, 'EXIFFRAME') and not HasExifCaption then
      Continue;
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
    Total := Total + RunMacroStep(M.Steps[i]);
    Inc(Done);
  end;
  if (FBitmap.Width <> W0) or (FBitmap.Height <> H0) then
    NotifyBitmapResized;
  // Pole ostatniej operacji: nazwa makra, nie ostatniego kroku (kroki sa
  // w polu Cofnij/Ponow); czas = suma krokow.
  if Done > 0 then
    SetOperationInfo(M.Name, Total);
  if Done < Length(M.Steps) then
    MessageDlg(T('This photo has no EXIF data, so the frame was not added.'),
      mtInformation, [mbOK], 0);
end;

function TfrmMain.RunMacroStep(const Step: TMacroStep): Double;
var
  SW: TStopwatch;
  Lbl: string;
  Backup: TBitmap;
  Geom, Star: Boolean;
begin
  Result := 0;
  if FBitmap.Width = 0 then Exit;
  { Jak efekty reczne: zaznaczenie i maska ochronna ograniczaja krok.
    Kroki geometrii same przeksztalcaja maski i czyszcza zaznaczenie -
    przywrocenie z backupu sprzed odbicia/obrotu odwrociloby je. }
  Geom := SameText(Step.Code, 'FLIPH') or SameText(Step.Code, 'FLIPV') or
    SameText(Step.Code, 'ROTL') or SameText(Step.Code, 'ROTR') or
    SameText(Step.Code, 'ROT180') or SameText(Step.Code, 'STRAIGHTEN') or
    SameText(Step.Code, 'ROTATE') or
    SameText(Step.Code, 'AMIGABG') or SameText(Step.Code, 'AMIGABGS') or
    SameText(Step.Code, 'RESIZECROP') or SameText(Step.Code, 'CANVAS') or
    SameText(Step.Code, 'EXIFFRAME') or SameText(Step.Code, 'SETDPI') or
    SameText(Step.Code, 'PHOTOPRINT') or
    (SameText(Step.Code, 'DICEIMG') and Step.Params.Contains('|'));
  Backup := nil;
  if NeedEffectBackup and not Geom then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  // filtr gwiazdkowy jak z okna (RunOnSelectionCrop, FreeOutside): zaznaczenie
  // wskazuje swiatla, promienie wychodza poza nie
  Star := SameText(Step.Code, 'STARFILTER') and FSelection.IsValid;
  try
    if Star then
    begin
      gEffectSelW := FBitmap.Width;
      gEffectSelH := FBitmap.Height;
      gEffectSrcMask := FSelection.AlphaMap(
        Rect(0, 0, FBitmap.Width - 1, FBitmap.Height - 1),
        FBitmap.Width, FBitmap.Height);
    end;
    SW := TStopwatch.StartNew;
    Lbl := ApplyMacroStep(Step, FBitmap);
    Result := SW.Elapsed.TotalSeconds;
    if Backup <> nil then RestoreOutsideSelection(Backup, Star);
  finally
    Backup.Free;
    if Star then
    begin
      gEffectSrcMask := nil;
      gEffectSelW := 0;
      gEffectSelH := 0;
    end;
  end;
  // krok odtwarzany (makro, Edycja -> Powtorz) nie zmienia ostatniego efektu
  FKeepLastStep := True;
  try
    if Lbl = '' then
      FinishEffect(T('Unsupported step: ') + Step.Code, 0)
    else
      FinishEffect(Lbl, Result);
  finally
    FKeepLastStep := False;
  end;
end;

// Maska przezroczystosci obrazu, na ktorym pracuje krok; nil = brak.
function TfrmMain.StepAlpha(Bitmap: TBitmap): TBitmap;
begin
  if Bitmap = FBitmap then
    Result := FAlphaMask
  else
    Result := FBatchAlpha;
end;

// Paleta albo tryb HAM wedlug kodu kroku makra; nil = inny krok. Efekty bez
// roztrzasania pomijaja Dither.
function AmigaEffectProc(const Code: string): TApplyPaletteProc;
begin
  Result := nil;
  if SameText(Code, 'OCS32') then
    Result := ApplyOCS32
  else if SameText(Code, 'EHB64') then
    Result := ApplyEHB
  else if SameText(Code, 'AGA256') then
    Result := ApplyAGA256
  else if SameText(Code, 'WB256') then
    Result := ApplyWB256
  else if SameText(Code, 'MAGICWB') then
    Result := ApplyMagicWB
  else if SameText(Code, 'WB1') then
    Result := procedure(B: TBitmap; Dither: Boolean) begin ApplyWorkbench1(B); end
  else if SameText(Code, 'WB2') then
    Result := procedure(B: TBitmap; Dither: Boolean) begin ApplyWorkbench2(B); end
  else if SameText(Code, 'HAM6') then
    Result := procedure(B: TBitmap; Dither: Boolean) begin ApplyHAM(B, 4); end
  else if SameText(Code, 'HAM8') then
    Result := procedure(B: TBitmap; Dither: Boolean) begin ApplyHAM(B, 6); end;
end;

function IsAmigaEffect(const Code: string): Boolean;
var
  Proc: TApplyPaletteProc;
begin
  Proc := AmigaEffectProc(Code);
  Result := Assigned(Proc);
end;

function AmigaHasDither(const Code: string): Boolean;
begin
  Result := not (SameText(Code, 'WB1') or SameText(Code, 'WB2') or
    SameText(Code, 'HAM6') or SameText(Code, 'HAM8'));
end;

procedure DoAmigaEffect(Bitmap: TBitmap; const Code: string; Dither: Boolean;
  ScreenNo: Integer);
var
  Proc: TApplyPaletteProc;
begin
  Proc := AmigaEffectProc(Code);
  ApplyAmigaScreen(Bitmap, Bitmap, ScreenNo,
    procedure(B: TBitmap)
    begin
      Proc(B, Dither);
    end);
end;

function TfrmMain.ApplyMacroStep(const Step: TMacroStep; Bitmap: TBitmap): string;
var
  P: TArray<string>;
  N, I, C: Integer;
  Layers: array of TRisoColor;
  DupS: TDupSettings;
  CanvasColor: TColor;
  CnL, CnT, CnR, CnB: Integer;
  ExL1, ExL2: string;
  LutErr: string;
  ExBlack: Boolean;
  ColBal: TColorBalValues;
  ColBalKeep: Boolean;
  ChromaLevel: Integer;
  ChromaCols: TChromaColors;
begin
  if Bitmap.Width = 0 then Exit('');
  P := Step.Params.Split(['|']);
  // krotszy zapis (uszkodzony plik albo ustawienie dodane pozniej): brakujace
  // wartosci puste, StrToIntDef daje wtedy domyslna
  N := MacroMinParams(Step.Code);
  if Length(P) < N then SetLength(P, N);
  if SameText(Step.Code, 'RASTERKRZ') and (Length(P) < 4) then SetLength(P, 4);   // brakujace = domyslne
  if SameText(Step.Code, 'RASTERPUNKT') and (Length(P) < 5) then SetLength(P, 5);   // brakujace = domyslne
  if SameText(Step.Code, 'POISSON') and (Length(P) < 2) then SetLength(P, 2);
  if SameText(Step.Code, 'TSHIRT') and (Length(P) < 4) then SetLength(P, 4);
  if SameText(Step.Code, 'WATERRIPPLE') and (Length(P) < 3) then SetLength(P, 3);
  if SameText(Step.Code, 'POLAR') and (Length(P) < 5) then SetLength(P, 5);
  if SameText(Step.Code, 'FISHEYE') and (Length(P) < 2) then SetLength(P, 2);
  if SameText(Step.Code, 'LINOCUT2') and (Length(P) < 3) then SetLength(P, 3);
  if SameText(Step.Code, 'ROTATE') and (Length(P) < 2) then SetLength(P, 2);   // prog|uproszczenie|min. powierzchnia
  if SameText(Step.Code, 'RADIALBLUR') and (Length(P) < 4) then SetLength(P, 4);
  if SameText(Step.Code, 'CLARITY') and (Length(P) < 2) then SetLength(P, 2);
  if SameText(Step.Code, 'WHITEBAL') and (Length(P) < 5) then SetLength(P, 5);   // starsze makra: R|G|B
  if SameText(Step.Code, 'SPOTLIGHT') and (Length(P) < 12) then SetLength(P, 12);
  if SameText(Step.Code, 'MOTIONBLUR') and (Length(P) < 2) then SetLength(P, 2);
  if SameText(Step.Code, 'WIND') and (Length(P) < 3) then SetLength(P, 3);
  if SameText(Step.Code, 'AUTOCHROME') and (Length(P) < 4) then SetLength(P, 4);
  if SameText(Step.Code, 'MOSAIC') and (Length(P) < 4) then SetLength(P, 4);
  if SameText(Step.Code, 'LINERASTER') and (Length(P) < 4) then
  begin
    SetLength(P, 4);   // brakujacy czwarty parametr (Follow) = domyslne 40
    P[3] := '40';
  end;
  // COMIC: styl|kolory|czulosc[|grubosc|farba] - starsze makra bez grubosci
  // (grubosc = czulosc, DoComic) i bez farby (czerwona)
  if SameText(Step.Code, 'COMIC') and (Length(P) < 5) then SetLength(P, 5);
  if SameText(Step.Code, 'BLUR') then DoBlur(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'BRIGHTNESS') then DoBrightness(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'GAMMA') then DoGamma(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'LEVELS') then DoLevels(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0))
  else if SameText(Step.Code, 'SEPIA') then DoSepia(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'SOLARIZE') then DoSolarize(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'CONTRAST') then DoContrast(Bitmap, StrToBoolDef(P[0], True), StrToIntDef(P[1], 0))
  else if SameText(Step.Code, 'SHARPEN') then
  begin
    // promien[|sila|prog] - stare makra: sam promien (sila 100, prog 0)
    if Length(P) >= 3 then
      DoSharpen(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100), StrToIntDef(P[2], 0))
    else
      DoSharpen(Bitmap, StrToIntDef(P[0], 0));
  end
  else if SameText(Step.Code, 'EMBOSS') then DoEmboss(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'PIXELATE') then DoPixelate(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'VIGNETTE') then DoVignette(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'EDGE') then DoEdge(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'FILMGRAIN') then
  begin
    // sila|wielkosc w %; sama sila - makra z 1.9.0, dawny szum
    if Length(P) >= 2 then
      DoFilmGrain(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100))
    else
      DoFilmGrainClassic(Bitmap, StrToIntDef(P[0], 0));
  end
  // odmiana|barwy|wielkosc ziarna|sila ziarna (frmAutochromeDlg)
  else if SameText(Step.Code, 'AUTOCHROME') then DoAutochrome(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100), StrToIntDef(P[2], 100), StrToIntDef(P[3], 100))
  else if SameText(Step.Code, 'RELIEF') then DoRelief(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0))
  else if SameText(Step.Code, 'GLOW') then DoGlow(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'OILPAINT') then DoOilPaintScaled(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'CROSSPROCESS') then DoCrossProcess(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'BW') then DoBlackWhite(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToBoolDef(P[2], False))
  else if SameText(Step.Code, 'GRAY') then DoGray(Bitmap)
  else if SameText(Step.Code, 'INVERT') then DoInvert(Bitmap)
  else if SameText(Step.Code, 'FALSEIR') then DoFalseIR(Bitmap)
  else if SameText(Step.Code, 'NIGHTVISION') then DoNightVision(Bitmap)
  else if SameText(Step.Code, 'THERMAL') then DoThermal(Bitmap)
  else if SameText(Step.Code, 'ORTON') then DoOrton(Bitmap)
  else if SameText(Step.Code, 'XRAY') then DoXray(Bitmap)
  else if SameText(Step.Code, 'CYANOTYPE') then DoDuotone(Bitmap, RGB(0, 20, 60), RGB(200, 225, 255))
  else if SameText(Step.Code, 'SALTPRINT') then DoDuotone(Bitmap, RGB(61, 26, 0), RGB(255, 245, 224))
  else if SameText(Step.Code, 'EQUALIZE') then
  begin
    if P[0] = '' then EqualizeHistogram(Bitmap, 'rgb')
    else EqualizeHistogram(Bitmap, P[0]);
  end
  // palety i HAM Amigi: roztrzasanie|ekran albo sam ekran (ekran od 2.1;
  // brak = 0, jak dawniej)
  else if IsAmigaEffect(Step.Code) then
  begin
    if not AmigaHasDither(Step.Code) then
      DoAmigaEffect(Bitmap, Step.Code, False, StrToIntDef(P[0], 0))
    else if Length(P) > 1 then
      DoAmigaEffect(Bitmap, Step.Code, StrToBoolDef(P[0], False), StrToIntDef(P[1], 0))
    else
      DoAmigaEffect(Bitmap, Step.Code, StrToBoolDef(P[0], False), 0);
  end
  else if SameText(Step.Code, 'FLIPH') then
  begin
    DoFlipH(Bitmap);
    { Maski naleza do obrazu w edytorze - BatchProcess podaje inna bitmape. }
    if Bitmap = FBitmap then
    begin
      ProtFlipH;
      AlphaFlipH;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'FLIPV') then
  begin
    DoFlipV(Bitmap);
    if Bitmap = FBitmap then
    begin
      ProtFlipV;
      AlphaFlipV;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'SETDPI') then
  begin
    // DPI obrazu w edytorze (piksele bez zmian); we wsadzie (inna bitmapa)
    // DPI pliku wynikowego ustawia BatchProcess
    N := StrToIntDef(Step.Params, 0);
    if (Bitmap = FBitmap) and (N >= cDpiMin) and (N <= cDpiMax) then
      SetImageDpi(N);
  end
  else if SameText(Step.Code, 'CANVAS') then
  begin
    // margines|dol|kolor (frmCanvasSizeDlg); maski jak w mnuCanvasSizeClick
    CanvasFromParams(Step.Params, I, N, CanvasColor);
    CanvasMargins(Bitmap.Width, Bitmap.Height, I, N, CnL, CnT, CnR, CnB);
    DoCanvasSize(Bitmap, I, N, CanvasColor);
    if Bitmap = FBitmap then
    begin
      PadMasks(CnL, CnT, CnR, CnB);
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'PHOTOPRINT') then
    // format|papier|brzeg|ciecie (frmPhotoPrintDlg)
    ApplyPhotoPrint(Bitmap, PhotoPrintFromParams(Step.Params))
  else if SameText(Step.Code, 'EXIFFRAME') then
  begin
    // margines|napis|czarna (frmExifFrameDlg); podpis z pliku, bez EXIF
    // krok pominiety; maski jak w mnuExifFrameClick
    if ExifCaptionFor(Bitmap, ExL1, ExL2) then
    begin
      ExifFrameFromParams(Step.Params, I, N, ExBlack);
      ExifFrameMargins(Bitmap.Width, Bitmap.Height, I, N,
        Ord(ExL1 <> '') + Ord(ExL2 <> ''), CnL, CnT, CnR, CnB);
      DoExifFrame(Bitmap, I, N, ExBlack, ExL1, ExL2);
      if Bitmap = FBitmap then
      begin
        PadMasks(CnL, CnT, CnR, CnB);
        FSelection.Clear;
      end;
    end;
  end
  else if SameText(Step.Code, 'RESIZECROP') then
  begin
    // szerokosc|wysokosc|naroznik (0 lewy gorny, 1 prawy gorny, 2 lewy
    // dolny, 3 prawy dolny - ImageResizeCrop); maski jak w mnuResizeCropClick
    if Length(P) < 3 then SetLength(P, 3);
    if Bitmap = FBitmap then
    begin
      ResizeCropWithAlpha(StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0));
      ProtResizeCrop(StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0));
      FSelection.Clear;
    end
    else
      ImageResizeCrop(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0));
  end
  else if SameText(Step.Code, 'ROTL') then
  begin
    DoRotateLeft(Bitmap);
    if Bitmap = FBitmap then
    begin
      ProtRotateLeft;
      AlphaRotateLeft;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'ROTR') then
  begin
    DoRotateRight(Bitmap);
    if Bitmap = FBitmap then
    begin
      ProtRotateRight;
      AlphaRotateRight;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'ROT180') then
  begin
    DoRotate180(Bitmap);
    if Bitmap = FBitmap then
    begin
      ProtRotate180;
      AlphaRotate180;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'STRAIGHTEN') then
  begin
    { Geometria idzie w trzech warstwach: obraz, maska ochronna, maska alfa.
      Wszystkie trzy musza dostac identyczne przeksztalcenie, bo render
      porownuje ich rozmiary i przy niezgodnosci cicho konczy rysowanie.
      Maski tylko dla FBitmap - BatchProcess podaje inna bitmape. }
    if Bitmap = FBitmap then
    begin
      StraightenWithAlpha(StrToFloatDef(P[0], 0, TFormatSettings.Invariant));
      ProtRotateAngle(StrToFloatDef(P[0], 0, TFormatSettings.Invariant));
      FSelection.Clear;
    end
    else
      RotateAndCrop(Bitmap, StrToFloatDef(P[0], 0, TFormatSettings.Invariant));
  end
  else if SameText(Step.Code, 'ROTATE') then
    // kat|rogi (0 = przyciecie, 1 = caly obraz); maski w ApplyRotate
    ApplyRotate(Bitmap, StrToFloatDef(P[0], 0, TFormatSettings.Invariant),
      StrToIntDef(P[1], 0) = 1, False)
  else if SameText(Step.Code, 'STEREOGRAM') then DoStereogram(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0), StrToIntDef(P[3], 0))
  else if SameText(Step.Code, 'CHARCOAL') then DoCharcoal(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'QUANTIZE') then DoQuantize(Bitmap, StrToIntDef(P[0], 0), StrToBoolDef(P[1], False))
  else if SameText(Step.Code, 'COMIC') then DoComic(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0),
    StrToIntDef(P[3], -1), StrToIntDef(P[4], 0))
  else if SameText(Step.Code, 'BOKEH') then DoBokeh(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0), StrToIntDef(P[3], 0), StrToIntDef(P[4], 0))
   else if SameText(Step.Code, 'ENGRAVING') then DoEngraving(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0))
  else if SameText(Step.Code, 'LINERASTER') then DoLineRaster(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0), StrToIntDef(P[3], 0))
  else if SameText(Step.Code, 'CROSSHATCH') then DoCrosshatch(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0))
  else if SameText(Step.Code, 'RASTERKRZ') then DoRasterKrzyzowy(Bitmap, StrToIntDef(P[0], 8), StrToIntDef(P[1], 4), StrToIntDef(P[2], 45), StrToIntDef(P[3], 135))
  else if SameText(Step.Code, 'RASTERKRZ2') then DoCrossRaster(Bitmap, StrToIntDef(P[0], 8), StrToIntDef(P[1], 8), StrToIntDef(P[2], 45), StrToIntDef(P[3], 135))
  else if SameText(Step.Code, 'RASTERPUNKT') then DoRasterPunktowy(Bitmap, StrToIntDef(P[0], 8), StrToIntDef(P[1], 45), StrToIntDef(P[2], 70), StrToIntDef(P[3], 100), StrToIntDef(P[4], 10))
  else if SameText(Step.Code, 'RASTERPUNKT2') then DoDotRaster(Bitmap, StrToIntDef(P[0], 8), StrToIntDef(P[1], 45), StrToIntDef(P[2], 100), StrToIntDef(P[3], 100), StrToIntDef(P[4], 10))
  else if SameText(Step.Code, 'POISSON') then DoPoissonStipple(Bitmap, StrToIntDef(P[0], 4), StrToIntDef(P[1], 100))
  else if SameText(Step.Code, 'POISSON2') then DoPoissonDots(Bitmap, StrToIntDef(P[0], 2), StrToIntDef(P[1], 100))
  else if SameText(Step.Code, 'TSHIRT') then DoTshirt(Bitmap, StrToIntDef(P[0], 2), P[1] = '1', StrToIntDef(P[2], 4), StrToIntDef(P[3], 0), cScreenSetupAuto, Copy(P, 4, MaxInt))   // od P[4]: farby wybrane recznie
  // od 2.1: P[4..6] = kat sita x 10|lpi|kartka, od P[7] farby
  else if SameText(Step.Code, 'TSHIRT2') then DoTshirt(Bitmap, StrToIntDef(P[0], 2), P[1] = '1', StrToIntDef(P[2], 4), StrToIntDef(P[3], 0),
    ScreenSetupFromParams(P, 4), Copy(P, 7, MaxInt))
  else if SameText(Step.Code, 'HALFTONE') then DoHalftone(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'STIPPLE') then DoStipple(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'DICE') then DoDice(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'DICEIMG') then
  begin
    DoDiceImageFromStr(Bitmap, Step.Params);
    // mm|cm|jedynki zmienia wymiary (mnuImageFromDiceClick); makro sprzed
    // 2.0 z sama komorka - nie
    if (Length(P) >= 3) and (Bitmap = FBitmap) then
    begin
      ProtResize(Bitmap.Width, Bitmap.Height);
      AlphaResize(Bitmap.Width, Bitmap.Height);
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'RASTRCMYK') then DoRastrCmyk(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0))
  else if SameText(Step.Code, 'COLORIZE') then DoTint(Bitmap, TColor(StrToIntDef(P[0], 0)), StrToIntDef(P[1], 0))
  else if SameText(Step.Code, 'EMERGO') then
  begin
    if Length(P) > 1 then
      DoEmergo(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100))
    else
      DoEmergo(Bitmap, StrToIntDef(P[0], 0));
  end
  else if SameText(Step.Code, 'DEHAZE') then DoUsunMgle(Bitmap, StrToIntDef(P[0], 100),
    (Length(P) > 1) and (P[1] = '1'))   // sila|ochrona jasnego nieba
  else if SameText(Step.Code, 'DENOISE') then
  begin
    if Length(P) < 5 then SetLength(P, 5);
    DoDenoiseValues(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0),
      StrToIntDef(P[2], 0), StrToIntDef(P[3], 0), P[4] = '1');
  end
  else if SameText(Step.Code, 'GRADFILTER') then
  begin
    if Length(P) < 7 then SetLength(P, 7);
    DoGradFilter(Bitmap, StrToIntDef(P[0], 50), StrToIntDef(P[1], 50), StrToIntDef(P[2], 0),
      StrToIntDef(P[3], 50) / 100.0, StrToIntDef(P[4], 50) / 100.0,
      TColor(StrToIntDef(P[5], -1)), TColor(StrToIntDef(P[6], -1)));
  end
  else if SameText(Step.Code, 'OLDPRINT') then
  begin
    if Length(P) < 3 then SetLength(P, 3);
    DoPrintRestore(Bitmap, StrToIntDef(P[0], 100), StrToIntDef(P[1], 0), StrToIntDef(P[2], 100));
  end
  else if SameText(Step.Code, 'WHITEBAL') then DoWhiteBalance(Bitmap, StrToIntDef(P[0], 100), StrToIntDef(P[1], 100), StrToIntDef(P[2], 100), StrToIntDef(P[3], 0), StrToIntDef(P[4], 0))
  else if SameText(Step.Code, 'HSB') then DoHSB(Bitmap, StrToIntDef(P[0], 100), StrToIntDef(P[1], 100), StrToIntDef(P[2], 100))
  else if SameText(Step.Code, 'SELCOLOUR') then DoSelectiveColour(Bitmap, SelColourFromParams(Step.Params))
  else if SameText(Step.Code, 'CURVES') then DoCurves(Bitmap, CurvesFromParams(Step.Params))
  else if SameText(Step.Code, 'GRAYMIX') then DoGrayMix(Bitmap, GrayMixFromParams(Step.Params))
  else if SameText(Step.Code, 'COLORKEY') then DoColorKey(Bitmap, ColorKeyFromParams(Step.Params))
  else if SameText(Step.Code, 'STARFILTER') then DoStarFilter(Bitmap, StarFromParams(Step.Params))
  else if SameText(Step.Code, 'ASCIIART') then DoAsciiArt(Bitmap, AsciiFromParams(Step.Params))
  else if SameText(Step.Code, 'SPOTLIGHT') then DoSpotlight(Bitmap, StrToIntDef(P[7], 50), StrToIntDef(P[8], 50), StrToIntDef(P[0], 100), StrToIntDef(P[1], 50), StrToIntDef(P[2], 80), StrToIntDef(P[3], 75), StrToIntDef(P[11], 40), StrToIntDef(P[4], 60), StrToIntDef(P[5], 90), StrToIntDef(P[6], 0), TColor(StrToIntDef(P[9], $FFFFFF)), TColor(StrToIntDef(P[10], $FFFFFF)))
  else if SameText(Step.Code, 'CLARITY') then DoClarity(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 30))
  else if SameText(Step.Code, 'RADIALBLUR') then DoRadialBlur(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 30), StrToIntDef(P[2], 50), StrToIntDef(P[3], 50))
  else if SameText(Step.Code, 'MOTIONBLUR') then DoMotionBlur(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 30))
  else if SameText(Step.Code, 'WIND') then DoWind(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 40), StrToIntDef(P[2], 50))
  else if SameText(Step.Code, 'MOSAIC') then DoMosaic(Bitmap, StrToIntDef(P[0], 30), StrToIntDef(P[1], 60), StrToIntDef(P[2], 30), StrToIntDef(P[3], 85))
  else if SameText(Step.Code, 'SHADHIGH') then DoShadowHigh(Bitmap, ShadHighFromParams(Step.Params))
  else if SameText(Step.Code, 'CHROMAB') then
  begin
    // poziom|RRGGBB,RRGGBB,... (frmChromaAberDlg)
    ChromaFromParams(Step.Params, ChromaLevel, ChromaCols);
    DoChromaAber(Bitmap, ChromaLevel, ChromaCols);
  end
  else if SameText(Step.Code, 'COLORBAL') then
  begin
    ColorBalFromParams(Step.Params, ColBal, ColBalKeep);
    DoColorBalance(Bitmap, ColBal, ColBalKeep);
  end
  else if SameText(Step.Code, 'AUTOTONE') then DoAutoTone(Bitmap, StepAlpha(Bitmap),
    P[0] <> '1')   // bez parametru = makro sprzed 2.1
  else if SameText(Step.Code, 'AUTOCONTRAST') then DoAutoContrast(Bitmap, StepAlpha(Bitmap))
  else if SameText(Step.Code, 'AUTOCOLOR') then DoAutoColor(Bitmap, StepAlpha(Bitmap),
    P[0] <> '1')
  else if SameText(Step.Code, 'AUTOBRIGHT') then DoAutoBrightness(Bitmap, StepAlpha(Bitmap),
    P[0] <> '1')   // bez parametru = makro sprzed 2.1
  else if SameText(Step.Code, 'VIVID') then DoHDR1(Bitmap, StrToIntDef(P[0], 60), StrToIntDef(P[1], 50), StrToIntDef(P[2], 40), StrToIntDef(P[3], 2))
  else if SameText(Step.Code, 'ENHANCE') then DoWzmocnienie(Bitmap, StrToIntDef(P[0], 60), StrToIntDef(P[1], 50))
  else if SameText(Step.Code, 'OUTLINE') then DoObrys(Bitmap, StrToIntDef(P[0], 30))
  else if SameText(Step.Code, 'GLITCH') then DoGlitchValues(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0), StrToIntDef(P[3], 0), StrToIntDef(P[4], 0), StrToIntDef(P[5], 0))
  else if SameText(Step.Code, 'CMYKMISREG') then DoCmykMisreg(Bitmap, StrToIntDef(P[0], 50), StrToIntDef(P[1], 50), StrToIntDef(P[2], 50), Bitmap.Width, Bitmap.Height)
  else if SameText(Step.Code, 'MIMEOGRAPH') then DoStencil(Bitmap, StrToIntDef(P[0], 3), StrToIntDef(P[1], 3), StrToIntDef(P[2], 128), TColor(StrToIntDef(P[3], 0)), StrToIntDef(P[4], 0))
  else if SameText(Step.Code, 'C64') then
  begin
    // paleta|roztrzasanie|ekran komputera (od 2.1; brak = sama paleta)
    if (Length(P) > 2) and (P[2] = '1') then
      ApplyC64Screen(Bitmap, Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0))
    else
      ApplyC64(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0));
  end
  else if SameText(Step.Code, 'ZXSPECTRUM') then
  begin
    if (Length(P) > 1) and (P[1] = '1') then
      ApplyZXScreen(Bitmap, Bitmap, P[0] <> '0')
    else
      ApplyZXSpectrum(Bitmap, P[0] <> '0');
  end
  else if SameText(Step.Code, 'MACINTOSH') then
  begin
    // paleta|roztrzasanie|ekran (brak = wylaczony)
    N := 0;
    if Length(P) > 2 then N := StrToIntDef(P[2], 0);
    ApplyMacintoshScreen(Bitmap, Bitmap, StrToIntDef(P[0], 0), P[1] <> '0', N);
  end
  // ostatnia wartosc = ekran (od 2.1; brak = wylaczony)
  else if SameText(Step.Code, 'GAMEBOY') then
    ApplyGameBoyScreen(Bitmap, Bitmap, StrToIntDef(P[0], 0), P[1] <> '0',
      (Length(P) > 2) and (P[2] = '1'))
  else if SameText(Step.Code, 'NES') then
    ApplyNESScreen(Bitmap, Bitmap, P[0] <> '0', (Length(P) > 1) and (P[1] = '1'))
  // dawne listy wyboru: wzory z wersji 1.3 i 1.4 (uDistortOld)
  else if SameText(Step.Code, 'BARREL') then ApplyOldBarrel(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'ARC') then ApplyOldArc(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'SWIRL') then ApplyOldSwirl(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'POLAR') and IsOldPolar(Step.Params, N) then ApplyOldPolar(Bitmap, N)
  else if SameText(Step.Code, 'WATERRIPPLE') and IsOldRipple(Step.Params) then
    ApplyOldRipple(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100), StrToIntDef(P[2], 100))
  else if SameText(Step.Code, 'LENSDIST') then ApplyLensDistort(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'ARC2') then ApplyArcFit(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'SWIRL2') then ApplySwirlEx(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 100))
  else if SameText(Step.Code, 'FISHEYE') then ApplyFisheye(Bitmap, StrToIntDef(P[0], 0), P[1] = '1')
  else if SameText(Step.Code, 'POLAR') then ApplyPolar(Bitmap, StrToIntDef(P[0], 180), StrToIntDef(P[1], 100),
    StrToIntDef(P[2], 0), StrToIntDef(P[3], 0), P[4] = '1')
  else if SameText(Step.Code, 'WATERRIPPLE') then ApplyWaterRipple(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 30))
  else if SameText(Step.Code, 'DUOTONE') then DoDuotone(Bitmap, TColor(StrToIntDef(P[0], 0)), TColor(StrToIntDef(P[1], 0)))
  else if SameText(Step.Code, 'TRITONE') then DoTritone(Bitmap, TColor(StrToIntDef(P[0], 0)), TColor(StrToIntDef(P[1], 0)), TColor(StrToIntDef(P[2], 0)))
  else if SameText(Step.Code, 'QUADTONE') then DoQuadTone(Bitmap, TColor(StrToIntDef(P[0], 0)), TColor(StrToIntDef(P[1], 0)), TColor(StrToIntDef(P[2], 0)), TColor(StrToIntDef(P[3], 0)))
  else if SameText(Step.Code, 'RISO1') or SameText(Step.Code, 'RISO2') or
    SameText(Step.Code, 'RISO4') then
  begin
    // numer palety|odwrotna kolejnosc farb (od 2.1, brak = nie)|kat sita x 10|
    // lpi|kartka (od 2.1, brak = 45 st., sito automatyczne);
    // numer palety: CMYK albo para farb (uRiso.RisoPairIndex, od 2.1.1);
    // zly numer - krok pominiety; RISO4 = Sitodruk
    // wielobarwny wedlug kolorow (2026-12-07)
    N := -1;
    if Length(P) > 0 then N := StrToIntDef(P[0], -1);
    if RisoPaletteValid(N) then
      DoRiso(Bitmap, StrToIntDef(Copy(Step.Code, 5, 1), 4), GetRisoPalette(N),
        (Length(P) > 1) and (P[1] = '1'), ScreenSetupFromParams(P, 2));
  end
  else if SameText(Step.Code, 'RISO3') then
  begin
    // liczba warstw|kolor 1|...|kolor N (TColor); poza 2-5 lub brak kolorow
    // - krok pominiety
    N := -1;
    if Length(P) > 0 then N := StrToIntDef(P[0], -1);
    if (N >= 2) and (N <= 5) and (Length(P) > N) then
    begin
      SetLength(Layers, N);
      for I := 0 to N - 1 do
      begin
        C := StrToIntDef(P[I + 1], 0);
        Layers[I].R := Byte(C and $FF);
        Layers[I].G := Byte((C shr 8) and $FF);
        Layers[I].B := Byte((C shr 16) and $FF);
      end;
      DoRisoV3(Bitmap, Layers);
    end;
  end
  else if SameText(Step.Code, 'DUPLICATOR') then
  begin
    // zapis: uDuplicator.DupSettingsToStr; bledny zapis - krok pominiety
    if DupSettingsFromStr(Step.Params, DupS) then
      DoDuplicator(Bitmap, DupS);
  end
  else if SameText(Step.Code, 'SCREENPRINT') then DoScreenPrint(Bitmap, TColor(StrToIntDef(P[0], 0)), TColor(StrToIntDef(P[1], 0)), StrToIntDef(P[2], 0),
    ScreenSetupFromParams(P, 3))   // od 2.1: P[3..5] = kat sita x 10|lpi|kartka
  else if SameText(Step.Code, 'MAKIETA') then DoMakieta(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0), StrToIntDef(P[3], 0))
  else if SameText(Step.Code, 'LINOCUT') then DoLinocut(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'WATERMARK') then
  begin
    // logo zniknelo w trakcie serii: blad zdjecia, nie zapis bez znaku (jak LUT3D)
    if not DoWatermarkFromStr(Bitmap, Step.Params) and MacroStepNeedsFile(Step) then
      raise Exception.Create(T('The logo file could not be loaded.'));
  end
  else if SameText(Step.Code, 'LUT3D') then
  begin
    // plik zniknal w trakcie serii: wyjatek = zdjecie liczone jako blad,
    // nie zapisane bez zmiany kolorow
    if not DoLutFromStr(Bitmap, Step.Params, LutErr) then
      raise Exception.Create(LutErr);
  end
  else if SameText(Step.Code, 'PHOTOLOOK') then
    // jasnosc|nasycenie|barwa i pomiar wzorca (uPhotoLook), bez pliku z dysku
    DoPhotoLookFromStr(Bitmap, Step.Params)
  else if SameText(Step.Code, 'LINOCUT2') then DoLinocut2(Bitmap, StrToIntDef(P[0], cLinocutThresholdDefault), StrToIntDef(P[1], cLinocutSimplifyDefault), StrToIntDef(P[2], cLinocutMinAreaDefault))
  else if SameText(Step.Code, 'AGONY') then ApplyAmigaGradientAgony(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), StrToIntDef(P[2], 0))
  else if SameText(Step.Code, 'AMIGAGRADIENT') then ApplyAmigaGradient(Bitmap, StrToIntDef(P[0], 0))
  else if SameText(Step.Code, 'AMIGABG') then
  begin
    ApplyAmigaBackground(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0), TColor(StrToIntDef(P[2], 0)));
    { Zmiana rozmiaru bez geometrii dla masek: obie odtwarzane jako puste,
      jak w mnuAmigaBGClick. Tylko dla FBitmap - BatchProcess podaje
      inna bitmape, a maski naleza do obrazu otwartego w edytorze. }
    if Bitmap = FBitmap then
    begin
      ResetAlphaMask;
      ResetProtMask;
      FSelection.Clear;
    end;
  end
  else if SameText(Step.Code, 'AMIGABGS') then
  begin
    ApplyAmigaBackgroundStretch(Bitmap, StrToIntDef(P[0], 0), StrToIntDef(P[1], 0));
    if Bitmap = FBitmap then
    begin
      ResetAlphaMask;
      ResetProtMask;
      FSelection.Clear;
    end;
  end
  else
    Exit('');
  Result := MacroStepLabel(Step.Code);
  // Komiks z nazwa stylu jak przy efekcie recznym (pasek stanu, Cofnij)
  if SameText(Step.Code, 'COMIC') then
    Result := Result + LabelColon + ComicStyleName(StrToIntDef(P[0], 0));
end;

{ ========================================================================= }
{  Zniekształcenia }
{ ========================================================================= }

procedure TfrmMain.mnuBarrelClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowLensDistortDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Barrel distortion'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuArcClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowArcDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Arc distortion'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuSwirlClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowSwirlDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Swirl'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuWaterRippleClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowWaterRippleDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Water ripple'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuFisheyeClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowFisheyeDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Fisheye'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuPolarClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowPolarDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Polar distortion'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

{ ========================================================================= }
{  Amigowe }
{ ========================================================================= }

// Wspolny przebieg palet i trybow HAM: okno (roztrzasanie, ekran komputera),
// wynik na calym zdjeciu, poza zaznaczeniem przywrocony oryginal. Parametry
// kroku makra: roztrzasanie|ekran, a bez roztrzasania sam ekran.
procedure TfrmMain.RunAmigaEffect(const Title, OpName, Code: string);
var
  SW: TStopwatch;
  Backup: TBitmap;
  UseDither: Boolean;
  ScreenNo: Integer;
begin
  if FBitmap.Width = 0 then Exit;
  if not ShowPaletteDlg(Title, FBitmap, AmigaEffectProc(Code),
    AmigaHasDither(Code), UseDither, ScreenNo) then Exit;
  SW := TStopwatch.StartNew;
  Backup := nil;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  DoAmigaEffect(FBitmap, Code, UseDither, ScreenNo);
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  gMacroPending.Code := Code;
  gMacroPending.Params := IntToStr(ScreenNo);
  if AmigaHasDither(Code) then
    gMacroPending.Params := IntToStr(Ord(UseDither)) + '|' + gMacroPending.Params;
  FinishEffect(OpName, SW.Elapsed.TotalSeconds);
end;

procedure TfrmMain.mnuWB1Click(Sender: TObject);
begin
  RunAmigaEffect(T('Workbench 1.x palette (OCS)'), T('Workbench 1.x palette (OCS)'), 'WB1');
end;

procedure TfrmMain.mnuWB2Click(Sender: TObject);
begin
  RunAmigaEffect(T('Workbench 2.x/3.x palette'), T('Workbench 2.x/3.x palette'), 'WB2');
end;

procedure TfrmMain.mnuOCS32Click(Sender: TObject);
begin
  RunAmigaEffect(T('OCS 32-colour palette'), T('OCS 32-colour palette'), 'OCS32');
end;

procedure TfrmMain.mnuEHBClick(Sender: TObject);
begin
  RunAmigaEffect(T('EHB 64-colour palette'), T('EHB 64-colour palette'), 'EHB64');
end;

procedure TfrmMain.mnuAGA256Click(Sender: TObject);
begin
  RunAmigaEffect(T('AGA 256-colour palette'), T('AGA 256-colour palette'), 'AGA256');
end;

procedure TfrmMain.mnuWB256Click(Sender: TObject);
begin
  RunAmigaEffect(T('Workbench 256-colour palette'), T('Workbench 256-colour palette'), 'WB256');
end;

procedure TfrmMain.mnuMagicWBClick(Sender: TObject);
begin
  RunAmigaEffect(T('MagicWB 8-colour palette'), T('MagicWB palette (8 colours)'), 'MAGICWB');
end;

procedure TfrmMain.mnuHAM6Click(Sender: TObject);
begin
  RunAmigaEffect(T('HAM6 - 16 colours + Hold-Modify'), T('HAM6 - 16 colours + Hold-Modify'), 'HAM6');
end;

procedure TfrmMain.mnuHAM8Click(Sender: TObject);
begin
  RunAmigaEffect(T('HAM8 - 64 colours + Hold-Modify'), T('HAM8 - 64 colours + Hold-Modify'), 'HAM8');
end;

procedure TfrmMain.mnuAmigaGradientClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowAmigaGradientDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Copper'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuAmigaGradientAgonyClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowAgonyDlg(B, Elapsed); end, True) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Agony (gradient)'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuAmigaBGClick(Sender: TObject);
var
  Elapsed: Double;
begin
  if FBitmap.Width = 0 then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  if ShowAmigaBGDlg(FBitmap, Elapsed) then
  begin
    ResetAlphaMask;
    ResetProtMask;
    FSelection.Clear;
    UpdateZoomFit; FinishEffect(T('Amiga background'), Elapsed);
  end;
end;

procedure TfrmMain.mnuAmigaBGSClick(Sender: TObject);
var
  Elapsed: Double;
begin
  if FBitmap.Width = 0 then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  if ShowAmigaBGSDlg(FBitmap, Elapsed) then
  begin
    ResetAlphaMask;
    ResetProtMask;
    FSelection.Clear;
    UpdateZoomFit; FinishEffect(T('Amiga background (stretched, MagicWB)'), Elapsed);
  end;
end;

{ ========================================================================= }
{  Inne retrokomputery }
{ ========================================================================= }

procedure TfrmMain.mnuC64Click(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowC64Dlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('C64 — Pepto / Colodore'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuZXSpectrumClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowZXSpectrumDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('ZX Spectrum'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuMacintoshClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowMacintoshDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Macintosh'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuGameBoyClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowGameBoyDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Game Boy — DMG / Pocket'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

procedure TfrmMain.mnuNESClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if RunOnSelectionCrop(function(B: TBitmap): Boolean
    begin Result := ShowNESDlg(B, Elapsed); end) then
  begin
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('NES (Nestopia)'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

{ ========================================================================= }
{  Ustawienia }
{ ========================================================================= }

procedure TfrmMain.mnuSettingsLangClick(Sender: TObject);
var
  Lang: TLanguage;
begin
  Lang := CurrentLanguage;
  if ShowLanguageDlg(Lang) then
  begin
    SetLanguage(Lang);
    Prefs.Language := Ord(Lang);
    SavePrefs;
    // Pasek stanu nie jest tlumaczony przez TranslateForm: nazwa ostatniej
    // operacji zostawala w poprzednim jezyku (2026-12-19, „Przywroc oryginal”
    // w interfejsie angielskim). Czyscimy ja i przepisujemy pozostale pola.
    SetOperationInfo('', 0);
    UpdateStatusBar;
  end;
end;

procedure TfrmMain.mnuSettingsQualityClick(Sender: TObject);
begin
  ShowQualityDlg;
end;

procedure TfrmMain.InterfacePreview(AColor: TColor; AFontSize: Integer);
begin
  Self.Color := AColor;
  ScrollBox.Color := AColor;
  StatusBar.UseSystemFont := False;
  StatusBar.Font.Size := Application.DefaultFont.Size - Prefs.UIFontSize + AFontSize;
  FitStatusBarHeight;
end;

procedure TfrmMain.mnuSettingsInterfaceClick(Sender: TObject);
var
  NewBG: TColor;
  NewRemember: Boolean;
  NewFontSize, NewRecentCount: Integer;
  NewTheme: string;
  NewBrushCursorMode: Integer;
  NewBrushCrosshairCenter: Boolean;
  NewLoadICC, NewAskFixExt, NewSingleWindow: Boolean;
  OldBG: TColor;
  OldFontSize: Integer;
  OldTheme: string;
begin
  OldBG := Prefs.CanvasBG;
  OldFontSize := Prefs.UIFontSize;
  OldTheme := Prefs.ThemeName;

  NewBG := Prefs.CanvasBG;
  NewRemember := Prefs.RememberWin;
  NewFontSize := Prefs.UIFontSize;
  NewRecentCount := Prefs.RecentFilesCount;
  NewTheme := Prefs.ThemeName;
  NewBrushCursorMode := Prefs.BrushCursorMode;
  NewBrushCrosshairCenter := Prefs.BrushCrosshairCenter;
  NewLoadICC := Prefs.LoadICCProfile;
  NewAskFixExt := Prefs.AskFixExt;
  NewSingleWindow := Prefs.SingleWindow;

  if ShowInterfaceDlg(NewBG, NewRemember, NewFontSize, NewRecentCount,
    NewTheme, NewBrushCursorMode, NewBrushCrosshairCenter, NewLoadICC,
    NewAskFixExt, NewSingleWindow, InterfacePreview) then
  begin
    Prefs.CanvasBG := NewBG;
    Prefs.RememberWin := NewRemember;
    Prefs.UIFontSize := NewFontSize;
    Prefs.RecentFilesCount := NewRecentCount;
    Prefs.ThemeName := NewTheme;
    Prefs.BrushCursorMode := NewBrushCursorMode;
    Prefs.BrushCrosshairCenter := NewBrushCrosshairCenter;
    // dotyczy nastepnego otwarcia pliku; otwarty obraz zostaje bez zmian
    Prefs.LoadICCProfile := NewLoadICC;
    Prefs.AskFixExt := NewAskFixExt;
    Prefs.SingleWindow := NewSingleWindow;
    SavePrefs;

    Self.Color := Prefs.CanvasBG;
    ScrollBox.Color := Prefs.CanvasBG;
    Application.DefaultFont.Size := Application.DefaultFont.Size - OldFontSize + NewFontSize;
    Screen.MenuFont.Size := Screen.MenuFont.Size - OldFontSize + NewFontSize;
    // komunikaty i pytania VCL (MessageDlg, InputQuery) - jak w Fotografista.dpr
    Screen.MessageFont.Size := Application.DefaultFont.Size;
    Self.Menu := nil;
    Self.Menu := MainMenu;
    ApplyCanvasGap;
    StatusBar.UseSystemFont := False;
    StatusBar.Font.Size := Application.DefaultFont.Size;
    FitStatusBarHeight;
    RebuildRecentMenu(mnuFile, mnuFileSepRecent, HandleRecentFileClick);
    TStyleManager.TrySetStyle(ResolveThemeName(Prefs.ThemeName));
    RecolorThemeLabels;
    UpdateMenuBarDraw;
    case FActiveToolKind of
      tkBrush, tkEraser, tkProtect, tkObjectRemove, tkShadowRemove, tkEffect:
        FActiveTool.Activate;
    end;
  end
  else
  begin
    Self.Color := OldBG;
    ScrollBox.Color := OldBG;
    StatusBar.UseSystemFont := False;
    StatusBar.Font.Size := Application.DefaultFont.Size;
    FitStatusBarHeight;
    TStyleManager.TrySetStyle(ResolveThemeName(OldTheme));
    RecolorThemeLabels;
    UpdateMenuBarDraw;
  end;
end;

procedure TfrmMain.mnuSettingsPerformanceClick(Sender: TObject);
begin
  if ShowPerformanceDlg then
  begin
    // mniejszy limit od razu usuwa najstarsze kroki - odswiezyc pole i menu
    UndoSetLimit(Prefs.UndoLimit);
    UpdateUndoStatus;
    UpdateMenuState;
  end;
end;

{ ========================================================================= }
{  Pomoc }
{ ========================================================================= }

procedure TfrmMain.mnuLauncherClick(Sender: TObject);
begin
  if FLauncherDlg = nil then
    FLauncherDlg := TLauncherDlg.Create(Self);
  if FLauncherDlg.Visible then
    FLauncherDlg.Hide
  else
  begin
    FLauncherDlg.Show;
    FLauncherDlg.BringToFront;
  end;
end;

// Pomoc -> Retusz i klawisz R: panel z lista wszystkich narzedzi. Otwarte okno
// jednej funkcji zamienia sie w panel, otwarty panel sie chowa.
procedure TfrmMain.mnuToolsPanelClick(Sender: TObject);
begin
  if (FToolsDlg <> nil) and FToolsDlg.Visible and not FToolsDlg.SingleTool then
  begin
    ActivateTool(tkSelection);
    FToolsDlg.Hide;
  end
  else if HasPicture then
    ShowRetouchTool(False);
end;

// ASingle: okno jednej funkcji z menu Retusz (nazwa w tytule, bez listy
// narzedzi). Narzedzie ustawia wczesniej wywolujacy.
procedure TfrmMain.ShowRetouchTool(ASingle: Boolean = True);
begin
  if FToolsDlg = nil then
    FToolsDlg := TToolsDlg.Create(Self);
  FToolsDlg.SingleTool := ASingle;
  if FToolsDlg.Visible then
    FToolsDlg.SelectFromState
  else
    FToolsDlg.Show;   // FormShow czyta narzedzie ze stanu frmMain
  FToolsDlg.BringToFront;
end;

// Pedzle i pozostale narzedzia z menu Retusz. Pedzle z para opcji (rozjasnij /
// przyciemnij itp.) zachowuja ostatnio wybrana.
procedure TfrmMain.mnuRetouchToolClick(Sender: TObject);
begin
  if Sender = mnuEraser then
    ActivateTool(tkEraser)
  else if Sender = mnuBucket then
    ActivateTool(tkBucket)
  else if Sender = mnuProtectBrush then
    ActivateTool(tkProtect)
  else if Sender = mnuEffectBrush then
    ActivateTool(tkEffect)
  else
  begin
    ActivateTool(tkBrush);
    if Sender = mnuPaintBrush then
      SetRetouchBrushMode(bmPaint)
    else if Sender = mnuReplaceBrush then
      SetRetouchBrushMode(bmColorReplace)
    else if Sender = mnuBrightBrush then
    begin
      if not (FBrushMode in [bmDodge, bmBurn]) then
        SetRetouchBrushMode(bmDodge);
    end
    else if Sender = mnuFocusBrush then
    begin
      if not (FBrushMode in [bmSharpen, bmBlur]) then
        SetRetouchBrushMode(bmSharpen);
    end
    else if Sender = mnuSatBrush then
    begin
      if not (FBrushMode in [bmSaturate, bmDesaturate]) then
        SetRetouchBrushMode(bmSaturate);
    end
    else if Sender = mnuTempBrush then
    begin
      if not (FBrushMode in [bmWarm, bmCool]) then
        SetRetouchBrushMode(bmWarm);
    end;
  end;
  ShowRetouchTool;
end;

procedure TfrmMain.mnuBlemishRemovalClick(Sender: TObject);
begin
  ActivateTool(tkBrush);
  SetRetouchBrushMode(bmHeal);
  ShowRetouchTool;
end;

procedure TfrmMain.mnuObjectRemovalClick(Sender: TObject);
begin
  ActivateTool(tkObjectRemove);
  ShowRetouchTool;
end;

procedure TfrmMain.mnuShadowRemovalClick(Sender: TObject);
begin
  ActivateTool(tkShadowRemove);
  ShowRetouchTool;
end;

procedure TfrmMain.mnuCloneBrushClick(Sender: TObject);
begin
  ActivateTool(tkBrush);
  SetRetouchBrushMode(bmClone);
  ShowRetouchTool;
end;

procedure TfrmMain.mnuSelPanelClick(Sender: TObject);
begin
  if HasPicture then
    TSelDlg.ShowSelection;
end;

procedure TfrmMain.mnuRemoveBackgroundClick(Sender: TObject);
var
  Corner, Tolerance, SampleDist: Integer;
  SW: TStopwatch;
  Elapsed: Double;
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if (FAlphaMask = nil) or (FAlphaMask.Width <> FBitmap.Width) or
     (FAlphaMask.Height <> FBitmap.Height) then
    EnsureAlphaMask;
  if not ShowUsunTloDlg(FBitmap, FAlphaMask, Corner, Tolerance, SampleDist) then Exit;
  SW := TStopwatch.StartNew;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  ApplyRemoveBackground(FBitmap, FAlphaMask, Corner, Tolerance, SampleDist, FAlphaDirtyRect);
  Elapsed := SW.Elapsed.TotalSeconds;
  FinishEffect(T('Background removal'), Elapsed);
  {$IFDEF DEBUG}
  if FWalkTime then Exit;   // pomiar czasu: bez okna gumki
  {$ENDIF}
  // Od razu gumka: doczyszczenie resztek tla albo przywrocenie kawalka
  // postaci. Rowniez Retusz > Gumka; w panelu Retusz (R) gumki nie ma.
  FPanelErase := True;
  ActivateTool(tkEraser);
  ShowRetouchTool;
end;

// Bez okna: dziala na zaznaczeniu, kazde oko to osobne cofanie.
procedure TfrmMain.mnuRemoveRedEyeClick(Sender: TObject);
var
  SW: TStopwatch;
  Elapsed: Double;
  Backup: TBitmap;
  Rects: TArray<TRect>;
  I, J, Gap: Integer;
  Merged, Done: Boolean;
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if not FSelection.IsValid then
  begin
    // polecenie celowo nie jest wyszarzone: komunikat mowi, co zaznaczyc
    MessageDlg(T('Select one eye or both eyes first. The program will find the red pupils itself.'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  Backup := nil;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  SW := TStopwatch.StartNew;
  UndoPush(FBitmap);
  Done := False;
  if FSelection.HasRegion then
  begin
    Rects := FSelection.ExtractComponentRects;
    // Plamki do 3 px ApplyRedEye i tak pomija; bez nich laczenie nie trwa
    // dlugo przy tysiacach drobin z Zaznacz kolor.
    J := 0;
    for I := 0 to High(Rects) do
      if (Rects[I].Right - Rects[I].Left >= 3) and
         (Rects[I].Bottom - Rects[I].Top >= 3) then
      begin
        Rects[J] := Rects[I];
        Inc(J);
      end;
    SetLength(Rects, J);
    if J = 0 then
      Rects := [FSelection.ClampedRect(FBitmap.Width, FBitmap.Height)];
    // bliskie plamki (odblask w zrenicy) razem, dwoje oczu osobno
    repeat
      Merged := False;
      for I := 0 to High(Rects) do
      begin
        if Rects[I].Right < Rects[I].Left then Continue;
        for J := I + 1 to High(Rects) do
        begin
          if Rects[J].Right < Rects[J].Left then Continue;
          Gap := Max(8, Min(Max(Rects[I].Width, Rects[I].Height),
                            Max(Rects[J].Width, Rects[J].Height)));
          if (Rects[J].Left < Rects[I].Right + Gap) and
             (Rects[J].Right > Rects[I].Left - Gap) and
             (Rects[J].Top < Rects[I].Bottom + Gap) and
             (Rects[J].Bottom > Rects[I].Top - Gap) then
          begin
            Rects[I] := Rect(Min(Rects[I].Left, Rects[J].Left),
              Min(Rects[I].Top, Rects[J].Top),
              Max(Rects[I].Right, Rects[J].Right),
              Max(Rects[I].Bottom, Rects[J].Bottom));
            Rects[J] := Rect(0, 0, -1, -1);
            Merged := True;
          end;
        end;
      end;
    until not Merged;
    for I := 0 to High(Rects) do
      if (Rects[I].Right - Rects[I].Left >= 3) and
         (Rects[I].Bottom - Rects[I].Top >= 3) then
        if ApplyRedEye(FBitmap, Rects[I]) then
          Done := True;
  end
  else
    Done := ApplyRedEye(FBitmap, FSelection.ClampedRect(FBitmap.Width, FBitmap.Height));
  if not Done then
  begin
    // obraz bez zmian; stan wstepny Cofnij znika sam (UndoPush bez nazwy)
    Backup.Free;
    MessageDlg(T('No red pupil found. Select only the pupil, as tightly as possible.'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  Elapsed := SW.Elapsed.TotalSeconds;
  if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
  FinishEffect(T('Red eye removal'), Elapsed);
end;

// Znak wodny (2026-10-27): ostatnie ustawienia z preferencji, po OK zapisane
// z powrotem - kolejne zdjecie z serii dostaje ten sam znak.
procedure TfrmMain.mnuWatermarkClick(Sender: TObject);
var
  Elapsed: Double;
  Backup: TBitmap;
  P: TWatermarkParams;
begin
  Backup := nil;
  if FBitmap.Width = 0 then Exit;
  if Prefs.WatermarkParams <> '' then
    P := StrToWatermarkParams(Prefs.WatermarkParams)
  else
    P := DefaultWatermarkParams;
  if NeedEffectBackup then
  begin Backup := TBitmap.Create; Backup.Assign(FBitmap); end;
  UndoPush(FBitmap);
  if ShowWatermarkDlg(FBitmap, P, Elapsed) then
  begin
    Prefs.WatermarkParams := WatermarkParamsToStr(P);
    SavePrefs;
    if Backup <> nil then begin RestoreOutsideSelection(Backup); Backup.Free; end;
    FinishEffect(T('Watermark'), Elapsed);
  end
  else if Backup <> nil then Backup.Free;
end;

// Odzyskiwanie z uszkodzonych plikow (frmRecoverDlg, uPreviewRecovery). Obraz
// z okna otwiera sie jak wklejony: bez sciezki, wiec uszkodzonego pliku nie da
// sie nadpisac przez pomylke, a zamkniecie pyta o zapis.
procedure TfrmMain.mnuRecoverClick(Sender: TObject);
begin
  OpenRecovered('', True);
end;

// APath: plik, od ktorego okno zaczyna. AConfirm = False: o niezapisane zmiany
// pytanie padlo juz przed otwieraniem pliku.
procedure TfrmMain.OpenRecovered(const APath: string; AConfirm: Boolean);
var
  Item: TRecoveredPreview;
  FillPath: string;
  Bmp: TBitmap;
begin
  if not ShowRecoverDlg(Item, FillPath, APath) then Exit;
  if AConfirm and not ConfirmUnsavedChanges then Exit;
  if FillPath <> '' then
  begin
    LoadImage(FillPath, True, False, True);
    Exit;
  end;
  try
    Bmp := RecoveredToBitmap(Item);
  except
    on E: Exception do
    begin
      ShowLoadError(E);
      Exit;
    end;
  end;
  ApplyMaxResolution(Bmp);
  FBitmap.Free;
  FBitmap := Bmp;
  ResetAlphaMask;
  ResetProtMask;
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  FreeAndNil(FPasteOriginal);
  FPasteOriginal := TBitmap.Create;
  FPasteOriginal.Assign(FBitmap);
  FDirty := True;
  FModified := False;   // odzyskany obraz jest oryginalem (FPasteOriginal)
  FFilePath := '';
  FFragmentOf := '';
  SetImageDpi(96);
  SetLoadedICCState(icsNoProfile, True);
  UndoClear;
  ClearSources;
  FCropSelValid := False;
  ClearLastEffect;
  FSelection.Clear;
  FSelecting := False;
  UpdateCaption;
  UpdateZoomFit;
  UpdateStatusBar;
  UpdateMenuState;
  if Assigned(SelDlgInst) then
    SelDlgInst.SyncStatus;
end;

// Uzupelnione zdjecie w miejsce wlasnie otwartego uszkodzonego. Bez sciezki, jak
// w OpenRecovered; Cofnij wraca do szarej koncowki, a uzupelniona czesc zostaje
// zaznaczona, zeby dalo sie ja od razu poprawic.
procedure TfrmMain.UseFilledPhoto(AFilled, AMask: TBitmap);
begin
  if (AFilled.Width <> FBitmap.Width) or (AFilled.Height <> FBitmap.Height) then Exit;
  FreeAndNil(FPasteOriginal);
  FPasteOriginal := TBitmap.Create;
  FPasteOriginal.Assign(FBitmap);
  FFilePath := '';
  FFragmentOf := '';
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Fill in missing part'));
  FBitmap.Assign(AFilled);
  FRasterPreview := False;
  InvalidatePreviewCache;
  FDirty := True;
  FSelecting := False;
  FSelMode := 'new';
  if FActiveToolKind <> tkSelection then
    ActivateTool(tkSelection);
  FSelection.SetRegionFromMask(AMask);
  FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
  UpdateCaption;
  UpdateUndoStatus;
  UpdateStatusBar;
  UpdateMenuState;
  PaintBox.Invalidate;
  if Assigned(SelDlgInst) then
    SelDlgInst.SyncStatus;
end;

// Ukrywanie wiadomosci (2026-12-21, uHiddenMessage.pas): jedno okno do zapisu
// i odczytu. Zawsze caly obraz - odtwarzanie poza zaznaczeniem zniszczyloby
// rozsiane bity. Sam odczyt (Anuluj) nie zostawia stanu Cofnij.
procedure TfrmMain.mnuHideMessageClick(Sender: TObject);
var
  Elapsed: Double;
begin
  if FBitmap.Width = 0 then Exit;
  UndoPush(FBitmap);
  if ShowHiddenMessageDlg(FBitmap, Elapsed) then
    FinishEffect(T('Hidden message'), Elapsed);
end;

procedure TfrmMain.mnuProtShowClick(Sender: TObject);
begin
  FShowProtMask := not FShowProtMask;
  PaintBox.Invalidate;
end;

procedure TfrmMain.mnuProtClearClick(Sender: TObject);
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if (FProtMask <> nil) and (FProtCoverCount > 0) then
  begin
    UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Clear protection mask'));
    FProtMask.Canvas.Brush.Color := clBlack;
    FProtMask.Canvas.FillRect(Rect(0, 0, FProtMask.Width, FProtMask.Height));
    RecalcProtCoverCount;
    FDirty := True;
    UpdateCaption;
    UpdateUndoStatus;
    PaintBox.Invalidate;
  end;
end;

procedure TfrmMain.mnuProtFromSelClick(Sender: TObject);
var
  R: TRect;
  Y, X: Integer;
  MP: PByte;
  SelRow: TBytes;  // przynaleznosc wiersza do zaznaczenia (RowMask)
  HasAny: Boolean;
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if not FSelection.IsValid then Exit;
  R := FSelection.ClampedRect(FBitmap.Width, FBitmap.Height);
  if (R.Right < R.Left) or (R.Bottom < R.Top) then Exit;
  SetLength(SelRow, R.Right - R.Left + 1);
  // miekka maska w calosci ponizej progu 128: nie ma czego chronic - bez
  // pustego kroku w Cofnij, zaznaczenie zostaje
  HasAny := False;
  for Y := R.Top to R.Bottom do
  begin
    FSelection.RowMask(Y, R.Left, R.Right, @SelRow[0]);
    for X := 0 to High(SelRow) do
      if SelRow[X] <> 0 then
      begin
        HasAny := True;
        Break;
      end;
    if HasAny then Break;
  end;
  if not HasAny then Exit;
  // Tworzymy czysta maske tylko gdy brak lub zly rozmiar - inaczej dopisujemy
  // do istniejacej ochrony (EnsureProtMask kasuje cala maske).
  if (FProtMask = nil) or (FProtMask.Width <> FBitmap.Width) or
     (FProtMask.Height <> FBitmap.Height) then
    EnsureProtMask;
  if FProtMask = nil then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Protect selection'));
  for Y := R.Top to R.Bottom do
  begin
    MP := FProtMask.ScanLine[Y];
    FSelection.RowMask(Y, R.Left, R.Right, @SelRow[0]);
    for X := R.Left to R.Right do
      if SelRow[X - R.Left] <> 0 then
        MP[X] := 255;
  end;
  FSelection.Clear;
  RecalcProtCoverCount;
  FShowProtMask := True;
  FDirty := True;
  UpdateCaption;
  UpdateUndoStatus;
  PaintBox.Invalidate;
end;

procedure TfrmMain.mnuProtUnprotSelClick(Sender: TObject);
var
  R: TRect;
  Y, X: Integer;
  MP: PByte;
  SelRow: TBytes;  // przynaleznosc wiersza do zaznaczenia (RowMask)
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if (FProtMask = nil) or (FProtCoverCount = 0) then Exit;
  // bez zaznaczenia: cala maska wraca jako zaznaczenie (2026-10-24 - po Chron
  // zaznaczenia nie ma, wiec dotad przycisk nigdy nie byl aktywny)
  if not FSelection.IsValid then
  begin
    MaskToSelection;
    Exit;
  end;
  R := FSelection.ClampedRect(FBitmap.Width, FBitmap.Height);
  if (R.Right < R.Left) or (R.Bottom < R.Top) then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Unprotect'));
  SetLength(SelRow, R.Right - R.Left + 1);
  for Y := R.Top to R.Bottom do
  begin
    MP := FProtMask.ScanLine[Y];
    FSelection.RowMask(Y, R.Left, R.Right, @SelRow[0]);
    for X := R.Left to R.Right do
      if SelRow[X - R.Left] <> 0 then
        MP[X] := 0;
  end;
  FSelection.Clear;
  RecalcProtCoverCount;
  FDirty := True;
  UpdateCaption;
  UpdateUndoStatus;
  PaintBox.Invalidate;
end;

// Odwolaj ochrone bez zaznaczenia (2026-10-24): maska ochronna wraca jako
// zaznaczenie (region - klik w srodek przesuwa, uchwyty skaluja), a ochrona
// jest zdjeta. Ksztalt na liscie zostaje taki, jaki wybral uzytkownik.
// Z zaznaczeniem mozna dalej pracowac: przesunac, przeskalowac, usunac
// (PPM / Del) albo znow Chron zaznaczenie. Jeden krok Cofnij przywraca maske.
procedure TfrmMain.MaskToSelection;
begin
  if FBitmap = nil then Exit;
  if FBitmap.Width = 0 then Exit;
  if (FProtMask = nil) or (FProtCoverCount = 0) then Exit;
  if (FProtMask.Width <> FBitmap.Width) or (FProtMask.Height <> FBitmap.Height) then Exit;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask, T('Unprotect'));
  if FSelection.Active then
    InvalidatePaintRect(SelectionScreenRect);
  FSelecting := False;
  FSelMode := 'new';
  if FActiveToolKind <> tkSelection then
    ActivateTool(tkSelection);
  FSelection.SetRegionFromMask(FProtMask);
  FSelUndoDepth := UndoPos;  // krok usuniecia zaznaczenia w Cofnij
  FProtMask.Canvas.Brush.Color := clBlack;
  FProtMask.Canvas.FillRect(Rect(0, 0, FProtMask.Width, FProtMask.Height));
  RecalcProtCoverCount;
  FDirty := True;
  UpdateCaption;
  UpdateUndoStatus;
  UpdateStatusBar;
  PaintBox.Invalidate;
  if (SelDlgInst <> nil) and SelDlgInst.Visible then
    SelDlgInst.SyncStatus;   // stan przyciskow ochrony
end;

function TfrmMain.ActivateTool(ATool: TToolKind): ICanvasTool;
begin
  if FActiveToolKind = ATool then
  begin
    Result := FActiveTool;
    Exit;
  end;
  FActiveTool.Deactivate;
  FActiveTool := nil;
  case ATool of
    tkSelection:  FActiveTool := TSelectionTool.Create(Self);
    tkEraser:     FActiveTool := TEraserTool.Create(Self);
    tkBucket:     FActiveTool := TFloodFillTool.Create(Self);
    tkBrush:      FActiveTool := TRetouchBrushTool.Create(Self);
    tkProtect:    FActiveTool := TProtectTool.Create(Self);
    tkObjectRemove, tkShadowRemove:
      if (ATool = tkShadowRemove) and FShadowBySamples then
        FActiveTool := TShadowSampleTool.Create(Self)
      else
        FActiveTool := TObjectRemoveTool.Create(Self);
    tkEffect:
      begin
        FActiveTool := TEffectBrushTool.Create(Self);
        // efekt cofniety (Ctrl+Z): wmalowywanie, efekt na obrazie: scieranie
        FEffectPaintIn := not LastEffectApplied;
      end;
  end;
  FActiveToolKind := ATool;
  FActiveTool.Activate;
  Result := FActiveTool;
end;

function TfrmMain.GetActiveToolKind: TToolKind;
begin
  Result := FActiveToolKind;
end;

function TfrmMain.GetSelectionShape: THitShape;
begin
  Result := FSelection.Shape;
end;

function TfrmMain.GetRetouchEraseMode: Boolean;
begin
  Result := FPanelErase;
end;

procedure TfrmMain.SetRetouchEraseMode(AErase: Boolean);
begin
  // Tryb czyta TEraserTool na początku każdego stroke'u (MouseDown) - tu
  // wystarczy zapis flagi, bez dotykania wewnętrznego FMode narzędzia.
  FPanelErase := AErase;
end;

function TfrmMain.GetRetouchBrushSize: Integer;
begin
  Result := FRetouchBrushSize;
end;

procedure TfrmMain.SetRetouchBrushSize(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if AValue > RetouchBrushMax then AValue := RetouchBrushMax;
  FRetouchBrushSize := AValue;
end;

// Stale 100 px to przy zdjeciu 6000-12000 px ok. 1% boku - wieksze miejsca
// malowalo sie bardzo dlugo (przeglad Neona, 2026-12-13).
function TfrmMain.RetouchBrushMax: Integer;
begin
  Result := Max(100, Max(FBitmap.Width, FBitmap.Height) div 10);
end;

function TfrmMain.GetRetouchStrength: Integer;
begin
  Result := FRetouchStrength;
end;

procedure TfrmMain.SetRetouchStrength(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  // Usuwanie cienia: ponad 100 rozjasnia mocniej, niz wyszlo z pomiaru
  if FActiveToolKind = tkShadowRemove then
    AValue := Min(AValue, cShadowStrengthMax)
  else
    AValue := Min(AValue, 100);
  FRetouchStrength := AValue;
end;

function TfrmMain.GetForeColor: TColor;
begin
  Result := FForeColor;
end;

procedure TfrmMain.SetForeColor(AColor: TColor);
begin
  FForeColor := AColor;
  // Swatch w panelu Narzędzi odświeżany zawsze - zakraplacz działa nawet,
  // gdy panel jest ukryty, a zmianę widać po ponownym otwarciu.
  if FToolsDlg <> nil then
    FToolsDlg.RefreshForeColor;
end;

function TfrmMain.GetRetouchTolerance: Integer;
begin
  Result := FRetouchTolerance;
end;

procedure TfrmMain.SetRetouchTolerance(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if AValue > 100 then AValue := 100;
  FRetouchTolerance := AValue;
  // Otwarty dialog Retusz (suwak wiaderka) podąża za tą samą wartością.
  if (FToolsDlg <> nil) and FToolsDlg.Visible then
    FToolsDlg.SyncToleranceSlider(AValue);
  if Assigned(SelDlgInst) then
    SelDlgInst.SyncStatus;
end;

function TfrmMain.GetRetouchSoftness: Integer;
begin
  Result := FRetouchSoftness;
end;

procedure TfrmMain.SetRetouchSoftness(AValue: Integer);
begin
  if AValue < 0 then AValue := 0;
  if AValue > 100 then AValue := 100;
  FRetouchSoftness := AValue;
end;

function TfrmMain.GetRetouchBrushMode: TBrushMode;
begin
  Result := FBrushMode;
end;

procedure TfrmMain.SetRetouchBrushMode(AMode: TBrushMode);
begin
  FBrushMode := AMode;
end;

function TfrmMain.GetReplaceColor: TColor;
begin
  Result := FReplaceColor;
end;

procedure TfrmMain.SetReplaceColor(AColor: TColor);
begin
  FReplaceColor := AColor;
  // Swatch w panelu Narzędzi odświeżany tak samo jak przy SetForeColor.
  if FToolsDlg <> nil then
    FToolsDlg.RefreshForeColor;
end;

function TfrmMain.GetReplaceRetainShading: Boolean;
begin
  Result := FReplaceRetainShading;
end;

procedure TfrmMain.SetReplaceRetainShading(AValue: Boolean);
begin
  FReplaceRetainShading := AValue;
end;

function TfrmMain.GetRetouchProtectMode: Boolean;
begin
  // True = Zakrywaj (rysuj maskę ochronną), False = Odkrywaj (kasuj maskę).
  Result := FProtectCover;
end;

procedure TfrmMain.SetRetouchProtectMode(ACover: Boolean);
begin
  // Tryb czyta TProtectTool na początku każdego stroke'u (MouseDown) - tu
  // wystarczy zapis flagi, bez dotykania wewnętrznego stanu narzędzia.
  FProtectCover := ACover;
end;

function TfrmMain.RetouchEffectiveRadius: Integer;
begin
  Result := Max(1, FRetouchBrushSize div 2);
end;

procedure TfrmMain.UpdateBrushCursor(AX, AY: Integer);
var
  R: Integer;
begin
  if Prefs.BrushCursorMode <> 0 then Exit;
  R := Round(RetouchEffectiveRadius * FZoomFactor) + 3;
  if R < 5 then R := 5;
  // Pierścień rysowany bezpośrednio na płótnie, bez invalidation: każdy WM_PAINT
  // wywołuje pełny repaint canvasu (StretchDraw całego obrazu w DoubleBuffered
  // formie) = "wolna gumka". Stara pozycja jest czyszona ponownym rysunkiem
  // tła (obraz + szachownica) w rectu pierścienia.
  if FBrushCursorOn then
    RedrawRingBackdrop(FBrushCursorRect);
  FBrushCursorRect := Rect(AX - R, AY - R, AX + R, AY + R);
  FBrushCursorX := AX;
  FBrushCursorY := AY;
  FBrushCursorOn := True;
  DrawRing;
end;

procedure TfrmMain.ClearBrushCursor;
begin
  if FBrushCursorOn then
  begin
    RedrawRingBackdrop(FBrushCursorRect);
    FBrushCursorOn := False;
    FBrushCursorRect := Rect(0, 0, 0, 0);
  end;
end;

procedure TfrmMain.DrawRing;
var
  R, InnerR, Cx, Cy: Integer;
begin
  R := Round(RetouchEffectiveRadius * FZoomFactor);
  if R < 2 then R := 2;
  Cx := FBrushCursorX;
  Cy := FBrushCursorY;
  with PaintBox.Canvas do
  begin
    Brush.Style := bsClear;
    Pen.Style := psSolid;
    Pen.Width := 2;
    Pen.Color := clBlack;
    Ellipse(Cx - R, Cy - R, Cx + R, Cy + R);
    Pen.Width := 1;
    Pen.Color := clWhite;
    Ellipse(Cx - R + 1, Cy - R + 1, Cx + R - 1, Cy + R - 1);
    // miekka krawedz: wewnetrzny okrag = granica pelnej sily
    if ((FActiveToolKind = tkEffect) or
        ((FActiveToolKind = tkBrush) and (FBrushMode <> bmHeal))) and
       (FRetouchSoftness > 0) then
    begin
      InnerR := Round(R * (100 - FRetouchSoftness) / 100);
      if (InnerR >= 3) and (InnerR <= R - 3) then
      begin
        Pen.Style := psSolid;
        Pen.Width := 1;
        Pen.Color := clBlack;
        Ellipse(Cx - InnerR, Cy - InnerR, Cx + InnerR, Cy + InnerR);
        Pen.Color := clWhite;
        Ellipse(Cx - InnerR + 1, Cy - InnerR + 1, Cx + InnerR - 1, Cy + InnerR - 1);
      end;
    end;
    if Prefs.BrushCrosshairCenter and (R >= 5) then
    begin
      Pen.Style := psSolid;
      Pen.Width := 2;
      Pen.Color := clBlack;
      MoveTo(Cx - R + 3, Cy);
      LineTo(Cx + R - 3, Cy);
      MoveTo(Cx, Cy - R + 3);
      LineTo(Cx, Cy + R - 3);
      Pen.Width := 1;
      Pen.Color := clWhite;
      MoveTo(Cx - R + 3, Cy);
      LineTo(Cx + R - 3, Cy);
      MoveTo(Cx, Cy - R + 3);
      LineTo(Cx, Cy + R - 3);
    end;
    Pen.Style := psSolid;
    Brush.Style := bsSolid;
  end;
end;

procedure TfrmMain.RedrawRingBackdrop(ARect: TRect);
// Bezpośrednie odtworzenie tła pod pierścieniem w rectu ekranowym, bez
// unieważniania repaintu. Źródło = FBacking ("czysty kadr" z ostatniego
// WM_PAINT, obraz+szachownica+overlay bez pierścienia) kopiowane 1:1 — ten
// sam spójny stan, który publikuje PaintBoxPaint, więc pierścień nie zostawia
// rozjazdu pomiędzy buforowanym repaintem formy a rysunkiem bezpośrednim.
var
  DstR, SrcRect: TRect;
begin
  if FBacking = nil then Exit;
  if System.Types.IsRectEmpty(FBackingRect) then Exit;
  if (FBacking.Width <> FBackingRect.Width) or
     (FBacking.Height <> FBackingRect.Height) then Exit;
  DstR := ARect;
  if System.Types.IsRectEmpty(DstR) then Exit;
  System.Types.IntersectRect(DstR, DstR, FBackingRect);
  if System.Types.IsRectEmpty(DstR) then Exit;
  SrcRect := DstR;
  System.Types.OffsetRect(SrcRect, -FBackingRect.Left, -FBackingRect.Top);
  PaintBox.Canvas.CopyRect(DstR, FBacking.Canvas, SrcRect);
end;

procedure TfrmMain.DrawBrushCursor;
var
  R, Cx, Cy: Integer;
begin
  if not FBrushCursorOn then Exit;
  R := Round(RetouchEffectiveRadius * FZoomFactor);
  if R < 2 then R := 2;
  Cx := FBrushCursorX;
  Cy := FBrushCursorY;
  // Środek poza widocznym obszarem - nic do rysowania.
  if (Cx + R < 0) or (Cy + R < 0) or
     (Cx - R >= PaintBox.Width) or (Cy - R >= PaintBox.Height) then Exit;
  DrawRing;
end;

procedure TfrmMain.mnuHelpAboutClick(Sender: TObject);
begin
  with TfrmAbout.Create(Application) do
  try
    ShowModal;
  finally
    Free;
  end;
end;

procedure TfrmMain.mnuHelpShortcutsClick(Sender: TObject);
begin
  with TfrmShortcutsDlg.Create(Application) do
  try
    ShowModal;
  finally
    Free;
  end;
end;

procedure TfrmMain.mnuHelpBenchmarkClick(Sender: TObject);
begin
  if FBitmap.Width = 0 then
  begin
    MessageDlg(T('Load an image before running the performance test.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  RunBenchmark(FBitmap, DoOrton, Self);
end;

procedure TfrmMain.mnuHelpOnlineDocsClick(Sender: TObject);
begin
  ShellExecute(0, 'open', 'https://fotografista.com.pl', nil, nil,
    SW_SHOWNORMAL);
end;

// Skrocona instrukcja: strona z 9 jezykami osadzona w EXE (instrukcja.rc,
// zasob INSTRUKCJA_HTML). Zapis do %TEMP%\Fotografista i otwarcie
// w przegladarce; data-start = jezyk programu, na stronie przelacznik
// jezykow w prawym gornym rogu.
procedure TfrmMain.mnuHelpGuideClick(Sender: TObject);
const
  // kolejnosc jak TLanguage (uI18n.pas)
  cCodes: array[TLanguage] of string =
    ('pl', 'en', 'de', 'fr', 'es', 'it', 'cs', 'pt', 'af');
var
  RS: TResourceStream;
  FS: TFileStream;
  Bytes: TBytes;
  S, Dir, FileName: string;
  Buf: array[0..MAX_PATH] of Char;
begin
  RS := TResourceStream.Create(HInstance, 'INSTRUKCJA_HTML', RT_RCDATA);
  try
    SetLength(Bytes, RS.Size);
    if Length(Bytes) > 0 then
      RS.ReadBuffer(Bytes[0], Length(Bytes));
  finally
    RS.Free;
  end;
  S := TEncoding.UTF8.GetString(Bytes);
  S := StringReplace(S, 'data-start=""',
    'data-start="' + cCodes[CurrentLanguage] + '"', []);
  Bytes := TEncoding.UTF8.GetBytes(S);

  SetString(Dir, Buf, GetTempPath(MAX_PATH, Buf));
  Dir := IncludeTrailingPathDelimiter(Dir) + 'Fotografista';
  ForceDirectories(Dir);
  FileName := IncludeTrailingPathDelimiter(Dir) + 'skrocona-instrukcja.html';
  FS := TFileStream.Create(FileName, fmCreate);
  try
    if Length(Bytes) > 0 then
      FS.WriteBuffer(Bytes[0], Length(Bytes));
  finally
    FS.Free;
  end;
  ShellExecute(0, 'open', PChar(FileName), nil, nil, SW_SHOWNORMAL);
end;

{ ========================================================================= }
{  Internal }
{ ========================================================================= }

// Pytanie Tak/Nie z polem wyboru pod tekstem. ADontAsk: stan pola.
function AskYesNoCheck(const AMsg, ACheck: string; out ADontAsk: Boolean): Boolean;
var
  Frm: TForm;
  Lbl: TLabel;
  Chk: TCheckBox;
  Btn: TButton;
  I, Gap, TH: Integer;
begin
  Frm := CreateMessageDialog(AMsg, mtConfirmation, [mbYes, mbNo], mbYes);
  try
    Frm.Caption := 'Fotografista';
    Frm.Canvas.Font.Assign(Frm.Font);
    TH := Frm.Canvas.TextHeight('Wg');
    Gap := TH div 2;
    Lbl := Frm.FindComponent('Message') as TLabel;
    Lbl.ShowAccelChar := False;   // znak & w nazwie pliku
    Chk := TCheckBox.Create(Frm);
    Chk.Parent := Frm;
    Chk.Caption := ACheck;
    Chk.SetBounds(Lbl.Left, 0, Frm.Canvas.TextWidth(ACheck) +
      GetSystemMetrics(SM_CXMENUCHECK) + Gap * 2, TH + 4);
    for I := 0 to Frm.ComponentCount - 1 do
      if Frm.Components[I] is TButton then
      begin
        Btn := TButton(Frm.Components[I]);
        if Btn.ModalResult = mrYes then
          Btn.Caption := T('Yes')
        else
          Btn.Caption := T('No');
        // pole wyboru wchodzi miedzy tekst a przyciski
        Chk.Top := Btn.Top;
        Btn.Top := Btn.Top + Chk.Height + Gap * 2;
      end;
    Frm.ClientHeight := Frm.ClientHeight + Chk.Height + Gap * 2;
    I := Chk.Left + Chk.Width + Gap * 2;
    if Frm.ClientWidth < I then
    begin
      // szersze okno: przyciski dalej na srodku
      Gap := (I - Frm.ClientWidth) div 2;
      Frm.ClientWidth := I;
      for I := 0 to Frm.ComponentCount - 1 do
        if Frm.Components[I] is TButton then
          TButton(Frm.Components[I]).Left := TButton(Frm.Components[I]).Left + Gap;
    end;
    Frm.Position := poScreenCenter;
    Result := Frm.ShowModal = mrYes;
    ADontAsk := Chk.Checked;
  finally
    Frm.Free;
  end;
end;

// Otwarty plik ma rozszerzenie innego formatu (np. WebP zapisany jako .jpg):
// propozycja zmiany nazwy na dysku. Zawartosc pliku bez zmian. Gdy plik
// o wlasciwej nazwie juz jest, pytania nie ma i nic nie jest nadpisywane.
procedure TfrmMain.OfferExtensionFix;
var
  Ext, Fmt, OldPath, NewPath: string;
  DontAsk, Yes: Boolean;
  I: Integer;
  Err: DWORD;
begin
  if not Prefs.AskFixExt or (FFilePath = '') then Exit;
  if not WrongExtension(FFilePath, Ext, Fmt) then Exit;
  OldPath := FFilePath;
  // nieznane rozszerzenie (PICT 'Plan 1.2') zostaje czescia nazwy
  NewPath := ExtractFilePath(OldPath) + WithSaveExt(ExtractFileName(OldPath), Ext);
  if FileExists(NewPath) or DirectoryExists(NewPath) then Exit;
  Yes := AskYesNoCheck(Format(T('The file "%s" is in %s format. Change its extension to %s?'),
    [ExtractFileName(OldPath), Fmt, Ext]), T('Do not ask again'), DontAsk);
  if DontAsk then
  begin
    Prefs.AskFixExt := False;
    SavePrefs;
  end;
  if not Yes then Exit;
  // MoveFile nie nadpisuje istniejacego pliku
  if not MoveFile(PChar(OldPath), PChar(NewPath)) then
  begin
    Err := GetLastError;
    MessageDlg(Format(T('The file extension could not be changed: %s'),
      [SysErrorMessage(Err)]), mtWarning, [mbOK], 0);
    Exit;
  end;
  FFilePath := NewPath;
  for I := 0 to MAX_RECENT - 1 do
    if SameText(Prefs.RecentFiles[I], OldPath) then
      Prefs.RecentFiles[I] := NewPath;
  SavePrefs;
  RebuildRecentMenu(mnuFile, mnuFileSepRecent, HandleRecentFileClick);
  UpdateCaption;
  UpdateMenuState;
  UpdateStatusBar;
end;

procedure TfrmMain.LoadImage(const APath: string; AddToRecent: Boolean = True;
  APartial: Boolean = False; AFillMissing: Boolean = False);
var
  NewBitmap, NewAlpha, Part, Filled, FillMask: TBitmap;
  UseICM, Fragment, Opened, Recover: Boolean;
  ICCState: TICCState;
  CropR: TRect;
begin
  NewBitmap := nil;
  NewAlpha := nil;
  Fragment := False;
  Opened := False;
  Recover := False;
  Filled := nil;
  FillMask := nil;
  try
    UseICM := Prefs.LoadICCProfile;
    // SVG: okno rozmiaru i tla tylko przy swiadomym otwarciu pliku; przegladanie
    // folderu (AddToRecent = False) bierze rozmiar z pliku
    SvgPromptEnabled := AddToRecent;
    try
      NewBitmap := LoadImageFile(APath, UseICM, ICCState, NewAlpha);
    finally
      SvgPromptEnabled := False;
    end;
    // Ladowanie czesciowe: wybor obszaru na calym obrazie (po obrocie z EXIF
    // i profilu ICC), wyciecie przed ApplyMaxResolution. Anuluj - obecny
    // obraz zostaje; caly obraz wybrany - zwykle otwarcie pliku.
    if APartial then
    begin
      if not ShowPartialLoadDlg(NewBitmap, CropR) then
      begin
        NewBitmap.Free;
        NewAlpha.Free;
        Exit;
      end;
      Fragment := (CropR.Left > 0) or (CropR.Top > 0) or
        (CropR.Right < NewBitmap.Width) or (CropR.Bottom < NewBitmap.Height);
      if Fragment then
      begin
        Part := CropBitmapTo(NewBitmap, CropR);
        NewBitmap.Free;
        NewBitmap := Part;
        if NewAlpha <> nil then
        begin
          Part := CropBitmapTo(NewAlpha, CropR);
          NewAlpha.Free;
          NewAlpha := Part;
        end;
      end;
    end;
    ApplyMaxResolution(NewBitmap);
    FLoadedUseICM := UseICM;
    SetLoadedICCState(ICCState, True);
    FBitmap.Free;
    FBitmap := NewBitmap;
    NewBitmap := nil;
    ResetAlphaMask;
    ResetProtMask;
    InstallLoadedAlpha(NewAlpha);
    FRasterPreview := False;
    InvalidatePreviewCache;
    ClearObjMask;
    FFilePath := APath;
    FreeAndNil(FPasteOriginal);
    FDirty := False;
    FFragmentOf := '';
    // fragment jak obraz ze schowka: bez sciezki (Zapisz pyta o nazwe,
    // oryginalu nie da sie nadpisac przez pomylke), Przywroc oryginal
    // wraca do wycietego fragmentu, a zamkniecie pyta o zapis
    if Fragment then
    begin
      FFilePath := '';
      FFragmentOf := APath;
      FPasteOriginal := TBitmap.Create;
      FPasteOriginal.Assign(FBitmap);
      FDirty := True;
      FModified := False;   // fragment jest oryginalem (FPasteOriginal)
    end;
    // DPI z pliku; fragment jak obraz ze schowka - 96
    if Fragment then
      SetImageDpi(96)
    else
      SetImageDpi(ReadSourceDpi(APath));
    UndoClear;
    ClearSources;
    ClearLastEffect;
    FCropSelValid := False;
    // zaznaczenie poprzedniego obrazka nie przechodzi na nowy (jak CloseImage)
    FSelection.Clear;
    FSelecting := False;
    UpdateCaption;
    // przegladanie folderu nie zapycha listy ostatnich plikow
    if AddToRecent then
    begin
      AddRecentFile(APath);
      RebuildRecentMenu(mnuFile, mnuFileSepRecent, HandleRecentFileClick);
    end;
    UpdateZoomFit;
    UpdateStatusBar;
    UpdateMenuState;
    if Assigned(SelDlgInst) then
      SelDlgInst.SyncStatus;
    Opened := True;
  except
    on EAbort do
    begin
      // Anuluj w oknie rozmiaru SVG - obecny obraz zostaje, bez komunikatu
      NewBitmap.Free;
      NewAlpha.Free;
    end;
    on E: Exception do
    begin
      NewBitmap.Free;
      NewAlpha.Free;   // nil, gdy juz przejeta przez InstallLoadedAlpha
      if FBitmap = nil then
      begin
        FBitmap := TBitmap.Create;
        FBitmap.PixelFormat := pf24bit;
      end;
      // uszkodzony plik, z ktorego da sie cos odzyskac: propozycja zamiast bledu
      if not AddToRecent or (E is ENoCodec) or (E is EPictUnsupported) or
         not ShowRecoveryNotice(APath, False, False, Recover, Filled, FillMask) then
        ShowLoadError(E);
    end;
  end;
  // przegladanie folderu nie pyta; fragment nie jest zwiazany z plikiem
  if Opened and AddToRecent and not Fragment then
  begin
    OfferExtensionFix;   // moze zmienic nazwe pliku, dalej FFilePath
    if AFillMissing then
      FillDamagedPhoto(FFilePath, Prefs.LoadICCProfile, True, Filled, FillMask)
    else
      ShowRecoveryNotice(FFilePath, True, HasGrayCorner(FBitmap), Recover, Filled,
        FillMask);
  end;
  if Filled <> nil then
  try
    UseFilledPhoto(Filled, FillMask);
  finally
    Filled.Free;
    FillMask.Free;
  end;
  if Recover then
  begin
    if Opened then
      OpenRecovered(FFilePath, False)
    else
      OpenRecovered(APath, False);
  end;
end;

procedure TfrmMain.SaveImage(const APath: string);
var
  Masked: TBitmap;
begin
  // EXIF (data, aparat, GPS) z pliku, z ktorego obraz pochodzi; obraz ze
  // schowka ma FFilePath = '' i zapisuje sie bez metadanych
  if AlphaMaskHasErased(FBitmap, FAlphaMask) then
  begin
    // wymazania sa tylko w masce: PNG/WebP/TIFF/GIF dostaja kanal alfa, reszta
    // biale tlo
    Masked := BuildMaskedSaveBitmap(FBitmap, FAlphaMask,
      SaveFormatKeepsAlpha(APath));
    try
      SaveImageFile(Masked, APath, FFilePath, FLoadedICCState, FImageDpi);
    finally
      Masked.Free;
    end;
  end
  else
    SaveImageFile(FBitmap, APath, FFilePath, FLoadedICCState, FImageDpi);
  FFilePath := APath;
  FFragmentOf := '';
  // Stan ICC zostaje bez zmian: piksele nieprzeliczone (icsNotApplied) zostaja
  // z profilem zrodla (SaveImageFile), wiec i nastepny zapis ma go zachowac;
  // piksele juz przeliczone do sRGB (icsConverted) dalej blokuja Przypisz
  // profil kolorow - jak po ponownym otwarciu zapisanego pliku z profilem sRGB
  // (BR-16; wczesniej icsConverted zmienialo sie tu na icsNoProfile).
  FreeAndNil(FPasteOriginal);   // od zapisu oryginalem jest plik, jak po otwarciu
  FDirty := False;
  UpdateCaption;
  UpdateMenuState;   // nowy folder: Nastepne/Poprzednie zdjecie i licznik
  UpdateStatusBar;   // po menu: UpdateUndoStatus ustawia Cofnij/Ponow
end;

procedure TfrmMain.CloseImage;
begin
  ClearSources;
  ClearLastEffect;
  FreeAndNil(FPasteOriginal);
  FBitmap.Free;
  FBitmap := TBitmap.Create;
  FBitmap.PixelFormat := pf24bit;
  FAlphaMask.Free;
  FAlphaMask := nil;
  FAlphaDirtyRect := Rect(0, 0, 0, 0);
  FProtMask.Free;
  FProtMask := nil;
  FProtDirtyRect := Rect(0, 0, 0, 0);
  FProtCoverCount := 0;
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  FreeAndNil(FBacking);
  FBackingRect := Rect(0, 0, 0, 0);
  FSelection.Clear;
  FSelecting := False;
  FFilePath := '';
  SetImageDpi(96);
  FFragmentOf := '';
  SetLoadedICCState(icsNoProfile, True);
  FZoomFactor := 1.0;
  FDirty := False;
  UpdateCaption;
  // nazwa i czas ostatniego efektu zostawaly po zamknieciu (2026-12-23)
  SetOperationInfo('', 0);
  UpdateStatusBar;
  UpdateLayout;
  UpdateMenuState;
  if Assigned(SelDlgInst) then
    SelDlgInst.SyncStatus;
end;

procedure TfrmMain.EnsureAlphaMask;
var
  Y: Integer;
  P: PByte;
begin
  FAlphaDirtyRect := Rect(0, 0, 0, 0);
  FAlphaMask.Free;
  FAlphaMask := nil;
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  FAlphaMask := TBitmap.Create;
  FAlphaMask.PixelFormat := pf8bit;
  FAlphaMask.Width := FBitmap.Width;
  FAlphaMask.Height := FBitmap.Height;
  for Y := 0 to FAlphaMask.Height - 1 do
  begin
    P := FAlphaMask.ScanLine[Y];
    FillChar(P^, FAlphaMask.Width, 255);
  end;
end;

// Maski tworzone przy pierwszym uzyciu (2026-11-28): brak maski alfa = cale
// zdjecie kryjace, brak maski ochrony = nic nie chronione. Reset* tylko zwalnia.
procedure TfrmMain.ResetAlphaMask;
begin
  FAlphaDirtyRect := Rect(0, 0, 0, 0);
  FAlphaMask.Free;
  FAlphaMask := nil;
end;

// Maska z pliku przejmowana na wlasnosc (AAlpha := nil). Wolac po
// ResetAlphaMask i po ApplyMaxResolution obrazu: maska wyrownywana do jego
// wymiarow przez AlphaResize (jak przy zmianie rozmiaru), prostokat dziur
// z tresci maski. AAlpha = nil (plik bez przezroczystosci) - nic.
procedure TfrmMain.InstallLoadedAlpha(var AAlpha: TBitmap);
begin
  if AAlpha = nil then Exit;
  FAlphaMask.Free;
  FAlphaMask := AAlpha;
  AAlpha := nil;
  AlphaResize(FBitmap.Width, FBitmap.Height);
  RecalcAlphaDirtyRect;
end;

procedure TfrmMain.ResetProtMask;
begin
  FProtDirtyRect := Rect(0, 0, 0, 0);
  FProtCoverCount := 0;
  FProtMask.Free;
  FProtMask := nil;
end;

procedure TfrmMain.EnsureProtMask;
var
  Y: Integer;
  P: PByte;
begin
  FProtDirtyRect := Rect(0, 0, 0, 0);
  FProtCoverCount := 0;
  FProtMask.Free;
  FProtMask := nil;
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then Exit;
  FProtMask := TBitmap.Create;
  FProtMask.PixelFormat := pf8bit;
  FProtMask.Width := FBitmap.Width;
  FProtMask.Height := FBitmap.Height;
  for Y := 0 to FProtMask.Height - 1 do
  begin
    P := FProtMask.ScanLine[Y];
    FillChar(P^, FProtMask.Width, 0);
  end;
end;

procedure TfrmMain.RecalcProtCoverCount;
var
  Y, X, C: Integer;
  P: PByte;
  MinX, MinY, MaxX, MaxY: Integer;
begin
  C := 0;
  MinX := MaxInt; MinY := MaxInt;
  MaxX := -MaxInt; MaxY := -MaxInt;
  if FProtMask <> nil then
    for Y := 0 to FProtMask.Height - 1 do
    begin
      P := FProtMask.ScanLine[Y];
      for X := 0 to FProtMask.Width - 1 do
        if P[X] <> 0 then
        begin
          Inc(C);
          if X < MinX then MinX := X;
          if X > MaxX then MaxX := X;
          if Y < MinY then MinY := Y;
          if Y > MaxY then MaxY := Y;
        end;
    end;
  FProtCoverCount := C;
  if C = 0 then
    FProtDirtyRect := Rect(0, 0, 0, 0)
  else
    FProtDirtyRect := Rect(MinX, MinY, MaxX + 1, MaxY + 1);
end;

{ Prostokat do rysowania szachownicy (DrawCheckerRect) z rzeczywistej
  zawartosci maski alfa: obejmuje piksele ponizej 255 (wytarte i miekki brzeg). Potrzebne po Cofnij/
  Ponow - Undo/Redo podmieniaja tresc FAlphaMask, ale nie FAlphaDirtyRect,
  a EnsureAlphaMask zeruje prostokat. Bez przeliczenia przywrocona maska
  jest niewidoczna. Odpowiednik RecalcProtCoverCount dla maski alfa. }
procedure TfrmMain.RecalcAlphaDirtyRect;
var
  Y, X: Integer;
  P: PByte;
  MinX, MinY, MaxX, MaxY: Integer;
begin
  MinX := MaxInt; MinY := MaxInt;
  MaxX := -MaxInt; MaxY := -MaxInt;
  if FAlphaMask <> nil then
    for Y := 0 to FAlphaMask.Height - 1 do
    begin
      P := FAlphaMask.ScanLine[Y];
      for X := 0 to FAlphaMask.Width - 1 do
        if P[X] < 255 then
        begin
          if X < MinX then MinX := X;
          if X > MaxX then MaxX := X;
          if Y < MinY then MinY := Y;
          if Y > MaxY then MaxY := Y;
        end;
    end;
  if MaxX < 0 then
    FAlphaDirtyRect := Rect(0, 0, 0, 0)
  else
    FAlphaDirtyRect := Rect(MinX, MinY, MaxX + 1, MaxY + 1);
end;

{ Transformacje maski ochronnej (FProtMask, 1 bajt/piksel, 255 = chronione).
  Każda operacja przepisuje maskę tak samo jak operacja na obrazie, żeby
  maska pozostała wyrównana z pikselami obrazu po flip/rotate/resize. }

procedure TfrmMain.ProtFlipH;
var
  Y, X: Integer;
  Row: PByte;
  Tmp: Byte;
begin
  if FProtMask = nil then Exit;
  for Y := 0 to FProtMask.Height - 1 do
  begin
    Row := FProtMask.ScanLine[Y];
    for X := 0 to (FProtMask.Width div 2) - 1 do
    begin
      Tmp := Row[X];
      Row[X] := Row[FProtMask.Width - 1 - X];
      Row[FProtMask.Width - 1 - X] := Tmp;
    end;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtFlipV;
var
  Y, RowSize: Integer;
  TmpRow: array of Byte;
begin
  if FProtMask = nil then Exit;
  RowSize := FProtMask.Width;
  SetLength(TmpRow, RowSize);
  for Y := 0 to (FProtMask.Height div 2) - 1 do
  begin
    Move(FProtMask.ScanLine[Y]^, TmpRow[0], RowSize);
    Move(FProtMask.ScanLine[FProtMask.Height - 1 - Y]^,
      FProtMask.ScanLine[Y]^, RowSize);
    Move(TmpRow[0], FProtMask.ScanLine[FProtMask.Height - 1 - Y]^, RowSize);
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.AlphaFlipH;
var
  Y, X: Integer;
  Row: PByte;
  Tmp: Byte;
begin
  if FAlphaMask = nil then Exit;
  for Y := 0 to FAlphaMask.Height - 1 do
  begin
    Row := FAlphaMask.ScanLine[Y];
    for X := 0 to (FAlphaMask.Width div 2) - 1 do
    begin
      Tmp := Row[X];
      Row[X] := Row[FAlphaMask.Width - 1 - X];
      Row[FAlphaMask.Width - 1 - X] := Tmp;
    end;
  end;
  // prostokat dziur odbity jak piksele (nie cale zdjecie - wolne odrysowanie)
  if FAlphaDirtyRect.Right > FAlphaDirtyRect.Left then
    FAlphaDirtyRect := Rect(FAlphaMask.Width - FAlphaDirtyRect.Right, FAlphaDirtyRect.Top,
      FAlphaMask.Width - FAlphaDirtyRect.Left, FAlphaDirtyRect.Bottom);
end;

procedure TfrmMain.AlphaFlipV;
var
  Y, RowSize: Integer;
  TmpRow: array of Byte;
begin
  if FAlphaMask = nil then Exit;
  RowSize := FAlphaMask.Width;
  SetLength(TmpRow, RowSize);
  for Y := 0 to (FAlphaMask.Height div 2) - 1 do
  begin
    Move(FAlphaMask.ScanLine[Y]^, TmpRow[0], RowSize);
    Move(FAlphaMask.ScanLine[FAlphaMask.Height - 1 - Y]^,
      FAlphaMask.ScanLine[Y]^, RowSize);
    Move(TmpRow[0], FAlphaMask.ScanLine[FAlphaMask.Height - 1 - Y]^, RowSize);
  end;
  // prostokat dziur odbity jak piksele (nie cale zdjecie - wolne odrysowanie)
  if FAlphaDirtyRect.Bottom > FAlphaDirtyRect.Top then
    FAlphaDirtyRect := Rect(FAlphaDirtyRect.Left, FAlphaMask.Height - FAlphaDirtyRect.Bottom,
      FAlphaDirtyRect.Right, FAlphaMask.Height - FAlphaDirtyRect.Top);
end;

procedure TfrmMain.ProtRotateLeft;
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow: PByte;
  New: TBitmap;
  DstRows: array of PByte;  // wiersze celu raz, nie ScanLine na piksel
begin
  if FProtMask = nil then Exit;
  W := FProtMask.Width;
  H := FProtMask.Height;
  Src := FProtMask;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(H, W);
    SetLength(DstRows, W);
    for X := 0 to W - 1 do
      DstRows[X] := New.ScanLine[X];
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRows[W - 1 - X][Y] := SrcRow[X];
    end;
    FProtMask.Free;
    FProtMask := New;
  except
    New.Free;
    raise;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtRotateRight;
var
  X, Y, W, H: Integer;
  SrcRow: PByte;
  New: TBitmap;
  DstRows: array of PByte;  // wiersze celu raz, nie ScanLine na piksel
begin
  if FProtMask = nil then Exit;
  W := FProtMask.Width;
  H := FProtMask.Height;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(H, W);
    SetLength(DstRows, W);
    for X := 0 to W - 1 do
      DstRows[X] := New.ScanLine[X];
    for Y := 0 to H - 1 do
    begin
      SrcRow := FProtMask.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRows[X][H - 1 - Y] := SrcRow[X];
    end;
    FProtMask.Free;
    FProtMask := New;
  except
    New.Free;
    raise;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtRotate180;
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow, DstRow: PByte;
begin
  if FProtMask = nil then Exit;
  Src := TBitmap.Create;
  try
    Src.Assign(FProtMask);
    Src.PixelFormat := pf8bit;
    W := Src.Width;
    H := Src.Height;
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      DstRow := FProtMask.ScanLine[H - 1 - Y];
      for X := 0 to W - 1 do
        DstRow[W - 1 - X] := SrcRow[X];
    end;
  finally
    Src.Free;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtCrop(const R: TRect);
var
  W, H, Y, X: Integer;
  New: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if FProtMask = nil then Exit;
  W := R.Right - R.Left + 1;
  H := R.Bottom - R.Top + 1;
  if (W < 1) or (H < 1) then Exit;
  if (R.Left < 0) or (R.Top < 0) or
     (R.Right >= FProtMask.Width) or (R.Bottom >= FProtMask.Height) then Exit;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      SrcRow := FProtMask.ScanLine[R.Top + Y];
      DstRow := New.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRow[X] := SrcRow[R.Left + X];
    end;
    FProtMask.Free;
    FProtMask := New;
  except
    New.Free;
    raise;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtResize(NewW, NewH: Integer);
var
  Src: TBitmap;
  W, H, Y, X, SX, SY: Integer;
  New: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if FProtMask = nil then Exit;
  if (NewW < 1) or (NewH < 1) then Exit;
  if (NewW = FProtMask.Width) and (NewH = FProtMask.Height) then Exit;
  Src := FProtMask;
  W := Src.Width;
  H := Src.Height;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(NewW, NewH);
    for Y := 0 to NewH - 1 do
    begin
      SY := Y * H div NewH;
      SrcRow := Src.ScanLine[SY];
      DstRow := New.ScanLine[Y];
      for X := 0 to NewW - 1 do
      begin
        SX := X * W div NewW;
        DstRow[X] := SrcRow[SX];
      end;
    end;
    FProtMask.Free;
    FProtMask := New;
  except
    New.Free;
    raise;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtResizeCrop(TargetW, TargetH, Corner: Integer);
var
  Scale, SW, SH: Double;
  ScaledW, ScaledH, ExcessW, ExcessH, CropX, CropY: Integer;
  New, Scaled: TBitmap;
  W, H, Y, X, SX, SY: Integer;
  SrcRow, DstRow: PByte;
begin
  if FProtMask = nil then Exit;
  if (TargetW < 1) or (TargetH < 1) then Exit;
  W := FProtMask.Width;
  H := FProtMask.Height;
  if (W = 0) or (H = 0) then Exit;
  SW := TargetW / W;
  SH := TargetH / H;
  if SW > SH then Scale := SW else Scale := SH;
  ScaledW := Max(1, Round(W * Scale));
  ScaledH := Max(1, Round(H * Scale));
  ExcessW := ScaledW - TargetW;
  ExcessH := ScaledH - TargetH;
  case Corner of
    0: begin CropX := 0;       CropY := 0;       end;
    1: begin CropX := ExcessW; CropY := 0;       end;
    2: begin CropX := 0;       CropY := ExcessH; end;
  else
    begin CropX := ExcessW;   CropY := ExcessH; end;
  end;
  if CropX < 0 then CropX := 0;
  if CropY < 0 then CropY := 0;
  Scaled := TBitmap.Create;
  try
    Scaled.PixelFormat := pf8bit;
    Scaled.SetSize(ScaledW, ScaledH);
    for Y := 0 to ScaledH - 1 do
    begin
      SY := Y * H div ScaledH;
      SrcRow := FProtMask.ScanLine[SY];
      DstRow := Scaled.ScanLine[Y];
      for X := 0 to ScaledW - 1 do
      begin
        SX := X * W div ScaledW;
        DstRow[X] := SrcRow[SX];
      end;
    end;
    New := TBitmap.Create;
    try
      New.PixelFormat := pf8bit;
      New.SetSize(TargetW, TargetH);
      for Y := 0 to TargetH - 1 do
      begin
        SrcRow := Scaled.ScanLine[CropY + Y];
        Move((SrcRow + CropX)^, New.ScanLine[Y]^, TargetW);
      end;
      FProtMask.Free;
      FProtMask := New;
    except
      New.Free;
      raise;
    end;
  finally
    Scaled.Free;
  end;
  RecalcProtCoverCount;
end;

procedure TfrmMain.ProtRotateAngle(AngleDeg: Double);
var
  Src, RotBmp, NewMask: TBitmap;
  SrcGP: TGPBitmap;
  G: TGPGraphics;
  RotM: TGPMatrix;
  W, H: Integer;
  Crop: TRect;
  CW, CH, CropX, CropY: Integer;
  Y, X: Integer;
  SrcRow, DstRow: PByte;
  V: Byte;
begin
  if FProtMask = nil then Exit;
  if (FProtMask.Width = 0) or (FProtMask.Height = 0) or (AngleDeg = 0) then Exit;
  W := FProtMask.Width;
  H := FProtMask.Height;

  // 1. Zachowujemy maske w pf8bit, obrot wykonamy na kopii pf24bit.
  Src := TBitmap.Create;
  try
    Src.PixelFormat := pf24bit;
    Src.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      SrcRow := FProtMask.ScanLine[Y];
      DstRow := Src.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        V := SrcRow[X];
        if V > 127 then V := 255 else V := 0;
        DstRow[X * 3] := V;
        DstRow[X * 3 + 1] := V;
        DstRow[X * 3 + 2] := V;
      end;
    end;

    // 2. Obrot GDI+ w czystym, pelnym wymiarze - identyczny wzor jak w RotateAndCrop
    RotBmp := TBitmap.Create;
    try
      RotBmp.PixelFormat := pf24bit;
      RotBmp.SetSize(W, H);

      SrcGP := TGPBitmap.Create(Src.Handle, Src.Palette);
      try
        G := TGPGraphics.Create(RotBmp.Canvas.Handle);
        try
          G.SetInterpolationMode(InterpolationModeHighQualityBilinear);
          G.Clear(MakeColor(255, 0, 0, 0));

          RotM := TGPMatrix.Create;
          try
            RotM.RotateAt(AngleDeg, MakePoint(W / 2.0, H / 2.0));
            G.SetTransform(RotM);
            G.DrawImage(SrcGP, 0, 0, W, H);
          finally
            RotM.Free;
          end;
        finally
          G.Free;
        end;
      finally
        SrcGP.Free;
      end;

      // 3. Wpisany prostokat (Inscribed Rectangle) - wspolny z RotateAndCrop
      StraightenCropRect(W, H, AngleDeg, Crop);
      CropX := Crop.Left;
      CropY := Crop.Top;
      CW := Crop.Width;
      CH := Crop.Height;

      // 4. Przepisujemy przyciety wynik i wracamy do twardej maski 0/255
      NewMask := TBitmap.Create;
      try
        NewMask.PixelFormat := pf8bit;
        NewMask.SetSize(CW, CH);
        for Y := 0 to CH - 1 do
        begin
          SrcRow := RotBmp.ScanLine[CropY + Y];
          DstRow := NewMask.ScanLine[Y];
          for X := 0 to CW - 1 do
          begin
            V := SrcRow[(CropX + X) * 3];
            if V > 127 then DstRow[X] := 255 else DstRow[X] := 0;
          end;
        end;
        FProtMask.Free;
        FProtMask := NewMask;
      except
        NewMask.Free;
        raise;
      end;
      RecalcProtCoverCount;
    finally
      RotBmp.Free;
    end;
  finally
    Src.Free;
  end;
end;

// FBitmap i FAlphaMask tym samym przeksztalceniem; bez maski (albo z maska
// innego rozmiaru) sam obraz. Maska wymieniana dopiero po udanym liczeniu.
procedure TfrmMain.TransformWithAlpha(Radius: Integer; const Proc: TProc<TBitmap>);
var
  NewMask: TBitmap;
begin
  if (FAlphaMask = nil) or (FAlphaMask.Width <> FBitmap.Width) or
     (FAlphaMask.Height <> FBitmap.Height) then
  begin
    Proc(FBitmap);
    Exit;
  end;
  NewMask := TransformMasked(FBitmap, FAlphaMask, Radius, Proc);
  FAlphaMask.Free;
  FAlphaMask := NewMask;
  RecalcAlphaDirtyRect;
end;

procedure TfrmMain.StraightenWithAlpha(AngleDeg: Double);
begin
  TransformWithAlpha(2,
    procedure(B: TBitmap)
    begin
      RotateAndCrop(B, AngleDeg);
    end);
end;

procedure TfrmMain.ResizeCropWithAlpha(TargetW, TargetH, Corner: Integer);
begin
  if (TargetW < 1) or (TargetH < 1) then Exit;
  TransformWithAlpha(ResizeRadius(FBitmap.Width, FBitmap.Height, TargetW, TargetH),
    procedure(B: TBitmap)
    begin
      ImageResizeCrop(B, TargetW, TargetH, Corner);
    end);
end;

{ Alpha* dla FAlphaMask. Geometria identyczna jak Prot* dla FProtMask (te same
  indeksy, ten sam nearest-neighbour), z jednym dodatkiem: po kazdej zmianie
  maski caly nowy prostokat dostaje FAlphaDirtyRect. Pozostale wartowniki
  rozmiaru przy renderze koncza cicho, a DrawCheckerRect pomija pusty rect
  (pusty = zero kosztu) - bez tego szachownica zostalaby stara.
  Wewnatrz try przypisanie FAlphaMask musi byc OSTATNIE: cokolwiek po nim
  rzucajace daloby wyjatkiem juz z przypisana nowa bitmapa, a except zwolnilby
  ja drugi raz. }
procedure TfrmMain.AlphaRotateLeft;
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow: PByte;
  New: TBitmap;
  DstRows: array of PByte;  // wiersze celu raz, nie ScanLine na piksel
begin
  if FAlphaMask = nil then Exit;
  W := FAlphaMask.Width;
  H := FAlphaMask.Height;
  Src := FAlphaMask;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(H, W);
    SetLength(DstRows, W);
    for X := 0 to W - 1 do
      DstRows[X] := New.ScanLine[X];
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRows[W - 1 - X][Y] := SrcRow[X];
    end;
    // prostokat dziur obracany jak piksele (nie cale zdjecie - wolne odrysowanie)
    FAlphaDirtyRect := Rect(FAlphaDirtyRect.Top, W - FAlphaDirtyRect.Right, FAlphaDirtyRect.Bottom, W - FAlphaDirtyRect.Left);
    FAlphaMask.Free;
    FAlphaMask := New;
  except
    New.Free;
    raise;
  end;
end;

procedure TfrmMain.AlphaRotateRight;
var
  X, Y, W, H: Integer;
  SrcRow: PByte;
  New: TBitmap;
  DstRows: array of PByte;  // wiersze celu raz, nie ScanLine na piksel
begin
  if FAlphaMask = nil then Exit;
  W := FAlphaMask.Width;
  H := FAlphaMask.Height;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(H, W);
    SetLength(DstRows, W);
    for X := 0 to W - 1 do
      DstRows[X] := New.ScanLine[X];
    for Y := 0 to H - 1 do
    begin
      SrcRow := FAlphaMask.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRows[X][H - 1 - Y] := SrcRow[X];
    end;
    // prostokat dziur obracany jak piksele (nie cale zdjecie - wolne odrysowanie)
    FAlphaDirtyRect := Rect(H - FAlphaDirtyRect.Bottom, FAlphaDirtyRect.Left, H - FAlphaDirtyRect.Top, FAlphaDirtyRect.Right);
    FAlphaMask.Free;
    FAlphaMask := New;
  except
    New.Free;
    raise;
  end;
end;

procedure TfrmMain.AlphaRotate180;
var
  Src: TBitmap;
  X, Y, W, H: Integer;
  SrcRow, DstRow: PByte;
begin
  if FAlphaMask = nil then Exit;
  Src := TBitmap.Create;
  try
    Src.Assign(FAlphaMask);
    Src.PixelFormat := pf8bit;
    W := Src.Width;
    H := Src.Height;
    for Y := 0 to H - 1 do
    begin
      SrcRow := Src.ScanLine[Y];
      DstRow := FAlphaMask.ScanLine[H - 1 - Y];
      for X := 0 to W - 1 do
        DstRow[W - 1 - X] := SrcRow[X];
    end;
    // prostokat dziur obracany jak piksele (nie cale zdjecie - wolne odrysowanie)
    FAlphaDirtyRect := Rect(W - FAlphaDirtyRect.Right, H - FAlphaDirtyRect.Bottom, W - FAlphaDirtyRect.Left, H - FAlphaDirtyRect.Top);
  finally
    Src.Free;
  end;
end;

procedure TfrmMain.AlphaCrop(const R: TRect);
var
  W, H, Y, X: Integer;
  New: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if FAlphaMask = nil then Exit;
  W := R.Right - R.Left + 1;
  H := R.Bottom - R.Top + 1;
  if (W < 1) or (H < 1) then Exit;
  if (R.Left < 0) or (R.Top < 0) or
     (R.Right >= FAlphaMask.Width) or (R.Bottom >= FAlphaMask.Height) then Exit;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      SrcRow := FAlphaMask.ScanLine[R.Top + Y];
      DstRow := New.ScanLine[Y];
      for X := 0 to W - 1 do
        DstRow[X] := SrcRow[R.Left + X];
    end;
    FAlphaMask.Free;
    FAlphaMask := New;
    // prostokat dziur z nowej maski (nie cale zdjecie - wolne odrysowanie)
    RecalcAlphaDirtyRect;
  except
    New.Free;
    raise;
  end;
end;

procedure TfrmMain.AlphaResize(NewW, NewH: Integer);
var
  Src: TBitmap;
  W, H, Y, X, SX, SY: Integer;
  New: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if FAlphaMask = nil then Exit;
  if (NewW < 1) or (NewH < 1) then Exit;
  if (NewW = FAlphaMask.Width) and (NewH = FAlphaMask.Height) then Exit;
  Src := FAlphaMask;
  W := Src.Width;
  H := Src.Height;
  New := TBitmap.Create;
  try
    New.PixelFormat := pf8bit;
    New.SetSize(NewW, NewH);
    for Y := 0 to NewH - 1 do
    begin
      SY := Y * H div NewH;
      SrcRow := Src.ScanLine[SY];
      DstRow := New.ScanLine[Y];
      for X := 0 to NewW - 1 do
      begin
        SX := X * W div NewW;
        DstRow[X] := SrcRow[SX];
      end;
    end;
    FAlphaMask.Free;
    FAlphaMask := New;
    // prostokat dziur z nowej maski (nie cale zdjecie - wolne odrysowanie)
    RecalcAlphaDirtyRect;
  except
    New.Free;
    raise;
  end;
end;

{ UWAGA - ProtResizeCrop (fMain.pas:6945) musi utrzymywac identyczna geometrie
  z ImageResizeCrop (uTransform.pas:153-159), bo obraz wyznacza
  przeksztalcenie. Obie licza ExcessW/ExcessH i mapuja Corner tak samo - przy
  rozbieznosci maska przestaje dostawac ten sam kadr co obraz. }
{ Jedyna brama dla "FBitmap ma teraz inny rozmiar". Wywolywana JAWNIE z kazdego
  miejsca, ktore realnie zmienia wymiary - obrot 90 (zamiana osi), kadrowanie,
  resize, resize z przycieciem, prostowanie skanu, makro.
  Celowo NIE w FinishEffect: maska potrzebuje kata/geometrii, ktore zna tylko
  miejsce wywolania, a FinishEffect dostaje tylko nazwe operacji i czas.
  Dlatego wrappery Prot*/Alpha* stoją obok wywolan, a ta funkcja zamyka wylacznie
  to, co wspolne: przeliczenie zoomu i geometrii PaintBox.
  Uwaga: ROT180 i FLIP sa tu swiadomie pominiete - nie zmieniaja wymiarow
  (podwojna zamiana osi / odbicie), a UpdateZoomFit zresetowalby zoom,
  ktorego uzytkownik nie zmienial. Maske i tak odswieza FinishEffect. }
procedure TfrmMain.NotifyBitmapResized;
begin
  UpdateZoomFit;
end;

procedure TfrmMain.DrawTransparencyChecker(Canvas: TCanvas; const ViewR: TRect);
begin
  DrawCheckerRect(Canvas, ViewR, -ViewR.Left, -ViewR.Top);
end;

// Oslona poza prostokatem, ktory zostanie po Przytnij do zaznaczenia (elipsa
// i lasso: prostokat je obejmujacy). Cztery pasy przyciemnione o polowe przez
// AlphaBlend z jednego czarnego piksela; wspolrzedne jak w DrawSelectionGrid.
procedure TfrmMain.DrawCropShade(Canvas: TCanvas; const ViewR: TRect);
var
  Sel, R: TRect;
  W, H: Integer;
  BF: TBlendFunction;
  Dot: Vcl.Graphics.TBitmap;

  procedure Shade(AL, AT, AR, AB: Integer);
  begin
    AL := EnsureRange(AL, 0, W);
    AR := EnsureRange(AR, 0, W);
    AT := EnsureRange(AT, 0, H);
    AB := EnsureRange(AB, 0, H);
    if (AR > AL) and (AB > AT) then
      Winapi.Windows.AlphaBlend(Canvas.Handle, AL, AT, AR - AL, AB - AT,
        Dot.Canvas.Handle, 0, 0, 1, 1, BF);
  end;

begin
  Sel := FSelection.ClampedRect(FBitmap.Width, FBitmap.Height);
  if (Sel.Right < Sel.Left) or (Sel.Bottom < Sel.Top) then Exit;
  // ClampedRect ma krawedzie wlacznie
  R := Rect(Round(Sel.Left * FZoomFactor) - ViewR.Left,
    Round(Sel.Top * FZoomFactor) - ViewR.Top,
    Round((Sel.Right + 1) * FZoomFactor) - ViewR.Left,
    Round((Sel.Bottom + 1) * FZoomFactor) - ViewR.Top);
  W := ViewR.Right - ViewR.Left;
  H := ViewR.Bottom - ViewR.Top;
  BF.BlendOp := AC_SRC_OVER;
  BF.BlendFlags := 0;
  BF.SourceConstantAlpha := 128;
  BF.AlphaFormat := 0;
  Dot := Vcl.Graphics.TBitmap.Create;
  try
    Dot.PixelFormat := pf24bit;
    Dot.SetSize(1, 1);
    Dot.Canvas.Pixels[0, 0] := clBlack;
    Shade(0, 0, W, R.Top);
    Shade(0, R.Bottom, W, H);
    Shade(0, R.Top, R.Left, R.Bottom);
    Shade(R.Right, R.Top, W, R.Bottom);
  finally
    Dot.Free;
  end;
end;

procedure TfrmMain.DrawSelectionGrid(Canvas: TCanvas; const ViewR: TRect);
const
  cGold = 0.381966;   // 1 - 1/phi
var
  L, T, R, B, Pass: Integer;
  Fx: array of Double;

  procedure Seg(X1, Y1, X2, Y2: Integer);
  begin
    Canvas.MoveTo(X1, Y1);
    Canvas.LineTo(X2, Y2);
  end;

  procedure Lines;
  var
    F: Double;
  begin
    if gSelGrid = 3 then
    begin
      Seg(L, T, R, B);
      Seg(R, T, L, B);
      Exit;
    end;
    for F in Fx do
    begin
      Seg(L + Round((R - L) * F), T, L + Round((R - L) * F), B);
      Seg(L, T + Round((B - T) * F), R, T + Round((B - T) * F));
    end;
  end;

begin
  L := Round(Min(FSelection.X1, FSelection.X2) * FZoomFactor) - ViewR.Left;
  R := Round(Max(FSelection.X1, FSelection.X2) * FZoomFactor) - ViewR.Left;
  T := Round(Min(FSelection.Y1, FSelection.Y2) * FZoomFactor) - ViewR.Top;
  B := Round(Max(FSelection.Y1, FSelection.Y2) * FZoomFactor) - ViewR.Top;
  if (R - L < 6) or (B - T < 6) then Exit;
  case gSelGrid of
    1: Fx := [1 / 3, 2 / 3];
    2: Fx := [cGold, 1 - cGold];
  end;
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Width := 1;
  for Pass := 0 to 1 do
  begin
    if Pass = 0 then
    begin
      Canvas.Pen.Color := clBlack;
      Canvas.Pen.Style := psSolid;
    end
    else
    begin
      Canvas.Pen.Color := clWhite;
      Canvas.Pen.Style := psDot;
    end;
    Lines;
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsSolid;
end;

procedure TfrmMain.DrawProtMaskOverlay(Canvas: TCanvas; const ViewR: TRect);
var
  Y1, Y2, X1, X2: Integer;
  RRect: TRect;
  Y, X, SY: Integer;
  P: PByte;
  Line: PRGBTripleArray;
begin
  if FProtMask = nil then Exit;
  if (FProtMask.Width <> FBitmap.Width) or
     (FProtMask.Height <> FBitmap.Height) then Exit;
  if (FProtDirtyRect.Right <= FProtDirtyRect.Left) or
     (FProtDirtyRect.Bottom <= FProtDirtyRect.Top) then Exit;
  RRect := FProtDirtyRect;

  // Kreskowanie ukośne - wzór maski w Photoshopie. Rysujemy tylko prostokąt
  // otaczający chronione piksele (FProtDirtyRect) w widocznej czesci.
  Y1 := Max(ViewR.Top, Trunc(RRect.Top * FZoomFactor));
  Y2 := Min(ViewR.Bottom, Trunc(RRect.Bottom * FZoomFactor));
  X1 := Max(ViewR.Left, Trunc(RRect.Left * FZoomFactor));
  X2 := Min(ViewR.Right, Trunc(RRect.Right * FZoomFactor));
  if (X2 <= X1) or (Y2 <= Y1) then Exit;
  // Kreski wpisywane wprost w piksele widoku (2026-12-15, przeglad Neona):
  // wczesniej osobny FillRect pedzlem bsBDiagonal na kazdy ciagly kawalek
  // maski - przy masce z rozdzki na zaszumionym zdjeciu setki tysiecy wywolan
  // GDI na jedno odswiezenie. Wzor jak bsBDiagonal (co 8 px), liczony od
  // wspolrzednych PaintBoxa, wiec przypiety do obrazu przy przewijaniu.
  if (FBacking = nil) or (Canvas <> FBacking.Canvas) or
     (FBacking.PixelFormat <> pf24bit) then Exit;
  for Y := Y1 to Y2 - 1 do
  begin
    SY := Trunc(Y / FZoomFactor);
    P := FProtMask.ScanLine[SY];
    Line := FBacking.ScanLine[Y - ViewR.Top];
    for X := X1 to X2 - 1 do
      if (((X + Y) and 7) = 7) and (P[Trunc(X / FZoomFactor)] <> 0) then
      begin
        Line[X - ViewR.Left].B := 0;
        Line[X - ViewR.Left].G := 0;
        Line[X - ViewR.Left].R := 255;
      end;
  end;
end;

procedure TfrmMain.EnsureObjMask;
begin
  if (FObjMaskW = FBitmap.Width) and (FObjMaskH = FBitmap.Height) and
     (FObjMask <> nil) then Exit;
  FObjMask := nil;   // nowa tablica jest wyzerowana
  FObjMaskW := FBitmap.Width;
  FObjMaskH := FBitmap.Height;
  FObjMaskRect := Rect(0, 0, 0, 0);
  FObjMaskHasPixels := False;
  SetLength(FObjMask, FObjMaskW * FObjMaskH);
end;

procedure TfrmMain.ClearObjMask;
begin
  FObjMask := nil;
  FObjMaskW := 0;
  FObjMaskH := 0;
  FObjMaskRect := Rect(0, 0, 0, 0);
  ClearShadowSamples;
  DropShadow;
  if not FObjMaskHasPixels then Exit;
  FObjMaskHasPixels := False;
  PaintBox.Invalidate;
end;

// Zamalowanie: polprzezroczysty rozowy z bialo-czarnym konturem 2 px, widoczny
// na kazdym tle. Kolumny obrazu policzone raz dla calego wiersza widoku.
procedure TfrmMain.DrawObjMaskOverlay(Canvas: TCanvas; const ViewR: TRect);
var
  X1, X2, Y1, Y2, X, Y, K, SX, SY: Integer;
  Cols: TArray<Integer>;
  Rows: array[-2..2] of Integer;
  Line: PRGBTripleArray;
  V: Byte;

  // zamalowany piksel widoku; ADx, ADy = -2..2 od biezacego
  function Painted(ADx, ADy: Integer): Boolean;
  var
    Col: Integer;
  begin
    Col := Cols[X - X1 + 2 + ADx];
    Result := (Col >= 0) and (Rows[ADy] >= 0) and
      (FObjMask[Rows[ADy] + Col] <> 0);
  end;

begin
  if (not FObjMaskHasPixels) or (FObjMaskW <> FBitmap.Width) or
     (FObjMaskH <> FBitmap.Height) then Exit;
  if (FBacking = nil) or (Canvas <> FBacking.Canvas) or
     (FBacking.PixelFormat <> pf24bit) then Exit;
  Y1 := Max(ViewR.Top, Trunc(FObjMaskRect.Top * FZoomFactor) - 3);
  Y2 := Min(ViewR.Bottom, Trunc(FObjMaskRect.Bottom * FZoomFactor) + 3);
  X1 := Max(ViewR.Left, Trunc(FObjMaskRect.Left * FZoomFactor) - 3);
  X2 := Min(ViewR.Right, Trunc(FObjMaskRect.Right * FZoomFactor) + 3);
  if (X2 <= X1) or (Y2 <= Y1) then Exit;

  SetLength(Cols, X2 - X1 + 4);
  for X := X1 - 2 to X2 + 1 do
  begin
    SX := Floor(X / FZoomFactor);
    if (SX < 0) or (SX >= FObjMaskW) then SX := -1;
    Cols[X - X1 + 2] := SX;
  end;
  for Y := Y1 to Y2 - 1 do
  begin
    for K := -2 to 2 do
    begin
      SY := Floor((Y + K) / FZoomFactor);
      if (SY < 0) or (SY >= FObjMaskH) then
        Rows[K] := -1
      else
        Rows[K] := SY * FObjMaskW;
    end;
    Line := FBacking.ScanLine[Y - ViewR.Top];
    for X := X1 to X2 - 1 do
      if Painted(0, 0) then
      begin
        Line[X - ViewR.Left].R := (Line[X - ViewR.Left].R + 255) shr 1;
        Line[X - ViewR.Left].G := Line[X - ViewR.Left].G shr 1;
        Line[X - ViewR.Left].B := (Line[X - ViewR.Left].B + 170) shr 1;
      end
      else if Painted(-1, 0) or Painted(1, 0) or Painted(0, -1) or Painted(0, 1) or
        Painted(-2, 0) or Painted(2, 0) or Painted(0, -2) or Painted(0, 2) then
      begin
        if (((X + Y) shr 2) and 1) = 0 then
          V := 255
        else
          V := 0;
        Line[X - ViewR.Left].R := V;
        Line[X - ViewR.Left].G := V;
        Line[X - ViewR.Left].B := V;
      end;
  end;
end;

// Esc w trakcie liczenia. Najmlodszy bit = klawisz nacisniety od poprzedniego
// pytania, wiec krotkie nacisniecie tez jest widoczne.
// Zajrzenie do kolejki (bez zdejmowania i tylko klawisze i mysz) mowi Windows,
// ze program zyje: bez tego po 5 s okno dostawalo "Nie odpowiada".
function TfrmMain.ObjRemoveStopped: Boolean;
var
  M: TMsg;
begin
  PeekMessage(M, 0, 0, 0, PM_NOREMOVE or (QS_INPUT shl 16));
  if (GetAsyncKeyState(VK_ESCAPE) <> 0) and Application.Active then
    FObjStop := True;
  Result := FObjStop;
end;

procedure TfrmMain.RunObjectRemoval;
var
  Res: TObjectRemovalResult;
  Hole, Marks: TBytes;
  MarkRect: TRect;
  NoDate, Plain: Boolean;
  R: TRect;
  Y, W, H: Integer;
  SW: TStopwatch;
  M: TMsg;
begin
  if FObjRemoving or (not FObjMaskHasPixels) then Exit;
  if (FObjMaskW <> FBitmap.Width) or (FObjMaskH <> FBitmap.Height) then Exit;
  R := FObjMaskRect;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit;

  SW := TStopwatch.StartNew;
  NoDate := False;
  Res := orrCancelled;
  FObjStop := False;
  GetAsyncKeyState(VK_ESCAPE);   // zeruje wczesniejsze nacisniecie
  FObjRemoving := True;
  Screen.Cursor := crHourGlass;
  try
    try
      SetLength(Hole, W * H);
      for Y := 0 to H - 1 do
        Move(FObjMask[(R.Top + Y) * FObjMaskW + R.Left], Hole[Y * W], W);
      // "Tylko data": z zamalowania zostaja same znaki
      Plain := False;
      if FObjDateOnly then
      begin
        NoDate := not FindMarks(FBitmap, Hole, R, Marks, MarkRect, Plain);
        if not NoDate then
        begin
          Hole := Marks;
          R := MarkRect;
        end;
      end;
      if not NoDate then
      begin
        // stan wstepny (bez nazwy): przerwanie nie zostawia kroku Cofnij
        UndoPush(FBitmap);
        if Plain then
        begin
          // gladkie tlo pod napisem (tablica, szyld): kolor z brzegu znakow
          FillPlain(FBitmap, Hole, R, FProtMask, FAlphaMask);
          Res := orrOk;
        end
        else
          Res := RemoveObject(FBitmap, Hole, R, FProtMask, FAlphaMask, ObjRemoveStopped);
      end;
    except
      on EOutOfMemory do
        Res := orrTooLarge;   // obraz i zamalowanie bez zmian
    end;
  finally
    Screen.Cursor := crDefault;
    FObjRemoving := False;
  end;
  // Klawisze i klikniecia z czasu liczenia przepadaja: Esc skasowalby
  // zamalowanie, klikniecie domalowaloby nowe.
  while PeekMessage(M, 0, WM_KEYFIRST, WM_KEYLAST, PM_REMOVE) do ;
  while PeekMessage(M, 0, WM_MOUSEFIRST, WM_MOUSELAST, PM_REMOVE) do ;

  if NoDate then
  begin
    // zamalowanie zostaje: mozna je poprawic albo wylaczyc pole
    FotoMessageDlg(T('No date found in the painted area.'),
      mtInformation, [mbOK], mbOK);
    Exit;
  end;

  case Res of
    orrOk:
    begin
      UndoCommit(T('Object removal'));
      ClearObjMask;
      InvalidatePreviewCache;
      FDirty := True;
      UpdateCaption;
      PaintBox.Invalidate;
      SetOperationInfo(T('Object removal'), SW.Elapsed.TotalSeconds);
    end;
    orrNothingPainted:
      ClearObjMask;   // wszystko starte albo pod maska ochronna
    orrTooLittleBg:
      FotoMessageDlg(T('Too little background to fill the area.'),
        mtInformation, [mbOK], mbOK);
    orrTooLarge:
      FotoMessageDlg(T('The painted area is too large to process in 32-bit mode.'),
        mtInformation, [mbOK], mbOK);
  end;
end;

// Polowa szerokosci brzegu w pikselach: suwak 100 = 1/10 dluzszego boku.
function TfrmMain.ShadowHalf(AWidth, AHeight: Integer): Double;
begin
  Result := Max(2.0, ShadowEdge * Max(AWidth, AHeight) / 1000);
end;

procedure TfrmMain.DropShadowSmall;
begin
  FreeAndNil(FShadowSmall);
  FreeAndNil(FShadowSmallSrc);
  FreeAndNil(FShadowView);
end;

procedure TfrmMain.DropShadow;
begin
  if FShadowTimer <> nil then
    FShadowTimer.Enabled := False;
  FShadowEdgeDirty := False;
  FShadowMarksDirty := False;
  FShadowPowerDirty := False;
  FShadowMarksNew := False;
  FreeAndNil(FShadow);
  DropShadowSmall;
end;

// Podglad: usuniety cien jest ostatnim krokiem historii i jeszcze sie zmienia.
function TfrmMain.ShadowLive: Boolean;
begin
  Result := (FShadow <> nil) and (UndoPos = FShadowPos) and
    not UndoCanRedo and (UndoTopName = T('Shadow removal'));
end;

// Po usunieciu cienia zrobiono juz inna poprawke: zamalowanie i probki
// nalezaly do tamtego cienia.
function TfrmMain.ShadowStale: Boolean;
begin
  Result := (FShadow <> nil) and (UndoPos > FShadowPos);
end;

// Zamalowanie, z ktorego jeszcze nic nie wyniklo
function TfrmMain.ObjMaskPending: Boolean;
begin
  Result := FObjMaskHasPixels and not ShadowLive and not ShadowStale;
end;

// Na ekranie (i w historii) jest wynik z oryginalu przy biezacych ustawieniach.
function TfrmMain.ShadowFresh: Boolean;
begin
  Result := ShadowLive and not FShadowMarksDirty and not FShadowEdgeDirty and
    not FShadowPowerDirty;
end;

function TfrmMain.ShadowCanShow: Boolean;
begin
  Result := ShadowReady and not ShadowFresh;
end;

function TfrmMain.ShadowViewShown: Boolean;
begin
  Result := (FShadowView <> nil) and (UndoPos = FShadowViewPos);
end;

// Zamalowanie widac, dopoki nie ma go w wyniku; potem zaslanialoby wynik.
function TfrmMain.ObjMaskShown: Boolean;
begin
  if not FObjMaskHasPixels or ShadowStale then Exit(False);
  Result := FShadowMarksNew or not (ShadowLive or ShadowViewShown);
  if FActiveTool is TObjectRemoveTool then
    Result := Result or TObjectRemoveTool(FActiveTool).FStrokeActive;
end;

// ABmp: caly obraz albo jego mala kopia; maski w tej samej wielkosci.
procedure TfrmMain.ApplyShadow(ARemover: TShadowRemover; ABmp: TBitmap);

  // nil, gdy maski nie ma albo nie pasuje do obrazu; AOwned: do zwolnienia
  function MaskFor(AMask: TBitmap; out AOwned: Boolean): TBitmap;
  var
    X, Y: Integer;
    Src, Dst: PByte;
  begin
    Result := nil;
    AOwned := False;
    if AMask = nil then Exit;
    if (AMask.Width <> FBitmap.Width) or (AMask.Height <> FBitmap.Height) then Exit;
    if (AMask.Width = ABmp.Width) and (AMask.Height = ABmp.Height) then
      Exit(AMask);
    Result := TBitmap.Create;
    AOwned := True;
    Result.PixelFormat := pf8bit;
    Result.SetSize(ABmp.Width, ABmp.Height);
    for Y := 0 to ABmp.Height - 1 do
    begin
      Src := AMask.ScanLine[MulDiv(Y, AMask.Height, ABmp.Height)];
      Dst := Result.ScanLine[Y];
      for X := 0 to ABmp.Width - 1 do
        Dst[X] := Src[MulDiv(X, AMask.Width, ABmp.Width)];
    end;
  end;

var
  Prot, Alph: TBitmap;
  OwnProt, OwnAlph: Boolean;
begin
  Prot := MaskFor(FProtMask, OwnProt);
  Alph := MaskFor(FAlphaMask, OwnAlph);
  try
    ARemover.Apply(ABmp, FRetouchStrength, Prot, Alph);
  finally
    if OwnProt then Prot.Free;
    if OwnAlph then Alph.Free;
  end;
end;

procedure TfrmMain.ShowShadowProblem(ARes: TShadowResult);
begin
  if ARes = srTooLittleLight then
    FotoMessageDlg(T('Too little lit area around the shadow.'),
      mtInformation, [mbOK], mbOK)
  else if ARes = srBadSamples then
    FotoMessageDlg(T('Take each pair of samples from the same surface: first in the light, then in the shadow.'),
      mtInformation, [mbOK], mbOK);
end;

// Wszystkie pary i odcinki od nowa, z obrazu zapamietanego w ARemover (caly
// albo mala kopia, stad jego wielkosc).
function TfrmMain.MeasureShadowSamples(ARemover: TShadowRemover;
  AWidth, AHeight: Integer): TShadowResult;
var
  Pairs, Lines: TArray<Double>;
  I: Integer;
  KX, KY: Double;
begin
  KX := AWidth / FBitmap.Width;
  KY := AHeight / FBitmap.Height;
  SetLength(Pairs, Length(FShadowPts) div 2 * 4);   // bez niepelnej pary
  for I := 0 to Length(Pairs) div 2 - 1 do
  begin
    Pairs[I * 2] := (FShadowPts[I].X + 0.5) * KX - 0.5;
    Pairs[I * 2 + 1] := (FShadowPts[I].Y + 0.5) * KY - 0.5;
  end;
  SetLength(Lines, Length(FShadowLines) * 2);
  for I := 0 to High(FShadowLines) do
  begin
    Lines[I * 2] := (FShadowLines[I].X + 0.5) * KX - 0.5;
    Lines[I * 2 + 1] := (FShadowLines[I].Y + 0.5) * KY - 0.5;
  end;
  Result := ARemover.SetSamples(Pairs, Lines, FShadowReach / 100,
    ShadowHalf(AWidth, AHeight), ObjRemoveStopped);
end;

// Zamalowanie od nowa, zawsze ze zdjecia sprzed usuniecia cienia. Nowy wynik
// zastepuje poprzedni dopiero, gdy sie udal.
function TfrmMain.MeasureShadowPaint(ALive: Boolean): TShadowResult;
var
  Mask: TBytes;
  R: TRect;
  Y, W, H: Integer;
  Before: TBitmap;
  Next: TShadowRemover;
begin
  R := FObjMaskRect;
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit(srNothingPainted);
  Before := FBitmap;
  if ALive then
    Before := UndoPeekTop;
  if Before = nil then Exit(srCancelled);
  SetLength(Mask, W * H);
  for Y := 0 to H - 1 do
    Move(FObjMask[(R.Top + Y) * FObjMaskW + R.Left], Mask[Y * W], W);
  Next := TShadowPainter.Create;
  try
    Result := Next.Prepare(Before, Mask, R,
      ShadowHalf(FBitmap.Width, FBitmap.Height), ObjRemoveStopped);
    if Result = srOk then
    begin
      if ALive then
        FBitmap.Assign(Before);
      FreeAndNil(FShadow);
      FShadow := Next;
      Next := nil;
    end;
  finally
    Next.Free;
  end;
end;

// Liczy na oryginale: za pierwszym razem dodaje krok historii, potem poprawia
// ten sam.
function TfrmMain.UpdateShadow: Boolean;
var
  Res: TShadowResult;
  SW: TStopwatch;
  M: TMsg;
  Live, Measure, NoMemory: Boolean;
begin
  Result := False;
  if FShadowTimer <> nil then
    FShadowTimer.Enabled := False;
  if FObjRemoving or not ShadowReady then Exit;
  SW := TStopwatch.StartNew;
  Live := ShadowLive;
  Measure := not Live or FShadowMarksDirty or FShadowEdgeDirty;
  Res := srOk;
  NoMemory := False;
  try
    if Measure then
    begin
      FObjStop := False;
      GetAsyncKeyState(VK_ESCAPE);   // zeruje wczesniejsze nacisniecie
      FObjRemoving := True;
      Screen.Cursor := crHourGlass;
      try
        if FShadowBySamples then
        begin
          if not Live then
          begin
            FreeAndNil(FShadow);
            FShadow := TShadowRemover.Create;
            FShadow.TakeImage(FBitmap);
          end;
          if Live and not FShadowMarksDirty then
            Res := FShadow.RecomputeSamples(FShadowReach / 100,
              ShadowHalf(FBitmap.Width, FBitmap.Height), ObjRemoveStopped)
          else
            Res := MeasureShadowSamples(FShadow, FBitmap.Width, FBitmap.Height);
        end
        else if Live and not FShadowMarksDirty then
          Res := FShadow.Recompute(ShadowHalf(FBitmap.Width, FBitmap.Height),
            ObjRemoveStopped)
        else
          Res := MeasureShadowPaint(Live);
      finally
        Screen.Cursor := crDefault;
        FObjRemoving := False;
      end;
      // klawisze z czasu liczenia przepadaja (Esc tylko je przerwal)
      while PeekMessage(M, 0, WM_KEYFIRST, WM_KEYLAST, PM_REMOVE) do ;
    end;
    if Res = srOk then
    begin
      if not Live then
        UndoPush(FBitmap);
      ApplyShadow(FShadow, FBitmap);
    end;
  except
    on EOutOfMemory do
      NoMemory := True;
  end;

  if NoMemory or (Res <> srOk) then
  begin
    // obraz zostaje taki, jaki byl; nastepnym razem policzy sie wszystko
    if Live then
    begin
      FShadowMarksDirty := True;
      FShadowEdgeDirty := False;
    end
    else
      FreeAndNil(FShadow);
    if NoMemory then
    begin
      if FShadowBySamples then
        FotoMessageDlg(T('The image is too large to process in 32-bit mode.'),
          mtInformation, [mbOK], mbOK)
      else
        FotoMessageDlg(T('The painted area is too large to process in 32-bit mode.'),
          mtInformation, [mbOK], mbOK);
    end
    else if Res = srNothingPainted then
      CancelShadow   // wszystko starte
    else
      ShowShadowProblem(Res);
    PaintBox.Invalidate;
    Exit;
  end;
  if not Live then
  begin
    UndoCommit(T('Shadow removal'));
    FShadowPos := UndoPos;
  end;
  FShadowMarksDirty := False;
  FShadowEdgeDirty := False;
  FShadowPowerDirty := False;
  FShadowMarksNew := False;
  FreeAndNil(FShadowView);   // na ekranie znow oryginal
  InvalidatePreviewCache;
  FDirty := True;
  UpdateCaption;
  PaintBox.Invalidate;
  if Measure then
    SetOperationInfo(T('Shadow removal'), SW.Elapsed.TotalSeconds);
  Result := True;
end;

// Zamalowanie, punkt albo odcinek dodany lub usuniety. Nic sie nie liczy:
// czeka na Pokaz efekt albo ruch suwaka. Bez zadnej pary probek wraca zdjecie
// z cieniem.
procedure TfrmMain.ShadowMarksChanged;
begin
  PaintBox.Invalidate;
  if FShadowBySamples and (Length(FShadowPts) = 0) then
  begin
    if ShadowLive then
      RevertShadow
    else
      DropShadow;
    Exit;
  end;
  FShadowMarksDirty := True;
  FShadowSmallMarks := True;
  FShadowMarksNew := True;
end;

// Cofa podglad, a zamalowanie i probki zostaja.
procedure TfrmMain.RevertShadow;
begin
  if not ShadowLive then Exit;
  DropShadow;
  UndoOneStep;
end;

// Esc i Wyczysc: rezygnacja z podgladu i ze wszystkiego, co zaznaczono.
procedure TfrmMain.CancelShadow;
begin
  RevertShadow;
  ClearObjMask;
end;

procedure TfrmMain.ClearShadowSamples;
var
  Had: Boolean;
begin
  Had := ShadowMarked;
  FShadowPts := nil;
  FShadowLines := nil;
  FShadowDrag := False;
  if not Had then Exit;
  // nowe punkty to juz nastepny cien, a nie poprawka tego
  DropShadow;
  PaintBox.Invalidate;
end;

function TfrmMain.GetShadowEdge: Integer;
begin
  Result := FShadowEdges[FShadowBySamples];
end;

function TfrmMain.GetShadowReady: Boolean;
begin
  if ShadowStale then Exit(False);
  if FShadowBySamples then
    Result := (Length(FShadowPts) >= 2) and
      (FShadowPtsW = FBitmap.Width) and (FShadowPtsH = FBitmap.Height)
  else
    Result := FObjMaskHasPixels and
      (FObjMaskW = FBitmap.Width) and (FObjMaskH = FBitmap.Height);
end;

function TfrmMain.GetShadowMarked: Boolean;
begin
  Result := (FShadowPts <> nil) or (FShadowLines <> nil);
end;

procedure TfrmMain.SetShadowBySamples(AValue: Boolean);
begin
  if AValue = FShadowBySamples then Exit;
  if FActiveToolKind <> tkShadowRemove then
  begin
    FShadowBySamples := AValue;
    Exit;
  end;
  FActiveTool.Deactivate;
  FShadowBySamples := AValue;
  if AValue then
    FActiveTool := TShadowSampleTool.Create(Self)
  else
    FActiveTool := TObjectRemoveTool.Create(Self);
  FActiveTool.Activate;
end;

procedure TfrmMain.SetShadowReach(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 100);
  if AValue = FShadowReach then Exit;
  FShadowReach := AValue;
  if not FShadowBySamples then Exit;
  FShadowEdgeDirty := True;
  FShadowSmallEdge := True;
  ShadowChanged;
end;

// Swiatlo: zolty kwadrat z czarna obwodka, cien: czarny z zolta. Odcinki jak
// linia zagniecenia w Naprawie starej odbitki.
procedure TfrmMain.DrawShadowSamples(Canvas: TCanvas; const ViewR: TRect);
var
  I, X, Y, Half: Integer;

  function ViewX(AX: Integer): Integer;
  begin
    Result := Round((AX + 0.5) * FZoomFactor) - ViewR.Left;
  end;

  function ViewY(AY: Integer): Integer;
  begin
    Result := Round((AY + 0.5) * FZoomFactor) - ViewR.Top;
  end;

begin
  if (FShadowPtsW <> FBitmap.Width) or (FShadowPtsH <> FBitmap.Height) then Exit;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Mode := pmCopy;
  for I := 0 to Length(FShadowLines) div 2 - 1 do
  begin
    Canvas.Pen.Width := 3;
    Canvas.Pen.Color := clBlack;
    Canvas.MoveTo(ViewX(FShadowLines[I * 2].X), ViewY(FShadowLines[I * 2].Y));
    Canvas.LineTo(ViewX(FShadowLines[I * 2 + 1].X), ViewY(FShadowLines[I * 2 + 1].Y));
    Canvas.Pen.Width := 1;
    Canvas.Pen.Color := clYellow;
    Canvas.MoveTo(ViewX(FShadowLines[I * 2].X), ViewY(FShadowLines[I * 2].Y));
    Canvas.LineTo(ViewX(FShadowLines[I * 2 + 1].X), ViewY(FShadowLines[I * 2 + 1].Y));
  end;
  Half := MulDiv(5, CurrentPPI, 96);
  Canvas.Brush.Style := bsSolid;
  for I := 0 to High(FShadowPts) do
  begin
    X := ViewX(FShadowPts[I].X);
    Y := ViewY(FShadowPts[I].Y);
    // zewnetrzna obwodka w barwie srodka, widoczna na kazdym tle
    Canvas.Pen.Width := 1;
    if Odd(I) then
    begin
      Canvas.Brush.Color := clBlack;
      Canvas.Pen.Color := clBlack;
    end
    else
    begin
      Canvas.Brush.Color := clYellow;
      Canvas.Pen.Color := clYellow;
    end;
    Canvas.Rectangle(X - Half - 1, Y - Half - 1, X + Half + 2, Y + Half + 2);
    if Odd(I) then
      Canvas.Pen.Color := clYellow
    else
      Canvas.Pen.Color := clBlack;
    Canvas.Rectangle(X - Half, Y - Half, X + Half + 1, Y + Half + 1);
  end;
end;

// Pokaz efekt: wynik z oryginalu, zamalowanie i probki zostaja do poprawek.
procedure TfrmMain.ShowShadowEffect;
begin
  if ShadowCanShow then
    UpdateShadow;
end;

// Zastosuj i Enter: wynik zostaje na stale, nastepne zamalowanie albo probki
// dotycza juz nastepnego cienia. Czego nie policzono na oryginale, liczy teraz.
procedure TfrmMain.RunShadowRemoval;
begin
  if FObjRemoving or not ShadowReady then Exit;
  if not ShadowFresh and not UpdateShadow then Exit;
  ClearObjMask;
  PaintBox.Invalidate;
end;

procedure TfrmMain.SetShadowEdge(AValue: Integer);
begin
  AValue := EnsureRange(AValue, 1, 100);
  if AValue = ShadowEdge then Exit;
  FShadowEdges[FShadowBySamples] := AValue;
  FShadowEdgeDirty := True;
  FShadowSmallEdge := True;
  ShadowChanged;
end;

// Ruszony suwak: wynik na malej kopii. Sila dziala w trakcie przesuwania,
// brzeg i zasieg po krotkiej chwili bez ruchu.
procedure TfrmMain.ShadowChanged;
begin
  FShadowPowerDirty := True;
  if not ShadowReady then Exit;
  if FShadowTimer = nil then
  begin
    FShadowTimer := TTimer.Create(Self);
    FShadowTimer.Enabled := False;
    FShadowTimer.OnTimer := ShadowTimerTick;
  end;
  if FShadowSmallEdge or FShadowSmallMarks then
  begin
    FShadowTimer.Enabled := False;   // odliczanie od nowa
    FShadowTimer.Interval := 150;
  end
  else
    FShadowTimer.Interval := 30;
  FShadowTimer.Enabled := True;
end;

procedure TfrmMain.ShadowTimerTick(Sender: TObject);
begin
  FShadowTimer.Enabled := False;
  if FObjRemoving or not ShadowReady then Exit;
  UpdateShadowView;
end;

// Kopia zdjecia z cieniem wielkosci ekranu i pomiar cienia na niej, tymi
// samymi obliczeniami co na oryginale.
function TfrmMain.MeasureShadowSmall(ABefore: TBitmap): TShadowResult;
const
  cSmallMin = 500;    // dluzszy bok kopii
  cSmallMax = 800;    // 1200 liczylo sie do dwoch razy dluzej
var
  Side, Big, W, H, X, Y, SY: Integer;
  Mask: TBytes;
  Half: Double;
begin
  if FShadowSmallSrc = nil then
  begin
    Big := Max(ABefore.Width, ABefore.Height);
    Side := Min(Big, EnsureRange(Round(Big * FZoomFactor), cSmallMin, cSmallMax));
    FShadowSmallSrc := TBitmap.Create;
    FShadowSmallSrc.PixelFormat := pf24bit;
    FShadowSmallSrc.SetSize(Max(1, MulDiv(ABefore.Width, Side, Big)),
      Max(1, MulDiv(ABefore.Height, Side, Big)));
    HalftoneStretch(FShadowSmallSrc.Canvas,
      Rect(0, 0, FShadowSmallSrc.Width, FShadowSmallSrc.Height), ABefore);
    FreeAndNil(FShadowSmall);
  end;
  W := FShadowSmallSrc.Width;
  H := FShadowSmallSrc.Height;
  Half := ShadowHalf(W, H);
  Result := srOk;
  if (FShadowSmall <> nil) and not FShadowSmallMarks then
  begin
    if FShadowSmallEdge then
      if FShadowBySamples then
        Result := FShadowSmall.RecomputeSamples(FShadowReach / 100, Half,
          ObjRemoveStopped)
      else
        Result := FShadowSmall.Recompute(Half, ObjRemoveStopped);
    Exit;
  end;
  FreeAndNil(FShadowSmall);
  if FShadowBySamples then
  begin
    FShadowSmall := TShadowRemover.Create;
    FShadowSmall.TakeImage(FShadowSmallSrc);
    Exit(MeasureShadowSamples(FShadowSmall, W, H));
  end;
  FShadowSmall := TShadowPainter.Create;
  SetLength(Mask, W * H);
  for Y := 0 to H - 1 do
  begin
    SY := MulDiv(2 * Y + 1, FObjMaskH, 2 * H);
    SY := Min(SY, FObjMaskH - 1);
    for X := 0 to W - 1 do
      Mask[Y * W + X] := FObjMask[SY * FObjMaskW +
        Min(MulDiv(2 * X + 1, FObjMaskW, 2 * W), FObjMaskW - 1)];
  end;
  Result := FShadowSmall.Prepare(FShadowSmallSrc, Mask, Rect(0, 0, W, H), Half,
    ObjRemoveStopped);
end;

// Wynik suwakow na ekranie. FBitmap i historia bez zmian; gdy sie nie uda,
// zostaje poprzedni widok, a komunikat pokaze dopiero Pokaz efekt.
procedure TfrmMain.UpdateShadowView;
var
  Before, View: TBitmap;
  BasePos: Integer;
  Res: TShadowResult;
begin
  Before := FBitmap;
  BasePos := UndoPos;
  if ShadowLive then
  begin
    Before := UndoPeekTop;
    BasePos := BasePos - 1;
  end;
  if Before = nil then Exit;
  if (FShadowSmallSrc <> nil) and (FShadowSmallPos <> BasePos) then
    DropShadowSmall;   // zdjecie zmienila juz inna poprawka
  FShadowSmallPos := BasePos;
  FObjStop := False;
  GetAsyncKeyState(VK_ESCAPE);
  View := nil;
  FObjRemoving := True;
  try
    try
      Res := MeasureShadowSmall(Before);
      if Res <> srOk then
        FreeAndNil(FShadowSmall)
      else
      begin
        FShadowSmallMarks := False;
        FShadowSmallEdge := False;
        View := TBitmap.Create;
        View.Assign(FShadowSmallSrc);
        ApplyShadow(FShadowSmall, View);
        FreeAndNil(FShadowView);
        FShadowView := View;
        View := nil;
        FShadowViewPos := UndoPos;
        FShadowMarksNew := False;
      end;
    except
      on EOutOfMemory do
        FreeAndNil(FShadowSmall);
    end;
  finally
    View.Free;
    FObjRemoving := False;
  end;
  PaintBox.Invalidate;
end;

// Mala kopia rozciagnieta na widoczna czesc obrazu.
procedure TfrmMain.DrawShadowView(const VisR: TRect);
var
  KX, KY: Double;
  S, D: TRect;
begin
  KX := FBitmap.Width * FZoomFactor / FShadowView.Width;
  KY := FBitmap.Height * FZoomFactor / FShadowView.Height;
  S := Rect(Floor(VisR.Left / KX), Floor(VisR.Top / KY),
    Min(FShadowView.Width, Ceil(VisR.Right / KX)),
    Min(FShadowView.Height, Ceil(VisR.Bottom / KY)));
  D := Rect(Round(S.Left * KX) - VisR.Left, Round(S.Top * KY) - VisR.Top,
    Round(S.Right * KX) - VisR.Left, Round(S.Bottom * KY) - VisR.Top);
  SetStretchBltMode(FBacking.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FBacking.Canvas.Handle, 0, 0, nil);
  Winapi.Windows.StretchBlt(FBacking.Canvas.Handle, D.Left, D.Top, D.Width,
    D.Height, FShadowView.Canvas.Handle, S.Left, S.Top, S.Width, S.Height,
    SRCCOPY);
end;

procedure TfrmMain.DrawCheckerRect(Canvas: TCanvas; const ScreenR: TRect;
  OffsetX, OffsetY: Integer);
var
  ClipR, R: TRect;
  Y1, Y2, X1, X2: Integer;
  SX, SY, SX0, SX1, SY0, SY1, IX, IY, LastIY, A: Integer;
  ColOf: TArray<Integer>;
  P: PByte;
  Line: PRGBTripleArray;
  V: Byte;
begin
  if FAlphaMask = nil then Exit;
  if (FAlphaMask.Width <> FBitmap.Width) or
     (FAlphaMask.Height <> FBitmap.Height) then Exit;
  // Brak dziur (pusty prostokąt) = zero kosztu.
  if (FAlphaDirtyRect.Right <= FAlphaDirtyRect.Left) or
     (FAlphaDirtyRect.Bottom <= FAlphaDirtyRect.Top) then Exit;

  // Klip do obszaru nieprawidłowego (ClipRect lub rect pierścienia). Maska
  // jest w koordynatach OBRAZU, rect w koordynatach PaintBox. Bez klipu każdy
  // repaint nadpisywał CAŁY skumulowany FAlphaDirtyRect i koszt rósł
  // z powierzchnią wymazywania ("wolna gumka"). +2 to margines zaokrągleń
  // (bezpieczny: nadmiar i tak jest przycinany przez region okna).
  ClipR := ScreenR;
  Y1 := Trunc(ClipR.Top / FZoomFactor);
  if Y1 < 0 then Y1 := 0;
  Y2 := Trunc(ClipR.Bottom / FZoomFactor) + 2;
  if Y2 > FBitmap.Height then Y2 := FBitmap.Height;
  X1 := Trunc(ClipR.Left / FZoomFactor);
  if X1 < 0 then X1 := 0;
  X2 := Trunc(ClipR.Right / FZoomFactor) + 2;
  if X2 > FBitmap.Width then X2 := FBitmap.Width;

  R := FAlphaDirtyRect;
  if R.Left < X1 then R.Left := X1;
  if R.Top < Y1 then R.Top := Y1;
  if R.Right > X2 then R.Right := X2;
  if R.Bottom > Y2 then R.Bottom := Y2;
  if (R.Right <= R.Left) or (R.Bottom <= R.Top) then Exit;

  // Szachownica wpisywana wprost w piksele widoku (2026-12-15, przeglad
  // Neona): wczesniej petla po pikselach OBRAZU i FillRect na kazdy kawalek
  // 8 px - przy pomniejszonym duzym zdjeciu z przezroczystoscia miliony
  // wywolan GDI na jedno odswiezenie. Pola nadal 8 x 8 px obrazu (bialy
  // i jasnoszary clSilver), tylko tam, gdzie maska alfa < 255.
  if (FBacking = nil) or (Canvas <> FBacking.Canvas) or
     (FBacking.PixelFormat <> pf24bit) then Exit;
  SX0 := Max(0, Round(R.Left * FZoomFactor) + OffsetX);
  SX1 := Min(FBacking.Width, Round(R.Right * FZoomFactor) + OffsetX);
  SY0 := Max(0, Round(R.Top * FZoomFactor) + OffsetY);
  SY1 := Min(FBacking.Height, Round(R.Bottom * FZoomFactor) + OffsetY);
  if (SX1 <= SX0) or (SY1 <= SY0) then Exit;
  SetLength(ColOf, SX1 - SX0);
  for SX := SX0 to SX1 - 1 do
  begin
    IX := Floor((SX - OffsetX + 0.5) / FZoomFactor);
    if (IX < R.Left) or (IX >= R.Right) then
      IX := -1;
    ColOf[SX - SX0] := IX;
  end;
  LastIY := -1;
  P := nil;
  for SY := SY0 to SY1 - 1 do
  begin
    IY := Floor((SY - OffsetY + 0.5) / FZoomFactor);
    if (IY < R.Top) or (IY >= R.Bottom) then Continue;
    if IY <> LastIY then
    begin
      P := FAlphaMask.ScanLine[IY];
      LastIY := IY;
    end;
    Line := FBacking.ScanLine[SY];
    for SX := SX0 to SX1 - 1 do
    begin
      IX := ColOf[SX - SX0];
      if (IX >= 0) and (P[IX] < 255) then
      begin
        if (((IX div 8) + (IY div 8)) and 1) = 0 then
          V := 255
        else
          V := 192;  // clSilver
        A := P[IX];   // miekki brzeg: obraz zmieszany z szachownica
        Line[SX].B := (Line[SX].B * A + V * (255 - A) + 127) div 255;
        Line[SX].G := (Line[SX].G * A + V * (255 - A) + 127) div 255;
        Line[SX].R := (Line[SX].R * A + V * (255 - A) + 127) div 255;
      end;
    end;
  end;
end;

// Wysokosc paska stanu z jego czcionki. Systemowy pasek sam dopasowalby
// wysokosc do czcionki przy WM_SIZE, ale VCL ten komunikat polyka, zeby pasek
// nie przesuwal sie wbrew Align (Vcl.ComCtrls.pas:7902-7907), i niczego nie
// liczy w zamian - Height = 22 z .dfm przy 12 pt ucinal tekst. Zapas 1/3
// wysokosci tekstu na obramowanie, nie mniej niz dotychczasowe 22 px.
// Zmiana wysokosci zmniejsza pole obrazu bez FormResize, wiec dopasowanie
// zdjecia jak w FormResize.
procedure TfrmMain.FitStatusBarHeight;
var
  H: Integer;
begin
  StatusBar.Canvas.Font.Assign(StatusBar.Font);
  H := Max(22, StatusBar.Canvas.TextHeight('Wg') * 4 div 3);
  if StatusBar.Height = H then Exit;
  StatusBar.Height := H;
  if Assigned(FBitmap) and (FBitmap.Width > 0) then
    UpdateZoomFit;
end;

{$IFDEF DEBUG}
// Zapis przebiegu zoomu do zoom_debug.txt obok EXE, tylko Debug (2026-12-28):
// rzadkie migniecie ramki w lewym gornym rogu obrazu przy zoomie kolkiem.
// Najwyzej ok. 2 MB, potem plik zaczyna sie od nowa (poprzedni zostaje jako
// zoom_debug_poprzedni.txt). Blad zapisu nie przeszkadza w pracy.
var
  gZoomLog: TFileStream = nil;
  gZoomLogOff: Boolean = False;
  gZoomLogLock: TRTLCriticalSection;   // pisza dwa watki: glowny i TWinWatch

procedure ZoomLog(const S: string);
const
  cMaxSize = 2 * 1024 * 1024;
var
  Path, OldPath: string;
  B: TBytes;
begin
  EnterCriticalSection(gZoomLogLock);
  try
  if gZoomLogOff then Exit;
  try
    Path := ExtractFilePath(Application.ExeName) + 'zoom_debug.txt';
    if (gZoomLog <> nil) and (gZoomLog.Size > cMaxSize) then
    begin
      FreeAndNil(gZoomLog);
      OldPath := ExtractFilePath(Path) + 'zoom_debug_poprzedni.txt';
      System.SysUtils.DeleteFile(OldPath);
      System.SysUtils.RenameFile(Path, OldPath);
    end;
    if gZoomLog = nil then
    begin
      if FileExists(Path) then
        gZoomLog := TFileStream.Create(Path, fmOpenReadWrite or fmShareDenyWrite)
      else
        gZoomLog := TFileStream.Create(Path, fmCreate or fmShareDenyWrite);
      gZoomLog.Seek(0, soEnd);
    end;
    B := TEncoding.UTF8.GetBytes(FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) +
      '  ' + S + sLineBreak);
    gZoomLog.WriteBuffer(B, Length(B));
  except
    gZoomLogOff := True;
    FreeAndNil(gZoomLog);
  end;
  finally
    LeaveCriticalSection(gZoomLogLock);
  end;
end;

function ZoomRectStr(const R: TRect): string;
begin
  Result := Format('(%d,%d %dx%d)', [R.Left, R.Top, R.Width, R.Height]);
end;

// Kazde okno pokazane albo schowane, gdy Fotografista jest na wierzchu, takze
// z innych programow (tylko nazwa programu, klasa i polozenie, bez tytulow).
// Osobny watek: glowny jest w czasie zoomu zajety i dowiedzialby sie o oknie
// dopiero po jego zniknieciu. Wspolrzedne ekranu.
type
  TWinWatch = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  gWinWatch: TWinWatch = nil;

const
  cWatchCloaked = $8017;      // EVENT_OBJECT_CLOAKED, brak w Winapi.Windows
  cWatchUncloaked = $8018;    // EVENT_OBJECT_UNCLOAKED

function WatchExeName(hProcess: THandle; Flags: DWORD; Buf: PChar;
  var Len: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'QueryFullProcessImageNameW';

procedure WatchEvent(Hook: THandle; Event: DWORD; Wnd: HWND; ObjId,
  ChildId: Longint; ThreadId, Time: DWORD); stdcall;
var
  WndPid, FgPid, Len: DWORD;
  Fg: HWND;
  Proc: THandle;
  Buf: array[0..1023] of Char;
  WndClass, Prog, What: string;
  WndR: TRect;
  Pt: TPoint;
begin
  if (Wnd = 0) or (ObjId <> 0) or (ChildId <> 0) then Exit;   // 0 = samo okno
  try
    Fg := GetForegroundWindow;
    FgPid := 0;
    if Fg <> 0 then
      GetWindowThreadProcessId(Fg, FgPid);
    if (FgPid <> GetCurrentProcessId) and (Fg <> Wnd) then Exit;

    WndPid := 0;
    GetWindowThreadProcessId(Wnd, WndPid);
    // z obcych programow tylko okna najwyzszego poziomu
    if (WndPid <> 0) and (WndPid <> GetCurrentProcessId) and
       (GetAncestor(Wnd, GA_ROOT) <> Wnd) then Exit;

    case Event of
      EVENT_OBJECT_SHOW:           What := 'pokazane';
      EVENT_OBJECT_HIDE:           What := 'schowane';
      EVENT_OBJECT_LOCATIONCHANGE: What := 'przesuniete';
      cWatchCloaked:               What := 'zasloniete przez system';
      cWatchUncloaked:             What := 'odsloniete przez system';
    else
      Exit;
    end;

    WndClass := '';
    Len := GetClassName(Wnd, Buf, Length(Buf));
    if Len > 0 then
      SetString(WndClass, Buf, Len)
    else
      WndClass := '(okno juz nie istnieje)';
    if not GetWindowRect(Wnd, WndR) then
      WndR := System.Types.Rect(0, 0, 0, 0);
    if not GetCursorPos(Pt) then
      Pt := System.Types.Point(-1, -1);

    Prog := '?';
    if WndPid = GetCurrentProcessId then
      Prog := 'Fotografista'
    else if WndPid <> 0 then
    begin
      Proc := OpenProcess($1000, False, WndPid);   // PROCESS_QUERY_LIMITED_INFORMATION
      if Proc <> 0 then
      try
        Len := Length(Buf);
        if WatchExeName(Proc, 0, Buf, Len) then
        begin
          SetString(Prog, Buf, Len);
          Prog := ExtractFileName(Prog);
        end;
      finally
        CloseHandle(Proc);
      end;
    end;

    ZoomLog(Format('    OKNO %s: %s [%s] %s kursor (%d,%d) %d ms temu',
      [What, Prog, WndClass, ZoomRectStr(WndR), Pt.X, Pt.Y,
      Integer(GetTickCount - Time)]));
  except
    // zapis pomocniczy nigdy nie przerywa pracy
  end;
end;

procedure TWinWatch.Execute;
const
  cShown = 0;
  cMoved = 1;
  cCloak = 2;
var
  Hooks: array[cShown..cCloak] of THandle;
  Dummy: THandle;
  Msg: TMsg;
  I: Integer;
begin
  Hooks[cShown] := SetWinEventHook(EVENT_OBJECT_SHOW, EVENT_OBJECT_HIDE, 0,
    @WatchEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  Hooks[cMoved] := SetWinEventHook(EVENT_OBJECT_LOCATIONCHANGE,
    EVENT_OBJECT_LOCATIONCHANGE, 0, @WatchEvent, GetCurrentProcessId, 0,
    WINEVENT_OUTOFCONTEXT);
  Hooks[cCloak] := SetWinEventHook(cWatchCloaked, cWatchUncloaked, 0,
    @WatchEvent, 0, 0, WINEVENT_OUTOFCONTEXT);
  try
    Dummy := 0;
    while not Terminated do
    begin
      MsgWaitForMultipleObjects(0, Dummy, False, 200, QS_ALLINPUT);
      while PeekMessage(Msg, 0, 0, 0, PM_REMOVE) do
        DispatchMessage(Msg);
    end;
  finally
    for I := cShown to cCloak do
      if Hooks[I] <> 0 then
        UnhookWinEvent(Hooks[I]);
  end;
end;
{$ENDIF}

procedure TfrmMain.UpdateZoomFit;
var
  ZoomX, ZoomY: Double;
begin
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) or
     (ScrollBox.ClientWidth = 0) or (ScrollBox.ClientHeight = 0) then
    Exit;

  ZoomX := ScrollBox.ClientWidth / FBitmap.Width;
  ZoomY := ScrollBox.ClientHeight / FBitmap.Height;
  FZoomFactor := Min(ZoomX, ZoomY);

  if FZoomFactor > 4.0 then
    FZoomFactor := 4.0;

  ScrollBox.HorzScrollBar.Position := 0;
  ScrollBox.VertScrollBar.Position := 0;
  UpdateLayout;
  UpdateStatusBar;
  {$IFDEF DEBUG}
  ZoomLog(Format('DOPASOWANIE zoom %.4f obraz %s widok %dx%d', [FZoomFactor,
    ZoomRectStr(PaintBox.BoundsRect), ScrollBox.ClientWidth, ScrollBox.ClientHeight]));
  {$ENDIF}
end;

procedure TfrmMain.UpdateZoom(Value: Double);
var
  Vw, Vh, OldW, OldH, NewW, NewH: Integer;
  OffX, OffY, ImgCX, ImgCY, AnchorX, AnchorY: Double;
  TargetX, TargetY: Integer;
begin
  if Value < 0.05 then Value := 0.05;
  if Value > 16.0 then Value := 16.0;
  if Value = FZoomFactor then Exit;

  Vw := ScrollBox.ClientWidth;
  Vh := ScrollBox.ClientHeight;
  {$IFDEF DEBUG}
  ZoomLog(Format('ZOOM %.4f -> %.4f kursor (%d,%d) obraz %s widok %dx%d suwaki %d,%d',
    [FZoomFactor, Value, FWheelAnchor.X, FWheelAnchor.Y,
    ZoomRectStr(PaintBox.BoundsRect), Vw, Vh, ScrollBox.HorzScrollBar.Position,
    ScrollBox.VertScrollBar.Position]));
  {$ENDIF}

  // Kotwica jak Hollywood p_ZoomSet (image_zoom.hws:23-44): punkt obrazu w środku
  // viewportu przed zmianą zoomu zostaje w środku po zmianie; dla kółka pod kursorem.
  if FWheelAnchorOn then
  begin
    AnchorX := FWheelAnchor.X;
    AnchorY := FWheelAnchor.Y;
  end
  else
  begin
    AnchorX := Vw / 2;
    AnchorY := Vh / 2;
  end;
  OldW := Round(FBitmap.Width * FZoomFactor);
  OldH := Round(FBitmap.Height * FZoomFactor);
  OffX := Max(0, (Vw - OldW) div 2);
  OffY := Max(0, (Vh - OldH) div 2);
  ImgCX := (ScrollBox.HorzScrollBar.Position + AnchorX - OffX) / FZoomFactor;
  ImgCY := (ScrollBox.VertScrollBar.Position + AnchorY - OffY) / FZoomFactor;

  FZoomFactor := Value;

  // Bez migotania: na czas zmiany ukladu rysowanie wstrzymane. Inaczej kazda
  // zmiana Position kopiuje na ekran stary obraz w nowe miejsce (ScrollBy ->
  // ScrollWindow, Vcl.Controls.pas:13277). Stary obraz zostaje do jednego
  // odrysowania na koncu (PaintBox csOpaque, DoubleBuffered).
  SendMessage(ScrollBox.Handle, WM_SETREDRAW, WPARAM(False), 0);
  try
    // Najpierw uklad: Position przycina sie do zakresu suwaka, a zakres wynika
    // z rozmiaru PaintBox; pojawienie sie suwakow zmienia tez viewport.
    UpdateLayout;
    Vw := ScrollBox.ClientWidth;
    Vh := ScrollBox.ClientHeight;
    if not FWheelAnchorOn then
    begin
      AnchorX := Vw / 2;
      AnchorY := Vh / 2;
    end;

    NewW := Round(FBitmap.Width * FZoomFactor);
    NewH := Round(FBitmap.Height * FZoomFactor);
    TargetX := Round(ImgCX * FZoomFactor - AnchorX);
    TargetY := Round(ImgCY * FZoomFactor - AnchorY);
    if TargetX < 0 then TargetX := 0;
    if TargetY < 0 then TargetY := 0;
    if TargetX > Max(0, NewW - Vw) then TargetX := Max(0, NewW - Vw);
    if TargetY > Max(0, NewH - Vh) then TargetY := Max(0, NewH - Vh);

    ScrollBox.HorzScrollBar.Position := TargetX;
    ScrollBox.VertScrollBar.Position := TargetY;
  finally
    {$IFDEF DEBUG}
    ZoomLog(Format('  uklad gotowy: obraz %s widok %dx%d suwaki %d,%d',
      [ZoomRectStr(PaintBox.BoundsRect), ScrollBox.ClientWidth,
      ScrollBox.ClientHeight, ScrollBox.HorzScrollBar.Position,
      ScrollBox.VertScrollBar.Position]));
    {$ENDIF}
    SendMessage(ScrollBox.Handle, WM_SETREDRAW, WPARAM(True), 0);
    // Jedno odrysowanie bez wymazywania tla: suwaki (ramka) i obraz.
    RedrawWindow(ScrollBox.Handle, nil, 0,
      RDW_INVALIDATE or RDW_FRAME or RDW_ALLCHILDREN or RDW_UPDATENOW);
    {$IFDEF DEBUG}
    ZoomLog('  narysowane');
    {$ENDIF}
  end;

  UpdateStatusBar;
end;

procedure TfrmMain.InvalidatePaintRect(R: TRect);
begin
  // PaintBox to TGraphicControl (TPaintBox) - nie ma własnego Handle (HWND).
  // Unieważniamy fragment okna rodzica (ScrollBox: TWinControl), przesuwając
  // prostokąt o bieżącą pozycję PaintBox w obrębie ScrollBox.
  System.Types.OffsetRect(R, PaintBox.Left, PaintBox.Top);
  InvalidateRect(ScrollBox.Handle, @R, False);
end;

procedure TfrmMain.UpdateLayout;
var
  DispW, DispH, Vw, Vh, Left, Top: Integer;
begin
  // Zmiana układu (zoom/przewijanie/rozmiar) przestawia obraz — pierścień
  // gumki w starych współrzędnych byłby nieaktualny. Restaurujemy jego tło
  // i gasimy kursor do następnego ruchu myszy.
  if FBrushCursorOn then
  begin
    RedrawRingBackdrop(FBrushCursorRect);
    FBrushCursorOn := False;
  end;
  if (FBitmap.Width = 0) or (FBitmap.Height = 0) then
  begin
    PaintBox.SetBounds(0, 0, 0, 0);
    ScrollBox.Invalidate;
    Exit;
  end;

  DispW := Round(FBitmap.Width * FZoomFactor);
  DispH := Round(FBitmap.Height * FZoomFactor);
  if (DispW < 1) or (DispH < 1) then
  begin
    PaintBox.SetBounds(0, 0, 0, 0);
    ScrollBox.Invalidate;
    Exit;
  end;

  Vw := ScrollBox.ClientWidth;
  Vh := ScrollBox.ClientHeight;

  if (DispW <= Vw) and (ScrollBox.HorzScrollBar.Position <> 0) then
    ScrollBox.HorzScrollBar.Position := 0;
  if (DispH <= Vh) and (ScrollBox.VertScrollBar.Position <> 0) then
    ScrollBox.VertScrollBar.Position := 0;

  // Obraz mniejszy od viewportu = wyśrodkowany; większy = zgodnie z suwakami
  // (Left jest względem widoku, zakres suwaka to Position + Left + Width).
  if DispW < Vw then Left := (Vw - DispW) div 2 else Left := -ScrollBox.HorzScrollBar.Position;
  if DispH < Vh then Top := (Vh - DispH) div 2 else Top := -ScrollBox.VertScrollBar.Position;

  PaintBox.SetBounds(Left, Top, DispW, DispH);
  PaintBox.Invalidate;
end;

// Skraca tekst wielokropkiem w srodku, az zmiesci sie w MaxW (poczatek i
// koniec nazwy pliku - z rozszerzeniem - zostaja czytelne).
function ShortenMiddle(C: TCanvas; const S: string; MaxW: Integer): string;
var
  L, R: Integer;
begin
  Result := S;
  if C.TextWidth(S) <= MaxW then Exit;
  L := Length(S) div 2;
  R := L + 1;
  while L > 1 do
  begin
    Result := Copy(S, 1, L) + #$2026 + Copy(S, R, MaxInt);
    if C.TextWidth(Result) <= MaxW then Exit;
    if L > Length(S) - R + 1 then Dec(L) else Inc(R);
  end;
end;

// Lewy margines tekstu w polu paska stanu (2026-12-23). TStatusBar nie ma
// takiego ustawienia; dwie spacje rosna z czcionka i DPI, a rysowanie zostaje
// po stronie motywu. Szerokosc pol liczona z tekstu bez marginesu - miesci sie
// w dotychczasowym zapasie Pad. Ponowne wywolanie nie dodaje spacji.
function StatusPad(const S: string): string;
begin
  Result := TrimLeft(S);
  if Result <> '' then
    Result := '  ' + Result;
end;

// Szerokosci paneli 0-5 z tekstu (2026-10-27; wczesniej 300/110/70/55 px z
// .dfm - dluga nazwa i wymiary 4-cyfrowe ucinane na granicy panelu). Nazwa
// najwyzej 1/3 paska, dluzsza skracana w srodku; pelna jest na pasku tytulu.
procedure TfrmMain.FitStatusPanels;
var
  I, Pad: Integer;
  S: string;
begin
  StatusBar.Canvas.Font.Assign(StatusBar.Font);
  Pad := 2 * StatusBar.Canvas.TextWidth('W');
  // 4 = komunikat o braku pamieci; 5 = ostatnia operacja i czas; 6 = rozmiar zaznaczenia, ostatni panel siega
  // do konca paska, wiec przy braku miejsca ucinany jest pierwszy
  for I := 0 to 5 do
  begin
    S := TrimLeft(StatusBar.Panels[I].Text);
    if I = 0 then
      S := ShortenMiddle(StatusBar.Canvas, S,
        Max(Pad * 4, StatusBar.ClientWidth div 3) - Pad);
    if S = '' then
      StatusBar.Panels[I].Width := 0
    else
      StatusBar.Panels[I].Width := StatusBar.Canvas.TextWidth(S) + Pad;
    StatusBar.Panels[I].Text := StatusPad(S);
  end;
end;

// Rozmiar zaznaczenia w pasku stanu, takze w czasie rysowania ramki (2026-12-23).
// Wolane tez z TSelection.Clear, zeby po usunieciu zaznaczenia nie zostal
// stary rozmiar.
procedure TfrmMain.UpdateSelectionStatus(Sender: TObject);
var
  S: string;
begin
  if csDestroying in ComponentState then Exit;
  S := '';
  if (FBitmap <> nil) and (FBitmap.Width > 0) and
    (FSelection.Active or FSelecting) and (FSelection.W > 0) and (FSelection.H > 0) then
    S := StatusPad(Format(T('Selection: %d x %d'),
      [Round(FSelection.W), Round(FSelection.H)]));
  if StatusBar.Panels[6].Text <> S then
    StatusBar.Panels[6].Text := S;
end;

procedure TfrmMain.UpdateStatusBar(const OpName: string = ''; ExecutionTimeSec: Double = 0);
var
  ZoomPct: Integer;
  SizeStr: string;
  FormatStr: string;
begin
  if csDestroying in ComponentState then Exit;
  if FBitmap.Width > 0 then
  begin
    SizeStr := Format('%d x %d px', [FBitmap.Width, FBitmap.Height]);
    ZoomPct := Round(FZoomFactor * 100);
    FormatStr := Format('%d-bit', [PixelFormatBits(FBitmap.PixelFormat)]);
    // wlaczony podglad wydruku - widoczny obok formatu (2026-12-05)
    if FProofer <> nil then
      FormatStr := FormatStr + '    ' + T('Print preview') + LabelColon + FProofName;

    RefreshFolderList;
    if MacroRecorder.IsActive then
      StatusBar.Panels[0].Text := T('Recording macro') + '...'
    else if (FFolderIdx >= 0) and (Length(FFolderFiles) > 1) then
      StatusBar.Panels[0].Text := Format('%d/%d  %s',
        [FFolderIdx + 1, Length(FFolderFiles), ExtractFileName(FFilePath)])
    else
      StatusBar.Panels[0].Text := ExtractFileName(FFilePath);
    StatusBar.Panels[1].Text := SizeStr;
    StatusBar.Panels[2].Text := FormatStr;
    StatusBar.Panels[3].Text := Format('%d%%', [ZoomPct]);

  end
  else
  begin
    StatusBar.Panels[0].Text := T('No image loaded.');
    StatusBar.Panels[1].Text := '';
    StatusBar.Panels[2].Text := '';
    StatusBar.Panels[3].Text := '';
  end;
  UpdateSelectionStatus(nil);
  UpdateUndoStatus;   // takze szerokosci pol (FitStatusPanels)

  // Jeśli przekazano parametr, aktualizujemy panel 5.
  // Jeśli nie - NIE ruszamy panelu 5, żeby nie wymazywać informacji o ostatniej operacji!
  if OpName <> '' then
    SetOperationInfo(OpName, ExecutionTimeSec);
end;

procedure TfrmMain.UpdateCaption;
var
  Marker: string;
begin
  if FDirty then Marker := ' *' else Marker := '';
  if MacroRecorder.IsActive then Marker := Marker + ' [' +
    AnsiUpperCase(T('Recording macro')) + ']';
  if FFilePath <> '' then
    Caption := ExtractFileName(FFilePath) + Marker + ' - Fotografista'
  else if FFragmentOf <> '' then
    Caption := ExtractFileName(FFragmentOf) + ' ' + T('(fragment)') + Marker +
      ' - Fotografista'
  else
    Caption := T('(new)') + Marker + ' - Fotografista';
end;

procedure TfrmMain.UpdateMenuState;
var
  HasImage: Boolean;
  I, J: Integer;
  M: TMenuItem;
begin
  HasImage := (FBitmap <> nil) and (FBitmap.Width > 0);

  if HasImage then
  begin
    for I := 0 to MainMenu.Items.Count - 1 do
      MainMenu.Items[I].Enabled := True;
    for I := 0 to MainMenu.Items.Count - 1 do
      for J := 0 to MainMenu.Items[I].Count - 1 do
        MainMenu.Items[I].Items[J].Enabled := True;
    for J := 0 to mnuFile.Count - 1 do
      if mnuFile.Items[J].Tag = -1 then
        mnuFile.Items[J].Enabled := False;
    UpdateMacroMenu;
  end
  else
  begin
    for I := 0 to MainMenu.Items.Count - 1 do
    begin
      M := MainMenu.Items[I];
      if (M = mnuFile) or (M = mnuEdit) or (M = mnuMacro) or
         (M = mnuSettings) or (M = mnuHelp) then
        Continue;
      for J := 0 to M.Count - 1 do
        M.Items[J].Enabled := False;
    end;

    mnuFileSaveAs.Enabled := False;
    mnuFileExportPDF.Enabled := False;
    mnuFileExportCMYK.Enabled := False;
    mnuFileExportComparison.Enabled := False;
    mnuFileWallpaper.Enabled := False;
    mnuFileInfo.Enabled := False;
    mnuFileClose.Enabled := False;

    for I := 0 to mnuEdit.Count - 1 do
      mnuEdit.Items[I].Enabled := False;
    mnuEditPaste.Enabled := CanPasteNow;

    for I := 0 to mnuMacro.Count - 1 do
      mnuMacro.Items[I].Enabled := False;
    UpdateMacroMenu;   // nagrywanie da sie zakonczyc takze po zamknieciu obrazu
    mnuBatch.Enabled := True;
    mnuTimelapse.Enabled := True;
    mnuRecover.Enabled := True;
    mnuCompareTwoImages.Enabled := True;
    mnuDuplicator.Enabled := True;

    mnuSettings.Enabled := True;
    mnuHelp.Enabled := True;
    // pelny ekran dotyczy programu, nie obrazu (wlaczanie i wylaczanie)
    mnuViewFullScreen.Enabled := True;
  end;
  if FSeriesRunning then
  begin
    mnuBatch.Enabled := False;
    mnuTimelapse.Enabled := False;
    mnuRecover.Enabled := False;
  end;

  RefreshFolderList;
  mnuFileNextPhoto.Enabled := HasImage and (FFolderIdx >= 0) and
    (Max(FFolderIdx, FFolderBad) < High(FFolderFiles));
  mnuFilePrevPhoto.Enabled := HasImage and (FFolderIdx > 0) and
    (FFolderBad <> 0);
  // panele Zaznaczenie i Retusz z menu Pomoc: bez obrazu jak w Narzedziach
  mnuHelpSelection.Enabled := HasImage;
  mnuToolsPanel.Enabled := HasImage;
  mnuFileExportComparison.Enabled := CanCompareNow;
  UpdateRepeatItem;
  UpdateEffectItem;   // wyszarzony, dopoki nie ma czego wmalowac
  // ramka z EXIF: tylko zdjecie z pliku, ktory ma dane aparatu (fragment
  // celowo bez EXIF)
  mnuExifFrame.Enabled := HasImage and HasExifCaption;
end;

// Edycja -> Powtorz (2026-12-21): nazwa ostatniego efektu w poleceniu;
// wyszarzone bez obrazu albo gdy ostatnia operacja nie ma kroku makra.
procedure TfrmMain.UpdateRepeatItem;
begin
  if FLastStep.Code <> '' then
    mnuEditRepeat.Caption := T('Repeat') + LabelColon + MacroStepDescription(FLastStep)
  else
    mnuEditRepeat.Caption := T('Repeat');
  mnuEditRepeat.Enabled := (FLastStep.Code <> '') and (FBitmap <> nil) and
    (FBitmap.Width > 0);
end;

// Ten sam krok co w makrze: bez okna, z ustawieniami z ostatniego OK;
// zaznaczenie i maska ochronna jak przy odtwarzaniu makra (RunMacroStep).
procedure TfrmMain.mnuEditRepeatClick(Sender: TObject);
var
  W0, H0: Integer;
  LutErr: string;
begin
  if (FBitmap = nil) or (FBitmap.Width = 0) or (FLastStep.Code = '') then Exit;
  if not ValidateMacroFiles([FLastStep], LutErr) then
  begin
    MessageDlg(LutErr, mtError, [mbOK], 0);
    Exit;
  end;
  if SameText(FLastStep.Code, 'EXIFFRAME') and not HasExifCaption then
  begin
    MessageDlg(T('This photo has no EXIF data, so the frame was not added.'),
      mtInformation, [mbOK], 0);
    Exit;
  end;
  W0 := FBitmap.Width;
  H0 := FBitmap.Height;
  UndoPushMasked(FBitmap, FAlphaMask, FProtMask);
  RunMacroStep(FLastStep);
  if (FBitmap.Width <> W0) or (FBitmap.Height <> H0) then
    NotifyBitmapResized;
end;

procedure TfrmMain.FinishEffect(const OpName: string; Seconds: Double);
begin
  // Stan Cofnij zapisany przed oknem efektu zostaje dopiero teraz, z nazwa
  // operacji (Anuluj = brak FinishEffect = stan znika, uUndo.pas).
  UndoCommit(OpName);
  CaptureLastEffect(OpName);
  // Ostatni efekt do Edycja -> Powtorz: krok z okna efektu albo z nazwy
  // operacji (jak przy nagrywaniu makra). Operacja bez kroku wylacza
  // Powtorz. Krok odtwarzany (Powtorz, makro) nie zmienia zapamietanego.
  if not FKeepLastStep then
  begin
    FLastStep.Code := gMacroPending.Code;
    FLastStep.Params := gMacroPending.Params;
    if FLastStep.Code = '' then
    begin
      FLastStep.Code := MacroCodeForOpName(OpName);
      FLastStep.Params := '';
    end;
  end;
  {$IFDEF DEBUG}
  // pomiar czasu (Pomoc w buildzie Debug): czas dopelniony do stalej szerokosci,
  // zeby sortowanie tekstu bylo sortowaniem liczb
  // ('#' = ponizej 0,05 ms: ustawienia domyslne neutralne, efekt nic nie liczyl)
  if FWalkTime and (FTimeLog <> nil) then
    if Seconds * 1000 < 0.05 then
      FTimeLog.Add('#' + OpName)
    else
      FTimeLog.Add(Format('%12.1f ms   %s', [Seconds * 1000, OpName]));
  {$ENDIF}
  if MacroRecorder.IsActive then
  begin
    if gMacroPending.Code = '' then
    begin
      gMacroPending.Code := MacroCodeForOpName(OpName);
      if gMacroPending.Code <> '' then
        gMacroPending.Params := '';
    end;
    if (gMacroPending.Code <> '') and not SameText(gMacroPending.Code, cNoMacroCode) then
    begin
      if FotoMessageDlg(Format(T('Add "%s" to macro?'), [MacroStepLabel(gMacroPending.Code)]),
          mtConfirmation, [mbYes, mbNo], mbYes) = mrYes then
        MacroRecorder.Capture(gMacroPending.Code, gMacroPending.Params, UndoPos);
    end;
  end;
  gMacroPending.Code := '';
  gMacroPending.Params := '';
  FDirty := True;
  UpdateCaption;
  // Kolejność WAŻNA: FinishEffect czyści FRasterPreview. Handler efektów rastrowych
  // (Riso V1/V2/V3, Sitodruk, Nadruk) ustawia FRasterPreview := True DOPIERO PO tym
  // wywołaniu — inaczej flaga byłaby skasowana natychmiast. Nie zmieniać kolejności
  // ani nie przenosić czyszczenia (repaint jest asynchroniczny, WM_PAINT — brak okna).
  FRasterPreview := False;
  InvalidatePreviewCache;
  ClearObjMask;
  PaintBox.Invalidate;
  SetOperationInfo(OpName, Seconds);
end;

procedure TfrmMain.SetOperationInfo(const OpName: string; Seconds: Double);
begin
  if StatusBar.Panels.Count > 6 then
  begin
    if (OpName <> '') and (Seconds > 0) then
      StatusBar.Panels[5].Text := OpName + LabelColon + Format('%.3f s', [Seconds])
    else
      StatusBar.Panels[5].Text := OpName;
  end;
  UpdateUndoStatus;
end;

// Cofnij i Ponow w menu Edycja: nazwy krokow i dostepnosc. Na pasku stanu
// zostaje tylko komunikat o krokach usunietych z braku pamieci; liczba krokow
// i wolna pamiec sa w oknie Historia (2026-12-23).
procedure TfrmMain.UpdateUndoStatus;
var
  N: Integer;
begin
  // Jak p_UpdateUndoMenu: dostepnosc Cofnij/Ponow w menu wg stosow
  // (wczesniej ustawiana tylko w Wyczysc historie - potem juz nie wracala).
  mnuEditUndo.Enabled := UndoCanUndo;
  mnuEditRedo.Enabled := UndoCanRedo;
  mnuEditUndo.Caption := StepCaption(T('Undo'), UndoTopName);
  mnuEditRedo.Caption := StepCaption(T('Redo'), RedoTopName);
  UpdateRepeatItem;
  UpdateEffectItem;
  // obraz do scierania juz niepotrzebny; przy czynnym Ponow moze wrocic
  if (FTempBase <> nil) and not UndoCanRedo and not TempBaseValid then
    FreeAndNil(FTempBase);
  // komunikat bezpiecznika cofania (uUndo.UndoEnsureMemory)
  N := UndoDroppedForMemory;
  if N > 0 then
    StatusBar.Panels[4].Text := Format(T('Not enough memory - oldest undo steps removed: %d'), [N])
  else
    StatusBar.Panels[4].Text := '';
  FitStatusPanels;
end;

{$IFDEF DEBUG}
initialization
  InitializeCriticalSection(gZoomLogLock);
  gWinWatch := TWinWatch.Create(False);

finalization
  FreeAndNil(gWinWatch);   // Terminate + WaitFor, najwyzej 0,2 s
  FreeAndNil(gZoomLog);
  DeleteCriticalSection(gZoomLogLock);
{$ENDIF}

end.
