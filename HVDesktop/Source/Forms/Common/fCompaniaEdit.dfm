inherited frmCompaniaEdit: TfrmCompaniaEdit
  Caption = 'Compania'
  ClientHeight = 826
  ExplicitHeight = 865
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 766
    ExplicitTop = 766
  end
  inherited pnlContent: TPanel
    Height = 650
    ExplicitHeight = 650
    object pgcMain: TPageControl
      Left = 8
      Top = 8
      Width = 544
      Height = 634
      ActivePage = tabGeneral
      TabOrder = 0
      object tabGeneral: TTabSheet
        Tag = 10396
        Caption = 'General'
        object edtCommons: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 0
          Visible = False
        end
        object lblFieldCompanyName: TLabel
          Tag = 10647
          Left = 8
          Top = 12
          Width = 96
          Height = 17
          Caption = 'Company name'
        end
        object lblFieldOfficialName: TLabel
          Tag = 10649
          Left = 270
          Top = 12
          Width = 104
          Height = 17
          Caption = 'Official name'
        end
        object edtCompanyName: TEdit
          Left = 8
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 80
          TabOrder = 1
        end
        object edtOfficialName: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 120
          TabOrder = 2
        end
        object lblFieldCompanyCode: TLabel
          Tag = 10615
          Left = 8
          Top = 68
          Width = 32
          Height = 17
          Caption = 'Code'
        end
        object lblFieldMainID: TLabel
          Tag = 10590
          Left = 139
          Top = 68
          Width = 96
          Height = 17
          Caption = 'Main company'
        end
        object lblFieldCountryID: TLabel
          Tag = 10664
          Left = 270
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Country'
        end
        object lblFieldOperationID: TLabel
          Left = 401
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Operation'
        end
        object edtCompanyCode: TEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 10
          TabOrder = 3
        end
        object lkpMainID: TButtonedEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 4
        end
        object lkpCountryID: TButtonedEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 5
        end
        object lkpOperationID: TButtonedEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 6
        end
        object lblFieldDeliveryAddress: TLabel
          Tag = 17164
          Left = 8
          Top = 124
          Width = 128
          Height = 17
          Caption = 'Delivery address'
        end
        object lblFieldRegistrationID: TLabel
          Left = 270
          Top = 124
          Width = 119
          Height = 17
          Caption = 'Registration ID'
        end
        object lblFieldLogoID: TLabel
          Left = 401
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Logo ID'
        end
        object edtDeliveryAddress: TEdit
          Left = 8
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 300
          TabOrder = 7
        end
        object edtRegistrationID: TEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 30
          TabOrder = 8
        end
        object edtLogoID: TEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 30
          TabOrder = 9
        end
        object lblFieldPaymentMethod: TLabel
          Tag = 12209
          Left = 8
          Top = 180
          Width = 112
          Height = 17
          Caption = 'Payment method'
        end
        object lblFieldPaymentDayType: TLabel
          Tag = 13921
          Left = 139
          Top = 180
          Width = 119
          Height = 17
          Caption = 'Payment day type'
        end
        object lblFieldPaymentDay: TLabel
          Tag = 10778
          Left = 270
          Top = 180
          Width = 88
          Height = 17
          Caption = 'Payment day'
        end
        object lblFieldPaymentCurrency: TLabel
          Tag = 17324
          Left = 401
          Top = 180
          Width = 119
          Height = 17
          Caption = 'Payment currency'
        end
        object lkpPaymentMethod: TButtonedEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 10
        end
        object lkpPaymentDayType: TButtonedEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object spnPaymentDay: TRzSpinEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 12
        end
        object spnPaymentCurrency: TRzSpinEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 13
        end
        object lblFieldDateFrom: TLabel
          Tag = 10747
          Left = 8
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Date from'
        end
        object lblFieldDateTo: TLabel
          Tag = 10748
          Left = 139
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Date to'
        end
        object lblFieldPoints: TLabel
          Tag = 19140
          Left = 270
          Top = 236
          Width = 48
          Height = 17
          Caption = 'Points'
        end
        object lblFieldTruvaID: TLabel
          Tag = 22038
          Left = 401
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object dtpDateFrom: TDateTimePicker
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 14
        end
        object dtpDateTo: TDateTimePicker
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 15
        end
        object spnPoints: TRzSpinEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 16
        end
        object spnTruvaID: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 17
        end
        object lblFieldNextID: TLabel
          Tag = 16819
          Left = 8
          Top = 292
          Width = 96
          Height = 17
          Caption = 'Next company'
        end
        object lblFieldPreviousID: TLabel
          Tag = 17724
          Left = 139
          Top = 292
          Width = 119
          Height = 17
          Caption = 'Previous company'
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 270
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 401
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lkpNextID: TButtonedEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 18
        end
        object lkpPreviousID: TButtonedEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 19
        end
        object lkpReferenceID: TButtonedEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 20
        end
        object spnCategory: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 21
        end
        object lblFieldGroupCode: TLabel
          Tag = 10857
          Left = 8
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Group code'
        end
        object lblFieldAlterCode: TLabel
          Tag = 19806
          Left = 139
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Alter code'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 270
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 401
          Top = 348
          Width = 56
          Height = 17
          Caption = 'Icon ID'
        end
        object edtGroupCode: TEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 22
        end
        object edtAlterCode: TEdit
          Left = 139
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 23
        end
        object spnLevel: TRzSpinEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 24
        end
        object lkpIconID: TButtonedEdit
          Tag = 1136
          Left = 401
          Top = 368
          Width = 119
          Height = 25
          TabOrder = 25
        end
        object chkStatus: TCheckBox
          Tag = 10306
          Left = 8
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Status'
          Checked = True
          State = cbChecked
          TabOrder = 26
        end
        object chkIsDefault: TCheckBox
          Tag = 10652
          Left = 139
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is default'
          TabOrder = 27
        end
        object chkIsSpecial: TCheckBox
          Tag = 15240
          Left = 270
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is special'
          TabOrder = 28
        end
        object chkIsPermitable: TCheckBox
          Tag = 11205
          Left = 401
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Permitable'
          Checked = True
          State = cbChecked
          TabOrder = 29
        end
        object chkIsBlacklist: TCheckBox
          Tag = 11983
          Left = 8
          Top = 432
          Width = 125
          Height = 20
          Caption = 'Black list'
          TabOrder = 30
        end
      end
      object tabAccounting: TTabSheet
        Tag = 17392
        Caption = 'Accounting'
        object lblFieldLocalCurrency: TLabel
          Tag = 16260
          Left = 8
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Local currency'
        end
        object lblFieldFirstCurrency: TLabel
          Left = 139
          Top = 12
          Width = 112
          Height = 17
          Caption = 'First currency'
        end
        object lblFieldSecondCurrency: TLabel
          Left = 270
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Second currency'
        end
        object lblFieldThirdCurrency: TLabel
          Left = 401
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Third currency'
        end
        object lkpLocalCurrency: TButtonedEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 31
        end
        object lkpFirstCurrency: TButtonedEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 32
        end
        object lkpSecondCurrency: TButtonedEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 33
        end
        object lkpThirdCurrency: TButtonedEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 34
        end
        object lblFieldCurrencyRateBank: TLabel
          Left = 8
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Currency rate bank'
        end
        object lblFieldCurrencyRateType: TLabel
          Tag = 18413
          Left = 139
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Currency rate type'
        end
        object lblFieldReceiptFormat: TLabel
          Tag = 13113
          Left = 270
          Top = 68
          Width = 112
          Height = 17
          Caption = 'Receipt format'
        end
        object lblFieldReceiptOrdering: TLabel
          Tag = 17011
          Left = 401
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Receipt ordering'
        end
        object lkpCurrencyRateBank: TButtonedEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 35
        end
        object lkpCurrencyRateType: TButtonedEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 36
        end
        object lkpReceiptFormat: TButtonedEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 37
        end
        object lkpReceiptOrdering: TButtonedEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 38
        end
        object lblFieldDateControlMethod: TLabel
          Left = 8
          Top = 124
          Width = 119
          Height = 17
          Caption = 'Date control method'
        end
        object lblFieldAccountCash: TLabel
          Left = 139
          Top = 124
          Width = 96
          Height = 17
          Caption = 'Cash account'
        end
        object lblFieldAccountVat: TLabel
          Left = 270
          Top = 124
          Width = 88
          Height = 17
          Caption = 'VAT account'
        end
        object lblFieldAccountCalculatedVat: TLabel
          Left = 401
          Top = 124
          Width = 119
          Height = 17
          Caption = 'Calculated VAT account'
        end
        object lkpDateControlMethod: TButtonedEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 39
        end
        object edtAccountCash: TEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 40
        end
        object edtAccountVat: TEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 41
        end
        object edtAccountCalculatedVat: TEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 42
        end
        object lblFieldAccountsFormat: TLabel
          Left = 8
          Top = 180
          Width = 119
          Height = 17
          Caption = 'Accounts format'
        end
        object lblFieldAccountsSeparator: TLabel
          Left = 139
          Top = 180
          Width = 119
          Height = 17
          Caption = 'Accounts separator'
        end
        object lblFieldAccountsCheck: TLabel
          Left = 270
          Top = 180
          Width = 112
          Height = 17
          Caption = 'Accounts check'
        end
        object edtAccountsFormat: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 43
        end
        object edtAccountsSeparator: TEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 44
        end
        object edtAccountsCheck: TEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 45
        end
        object lblFieldWarningLine: TLabel
          Left = 8
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Warning line'
        end
        object lblFieldWarningReceipt: TLabel
          Left = 139
          Top = 236
          Width = 119
          Height = 17
          Caption = 'Warning receipt'
        end
        object lblFieldDateApproved: TLabel
          Left = 270
          Top = 236
          Width = 104
          Height = 17
          Caption = 'Date approved'
        end
        object lblFieldDateChecked: TLabel
          Left = 401
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Date checked'
        end
        object numWarningLine: TEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 46
        end
        object numWarningReceipt: TEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 47
        end
        object dtpDateApproved: TDateTimePicker
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 48
        end
        object dtpDateChecked: TDateTimePicker
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 49
        end
        object lblFieldDateEBook: TLabel
          Left = 8
          Top = 292
          Width = 88
          Height = 17
          Caption = 'E-Book date'
        end
        object dtpDateEBook: TDateTimePicker
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 50
        end
        object chkIsEInvoice: TCheckBox
          Tag = 22987
          Left = 8
          Top = 348
          Width = 125
          Height = 20
          Caption = 'E-Invoice'
          TabOrder = 51
        end
        object chkIsReceiptCheck: TCheckBox
          Left = 139
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Receipt check'
          TabOrder = 52
        end
        object chkIsReceiptNumbering: TCheckBox
          Left = 270
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Receipt numbering'
          TabOrder = 53
        end
        object chkIsReceiptA4Size: TCheckBox
          Left = 401
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Receipt A4 size'
          TabOrder = 54
        end
        object chkIsCashAccountUse: TCheckBox
          Left = 8
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Cash account use'
          TabOrder = 55
        end
        object chkIsCashReceipt: TCheckBox
          Left = 139
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Cash receipt'
          TabOrder = 56
        end
        object chkIsCashAccountSelection: TCheckBox
          Left = 270
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Cash account selection'
          TabOrder = 57
        end
        object chkIsDateAproved: TCheckBox
          Left = 8
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Date approved'
          TabOrder = 58
        end
        object chkIsEBookAproved: TCheckBox
          Left = 139
          Top = 404
          Width = 125
          Height = 20
          Caption = 'E-Book approved'
          TabOrder = 59
        end
      end
      object tabContact: TTabSheet
        Tag = 18553
        Caption = 'Communication Details'
      end
    end
  end
end
