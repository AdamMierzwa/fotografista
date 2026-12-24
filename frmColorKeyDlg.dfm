object ColorKeyDlg: TColorKeyDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Keep one colour'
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
    Width = 230
    Height = 15
    Caption = 'Click the colour to keep in the preview'
    StyleElements = [seClient, seBorder]
  end
  object lblColour: TLabel
    Left = 15
    Top = 20
    Width = 40
    Height = 15
    Caption = 'Colour'
    StyleElements = [seClient, seBorder]
  end
  object shpColour: TShape
    Left = 120
    Top = 15
    Width = 50
    Height = 25
  end
  object lblTol: TLabel
    Left = 15
    Top = 65
    Width = 60
    Height = 15
    Caption = 'Tolerance'
    StyleElements = [seClient, seBorder]
  end
  object tbTol: TTrackBar
    Left = 120
    Top = 60
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 25
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblTolVal: TLabel
    Left = 275
    Top = 65
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '25'
    StyleElements = [seClient, seBorder]
  end
  object lblSoft: TLabel
    Left = 15
    Top = 97
    Width = 100
    Height = 15
    Caption = 'Transition softness (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbSoft: TTrackBar
    Left = 120
    Top = 92
    Width = 150
    Height = 25
    Max = 100
    Position = 30
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblSoftVal: TLabel
    Left = 275
    Top = 97
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object chkConnected: TCheckBox
    Left = 15
    Top = 130
    Width = 300
    Height = 19
    Caption = 'Only the area connected to the clicked spot'
    TabOrder = 2
    OnClick = ControlChange
  end
  object lblRest: TLabel
    Left = 15
    Top = 168
    Width = 90
    Height = 15
    Caption = 'Rest of the photo'
    StyleElements = [seClient, seBorder]
  end
  object cbRest: TComboBox
    Left = 120
    Top = 165
    Width = 150
    Height = 23
    Style = csDropDownList
    TabOrder = 3
    OnChange = ControlChange
  end
  object lblSat: TLabel
    Left = 15
    Top = 205
    Width = 90
    Height = 15
    Caption = 'Rest saturation'
    StyleElements = [seClient, seBorder]
  end
  object tbSat: TTrackBar
    Left = 120
    Top = 200
    Width = 150
    Height = 25
    Max = 100
    TabOrder = 4
    OnChange = ControlChange
  end
  object lblSatVal: TLabel
    Left = 275
    Top = 205
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 580
    Top = 420
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 666
    Top = 420
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
