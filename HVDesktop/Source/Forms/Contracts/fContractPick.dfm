object frmContractPick: TfrmContractPick
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Select'
  ClientHeight = 560
  ClientWidth = 520
  Color = clBtnFace
  Constraints.MinHeight = 320
  Constraints.MinWidth = 420
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  TextHeight = 17
  object edtSearch: TEdit
    Left = 16
    Top = 12
    Width = 488
    Height = 25
    Anchors = [akLeft, akTop, akRight]
    TabOrder = 0
    OnChange = edtSearchChange
  end
  object pnlRows: TPanel
    Left = 16
    Top = 46
    Width = 488
    Height = 460
    Anchors = [akLeft, akTop, akRight, akBottom]
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
  end
  object lblCount: TLabel
    Left = 112
    Top = 525
    Width = 180
    Height = 17
    Anchors = [akLeft, akBottom]
    AutoSize = False
    EllipsisPosition = epEndEllipsis
    ShowAccelChar = False
  end
  object btnClear: TButton
    Left = 16
    Top = 521
    Width = 88
    Height = 25
    Anchors = [akLeft, akBottom]
    Caption = 'Clear'
    TabOrder = 2
    OnClick = btnClearClick
  end
  object btnOk: TButton
    Tag = 10217
    Left = 304
    Top = 521
    Width = 96
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 3
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 408
    Top = 521
    Width = 96
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 4
  end
end
