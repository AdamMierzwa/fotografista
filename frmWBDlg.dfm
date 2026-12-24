object WBDlg: TWBDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'White balance'
  ClientHeight = 588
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
    Cursor = crCross
    Hint = 'Click the preview to set the white point'
    ShowHint = True
    OnMouseDown = pboxPreviewMouseDown
    OnMouseLeave = pboxPreviewMouseLeave
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object lblTemp: TLabel
    Left = 15
    Top = 235
    Width = 175
    Height = 15
    Caption = 'Temperature (cooler - warmer):'
    StyleElements = [seClient, seBorder]
  end
  object tbTemp: TTrackBar
    Left = 15
    Top = 252
    Width = 340
    Height = 25
    Min = -100
    Max = 100
    TabOrder = 2
    OnChange = tbTempChange
  end
  object lblValTemp: TLabel
    Left = 361
    Top = 256
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblTint: TLabel
    Left = 15
    Top = 283
    Width = 130
    Height = 15
    Caption = 'Tint (green - magenta):'
    StyleElements = [seClient, seBorder]
  end
  object tbTint: TTrackBar
    Left = 15
    Top = 300
    Width = 340
    Height = 25
    Min = -100
    Max = 100
    TabOrder = 3
    OnChange = tbTintChange
  end
  object lblValTint: TLabel
    Left = 361
    Top = 304
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblR: TLabel
    Left = 15
    Top = 331
    Width = 145
    Height = 15
    Caption = 'Red (100 = no change):'
    StyleElements = [seClient, seBorder]
  end
  object tbR: TTrackBar
    Left = 15
    Top = 348
    Width = 340
    Height = 25
    Min = 1
    Max = 300
    Position = 100
    TabOrder = 4
    OnChange = tbRChange
  end
  object lblValR: TLabel
    Left = 361
    Top = 352
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblG: TLabel
    Left = 15
    Top = 379
    Width = 130
    Height = 15
    Caption = 'Green (100 = no change):'
    StyleElements = [seClient, seBorder]
  end
  object tbG: TTrackBar
    Left = 15
    Top = 396
    Width = 340
    Height = 25
    Min = 1
    Max = 300
    Position = 100
    TabOrder = 5
    OnChange = tbGChange
  end
  object lblValG: TLabel
    Left = 361
    Top = 400
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblB: TLabel
    Left = 15
    Top = 427
    Width = 133
    Height = 15
    Caption = 'Blue (100 = no change):'
    StyleElements = [seClient, seBorder]
  end
  object tbB: TTrackBar
    Left = 15
    Top = 444
    Width = 340
    Height = 25
    Min = 1
    Max = 300
    Position = 100
    TabOrder = 6
    OnChange = tbBChange
  end
  object lblValB: TLabel
    Left = 361
    Top = 448
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object chkNeutral: TCheckBox
    Left = 15
    Top = 510
    Width = 394
    Height = 17
    Caption = 'Show neutral areas (green)'
    TabOrder = 7
    OnClick = chkNeutralClick
  end
  object btnAuto: TButton
    Left = 15
    Top = 538
    Width = 85
    Height = 25
    Caption = 'Automatic'
    TabOrder = 0
    OnClick = btnAutoClick
  end
  object btnReset: TButton
    Left = 108
    Top = 538
    Width = 85
    Height = 25
    Caption = 'Reset'
    TabOrder = 1
    OnClick = btnResetClick
  end
  object btnOK: TButton
    Left = 240
    Top = 538
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 8
  end
  object btnCancel: TButton
    Left = 326
    Top = 538
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
end
