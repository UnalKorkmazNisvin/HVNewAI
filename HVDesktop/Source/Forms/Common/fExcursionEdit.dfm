inherited frmExcursionEdit: TfrmExcursionEdit
  Caption = 'Excursion'
  ClientHeight = 760
  ExplicitHeight = 799
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 700
    ExplicitTop = 700
  end
  inherited pnlContent: TPanel
    Height = 584
    ExplicitHeight = 584
    object pgcMain: TPageControl
      Left = 8
      Top = 8
      Width = 544
      Height = 568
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
        object lblFieldExcursionCode: TLabel
          Tag = 10615
          Left = 8
          Top = 180
          Width = 32
          Height = 17
          Caption = 'Code'
        end
        object lblFieldCategoryID: TLabel
          Tag = 10398
          Left = 139
          Top = 180
          Width = 96
          Height = 17
          Caption = 'Product type'
        end
        object lblFieldClassID: TLabel
          Tag = 10916
          Left = 270
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Class'
        end
        object lblFieldGroupID: TLabel
          Tag = 10031
          Left = 401
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Group'
        end
        object edtExcursionCode: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 10
          TabOrder = 7
        end
        object lkpCategoryID: TButtonedEdit
          Tag = 10402
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 8
        end
        object lkpClassID: TButtonedEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 9
        end
        object lkpGroupID: TButtonedEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 10
        end
        object lblFieldRegionFromID: TLabel
          Tag = 15880
          Left = 8
          Top = 236
          Width = 88
          Height = 17
          Caption = 'Region from'
        end
        object lblFieldRegionToID: TLabel
          Tag = 15882
          Left = 139
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Region to'
        end
        object lblFieldRegionID: TLabel
          Tag = 10538
          Left = 270
          Top = 236
          Width = 48
          Height = 17
          Caption = 'Region'
        end
        object lblFieldBranchID: TLabel
          Tag = 10653
          Left = 401
          Top = 236
          Width = 104
          Height = 17
          Caption = 'Branch office'
        end
        object lkpRegionFromID: TButtonedEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object lkpRegionToID: TButtonedEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 12
        end
        object lkpRegionID: TButtonedEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 13
        end
        object lkpBranchID: TButtonedEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 14
        end
        object lblFieldInvoicingID: TLabel
          Tag = 12202
          Left = 8
          Top = 292
          Width = 119
          Height = 17
          Caption = 'Invoicing company'
        end
        object lblFieldPaymentID: TLabel
          Tag = 13913
          Left = 139
          Top = 292
          Width = 96
          Height = 17
          Caption = 'Payment type'
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 270
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object lblFieldOrder: TLabel
          Tag = 12239
          Left = 401
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Order'
        end
        object lkpInvoicingID: TButtonedEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 15
        end
        object lkpPaymentID: TButtonedEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 16
        end
        object lkpReferenceID: TButtonedEdit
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
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 401
          Top = 348
          Width = 56
          Height = 17
          Caption = 'Icon ID'
        end
        object edtGiataCode: TEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 10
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
        object lkpIconID: TButtonedEdit
          Tag = 401
          Left = 401
          Top = 368
          Width = 119
          Height = 25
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
        object chkIsOperational: TCheckBox
          Tag = 15205
          Left = 8
          Top = 432
          Width = 125
          Height = 20
          Caption = 'Operational'
          TabOrder = 27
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
          Tag = 12056
          Left = 270
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Min stay'
        end
        object lblFieldStayMax: TLabel
          Tag = 12694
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
          TabOrder = 28
        end
        object numRateMax: TEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 29
        end
        object spnStayMin: TRzSpinEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 30
        end
        object spnStayMax: TRzSpinEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 31
        end
        object lblFieldTotalRooms: TLabel
          Tag = 12698
          Left = 8
          Top = 68
          Width = 88
          Height = 17
          Caption = 'Total rooms'
        end
        object lblFieldTotalDays: TLabel
          Tag = 22451
          Left = 139
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Total days'
        end
        object lblFieldTotalHours: TLabel
          Tag = 13475
          Left = 270
          Top = 68
          Width = 88
          Height = 17
          Caption = 'Total hours'
        end
        object lblFieldTotalKilometer: TLabel
          Tag = 13668
          Left = 401
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Total kilometer'
        end
        object spnTotalRooms: TRzSpinEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 32
        end
        object spnTotalDays: TRzSpinEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 33
        end
        object spnTotalHours: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 34
        end
        object spnTotalKilometer: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 35
        end
        object lblFieldDateFrom: TLabel
          Tag = 10747
          Left = 8
          Top = 124
          Width = 72
          Height = 17
          Caption = 'Date from'
        end
        object lblFieldDateTo: TLabel
          Tag = 10748
          Left = 139
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Date to'
        end
        object lblFieldDateResigned: TLabel
          Tag = 13662
          Left = 270
          Top = 124
          Width = 104
          Height = 17
          Caption = 'Date resigned'
        end
        object lblFieldTruvaID: TLabel
          Tag = 22038
          Left = 401
          Top = 124
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object dtpDateFrom: TDateTimePicker
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 36
        end
        object dtpDateTo: TDateTimePicker
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 37
        end
        object dtpDateResigned: TDateTimePicker
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 38
        end
        object spnTruvaID: TRzSpinEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 39
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 8
          Top = 180
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 139
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object spnCategory: TRzSpinEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 40
        end
        object spnLevel: TRzSpinEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 41
        end
        object edtDetails: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 42
          Visible = False
        end
      end
      object tabScope: TTabSheet
        Caption = 'Regions and operators'
        object lblFieldRegions: TLabel
          Tag = 15715
          Left = 8
          Top = 12
          Width = 56
          Height = 17
          Caption = 'Regions'
        end
        object lblFieldOperators: TLabel
          Tag = 15378
          Left = 270
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Operators'
        end
        object clbRegions: TCheckListBox
          Left = 8
          Top = 32
          Width = 250
          Height = 249
          TabOrder = 43
        end
        object clbOperators: TCheckListBox
          Left = 270
          Top = 32
          Width = 250
          Height = 249
          TabOrder = 44
        end
        object lblFieldDetailsText: TLabel
          Tag = 10182
          Left = 8
          Top = 292
          Width = 56
          Height = 17
          Caption = 'Details'
        end
        object lblFieldDetailsOther: TLabel
          Tag = 21948
          Left = 270
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Other'
        end
        object memDetailsText: TMemo
          Left = 8
          Top = 312
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 45
        end
        object memDetailsOther: TMemo
          Left = 270
          Top = 312
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 46
        end
      end
      object tabNotes: TTabSheet
        Tag = 15035
        Caption = 'Notes'
        object lblFieldGeneral: TLabel
          Tag = 21943
          Left = 8
          Top = 12
          Width = 56
          Height = 17
          Caption = 'General'
        end
        object lblFieldOperation: TLabel
          Tag = 21946
          Left = 270
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Operation'
        end
        object memGeneral: TMemo
          Left = 8
          Top = 32
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 47
        end
        object memOperation: TMemo
          Left = 270
          Top = 32
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 48
        end
        object lblFieldAccounting: TLabel
          Tag = 21947
          Left = 8
          Top = 124
          Width = 80
          Height = 17
          Caption = 'Accounting'
        end
        object lblFieldHotel: TLabel
          Tag = 10097
          Left = 270
          Top = 124
          Width = 40
          Height = 17
          Caption = 'Hotel'
        end
        object memAccounting: TMemo
          Left = 8
          Top = 144
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 49
        end
        object memHotel: TMemo
          Left = 270
          Top = 144
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 50
        end
        object lblFieldInternal: TLabel
          Tag = 22327
          Left = 8
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Internal'
        end
        object lblFieldOther: TLabel
          Tag = 21948
          Left = 270
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Other'
        end
        object memInternal: TMemo
          Left = 8
          Top = 256
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 51
        end
        object memOther: TMemo
          Left = 270
          Top = 256
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 52
        end
        object cbxDay1: TCheckBox
          Tag = 13018
          Left = 8
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Monday'
          TabOrder = 53
        end
        object cbxDay2: TCheckBox
          Tag = 13019
          Left = 139
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Tuesday'
          TabOrder = 54
        end
        object cbxDay3: TCheckBox
          Tag = 13020
          Left = 270
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Wednesday'
          TabOrder = 55
        end
        object cbxDay4: TCheckBox
          Tag = 13021
          Left = 401
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Thursday'
          TabOrder = 56
        end
        object cbxDay5: TCheckBox
          Tag = 13022
          Left = 8
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Friday'
          TabOrder = 57
        end
        object cbxDay6: TCheckBox
          Tag = 13023
          Left = 139
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Saturday'
          TabOrder = 58
        end
        object cbxDay7: TCheckBox
          Tag = 13024
          Left = 270
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Sunday'
          TabOrder = 59
        end
      end
    end
  end
end
