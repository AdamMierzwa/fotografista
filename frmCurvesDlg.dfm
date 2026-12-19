object CurvesDlg: TCurvesDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Curves'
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
  object pboxCurve: TPaintBox
    Left = 15
    Top = 15
    Width = 256
    Height = 256
    OnMouseDown = pboxCurveMouseDown
    OnMouseMove = pboxCurveMouseMove
    OnMouseUp = pboxCurveMouseUp
    OnPaint = pboxCurvePaint
  end
  object lblInOut: TLabel
    Left = 15
    Top = 278
    Width = 256
    Height = 18
    AutoSize = False
    Caption = 'Input'
    StyleElements = [seClient, seBorder]
  end
  object rbRGB: TRadioButton
    Tag = 0
    Left = 15
    Top = 305
    Width = 55
    Height = 19
    Caption = 'RGB'
    Checked = True
    TabOrder = 0
    TabStop = True
    OnClick = rbChannelClick
  end
  object rbRed: TRadioButton
    Tag = 1
    Left = 75
    Top = 305
    Width = 60
    Height = 19
    Caption = 'Red'
    TabOrder = 1
    OnClick = rbChannelClick
  end
  object rbGreen: TRadioButton
    Tag = 2
    Left = 140
    Top = 305
    Width = 65
    Height = 19
    Caption = 'Green'
    TabOrder = 2
    OnClick = rbChannelClick
  end
  object rbBlue: TRadioButton
    Tag = 3
    Left = 210
    Top = 305
    Width = 60
    Height = 19
    Caption = 'Blue'
    TabOrder = 3
    OnClick = rbChannelClick
  end
  object btnReset: TButton
    Left = 186
    Top = 332
    Width = 85
    Height = 25
    Caption = 'Reset'
    TabOrder = 4
    OnClick = btnResetClick
  end
  object chkClip: TCheckBox
    Left = 15
    Top = 370
    Width = 256
    Height = 17
    Hint = 'Red '#8212' clipped highlights; blue '#8212' pure black'
    ShowHint = True
    Caption = 'Show pure white and black'
    TabOrder = 5
    OnClick = chkClipClick
  end
  object btnOK: TButton
    Left = 540
    Top = 520
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 6
  end
  object btnCancel: TButton
    Left = 626
    Top = 520
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 7
  end
end
