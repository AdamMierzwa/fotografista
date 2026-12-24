object CanvasSizeDlg: TCanvasSizeDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Frame and passe-partout'
  ClientHeight = 460
  ClientWidth = 660
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poMainFormCenter
  OnDestroy = FormDestroy
  TextHeight = 15
  object pboxPreview: TPaintBox
    Left = 240
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object lblMargin: TLabel
    Left = 15
    Top = 15
    Width = 45
    Height = 15
    Caption = 'Margin'
    StyleElements = [seClient, seBorder]
  end
  object tbMargin: TTrackBar
    Left = 15
    Top = 35
    Width = 160
    Height = 25
    Max = 50
    Position = 5
    TabOrder = 0
    OnChange = tbChange
  end
  object lblMarginVal: TLabel
    Left = 180
    Top = 38
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '5%'
    StyleElements = [seClient, seBorder]
  end
  object lblBottom: TLabel
    Left = 15
    Top = 70
    Width = 100
    Height = 15
    Caption = 'Extra at the bottom'
    StyleElements = [seClient, seBorder]
  end
  object tbBottom: TTrackBar
    Left = 15
    Top = 90
    Width = 160
    Height = 25
    Max = 50
    TabOrder = 1
    OnChange = tbChange
  end
  object lblBottomVal: TLabel
    Left = 180
    Top = 93
    Width = 40
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '0%'
    StyleElements = [seClient, seBorder]
  end
  object lblColor: TLabel
    Left = 15
    Top = 135
    Width = 37
    Height = 15
    Caption = 'Colour'
    StyleElements = [seClient, seBorder]
  end
  object pnlColor: TPanel
    Left = 80
    Top = 130
    Width = 45
    Height = 25
    Cursor = crHandPoint
    BevelOuter = bvLowered
    Color = clWhite
    ParentBackground = False
    StyleElements = [seFont, seBorder]
    TabOrder = 2
    OnClick = pnlColorClick
  end
  object lblNewSize: TLabel
    Left = 15
    Top = 170
    Width = 200
    Height = 15
    Caption = 'New size'
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 470
    Top = 420
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 3
  end
  object btnCancel: TButton
    Left = 560
    Top = 420
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
