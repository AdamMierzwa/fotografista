object GradFilterDlg: TGradFilterDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Graduated filter'
  ClientHeight = 640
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
    OnMouseDown = pboxPreviewMouseDown
    OnMouseMove = pboxPreviewMouseMove
    OnMouseUp = pboxPreviewMouseUp
    OnPaint = pboxPreviewPaint
  end
  object lblHint: TLabel
    Left = 15
    Top = 320
    Width = 280
    Height = 15
    Caption = 'Drag the line on the preview to move the transition.'
    StyleElements = [seClient, seBorder]
  end
  object lblStrength: TLabel
    Left = 15
    Top = 344
    Width = 100
    Height = 15
    Caption = 'Strength (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbStrength: TTrackBar
    Left = 15
    Top = 361
    Width = 340
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 0
    OnChange = tbChange
  end
  object lblValStrength: TLabel
    Left = 361
    Top = 365
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblSoftness: TLabel
    Left = 15
    Top = 392
    Width = 160
    Height = 15
    Caption = 'Transition softness (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbSoftness: TTrackBar
    Left = 15
    Top = 409
    Width = 340
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 1
    OnChange = tbChange
  end
  object lblValSoftness: TLabel
    Left = 361
    Top = 413
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblDirection: TLabel
    Left = 15
    Top = 440
    Width = 120
    Height = 15
    Caption = 'Direction (0-359'#176'):'
    StyleElements = [seClient, seBorder]
  end
  object tbDirection: TTrackBar
    Left = 15
    Top = 457
    Width = 340
    Height = 25
    Max = 359
    TabOrder = 2
    OnChange = tbChange
  end
  object lblValDirection: TLabel
    Left = 361
    Top = 461
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '0'#176
    StyleElements = [seClient, seBorder]
  end
  object swTop: TShape
    Left = 15
    Top = 500
    Width = 24
    Height = 24
    Pen.Color = clGray
  end
  object btnTop: TButton
    Left = 45
    Top = 500
    Width = 110
    Height = 25
    Caption = 'Top colour'
    TabOrder = 3
    OnClick = btnTopClick
  end
  object chkTopNone: TCheckBox
    Left = 175
    Top = 504
    Width = 120
    Height = 17
    Caption = 'No colour'
    TabOrder = 4
    OnClick = chkNoneClick
  end
  object swBottom: TShape
    Left = 15
    Top = 532
    Width = 24
    Height = 24
    Pen.Color = clGray
  end
  object btnBottom: TButton
    Left = 45
    Top = 532
    Width = 110
    Height = 25
    Caption = 'Bottom colour'
    TabOrder = 5
    OnClick = btnBottomClick
  end
  object chkBottomNone: TCheckBox
    Left = 175
    Top = 536
    Width = 120
    Height = 17
    Caption = 'No colour'
    TabOrder = 6
    OnClick = chkNoneClick
  end
  object lblPreset: TLabel
    Left = 15
    Top = 572
    Width = 50
    Height = 15
    Caption = 'Presets:'
    StyleElements = [seClient, seBorder]
  end
  object cmbPreset: TComboBox
    Left = 80
    Top = 568
    Width = 145
    Height = 23
    Style = csDropDownList
    TabOrder = 7
    OnChange = cmbPresetChange
  end
  object chkClip: TCheckBox
    Left = 15
    Top = 600
    Width = 394
    Height = 17
    Hint = 'Red — clipped highlights; blue — pure black'
    ShowHint = True
    Caption = 'Show pure white and black'
    TabOrder = 8
    OnClick = chkClipClick
  end
  object btnOK: TButton
    Left = 240
    Top = 610
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 9
  end
  object btnCancel: TButton
    Left = 326
    Top = 610
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 10
  end
end
