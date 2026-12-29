object MosaicDlg: TMosaicDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Mosaic with grout'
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
  object lblSize: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Tile size (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbSize: TTrackBar
    Left = 120
    Top = 15
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 30
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblSizeVal: TLabel
    Left = 275
    Top = 20
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object lblIrreg: TLabel
    Left = 15
    Top = 55
    Width = 100
    Height = 15
    Caption = 'Irregularity (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbIrreg: TTrackBar
    Left = 120
    Top = 50
    Width = 150
    Height = 25
    Max = 100
    Position = 60
    TabOrder = 1
    OnChange = ControlChange
  end
  object lblIrregVal: TLabel
    Left = 275
    Top = 55
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '60'
    StyleElements = [seClient, seBorder]
  end
  object lblGrout: TLabel
    Left = 15
    Top = 90
    Width = 100
    Height = 15
    Caption = 'Grout width (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbGrout: TTrackBar
    Left = 120
    Top = 85
    Width = 150
    Height = 25
    Max = 100
    Position = 30
    TabOrder = 2
    OnChange = ControlChange
  end
  object lblGroutVal: TLabel
    Left = 275
    Top = 90
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object lblGroutBright: TLabel
    Left = 15
    Top = 125
    Width = 100
    Height = 15
    Caption = 'Grout brightness (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbGroutBright: TTrackBar
    Left = 120
    Top = 120
    Width = 150
    Height = 25
    Max = 100
    Position = 85
    TabOrder = 3
    OnChange = ControlChange
  end
  object lblGroutBrightVal: TLabel
    Left = 275
    Top = 125
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '85'
    StyleElements = [seClient, seBorder]
  end
  object lblTiles: TLabel
    Left = 15
    Top = 160
    Width = 3
    Height = 15
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 570
    Top = 420
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 661
    Top = 420
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
