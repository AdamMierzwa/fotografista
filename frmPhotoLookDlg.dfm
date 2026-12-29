object PhotoLookDlg: TPhotoLookDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Colours from a photo'
  ClientHeight = 420
  ClientWidth = 690
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poOwnerFormCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object btnLoad: TButton
    Left = 15
    Top = 15
    Width = 85
    Height = 25
    Caption = 'Load photo...'
    TabOrder = 0
    OnClick = btnLoadClick
  end
  object pboxRef: TPaintBox
    Left = 15
    Top = 48
    Width = 240
    Height = 160
    OnPaint = pboxRefPaint
  end
  object lblLight: TLabel
    Left = 15
    Top = 220
    Width = 120
    Height = 15
    Caption = 'Brightness:'
    StyleElements = [seClient, seBorder]
  end
  object tbLight: TTrackBar
    Left = 15
    Top = 238
    Width = 190
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 1
    OnChange = SliderChange
  end
  object lblValLight: TLabel
    Left = 210
    Top = 242
    Width = 45
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblSat: TLabel
    Left = 15
    Top = 270
    Width = 120
    Height = 15
    Caption = 'Saturation:'
    StyleElements = [seClient, seBorder]
  end
  object tbSat: TTrackBar
    Left = 15
    Top = 288
    Width = 190
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 2
    OnChange = SliderChange
  end
  object lblValSat: TLabel
    Left = 210
    Top = 292
    Width = 45
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblHue: TLabel
    Left = 15
    Top = 320
    Width = 120
    Height = 15
    Caption = 'Colour tint:'
    StyleElements = [seClient, seBorder]
  end
  object tbHue: TTrackBar
    Left = 15
    Top = 338
    Width = 190
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 3
    OnChange = SliderChange
  end
  object lblValHue: TLabel
    Left = 210
    Top = 342
    Width = 45
    Height = 18
    Alignment = taRightJustify
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object pboxPreview: TPaintBox
    Left = 275
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object btnOK: TButton
    Left = 490
    Top = 380
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    Enabled = False
    ModalResult = 1
    TabOrder = 4
  end
  object btnCancel: TButton
    Left = 581
    Top = 380
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
end
