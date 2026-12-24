object ClarityDlg: TClarityDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Clarity'
  ClientHeight = 360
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
    OnPaint = pboxPreviewPaint
  end
  object lblStrength: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Strength'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 40
    Width = 200
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblStrengthVal: TLabel
    Left = 220
    Top = 45
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblRadius: TLabel
    Left = 15
    Top = 80
    Width = 100
    Height = 15
    Caption = 'Radius'
    StyleElements = [seClient, seBorder]
  end
  object tbRadius: TTrackBar
    Left = 15
    Top = 100
    Width = 200
    Height = 25
    Max = 80
    Min = 10
    Position = 30
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblRadiusVal: TLabel
    Left = 220
    Top = 105
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '3.0%'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 510
    Top = 325
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 600
    Top = 325
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
