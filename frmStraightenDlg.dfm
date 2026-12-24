object StraightenDlg: TStraightenDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Rotate by any angle'
  ClientHeight = 460
  ClientWidth = 720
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
    Left = 300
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
    Left = 300
    Top = 325
    Width = 280
    Height = 15
    Caption = 'Drag along a line that should be horizontal or vertical'
    StyleElements = [seClient, seBorder]
  end
  object lblAngle: TLabel
    Left = 15
    Top = 15
    Width = 34
    Height = 15
    Caption = 'Angle'
    StyleElements = [seClient, seBorder]
  end
  object tbAngle: TTrackBar
    Left = 15
    Top = 35
    Width = 200
    Height = 33
    Max = 1800
    Min = -1800
    Frequency = 300
    Position = 0
    TabOrder = 0
    OnChange = tbAngleChange
  end
  object edAngle: TEdit
    Left = 220
    Top = 38
    Width = 60
    Height = 23
    TabOrder = 1
    Text = '0,0'
    OnChange = edAngleChange
  end
  object rbCrop: TRadioButton
    Left = 15
    Top = 85
    Width = 260
    Height = 20
    Caption = 'Crop to rectangle'
    Checked = True
    TabOrder = 2
    TabStop = True
    OnClick = rbCornersClick
  end
  object rbExpand: TRadioButton
    Left = 15
    Top = 110
    Width = 260
    Height = 20
    Caption = 'Whole image (transparent corners)'
    TabOrder = 3
    OnClick = rbCornersClick
  end
  object btnOK: TButton
    Left = 520
    Top = 410
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 614
    Top = 410
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
