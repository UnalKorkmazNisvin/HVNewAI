inherited frmOperatorEdit: TfrmOperatorEdit
  Caption = 'Operator'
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
        object lblFieldNameEN: TLabel
          Tag = 11865
          Left = 8
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Name (English)'
        end
        object lblFieldNameTR: TLabel
          Tag = 11866
          Left = 270
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Name (Turkish)'
        end
        object edtNameEN: TEdit
          Left = 8
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 1
        end
        object edtNameTR: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 2
        end
        object lblFieldHintEN: TLabel
          Tag = 11145
          Left = 8
          Top = 68
          Width = 112
          Height = 17
          Caption = 'Hint (English)'
        end
        object lblFieldHintTR: TLabel
          Tag = 11146
          Left = 270
          Top = 68
          Width = 112
          Height = 17
          Caption = 'Hint (Turkish)'
        end
        object edtHintEN: TEdit
          Left = 8
          Top = 88
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 3
        end
        object edtHintTR: TEdit
          Left = 270
          Top = 88
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 4
        end
        object lblFieldNameUser: TLabel
          Tag = 15192
          Left = 8
          Top = 124
          Width = 160
          Height = 17
          Caption = 'Name (user language)'
        end
        object lblFieldHintUser: TLabel
          Tag = 15725
          Left = 270
          Top = 124
          Width = 160
          Height = 17
          Caption = 'Hint (user language)'
        end
        object edtNameUser: TEdit
          Left = 8
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 5
        end
        object edtHintUser: TEdit
          Left = 270
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 6
        end
        object lblFieldOperatorCode: TLabel
          Tag = 10615
          Left = 8
          Top = 180
          Width = 32
          Height = 17
          Caption = 'Code'
        end
        object lblFieldCategoryID: TLabel
          Tag = 13213
          Left = 139
          Top = 180
          Width = 104
          Height = 17
          Caption = 'Operator type'
        end
        object lblFieldCountryID: TLabel
          Tag = 10664
          Left = 270
          Top = 180
          Width = 56
          Height = 17
          Caption = 'Country'
        end
        object lblFieldMarketID: TLabel
          Tag = 10549
          Left = 401
          Top = 180
          Width = 48
          Height = 17
          Caption = 'Market'
        end
        object edtOperatorCode: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 14
          TabOrder = 7
        end
        object lkpCategoryID: TButtonedEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 8
        end
        object lkpCountryID: TButtonedEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 9
        end
        object lkpMarketID: TButtonedEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 10
        end
        object lblFieldMainOperatorID: TLabel
          Tag = 22037
          Left = 8
          Top = 236
          Width = 104
          Height = 17
          Caption = 'Main operator'
        end
        object lblFieldInvoicingID: TLabel
          Tag = 12141
          Left = 139
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Invoicing'
        end
        object lblFieldPaymentID: TLabel
          Tag = 12397
          Left = 270
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Payment'
        end
        object lblFieldGroupID: TLabel
          Tag = 10031
          Left = 401
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Group'
        end
        object lkpMainOperatorID: TButtonedEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object lkpInvoicingID: TButtonedEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 12
        end
        object lkpPaymentID: TButtonedEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 13
        end
        object lkpGroupID: TButtonedEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 14
        end
        object lblFieldOperationID: TLabel
          Left = 8
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Operation'
        end
        object lblFieldAccountingID: TLabel
          Tag = 10130
          Left = 139
          Top = 292
          Width = 80
          Height = 17
          Caption = 'Accounting'
        end
        object lblFieldLocationID: TLabel
          Left = 270
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Location'
        end
        object lblFieldOrder: TLabel
          Tag = 12239
          Left = 401
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Order'
        end
        object lkpOperationID: TButtonedEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 15
        end
        object lkpAccountingID: TButtonedEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 16
        end
        object lkpLocationID: TButtonedEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 17
        end
        object spnOrder: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 18
        end
        object lblFieldGiataCode: TLabel
          Tag = 11977
          Left = 8
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Giata code'
        end
        object lblFieldAlterCode: TLabel
          Tag = 19806
          Left = 139
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Alter code'
        end
        object lblFieldGroupCode: TLabel
          Tag = 10857
          Left = 270
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Group code'
        end
        object lblFieldAcctCode: TLabel
          Tag = 10768
          Left = 401
          Top = 348
          Width = 96
          Height = 17
          Caption = 'Account code'
        end
        object edtGiataCode: TEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 19
        end
        object edtAlterCode: TEdit
          Left = 139
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 20
        end
        object edtGroupCode: TEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 21
        end
        object edtAcctCode: TEdit
          Left = 401
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 22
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
          TabOrder = 23
        end
        object chkIsDefault: TCheckBox
          Tag = 10652
          Left = 139
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is default'
          TabOrder = 24
        end
        object chkIsSpecial: TCheckBox
          Tag = 15240
          Left = 270
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is special'
          TabOrder = 25
        end
        object chkIsCommon: TCheckBox
          Tag = 10604
          Left = 401
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Common'
          TabOrder = 26
        end
      end
      object tabDetails: TTabSheet
        Tag = 10182
        Caption = 'Details'
        object lblFieldRateMin: TLabel
          Tag = 11182
          Left = 8
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Min rate'
        end
        object lblFieldRateMax: TLabel
          Tag = 11183
          Left = 139
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Max rate'
        end
        object lblFieldStayMin: TLabel
          Tag = 14207
          Left = 270
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Min stay'
        end
        object lblFieldStayMax: TLabel
          Tag = 14424
          Left = 401
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Max stay'
        end
        object numRateMin: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 27
        end
        object numRateMax: TEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 28
        end
        object spnStayMin: TRzSpinEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 29
        end
        object spnStayMax: TRzSpinEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 30
        end
        object lblFieldDateFrom: TLabel
          Tag = 10747
          Left = 8
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Date from'
        end
        object lblFieldDateTo: TLabel
          Tag = 10748
          Left = 139
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Date to'
        end
        object lblFieldEInvoice: TLabel
          Tag = 22987
          Left = 270
          Top = 68
          Width = 72
          Height = 17
          Caption = 'E-Invoice'
        end
        object lblFieldTruvaID: TLabel
          Tag = 22038
          Left = 401
          Top = 68
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object dtpDateFrom: TDateTimePicker
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 31
        end
        object dtpDateTo: TDateTimePicker
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 32
        end
        object spnEInvoice: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 33
        end
        object spnTruvaID: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 34
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 8
          Top = 124
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 139
          Top = 124
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 270
          Top = 124
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 401
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Icon ID'
        end
        object lkpReferenceID: TButtonedEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 35
        end
        object spnCategory: TRzSpinEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 36
        end
        object spnLevel: TRzSpinEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 37
        end
        object lkpIconID: TButtonedEdit
          Tag = 1135
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 38
        end
        object lblFieldDetails: TLabel
          Tag = 10182
          Left = 8
          Top = 180
          Width = 56
          Height = 17
          Caption = 'Details'
        end
        object edtDetails: TEdit
          Left = 8
          Top = 200
          Width = 512
          Height = 25
          MaxLength = 4000
          Text = '{}'
          TabOrder = 39
        end
        object chkIsUnderMain: TCheckBox
          Tag = 11203
          Left = 8
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Under main'
          TabOrder = 40
        end
        object chkIsVisibleToWeb: TCheckBox
          Tag = 22047
          Left = 139
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Visible to web'
          TabOrder = 41
        end
        object chkIsContracting: TCheckBox
          Tag = 11204
          Left = 270
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Contracting'
          Checked = True
          State = cbChecked
          TabOrder = 42
        end
        object chkIsPermitable: TCheckBox
          Tag = 11205
          Left = 401
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Permitable'
          Checked = True
          State = cbChecked
          TabOrder = 43
        end
        object chkIsBuyingtoMain: TCheckBox
          Left = 8
          Top = 264
          Width = 125
          Height = 20
          Caption = 'Buying to main'
          TabOrder = 44
        end
        object chkIsSellingtoMain: TCheckBox
          Left = 139
          Top = 264
          Width = 125
          Height = 20
          Caption = 'Selling to main'
          TabOrder = 45
        end
        object chkIsOperational: TCheckBox
          Tag = 15205
          Left = 270
          Top = 264
          Width = 125
          Height = 20
          Caption = 'Operational'
          TabOrder = 46
        end
        object chkIsIntegrated: TCheckBox
          Tag = 22046
          Left = 401
          Top = 264
          Width = 125
          Height = 20
          Caption = 'Integrated'
          TabOrder = 47
        end
      end
      object tabContact: TTabSheet
        Tag = 18553
        Caption = 'Communication Details'
      end
      object tabNotes: TTabSheet
        Tag = 11035
        Caption = 'Notes'
      end
    end
  end
end
