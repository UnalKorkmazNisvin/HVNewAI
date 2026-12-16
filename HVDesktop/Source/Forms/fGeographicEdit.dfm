inherited frmGeographicEdit: TfrmGeographicEdit
  Tag = 11201
  Caption = 'Geographic definition'
  ClientHeight = 904
  ExplicitHeight = 943
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 844
    ExplicitTop = 844
  end
  inherited pnlContent: TPanel
    Height = 728
    ExplicitHeight = 728
    object lblFieldNameEN: TLabel
      Tag = 11865
      Left = 24
      Top = 12
      Width = 98
      Height = 17
      Caption = 'Name (English)'
    end
    object lblFieldNameTR: TLabel
      Tag = 11866
      Left = 286
      Top = 12
      Width = 98
      Height = 17
      Caption = 'Name (Turkish)'
    end
    object edtNameEN: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 0
    end
    object edtNameTR: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 1
    end
    object lblFieldHintEN: TLabel
      Tag = 11145
      Left = 24
      Top = 68
      Width = 98
      Height = 17
      Caption = 'Hint (English)'
    end
    object lblFieldHintTR: TLabel
      Tag = 11146
      Left = 286
      Top = 68
      Width = 98
      Height = 17
      Caption = 'Hint (Turkish)'
    end
    object edtHintEN: TEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 2
    end
    object edtHintTR: TEdit
      Left = 286
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 3
    end
    object lblFieldNameUser: TLabel
      Tag = 15192
      Left = 24
      Top = 124
      Width = 140
      Height = 17
      Caption = 'Name (user language)'
    end
    object lblFieldHintUser: TLabel
      Tag = 15725
      Left = 286
      Top = 124
      Width = 140
      Height = 17
      Caption = 'Hint (user language)'
    end
    object edtNameUser: TEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 4
    end
    object edtHintUser: TEdit
      Left = 286
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 5
    end
    object lblFieldGeographicType: TLabel
      Tag = 10783
      Left = 24
      Top = 180
      Width = 28
      Height = 17
      Caption = 'Type'
    end
    object lblFieldGeographicCode: TLabel
      Tag = 10615
      Left = 155
      Top = 180
      Width = 28
      Height = 17
      Caption = 'Code'
    end
    object lblFieldUpperID: TLabel
      Tag = 12152
      Left = 286
      Top = 180
      Width = 56
      Height = 17
      Caption = 'Upper ID'
    end
    object lblFieldReferID: TLabel
      Tag = 11449
      Left = 417
      Top = 180
      Width = 56
      Height = 17
      Caption = 'Refer ID'
    end
    object spnGeographicType: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 6
    end
    object edtGeographicCode: TEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 10
      TabOrder = 7
    end
    object lkpUpperID: TButtonedEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 8
    end
    object lkpReferID: TButtonedEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object lblFieldAlterID: TLabel
      Tag = 10580
      Left = 24
      Top = 236
      Width = 98
      Height = 17
      Caption = 'Alternative ID'
    end
    object lblFieldIsoAlpha2Code: TLabel
      Tag = 10687
      Left = 155
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO alpha-2'
    end
    object lblFieldIsoAlpha3Code: TLabel
      Tag = 10688
      Left = 286
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO alpha-3'
    end
    object lblFieldIsoNumericCode: TLabel
      Tag = 22141
      Left = 417
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO numeric'
    end
    object lkpAlterID: TButtonedEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 10
    end
    object edtIsoAlpha2Code: TEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 3
      TabOrder = 11
    end
    object edtIsoAlpha3Code: TEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 3
      TabOrder = 12
    end
    object spnIsoNumericCode: TRzSpinEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 13
    end
    object lblFieldTruvaID: TLabel
      Tag = 22038
      Left = 24
      Top = 292
      Width = 56
      Height = 17
      Caption = 'Truva ID'
    end
    object lblFieldReferenceID: TLabel
      Tag = 10906
      Left = 155
      Top = 292
      Width = 84
      Height = 17
      Caption = 'Reference ID'
    end
    object lblFieldReferenceCode: TLabel
      Tag = 12212
      Left = 286
      Top = 292
      Width = 98
      Height = 17
      Caption = 'Reference code'
    end
    object lblFieldGroupCode: TLabel
      Tag = 10857
      Left = 417
      Top = 292
      Width = 70
      Height = 17
      Caption = 'Group code'
    end
    object spnTruvaID: TRzSpinEdit
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 14
    end
    object lkpReferenceID: TButtonedEdit
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 15
    end
    object edtReferenceCode: TEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 16
    end
    object edtGroupCode: TEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 17
    end
    object lblFieldAlterCode: TLabel
      Tag = 19806
      Left = 24
      Top = 348
      Width = 112
      Height = 17
      Caption = 'Alternative code'
    end
    object lblFieldLatitude: TLabel
      Tag = 11036
      Left = 155
      Top = 348
      Width = 56
      Height = 17
      Caption = 'Latitude'
    end
    object lblFieldLongitude: TLabel
      Tag = 11037
      Left = 286
      Top = 348
      Width = 63
      Height = 17
      Caption = 'Longitude'
    end
    object lblFieldLatestRecordedPopulation: TLabel
      Tag = 15849
      Left = 417
      Top = 348
      Width = 70
      Height = 17
      Caption = 'Population'
    end
    object edtAlterCode: TEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 18
    end
    object numLatitude: TEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 19
    end
    object numLongitude: TEdit
      Left = 286
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 20
    end
    object numLatestRecordedPopulation: TEdit
      Left = 417
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 21
    end
    object lblFieldDistanceToCityCenter: TLabel
      Tag = 11280
      Left = 24
      Top = 404
      Width = 84
      Height = 17
      Caption = 'Km to center'
    end
    object lblFieldDistanceToAirport: TLabel
      Tag = 11279
      Left = 155
      Top = 404
      Width = 91
      Height = 17
      Caption = 'Km to airport'
    end
    object lblFieldMinutesToCityCenter: TLabel
      Tag = 12666
      Left = 286
      Top = 404
      Width = 91
      Height = 17
      Caption = 'Min to center'
    end
    object lblFieldMinutesToAirport: TLabel
      Tag = 11504
      Left = 417
      Top = 404
      Width = 98
      Height = 17
      Caption = 'Min to airport'
    end
    object spnDistanceToCityCenter: TRzSpinEdit
      Left = 24
      Top = 424
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 22
    end
    object spnDistanceToAirport: TRzSpinEdit
      Left = 155
      Top = 424
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 23
    end
    object spnMinutesToCityCenter: TRzSpinEdit
      Left = 286
      Top = 424
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 24
    end
    object spnMinutesToAirport: TRzSpinEdit
      Left = 417
      Top = 424
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 25
    end
    object lblFieldTransferOrder: TLabel
      Tag = 15964
      Left = 24
      Top = 460
      Width = 98
      Height = 17
      Caption = 'Transfer order'
    end
    object lblFieldReturnTransferOrder: TLabel
      Tag = 15969
      Left = 155
      Top = 460
      Width = 84
      Height = 17
      Caption = 'Return order'
    end
    object lblFieldFloatFrom: TLabel
      Tag = 17175
      Left = 286
      Top = 460
      Width = 84
      Height = 17
      Caption = 'Decimal from'
    end
    object lblFieldFloatTo: TLabel
      Tag = 17128
      Left = 417
      Top = 460
      Width = 70
      Height = 17
      Caption = 'Decimal to'
    end
    object spnTransferOrder: TRzSpinEdit
      Left = 24
      Top = 480
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 26
    end
    object spnReturnTransferOrder: TRzSpinEdit
      Left = 155
      Top = 480
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 27
    end
    object numFloatFrom: TEdit
      Left = 286
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 28
    end
    object numFloatTo: TEdit
      Left = 417
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 29
    end
    object lblFieldIntegerFrom: TLabel
      Tag = 22228
      Left = 24
      Top = 516
      Width = 84
      Height = 17
      Caption = 'Integer from'
    end
    object lblFieldIntegerTo: TLabel
      Tag = 22229
      Left = 155
      Top = 516
      Width = 70
      Height = 17
      Caption = 'Integer to'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 516
      Width = 56
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 516
      Width = 35
      Height = 17
      Caption = 'Level'
    end
    object spnIntegerFrom: TRzSpinEdit
      Left = 24
      Top = 536
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 30
    end
    object spnIntegerTo: TRzSpinEdit
      Left = 155
      Top = 536
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 31
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 536
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 32
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 536
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 33
    end
    object lblFieldDetails: TLabel
      Tag = 10182
      Left = 24
      Top = 572
      Width = 49
      Height = 17
      Caption = 'Details'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 286
      Top = 572
      Width = 49
      Height = 17
      Caption = 'Icon ID'
    end
    object edtDetails: TEdit
      Left = 24
      Top = 592
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 34
    end
    object lkpIconID: TButtonedEdit
      Tag = 670
      Left = 286
      Top = 592
      Width = 250
      Height = 25
      TabOrder = 35
    end
    object lblFieldTimeZoneID: TLabel
      Left = 24
      Top = 628
      Width = 250
      Height = 17
      Caption = 'Time zone (empty: from upper record)'
    end
    object edtTimeZoneID: TEdit
      Left = 24
      Top = 648
      Width = 250
      Height = 25
      MaxLength = 64
      TabOrder = 36
      TextHint = 'Turkey Standard Time'
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 692
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 37
    end
    object chkIsCommon: TCheckBox
      Tag = 10604
      Left = 155
      Top = 692
      Width = 125
      Height = 20
      Caption = 'Is common'
      TabOrder = 38
    end
    object chkIsDefault: TCheckBox
      Tag = 10652
      Left = 286
      Top = 692
      Width = 125
      Height = 20
      Caption = 'Is default'
      TabOrder = 39
    end
    object chkIsSpecial: TCheckBox
      Tag = 15240
      Left = 417
      Top = 692
      Width = 125
      Height = 20
      Caption = 'Is special'
      TabOrder = 40
    end
  end
end
