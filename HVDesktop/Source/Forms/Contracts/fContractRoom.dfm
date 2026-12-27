object frmContractRoom: TfrmContractRoom
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Room'
  ClientHeight = 640
  ClientWidth = 840
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object lblAdults: TLabel
    Left = 12
    Top = 220
    Width = 816
    Height = 17
    AutoSize = False
    Caption = 'Adult Multiply'
  end
  object lblChildren: TLabel
    Left = 12
    Top = 330
    Width = 816
    Height = 17
    AutoSize = False
    Caption = 'Child Ages'
  end
  object lblHint: TLabel
    Left = 12
    Top = 530
    Width = 816
    Height = 56
    AutoSize = False
    Caption = 'Ages'
    WordWrap = True
  end
  object grdAdults: TStringGrid
    Left = 12
    Top = 242
    Width = 816
    Height = 74
    ColCount = 12
    DefaultRowHeight = 26
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs, goThumbTracking]
    TabOrder = 1
    OnSetEditText = grdSetEditText
  end
  object grdChildren: TStringGrid
    Left = 12
    Top = 352
    Width = 816
    Height = 170
    ColCount = 12
    DefaultRowHeight = 26
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs, goThumbTracking]
    TabOrder = 2
    OnSelectCell = grdChildrenSelectCell
    OnSetEditText = grdSetEditText
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 840
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 580
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 604
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      TabOrder = 0
      OnClick = btnSaveClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 720
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
