object OldPrintDlg: TOldPrintDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Restore old print'
  ClientHeight = 480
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
    Height = 200
    Cursor = crCross
    OnMouseDown = pboxPreviewMouseDown
    OnMouseLeave = pboxPreviewMouseLeave
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object lblStrength: TLabel
    Left = 15
    Top = 225
    Width = 175
    Height = 15
    Caption = 'Colour restoration (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 242
    Width = 340
    Height = 25
    Max = 100
    Position = 100
    TabOrder = 0
    OnChange = tbStrengthChange
  end
  object lblValStrength: TLabel
    Left = 361
    Top = 246
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblTemp: TLabel
    Left = 15
    Top = 273
    Width = 175
    Height = 15
    Caption = 'Temperature (cooler - warmer):'
    StyleElements = [seClient, seBorder]
  end
  object tbTemp: TTrackBar
    Left = 15
    Top = 290
    Width = 340
    Height = 25
    Min = -100
    Max = 100
    TabOrder = 1
    OnChange = tbTempChange
  end
  object lblValTemp: TLabel
    Left = 361
    Top = 294
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblBright: TLabel
    Left = 15
    Top = 321
    Width = 175
    Height = 15
    Caption = 'Brightness (0-200, default 100):'
    StyleElements = [seClient, seBorder]
  end
  object tbBright: TTrackBar
    Left = 15
    Top = 338
    Width = 340
    Height = 25
    Max = 200
    Position = 100
    TabOrder = 2
    OnChange = tbBrightChange
  end
  object lblValBright: TLabel
    Left = 361
    Top = 342
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object rbLine: TRadioButton
    Left = 15
    Top = 369
    Width = 340
    Height = 17
    Caption = 'Crease line'
    Checked = True
    TabOrder = 3
    TabStop = True
    OnClick = rbModeClick
  end
  object rbSame: TRadioButton
    Left = 15
    Top = 388
    Width = 340
    Height = 17
    Caption = 'Places of the same colour'
    TabOrder = 4
    OnClick = rbModeClick
  end
  object lblSame: TLabel
    Left = 15
    Top = 408
    Width = 340
    Height = 30
    Caption = 'Click at least 6 places that should have the same colour, spread over the print. Right button removes a point.'
    Visible = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblFold: TLabel
    Left = 15
    Top = 369
    Width = 340
    Height = 30
    Caption = 'Folded part in a different colour: click a few points along the crease. Right button removes a point.'
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object btnClearLine: TButton
    Left = 15
    Top = 405
    Width = 85
    Height = 25
    Caption = 'Remove line'
    TabOrder = 5
    OnClick = btnClearLineClick
  end
  object btnClearSame: TButton
    Left = 15
    Top = 405
    Width = 85
    Height = 25
    Caption = 'Remove points'
    TabOrder = 6
    Visible = False
    OnClick = btnClearSameClick
  end
  object btnOK: TButton
    Left = 240
    Top = 439
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 7
  end
  object btnCancel: TButton
    Left = 331
    Top = 439
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 8
  end
end
