inherited frmScreenLookupEdit: TfrmScreenLookupEdit
  Caption = 'Screen Lookup'
  ClientHeight = 428
  ExplicitHeight = 467
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 368
    ExplicitTop = 368
  end
  inherited pnlContent: TPanel
    Height = 252
    ExplicitHeight = 252
    object lblFieldEntity: TLabel
      Tag = 17364
      Left = 24
      Top = 12
      Width = 48
      Height = 17
      Caption = 'Entity'
    end
    object lblFieldField: TLabel
      Left = 155
      Top = 12
      Width = 40
      Height = 17
      Caption = 'Field'
    end
    object lblFieldRecordType: TLabel
      Tag = 16988
      Left = 286
      Top = 12
      Width = 88
      Height = 17
      Caption = 'Record type'
    end
    object edtEntity: TEdit
      Left = 24
      Top = 32
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 0
    end
    object edtField: TEdit
      Left = 155
      Top = 32
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 1
    end
    object spnRecordType: TRzSpinEdit
      Left = 286
      Top = 32
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 2
    end
    object lblFieldTargetEntity: TLabel
      Left = 24
      Top = 68
      Width = 104
      Height = 17
      Caption = 'Target entity'
    end
    object lblFieldTargetType: TLabel
      Left = 155
      Top = 68
      Width = 88
      Height = 17
      Caption = 'Target type'
    end
    object lblFieldFilterField: TLabel
      Left = 286
      Top = 68
      Width = 96
      Height = 17
      Caption = 'Filter field'
    end
    object lblFieldFilterValue: TLabel
      Left = 417
      Top = 68
      Width = 96
      Height = 17
      Caption = 'Filter value'
    end
    object edtTargetEntity: TEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 3
    end
    object spnTargetType: TRzSpinEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 4
    end
    object edtFilterField: TEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 5
    end
    object spnFilterValue: TRzSpinEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 6
    end
    object lblFieldLabelSets: TLabel
      Left = 24
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Label sets'
    end
    object edtLabelSets: TEdit
      Left = 24
      Top = 144
      Width = 512
      Height = 25
      MaxLength = 200
      TabOrder = 7
    end
    object lblFieldFormID: TLabel
      Tag = 12540
      Left = 24
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Form'
    end
    object lkpFormID: TButtonedEdit
      Left = 24
      Top = 200
      Width = 250
      Height = 25
      TabOrder = 8
    end
  end
end
