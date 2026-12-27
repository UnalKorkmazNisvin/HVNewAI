object frmContractRevision: TfrmContractRevision
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'New Revision'
  ClientHeight = 304
  ClientWidth = 636
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object lblSource: TLabel
    Left = 16
    Top = 14
    Width = 604
    Height = 17
    AutoSize = False
    EllipsisPosition = epEndEllipsis
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Segoe UI Semibold'
    Font.Style = []
    ParentFont = False
  end
  object lblRevision: TLabel
    Left = 16
    Top = 44
    Width = 292
    Height = 17
    AutoSize = False
    Caption = 'Source Revision'
    EllipsisPosition = epEndEllipsis
  end
  object cmbRevision: TComboBox
    Left = 16
    Top = 64
    Width = 292
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 0
  end
  object lblSigned: TLabel
    Tag = 22224
    Left = 324
    Top = 44
    Width = 140
    Height = 17
    AutoSize = False
    Caption = 'Signed Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSigned: TDateTimePicker
    Left = 324
    Top = 64
    Width = 140
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    ShowCheckbox = True
    Checked = False
    TabOrder = 1
  end
  object lblPriceRate: TLabel
    Left = 480
    Top = 44
    Width = 140
    Height = 17
    AutoSize = False
    Caption = 'Price Change (%)'
    EllipsisPosition = epEndEllipsis
  end
  object edtPriceRate: TEdit
    Left = 480
    Top = 64
    Width = 140
    Height = 25
    MaxLength = 8
    Text = '0'
    TabOrder = 2
  end
  object lblDateFrom: TLabel
    Tag = 10747
    Left = 16
    Top = 100
    Width = 142
    Height = 17
    AutoSize = False
    Caption = 'Date From'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateFrom: TDateTimePicker
    Left = 16
    Top = 120
    Width = 142
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 3
  end
  object lblDateTo: TLabel
    Tag = 10748
    Left = 170
    Top = 100
    Width = 142
    Height = 17
    AutoSize = False
    Caption = 'Date To'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateTo: TDateTimePicker
    Left = 170
    Top = 120
    Width = 142
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 4
  end
  object lblSalesFrom: TLabel
    Tag = 22320
    Left = 324
    Top = 100
    Width = 142
    Height = 17
    AutoSize = False
    Caption = 'Sales Start Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesFrom: TDateTimePicker
    Left = 324
    Top = 120
    Width = 142
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    OnChange = dtpSalesChange
    TabOrder = 5
  end
  object lblSalesTo: TLabel
    Tag = 22321
    Left = 478
    Top = 100
    Width = 142
    Height = 17
    AutoSize = False
    Caption = 'Sales End Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesTo: TDateTimePicker
    Left = 478
    Top = 120
    Width = 142
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    OnChange = dtpSalesChange
    TabOrder = 6
  end
  object lblNotes: TLabel
    Tag = 10243
    Left = 16
    Top = 156
    Width = 604
    Height = 17
    AutoSize = False
    Caption = 'Notes'
    EllipsisPosition = epEndEllipsis
  end
  object edtNotes: TEdit
    Left = 16
    Top = 176
    Width = 604
    Height = 25
    MaxLength = 400
    TabOrder = 7
  end
  object lblInfo: TLabel
    Left = 16
    Top = 214
    Width = 604
    Height = 34
    AutoSize = False
    WordWrap = True
  end
  object btnSave: TButton
    Tag = 10177
    Left = 400
    Top = 258
    Width = 108
    Height = 30
    Caption = 'Save'
    Default = True
    OnClick = btnSaveClick
    TabOrder = 8
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 512
    Top = 258
    Width = 108
    Height = 30
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 9
  end
end
