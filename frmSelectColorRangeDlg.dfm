object SelectColorRangeDlg: TSelectColorRangeDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Select by colour or tones'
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
    OnPaint = pboxPreviewPaint
  end
  object lblHint: TLabel
    Left = 400
    Top = 325
    Width = 100
    Height = 15
    Caption = 'Click picks a colour, Shift adds, Alt subtracts'
    StyleElements = [seClient, seBorder]
  end
  object lblMode: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Mode'
    StyleElements = [seClient, seBorder]
  end
  object cbMode: TComboBox
    Left = 120
    Top = 15
    Width = 150
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblColour: TLabel
    Left = 15
    Top = 57
    Width = 100
    Height = 15
    Caption = 'Colour'
    StyleElements = [seClient, seBorder]
  end
  object shpColour: TShape
    Left = 120
    Top = 52
    Width = 50
    Height = 25
  end
  object lblTol: TLabel
    Left = 15
    Top = 97
    Width = 100
    Height = 15
    Caption = 'Tolerance'
    StyleElements = [seClient, seBorder]
  end
  object tbTol: TTrackBar
    Left = 120
    Top = 92
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 30
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblTolVal: TLabel
    Left = 275
    Top = 97
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object lblSoft: TLabel
    Left = 15
    Top = 129
    Width = 100
    Height = 15
    Caption = 'Transition softness (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbSoft: TTrackBar
    Left = 120
    Top = 124
    Width = 150
    Height = 25
    Max = 100
    Position = 25
    TabOrder = 2
    OnChange = ControlChange
  end
  object lblSoftVal: TLabel
    Left = 275
    Top = 129
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '25'
    StyleElements = [seClient, seBorder]
  end
  object lblPreview: TLabel
    Left = 15
    Top = 168
    Width = 100
    Height = 15
    Caption = 'Preview'
    StyleElements = [seClient, seBorder]
  end
  object cbPreview: TComboBox
    Left = 120
    Top = 165
    Width = 150
    Height = 23
    Style = csDropDownList
    TabOrder = 3
    OnChange = ControlChange
  end
  object btnOK: TButton
    Left = 580
    Top = 420
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 666
    Top = 420
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
