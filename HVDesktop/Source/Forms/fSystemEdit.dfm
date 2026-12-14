inherited frmSystemEdit: TfrmSystemEdit
  Tag = 11302
  Caption = 'System definition'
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
    object lblFieldType: TLabel
      Tag = 10783
      Left = 24
      Top = 180
      Width = 28
      Height = 17
      Caption = 'Type'
    end
    object lblFieldCode: TLabel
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
    object lblFieldLines: TLabel
      Tag = 12179
      Left = 417
      Top = 180
      Width = 35
      Height = 17
      Caption = 'Lines'
    end
    object spnType: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 6
    end
    object edtCode: TEdit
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
      TabOrder = 8
    end
    object spnLines: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 9
    end
    object lblFieldOrder: TLabel
      Tag = 11869
      Left = 24
      Top = 236
      Width = 35
      Height = 17
      Caption = 'Order'
    end
    object lblFieldProduct: TLabel
      Tag = 11020
      Left = 155
      Top = 236
      Width = 49
      Height = 17
      Caption = 'Product'
    end
    object lblFieldModule: TLabel
      Tag = 11872
      Left = 286
      Top = 236
      Width = 42
      Height = 17
      Caption = 'Module'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 417
      Top = 236
      Width = 56
      Height = 17
      Caption = 'Category'
    end
    object spnOrder: TRzSpinEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 10
    end
    object lkpProduct: TButtonedEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 11
    end
    object lkpModule: TButtonedEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 12
    end
    object lkpCategory: TButtonedEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 13
    end
    object lblFieldGrants: TLabel
      Tag = 20151
      Left = 24
      Top = 292
      Width = 42
      Height = 17
      Caption = 'Grants'
    end
    object lblFieldDelete: TLabel
      Tag = 10416
      Left = 155
      Top = 292
      Width = 42
      Height = 17
      Caption = 'Delete'
    end
    object lblFieldMethod: TLabel
      Tag = 11040
      Left = 286
      Top = 292
      Width = 42
      Height = 17
      Caption = 'Method'
    end
    object lblFieldUpper: TLabel
      Tag = 12152
      Left = 417
      Top = 292
      Width = 35
      Height = 17
      Caption = 'Upper'
    end
    object lkpGrants: TButtonedEdit
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 14
    end
    object lkpDelete: TButtonedEdit
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 15
    end
    object lkpMethod: TButtonedEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 16
    end
    object spnUpper: TRzSpinEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 17
    end
    object lblFieldRefer: TLabel
      Tag = 11449
      Left = 24
      Top = 348
      Width = 35
      Height = 17
      Caption = 'Refer'
    end
    object lblFieldTruvaID: TLabel
      Tag = 22038
      Left = 155
      Top = 348
      Width = 56
      Height = 17
      Caption = 'Truva ID'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 286
      Top = 348
      Width = 35
      Height = 17
      Caption = 'Level'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 348
      Width = 49
      Height = 17
      Caption = 'Icon ID'
    end
    object spnRefer: TRzSpinEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 18
    end
    object spnTruvaID: TRzSpinEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 19
    end
    object spnLevel: TRzSpinEdit
      Left = 286
      Top = 368
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 20
    end
    object lkpIconID: TButtonedEdit
      Tag = 1722
      Left = 417
      Top = 368
      Width = 119
      Height = 25
      TabOrder = 21
    end
    object lblFieldAlterCode: TLabel
      Tag = 19806
      Left = 24
      Top = 404
      Width = 112
      Height = 17
      Caption = 'Alternative code'
    end
    object lblFieldDetails: TLabel
      Tag = 10182
      Left = 286
      Top = 404
      Width = 49
      Height = 17
      Caption = 'Details'
    end
    object edtAlterCode: TEdit
      Left = 24
      Top = 424
      Width = 250
      Height = 25
      MaxLength = 40
      TabOrder = 22
    end
    object edtDetails: TEdit
      Left = 286
      Top = 424
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 23
    end
    object lblFieldScreenEntity: TLabel
      Left = 24
      Top = 460
      Width = 136
      Height = 17
      Caption = 'Screen (entity name)'
    end
    object lblFieldScreenRecordType: TLabel
      Tag = 16988
      Left = 286
      Top = 460
      Width = 80
      Height = 17
      Caption = 'Record type'
    end
    object edtScreenEntity: TEdit
      Left = 24
      Top = 480
      Width = 250
      Height = 25
      MaxLength = 50
      TabOrder = 24
    end
    object spnScreenRecordType: TRzSpinEdit
      Left = 286
      Top = 480
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 25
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
      TabOrder = 26
    end
    object chkIsDefault: TCheckBox
      Tag = 10652
      Left = 155
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Is default'
      TabOrder = 27
    end
    object chkIsSpecial: TCheckBox
      Tag = 15240
      Left = 286
      Top = 524
      Width = 125
      Height = 20
      Caption = 'Is special'
      TabOrder = 28
    end
  end
end
