object AssignProfileDlg: TAssignProfileDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Assign colour profile'
  ClientHeight = 330
  ClientWidth = 640
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poOwnerFormCenter
  ShowHint = True
  OnDestroy = FormDestroy
  TextHeight = 15
  object lblSpace: TLabel
    Left = 15
    Top = 15
    Width = 160
    Height = 15
    Caption = 'Image saved in colour space'
    StyleElements = [seClient, seBorder]
  end
  object lblFile: TLabel
    Left = 15
    Top = 200
    Width = 200
    Height = 18
    AutoSize = False
    EllipsisPosition = epPathEllipsis
    StyleElements = [seClient, seBorder]
  end
  object pboxPreview: TPaintBox
    Left = 230
    Top = 15
    Width = 400
    Height = 300
    OnPaint = pboxPreviewPaint
  end
  object rgSpace: TRadioGroup
    Left = 15
    Top = 34
    Width = 200
    Height = 125
    TabOrder = 0
    OnClick = rgSpaceClick
  end
  object btnBrowse: TButton
    Left = 15
    Top = 165
    Width = 85
    Height = 25
    Caption = 'Browse...'
    Enabled = False
    TabOrder = 1
    OnClick = btnBrowseClick
  end
  object btnOK: TButton
    Left = 450
    Top = 295
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 541
    Top = 295
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
