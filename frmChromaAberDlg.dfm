object ChromaAberDlg: TChromaAberDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Chromatic aberration correction'
  ClientHeight = 520
  ClientWidth = 850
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
    OnMouseDown = pboxPreviewMouseDown
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 430
    Top = 15
    Width = 400
    Height = 300
    OnMouseDown = pboxZoomMouseDown
    OnPaint = pboxZoomPaint
  end
  object pboxSamples: TPaintBox
    Left = 230
    Top = 350
    Width = 120
    Height = 30
    OnMouseDown = pboxSamplesMouseDown
    OnPaint = pboxSamplesPaint
  end
  object pboxPicked: TPaintBox
    Left = 230
    Top = 390
    Width = 30
    Height = 30
    OnPaint = pboxPickedPaint
  end
  object lblLevel: TLabel
    Left = 15
    Top = 430
    Width = 30
    Height = 15
    Caption = 'Level'
    StyleElements = [seClient, seBorder]
  end
  object lblLevelVal: TLabel
    Left = 375
    Top = 451
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '20'
    StyleElements = [seClient, seBorder]
  end
  object chkZoom2: TCheckBox
    Left = 430
    Top = 321
    Width = 80
    Height = 17
    Caption = '400%'
    TabOrder = 0
    OnClick = chkZoom2Click
  end
  object rbTemplate: TRadioButton
    Left = 15
    Top = 355
    Width = 200
    Height = 20
    Caption = 'Colour from samples'
    Checked = True
    TabOrder = 1
    TabStop = True
    OnClick = rbModeClick
  end
  object rbPick: TRadioButton
    Left = 15
    Top = 395
    Width = 200
    Height = 20
    Caption = 'Colour picked from the preview'
    TabOrder = 2
    OnClick = rbModeClick
  end
  object tbLevel: TTrackBar
    Left = 15
    Top = 447
    Width = 350
    Height = 25
    Max = 30
    Min = 1
    Position = 20
    TabOrder = 3
    OnChange = tbLevelChange
  end
  object btnOK: TButton
    Left = 650
    Top = 485
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 745
    Top = 485
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
