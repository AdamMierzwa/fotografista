object frmMain: TfrmMain
  Left = 0
  Top = 0
  Caption = 'Fotografista'
  ClientHeight = 543
  ClientWidth = 900
  Color = clBtnFace
  DoubleBuffered = True
  ParentFont = True
  Menu = MainMenu
  Position = poScreenCenter
  WindowState = wsMaximized
  OnClose = FormClose
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnMouseWheelDown = FormMouseWheelDown
  OnMouseWheelUp = FormMouseWheelUp
  OnResize = FormResize
  TextHeight = 15
  object StatusBar: TStatusBar
    Left = 0
    Top = 521
    Width = 900
    Height = 22
    Panels = <
      item
        Width = 300
      end
      item
        Width = 110
      end
      item
        Width = 70
      end
      item
        Width = 55
      end
      item
        Width = 0
      end
      item
        Width = -1
      end
      item
        Width = 80
      end>
  end
  object ScrollBox: TScrollBox
    Left = 0
    Top = 0
    Width = 900
    Height = 521
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 1
    OnMouseDown = ScrollBoxMouseDown
    OnMouseMove = ScrollBoxMouseMove
    OnMouseUp = ScrollBoxMouseUp
    OnMouseWheelDown = ScrollBoxMouseWheelDown
    OnMouseWheelUp = ScrollBoxMouseWheelUp
    object PaintBox: TPaintBox
      Left = 0
      Top = 0
      Width = 900
      Height = 578
      OnMouseDown = PaintBoxMouseDown
      OnMouseLeave = PaintBoxMouseLeave
      OnMouseMove = PaintBoxMouseMove
      OnMouseUp = PaintBoxMouseUp
      OnPaint = PaintBoxPaint
    end
  end
  object MainMenu: TMainMenu
    Left = 16
    Top = 16
    object mnuFile: TMenuItem
      Caption = 'File'
      object mnuFileOpen: TMenuItem
        Caption = 'Open...'
        Hint = 'Open an image file'
        ShortCut = 16463
        OnClick = mnuFileOpenClick
      end
      object mnuFileNextPhoto: TMenuItem
        Caption = 'Next photo'
        Hint = 'Open the next photo in this folder'
        ShortCut = 34
        OnClick = mnuFileNextPhotoClick
      end
      object mnuFilePrevPhoto: TMenuItem
        Caption = 'Previous photo'
        Hint = 'Open the previous photo in this folder'
        ShortCut = 33
        OnClick = mnuFilePrevPhotoClick
      end
      object mnuFileSaveAs: TMenuItem
        Caption = 'Save as...'
        Hint = 'Save image under a new name'
        ShortCut = 16467
        OnClick = mnuFileSaveAsClick
      end
      object N1: TMenuItem
        Caption = '-'
      end
      object mnuFileExportPDF: TMenuItem
        Caption = 'Export PDF...'
        Hint = 'Export image to PDF file'
        OnClick = mnuFileExportPDFClick
      end
      object mnuFileExportCMYK: TMenuItem
        Caption = 'CMYK export for print...'
        OnClick = mnuFileExportCMYKClick
      end
      object mnuFileExportComparison: TMenuItem
        Caption = 'Export comparison...'
        Hint = 'Export image comparison '#8212' side-by-side with original'
        OnClick = mnuFileExportComparisonClick
      end
      object mnuFileWallpaper: TMenuItem
        Caption = 'Set as wallpaper'
        Hint = 'Sets the image as the desktop wallpaper'
        OnClick = mnuFileWallpaperClick
      end
      object N2: TMenuItem
        Caption = '-'
      end
      object mnuFileInfo: TMenuItem
        Caption = 'Image info'
        Hint = 'Show image details'
        OnClick = mnuFileInfoClick
      end
      object mnuFileSepRecent: TMenuItem
        Caption = '-'
      end
      object mnuFileClose: TMenuItem
        Caption = 'Close'
        Hint = 'Close current image'
        ShortCut = 16471
        OnClick = mnuFileCloseClick
      end
      object N4: TMenuItem
        Caption = '-'
      end
      object mnuFileExit: TMenuItem
        Caption = 'Quit'
        Hint = 'Quit the program'
        ShortCut = 16465
        OnClick = mnuFileExitClick
      end
    end
    object mnuEdit: TMenuItem
      Caption = 'Edit'
      OnClick = mnuEditClick
      object mnuEditUndo: TMenuItem
        Caption = 'Undo'
        Hint = 'Undo last operation'
        ShortCut = 16474
        OnClick = mnuEditUndoClick
      end
      object mnuEditRedo: TMenuItem
        Caption = 'Redo'
        Hint = 'Redo undone operation'
        ShortCut = 16473
        OnClick = mnuEditRedoClick
      end
      object mnuEditRepeat: TMenuItem
        Caption = 'Repeat'
        Enabled = False
        Hint = 'Apply the last effect again with the same settings'
        ShortCut = 16454
        OnClick = mnuEditRepeatClick
      end
      object N5: TMenuItem
        Caption = '-'
      end
      object mnuEditCopy: TMenuItem
        Caption = 'Copy'
        Hint = 'Copy image to clipboard'
        ShortCut = 16451
        OnClick = mnuEditCopyClick
      end
      object mnuEditPaste: TMenuItem
        Caption = 'Paste'
        Hint = 'Paste image from clipboard'
        ShortCut = 16470
        OnClick = mnuEditPasteClick
      end
      object N6: TMenuItem
        Caption = '-'
      end
      object mnuEditRevert: TMenuItem
        Caption = 'Revert to original'
        Hint = 'Returns to the image from the file or the clipboard; can be undone'
        OnClick = mnuEditRevertClick
      end
      object mnuEditHistory: TMenuItem
        Caption = 'History...'
        Hint = 'Returns to any earlier or undone step'
        OnClick = mnuEditHistoryClick
      end
      object mnuEditClearHistory: TMenuItem
        Caption = 'Clear history'
        Hint = 'Clear operation history - irreversible'
        OnClick = mnuEditClearHistoryClick
      end
    end
    object mnuView: TMenuItem
      Caption = 'View'
      OnClick = mnuViewClick
      object mnuViewZoomIn: TMenuItem
        Caption = 'Zoom in'
        Hint = 'Zoom in view'
        ShortCut = 16464
        OnClick = mnuViewZoomInClick
      end
      object mnuViewZoomOut: TMenuItem
        Caption = 'Zoom out'
        Hint = 'Zoom out view'
        ShortCut = 16461
        OnClick = mnuViewZoomOutClick
      end
      object N7: TMenuItem
        Caption = '-'
      end
      object mnuViewFit: TMenuItem
        Caption = 'Fit to window'
        Hint = 'Fit image to window'
        ShortCut = 16432
        OnClick = mnuViewFitClick
      end
      object mnuViewZoomSub: TMenuItem
        Caption = 'Zoom'
        object mnuView5: TMenuItem
          Tag = 5
          Caption = '5%'
          Hint = 'View at 5% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView10: TMenuItem
          Tag = 10
          Caption = '10%'
          Hint = 'View at 10% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView25: TMenuItem
          Tag = 25
          Caption = '25%'
          Hint = 'View at 25% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView50: TMenuItem
          Tag = 50
          Caption = '50%'
          Hint = 'View at 50% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView100: TMenuItem
          Tag = 100
          Caption = '100%'
          Hint = 'View at 1:1 scale'
          ShortCut = 16433
          OnClick = mnuViewPctClick
        end
        object mnuView200: TMenuItem
          Tag = 200
          Caption = '200%'
          Hint = 'View at 200% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView400: TMenuItem
          Tag = 400
          Caption = '400%'
          Hint = 'View at 400% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView800: TMenuItem
          Tag = 800
          Caption = '800%'
          Hint = 'View at 800% scale'
          OnClick = mnuViewPctClick
        end
        object mnuView1600: TMenuItem
          Tag = 1600
          Caption = '1600%'
          Hint = 'View at 1600% scale'
          OnClick = mnuViewPctClick
        end
      end
      object mnuViewSepShow: TMenuItem
        Caption = '-'
      end
      object mnuViewFullScreen: TMenuItem
        Caption = 'Full screen'
        Hint = 'The program over the whole screen, without the title bar'
        OnClick = mnuViewFullScreenClick
      end
      object mnuViewShowSel: TMenuItem
        Caption = 'Show selection'
        Hint = 'Show or hide the selection outline'
        OnClick = mnuViewShowSelClick
      end
      object mnuViewProtMask: TMenuItem
        Caption = 'Show protection mask'
        Hint = 'Show or hide the protection mask hatching'
        OnClick = mnuProtShowClick
      end
      object mnuViewSepSmooth: TMenuItem
        Caption = '-'
      end
      object mnuViewSmooth: TMenuItem
        AutoCheck = True
        Caption = 'Smooth preview scaling'
        Hint = 'Zoomed-out view smoothed or with visible raster texture'
        OnClick = mnuViewSmoothClick
      end
      object mnuViewPixelGrid: TMenuItem
        AutoCheck = True
        Caption = 'Pixel grid'
        Hint = 'Lines between pixels at 800% zoom and above'
        OnClick = mnuViewPixelGridClick
      end
      object mnuViewSepProof: TMenuItem
        Caption = '-'
      end
      object mnuViewPrintPreview: TMenuItem
        Caption = 'Print preview...'
        Hint = 'Show print preview'
        OnClick = mnuViewPrintPreviewClick
      end
    end
    object mnuCorrector: TMenuItem
      Caption = 'Adjust'
      object mnuRotMirror: TMenuItem
        Caption = 'Rotate and mirror'
        object mnuFlipH: TMenuItem
          Caption = 'Mirror horizontally'
          Hint = 'Flip image horizontally'
          OnClick = mnuFlipHClick
        end
        object mnuFlipV: TMenuItem
          Caption = 'Mirror vertically'
          Hint = 'Flip image vertically'
          OnClick = mnuFlipVClick
        end
        object N8: TMenuItem
          Caption = '-'
        end
        object mnuRotateLeft: TMenuItem
          Caption = 'Rotate left'
          Hint = 'Rotate image 90 degrees left'
          OnClick = mnuRotateLeftClick
        end
        object mnuRotateRight: TMenuItem
          Caption = 'Rotate right'
          Hint = 'Rotate image 90 degrees right'
          OnClick = mnuRotateRightClick
        end
        object mnuRotate180: TMenuItem
          Caption = 'Rotate 180'
          Hint = 'Rotate image 180 degrees'
          OnClick = mnuRotate180Click
        end
        object mnuStraighten: TMenuItem
          Caption = 'Rotate by any angle...'
          Hint = 'Rotate by any angle; straighten along a line drawn on the preview'
          OnClick = mnuStraightenClick
        end
      end
      object mnuPerspective: TMenuItem
        Caption = 'Perspective correction...'
        Hint = 'Correct converging lines - drag 4 corners'
        OnClick = mnuPerspectiveClick
      end
      object N9: TMenuItem
        Caption = '-'
      end
      object mnuHistogram: TMenuItem
        Caption = 'Histogram...'
        Hint = 'Show colour histogram'
        OnClick = mnuHistogramClick
      end
      object mnuAutoCorrect: TMenuItem
        Caption = 'Automatic correction...'
        Hint = 'Automatic tone, contrast, colour or brightness correction with preview'
        OnClick = mnuAutoCorrectClick
      end
      object N10: TMenuItem
        Caption = '-'
      end
      object mnuBrightness: TMenuItem
        Caption = 'Brightness...'
        Hint = 'Adjust brightness'
        OnClick = mnuBrightnessClick
      end
      object mnuContrast: TMenuItem
        Caption = 'Contrast...'
        Hint = 'Adjust contrast'
        OnClick = mnuContrastClick
      end
      object mnuGamma: TMenuItem
        Caption = 'Gamma correction...'
        Hint = 'Gamma correction'
        OnClick = mnuGammaClick
      end
      object mnuLevels: TMenuItem
        Caption = 'Levels...'
        Hint = 'Set black point, gamma and white point - full tonal control'
        OnClick = mnuLevelsClick
      end
      object mnuCurves: TMenuItem
        Caption = 'Curves...'
        Hint = 'Adjust the tone curve - free control of brightness and colour'
        OnClick = mnuCurvesClick
      end
      object mnuShadowHigh: TMenuItem
        Caption = 'Shadows and highlights...'
        Hint = 'Lighten or darken highlights, midtones and shadows separately'
        OnClick = mnuShadowHighClick
      end
      object mnuEmergo: TMenuItem
        Caption = 'Emergo...'
        Hint = 'Emergo '#8212' intelligent shadow detail recovery'
        OnClick = mnuEmergoClick
      end
      object mnuRemoveHaze: TMenuItem
        Caption = 'Haze removal...'
        Hint = 'Remove haze '#8212' restores blacks where glare has veiled the photo'
        OnClick = mnuRemoveHazeClick
      end
      object mnuHDR2: TMenuItem
        Caption = 'Photo enhancement...'
        Hint = 'Photo enhancement (Multiply)'
        OnClick = mnuHDR2Click
      end
      object N11: TMenuItem
        Caption = '-'
      end
      object mnuWB: TMenuItem
        Caption = 'White balance...'
        Hint = 'White balance - colour temperature correction'
        OnClick = mnuWBClick
      end
      object mnuHSB: TMenuItem
        Caption = 'HSB balance...'
        Hint = 'Adjust brightness, saturation and hue'
        OnClick = mnuHSBClick
      end
      object mnuHDR1: TMenuItem
        Caption = 'Vivid...'
        Hint = 'Vivid - saturated, vibrant colours'
        OnClick = mnuHDR1Click
      end
      object mnuSelectiveColour: TMenuItem
        Caption = 'Selective colour...'
        Hint = 'Change hue, saturation and lightness of one colour range'
        OnClick = mnuSelectiveColourClick
      end
      object mnuColorBalance: TMenuItem
        Caption = 'Colour balance...'
        Hint = 'Shift the colour of shadows, midtones and highlights separately'
        OnClick = mnuColorBalanceClick
      end
      object mnuAssignProfile: TMenuItem
        Caption = 'Assign colour profile...'
        OnClick = mnuAssignProfileClick
      end
      object mnuAutoSep: TMenuItem
        Caption = '-'
      end
      object mnuDenoise: TMenuItem
        Caption = 'Noise reduction...'
        Hint = 'Noise reduction '#8212' night photos and old phone photos'
        OnClick = mnuDenoiseClick
      end
      object mnuSharpen: TMenuItem
        Caption = 'Sharpen...'
        Hint = 'Sharpen image'
        OnClick = mnuSharpenClick
      end
      object mnuClarity: TMenuItem
        Caption = 'Clarity...'
        Hint = 'Brings out texture and depth in the midtones'
        OnClick = mnuClarityClick
      end
      object mnuChromaAber: TMenuItem
        Caption = 'Chromatic aberration correction...'
        Hint = 'Removes coloured fringes on the edges of objects'
        OnClick = mnuChromaAberClick
      end
      object N13: TMenuItem
        Caption = '-'
      end
      object mnuResize: TMenuItem
        Caption = 'Resize...'
        Hint = 'Resize image'
        OnClick = mnuResizeClick
      end
      object mnuResizeCrop: TMenuItem
        Caption = 'Fit to size with crop...'
        Hint = 'Scale image to target size, cropping excess'
        OnClick = mnuResizeCropClick
      end
      object mnuChangeDpi: TMenuItem
        Caption = 'Change DPI...'
        Hint = 'Changing DPI does not resample pixels; it only changes the print size.'
        OnClick = mnuChangeDpiClick
      end
    end
    object mnuRetouch: TMenuItem
      Caption = 'Retouch'
      object mnuBlemishRemoval: TMenuItem
        Caption = 'Blemish removal...'
        Hint = 'Remove spots, blemishes and scratches'
        OnClick = mnuBlemishRemovalClick
      end
      object mnuObjectRemoval: TMenuItem
        Caption = 'Object removal...'
        Hint = 'Left button paints, right erases, Enter removes'
        OnClick = mnuObjectRemovalClick
      end
      object mnuShadowRemoval: TMenuItem
        Caption = 'Shadow removal (experimental)...'
        Hint = 
          'Works best on books and sheets of paper. Paint rough' +
          'ly over the shadow, erase bright gaps with the right' +
          ' button. Enter applies, Esc cancels.'
        OnClick = mnuShadowRemovalClick
      end
      object mnuRemoveRedEye: TMenuItem
        Caption = 'Red eye removal'
        Hint = 'Remove red eye in the selected pupil'
        OnClick = mnuRemoveRedEyeClick
      end
      object mnuOldPrint: TMenuItem
        Caption = 'Restore old print...'
        Hint = 'Restores faded colours of an old print and matches a folded part'
        OnClick = mnuOldPrintClick
      end
      object mnuFinger: TMenuItem
        Caption = 'Finger over the lens (experimental)...'
        Hint = 'Recovers the photo from under the blurred edge of a finger'
        OnClick = mnuFingerClick
      end
      object N23: TMenuItem
        Caption = '-'
      end
      object mnuRemoveBackground: TMenuItem
        Caption = 'Background removal...'
        Hint = 'Remove a background of similar colour from a corner'
        OnClick = mnuRemoveBackgroundClick
      end
      object mnuEraser: TMenuItem
        Caption = 'Eraser...'
        Hint = 'Erases to transparency or restores what was erased'
        OnClick = mnuRetouchToolClick
      end
      object N28: TMenuItem
        Caption = '-'
      end
      object mnuCloneBrush: TMenuItem
        Caption = 'Clone brush...'
        Hint = 'Alt+click picks the source, dragging clones'
        OnClick = mnuCloneBrushClick
      end
      object mnuPaintBrush: TMenuItem
        Caption = 'Paint brush...'
        Hint = 'Paints with the chosen colour'
        OnClick = mnuRetouchToolClick
      end
      object mnuBrightBrush: TMenuItem
        Caption = 'Brightness brush...'
        Hint = 'Lightens or darkens the area under the brush'
        OnClick = mnuRetouchToolClick
      end
      object mnuFocusBrush: TMenuItem
        Caption = 'Focus brush...'
        Hint = 'Sharpens or blurs the area under the brush'
        OnClick = mnuRetouchToolClick
      end
      object mnuSatBrush: TMenuItem
        Caption = 'Saturation brush...'
        Hint = 'Strengthens or weakens colours under the brush'
        OnClick = mnuRetouchToolClick
      end
      object mnuTempBrush: TMenuItem
        Caption = 'Temperature brush...'
        Hint = 'Warms or cools the colours under the brush'
        OnClick = mnuRetouchToolClick
      end
      object mnuReplaceBrush: TMenuItem
        Caption = 'Colour replacement brush...'
        Hint = 'Changes one colour into another under the brush'
        OnClick = mnuRetouchToolClick
      end
      object mnuEffectBrush: TMenuItem
        Caption = 'Effect brush'
        Hint = 'Paints the last effect into chosen places or wipes it off'
        OnClick = mnuRetouchToolClick
      end
      object N40: TMenuItem
        Caption = '-'
      end
      object mnuBucket: TMenuItem
        Caption = 'Bucket...'
        Hint = 'Fills an area similar to the clicked place with colour'
        OnClick = mnuRetouchToolClick
      end
      object mnuProtectBrush: TMenuItem
        Caption = 'Protection mask...'
        Hint = 'Covered areas stay unchanged when effects are applied'
        OnClick = mnuRetouchToolClick
      end
    end
    object mnuPhotography: TMenuItem
      Caption = 'Photography'
      object mnuGray: TMenuItem
        Caption = 'Greyscale'
        Hint = 'Convert to greyscale'
        OnClick = mnuGrayClick
      end
      object mnuGrayMix: TMenuItem
        Caption = 'Greyscale with filters...'
        Hint = 'Greyscale with adjustable brightness of each colour, like colour filters on a lens'
        OnClick = mnuGrayMixClick
      end
      object mnuColorKey: TMenuItem
        Caption = 'Keep one colour...'
        Hint = 'Keeps only the clicked colour; the rest of the photo turns grey or sepia'
        OnClick = mnuColorKeyClick
      end
      object N15: TMenuItem
        Caption = '-'
      end
      object mnuTint: TMenuItem
        Caption = 'Colourise...'
        Hint = 'Tint image with selected colour'
        OnClick = mnuTintClick
      end
      object mnuDuotone: TMenuItem
        Caption = 'Duotone...'
        Hint = 'Two-colour effect - shadows and highlights'
        OnClick = mnuDuotoneClick
      end
      object mnuTritone: TMenuItem
        Caption = 'Tritone...'
        Hint = 'Tritone'
        OnClick = mnuTritoneClick
      end
      object mnuQuadtone: TMenuItem
        Caption = 'Quad-tone...'
        Hint = 'Quad-tone'
        OnClick = mnuQuadtoneClick
      end
      object N16: TMenuItem
        Caption = '-'
      end
      object mnuSepia: TMenuItem
        Caption = 'Sepia...'
        Hint = 'Sepia - warm brown monochrome'
        OnClick = mnuSepiaClick
      end
      object mnuCyanotype: TMenuItem
        Caption = 'Cyanotype'
        Hint = 'Cyanotype - blue monochrome'
        OnClick = mnuCyanotypeClick
      end
      object mnuSaltprint: TMenuItem
        Caption = 'Salt print'
        Hint = 'Salt print - warm brown'
        OnClick = mnuSaltprintClick
      end
      object mnuAutochrome: TMenuItem
        Caption = 'Autochrome...'
        Hint = 'Colour photo on a glass plate from the early 20th century'
        OnClick = mnuAutochromeClick
      end
      object mnuSolarize: TMenuItem
        Caption = 'Solarise...'
        Hint = 'Solarise - invert bright tones'
        OnClick = mnuSolarizeClick
      end
      object mnuCrossProcess: TMenuItem
        Caption = 'Incorrect development...'
        Hint = 'Incorrect development '#8212' E-6/C-41 simulation'
        OnClick = mnuCrossProcessClick
      end
      object mnuInvert: TMenuItem
        Caption = 'Negative'
        Hint = 'Invert colours - negative'
        OnClick = mnuInvertClick
      end
      object mnuOrton: TMenuItem
        Caption = 'Orton'
        Hint = 'Orton - blurred glow, dreamy mood'
        OnClick = mnuOrtonClick
      end
      object mnuLut: TMenuItem
        Caption = 'Look from LUT file (.cube)...'
        Hint = 'Apply a ready-made colour look from a .cube file'
        OnClick = mnuLutClick
      end
      object mnuPhotoLook: TMenuItem
        Caption = 'Colours from a photo...'
        Hint = 'Take the brightness, saturation and colour tint from another photo'
        OnClick = mnuPhotoLookClick
      end
      object mnuFilmGrain: TMenuItem
        Caption = 'Film grain...'
        Hint = 'Add film grain - random noise'
        OnClick = mnuFilmGrainClick
      end
      object N17: TMenuItem
        Caption = '-'
      end
      object mnuVignette: TMenuItem
        Caption = 'Vignette...'
        Hint = 'Vignette - darken edges'
        OnClick = mnuVignetteClick
      end
      object mnuSpotlight: TMenuItem
        Caption = 'Spotlight...'
        Hint = 'Light on a point clicked in the preview, the rest of the image darker'
        OnClick = mnuSpotlightClick
      end
      object mnuGlow: TMenuItem
        Caption = 'Glow...'
        Hint = 'Glow '#8212' bright areas of the image radiate light'
        OnClick = mnuGlowClick
      end
      object mnuGradFilter: TMenuItem
        Caption = 'Graduated filter...'
        Hint = 'Graduated filter - darken or tint part of the photo'
        OnClick = mnuGradFilterClick
      end
      object mnuStarFilter: TMenuItem
        Caption = 'Star filter...'
        Hint = 'Rays of light from bright spots such as street lamps, reflections and candles'
        OnClick = mnuStarFilterClick
      end
      object N18: TMenuItem
        Caption = '-'
      end
      object mnuBlur: TMenuItem
        Caption = 'Blur...'
        Hint = 'Blur image'
        OnClick = mnuBlurClick
      end
      object mnuRadialBlur: TMenuItem
        Caption = 'Radial blur...'
        Hint = 'Zoom burst or rotation around a point clicked in the preview'
        OnClick = mnuRadialBlurClick
      end
      object mnuMotionBlur: TMenuItem
        Caption = 'Motion blur...'
        Hint = 'Streaks in one direction, as if the camera or subject were moving'
        OnClick = mnuMotionBlurClick
      end
      object mnuBokeh: TMenuItem
        Caption = 'Fake bokeh...'
        Hint = 'Artificial bokeh'
        OnClick = mnuBokehClick
      end
      object mnuMakieta: TMenuItem
        Caption = 'Tilt-shift (miniature)...'
        Hint = 'Graduated blur'
        OnClick = mnuMakietaClick
      end
    end
    object mnuEffects: TMenuItem
      Caption = 'Effects'
      object mnuOleo: TMenuItem
        Caption = 'Oil paint...'
        Hint = 'Oil paint - brush simulation'
        OnClick = mnuOleoClick
      end
      object mnuCharcoal: TMenuItem
        Caption = 'Charcoal...'
        Hint = 'Charcoal - charcoal drawing simulation'
        OnClick = mnuCharcoalClick
      end
      object mnuComic: TMenuItem
        Caption = 'Comic...'
        Hint = 'Comic - posterised colours with bold outlines'
        OnClick = mnuComicClick
      end
      object mnuMosaic: TMenuItem
        Caption = 'Mosaic with grout...'
        Hint = 'Turns the photo into irregular tiles separated by grout'
        OnClick = mnuMosaicClick
      end
      object mnuAsciiArt: TMenuItem
        Caption = 'Image from letters...'
        Hint = 'The photo redrawn with letters and symbols'
        OnClick = mnuAsciiArtClick
      end
      object N19: TMenuItem
        Caption = '-'
      end
      object mnuObrys: TMenuItem
        Caption = 'Outline...'
        Hint = 'Outline'
        OnClick = mnuObrysClick
      end
      object mnuEdge: TMenuItem
        Caption = 'Edge detection...'
        Hint = 'Edge detection - sketch effect'
        OnClick = mnuEdgeClick
      end
      object mnuEmboss: TMenuItem
        Caption = 'Emboss...'
        Hint = 'Emboss - relief'
        OnClick = mnuEmbossClick
      end
      object mnuRelief: TMenuItem
        Caption = 'Relief...'
        Hint = 'Material bas-relief from image luminance'
        OnClick = mnuReliefClick
      end
      object N24: TMenuItem
        Caption = '-'
      end
      object mnuBW: TMenuItem
        Caption = 'Black & white...'
        Hint = 'Convert to B&W with dither option'
        OnClick = mnuBWClick
      end
      object mnuLinocut: TMenuItem
        Caption = 'Threshold...'
        Hint = 'Threshold - sharp B&W contrast'
        OnClick = mnuLinocutClick
      end
      object mnuQuantize: TMenuItem
        Caption = 'Posterise...'
        Hint = 'Posterise - reduce colour count'
        OnClick = mnuQuantizeClick
      end
      object mnuPixelate: TMenuItem
        Caption = 'Pixelate...'
        Hint = 'Pixelate - mosaic effect'
        OnClick = mnuPixelateClick
      end
      object N30: TMenuItem
        Caption = '-'
      end
      object mnuFalseIR: TMenuItem
        Caption = 'False-colour infrared'
        Hint = 'False-colour IR - channel swap, red plants, blue sky'
        OnClick = mnuFalseIRClick
      end
      object mnuNightVision: TMenuItem
        Caption = 'Night vision'
        Hint = 'Night vision - greyscale + green phosphor'
        OnClick = mnuNightVisionClick
      end
      object mnuThermal: TMenuItem
        Caption = 'Thermal'
        Hint = 'Thermal - false-colour view'
        OnClick = mnuThermalClick
      end
      object mnuXray: TMenuItem
        Caption = 'X-Ray'
        Hint = 'X-Ray - inverted colours'
        OnClick = mnuXrayClick
      end
      object N31: TMenuItem
        Caption = '-'
      end
      object mnuWind: TMenuItem
        Caption = 'Wind...'
        Hint = 'Streaks trailing from objects over the background in one direction'
        OnClick = mnuWindClick
      end
      object mnuGlitch: TMenuItem
        Caption = 'Glitch...'
        Hint = 
          'Digital image distortion '#8212' RGB shift, noise, horizontal slice sh' +
          'ift'
        OnClick = mnuGlitchClick
      end
      object N32: TMenuItem
        Caption = '-'
      end
      object mnuDistort: TMenuItem
        Caption = 'Distortions'
        object mnuBarrel: TMenuItem
          Caption = 'Barrel distortion...'
          Hint = 'Barrel / pincushion distortion'
          OnClick = mnuBarrelClick
        end
        object mnuArc: TMenuItem
          Caption = 'Arc distortion...'
          Hint = 'Arc distortion - bend image'
          OnClick = mnuArcClick
        end
        object mnuSwirl: TMenuItem
          Caption = 'Swirl...'
          Hint = 'Swirl - twist image'
          OnClick = mnuSwirlClick
        end
        object mnuWaterRipple: TMenuItem
          Caption = 'Water ripple...'
          Hint = 'Water ripple effect'
          OnClick = mnuWaterRippleClick
        end
        object mnuPolar: TMenuItem
          Caption = 'Polar distortion...'
          Hint = 'Polar distortion - little planet, tunnel, kaleidoscope'
          OnClick = mnuPolarClick
        end
        object mnuFisheye: TMenuItem
          Caption = 'Fisheye...'
          Hint = 'Fisheye - bulge the middle of the photo'
          OnClick = mnuFisheyeClick
        end
      end
      object mnuAmiga: TMenuItem
        Caption = 'Amiga'
        object mnuWB1: TMenuItem
          Caption = 'Workbench 1.x palette (OCS)...'
          Hint = '4-colour palette - Workbench 1.x (OCS)'
          OnClick = mnuWB1Click
        end
        object mnuWB2: TMenuItem
          Caption = 'Workbench 2.x/3.x palette...'
          Hint = '4-colour palette - Workbench 2.x/3.x'
          OnClick = mnuWB2Click
        end
        object mnuOCS32: TMenuItem
          Caption = 'OCS 32-colour palette...'
          Hint = '32-colour palette (4x4x2) - OCS'
          OnClick = mnuOCS32Click
        end
        object mnuEHB: TMenuItem
          Caption = 'EHB 64-colour palette...'
          Hint = '64-colour palette (4x4x4) - EHB'
          OnClick = mnuEHBClick
        end
        object mnuAGA256: TMenuItem
          Caption = 'AGA 256-colour palette...'
          Hint = '256-colour palette - AGA'
          OnClick = mnuAGA256Click
        end
        object mnuWB256: TMenuItem
          Caption = 'Workbench 256-colour palette...'
          Hint = '256-colour palette - Workbench 3.x'
          OnClick = mnuWB256Click
        end
        object mnuMagicWB: TMenuItem
          Caption = 'MagicWB palette (8 colours)...'
          Hint = '8-colour palette - MagicWB (MUI)'
          OnClick = mnuMagicWBClick
        end
        object mnuHAM6: TMenuItem
          Caption = 'HAM6 - 16 colours + Hold-Modify...'
          Hint = 'HAM6 simulation (16 base colours with hold-modify modes)'
          OnClick = mnuHAM6Click
        end
        object mnuHAM8: TMenuItem
          Caption = 'HAM8 - 64 colours + Hold-Modify...'
          Hint = 'HAM8 simulation (64 base colours with hold-modify modes)'
          OnClick = mnuHAM8Click
        end
        object mnuAmigaGradient: TMenuItem
          Caption = 'Copper...'
          Hint = 'Coloured horizontal bands blended into the image'
          OnClick = mnuAmigaGradientClick
        end
        object mnuAmigaGradientAgony: TMenuItem
          Caption = 'Agony (gradient)...'
          Hint = 'Gradient modelled on the background in the game Agony'
          OnClick = mnuAmigaGradientAgonyClick
        end
        object mnuAmigaBG: TMenuItem
          Caption = 'Amiga Background...'
          Hint = 'Image as a Workbench background in Amiga resolution'
          OnClick = mnuAmigaBGClick
        end
        object mnuAmigaBGS: TMenuItem
          Caption = 'Amiga Background (stretched, MagicWB)...'
          Hint = 'Scale image to Amiga resolution with stretched edge fill'
          OnClick = mnuAmigaBGSClick
        end
      end
      object mnuRetro: TMenuItem
        Caption = 'Other retro computers'
        object mnuC64: TMenuItem
          Caption = 'C64 '#8212' Pepto / Colodore...'
          Hint = 'Map to Commodore 64 palette with dithering'
          OnClick = mnuC64Click
        end
        object mnuZXSpectrum: TMenuItem
          Caption = 'ZX Spectrum...'
          Hint = 'Map to ZX Spectrum palette with dithering'
          OnClick = mnuZXSpectrumClick
        end
        object mnuMacintosh: TMenuItem
          Caption = 'Macintosh...'
          Hint = 'Map to a classic Macintosh palette with dithering'
          OnClick = mnuMacintoshClick
        end
        object mnuGameBoy: TMenuItem
          Caption = 'Game Boy '#8212' DMG / Pocket...'
          Hint = 'Map to Game Boy palette with dithering'
          OnClick = mnuGameBoyClick
        end
        object mnuNES: TMenuItem
          Caption = 'NES (Nestopia)...'
          Hint = 'Map to NES Nestopia palette with dithering'
          OnClick = mnuNESClick
        end
      end
      object N33: TMenuItem
        Caption = '-'
      end
      object mnuBlend: TMenuItem
        Caption = 'Effect Blend...'
        Hint = 'Blend two effects with a slider'
        OnClick = mnuBlendClick
      end
    end
    object mnuPrint: TMenuItem
      Caption = 'Print'
      object mnuRasterPunktowy: TMenuItem
        Caption = 'Dot raster...'
        Hint = 'Dot raster - rotated dot screen with tone curve'
        OnClick = mnuRasterPunktowyClick
      end
      object mnuLineRaster: TMenuItem
        Caption = 'Line raster...'
        Hint = 'Line raster - lines of varying thickness'
        OnClick = mnuLineRasterClick
      end
      object mnuRasterKrzyzowy: TMenuItem
        Caption = 'Cross raster...'
        Hint = 'Cross raster - two line sets at adjustable angles'
        OnClick = mnuRasterKrzyzowyClick
      end
      object mnuRastrCMYK: TMenuItem
        Caption = 'Raster CMYK...'
        Hint = 'Raster CMYK '#8212' four-colour printing screens'
        OnClick = mnuRastrCMYKClick
      end
      object N34: TMenuItem
        Caption = '-'
      end
      object mnuPoisson: TMenuItem
        Caption = 'Poisson raster...'
        Hint = 'Poisson raster - scattered dots using Poisson distribution'
        OnClick = mnuPoissonClick
      end
      object mnuPatternRasters: TMenuItem
        Caption = 'Pattern rasters'
        object mnuEngraving: TMenuItem
          Caption = 'Engraving...'
          Hint = 'Engraving - line engraving simulation'
          OnClick = mnuEngravingClick
        end
        object mnuCrosshatch: TMenuItem
          Caption = 'Crosshatch...'
          Hint = 'Crosshatch lines at two angles'
          OnClick = mnuCrosshatchClick
        end
        object mnuHalftone: TMenuItem
          Caption = 'Halftone...'
          Hint = 'Halftone - growing dots based on brightness'
          OnClick = mnuHalftoneClick
        end
        object mnuStipple: TMenuItem
          Caption = 'Stipple...'
          Hint = 'Stipple - dot density based on brightness'
          OnClick = mnuStippleClick
        end
        object mnuDice: TMenuItem
          Caption = 'Dice...'
          Hint = 'Dice - dice eyes pattern'
          OnClick = mnuDiceClick
        end
      end
      object N35: TMenuItem
        Caption = '-'
      end
      object mnuLinocut2: TMenuItem
        Caption = 'Linocut...'
        Hint = 'Linocut - large shapes with smooth cut edges'
        OnClick = mnuLinocut2Click
      end
      object mnuStencil: TMenuItem
        Caption = 'Mimeograph...'
        Hint = 'Mimeograph '#8212' ink edges on white background'
        OnClick = mnuStencilClick
      end
      object mnuScreenPrint: TMenuItem
        Caption = 'Screen print...'
        Hint = 'Single-colour screen print - greyscale + halftone on background'
        OnClick = mnuScreenPrintClick
      end
      object mnuRiso: TMenuItem
        Caption = 'Multicolour screen print...'
        Hint = 'Multicolour screen print '#8212' CMYK sets or any two of 18 inks'
        OnClick = mnuRisoClick
      end
      object mnuRisoV3: TMenuItem
        Caption = 'Ink palette...'
        Hint = 'Ink palette '#8212' the image made only of the chosen inks'
        OnClick = mnuRisoV3Click
      end
      object mnuDuplicator: TMenuItem
        Caption = 'Risograph...'
        Hint = 'Risograph '#8212' spot inks printed layer by layer'
        OnClick = mnuDuplicatorClick
      end
      object N36: TMenuItem
        Caption = '-'
      end
      object mnuCMYK: TMenuItem
        Caption = 'CMYK misregistration...'
        Hint = 'CMYK misregistration'
        OnClick = mnuCMYKClick
      end
      object mnuTshirt: TMenuItem
        Caption = 'T-Shirt Design...'
        Hint = 'T-shirt design '#8212' image split into ink areas for screen printing'
        OnClick = mnuTshirtClick
      end
    end
    object mnuTools: TMenuItem
      Caption = 'Tools'
      OnClick = mnuToolsClick
      object mnuSelPanel: TMenuItem
        Caption = 'Selection...'
        Hint = 'Selection and protection mask panel (Z)'
        ShortCut = 90
        OnClick = mnuSelPanelClick
      end
      object mnuSelColorRange: TMenuItem
        Caption = 'Select by colour or tones...'
        OnClick = mnuSelColorRangeClick
      end
      object mnuSelSize: TMenuItem
        Caption = 'Selection size...'
        Hint = 'Selection size'
        ShortCut = 24658
        OnClick = mnuSelSizeClick
      end
      object mnuCropToSel: TMenuItem
        Caption = 'Crop to selection'
        Hint = 'Crop to selection'
        ShortCut = 67
        OnClick = mnuCropToSelClick
      end
      object N37: TMenuItem
        Caption = '-'
      end
      object mnuCanvasSize: TMenuItem
        Caption = 'Frame and passe-partout...'
        Hint = 'Add a margin around the photo - frame and passe-partout'
        OnClick = mnuCanvasSizeClick
      end
      object mnuExifFrame: TMenuItem
        Caption = 'EXIF data frame...'
        Hint = 'Frame with the camera, lens and exposure from EXIF under the photo'
        OnClick = mnuExifFrameClick
      end
      object mnuPhotoPrint: TMenuItem
        Caption = 'Photo print...'
        Hint = 'Print from the old days: size, paper and a straight or deckled edge'
        OnClick = mnuPhotoPrintClick
      end
      object mnuWatermark: TMenuItem
        Caption = 'Watermark...'
        Hint = 'Sign the photo with text or a logo'
        OnClick = mnuWatermarkClick
      end
      object N38: TMenuItem
        Caption = '-'
      end
      object mnuTimelapse: TMenuItem
        Caption = 'Timelapse...'
        Hint = 'Video or slideshow from a folder of photos'
        OnClick = mnuTimelapseClick
      end
      object mnuTiles: TMenuItem
        Caption = 'Tiling...'
        Hint = 'Tile image to fill target dimensions'
        OnClick = mnuTilesClick
      end
      object mnuImageFromDice: TMenuItem
        Caption = 'Image from dice...'
        Hint = 'Mosaic of dice, with the number of dice needed'
        OnClick = mnuImageFromDiceClick
      end
      object mnuStereogram: TMenuItem
        Caption = 'Stereogram...'
        Hint = 'Autostereogram from image brightness'
        OnClick = mnuStereogramClick
      end
      object mnuCompareTwoImages: TMenuItem
        Caption = 'Compare two images...'
        Hint = 'Two files side by side in one image'
        OnClick = mnuCompareTwoImagesClick
      end
      object N39: TMenuItem
        Caption = '-'
      end
      object mnuHideMessage: TMenuItem
        Caption = 'Hidden message...'
        Hint = 'Hide text in the image, invisible to the eye, or read it'
        OnClick = mnuHideMessageClick
      end
      object mnuRecover: TMenuItem
        Caption = 'Recovery from damaged files...'
        Hint = 'Finds what is left of a photo in a damaged file'
        OnClick = mnuRecoverClick
      end
    end
    object mnuMacro: TMenuItem
      Caption = 'Macro'
      object mnuMacroStart: TMenuItem
        Caption = 'Start recording'
        Hint = 'Start recording a macro'
        OnClick = mnuMacroStartClick
      end
      object mnuMacroStop: TMenuItem
        Caption = 'Stop and save'
        Enabled = False
        Hint = 'Stop recording and save the macro'
        OnClick = mnuMacroStopClick
      end
      object mnuMacroCancel: TMenuItem
        Caption = 'Cancel recording'
        Enabled = False
        Hint = 'Cancel recording without saving'
        OnClick = mnuMacroCancelClick
      end
      object N20: TMenuItem
        Caption = '-'
      end
      object mnuBatch: TMenuItem
        Caption = 'Batch processing...'
        Hint = 'Apply a saved macro to all images in a folder'
        OnClick = mnuBatchClick
      end
      object mnuMacroManage: TMenuItem
        Caption = 'Manage macros...'
        Hint = 'Play, rename or delete macros'
        OnClick = mnuMacroManageClick
      end
    end
    object mnuSettings: TMenuItem
      Caption = 'Settings'
      object mnuSettingsLang: TMenuItem
        Caption = 'Language...'
        Hint = 'Change application language'
        OnClick = mnuSettingsLangClick
      end
      object mnuSettingsQuality: TMenuItem
        Caption = 'Export quality...'
        Hint = 'Set JPEG, WebP and TIFF export quality'
        OnClick = mnuSettingsQualityClick
      end
      object mnuSettingsInterface: TMenuItem
        Tag = 1
        Caption = 'Interface...'
        Hint = 'Interface settings'
        OnClick = mnuSettingsInterfaceClick
      end
      object mnuSettingsPerformance: TMenuItem
        Caption = 'Performance...'
        Hint = 'Performance and maximum working resolution'
        OnClick = mnuSettingsPerformanceClick
      end
    end
    object mnuHelp: TMenuItem
      Caption = 'Help'
      object mnuHelpGuide: TMenuItem
        Caption = 'Quick guide'
        Hint = 'Open the quick guide in your web browser'
        OnClick = mnuHelpGuideClick
      end
      object mnuHelpShortcuts: TMenuItem
        Caption = 'Keyboard shortcuts'
        Hint = 'Show keyboard shortcuts'
        OnClick = mnuHelpShortcutsClick
      end
      object N29: TMenuItem
        Caption = '-'
      end
      object mnuLauncher: TMenuItem
        Caption = 'Launcher'
        Hint = 'Quick action launcher'
        ShortCut = 87
        OnClick = mnuLauncherClick
      end
      object mnuHelpSelection: TMenuItem
        Caption = 'Selection'
        Hint = 'Selection and protection mask panel (Z)'
        ShortCut = 90
        OnClick = mnuSelPanelClick
      end
      object mnuToolsPanel: TMenuItem
        Caption = 'Retouch'
        Hint = 'Retouch panel '#8212' brushes and tools (R)'
        ShortCut = 82
        OnClick = mnuToolsPanelClick
      end
      object N25: TMenuItem
        Caption = '-'
      end
      object mnuHelpOnlineDocs: TMenuItem
        Caption = 'Program website'
        Hint = 'Open the Fotografista website in your web browser'
        OnClick = mnuHelpOnlineDocsClick
      end
      object N26: TMenuItem
        Caption = '-'
      end
      object mnuHelpBenchmark: TMenuItem
        Caption = 'Performance measurement'
        Hint = 'Measure the performance of graphic effects'
        OnClick = mnuHelpBenchmarkClick
      end
      object N27: TMenuItem
        Caption = '-'
      end
      object mnuHelpAbout: TMenuItem
        Caption = 'About'
        Hint = 'About Fotografista'
        OnClick = mnuHelpAboutClick
      end
    end
  end
end
