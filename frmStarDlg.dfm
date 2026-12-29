object StarDlg: TStarDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Star filter'
  ClientHeight = 460
  ClientWidth = 760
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
    Left = 340
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 750
    Top = 15
    Width = 400
    Height = 300
  end
  object lblArms: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Number of arms (4-16):'
    StyleElements = [seClient, seBorder]
  end
  object tbArms: TTrackBar
    Left = 120
    Top = 15
    Width = 150
    Height = 25
    Max = 16
    Min = 4
    Position = 6
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblArmsVal: TLabel
    Left = 275
    Top = 20
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '6'
    StyleElements = [seClient, seBorder]
  end
  object lblLen: TLabel
    Left = 15
    Top = 55
    Width = 100
    Height = 15
    Caption = 'Ray length (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbLen: TTrackBar
    Left = 120
    Top = 50
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 40
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblLenVal: TLabel
    Left = 275
    Top = 55
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '40'
    StyleElements = [seClient, seBorder]
  end
  object lblThr: TLabel
    Left = 15
    Top = 90
    Width = 100
    Height = 15
    Caption = 'Brightness threshold (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbThr: TTrackBar
    Left = 120
    Top = 85
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 60
    TabOrder = 2
    OnChange = ControlChange
  end
  object lblThrVal: TLabel
    Left = 275
    Top = 90
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '60'
    StyleElements = [seClient, seBorder]
  end
  object lblBright: TLabel
    Left = 15
    Top = 125
    Width = 100
    Height = 15
    Caption = 'Ray brightness (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbBright: TTrackBar
    Left = 120
    Top = 120
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 70
    TabOrder = 3
    OnChange = ControlChange
  end
  object lblBrightVal: TLabel
    Left = 275
    Top = 125
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '70'
    StyleElements = [seClient, seBorder]
  end
  object lblRot: TLabel
    Left = 15
    Top = 160
    Width = 100
    Height = 15
    Caption = 'Star rotation (0-90'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbRot: TTrackBar
    Left = 120
    Top = 155
    Width = 150
    Height = 25
    Max = 90
    TabOrder = 4
    OnChange = ControlChange
  end
  object lblRotVal: TLabel
    Left = 275
    Top = 160
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object chkZoom2: TCheckBox
    Left = 750
    Top = 321
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 5
  end
  object btnOK: TButton
    Left = 570
    Top = 420
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 6
  end
  object btnCancel: TButton
    Left = 661
    Top = 420
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 7
  end
end
