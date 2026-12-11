inherited frmOperationEdit: TfrmOperationEdit
  Caption = 'Operation definition'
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
      Width = 112
      Height = 17
      Caption = 'Name (English)'
    end
    object lblFieldNameTR: TLabel
      Tag = 11866
      Left = 286
      Top = 12
      Width = 112
      Height = 17
      Caption = 'Name (Turkish)'
    end
    object edtNameEN: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 240
      TabOrder = 0
    end
    object edtNameTR: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 240
      TabOrder = 1
    end
    object lblFieldHintEN: TLabel
      Tag = 11145
      Left = 24
      Top = 68
      Width = 112
      Height = 17
      Caption = 'Hint (English)'
    end
    object lblFieldHintTR: TLabel
      Tag = 11146
      Left = 286
      Top = 68
      Width = 112
      Height = 17
      Caption = 'Hint (Turkish)'
    end
    object edtHintEN: TEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 400
      TabOrder = 2
    end
    object edtHintTR: TEdit
      Left = 286
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 400
      TabOrder = 3
    end
    object lblFieldNameUser: TLabel
      Tag = 15192
      Left = 24
      Top = 124
      Width = 160
      Height = 17
      Caption = 'Name (user language)'
    end
    object lblFieldHintUser: TLabel
      Tag = 15725
      Left = 286
      Top = 124
      Width = 160
      Height = 17
      Caption = 'Hint (user language)'
    end
    object edtNameUser: TEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 240
      TabOrder = 4
    end
    object edtHintUser: TEdit
      Left = 286
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 400
      TabOrder = 5
    end
    object lblFieldCode: TLabel
      Tag = 10615
      Left = 24
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Code'
    end
    object lblFieldTypes: TLabel
      Tag = 10783
      Left = 155
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Type'
    end
    object lblFieldReferenceID: TLabel
      Tag = 12245
      Left = 286
      Top = 180
      Width = 40
      Height = 17
      Caption = 'Brand'
    end
    object lblFieldOptionsID: TLabel
      Tag = 11352
      Left = 417
      Top = 180
      Width = 40
      Height = 17
      Caption = 'Usage'
    end
    object edtCode: TEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 10
      TabOrder = 6
    end
    object spnTypes: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 7
    end
    object lkpReferenceID: TButtonedEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 8
    end
    object lkpOptionsID: TButtonedEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object lblFieldLines: TLabel
      Tag = 12179
      Left = 24
      Top = 236
      Width = 40
      Height = 17
      Caption = 'Lines'
    end
    object lblFieldOrder: TLabel
      Tag = 12239
      Left = 155
      Top = 236
      Width = 40
      Height = 17
      Caption = 'Order'
    end
    object lblFieldGroupCode: TLabel
      Tag = 10857
      Left = 286
      Top = 236
      Width = 80
      Height = 17
      Caption = 'Group code'
    end
    object lblFieldAlterCode: TLabel
      Tag = 19806
      Left = 417
      Top = 236
      Width = 80
      Height = 17
      Caption = 'Alter code'
    end
    object spnLines: TRzSpinEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 10
    end
    object spnOrder: TRzSpinEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 11
    end
    object edtGroupCode: TEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 12
    end
    object edtAlterCode: TEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 13
    end
    object lblFieldDateFrom: TLabel
      Tag = 10747
      Left = 24
      Top = 292
      Width = 72
      Height = 17
      Caption = 'Date from'
    end
    object lblFieldDateTo: TLabel
      Tag = 10748
      Left = 155
      Top = 292
      Width = 56
      Height = 17
      Caption = 'Date to'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 292
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 292
      Width = 40
      Height = 17
      Caption = 'Level'
    end
    object dtpDateFrom: TDateTimePicker
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 14
    end
    object dtpDateTo: TDateTimePicker
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 15
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 16
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 17
    end
    object lblFieldTruvaID: TLabel
      Tag = 23720
      Left = 24
      Top = 348
      Width = 64
      Height = 17
      Caption = 'Truva ID'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 155
      Top = 348
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object spnTruvaID: TRzSpinEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 18
    end
    object lkpIconID: TButtonedEdit
      Tag = 188
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      TabOrder = 19
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 20
      Visible = False
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 404
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 424
      Width = 512
      Height = 81
      MaxLength = 240
      ScrollBars = ssVertical
      TabOrder = 21
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 516
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 22
    end
  end
end
