inherited frmFinancialEdit: TfrmFinancialEdit
  Tag = 11214
  Caption = 'Financial definition'
  ClientHeight = 736
  ExplicitHeight = 775
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 676
    ExplicitTop = 676
  end
  inherited pnlContent: TPanel
    Height = 560
    ExplicitHeight = 560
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
    object lblFieldFinancialType: TLabel
      Tag = 10783
      Left = 24
      Top = 180
      Width = 28
      Height = 17
      Caption = 'Type'
    end
    object lblFieldFinancialCode: TLabel
      Tag = 10615
      Left = 155
      Top = 180
      Width = 28
      Height = 17
      Caption = 'Code'
    end
    object lblFieldGroup: TLabel
      Tag = 10031
      Left = 286
      Top = 180
      Width = 35
      Height = 17
      Caption = 'Group'
    end
    object lblFieldOrder: TLabel
      Tag = 11869
      Left = 417
      Top = 180
      Width = 35
      Height = 17
      Caption = 'Order'
    end
    object spnFinancialType: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 6
    end
    object edtFinancialCode: TEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 10
      TabOrder = 7
    end
    object spnGroup: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      Value = 1001.000000000000000000
      TabOrder = 8
    end
    object spnOrder: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 9
    end
    object lblFieldIsoAlpha2Code: TLabel
      Tag = 10687
      Left = 24
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO alpha-2'
    end
    object lblFieldIsoAlpha3Code: TLabel
      Tag = 10688
      Left = 155
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO alpha-3'
    end
    object lblFieldIsoNumericCode: TLabel
      Tag = 22141
      Left = 286
      Top = 236
      Width = 77
      Height = 17
      Caption = 'ISO numeric'
    end
    object lblFieldDecimals: TLabel
      Tag = 10686
      Left = 417
      Top = 236
      Width = 56
      Height = 17
      Caption = 'Decimals'
    end
    object edtIsoAlpha2Code: TEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 3
      TabOrder = 10
    end
    object edtIsoAlpha3Code: TEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 3
      TabOrder = 11
    end
    object spnIsoNumericCode: TRzSpinEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 12
    end
    object spnDecimals: TRzSpinEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      Max = 255.000000000000000000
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
    object lblFieldOptionsID: TLabel
      Tag = 12069
      Left = 286
      Top = 292
      Width = 70
      Height = 17
      Caption = 'Options ID'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 292
      Width = 49
      Height = 17
      Caption = 'Icon ID'
    end
    object spnTruvaID: TRzSpinEdit
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 14
    end
    object spnReferenceID: TRzSpinEdit
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 15
    end
    object spnOptionsID: TRzSpinEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 16
    end
    object lkpIconID: TButtonedEdit
      Tag = 1023
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 17
    end
    object lblFieldGroupCode: TLabel
      Tag = 10857
      Left = 24
      Top = 348
      Width = 70
      Height = 17
      Caption = 'Group code'
    end
    object lblFieldAlterCode: TLabel
      Tag = 19806
      Left = 155
      Top = 348
      Width = 112
      Height = 17
      Caption = 'Alternative code'
    end
    object lblFieldFloatFrom: TLabel
      Tag = 17175
      Left = 286
      Top = 348
      Width = 84
      Height = 17
      Caption = 'Decimal from'
    end
    object lblFieldFloatTo: TLabel
      Tag = 17128
      Left = 417
      Top = 348
      Width = 70
      Height = 17
      Caption = 'Decimal to'
    end
    object edtGroupCode: TEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 18
    end
    object edtAlterCode: TEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 19
    end
    object numFloatFrom: TEdit
      Left = 286
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 20
    end
    object numFloatTo: TEdit
      Left = 417
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 21
    end
    object lblFieldIntegerFrom: TLabel
      Tag = 22228
      Left = 24
      Top = 404
      Width = 84
      Height = 17
      Caption = 'Integer from'
    end
    object lblFieldIntegerTo: TLabel
      Tag = 22229
      Left = 155
      Top = 404
      Width = 70
      Height = 17
      Caption = 'Integer to'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 404
      Width = 56
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 404
      Width = 35
      Height = 17
      Caption = 'Level'
    end
    object spnIntegerFrom: TRzSpinEdit
      Left = 24
      Top = 424
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 22
    end
    object spnIntegerTo: TRzSpinEdit
      Left = 155
      Top = 424
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 23
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 424
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 24
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 424
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 25
    end
    object lblFieldDetails: TLabel
      Tag = 10182
      Left = 24
      Top = 460
      Width = 49
      Height = 17
      Caption = 'Details'
    end
    object edtDetails: TEdit
      Left = 24
      Top = 480
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 26
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 27
    end
    object chkIsCommon: TCheckBox
      Tag = 10604
      Left = 155
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Is common'
      TabOrder = 28
    end
    object chkIsDefault: TCheckBox
      Tag = 10652
      Left = 286
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Is default'
      TabOrder = 29
    end
    object chkIsSpecial: TCheckBox
      Tag = 15240
      Left = 417
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Is special'
      TabOrder = 30
    end
  end
end
