inherited frmRoomEdit: TfrmRoomEdit
  Caption = 'Hotel room'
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
          TabOrder = 0
        end
        object edtNameTR: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 1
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
          TabOrder = 2
        end
        object edtHintTR: TEdit
          Left = 270
          Top = 88
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 3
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
          TabOrder = 4
        end
        object edtHintUser: TEdit
          Left = 270
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 4000
          TabOrder = 5
        end
        object lblFieldHotelID: TLabel
          Tag = 10740
          Left = 8
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Hotel'
        end
        object lblFieldRoomCode: TLabel
          Tag = 12085
          Left = 270
          Top = 180
          Width = 72
          Height = 17
          Caption = 'Room code'
        end
        object lblFieldOrder: TLabel
          Tag = 12239
          Left = 401
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Order'
        end
        object lkpHotelID: TButtonedEdit
          Left = 8
          Top = 200
          Width = 250
          Height = 25
          TabOrder = 6
        end
        object edtRoomCode: TEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 7
        end
        object spnOrder: TRzSpinEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 8
        end
        object lblFieldCategoryID: TLabel
          Tag = 11950
          Left = 8
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Room type'
        end
        object lblFieldViewID: TLabel
          Tag = 11951
          Left = 139
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Room view'
        end
        object lblFieldBuildingID: TLabel
          Tag = 11947
          Left = 270
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Building'
        end
        object lblFieldRoomCount: TLabel
          Tag = 11348
          Left = 401
          Top = 236
          Width = 80
          Height = 17
          Caption = 'Room count'
        end
        object lkpCategoryID: TButtonedEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 9
        end
        object lkpViewID: TButtonedEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 10
        end
        object lkpBuildingID: TButtonedEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object spnRoomCount: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 12
        end
        object lblFieldAllotmentID: TLabel
          Tag = 12091
          Left = 8
          Top = 292
          Width = 112
          Height = 17
          Caption = 'Allotment type'
        end
        object lblFieldPricingID: TLabel
          Tag = 12092
          Left = 139
          Top = 292
          Width = 56
          Height = 17
          Caption = 'Pricing'
        end
        object lblFieldDurationID: TLabel
          Tag = 10673
          Left = 270
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Duration'
        end
        object lblFieldChildrenID: TLabel
          Tag = 13313
          Left = 401
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Children'
        end
        object lkpAllotmentID: TButtonedEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 13
        end
        object lkpPricingID: TButtonedEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 14
        end
        object lkpDurationID: TButtonedEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 15
        end
        object lkpChildrenID: TButtonedEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 16
        end
        object lblFieldAlterCode: TLabel
          Tag = 19806
          Left = 8
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Alter code'
        end
        object lblFieldGroupCode: TLabel
          Tag = 10709
          Left = 139
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Group code'
        end
        object lblFieldHotelCode: TLabel
          Tag = 16353
          Left = 270
          Top = 348
          Width = 80
          Height = 17
          Caption = 'Hotel code'
        end
        object lblFieldBaseCode: TLabel
          Tag = 22240
          Left = 401
          Top = 348
          Width = 72
          Height = 17
          Caption = 'Base code'
        end
        object edtAlterCode: TEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 17
        end
        object edtGroupCode: TEdit
          Left = 139
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 18
        end
        object edtHotelCode: TEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 14
          TabOrder = 19
        end
        object edtBaseCode: TEdit
          Left = 401
          Top = 368
          Width = 119
          Height = 25
          MaxLength = 14
          TabOrder = 20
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
          TabOrder = 21
        end
        object chkIsDefault: TCheckBox
          Tag = 10652
          Left = 139
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is default'
          TabOrder = 22
        end
        object chkIsSpecial: TCheckBox
          Tag = 15240
          Left = 270
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Is special'
          TabOrder = 23
        end
        object chkIsCommon: TCheckBox
          Tag = 10604
          Left = 401
          Top = 404
          Width = 125
          Height = 20
          Caption = 'Common'
          TabOrder = 24
        end
        object chkIsBase: TCheckBox
          Tag = 10607
          Left = 8
          Top = 432
          Width = 125
          Height = 20
          Caption = 'Base room'
          TabOrder = 25
        end
      end
      object tabCapacity: TTabSheet
        Tag = 11297
        Caption = 'Capacity'
        object lblFieldAdultMin: TLabel
          Tag = 11129
          Left = 8
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Min adult'
        end
        object lblFieldAdultMax: TLabel
          Tag = 11130
          Left = 139
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Max adult'
        end
        object lblFieldChildMin: TLabel
          Tag = 11132
          Left = 270
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Min child'
        end
        object lblFieldChildMax: TLabel
          Tag = 11133
          Left = 401
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Max child'
        end
        object spnAdultMin: TRzSpinEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 26
        end
        object spnAdultMax: TRzSpinEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 27
        end
        object spnChildMin: TRzSpinEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 28
        end
        object spnChildMax: TRzSpinEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 29
        end
        object lblFieldInfantMin: TLabel
          Tag = 11192
          Left = 8
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Min infant'
        end
        object lblFieldInfantMax: TLabel
          Tag = 11193
          Left = 139
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Max infant'
        end
        object lblFieldStandartBed: TLabel
          Tag = 22247
          Left = 270
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Std bed'
        end
        object lblFieldTotalBed: TLabel
          Tag = 11189
          Left = 401
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Total beds'
        end
        object spnInfantMin: TRzSpinEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 30
        end
        object spnInfantMax: TRzSpinEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 31
        end
        object spnStandartBed: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 32
        end
        object spnTotalBed: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 33
        end
        object lblFieldMinPax: TLabel
          Left = 8
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Min pax'
        end
        object lblFieldMaxPax: TLabel
          Left = 139
          Top = 124
          Width = 56
          Height = 17
          Caption = 'Max pax'
        end
        object lblFieldBedRooms: TLabel
          Tag = 11135
          Left = 270
          Top = 124
          Width = 64
          Height = 17
          Caption = 'Bedrooms'
        end
        object lblFieldInfantSts: TLabel
          Left = 401
          Top = 124
          Width = 104
          Height = 17
          Caption = 'Infant status'
        end
        object spnMinPax: TRzSpinEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 34
        end
        object spnMaxPax: TRzSpinEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 35
        end
        object spnBedRooms: TRzSpinEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 36
        end
        object spnInfantSts: TRzSpinEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 37
        end
        object lblFieldInfantAge: TLabel
          Tag = 10679
          Left = 8
          Top = 180
          Width = 104
          Height = 17
          Caption = 'Age of infant'
        end
        object lblFieldChildAge: TLabel
          Tag = 10678
          Left = 139
          Top = 180
          Width = 96
          Height = 17
          Caption = 'Age of child'
        end
        object lblFieldChildAges: TLabel
          Left = 270
          Top = 180
          Width = 80
          Height = 17
          Caption = 'Child ages'
        end
        object lblFieldForecast: TLabel
          Tag = 11787
          Left = 401
          Top = 180
          Width = 64
          Height = 17
          Caption = 'Forecast'
        end
        object numInfantAge: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 38
        end
        object numChildAge: TEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 39
        end
        object spnChildAges: TRzSpinEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 40
        end
        object spnForecast: TRzSpinEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 41
        end
        object lblFieldAdult: TLabel
          Tag = 12275
          Left = 8
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Adult'
        end
        object lblFieldChild: TLabel
          Tag = 12276
          Left = 139
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Child'
        end
        object lblFieldCalcAdult: TLabel
          Left = 270
          Top = 236
          Width = 80
          Height = 17
          Caption = 'Calc adult'
        end
        object lblFieldCalcChild: TLabel
          Left = 401
          Top = 236
          Width = 80
          Height = 17
          Caption = 'Calc child'
        end
        object spnAdult: TRzSpinEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 42
        end
        object spnChild: TRzSpinEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 43
        end
        object spnCalcAdult: TRzSpinEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 44
        end
        object spnCalcChild: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 45
        end
        object lblFieldRoomMin: TLabel
          Tag = 12467
          Left = 8
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Min rooms'
        end
        object lblFieldRoomMax: TLabel
          Tag = 12466
          Left = 139
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Max rooms'
        end
        object lblFieldOneMale: TLabel
          Left = 270
          Top = 292
          Width = 64
          Height = 17
          Caption = 'One male'
        end
        object lblFieldTwoMale: TLabel
          Left = 401
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Two male'
        end
        object spnRoomMin: TRzSpinEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 46
        end
        object spnRoomMax: TRzSpinEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 47
        end
        object spnOneMale: TRzSpinEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 48
        end
        object spnTwoMale: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          TabOrder = 49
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
        object lblFieldGiataCode: TLabel
          Tag = 11977
          Left = 270
          Top = 12
          Width = 80
          Height = 17
          Caption = 'Giata code'
        end
        object lblFieldBaseValues: TLabel
          Left = 401
          Top = 12
          Width = 88
          Height = 17
          Caption = 'Base values'
        end
        object numRateMin: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 50
        end
        object numRateMax: TEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 51
        end
        object edtGiataCode: TEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 14
          TabOrder = 52
        end
        object edtBaseValues: TEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 53
        end
        object lblFieldSellingID: TLabel
          Tag = 12108
          Left = 8
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Selling'
        end
        object lblFieldBaseID: TLabel
          Tag = 10607
          Left = 139
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Base room'
        end
        object lblFieldGroupID: TLabel
          Tag = 10031
          Left = 270
          Top = 68
          Width = 40
          Height = 17
          Caption = 'Group'
        end
        object lblFieldCommonID: TLabel
          Tag = 10604
          Left = 401
          Top = 68
          Width = 48
          Height = 17
          Caption = 'Common'
        end
        object spnSellingID: TRzSpinEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 54
        end
        object spnBaseID: TRzSpinEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 55
        end
        object spnGroupID: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 56
        end
        object spnCommonID: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 57
        end
        object lblFieldTruvaID: TLabel
          Tag = 23720
          Left = 8
          Top = 124
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 139
          Top = 124
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 270
          Top = 124
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 401
          Top = 124
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object spnTruvaID: TRzSpinEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 58
        end
        object spnReferenceID: TRzSpinEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 59
        end
        object spnCategory: TRzSpinEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 60
        end
        object spnLevel: TRzSpinEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 61
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 8
          Top = 180
          Width = 56
          Height = 17
          Caption = 'Icon ID'
        end
        object lblFieldNotes: TLabel
          Tag = 10243
          Left = 139
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Notes'
        end
        object lkpIconID: TButtonedEdit
          Tag = 774
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 62
        end
        object edtNotes: TEdit
          Left = 139
          Top = 200
          Width = 250
          Height = 25
          MaxLength = 200
          TabOrder = 63
        end
        object lblFieldDetails: TLabel
          Tag = 10182
          Left = 8
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Details'
        end
        object txtDetails: TMemo
          Left = 8
          Top = 256
          Width = 512
          Height = 81
          ScrollBars = ssVertical
          TabOrder = 64
        end
        object lblFieldFeatures: TLabel
          Tag = 22243
          Left = 8
          Top = 348
          Width = 64
          Height = 17
          Caption = 'Features'
        end
        object edtFeatures: TEdit
          Left = 8
          Top = 368
          Width = 512
          Height = 25
          MaxLength = 4000
          Text = '{}'
          TabOrder = 65
        end
        object lblFieldMappings: TLabel
          Left = 8
          Top = 404
          Width = 64
          Height = 17
          Caption = 'Mappings'
        end
        object edtMappings: TEdit
          Left = 8
          Top = 424
          Width = 512
          Height = 25
          MaxLength = 8000
          TabOrder = 66
        end
      end
      object tabPaxes: TTabSheet
        Tag = 22505
        Caption = 'Room Combinations'
        object lblFieldPaxes: TLabel
          Tag = 22505
          Left = 8
          Top = 12
          Width = 136
          Height = 17
          Caption = 'Room Combinations'
        end
        object grdPaxes: TDrawGrid
          Left = 8
          Top = 32
          Width = 512
          Height = 417
          ColCount = 8
          DefaultRowHeight = 28
          DefaultDrawing = False
          FixedCols = 0
          Options = [goHorzLine, goRowSelect, goThumbTracking]
          RowCount = 2
          ScrollBars = ssVertical
          TabOrder = 67
        end
      end
    end
  end
end
