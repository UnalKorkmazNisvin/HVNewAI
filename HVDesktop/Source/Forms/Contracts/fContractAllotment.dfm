object frmContractAllotment: TfrmContractAllotment
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'New Allotment Action'
  ClientHeight = 584
  ClientWidth = 876
  Color = clBtnFace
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
    Width = 844
    Height = 17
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
  object lblType: TLabel
    Tag = 11019
    Left = 16
    Top = 44
    Width = 290
    Height = 17
    AutoSize = False
    Caption = 'Action'
    EllipsisPosition = epEndEllipsis
  end
  object cmbType: TComboBox
    Left = 16
    Top = 64
    Width = 290
    Height = 25
    Style = csDropDownList
    DropDownCount = 12
    OnChange = cmbTypeChange
    TabOrder = 0
  end
  object lblDateFrom: TLabel
    Tag = 10747
    Left = 318
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Date From'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateFrom: TDateTimePicker
    Left = 318
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 1
  end
  object lblDateTo: TLabel
    Tag = 10748
    Left = 460
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Date To'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateTo: TDateTimePicker
    Left = 460
    Top = 64
    Width = 130
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 2
  end
  object lblQuantity: TLabel
    Left = 602
    Top = 44
    Width = 130
    Height = 17
    AutoSize = False
    Caption = 'Allotment'
    EllipsisPosition = epEndEllipsis
  end
  object edtQuantity: TEdit
    Left = 602
    Top = 64
    Width = 130
    Height = 25
    MaxLength = 3
    NumbersOnly = True
    TabOrder = 3
  end
  object lblNotes: TLabel
    Tag = 10243
    Left = 16
    Top = 98
    Width = 844
    Height = 17
    AutoSize = False
    Caption = 'Notes'
    EllipsisPosition = epEndEllipsis
  end
  object edtNotes: TEdit
    Left = 16
    Top = 118
    Width = 844
    Height = 25
    MaxLength = 400
    TabOrder = 4
  end
  object pnlRooms: TPanel
    Left = 16
    Top = 156
    Width = 418
    Height = 336
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 5
  end
  object pnlOperators: TPanel
    Left = 442
    Top = 156
    Width = 418
    Height = 336
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 6
  end
  object lblInfo: TLabel
    Left = 16
    Top = 502
    Width = 844
    Height = 34
    AutoSize = False
    WordWrap = True
  end
  object btnSave: TButton
    Tag = 10177
    Left = 640
    Top = 540
    Width = 108
    Height = 30
    Caption = 'Save'
    Default = True
    OnClick = btnSaveClick
    TabOrder = 7
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 752
    Top = 540
    Width = 108
    Height = 30
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 8
  end
end
