inherited frmScreenDefEdit: TfrmScreenDefEdit
  Caption = 'Screen'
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
        object lblFieldEntity: TLabel
          Tag = 17364
          Left = 8
          Top = 12
          Width = 48
          Height = 17
          Caption = 'Entity'
        end
        object lblFieldTypeValue: TLabel
          Tag = 16988
          Left = 139
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Type'
        end
        object lblFieldTitle: TLabel
          Tag = 18045
          Left = 270
          Top = 12
          Width = 40
          Height = 17
          Caption = 'Title'
        end
        object edtEntity: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 0
        end
        object spnTypeValue: TRzSpinEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 1
        end
        object edtTitle: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 2
        end
        object lblFieldFormID: TLabel
          Tag = 12540
          Left = 8
          Top = 68
          Width = 32
          Height = 17
          Caption = 'Form'
        end
        object lblFieldKeyField: TLabel
          Left = 270
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Key field'
        end
        object lblFieldTypeFilter: TLabel
          Left = 401
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Type filter field'
        end
        object lkpFormID: TButtonedEdit
          Left = 8
          Top = 88
          Width = 250
          Height = 25
          TabOrder = 3
        end
        object edtKeyField: TEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 4
        end
        object edtTypeFilter: TEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 5
        end
        object edtColumnsJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 6
          Visible = False
        end
        object edtOptionsJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 7
          Visible = False
        end
        object chkHasLanguage: TCheckBox
          Left = 8
          Top = 124
          Width = 125
          Height = 20
          Caption = 'Language texts'
          TabOrder = 8
        end
        object chkHasSubTypes: TCheckBox
          Left = 139
          Top = 124
          Width = 125
          Height = 20
          Caption = 'Sub types'
          TabOrder = 9
        end
        object chkServerOrder: TCheckBox
          Left = 270
          Top = 124
          Width = 125
          Height = 20
          Caption = 'Server order'
          TabOrder = 10
        end
      end
      object tabSide: TTabSheet
        Caption = 'Side list'
        object lblFieldSideEntity: TLabel
          Left = 8
          Top = 12
          Width = 88
          Height = 17
          Caption = 'Side entity'
        end
        object lblFieldSideTypeValue: TLabel
          Left = 139
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Side type'
        end
        object lblFieldSideTypeField: TLabel
          Left = 270
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Side type field'
        end
        object lblFieldSideKeyField: TLabel
          Left = 401
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Side key field'
        end
        object edtSideEntity: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 11
        end
        object spnSideTypeValue: TRzSpinEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 12
        end
        object edtSideTypeField: TEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 13
        end
        object edtSideKeyField: TEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 14
        end
        object lblFieldSideFilterField: TLabel
          Left = 8
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Side filter field'
        end
        object lblFieldSideCaptionID: TLabel
          Left = 139
          Top = 68
          Width = 96
          Height = 17
          Caption = 'Side caption'
        end
        object lblFieldSideTitle: TLabel
          Left = 270
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Side title'
        end
        object edtSideFilterField: TEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 15
        end
        object spnSideCaptionID: TRzSpinEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 16
        end
        object edtSideTitle: TEdit
          Left = 270
          Top = 88
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 17
        end
        object chkSideFlat: TCheckBox
          Left = 8
          Top = 124
          Width = 125
          Height = 20
          Caption = 'Flat list'
          TabOrder = 18
        end
      end
      object tabFilter: TTabSheet
        Caption = 'Filter'
        object lblFieldFilterField: TLabel
          Left = 8
          Top = 12
          Width = 96
          Height = 17
          Caption = 'Filter field'
        end
        object lblFieldFilterCaptionID: TLabel
          Left = 139
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Filter caption'
        end
        object lblFieldFilterTitle: TLabel
          Left = 270
          Top = 12
          Width = 96
          Height = 17
          Caption = 'Filter title'
        end
        object edtFilterField: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 19
        end
        object spnFilterCaptionID: TRzSpinEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 20
        end
        object edtFilterTitle: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 100
          TabOrder = 21
        end
        object lblFieldFilterLabelSet: TLabel
          Left = 8
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Label set'
        end
        object lblFieldFilterEntity: TLabel
          Left = 139
          Top = 68
          Width = 104
          Height = 17
          Caption = 'Filter entity'
        end
        object lblFieldFilterEntityType: TLabel
          Left = 270
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Filter entity type'
        end
        object lblFieldFilterDefault: TLabel
          Left = 401
          Top = 68
          Width = 104
          Height = 17
          Caption = 'Default value'
        end
        object edtFilterLabelSet: TEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 22
        end
        object edtFilterEntity: TEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 50
          TabOrder = 23
        end
        object spnFilterEntityType: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 24
        end
        object spnFilterDefault: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          Min = -2147483647.000000000000000000
          TabOrder = 25
        end
        object chkFilterApplyToSide: TCheckBox
          Left = 8
          Top = 124
          Width = 125
          Height = 20
          Caption = 'Apply to side list'
          TabOrder = 26
        end
      end
      object tabColumns: TTabSheet
        Caption = 'Columns'
      end
      object tabOptions: TTabSheet
        Caption = 'Filter options'
      end
    end
  end
end
