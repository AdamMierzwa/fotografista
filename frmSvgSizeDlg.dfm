object SvgSizeDlg: TSvgSizeDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'SVG image size'
  ClientHeight = 320
  ClientWidth = 320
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
  object lblWidth: TLabel
    Left = 20
    Top = 20
    Width = 75
    Height = 15
    Caption = 'Width (px):'
    StyleElements = [seClient, seBorder]
  end
  object edtWidth: TEdit
    Left = 20
    Top = 38
    Width = 120
    Height = 23
    MaxLength = 6
    NumbersOnly = True
    TabOrder = 0
    OnChange = edtWidthChange
  end
  object lblHeight: TLabel
    Left = 160
    Top = 20
    Width = 78
    Height = 15
    Caption = 'Height (px):'
    StyleElements = [seClient, seBorder]
  end
  object edtHeight: TEdit
    Left = 160
    Top = 38
    Width = 120
    Height = 23
    MaxLength = 6
    NumbersOnly = True
    TabOrder = 1
    OnChange = edtHeightChange
  end
  object chkRatio: TCheckBox
    Left = 20
    Top = 76
    Width = 200
    Height = 20
    Caption = 'Keep aspect ratio'
    Checked = True
    State = cbChecked
    TabOrder = 2
    OnClick = edtWidthChange
  end
  object rbWhite: TRadioButton
    Left = 20
    Top = 102
    Width = 200
    Height = 20
    Caption = 'White background'
    Checked = True
    TabOrder = 3
    TabStop = True
    OnClick = OptionChange
  end
  object rbTransparent: TRadioButton
    Left = 20
    Top = 128
    Width = 200
    Height = 20
    Caption = 'Transparent background'
    TabOrder = 4
    OnClick = OptionChange
  end
  object chkLines: TCheckBox
    Left = 20
    Top = 154
    Width = 220
    Height = 20
    Caption = 'Remove thin dark lines'
    TabOrder = 5
    OnClick = chkLinesClick
  end
  object chkDark: TCheckBox
    Left = 20
    Top = 180
    Width = 220
    Height = 20
    Caption = 'Also remove dark areas'
    TabOrder = 6
    OnClick = OptionChange
  end
  object lblGap: TLabel
    Left = 20
    Top = 206
    Width = 80
    Height = 15
    Caption = 'Lines up to thickness (px):'
    StyleElements = [seClient, seBorder]
  end
  object tbGap: TTrackBar
    Left = 20
    Top = 224
    Width = 220
    Height = 28
    Max = 40
    Min = 2
    Position = 16
    TabOrder = 7
    OnChange = tbGapChange
  end
  object lblGapVal: TLabel
    Left = 250
    Top = 228
    Width = 20
    Height = 18
    AutoSize = False
    Caption = '2'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 60
    Top = 170
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 8
  end
  object btnCancel: TButton
    Left = 160
    Top = 170
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
  object pbPreview: TPaintBox
    Left = 300
    Top = 20
    Width = 300
    Height = 200
    OnPaint = pbPreviewPaint
  end
  object tmrPreview: TTimer
    Enabled = False
    Interval = 40
    OnTimer = tmrPreviewTimer
    Left = 280
    Top = 270
  end
end
