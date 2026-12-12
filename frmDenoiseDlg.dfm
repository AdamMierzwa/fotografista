object DenoiseDlg: TDenoiseDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Noise reduction'
  ClientHeight = 560
  ClientWidth = 845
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
  object lblPreset: TLabel
    Left = 15
    Top = 334
    Width = 150
    Height = 15
    Caption = 'Presets:'
    StyleElements = [seClient, seBorder]
  end
  object cmbPreset: TComboBox
    Left = 80
    Top = 330
    Width = 180
    Height = 23
    Style = csDropDownList
    TabOrder = 0
    OnChange = cmbPresetChange
  end
  object lblLum: TLabel
    Left = 15
    Top = 365
    Width = 150
    Height = 15
    Caption = 'Luminance noise (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbLum: TTrackBar
    Left = 15
    Top = 383
    Width = 360
    Height = 25
    Max = 100
    TabOrder = 1
    OnChange = SliderChange
  end
  object lblLumVal: TLabel
    Left = 375
    Top = 386
    Width = 40
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblChroma: TLabel
    Left = 15
    Top = 415
    Width = 150
    Height = 15
    Caption = 'Colour noise (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbChroma: TTrackBar
    Left = 15
    Top = 433
    Width = 360
    Height = 25
    Max = 100
    TabOrder = 2
    OnChange = SliderChange
  end
  object lblChromaVal: TLabel
    Left = 375
    Top = 436
    Width = 40
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblDetail: TLabel
    Left = 430
    Top = 365
    Width = 150
    Height = 15
    Caption = 'Detail (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbDetail: TTrackBar
    Left = 430
    Top = 383
    Width = 360
    Height = 25
    Max = 100
    TabOrder = 3
    OnChange = SliderChange
  end
  object lblDetailVal: TLabel
    Left = 790
    Top = 386
    Width = 40
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object lblJpeg: TLabel
    Left = 430
    Top = 415
    Width = 150
    Height = 15
    Caption = 'JPEG blocks (0-100):'
    StyleElements = [seClient, seBorder]
  end
  object tbJpeg: TTrackBar
    Left = 430
    Top = 433
    Width = 360
    Height = 25
    Max = 100
    TabOrder = 4
    OnChange = SliderChange
  end
  object lblJpegVal: TLabel
    Left = 790
    Top = 436
    Width = 40
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object chkHot: TCheckBox
    Left = 430
    Top = 470
    Width = 200
    Height = 17
    Caption = 'Remove hot pixels'
    TabOrder = 5
    OnClick = chkHotClick
  end
  object chkZoom2: TCheckBox
    Left = 430
    Top = 334
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 6
    OnClick = chkZoom2Click
  end
  object btnOK: TButton
    Left = 650
    Top = 520
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 7
  end
  object btnCancel: TButton
    Left = 745
    Top = 520
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 8
  end
end
