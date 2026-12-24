object LutDlg: TLutDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Look from LUT file (.cube)'
  ClientHeight = 360
  ClientWidth = 680
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poOwnerFormCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object btnBrowse: TButton
    Left = 15
    Top = 15
    Width = 90
    Height = 25
    Caption = 'Browse...'
    TabOrder = 0
    OnClick = btnBrowseClick
  end
  object lbFiles: TListBox
    Left = 15
    Top = 48
    Width = 240
    Height = 130
    ItemHeight = 15
    TabOrder = 1
    OnClick = lbFilesClick
  end
  object chkBuiltins: TCheckBox
    Left = 15
    Top = 182
    Width = 240
    Height = 20
    Caption = 'Built-in looks'
    TabOrder = 2
    OnClick = chkBuiltinsClick
  end
  object lblWarn: TLabel
    Left = 15
    Top = 186
    Width = 240
    Height = 30
    AutoSize = False
    ShowAccelChar = False
    Visible = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblStrength: TLabel
    Left = 15
    Top = 224
    Width = 120
    Height = 15
    Caption = 'Strength:'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 242
    Width = 190
    Height = 25
    Max = 100
    Min = 0
    Position = 100
    TabOrder = 3
    OnChange = tbStrengthChange
  end
  object lblValStrength: TLabel
    Left = 210
    Top = 246
    Width = 45
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '100%'
    StyleElements = [seClient, seBorder]
  end
  object pboxPreview: TPaintBox
    Left = 275
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object btnOK: TButton
    Left = 490
    Top = 325
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    Enabled = False
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 581
    Top = 325
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
