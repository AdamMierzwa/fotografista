program Fotografista;

uses
  Vcl.Forms,
  fMain in 'fMain.pas' {frmMain},
  uImageIO in 'uImageIO.pas',
  uColorICM in 'uColorICM.pas',
  frmPrintPreviewDlg in 'frmPrintPreviewDlg.pas' {PrintPreviewDlg},
  uOpenImageDlg in 'uOpenImageDlg.pas',
  frmPartialLoadDlg in 'frmPartialLoadDlg.pas' {PartialLoadDlg},
  uPrefs in 'uPrefs.pas',
  frmInterfaceDlg in 'frmInterfaceDlg.pas' {InterfaceDlg},
  frmFileInfoDlg in 'frmFileInfoDlg.pas' {frmFileInfo},
  frmQualityDlg in 'frmQualityDlg.pas' {QualityDlg},
  frmPerformanceDlg in 'frmPerformanceDlg.pas' {PerformanceDlg},
  uTransform in 'uTransform.pas',
  uMediaFoundation in 'uMediaFoundation.pas',
  uVideoWriter in 'uVideoWriter.pas',
  frmStraightenDlg in 'frmStraightenDlg.pas' {StraightenDlg},
  frmPerspectiveDlg in 'frmPerspectiveDlg.pas' {PerspectiveDlg},
  uUndo in 'uUndo.pas',
  frmHistogramDlg in 'frmHistogramDlg.pas' {HistogramDlg},
  frmContrastDlg in 'frmContrastDlg.pas' {ContrastDlg},
  frmCmykDlg in 'frmCmykDlg.pas' {CmykDlg},
  frmLinocutDlg in 'frmLinocutDlg.pas' {LinocutDlg},
  uLinocut in 'uLinocut.pas',
  frmLinocut2Dlg in 'frmLinocut2Dlg.pas' {Linocut2Dlg},
  uWatermark in 'uWatermark.pas',
  uLut3D in 'uLut3D.pas',
  frmWatermarkDlg in 'frmWatermarkDlg.pas' {WatermarkDlg},
  uHiddenMessage in 'uHiddenMessage.pas',
  frmHiddenMessageDlg in 'frmHiddenMessageDlg.pas',
  frmExifFrameDlg in 'frmExifFrameDlg.pas',
  uPhotoPrint in 'uPhotoPrint.pas',
  frmPhotoPrintDlg in 'frmPhotoPrintDlg.pas',
  frmAsciiArtDlg in 'frmAsciiArtDlg.pas',
  frmStencilDlg in 'frmStencilDlg.pas' {StencilDlg},
  frmEngravingDlg in 'frmEngravingDlg.pas' {EngravingDlg},
  frmLineRasterDlg in 'frmLineRasterDlg.pas' {LineRasterDlg},
  frmCrosshatchDlg in 'frmCrosshatchDlg.pas' {CrosshatchDlg},
  frmHalftoneDlg in 'frmHalftoneDlg.pas' {HalftoneDlg},
  frmStippleDlg in 'frmStippleDlg.pas' {StippleDlg},
  frmDiceDlg in 'frmDiceDlg.pas' {DiceDlg},
  frmDiceImgDlg in 'frmDiceImgDlg.pas' {DiceImgDlg},
  frmRasterKrzyzowyDlg in 'frmRasterKrzyzowyDlg.pas' {RasterKrzyzowyDlg},
  frmRasterPunktowyDlg in 'frmRasterPunktowyDlg.pas' {RasterPunktowyDlg},
  frmPoissonDlg in 'frmPoissonDlg.pas' {PoissonDlg},
  uPoissonStipple in 'uPoissonStipple.pas',
  frmScreenPrintDlg in 'frmScreenPrintDlg.pas' {ScreenPrintDlg},
  frmRastrCmykDlg in 'frmRastrCmykDlg.pas' {RastrCmykDlg},
  uRastrCMYK in 'uRastrCMYK.pas',
  frmBatchDlg in 'frmBatchDlg.pas' {BatchDlg},
  frmTimelapseDlg in 'frmTimelapseDlg.pas' {TimelapseDlg},
  frmCompareDlg in 'frmCompareDlg.pas' {CompareDlg},
  frmLauncherDlg in 'frmLauncherDlg.pas' {LauncherDlg},
  frmToolsDlg in 'frmToolsDlg.pas' {ToolsDlg},
  frmSelDlg in 'frmSelDlg.pas' {SelDlg},
  frmUsunTloDlg in 'frmUsunTloDlg.pas' {UsunTloDlg},
  frmUsunMgleDlg in 'frmUsunMgleDlg.pas' {UsunMgleDlg},
  uCanvasTools in 'uCanvasTools.pas',
  frmShortcutsDlg in 'frmShortcutsDlg.pas' {ShortcutsDlg},
  uQuantize in 'uQuantize.pas',
  uRiso in 'uRiso.pas',
  uPixelEngine in 'uPixelEngine.pas',
  uMipMap in 'uMipMap.pas',
  uMacros in 'uMacros.pas',
  uMacroExchange in 'uMacroExchange.pas',
  frmRisoDlg in 'frmRisoDlg.pas' {RisoDlg},
  frmRisoV3Dlg in 'frmRisoV3Dlg.pas' {RisoV3Dlg},
  uDuplicator in 'uDuplicator.pas',
  frmDuplicatorDlg in 'frmDuplicatorDlg.pas' {DuplicatorDlg},
  uInkSeparation in 'uInkSeparation.pas',
  uTshirt in 'uTshirt.pas',
  frmTshirtDlg in 'frmTshirtDlg.pas' {TshirtDlg},
  frmBrightnessDlg in 'frmBrightnessDlg.pas' {BrightnessDlg},
  frmGammaDlg in 'frmGammaDlg.pas' {GammaDlg},
  frmLevelsDlg in 'frmLevelsDlg.pas' {LevelsDlg},
  frmCurvesDlg in 'frmCurvesDlg.pas' {CurvesDlg},
  frmShadowHighDlg in 'frmShadowHighDlg.pas' {ShadowHighDlg},
  frmChromaAberDlg in 'frmChromaAberDlg.pas' {ChromaAberDlg},
  frmWBDlg in 'frmWBDlg.pas' {WBDlg},
  frmGradFilterDlg in 'frmGradFilterDlg.pas' {GradFilterDlg},
  frmDenoiseDlg in 'frmDenoiseDlg.pas' {DenoiseDlg},
  uColorPicker in 'uColorPicker.pas',
  frmHSBDlg in 'frmHSBDlg.pas' {HSBDlg},
  frmSelectiveColourDlg in 'frmSelectiveColourDlg.pas' {SelectiveColourDlg},
  frmGrayMixDlg in 'frmGrayMixDlg.pas' {GrayMixDlg},
  frmColorKeyDlg in 'frmColorKeyDlg.pas' {ColorKeyDlg},
  frmSelectColorRangeDlg in 'frmSelectColorRangeDlg.pas' {SelectColorRangeDlg},
  uAutoCorrect in 'uAutoCorrect.pas',
  uHealBrush in 'uHealBrush.pas',
  uObjectRemoval in 'uObjectRemoval.pas',
  uShadowRemoval in 'uShadowRemoval.pas',
  uShadowPaint in 'uShadowPaint.pas',
  uDateMask in 'uDateMask.pas',
  uPhotoExtras in 'uPhotoExtras.pas',
  uPrintRestore in 'uPrintRestore.pas',
  frmOldPrintDlg in 'frmOldPrintDlg.pas' {OldPrintDlg},
  uFingerFix in 'uFingerFix.pas',
  uPreviewRecovery in 'uPreviewRecovery.pas',
  uPreviewFill in 'uPreviewFill.pas',
  frmRecoverDlg in 'frmRecoverDlg.pas',
  frmFingerDlg in 'frmFingerDlg.pas' {FingerDlg},
  frmAutoCorrectDlg in 'frmAutoCorrectDlg.pas' {AutoCorrectDlg},
  frmCanvasSizeDlg in 'frmCanvasSizeDlg.pas' {CanvasSizeDlg},
  frmDpiDlg in 'frmDpiDlg.pas' {DpiDlg},
  frmColorBalanceDlg in 'frmColorBalanceDlg.pas' {ColorBalanceDlg},
  frmAssignProfileDlg in 'frmAssignProfileDlg.pas' {AssignProfileDlg},
  frmSvgSizeDlg in 'frmSvgSizeDlg.pas' {SvgSizeDlg},
  frmKolorowanieDlg in 'frmKolorowanieDlg.pas' {KolorowanieDlg},
  frmSharpenDlg in 'frmSharpenDlg.pas' {SharpenDlg},
  uDuotone in 'uDuotone.pas',
  frmDuotoneDlg in 'frmDuotoneDlg.pas' {DuotoneDlg},
  frmSepiaDlg in 'frmSepiaDlg.pas' {SepiaDlg},
  AboutBoxUnit in 'AboutBoxUnit.pas' {frmAbout},
  uI18n in 'uI18n.pas',
  uLayoutCheck in 'uLayoutCheck.pas',
  frmLanguageDlg in 'frmLanguageDlg.pas' {LanguageDlg},
  Vcl.Themes,
  Vcl.Styles,
  uFormatDetails in 'uFormatDetails.pas',
  uPcdPcx in 'uPcdPcx.pas',
  uAffineBlur in 'uAffineBlur.pas',
  frmStarDlg in 'frmStarDlg.pas' {StarDlg},
  frmRadialBlurDlg in 'frmRadialBlurDlg.pas' {RadialBlurDlg},
  frmClarityDlg in 'frmClarityDlg.pas' {ClarityDlg},
  frmLutDlg in 'frmLutDlg.pas' {LutDlg},
  frmSpotlightDlg in 'frmSpotlightDlg.pas' {SpotlightDlg},
  frmMotionBlurDlg in 'frmMotionBlurDlg.pas' {MotionBlurDlg},
  frmMosaicDlg in 'frmMosaicDlg.pas' {MosaicDlg},
  frmHistoryDlg in 'frmHistoryDlg.pas' {HistoryDlg},
  uDistortOld in 'uDistortOld.pas',
  uWrappedCheck in 'uWrappedCheck.pas',
  uAutochrome in 'uAutochrome.pas',
  frmAutochromeDlg in 'frmAutochromeDlg.pas' {AutochromeDlg},
  uPict in 'uPict.pas',
  uPhotoLook in 'uPhotoLook.pas',
  frmPhotoLookDlg in 'frmPhotoLookDlg.pas' {PhotoLookDlg},
  frmMacintoshDlg in 'frmMacintoshDlg.pas' {MacintoshDlg},
  uComicSiatka in 'uComicSiatka.pas',
  uSingleInstance in 'uSingleInstance.pas',
  uRetroScreen in 'uRetroScreen.pas',
  uScreenSetup in 'uScreenSetup.pas';

