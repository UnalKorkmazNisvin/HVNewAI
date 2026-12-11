inherited frmContactEdit: TfrmContactEdit
  Caption = 'Contact'
  ClientHeight = 568
  ExplicitHeight = 607
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 508
    ExplicitTop = 508
  end
  inherited pnlContent: TPanel
    Height = 392
    ExplicitHeight = 392
    object edtSourceType: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 0
      Visible = False
    end
    object lblFieldContactName: TLabel
      Tag = 10593
      Left = 24
      Top = 12
      Width = 96
      Height = 17
      Caption = 'Contact name'
    end
    object lblFieldOwnerName: TLabel
      Tag = 11008
      Left = 286
      Top = 12
      Width = 96
      Height = 17
      Caption = 'Organisation'
    end
    object edtContactName: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 160
      TabOrder = 1
    end
    object edtOwnerName: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 160
      TabOrder = 2
    end
    object lblFieldTitle: TLabel
      Tag = 13077
      Left = 24
      Top = 68
      Width = 40
      Height = 17
      Caption = 'Title'
    end
    object lblFieldCategoryID: TLabel
      Tag = 10910
      Left = 286
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldGeographicID: TLabel
      Tag = 10538
      Left = 417
      Top = 68
      Width = 48
      Height = 17
      Caption = 'Region'
    end
    object edtTitle: TEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 100
      TabOrder = 3
    end
    object lkpCategoryID: TButtonedEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 4
    end
    object lkpGeographicID: TButtonedEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 5
    end
    object lblFieldPhone: TLabel
      Tag = 10661
      Left = 24
      Top = 124
      Width = 40
      Height = 17
      Caption = 'Phone'
    end
    object lblFieldPhone2: TLabel
      Tag = 12489
      Left = 155
      Top = 124
      Width = 56
      Height = 17
      Caption = 'Phone 2'
    end
    object lblFieldFax: TLabel
      Tag = 10662
      Left = 286
      Top = 124
      Width = 24
      Height = 17
      Caption = 'Fax'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 124
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object edtPhone: TEdit
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 100
      TabOrder = 6
    end
    object edtPhone2: TEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 60
      TabOrder = 7
    end
    object edtFax: TEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 60
      TabOrder = 8
    end
    object lkpIconID: TButtonedEdit
      Tag = 373
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object lblFieldEmail: TLabel
      Tag = 10660
      Left = 24
      Top = 180
      Width = 48
      Height = 17
      Caption = 'E-Mail'
    end
    object lblFieldOrder: TLabel
      Tag = 11869
      Left = 286
      Top = 180
      Width = 64
      Height = 17
      Caption = 'Order no'
    end
    object edtEmail: TEdit
      Left = 24
      Top = 200
      Width = 250
      Height = 25
      MaxLength = 240
      TabOrder = 10
    end
    object spnOrder: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 11
    end
    object lblFieldPostalAddress: TLabel
      Tag = 10666
      Left = 24
      Top = 236
      Width = 56
      Height = 17
      Caption = 'Address'
    end
    object edtPostalAddress: TEdit
      Left = 24
      Top = 256
      Width = 512
      Height = 25
      MaxLength = 300
      TabOrder = 12
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 292
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object edtNotes: TEdit
      Left = 24
      Top = 312
      Width = 512
      Height = 25
      MaxLength = 1024
      TabOrder = 13
    end
    object chkIsPrivate: TCheckBox
      Tag = 10818
      Left = 24
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Private'
      TabOrder = 14
    end
    object chkIsDefault: TCheckBox
      Tag = 10652
      Left = 155
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Default'
      TabOrder = 15
    end
    object chkIsSpecial: TCheckBox
      Tag = 15240
      Left = 286
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Special status'
      TabOrder = 16
    end
  end
end
