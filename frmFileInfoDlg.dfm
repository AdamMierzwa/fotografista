object frmFileInfo: TfrmFileInfo
  Left = 0
  Top = 0
  Caption = 'Image info'
  ClientHeight = 500
  ClientWidth = 700
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  ParentFont = True
  KeyPreview = True
  Position = poScreenCenter
  OnKeyDown = FormKeyDown
  PixelsPerInch = 96
  TextHeight = 13
  object Memo: TMemo
    Left = 0
    Top = 0
    Width = 700
    Height = 458
    Align = alClient
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Consolas'
    Font.Style = []
    ParentFont = False
    ReadOnly = True
    ScrollBars = ssBoth
    TabOrder = 0
    WordWrap = False
  end
  object pnlBottom: TPanel
    Left = 0
    Top = 458
    Width = 700
    Height = 41
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    Padding.Left = 8
    Padding.Top = 8
    Padding.Right = 8
    Padding.Bottom = 8
    object btnCopy: TButton
      Left = 8
      Top = 8
      Width = 85
      Height = 25
      Align = alLeft
      Caption = 'Copy text'
      TabOrder = 0
      OnClick = btnCopyClick
    end
    object btnMap: TButton
      Left = 101
      Top = 8
      Width = 85
      Height = 25
      Align = alLeft
      Caption = 'Show on map'
      Enabled = False
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnMapClick
    end
    object btnStreet: TButton
      Left = 194
      Top = 8
      Width = 85
      Height = 25
      Align = alLeft
      Caption = 'Street view'
      Enabled = False
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      OnClick = btnStreetClick
    end
    object btnClose: TButton
      Left = 607
      Top = 8
      Width = 85
      Height = 25
      Align = alRight
      Caption = 'Close'
      TabOrder = 3
      OnClick = btnCloseClick
    end
  end
end