{$R *.res}

// Win32: do 4 GB pamieci na 64-bitowym Windows zamiast 2 GB (duze zdjecia,
// historia Cofnij). IMAGE_FILE_LARGE_ADDRESS_AWARE = $0020.
{$IFDEF WIN32}
{$SETPEFLAGS $0020}
{$ENDIF}

begin
  // raport wycieków pamięci tylko pod debuggerem IDE; u klienta DebugHook = 0
  {$WARN SYMBOL_PLATFORM OFF}
  ReportMemoryLeaksOnShutdown := DebugHook <> 0;
  {$WARN SYMBOL_PLATFORM ON}
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  LoadPrefs;
  // tryb wiersza poleceń do testów zapisu (audyt metadanych):
  // Fotografista.exe /zapisz <wejście> <wyjście> - bez okien, kod wyjścia 0/1/2
  if (ParamCount = 3) and (ParamStr(1) = '/zapisz') then
    Halt(CmdLineSave(ParamStr(2), ParamStr(3)));
  // eksport CMYK do druku: /zapisz <wejście> <wyjście .tif/.jpg> <profil.icc>
  if (ParamCount = 4) and (ParamStr(1) = '/zapisz') then
    Halt(CmdLineSave(ParamStr(2), ParamStr(3), ParamStr(4)));
  // próby odzyskiwania podglądów: /odzysk <plik> <folder> - podglądy i raport.txt
  if (ParamCount = 3) and (ParamStr(1) = '/odzysk') then
    Halt(CmdLineRecover(ParamStr(2), ParamStr(3)));
  // próby uzupełniania z miniatury: /uzupelnij <plik> <wynik.png>, maska obok
  if (ParamCount = 3) and (ParamStr(1) = '/uzupelnij') then
    Halt(CmdLineFill(ParamStr(2), ParamStr(3)));
  // jedno okno programu: plik przejmuje okno, ktore juz dziala
  if Prefs.SingleWindow and HandOverToRunning then
    Halt(0);
  Application.DefaultFont.Size := Application.DefaultFont.Size + Prefs.UIFontSize;
  Screen.MenuFont.Size := Screen.MenuFont.Size + Prefs.UIFontSize;
  // komunikaty i pytania VCL (MessageDlg, InputQuery) biora Screen.MessageFont
  // (Vcl.Dialogs.pas:6123, 6294, 7062) - ten sam rozmiar co czcionka programu
  Screen.MessageFont.Size := Application.DefaultFont.Size;
  Application.Title := 'Fotografista';
  Application.CreateForm(TfrmMain, frmMain);
  EndSingleStart;
  if Prefs.Language >= 0 then
    SetLanguage(TLanguage(Prefs.Language))
  else
    SetLanguage(DetectLanguage);
  Application.Run;
end.
