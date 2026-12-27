object frmContractCopy: TfrmContractCopy
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Copy Contract'
  ClientHeight = 504
  ClientWidth = 860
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
    Width = 828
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
    Tag = 23076
    Left = 16
    Top = 44
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Revision No'
    EllipsisPosition = epEndEllipsis
  end
  object cmbRevision: TComboBox
    Left = 16
    Top = 64
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 0
  end
  object lblSeason: TLabel
    Tag = 11934
    Left = 316
    Top = 44
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Season'
    EllipsisPosition = epEndEllipsis
  end
  object cmbSeason: TComboBox
    Left = 316
    Top = 64
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    OnChange = cmbSeasonChange
    TabOrder = 1
  end
  object lblOperator: TLabel
    Tag = 10035
    Left = 16
    Top = 100
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Tour Operator'
    EllipsisPosition = epEndEllipsis
  end
  object cmbOperator: TComboBox
    Left = 16
    Top = 120
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 2
  end
  object lblUsage: TLabel
    Tag = 11352
    Left = 316
    Top = 100
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Usage'
    EllipsisPosition = epEndEllipsis
  end
  object cmbUsage: TComboBox
    Left = 316
    Top = 120
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 3
  end
  object lblBoard: TLabel
    Tag = 10672
    Left = 16
    Top = 156
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Board'
    EllipsisPosition = epEndEllipsis
  end
  object cmbBoard: TComboBox
    Left = 16
    Top = 176
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 4
  end
  object lblCurrency: TLabel
    Tag = 11890
    Left = 316
    Top = 156
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Currency'
    EllipsisPosition = epEndEllipsis
  end
  object cmbCurrency: TComboBox
    Left = 316
    Top = 176
    Width = 288
    Height = 25
    Style = csDropDownList
    DropDownCount = 24
    TabOrder = 5
  end
  object lblMarket: TLabel
    Tag = 10549
    Left = 16
    Top = 212
    Width = 288
    Height = 17
    AutoSize = False
    Caption = 'Market'
    EllipsisPosition = epEndEllipsis
  end
  object edtMarket: TEdit
    Left = 16
    Top = 232
    Width = 250
    Height = 25
    ReadOnly = True
    TabStop = False
    TabOrder = 20
  end
  object btnMarket: TButton
    Left = 272
    Top = 231
    Width = 32
    Height = 27
    Caption = '...'
    TabOrder = 6
    OnClick = btnMarketClick
  end
  object lblSigned: TLabel
    Tag = 22224
    Left = 316
    Top = 212
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Signed Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSigned: TDateTimePicker
    Left = 316
    Top = 232
    Width = 138
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    ShowCheckbox = True
    Checked = False
    TabOrder = 7
  end
  object lblPriceRate: TLabel
    Left = 466
    Top = 212
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Price Change (%)'
    EllipsisPosition = epEndEllipsis
  end
  object edtPriceRate: TEdit
    Left = 466
    Top = 232
    Width = 138
    Height = 25
    MaxLength = 8
    Text = '0'
    TabOrder = 8
  end
  object lblDateFrom: TLabel
    Tag = 10747
    Left = 16
    Top = 268
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Date From'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateFrom: TDateTimePicker
    Left = 16
    Top = 288
    Width = 138
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 9
  end
  object lblDateTo: TLabel
    Tag = 10748
    Left = 166
    Top = 268
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Date To'
    EllipsisPosition = epEndEllipsis
  end
  object dtpDateTo: TDateTimePicker
    Left = 166
    Top = 288
    Width = 138
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 10
  end
  object lblSalesFrom: TLabel
    Tag = 22320
    Left = 316
    Top = 268
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Sales Start Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesFrom: TDateTimePicker
    Left = 316
    Top = 288
    Width = 138
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 11
  end
  object lblSalesTo: TLabel
    Tag = 22321
    Left = 466
    Top = 268
    Width = 138
    Height = 17
    AutoSize = False
    Caption = 'Sales End Date'
    EllipsisPosition = epEndEllipsis
  end
  object dtpSalesTo: TDateTimePicker
    Left = 466
    Top = 288
    Width = 138
    Height = 25
    Date = 46355.500000000000000000
    Time = 46355.500000000000000000
    TabOrder = 12
  end
  object chkPrices: TCheckBox
    Left = 16
    Top = 328
    Width = 188
    Height = 21
    Caption = 'Copy Prices'
    Checked = True
    State = cbChecked
    OnClick = chkPricesClick
    TabOrder = 13
  end
  object chkAllotments: TCheckBox
    Left = 216
    Top = 328
    Width = 188
    Height = 21
    Caption = 'Copy Allotments'
    Checked = True
    State = cbChecked
    TabOrder = 14
  end
  object chkActions: TCheckBox
    Left = 416
    Top = 328
    Width = 188
    Height = 21
    Caption = 'Copy Actions'
    Checked = True
    State = cbChecked
    TabOrder = 15
  end
  object lblNotes: TLabel
    Tag = 10243
    Left = 16
    Top = 360
    Width = 588
    Height = 17
    AutoSize = False
    Caption = 'Notes'
    EllipsisPosition = epEndEllipsis
  end
  object edtNotes: TEdit
    Left = 16
    Top = 380
    Width = 588
    Height = 25
    MaxLength = 400
    TabOrder = 16
  end
  object lblInfo: TLabel
    Left = 16
    Top = 416
    Width = 828
    Height = 34
    AutoSize = False
    WordWrap = True
  end
  object lblCountries: TLabel
    Tag = 20518
    Left = 620
    Top = 44
    Width = 224
    Height = 17
    AutoSize = False
    Caption = 'Countries'
    EllipsisPosition = epEndEllipsis
  end
  object clbCountries: TCheckListBox
    Left = 620
    Top = 64
    Width = 224
    Height = 340
    ItemHeight = 21
    TabOrder = 17
  end
  object btnSave: TButton
    Tag = 10177
    Left = 624
    Top = 458
    Width = 108
    Height = 30
    Caption = 'Save'
    Default = True
    OnClick = btnSaveClick
    TabOrder = 18
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 736
    Top = 458
    Width = 108
    Height = 30
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 19
  end
end
