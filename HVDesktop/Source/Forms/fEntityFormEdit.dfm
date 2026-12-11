inherited frmEntityFormEdit: TfrmEntityFormEdit
  Tag = 11302
  Caption = 'Entity'
  ClientHeight = 400
  ExplicitHeight = 439
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 340
    ExplicitTop = 340
  end
  inherited pnlContent: TPanel
    Height = 224
    ExplicitHeight = 224
    object lblFieldEntity: TLabel
      Tag = 17364
      Left = 24
      Top = 12
      Width = 98
      Height = 17
      Caption = 'Entity (table)'
    end
    object lblFieldTitle: TLabel
      Tag = 18045
      Left = 286
      Top = 12
      Width = 35
      Height = 17
      Caption = 'Title'
    end
    object edtEntity: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 40
      TabOrder = 0
    end
    object edtTitle: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 80
      TabOrder = 1
    end
    object lblFieldType: TLabel
      Tag = 16988
      Left = 24
      Top = 68
      Width = 112
      Height = 17
      Caption = 'Type (0 = table)'
    end
    object lblFieldFormID: TLabel
      Tag = 12540
      Left = 155
      Top = 68
      Width = 49
      Height = 17
      Caption = 'Form ID'
    end
    object lblFieldOrder: TLabel
      Tag = 12239
      Left = 286
      Top = 68
      Width = 35
      Height = 17
      Caption = 'Order'
    end
    object spnType: TRzSpinEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 2
    end
    object spnFormID: TRzSpinEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 3
    end
    object spnOrder: TRzSpinEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 4
    end
    object lblFieldParent: TLabel
      Tag = 10521
      Left = 24
      Top = 124
      Width = 168
      Height = 17
      Caption = 'Menu (empty = own table)'
    end
    object lblFieldSubGroup: TLabel
      Tag = 13388
      Left = 286
      Top = 124
      Width = 70
      Height = 17
      Caption = 'Menu group'
    end
    object edtParent: TEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 40
      TabOrder = 5
    end
    object edtSubGroup: TEdit
      Left = 286
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 40
      TabOrder = 6
    end
  end
end
