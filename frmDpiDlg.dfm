object DpiDlg: TDpiDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Change DPI'
  ClientHeight = 240
  ClientWidth = 360
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poMainFormCenter
  OnShow = FormShow
  TextHeight = 15
  object lblDpi: TLabel
    Left = 20
    Top = 23
    Width = 103
    Height = 15
    Caption = 'Resolution'
    StyleElements = [seClient, seBorder]
  end
  object edtDpi: TEdit
    Left = 140
    Top = 20
    Width = 70
    Height = 23
    MaxLength = 4
    NumbersOnly = True
    TabOrder = 0
    OnChange = edtDpiChange
  end
  object btn72: TButton
    Tag = 72
    Left = 20
    Top = 52
    Width = 50
    Height = 25
    Caption = '72'
    TabOrder = 1
    OnClick = btnPresetClick
  end
  object btn96: TButton
    Tag = 96
    Left = 76
    Top = 52
    Width = 50
    Height = 25
    Caption = '96'
    TabOrder = 2
    OnClick = btnPresetClick
  end
  object btn150: TButton
    Tag = 150
    Left = 132
    Top = 52
    Width = 50
    Height = 25
    Caption = '150'
    TabOrder = 3
    OnClick = btnPresetClick
  end
  object btn300: TButton
    Tag = 300
    Left = 188
    Top = 52
    Width = 50
    Height = 25
    Caption = '300'
    TabOrder = 4
    OnClick = btnPresetClick
  end
  object btn600: TButton
    Tag = 600
    Left = 244
    Top = 52
    Width = 50
    Height = 25
    Caption = '600'
    TabOrder = 5
    OnClick = btnPresetClick
  end
  object lblDims: TLabel
    Left = 20
    Top = 92
    Width = 63
    Height = 15
    Caption = 'Dimensions'
    StyleElements = [seClient, seBorder]
  end
  object lblDimsVal: TLabel
    Left = 140
    Top = 92
    Width = 3
    Height = 15
    StyleElements = [seClient, seBorder]
  end
  object lblPrint: TLabel
    Left = 20
    Top = 112
    Width = 55
    Height = 15
    Caption = 'Print size'
    StyleElements = [seClient, seBorder]
  end
  object lblPrintVal: TLabel
    Left = 140
    Top = 112
    Width = 3
    Height = 15
    StyleElements = [seClient, seBorder]
  end
  object lblNote: TLabel
    Left = 20
    Top = 140
    Width = 320
    Height = 30
    AutoSize = False
    Caption = 'Changing DPI does not resample pixels; it only changes the print size.'
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 160
    Top = 190
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 6
  end
  object btnCancel: TButton
    Left = 255
    Top = 190
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 7
  end
end
