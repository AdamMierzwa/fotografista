object FilmGrainDlg: TFilmGrainDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Film grain'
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
  object lblLabel: TLabel
    Left = 15
    Top = 331
    Width = 143
    Height = 15
    Caption = 'Intensity (1-50):'
    StyleElements = [seClient, seBorder]
  end
  object tbAmount: TTrackBar
    Left = 15
    Top = 350
    Width = 400
    Height = 25
    Max = 50
    Min = 1
    Position = 20
    TabOrder = 0
    OnChange = tbAmountChange
  end
  object lblValue: TLabel
    Left = 15
    Top = 378
    Width = 400
    Height = 18
    AutoSize = False
    Alignment = taCenter
    Caption = '20'
    StyleElements = [seClient, seBorder]
  end
  object lblSize: TLabel
    Left = 15
    Top = 400
    Width = 85
    Height = 15
    Caption = 'Grain size (%):'
    StyleElements = [seClient, seBorder]
  end
  object tbSize: TTrackBar
    Left = 15
    Top = 419
    Width = 400
    Height = 25
    Max = 200
    Min = 50
    Position = 100
    TabOrder = 1
    OnChange = tbSizeChange
  end
  object lblSizeVal: TLabel
    Left = 15
    Top = 447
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
    TabOrder = 2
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
    TabOrder = 3
  end
  object btnCancel: TButton
    Left = 331
    Top = 400
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
