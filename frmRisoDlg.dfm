object RisoDlg: TRisoDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Multicolour screen print'
  ClientHeight = 465
  ClientWidth = 640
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
  object lblSep: TLabel
    Left = 15
    Top = 15
    Width = 85
    Height = 15
    Caption = 'Ink separation:'
    StyleElements = [seClient, seBorder]
  end
  object rbBright: TRadioButton
    Left = 110
    Top = 14
    Width = 110
    Height = 17
    Caption = 'By brightness'
    Checked = True
    TabOrder = 3
    TabStop = True
    OnClick = rbSepClick
  end
  object rbHue: TRadioButton
    Left = 230
    Top = 14
    Width = 80
    Height = 17
    Caption = 'By hue'
    TabOrder = 4
    OnClick = rbSepClick
  end
  object rbColors: TRadioButton
    Left = 320
    Top = 14
    Width = 90
    Height = 17
    Caption = 'Operator'#39's choice'
    TabOrder = 6
    OnClick = rbSepClick
  end
  object pnlInks: TPanel
    Left = 15
    Top = 40
    Width = 230
    Height = 20
    BevelOuter = bvNone
    TabOrder = 8
    object lblInks: TLabel
      Left = 0
      Top = 2
      Width = 25
      Height = 15
      Caption = 'Inks:'
      StyleElements = [seClient, seBorder]
    end
    object rbCmyk: TRadioButton
      Left = 40
      Top = 1
      Width = 60
      Height = 17
      Caption = 'CMYK'
      Checked = True
      TabOrder = 0
      TabStop = True
      OnClick = rbInksClick
    end
    object rbPair: TRadioButton
      Left = 110
      Top = 1
      Width = 80
      Height = 17
      Caption = 'Two inks'
      TabOrder = 1
      OnClick = rbInksClick
    end
  end
  object lblInk1: TLabel
    Left = 15
    Top = 65
    Width = 45
    Height = 15
    Caption = 'First ink'
    StyleElements = [seClient, seBorder]
    Visible = False
  end
  object lblInk2: TLabel
    Left = 135
    Top = 65
    Width = 60
    Height = 15
    Caption = 'Second ink'
    StyleElements = [seClient, seBorder]
    Visible = False
  end
  object lstInk1: TListBox
    Left = 15
    Top = 85
    Width = 110
    Height = 220
    Style = lbOwnerDrawFixed
    ItemHeight = 15
    TabOrder = 9
    Visible = False
    OnClick = lstInkClick
    OnKeyDown = lstSideKeyDown
    OnDrawItem = lstInkDrawItem
  end
  object lstInk2: TListBox
    Left = 135
    Top = 85
    Width = 110
    Height = 220
    Style = lbOwnerDrawFixed
    ItemHeight = 15
    TabOrder = 10
    Visible = False
    OnClick = lstInkClick
    OnKeyDown = lstSideKeyDown
    OnDrawItem = lstInkDrawItem
  end
  object lstPalettes: TListBox
    Left = 15
    Top = 15
    Width = 230
    Height = 395
    Style = lbOwnerDrawFixed
    ItemHeight = 15
    TabOrder = 0
    OnClick = lstPalettesClick
    OnKeyDown = lstSideKeyDown
    OnDrawItem = lstPalettesDrawItem
  end
  object pboxPreview: TPaintBox
    Left = 260
    Top = 15
    Width = 365
    Height = 395
    OnMouseMove = pboxPreviewMouseMove
    OnPaint = pboxPreviewPaint
  end
  object pboxZoom: TPaintBox
    Left = 640
    Top = 15
    Width = 365
    Height = 395
    OnPaint = pboxZoomPaint
  end
  object chkZoom2: TCheckBox
    Left = 640
    Top = 416
    Width = 80
    Height = 17
    Caption = '200%'
    TabOrder = 5
    OnClick = chkZoom2Click
  end
  object chkReverse: TCheckBox
    Left = 260
    Top = 416
    Width = 200
    Height = 17
    Caption = 'Reverse ink order'
    TabOrder = 7
    OnClick = chkReverseClick
  end
  object btnOK: TButton
    Left = 450
    Top = 430
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 541
    Top = 430
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
