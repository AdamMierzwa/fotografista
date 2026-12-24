object RadialBlurDlg: TRadialBlurDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Radial blur'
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
  object lblKind: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Blur type'
    StyleElements = [seClient, seBorder]
  end
  object cbKind: TComboBox
    Left = 120
    Top = 17
    Width = 150
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblStrength: TLabel
    Left = 15
    Top = 55
    Width = 100
    Height = 15
    Caption = 'Strength (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 120
    Top = 50
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 30
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblStrengthVal: TLabel
    Left = 275
    Top = 55
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object lblCx: TLabel
    Left = 15
    Top = 90
    Width = 100
    Height = 15
    Caption = 'Centre X (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbCx: TTrackBar
    Left = 120
    Top = 85
    Width = 150
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 2
    OnChange = ControlChange
  end
  object lblCxVal: TLabel
    Left = 275
    Top = 90
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblCy: TLabel
    Left = 15
    Top = 125
    Width = 100
    Height = 15
    Caption = 'Centre Y (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbCy: TTrackBar
    Left = 120
    Top = 120
    Width = 150
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 3
    OnChange = ControlChange
  end
  object lblCyVal: TLabel
    Left = 275
    Top = 125
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 570
    Top = 420
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 661
    Top = 420
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
