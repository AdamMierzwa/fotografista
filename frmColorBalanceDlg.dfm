object ColorBalanceDlg: TColorBalanceDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Colour balance'
  ClientHeight = 460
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
    Left = 280
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object rbShadows: TRadioButton
    Left = 15
    Top = 15
    Width = 80
    Height = 19
    Caption = 'Shadows'
    TabOrder = 0
    OnClick = rbRangeClick
  end
  object rbMidtones: TRadioButton
    Left = 100
    Top = 15
    Width = 80
    Height = 19
    Caption = 'Midtones'
    TabOrder = 1
    OnClick = rbRangeClick
  end
  object rbHighlights: TRadioButton
    Left = 185
    Top = 15
    Width = 80
    Height = 19
    Caption = 'Highlights'
    TabOrder = 2
    OnClick = rbRangeClick
  end
  object lblLeft0: TLabel
    Left = 15
    Top = 55
    Width = 45
    Height = 15
    Caption = 'Cyan'
    StyleElements = [seClient, seBorder]
  end
  object tbBal0: TTrackBar
    Left = 70
    Top = 50
    Width = 130
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 3
    OnChange = tbBalChange
  end
  object lblRight0: TLabel
    Left = 205
    Top = 55
    Width = 30
    Height = 15
    Caption = 'Red'
    StyleElements = [seClient, seBorder]
  end
  object lblVal0: TLabel
    Left = 235
    Top = 55
    Width = 35
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblLeft1: TLabel
    Left = 15
    Top = 87
    Width = 45
    Height = 15
    Caption = 'Magenta'
    StyleElements = [seClient, seBorder]
  end
  object tbBal1: TTrackBar
    Left = 70
    Top = 82
    Width = 130
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 4
    OnChange = tbBalChange
  end
  object lblRight1: TLabel
    Left = 205
    Top = 87
    Width = 30
    Height = 15
    Caption = 'Green'
    StyleElements = [seClient, seBorder]
  end
  object lblVal1: TLabel
    Left = 235
    Top = 87
    Width = 35
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblLeft2: TLabel
    Left = 15
    Top = 119
    Width = 45
    Height = 15
    Caption = 'Yellow'
    StyleElements = [seClient, seBorder]
  end
  object tbBal2: TTrackBar
    Left = 70
    Top = 114
    Width = 130
    Height = 25
    Max = 100
    Min = -100
    TabOrder = 5
    OnChange = tbBalChange
  end
  object lblRight2: TLabel
    Left = 205
    Top = 119
    Width = 30
    Height = 15
    Caption = 'Blue'
    StyleElements = [seClient, seBorder]
  end
  object lblVal2: TLabel
    Left = 235
    Top = 119
    Width = 35
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object chkPreserve: TCheckBox
    Left = 15
    Top = 160
    Width = 150
    Height = 19
    Caption = 'Preserve brightness'
    Checked = True
    State = cbChecked
    TabOrder = 6
    OnClick = chkPreserveClick
  end
  object btnReset: TButton
    Left = 185
    Top = 157
    Width = 85
    Height = 25
    Caption = 'Reset'
    TabOrder = 7
    OnClick = btnResetClick
  end
  object btnOK: TButton
    Left = 510
    Top = 420
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 8
  end
  object btnCancel: TButton
    Left = 600
    Top = 420
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
end
