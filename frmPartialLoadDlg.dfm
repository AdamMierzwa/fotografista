object PartialLoadDlg: TPartialLoadDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Partial load'
  ClientHeight = 420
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
  object lblSelect: TLabel
    Left = 12
    Top = 12
    Width = 130
    Height = 15
    Caption = 'Select an area to load:'
    StyleElements = [seClient, seBorder]
  end
  object lblX: TLabel
    Left = 150
    Top = 280
    Width = 7
    Height = 15
    Caption = #215
    StyleElements = [seClient, seBorder]
  end
  object pnlPreview: TPanel
    Left = 12
    Top = 32
    Width = 336
    Height = 200
    BevelOuter = bvNone
    TabOrder = 0
    object pboxPreview: TPaintBox
      Left = 0
      Top = 0
      Width = 332
      Height = 196
      OnMouseDown = pboxPreviewMouseDown
      OnMouseMove = pboxPreviewMouseMove
      OnMouseUp = pboxPreviewMouseUp
      OnPaint = pboxPreviewPaint
    end
  end
  object chkGrid: TCheckBox
    Left = 12
    Top = 278
    Width = 60
    Height = 17
    Caption = 'Grid:'
    Checked = True
    State = cbChecked
    TabOrder = 1
    OnClick = chkGridClick
  end
  object spnCols: TSpinEdit
    Left = 80
    Top = 275
    Width = 60
    Height = 24
    MaxValue = 16
    MinValue = 1
    TabOrder = 2
    Value = 2
    OnChange = spnGridChange
  end
  object spnRows: TSpinEdit
    Left = 165
    Top = 275
    Width = 60
    Height = 24
    MaxValue = 16
    MinValue = 1
    TabOrder = 3
    Value = 2
    OnChange = spnGridChange
  end
  object grpInfo: TGroupBox
    Left = 12
    Top = 310
    Width = 336
    Height = 64
    Caption = 'Information'
    TabOrder = 4
    object lblEntireCap: TLabel
      Left = 10
      Top = 20
      Width = 75
      Height = 15
      Caption = 'Entire image:'
      StyleElements = [seClient, seBorder]
    end
    object lblSelCap: TLabel
      Left = 10
      Top = 40
      Width = 76
      Height = 15
      Caption = 'Selected area:'
      StyleElements = [seClient, seBorder]
    end
    object lblEntireVal: TLabel
      Left = 100
      Top = 20
      Width = 220
      Height = 18
      AutoSize = False
      StyleElements = [seClient, seBorder]
    end
    object lblSelVal: TLabel
      Left = 100
      Top = 40
      Width = 220
      Height = 18
      AutoSize = False
      StyleElements = [seClient, seBorder]
    end
  end
  object btnOK: TButton
    Left = 180
    Top = 385
    Width = 80
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 268
    Top = 385
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
