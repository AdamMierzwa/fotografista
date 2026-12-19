object PrintPreviewDlg: TPrintPreviewDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Print preview'
  ClientHeight = 230
  ClientWidth = 400
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poMainFormCenter
  TextHeight = 15
  object chkShow: TCheckBox
    Left = 12
    Top = 12
    Width = 300
    Height = 17
    Caption = 'Show print preview'
    TabOrder = 0
  end
  object lblProfile: TLabel
    Left = 12
    Top = 40
    Width = 92
    Height = 15
    Caption = 'Printing profile:'
    StyleElements = [seClient, seBorder]
  end
  object cmbProfile: TComboBox
    Left = 12
    Top = 58
    Width = 280
    Height = 23
    Style = csDropDownList
    TabOrder = 1
  end
  object btnBrowse: TButton
    Left = 300
    Top = 57
    Width = 85
    Height = 25
    Caption = 'Browse...'
    TabOrder = 2
    OnClick = btnBrowseClick
  end
  object chkGamut: TCheckBox
    Left = 12
    Top = 94
    Width = 300
    Height = 17
    Caption = 'Highlight out-of-gamut colours in grey'
    TabOrder = 3
  end
  object lblIntent: TLabel
    Left = 12
    Top = 120
    Width = 140
    Height = 15
    Caption = 'Rendering intent:'
    StyleElements = [seClient, seBorder]
  end
  object cmbIntent: TComboBox
    Left = 12
    Top = 138
    Width = 280
    Height = 23
    Style = csDropDownList
    TabOrder = 4
    OnChange = cmbIntentChange
  end
  object chkBPC: TCheckBox
    Left = 12
    Top = 170
    Width = 376
    Height = 17
    Caption = 'Black point compensation'
    TabOrder = 5
  end
  object lblInfo: TLabel
    Left = 12
    Top = 196
    Width = 376
    Height = 30
    Caption =
      'On-screen colours are converted through the selected printing pr' +
      'ofile. The file on disk is not changed.'
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 212
    Top = 260
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 6
  end
  object btnCancel: TButton
    Left = 303
    Top = 260
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 7
  end
end
