object SpotlightDlg: TSpotlightDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Spotlight'
  ClientHeight = 460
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
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object lblHint: TLabel
    Left = 400
    Top = 325
    Width = 230
    Height = 15
    Caption = 'Click the preview to set the centre.'
    StyleElements = [seClient, seBorder]
  end
  object lblExposure: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Exposure (0-200%):'
    StyleElements = [seClient, seBorder]
  end
  object tbExposure: TTrackBar
    Left = 120
    Top = 15
    Width = 150
    Height = 25
    Max = 200
    Position = 100
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblExposureVal: TLabel
    Left = 275
    Top = 20
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblAmbient: TLabel
    Left = 15
    Top = 55
    Width = 100
    Height = 15
    Caption = 'Ambient light (0-100%):'
    StyleElements = [seClient, seBorder]
  end
  object tbAmbient: TTrackBar
    Left = 120
    Top = 50
    Width = 150
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblAmbientVal: TLabel
    Left = 275
    Top = 55
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblAmbColor: TLabel
    Left = 15
    Top = 90
    Width = 100
    Height = 15
    Caption = 'Ambient colour:'
    StyleElements = [seClient, seBorder]
  end
  object pnlAmbColor: TPanel
    Left = 120
    Top = 85
    Width = 45
    Height = 25
    Cursor = crHandPoint
    BevelOuter = bvLowered
    Color = clWhite
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    TabOrder = 2
    OnClick = pnlAmbColorClick
  end
  object lblLight: TLabel
    Left = 15
    Top = 125
    Width = 100
    Height = 15
    Caption = 'Light (0-100%):'
    StyleElements = [seClient, seBorder]
  end
  object tbLight: TTrackBar
    Left = 120
    Top = 120
    Width = 150
    Height = 25
    Max = 100
    Position = 80
    TabOrder = 3
    OnChange = ControlChange
  end
  object lblLightVal: TLabel
    Left = 275
    Top = 125
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '80'
    StyleElements = [seClient, seBorder]
  end
  object lblLightColor: TLabel
    Left = 15
    Top = 160
    Width = 100
    Height = 15
    Caption = 'Light colour:'
    StyleElements = [seClient, seBorder]
  end
  object cbLightColor: TComboBox
    Left = 120
    Top = 157
    Width = 150
    Height = 23
    Style = csDropDownList
    TabOrder = 4
    OnChange = cbLightColorChange
  end
  object lblReach: TLabel
    Left = 15
    Top = 195
    Width = 100
    Height = 15
    Caption = 'Reach (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbReach: TTrackBar
    Left = 120
    Top = 190
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 75
    TabOrder = 5
    OnChange = ControlChange
  end
  object lblReachVal: TLabel
    Left = 275
    Top = 195
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '75'
    StyleElements = [seClient, seBorder]
  end
  object lblSpread: TLabel
    Left = 15
    Top = 230
    Width = 100
    Height = 15
    Caption = 'Beam spread (1-90'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbSpread: TTrackBar
    Left = 120
    Top = 225
    Width = 150
    Height = 25
    Max = 90
    Min = 1
    Position = 40
    TabOrder = 6
    OnChange = ControlChange
  end
  object lblSpreadVal: TLabel
    Left = 275
    Top = 230
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '40'
    StyleElements = [seClient, seBorder]
  end
  object lblSoftness: TLabel
    Left = 15
    Top = 230
    Width = 100
    Height = 15
    Caption = 'Edge softness (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbSoftness: TTrackBar
    Left = 120
    Top = 225
    Width = 150
    Height = 25
    Max = 100
    Position = 60
    TabOrder = 7
    OnChange = ControlChange
  end
  object lblSoftnessVal: TLabel
    Left = 275
    Top = 230
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '60'
    StyleElements = [seClient, seBorder]
  end
  object lblHeight: TLabel
    Left = 15
    Top = 265
    Width = 100
    Height = 15
    Caption = 'Lamp height (0-90'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbHeight: TTrackBar
    Left = 120
    Top = 260
    Width = 150
    Height = 25
    Max = 90
    Position = 90
    TabOrder = 8
    OnChange = ControlChange
  end
  object lblHeightVal: TLabel
    Left = 275
    Top = 265
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '90'
    StyleElements = [seClient, seBorder]
  end
  object lblDirection: TLabel
    Left = 15
    Top = 300
    Width = 100
    Height = 15
    Caption = 'Direction (0-359'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbDirection: TTrackBar
    Left = 120
    Top = 295
    Width = 150
    Height = 25
    Max = 359
    TabOrder = 9
    OnChange = ControlChange
  end
  object lblDirectionVal: TLabel
    Left = 275
    Top = 300
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object pboxLamp: TPaintBox
    Left = 15
    Top = 340
    Width = 300
    Height = 110
    OnMouseDown = pboxLampMouseDown
    OnMouseMove = pboxLampMouseMove
    OnMouseUp = pboxLampMouseUp
    OnPaint = pboxLampPaint
  end
  object btnOK: TButton
    Left = 570
    Top = 420
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 10
  end
  object btnCancel: TButton
    Left = 661
    Top = 420
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 11
  end
end
