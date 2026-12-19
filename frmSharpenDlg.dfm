object SharpenDlg: TSharpenDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Sharpen'
  ClientHeight = 460
  ClientWidth = 430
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
    Left = 15
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object lblRadius: TLabel
    Left = 15
    Top = 331
    Width = 147
    Height = 15
    Caption = 'Radius'
    StyleElements = [seClient, seBorder]
  end
  object tbRadius: TTrackBar
    Left = 15
    Top = 348
    Width = 340
    Height = 25
    Min = 1
    Max = 100
    Position = 20
    TabOrder = 0
    OnChange = tbSliderChange
  end
  object lblRadiusVal: TLabel
    Left = 361
    Top = 352
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '20'
    StyleElements = [seClient, seBorder]
  end
  object lblStrength: TLabel
    Left = 15
    Top = 380
    Width = 147
    Height = 15
    Caption = 'Strength'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 397
    Width = 340
    Height = 25
    Min = 0
    Max = 300
    Position = 100
    TabOrder = 1
    OnChange = tbSliderChange
  end
  object lblStrengthVal: TLabel
    Left = 361
    Top = 401
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '100%'
    StyleElements = [seClient, seBorder]
  end
  object lblThreshold: TLabel
    Left = 15
    Top = 429
    Width = 147
    Height = 15
    Caption = 'Threshold'
    StyleElements = [seClient, seBorder]
  end
  object tbThreshold: TTrackBar
    Left = 15
    Top = 446
    Width = 340
    Height = 25
    Min = 0
    Max = 100
    Position = 0
    TabOrder = 2
    OnChange = tbSliderChange
  end
  object lblThresholdVal: TLabel
    Left = 361
    Top = 450
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 240
    Top = 400
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 3
  end
  object btnCancel: TButton
    Left = 326
    Top = 400
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
