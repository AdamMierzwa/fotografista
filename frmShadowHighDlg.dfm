object ShadowHighDlg: TShadowHighDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Shadows and highlights'
  ClientHeight = 560
  ClientWidth = 720
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poMainFormCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object pboxPreview: TPaintBox
    Left = 300
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object pboxHist: TPaintBox
    Left = 15
    Top = 15
    Width = 256
    Height = 192
    OnPaint = pboxHistPaint
  end
  object lblScale: TLabel
    Left = 15
    Top = 218
    Width = 90
    Height = 15
    Caption = 'Histogram scale'
    StyleElements = [seClient, seBorder]
  end
  object cmbScale: TComboBox
    Left = 120
    Top = 214
    Width = 60
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = cmbScaleChange
  end
  object rbRGB: TRadioButton
    Tag = 0
    Left = 15
    Top = 248
    Width = 60
    Height = 20
    Caption = 'RGB'
    Checked = True
    TabOrder = 1
    TabStop = True
    OnClick = rbChannelClick
  end
  object rbRed: TRadioButton
    Tag = 1
    Left = 80
    Top = 248
    Width = 60
    Height = 20
    Caption = 'Red'
    TabOrder = 2
    OnClick = rbChannelClick
  end
  object rbGreen: TRadioButton
    Tag = 2
    Left = 145
    Top = 248
    Width = 60
    Height = 20
    Caption = 'Green'
    TabOrder = 3
    OnClick = rbChannelClick
  end
  object rbBlue: TRadioButton
    Tag = 3
    Left = 210
    Top = 248
    Width = 60
    Height = 20
    Caption = 'Blue'
    TabOrder = 4
    OnClick = rbChannelClick
  end
  object lblHighlights: TLabel
    Left = 15
    Top = 280
    Width = 60
    Height = 15
    Caption = 'Highlights'
    StyleElements = [seClient, seBorder]
  end
  object tbHighlights: TTrackBar
    Left = 15
    Top = 297
    Width = 210
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 5
    OnChange = tbSliderChange
  end
  object lblHighlightsVal: TLabel
    Left = 231
    Top = 301
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMidtones: TLabel
    Left = 15
    Top = 330
    Width = 60
    Height = 15
    Caption = 'Midtones'
    StyleElements = [seClient, seBorder]
  end
  object tbMidtones: TTrackBar
    Left = 15
    Top = 347
    Width = 210
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 6
    OnChange = tbSliderChange
  end
  object lblMidtonesVal: TLabel
    Left = 231
    Top = 351
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblShadows: TLabel
    Left = 15
    Top = 380
    Width = 60
    Height = 15
    Caption = 'Shadows'
    StyleElements = [seClient, seBorder]
  end
  object tbShadows: TTrackBar
    Left = 15
    Top = 397
    Width = 210
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 7
    OnChange = tbSliderChange
  end
  object lblShadowsVal: TLabel
    Left = 231
    Top = 401
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object btnReset: TButton
    Left = 15
    Top = 440
    Width = 85
    Height = 25
    Caption = 'Reset'
    TabOrder = 8
    OnClick = btnResetClick
  end
  object btnAuto: TButton
    Left = 105
    Top = 440
    Width = 85
    Height = 25
    Caption = 'Automatic'
    TabOrder = 9
    OnClick = btnAutoClick
  end
  object btnOK: TButton
    Left = 530
    Top = 520
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 10
  end
  object btnCancel: TButton
    Left = 620
    Top = 520
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 11
  end
end
