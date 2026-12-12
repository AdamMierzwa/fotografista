object RisoDlg: TRisoDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Multicolour screen print'
  ClientHeight = 465
  ClientWidth = 640
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poOwnerFormCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object lblSep: TLabel
    Left = 15
    Top = 15
    Width = 85
    Height = 15
    Caption = 'Ink separation:'
    StyleElements = [seClient, seBorder]
  end
  object rbBright: TRadioButton
    Left = 110
    Top = 14
    Width = 110
    Height = 17
    Caption = 'By brightness'
    Checked = True
    TabOrder = 3
    TabStop = True
    OnClick = rbSepClick
  end
  object rbHue: TRadioButton
    Left = 230
    Top = 14
    Width = 80
    Height = 17
    Caption = 'By hue'
    TabOrder = 4
    OnClick = rbSepClick
  end
  object rbColors: TRadioButton
    Left = 320
    Top = 14
    Width = 90
    Height = 17
    Caption = 'Operator'#39's choice'
    TabOrder = 6
    OnClick = rbSepClick
  end
  object lstPalettes: TListBox
    Left = 15
    Top = 15
    Width = 230
    Height = 395
    ItemHeight = 15
    TabOrder = 0
    OnClick = lstPalettesClick
  end
  object pboxPreview: TPaintBox
    Left = 260
    Top = 15
    Width = 365
    Height = 395
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 640
    Top = 15
    Width = 365
    Height = 395
    OnPaint = pboxZoomPaint
  end
  object chkZoom2: TCheckBox
    Left = 640
    Top = 416
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 5
    OnClick = chkZoom2Click
  end
  object btnOK: TButton
    Left = 450
    Top = 430
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 541
    Top = 430
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
