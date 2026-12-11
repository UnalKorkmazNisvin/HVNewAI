inherited frmCompanyEdit: TfrmCompanyEdit
  Caption = 'Company'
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
        object lblFieldCategoryID: TLabel
          Tag = 12208
          Left = 139
          Top = 68
          Width = 96
          Height = 17
          Caption = 'Company role'
        end
        object lblFieldMainID: TLabel
          Tag = 10590
          Left = 270
          Top = 68
          Width = 96
          Height = 17
          Caption = 'Main company'
        end
        object lblFieldCountryID: TLabel
          Tag = 10664
          Left = 401
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Country'
        end
        object edtCompanyCode: TEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 10
          TabOrder = 3
        end
        object lkpCategoryID: TButtonedEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 4
        end
        object lkpMainID: TButtonedEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 5
        end
        object lkpCountryID: TButtonedEdit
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
        object lblFieldEInvoice: TLabel
          Tag = 22987
          Left = 270
          Top = 124
          Width = 72
          Height = 17
          Caption = 'E-Invoice'
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 401
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Icon ID'
        end
        object edtDeliveryAddress: TEdit
          Left = 8
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 300
          TabOrder = 7
        end
        object spnEInvoice: TRzSpinEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 8
        end
        object lkpIconID: TButtonedEdit
          Tag = 1136
          Left = 401
          Top = 144
          Width = 119
          Height = 25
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
        object lblFieldCreditLimit: TLabel
          Tag = 12635
          Left = 8
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Credit limit'
        end
        object lblFieldOpenedDate: TLabel
          Tag = 12665
          Left = 139
          Top = 236
          Width = 88
          Height = 17
          Caption = 'Opened date'
        end
        object lblFieldClosedDate: TLabel
          Tag = 19017
          Left = 270
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Closing date'
        end
        object lblFieldPoints: TLabel
          Tag = 19140
          Left = 401
          Top = 236
          Width = 48
          Height = 17
          Caption = 'Points'
        end
        object numCreditLimit: TEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 14
        end
        object dtpOpenedDate: TDateTimePicker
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
        object dtpClosedDate: TDateTimePicker
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 16
        end
        object spnPoints: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 17
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 8
          Top = 292
          Width = 96
          Height = 17
          Caption = 'Reference ID'
        end
        object lblFieldNextID: TLabel
          Tag = 16819
          Left = 139
          Top = 292
          Width = 96
          Height = 17
          Caption = 'Next company'
        end
        object lblFieldPreviousID: TLabel
          Tag = 17724
          Left = 270
          Top = 292
          Width = 119
          Height = 17
          Caption = 'Previous company'
        end
        object lblFieldTruvaID: TLabel
          Tag = 22038
          Left = 401
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object spnReferenceID: TRzSpinEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 18
        end
        object spnNextID: TRzSpinEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 19
        end
        object spnPreviousID: TRzSpinEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 20
        end
        object spnTruvaID: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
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
          Width = 119
          Height = 17
          Caption = 'Alternative code'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 270
          Top = 348
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 401
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Level'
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
        object spnCategory: TRzSpinEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 24
        end
        object spnLevel: TRzSpinEdit
          Left = 401
          Top = 368
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 25
        end
        object lblFieldComments: TLabel
          Tag = 12537
          Left = 8
          Top = 404
          Width = 64
          Height = 17
          Caption = 'Comments'
        end
        object edtComments: TEdit
          Left = 8
          Top = 424
          Width = 512
          Height = 25
          MaxLength = 4000
          TabOrder = 26
        end
        object chkStatus: TCheckBox
          Tag = 10306
          Left = 8
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Status'
          Checked = True
          State = cbChecked
          TabOrder = 27
        end
        object chkIsCompany: TCheckBox
          Tag = 11870
          Left = 139
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Company'
          TabOrder = 28
        end
        object chkIsAccounting: TCheckBox
          Tag = 17392
          Left = 270
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Accounting'
          TabOrder = 29
        end
        object chkIsOperational: TCheckBox
          Tag = 15205
          Left = 401
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Operational'
          TabOrder = 30
        end
        object chkIsPermitable: TCheckBox
          Tag = 11205
          Left = 8
          Top = 488
          Width = 125
          Height = 20
          Caption = 'Permitable'
          TabOrder = 31
        end
        object chkIsBlacklist: TCheckBox
          Tag = 11983
          Left = 139
          Top = 488
          Width = 125
          Height = 20
          Caption = 'Black list'
          TabOrder = 32
        end
        object chkIsDefault: TCheckBox
          Tag = 10652
          Left = 270
          Top = 488
          Width = 125
          Height = 20
          Caption = 'Is default'
          TabOrder = 33
        end
        object chkIsSpecial: TCheckBox
          Tag = 15240
          Left = 401
          Top = 488
          Width = 125
          Height = 20
          Caption = 'Is special'
          TabOrder = 34
        end
      end
      object tabContact: TTabSheet
        Tag = 18553
        Caption = 'Communication Details'
      end
    end
  end
end
