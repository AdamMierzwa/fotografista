object DuplicatorDlg: TDuplicatorDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Risograph'
  ClientHeight = 560
  ClientWidth = 1100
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
  object grpPrepare: TGroupBox
    Left = 15
    Top = 15
    Width = 220
    Height = 60
    Caption = 'Preparing files for print'
    TabOrder = 20
    object pboxSource: TPaintBox
      Left = 10
      Top = 22
      Width = 34
      Height = 34
      OnPaint = pboxSourcePaint
    end
    object btnSeparate: TButton
      Left = 10
      Top = 22
      Width = 150
      Height = 25
      Caption = 'Separate into inks...'
      TabOrder = 0
      OnClick = btnSeparateClick
    end
  end
  object lblPasses: TLabel
    Left = 15
    Top = 15
    Width = 40
    Height = 15
    Caption = 'Passes:'
    StyleElements = [seClient, seBorder]
  end
  object lbPasses: TListBox
    Left = 15
    Top = 35
    Width = 220
    Height = 170
    Style = lbOwnerDrawFixed
    ItemHeight = 40
    TabOrder = 0
    OnClick = lbPassesClick
    OnDrawItem = lbPassesDrawItem
  end
  object btnAddPass: TButton
    Left = 15
    Top = 215
    Width = 105
    Height = 25
    Caption = 'Add pass'
    TabOrder = 1
    OnClick = btnAddPassClick
  end
  object btnDelPass: TButton
    Left = 130
    Top = 215
    Width = 105
    Height = 25
    Caption = 'Delete'
    TabOrder = 2
    OnClick = btnDelPassClick
  end
  object btnUp: TButton
    Left = 15
    Top = 245
    Width = 105
    Height = 25
    Caption = 'Move up'
    TabOrder = 3
    OnClick = btnUpClick
  end
  object btnDown: TButton
    Left = 130
    Top = 245
    Width = 105
    Height = 25
    Caption = 'Move down'
    TabOrder = 4
    OnClick = btnDownClick
  end
  object pboxPreview: TPaintBox
    Left = 250
    Top = 15
    Width = 440
    Height = 300
    OnMouseDown = pboxPreviewMouseDown
    OnMouseMove = pboxPreviewMouseMove
    OnMouseUp = pboxPreviewMouseUp
    OnPaint = pboxPreviewPaint
  end
  object chkZoom: TCheckBox
    Left = 250
    Top = 325
    Width = 120
    Height = 17
    Caption = 'Preview 100%'
    TabOrder = 5
    OnClick = chkZoomClick
  end
  object btnNextCopy: TButton
    Left = 380
    Top = 321
    Width = 85
    Height = 25
    Caption = 'Next copy'
    TabOrder = 6
    OnClick = btnNextCopyClick
  end
  object lblCopy: TLabel
    Left = 475
    Top = 326
    Width = 40
    Height = 15
    Caption = 'Copy 1'
    StyleElements = [seClient, seBorder]
  end
  object btnPaper: TButton
    Left = 250
    Top = 356
    Width = 85
    Height = 25
    Caption = 'Paper colour'
    TabOrder = 7
    OnClick = btnPaperClick
  end
  object shpPaper: TShape
    Left = 341
    Top = 357
    Width = 23
    Height = 23
    Pen.Color = clGray
  end
  object lblFormat: TLabel
    Left = 380
    Top = 361
    Width = 40
    Height = 15
    Caption = 'Format'
    StyleElements = [seClient, seBorder]
  end
  object cmbFormat: TComboBox
    Left = 430
    Top = 357
    Width = 60
    Height = 23
    Style = csDropDownList
    TabOrder = 8
    OnChange = cmbFormatChange
  end
  object grpOriginal: TGroupBox
    Left = 705
    Top = 15
    Width = 380
    Height = 100
    Caption = 'Original'
    TabOrder = 9
    object rbImage: TRadioButton
      Left = 10
      Top = 22
      Width = 150
      Height = 17
      Caption = 'Current appearance'
      Checked = True
      TabOrder = 0
      TabStop = True
      OnClick = rbSourceClick
    end
    object rbFile: TRadioButton
      Left = 10
      Top = 48
      Width = 150
      Height = 17
      Caption = 'File from disk'
      TabOrder = 1
      OnClick = rbSourceClick
    end
    object btnBrowse: TButton
      Left = 170
      Top = 44
      Width = 85
      Height = 25
      Caption = 'Browse...'
      TabOrder = 2
      OnClick = btnBrowseClick
    end
    object lblFile: TLabel
      Left = 10
      Top = 75
      Width = 360
      Height = 17
      AutoSize = False
      EllipsisPosition = epPathEllipsis
      StyleElements = [seClient, seBorder]
    end
  end
  object grpMaster: TGroupBox
    Left = 705
    Top = 125
    Width = 380
    Height = 180
    Caption = 'Master'
    TabOrder = 10
    object lblMode: TLabel
      Left = 10
      Top = 26
      Width = 35
      Height = 15
      Caption = 'Mode:'
      StyleElements = [seClient, seBorder]
    end
    object lblScan: TLabel
      Left = 10
      Top = 56
      Width = 80
      Height = 15
      Caption = 'Scanning level:'
      StyleElements = [seClient, seBorder]
    end
    object lblScreen: TLabel
      Left = 10
      Top = 86
      Width = 40
      Height = 15
      Caption = 'Screen:'
      StyleElements = [seClient, seBorder]
    end
    object lblScale: TLabel
      Left = 10
      Top = 116
      Width = 100
      Height = 15
      Caption = 'Reproduction size:'
      StyleElements = [seClient, seBorder]
    end
    object cmbMode: TComboBox
      Left = 130
      Top = 22
      Width = 140
      Height = 23
      Style = csDropDownList
      TabOrder = 0
      OnChange = PassControlChange
    end
    object cmbScan: TComboBox
      Left = 130
      Top = 52
      Width = 140
      Height = 23
      Style = csDropDownList
      TabOrder = 1
      OnChange = PassControlChange
    end
    object cmbScreen: TComboBox
      Left = 130
      Top = 82
      Width = 140
      Height = 23
      Style = csDropDownList
      TabOrder = 2
      OnChange = PassControlChange
    end
    object cmbScale: TComboBox
      Left = 130
      Top = 112
      Width = 140
      Height = 23
      Style = csDropDownList
      TabOrder = 3
      OnChange = PassControlChange
    end
    object chkInkSaving: TCheckBox
      Left = 10
      Top = 145
      Width = 150
      Height = 17
      Caption = 'Ink saving'
      TabOrder = 4
      OnClick = PassControlChange
    end
  end
  object grpPrint: TGroupBox
    Left = 705
    Top = 315
    Width = 380
    Height = 190
    Caption = 'Print'
    TabOrder = 11
    object lblDrum: TLabel
      Left = 10
      Top = 26
      Width = 35
      Height = 15
      Caption = 'Drum:'
      StyleElements = [seClient, seBorder]
    end
    object lblDensity: TLabel
      Left = 10
      Top = 56
      Width = 45
      Height = 15
      Caption = 'Density:'
      StyleElements = [seClient, seBorder]
    end
    object lblPosition: TLabel
      Left = 10
      Top = 86
      Width = 75
      Height = 15
      Caption = 'Print position'
      StyleElements = [seClient, seBorder]
    end
    object lblVert: TLabel
      Left = 10
      Top = 112
      Width = 45
      Height = 15
      Caption = 'Vertical:'
      StyleElements = [seClient, seBorder]
    end
    object lblVertVal: TLabel
      Left = 320
      Top = 112
      Width = 55
      Height = 18
      AutoSize = False
      Caption = '0.0 mm'
      StyleElements = [seClient, seBorder]
    end
    object lblHorz: TLabel
      Left = 10
      Top = 147
      Width = 60
      Height = 15
      Caption = 'Horizontal:'
      StyleElements = [seClient, seBorder]
    end
    object lblHorzVal: TLabel
      Left = 320
      Top = 147
      Width = 55
      Height = 18
      AutoSize = False
      Caption = '0.0 mm'
      StyleElements = [seClient, seBorder]
    end
    object cmbDrum: TComboBox
      Left = 130
      Top = 22
      Width = 200
      Height = 22
      Style = csOwnerDrawFixed
      TabOrder = 0
      OnChange = PassControlChange
      OnDrawItem = cmbDrumDrawItem
    end
    object cmbDensity: TComboBox
      Left = 130
      Top = 52
      Width = 60
      Height = 23
      Style = csDropDownList
      TabOrder = 1
      OnChange = PassControlChange
    end
    object tbVert: TTrackBar
      Left = 130
      Top = 107
      Width = 185
      Height = 25
      Max = 30
      Min = -30
      TabOrder = 2
      OnChange = tbPositionChange
    end
    object tbHorz: TTrackBar
      Left = 130
      Top = 142
      Width = 185
      Height = 25
      Max = 20
      Min = -20
      TabOrder = 3
      OnChange = tbPositionChange
    end
  end
  object btnOK: TButton
    Left = 910
    Top = 525
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 12
  end
  object btnCancel: TButton
    Left = 1001
    Top = 525
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 13
  end
end
