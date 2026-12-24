object HistoryDlg: THistoryDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'History'
  ClientHeight = 340
  ClientWidth = 360
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  Position = poMainFormCenter
  TextHeight = 15
  object lbSteps: TListBox
    Left = 15
    Top = 15
    Width = 330
    Height = 240
    Style = lbOwnerDrawFixed
    ItemHeight = 20
    TabOrder = 0
    OnDblClick = lbStepsDblClick
    OnDrawItem = lbStepsDrawItem
  end
  object lblSteps: TLabel
    Left = 15
    Top = 265
    Width = 3
    Height = 15
    StyleElements = [seClient, seBorder]
  end
  object lblMemory: TLabel
    Left = 200
    Top = 265
    Width = 3
    Height = 15
    StyleElements = [seClient, seBorder]
  end
  object btnOK: TButton
    Left = 165
    Top = 295
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 260
    Top = 295
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
