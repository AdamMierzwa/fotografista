object FingerDlg: TFingerDlg
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Finger over the lens (experimental)'
  ClientHeight = 480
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
    OnMouseLeave = pboxPreviewMouseLeave
    OnMouseMove = pboxPreviewMouseMove
    OnMouseUp = pboxPreviewMouseUp
    OnPaint = pboxPreviewPaint
  end
  object lblFinger: TLabel
    Left = 15
    Top = 60
    Width = 250
    Height = 15
    Caption = 'Click the finger in the preview.'
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblLine: TLabel
    Left = 15
    Top = 60
    Width = 250
    Height = 15
    Caption = 
      'Click a few points along the edge of the finger. Drag a point to move it, right-click it to remove it. The dotted ends of ' +
      'the line are added automatically. Move the pointer off the photo to see the result.'
    Visible = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblTexture: TLabel
    Left = 15
    Top = 60
    Width = 250
    Height = 15
    Caption = 'Click the place to take the texture from. Its outline is shown in the preview.'
    Visible = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblCrop: TLabel
    Left = 15
    Top = 320
    Width = 250
    Height = 15
    Caption = 'Drag the line in the preview to set where the photo is cut.'
    Visible = False
    WordWrap = True
    StyleElements = [seClient, seBorder]
  end
  object lblRecover: TLabel
    Left = 15
    Top = 170
    Width = 250
    Height = 15
    Caption = 'Edge recovery:'
    StyleElements = [seClient, seBorder]
  end
  object lblValRecover: TLabel
    Left = 217
    Top = 191
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '50'
    StyleElements = [seClient, seBorder]
  end
  object lblDarken: TLabel
    Left = 15
    Top = 220
    Width = 250
    Height = 15
    Caption = 'Darkening of the covered part:'
    StyleElements = [seClient, seBorder]
  end
  object lblValDarken: TLabel
    Left = 217
    Top = 241
    Width = 48
    Height = 18
    Alignment = taCenter
    AutoSize = False
    Caption = '0'
    StyleElements = [seClient, seBorder]
  end
  object rbFinger: TRadioButton
    Left = 15
    Top = 15
    Width = 250
    Height = 17
    Caption = 'Finger'
    Checked = True
    TabOrder = 0
    TabStop = True
    OnClick = rbModeClick
  end
  object rbLine: TRadioButton
    Left = 15
    Top = 34
    Width = 250
    Height = 17
    Caption = 'Boundary line'
    TabOrder = 1
    OnClick = rbModeClick
  end
  object rbTexture: TRadioButton
    Left = 15
    Top = 53
    Width = 250
    Height = 17
    Caption = 'Texture source'
    TabOrder = 2
    OnClick = rbModeClick
  end
  object btnClearLine: TButton
    Left = 15
    Top = 130
    Width = 85
    Height = 25
    Caption = 'Remove line'
    TabOrder = 3
    OnClick = btnClearLineClick
  end
  object tbRecover: TTrackBar
    Left = 15
    Top = 187
    Width = 200
    Height = 25
    Max = 100
    Position = 50
    TabOrder = 4
    OnChange = SliderChange
  end
  object tbDarken: TTrackBar
    Left = 15
    Top = 237
    Width = 200
    Height = 25
    Max = 100
    TabOrder = 5
    OnChange = SliderChange
  end
  object chkFill: TCheckBox
    Left = 15
    Top = 275
    Width = 250
    Height = 17
    Caption = 'Fill with surrounding texture'
    TabOrder = 6
    OnClick = chkFillClick
  end
  object chkCrop: TCheckBox
    Left = 15
    Top = 298
    Width = 250
    Height = 17
    Caption = 'Crop off the covered part'
    TabOrder = 7
    OnClick = chkCropClick
  end
  object btnOK: TButton
    Left = 520
    Top = 439
    Width = 85
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 8
  end
  object btnCancel: TButton
    Left = 611
    Top = 439
    Width = 85
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
end
