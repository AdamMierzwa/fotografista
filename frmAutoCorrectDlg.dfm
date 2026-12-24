object AutoCorrectDlg: TAutoCorrectDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Automatic correction'
  ClientHeight = 460
  ClientWidth = 640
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
    Left = 220
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object rbTone: TRadioButton
    Left = 15
    Top = 15
    Width = 180
    Height = 19
    Caption = 'Auto tone'
    TabOrder = 0
    OnClick = rbKindClick
  end
  object rbContrast: TRadioButton
    Left = 15
    Top = 42
    Width = 180
    Height = 19
    Caption = 'Auto contrast'
    TabOrder = 1
    OnClick = rbKindClick
  end
  object rbColor: TRadioButton
    Left = 15
    Top = 69
    Width = 180
    Height = 19
    Caption = 'Auto colour'
    TabOrder = 2
    OnClick = rbKindClick
  end
  object rbBrightness: TRadioButton
    Left = 15
    Top = 96
    Width = 180
    Height = 19
    Caption = 'Auto brightness'
    TabOrder = 3
    OnClick = rbKindClick
  end
  object btnOK: TButton
    Left = 450
    Top = 420
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 540
    Top = 420
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
