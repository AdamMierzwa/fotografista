object UsunMgleDlg: TUsunMgleDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Haze removal'
  ClientHeight = 488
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
  object lblStrength: TLabel
    Left = 15
    Top = 331
    Width = 145
    Height = 15
    Caption = 'Strength (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 348
    Width = 340
    Height = 25
    Max = 100
    Position = 100
    TabOrder = 0
    OnChange = tbStrengthChange
  end
  object lblValStrength: TLabel
    Left = 361
    Top = 352
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object chkSky: TCheckBox
    Left = 15
    Top = 378
    Width = 394
    Height = 17
    Hint = 'Select this if a bright sky turns dark after haze removal'
    ShowHint = True
    Caption = 'Protect bright sky'
    TabOrder = 1
    OnClick = chkSkyClick
  end
  object chkClip: TCheckBox
    Left = 15
    Top = 400
    Width = 394
    Height = 17
    Hint = 'Red — clipped highlights; blue — pure black'
    ShowHint = True
    Caption = 'Show pure white and black'
    TabOrder = 2
    OnClick = chkClipClick
  end
  object btnOK: TButton
    Left = 240
    Top = 428
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 3
  end
  object btnCancel: TButton
    Left = 326
    Top = 428
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
