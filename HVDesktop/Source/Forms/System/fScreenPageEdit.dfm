inherited frmScreenPageEdit: TfrmScreenPageEdit
  Caption = 'Screen Page'
  ClientHeight = 260
  ExplicitHeight = 299
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 200
    ExplicitTop = 200
  end
  inherited pnlContent: TPanel
    Height = 84
    ExplicitHeight = 84
    object lblFieldFormID: TLabel
      Tag = 12540
      Left = 24
      Top = 12
      Width = 32
      Height = 17
      Caption = 'Form'
    end
    object lblFieldEntity: TLabel
      Tag = 17364
      Left = 286
      Top = 12
      Width = 48
      Height = 17
      Caption = 'Entity'
    end
    object lblFieldRecordType: TLabel
      Tag = 16988
      Left = 417
      Top = 12
      Width = 88
      Height = 17
      Caption = 'Record type'
    end
    object lkpFormID: TButtonedEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 0
    end
    object edtEntity: TEdit
      Left = 286
      Top = 32
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 1
    end
    object spnRecordType: TRzSpinEdit
      Left = 417
      Top = 32
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 2
    end
  end
end
