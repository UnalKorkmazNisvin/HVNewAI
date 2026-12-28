object frmContactDetails: TfrmContactDetails
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Communication Details'
  ClientHeight = 664
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  TextHeight = 17
  object lblSubtitle: TLabel
    Left = 24
    Top = 16
    Width = 952
    Height = 17
    AutoSize = False
    Caption = 'Record'
    EllipsisPosition = epEndEllipsis
    ShowAccelChar = False
  end
  object lblFieldAddress: TLabel
    Tag = 10666
    Left = 24
    Top = 52
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Address'
  end
  object edtAddress: TEdit
    Left = 180
    Top = 48
    Width = 300
    Height = 25
    MaxLength = 300
    TabOrder = 0
  end
  object lblFieldTown: TLabel
    Tag = 11307
    Left = 24
    Top = 84
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Town'
  end
  object edtTown: TEdit
    Left = 180
    Top = 80
    Width = 300
    Height = 25
    MaxLength = 120
    TabOrder = 1
  end
  object lblFieldCity: TLabel
    Tag = 10665
    Left = 24
    Top = 116
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'City'
  end
  object edtCity: TEdit
    Left = 180
    Top = 112
    Width = 300
    Height = 25
    MaxLength = 120
    TabOrder = 2
  end
  object lblFieldCountry: TLabel
    Tag = 10664
    Left = 24
    Top = 148
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Country'
  end
  object edtCountry: TEdit
    Left = 180
    Top = 144
    Width = 300
    Height = 25
    MaxLength = 120
    TabOrder = 3
  end
  object lblFieldEmail: TLabel
    Tag = 10660
    Left = 24
    Top = 180
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'E-Mail'
  end
  object edtEmail: TEdit
    Left = 180
    Top = 176
    Width = 300
    Height = 25
    MaxLength = 120
    TabOrder = 4
  end
  object lblFieldWww: TLabel
    Tag = 10659
    Left = 24
    Top = 212
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Web address'
  end
  object edtWww: TEdit
    Left = 180
    Top = 208
    Width = 300
    Height = 25
    MaxLength = 120
    TabOrder = 5
  end
  object lblFieldLatitude: TLabel
    Tag = 11036
    Left = 24
    Top = 244
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Latitude'
  end
  object edtLatitude: TEdit
    Left = 180
    Top = 240
    Width = 300
    Height = 25
    MaxLength = 20
    TabOrder = 6
  end
  object lblFieldLongitude: TLabel
    Tag = 11037
    Left = 24
    Top = 276
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Longitude'
  end
  object edtLongitude: TEdit
    Left = 180
    Top = 272
    Width = 300
    Height = 25
    MaxLength = 20
    TabOrder = 7
  end
  object lblFieldPostCode: TLabel
    Tag = 11305
    Left = 512
    Top = 52
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Post code'
  end
  object edtPostCode: TEdit
    Left = 668
    Top = 48
    Width = 308
    Height = 25
    MaxLength = 20
    TabOrder = 8
  end
  object lblFieldPhone: TLabel
    Tag = 10661
    Left = 512
    Top = 84
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Phone'
  end
  object edtPhone: TEdit
    Left = 668
    Top = 80
    Width = 308
    Height = 25
    MaxLength = 60
    TabOrder = 9
  end
  object lblFieldFax: TLabel
    Tag = 10662
    Left = 512
    Top = 116
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Fax'
  end
  object edtFax: TEdit
    Left = 668
    Top = 112
    Width = 308
    Height = 25
    MaxLength = 60
    TabOrder = 10
  end
  object lblFieldTaxOffice: TLabel
    Tag = 11022
    Left = 512
    Top = 148
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Tax office'
  end
  object edtTaxOffice: TEdit
    Left = 668
    Top = 144
    Width = 308
    Height = 25
    MaxLength = 60
    TabOrder = 11
  end
  object lblFieldTaxNo: TLabel
    Tag = 11023
    Left = 512
    Top = 180
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Tax number'
  end
  object edtTaxNo: TEdit
    Left = 668
    Top = 176
    Width = 308
    Height = 25
    MaxLength = 20
    TabOrder = 12
  end
  object lblFieldAccountingEmail: TLabel
    Tag = 11028
    Left = 512
    Top = 212
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Accounting e-mail'
  end
  object edtAccountingEmail: TEdit
    Left = 668
    Top = 208
    Width = 308
    Height = 25
    MaxLength = 120
    TabOrder = 13
  end
  object lblFieldEInvoiceEmail: TLabel
    Tag = 12995
    Left = 512
    Top = 244
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'E-Invoice PK-Mail'
  end
  object edtEInvoiceEmail: TEdit
    Left = 668
    Top = 240
    Width = 308
    Height = 25
    MaxLength = 120
    TabOrder = 14
  end
  object lblFieldReservationEmail: TLabel
    Tag = 11033
    Left = 512
    Top = 276
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Reservation e-mail'
  end
  object edtReservationEmail: TEdit
    Left = 668
    Top = 272
    Width = 308
    Height = 25
    MaxLength = 240
    TabOrder = 15
  end
  object lblFieldNotes: TLabel
    Tag = 11035
    Left = 512
    Top = 308
    Width = 150
    Height = 17
    AutoSize = False
    Caption = 'Notes'
  end
  object edtNotes: TEdit
    Left = 668
    Top = 304
    Width = 308
    Height = 25
    MaxLength = 500
    TabOrder = 16
  end
  object grdContacts: TStringGrid
    Left = 24
    Top = 344
    Width = 952
    Height = 248
    DefaultRowHeight = 24
    FixedCols = 1
    FixedRows = 1
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goEditing, goTabs, goThumbTracking]
    RowCount = 2
    ScrollBars = ssVertical
    TabOrder = 17
    ColWidths = (
      210
      220
      220
      140
      136)
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 604
    Width = 1000
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 18
    object btnOk: TButton
      Tag = 10217
      Left = 784
      Top = 14
      Width = 92
      Height = 32
      Caption = 'OK'
      Default = True
      TabOrder = 0
      OnClick = btnOkClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 884
      Top = 14
      Width = 92
      Height = 32
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
