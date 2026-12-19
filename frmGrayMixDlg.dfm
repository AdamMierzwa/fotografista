object GrayMixDlg: TGrayMixDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Grayscale with filters'
  ClientHeight = 560
  ClientWidth = 760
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
    Left = 340
    Top = 15
    Width = 400
    Height = 300
    OnMouseDown = pboxPreviewMouseDown
    OnPaint = pboxPreviewPaint
  end
  object lblFilter: TLabel
    Left = 15
    Top = 18
    Width = 30
    Height = 15
    Caption = 'Filter'
    StyleElements = [seClient, seBorder]
  end
  object cbFilter: TComboBox
    Left = 90
    Top = 15
    Width = 160
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = cbFilterChange
  end
  object btnReset: TButton
    Left = 220
    Top = 45
    Width = 85
    Height = 25
    Caption = 'Reset'
    TabOrder = 1
    OnClick = btnResetClick
  end
  object lblMix0: TLabel
    Left = 15
    Top = 90
    Width = 60
    Height = 15
    Caption = 'Reds'
    StyleElements = [seClient, seBorder]
  end
  object tbMix0: TTrackBar
    Left = 90
    Top = 85
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 2
    OnChange = tbMixChange
  end
  object lblMixVal0: TLabel
    Left = 265
    Top = 90
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix1: TLabel
    Left = 15
    Top = 122
    Width = 60
    Height = 15
    Caption = 'Oranges'
    StyleElements = [seClient, seBorder]
  end
  object tbMix1: TTrackBar
    Left = 90
    Top = 117
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 3
    OnChange = tbMixChange
  end
  object lblMixVal1: TLabel
    Left = 265
    Top = 122
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix2: TLabel
    Left = 15
    Top = 154
    Width = 60
    Height = 15
    Caption = 'Yellows'
    StyleElements = [seClient, seBorder]
  end
  object tbMix2: TTrackBar
    Left = 90
    Top = 149
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 4
    OnChange = tbMixChange
  end
  object lblMixVal2: TLabel
    Left = 265
    Top = 154
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix3: TLabel
    Left = 15
    Top = 186
    Width = 60
    Height = 15
    Caption = 'Greens'
    StyleElements = [seClient, seBorder]
  end
  object tbMix3: TTrackBar
    Left = 90
    Top = 181
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 5
    OnChange = tbMixChange
  end
  object lblMixVal3: TLabel
    Left = 265
    Top = 186
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix4: TLabel
    Left = 15
    Top = 218
    Width = 60
    Height = 15
    Caption = 'Aquas'
    StyleElements = [seClient, seBorder]
  end
  object tbMix4: TTrackBar
    Left = 90
    Top = 213
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 6
    OnChange = tbMixChange
  end
  object lblMixVal4: TLabel
    Left = 265
    Top = 218
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix5: TLabel
    Left = 15
    Top = 250
    Width = 60
    Height = 15
    Caption = 'Blues'
    StyleElements = [seClient, seBorder]
  end
  object tbMix5: TTrackBar
    Left = 90
    Top = 245
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 7
    OnChange = tbMixChange
  end
  object lblMixVal5: TLabel
    Left = 265
    Top = 250
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix6: TLabel
    Left = 15
    Top = 282
    Width = 60
    Height = 15
    Caption = 'Purples'
    StyleElements = [seClient, seBorder]
  end
  object tbMix6: TTrackBar
    Left = 90
    Top = 277
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 8
    OnChange = tbMixChange
  end
  object lblMixVal6: TLabel
    Left = 265
    Top = 282
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblMix7: TLabel
    Left = 15
    Top = 314
    Width = 60
    Height = 15
    Caption = 'Magentas'
    StyleElements = [seClient, seBorder]
  end
  object tbMix7: TTrackBar
    Left = 90
    Top = 309
    Width = 170
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 9
    OnChange = tbMixChange
  end
  object lblMixVal7: TLabel
    Left = 265
    Top = 314
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 580
    Top = 520
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 10
  end
  object btnCancel: TButton
    Left = 666
    Top = 520
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 11
  end
end
