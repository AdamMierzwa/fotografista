object CompareDlg: TCompareDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Compare two images'
  ClientHeight = 150
  ClientWidth = 470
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
  object lblLeft: TLabel
    Left = 15
    Top = 20
    Width = 63
    Height = 15
    Caption = 'Left image:'
    StyleElements = [seClient, seBorder]
  end
  object edLeft: TEdit
    Left = 120
    Top = 17
    Width = 240
    Height = 23
    TabOrder = 0
    OnChange = edPathChange
  end
  object btnLeftChoice: TButton
    Left = 365
    Top = 16
    Width = 90
    Height = 25
    Caption = 'Choose...'
    TabOrder = 1
    OnClick = btnLeftChoiceClick
  end
  object lblRight: TLabel
    Left = 15
    Top = 56
    Width = 71
    Height = 15
    Caption = 'Right image:'
    StyleElements = [seClient, seBorder]
  end
  object edRight: TEdit
    Left = 120
    Top = 53
    Width = 240
    Height = 23
    TabOrder = 2
    OnChange = edPathChange
  end
  object btnRightChoice: TButton
    Left = 365
    Top = 52
    Width = 90
    Height = 25
    Caption = 'Choose...'
    TabOrder = 3
    OnClick = btnRightChoiceClick
  end
  object chkStacked: TCheckBox
    Left = 120
    Top = 88
    Width = 240
    Height = 17
    Caption = 'One above the other'
    TabOrder = 4
    OnClick = chkStackedClick
  end
  object chkKeepSizes: TCheckBox
    Left = 120
    Top = 108
    Width = 240
    Height = 17
    Caption = 'Keep original image sizes'
    TabOrder = 5
    OnClick = chkStackedClick
  end
  object lblLimit: TLabel
    Left = 120
    Top = 110
    Width = 160
    Height = 15
    Caption = 'Common height: at most %d px'
    StyleElements = [seClient, seBorder]
  end
  object btnSwap: TButton
    Left = 120
    Top = 135
    Width = 85
    Height = 25
    Caption = 'Swap'
    TabOrder = 6
    OnClick = btnSwapClick
  end
  object btnOK: TButton
    Left = 280
    Top = 135
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 7
  end
  object btnCancel: TButton
    Left = 370
    Top = 135
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 8
  end
end
