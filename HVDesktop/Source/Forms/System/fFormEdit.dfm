inherited frmFormEdit: TfrmFormEdit
  Caption = 'Form'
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
        object lblFieldType: TLabel
          Tag = 10783
          Left = 8
          Top = 180
          Width = 32
          Height = 17
          Caption = 'Type'
        end
        object lblFieldCode: TLabel
          Tag = 10615
          Left = 139
          Top = 180
          Width = 32
          Height = 17
          Caption = 'Code'
        end
        object lblFieldGroup: TLabel
          Tag = 10031
          Left = 270
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Group'
        end
        object lblFieldLines: TLabel
          Tag = 12179
          Left = 401
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Lines'
        end
        object spnType: TRzSpinEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 6
        end
        object edtCode: TEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 10
          TabOrder = 7
        end
        object spnGroup: TRzSpinEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 8
        end
        object spnLines: TRzSpinEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 9
        end
        object lblFieldOrder: TLabel
          Tag = 11869
          Left = 8
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Order'
        end
        object lblFieldProduct: TLabel
          Tag = 11020
          Left = 139
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Product'
        end
        object lblFieldModule: TLabel
          Tag = 11872
          Left = 270
          Top = 236
          Width = 48
          Height = 17
          Caption = 'Module'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 401
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object spnOrder: TRzSpinEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 10
        end
        object lkpProduct: TButtonedEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object lkpModule: TButtonedEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 12
        end
        object lkpCategory: TButtonedEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          TabOrder = 13
        end
        object lblFieldGrants: TLabel
          Tag = 20151
          Left = 8
          Top = 292
          Width = 48
          Height = 17
          Caption = 'Grants'
        end
        object lblFieldDelete: TLabel
          Tag = 10416
          Left = 139
          Top = 292
          Width = 48
          Height = 17
          Caption = 'Delete'
        end
        object lblFieldMethod: TLabel
          Tag = 11040
          Left = 270
          Top = 292
          Width = 48
          Height = 17
          Caption = 'Method'
        end
        object lblFieldUpper: TLabel
          Tag = 12152
          Left = 401
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Upper'
        end
        object lkpGrants: TButtonedEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 14
        end
        object lkpDelete: TButtonedEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 15
        end
        object lkpMethod: TButtonedEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 16
        end
        object spnUpper: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 17
        end
        object lblFieldRefer: TLabel
          Tag = 11449
          Left = 8
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Refer'
        end
        object lblFieldTruvaID: TLabel
          Tag = 22038
          Left = 139
          Top = 348
          Width = 64
          Height = 17
          Caption = 'Truva ID'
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
          Width = 32
          Height = 17
          Caption = 'Icon'
        end
        object spnRefer: TRzSpinEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 18
        end
        object spnTruvaID: TRzSpinEdit
          Left = 139
          Top = 368
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 19
        end
        object spnLevel: TRzSpinEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 20
        end
        object lkpIconID: TButtonedEdit
          Tag = 1722
          Left = 401
          Top = 368
          Width = 119
          Height = 25
          TabOrder = 21
        end
        object lblFieldAlterCode: TLabel
          Tag = 19806
          Left = 8
          Top = 404
          Width = 80
          Height = 17
          Caption = 'Alter code'
        end
        object edtAlterCode: TEdit
          Left = 8
          Top = 424
          Width = 250
          Height = 25
          MaxLength = 40
          TabOrder = 22
        end
        object edtDetails: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 23
          Visible = False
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
          TabOrder = 24
        end
        object chkIsDefault: TCheckBox
          Tag = 10652
          Left = 139
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Default'
          TabOrder = 25
        end
        object chkIsSpecial: TCheckBox
          Tag = 15240
          Left = 270
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Special'
          TabOrder = 26
        end
      end
      object tabScreen: TTabSheet
        Caption = 'Screen'
        object lblFieldScreenEntity: TLabel
          Tag = 17364
          Left = 8
          Top = 12
          Width = 104
          Height = 17
          Caption = 'Screen entity'
        end
        object lblFieldScreenRecordType: TLabel
          Tag = 16988
          Left = 139
          Top = 12
          Width = 88
          Height = 17
          Caption = 'Record type'
        end
        object lblFieldDefTypeValue: TLabel
          Left = 270
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Definition type'
        end
        object lblFieldDefKeyField: TLabel
          Left = 401
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Key field'
        end
        object edtScreenEntity: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 27
        end
        object spnScreenRecordType: TRzSpinEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 28
        end
        object spnDefTypeValue: TRzSpinEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 29
        end
        object edtDefKeyField: TEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 30
        end
        object lblFieldDefTitle: TLabel
          Tag = 18045
          Left = 8
          Top = 68
          Width = 80
          Height = 17
          Caption = 'List title'
        end
        object lblFieldDefTypeFilter: TLabel
          Left = 270
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Type filter field'
        end
        object edtDefTitle: TEdit
          Left = 8
          Top = 88
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 31
        end
        object edtDefTypeFilter: TEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 32
        end
        object lblFieldDefSideEntity: TLabel
          Left = 8
          Top = 124
          Width = 88
          Height = 17
          Caption = 'Side entity'
        end
        object lblFieldDefSideTypeValue: TLabel
          Left = 139
          Top = 124
          Width = 72
          Height = 17
          Caption = 'Side type'
        end
        object lblFieldDefSideTypeField: TLabel
          Left = 270
          Top = 124
          Width = 119
          Height = 17
          Caption = 'Side type field'
        end
        object lblFieldDefSideKeyField: TLabel
          Left = 401
          Top = 124
          Width = 112
          Height = 17
          Caption = 'Side key field'
        end
        object edtDefSideEntity: TEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 33
        end
        object spnDefSideTypeValue: TRzSpinEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 34
        end
        object edtDefSideTypeField: TEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 35
        end
        object edtDefSideKeyField: TEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 36
        end
        object lblFieldDefSideFilterField: TLabel
          Left = 8
          Top = 180
          Width = 119
          Height = 17
          Caption = 'Side filter field'
        end
        object lblFieldDefSideCaptionID: TLabel
          Left = 139
          Top = 180
          Width = 96
          Height = 17
          Caption = 'Side caption'
        end
        object lblFieldDefSideTitle: TLabel
          Left = 270
          Top = 180
          Width = 80
          Height = 17
          Caption = 'Side title'
        end
        object edtDefSideFilterField: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 37
        end
        object spnDefSideCaptionID: TRzSpinEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 38
        end
        object edtDefSideTitle: TEdit
          Left = 270
          Top = 200
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 39
        end
        object lblFieldDefFilterField: TLabel
          Left = 8
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Filter field'
        end
        object lblFieldDefFilterCaptionID: TLabel
          Left = 139
          Top = 236
          Width = 112
          Height = 17
          Caption = 'Filter caption'
        end
        object lblFieldDefFilterTitle: TLabel
          Left = 270
          Top = 236
          Width = 96
          Height = 17
          Caption = 'Filter title'
        end
        object edtDefFilterField: TEdit
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 40
        end
        object spnDefFilterCaptionID: TRzSpinEdit
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 41
        end
        object edtDefFilterTitle: TEdit
          Left = 270
          Top = 256
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 42
        end
        object lblFieldDefFilterLabelSet: TLabel
          Left = 8
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Label set'
        end
        object lblFieldDefFilterEntity: TLabel
          Left = 139
          Top = 292
          Width = 104
          Height = 17
          Caption = 'Filter entity'
        end
        object lblFieldDefFilterEntityType: TLabel
          Left = 270
          Top = 292
          Width = 119
          Height = 17
          Caption = 'Filter entity type'
        end
        object lblFieldDefFilterDefault: TLabel
          Left = 401
          Top = 292
          Width = 104
          Height = 17
          Caption = 'Default value'
        end
        object edtDefFilterLabelSet: TEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 43
        end
        object edtDefFilterEntity: TEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 44
        end
        object spnDefFilterEntityType: TRzSpinEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 45
        end
        object spnDefFilterDefault: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          Min = -2147483647.000000000000000000
          TabOrder = 46
        end
        object edtScreenDefJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 47
          Visible = False
        end
        object edtColumnsJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 48
          Visible = False
        end
        object edtOptionsJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 49
          Visible = False
        end
        object edtLookupsJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 50
          Visible = False
        end
        object edtScreenSharedBy: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 51
          Visible = False
        end
        object chkDefHasLanguage: TCheckBox
          Left = 8
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Language texts'
          TabOrder = 52
        end
        object chkDefHasSubTypes: TCheckBox
          Left = 139
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Sub types'
          TabOrder = 53
        end
        object chkDefServerOrder: TCheckBox
          Left = 270
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Server order'
          TabOrder = 54
        end
        object chkDefSideFlat: TCheckBox
          Left = 401
          Top = 348
          Width = 125
          Height = 20
          Caption = 'Flat side list'
          TabOrder = 55
        end
        object chkDefFilterApplyToSide: TCheckBox
          Left = 8
          Top = 376
          Width = 125
          Height = 20
          Caption = 'Filter side list'
          TabOrder = 56
        end
      end
      object tabColumns: TTabSheet
        Caption = 'Columns'
      end
      object tabOptions: TTabSheet
        Caption = 'Filter options'
      end
      object tabLookups: TTabSheet
        Caption = 'Lookups'
      end
    end
  end
end
