object DiceImgDlg: TDiceImgDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Image from dice'
  ClientHeight = 470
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
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 15
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxZoomPaint
  end
  object lblDie: TLabel
    Left = 15
    Top = 331
    Width = 47
    Height = 15
    Caption = 'Die size:'
    StyleElements = [seClient, seBorder]
  end
  object cbDie: TComboBox
    Left = 90
    Top = 327
    Width = 80
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = SettingChange
  end
  object lblLong: TLabel
    Left = 15
    Top = 356
    Width = 214
    Height = 15
    Caption = 'Longer side of the picture (30-200 cm):'
    StyleElements = [seClient, seBorder]
  end
  object tbLong: TTrackBar
    Left = 15
    Top = 375
    Width = 400
    Height = 25
    Max = 40
    Min = 6
    PageSize = 4
    Position = 20
    TabOrder = 1
    OnChange = SettingChange
  end
  object lblLongVal: TLabel
    Left = 15
    Top = 405
    Width = 400
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object chkBlack: TCheckBox
    Left = 15
    Top = 425
    Width = 200
    Height = 17
    Hint = 'Dice with the one painted over give true black in the darkest areas'
    Caption = 'Black out the ones'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 2
    OnClick = SettingChange
  end
  object lblInfo: TLabel
    Left = 15
    Top = 331
    Width = 400
    Height = 90
    AutoSize = False
    ShowAccelChar = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object chkZoom2: TCheckBox
    Left = 15
    Top = 321
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 3
    OnClick = chkZoom2Click
  end
  object btnOK: TButton
    Left = 240
    Top = 380
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 331
    Top = 380
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
