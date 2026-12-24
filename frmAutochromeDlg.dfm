object AutochromeDlg: TAutochromeDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Autochrome'
  ClientHeight = 430
  ClientWidth = 430
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poOwnerFormCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object pboxPreview: TPaintBox
    Left = 15
    Top = 15
    Width = 400
    Height = 300
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 430
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxZoomPaint
  end
  object lblLook: TLabel
    Left = 15
    Top = 331
    Width = 85
    Height = 15
    Caption = 'Plate condition:'
    StyleElements = [seClient, seBorder]
  end
  object cbLook: TComboBox
    Left = 110
    Top = 327
    Width = 305
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = SettingChange
  end
  object lblColour: TLabel
    Left = 15
    Top = 362
    Width = 85
    Height = 15
    Caption = 'Saturation:'
    StyleElements = [seClient, seBorder]
  end
  object tbColour: TTrackBar
    Left = 15
    Top = 381
    Width = 400
    Height = 25
    Max = 200
    Position = 100
    TabOrder = 1
    OnChange = SettingChange
  end
  object lblColourVal: TLabel
    Left = 15
    Top = 409
    Width = 400
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblSize: TLabel
    Left = 15
    Top = 431
    Width = 85
    Height = 15
    Caption = 'Grain size (%):'
    StyleElements = [seClient, seBorder]
  end
  object tbSize: TTrackBar
    Left = 15
    Top = 450
    Width = 400
    Height = 25
    Max = 200
    Min = 50
    Position = 100
    TabOrder = 2
    OnChange = SettingChange
  end
  object lblSizeVal: TLabel
    Left = 15
    Top = 478
    Width = 400
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object lblGrain: TLabel
    Left = 15
    Top = 500
    Width = 85
    Height = 15
    Caption = 'Graininess:'
    StyleElements = [seClient, seBorder]
  end
  object tbGrain: TTrackBar
    Left = 15
    Top = 519
    Width = 400
    Height = 25
    Max = 200
    Position = 100
    TabOrder = 3
    OnChange = SettingChange
  end
  object lblGrainVal: TLabel
    Left = 15
    Top = 547
    Width = 400
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '100'
    StyleElements = [seClient, seBorder]
  end
  object chkZoom2: TCheckBox
    Left = 430
    Top = 321
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 4
    OnClick = chkZoom2Click
  end
  object btnOK: TButton
    Left = 240
    Top = 400
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 331
    Top = 400
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
