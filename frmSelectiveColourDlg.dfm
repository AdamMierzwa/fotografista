object SelectiveColourDlg: TSelectiveColourDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Selective colour'
  ClientHeight = 420
  ClientWidth = 700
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
    Left = 285
    Top = 15
    Width = 400
    Height = 300
    OnMouseDown = pboxPreviewMouseDown
    OnPaint = pboxPreviewPaint
  end
  object lblRange: TLabel
    Left = 15
    Top = 18
    Width = 75
    Height = 15
    Caption = 'Colour range:'
    StyleElements = [seClient, seBorder]
  end
  object cbRange: TComboBox
    Left = 100
    Top = 15
    Width = 160
    Height = 23
    Style = csDropDownList
    DropDownCount = 8
    TabOrder = 0
    OnChange = cbRangeChange
  end
  object btnReset: TButton
    Left = 175
    Top = 46
    Width = 85
    Height = 25
    Caption = 'Reset range'
    TabOrder = 1
    OnClick = btnResetClick
  end
  object lblHue: TLabel
    Left = 15
    Top = 85
    Width = 30
    Height = 15
    Caption = 'Hue:'
    StyleElements = [seClient, seBorder]
  end
  object tbHue: TTrackBar
    Left = 15
    Top = 102
    Width = 200
    Height = 25
    Max = 30
    Min = -30
    TabOrder = 2
    OnChange = tbSliderChange
  end
  object lblHueVal: TLabel
    Left = 220
    Top = 106
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblSat: TLabel
    Left = 15
    Top = 140
    Width = 60
    Height = 15
    Caption = 'Saturation:'
    StyleElements = [seClient, seBorder]
  end
  object tbSat: TTrackBar
    Left = 15
    Top = 157
    Width = 200
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 3
    OnChange = tbSliderChange
  end
  object lblSatVal: TLabel
    Left = 220
    Top = 161
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblLight: TLabel
    Left = 15
    Top = 195
    Width = 60
    Height = 15
    Caption = 'Lightness:'
    StyleElements = [seClient, seBorder]
  end
  object tbLight: TTrackBar
    Left = 15
    Top = 212
    Width = 200
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 4
    OnChange = tbSliderChange
  end
  object lblLightVal: TLabel
    Left = 220
    Top = 216
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 520
    Top = 330
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 611
    Top = 330
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
