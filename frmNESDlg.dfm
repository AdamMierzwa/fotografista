object NESDlg: TNESDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'NES (Nestopia)'
  ClientHeight = 451
  ClientWidth = 430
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
  object pboxPreview: TPaintBox
    Left = 15
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object rgDither: TRadioGroup
    Left = 15
    Top = 331
    Width = 400
    Height = 45
    Caption = 'Dithering'
    Columns = 2
    Items.Strings = (
      'Enabled'
      'Disabled')
    ItemIndex = 0
    TabOrder = 0
    OnClick = rgDitherClick
  end
  object lblScreen: TLabel
    Left = 15
    Top = 390
    Width = 100
    Height = 15
    Caption = 'Computer screen'
    StyleElements = [seClient, seBorder]
  end
  object cbScreen: TComboBox
    Left = 130
    Top = 386
    Width = 200
    Height = 23
    Style = csDropDownList
    ParentShowHint = False
    ShowHint = True
    TabOrder = 1
    OnChange = cbScreenChange
  end
  object btnOK: TButton
    Left = 240
    Top = 421
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 331
    Top = 421
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
