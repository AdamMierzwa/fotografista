object MotionBlurDlg: TMotionBlurDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Motion blur'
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
  object lblAngle: TLabel
    Left = 15
    Top = 20
    Width = 100
    Height = 15
    Caption = 'Angle (0-359'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbAngle: TTrackBar
    Left = 120
    Top = 15
    Width = 150
    Height = 25
    Max = 359
    TabOrder = 0
    OnChange = ControlChange
  end
  object lblAngleVal: TLabel
    Left = 275
    Top = 20
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblLen: TLabel
    Left = 15
    Top = 55
    Width = 100
    Height = 15
    Caption = 'Length (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbLen: TTrackBar
    Left = 120
    Top = 50
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 30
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
    Caption = '30'
    StyleElements = [seClient, seBorder]
  end
  object lblDensity: TLabel
    Left = 15
    Top = 90
    Width = 100
    Height = 15
    Caption = 'Streak density (1-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbDensity: TTrackBar
    Left = 120
    Top = 85
    Width = 150
    Height = 25
    Max = 100
    Min = 1
    Position = 50
    TabOrder = 2
    OnChange = ControlChange
  end
  object lblDensityVal: TLabel
    Left = 275
    Top = 90
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblStatus: TLabel
    Left = 15
    Top = 125
    Width = 400
    Height = 18
    Alignment = taCenter
    AutoSize = False
    StyleElements = [seClient, seBorder]
  end
  object chkZoom2: TCheckBox
    Left = 750
    Top = 321
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 3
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
