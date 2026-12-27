object frmContractYieldNote: TfrmContractYieldNote
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Yield Notes'
  ClientHeight = 646
  ClientWidth = 1180
  Color = clBtnFace
  Constraints.MinHeight = 600
  Constraints.MinWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object lblContract: TLabel
    Left = 16
    Top = 14
    Width = 1148
    Height = 17
    Anchors = [akLeft, akTop, akRight]
    AutoSize = False
    EllipsisPosition = epEndEllipsis
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Segoe UI Semibold'
    Font.Style = []
    ParentFont = False
    ShowAccelChar = False
  end
  object lblNoteDate: TLabel
    Tag = 12543
    Left = 16
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Date Issued'
    EllipsisPosition = epEndEllipsis
  end
  object dtpNoteDate: TDateTimePicker
    Left = 16
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 0
  end
  object lblDateFrom: TLabel
    Tag = 10747
    Left = 158
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Date From'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateFrom: TDateTimePicker
    Left = 158
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 1
  end
  object lblDateTo: TLabel
    Tag = 10748
    Left = 300
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Date To'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateTo: TDateTimePicker
    Left = 300
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 2
  end
  object lblSalesFrom: TLabel
    Tag = 22339
    Left = 442
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Sales Starts'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesFrom: TDateTimePicker
    Left = 442
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 3
  end
  object lblSalesTo: TLabel
    Tag = 22340
    Left = 584
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Sales Ends'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesTo: TDateTimePicker
    Left = 584
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 4
  end
  object lblApplication: TLabel
    Tag = 11827
    Left = 726
    Top = 44
    Width = 134
    Height = 17
    AutoSize = False
    Caption = 'Application Type'
    EllipsisPosition = epEndEllipsis
  end
  object cmbApplication: TComboBox
    Left = 726
    Top = 64
    Width = 134
    Height = 25
    Style = csDropDownList
    TabOrder = 5
  end
  object lblNotes: TLabel
    Tag = 10243
    Left = 16
    Top = 98
    Width = 1148
    Height = 17
    Anchors = [akLeft, akTop, akRight]
    AutoSize = False
    Caption = 'Notes'
    EllipsisPosition = epEndEllipsis
  end
  object mmoNotes: TMemo
    Left = 16
    Top = 118
    Width = 1148
    Height = 76
    Anchors = [akLeft, akTop, akRight]
    MaxLength = 480
    ScrollBars = ssVertical
    TabOrder = 6
    WantReturns = True
  end
  object chkPriced: TCheckBox
    Tag = 22863
    Left = 16
    Top = 204
    Width = 270
    Height = 17
    Caption = 'Send With Prices'
    TabOrder = 7
  end
  object chkApproved: TCheckBox
    Tag = 22512
    Left = 300
    Top = 204
    Width = 270
    Height = 17
    Caption = 'Approved'
    TabOrder = 8
  end
  object pnlRooms: TPanel
    Left = 16
    Top = 232
    Width = 740
    Height = 322
    Anchors = [akLeft, akTop, akRight, akBottom]
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 9
  end
  object pnlOperators: TPanel
    Left = 764
    Top = 232
    Width = 400
    Height = 322
    Anchors = [akTop, akRight, akBottom]
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 10
  end
  object lblInfo: TLabel
    Left = 16
    Top = 564
    Width = 1148
    Height = 34
    Anchors = [akLeft, akRight, akBottom]
    AutoSize = False
    WordWrap = True
  end
  object btnSave: TButton
    Tag = 10177
    Left = 944
    Top = 602
    Width = 108
    Height = 30
    Anchors = [akRight, akBottom]
    Caption = 'Save'
    OnClick = btnSaveClick
    TabOrder = 11
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 1056
    Top = 602
    Width = 108
    Height = 30
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 12
  end
end
