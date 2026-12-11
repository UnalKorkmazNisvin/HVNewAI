inherited frmFlightEdit: TfrmFlightEdit
  Caption = 'Flight'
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
    object lblFieldCode: TLabel
      Tag = 12254
      Left = 24
      Top = 12
      Width = 88
      Height = 17
      Caption = 'Flight Code'
    end
    object lblFieldName: TLabel
      Tag = 10587
      Left = 155
      Top = 12
      Width = 32
      Height = 17
      Caption = 'Name'
    end
    object lblFieldTypes: TLabel
      Tag = 10783
      Left = 417
      Top = 12
      Width = 32
      Height = 17
      Caption = 'Type'
    end
    object edtCode: TEdit
      Left = 24
      Top = 32
      Width = 119
      Height = 25
      MaxLength = 12
      TabOrder = 0
    end
    object edtName: TEdit
      Left = 155
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 60
      TabOrder = 1
    end
    object spnTypes: TRzSpinEdit
      Left = 417
      Top = 32
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 2
    end
    object lblFieldCarrierID: TLabel
      Tag = 10552
      Left = 24
      Top = 68
      Width = 120
      Height = 17
      Caption = 'Carrier Company'
    end
    object lblFieldAircraftID: TLabel
      Tag = 12252
      Left = 286
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Aircraft'
    end
    object lkpCarrierID: TButtonedEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      TabOrder = 3
    end
    object lkpAircraftID: TButtonedEdit
      Left = 286
      Top = 88
      Width = 250
      Height = 25
      TabOrder = 4
    end
    object lblFieldTakeOffID: TLabel
      Tag = 15842
      Left = 24
      Top = 124
      Width = 112
      Height = 17
      Caption = 'Origin Airport'
    end
    object lblFieldTakeOff: TLabel
      Tag = 12255
      Left = 286
      Top = 124
      Width = 56
      Height = 17
      Caption = 'Takeoff'
    end
    object lblFieldPortFrom: TLabel
      Left = 417
      Top = 124
      Width = 32
      Height = 17
      Caption = 'From'
    end
    object lkpTakeOffID: TButtonedEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      TabOrder = 5
    end
    object edtTakeOff: TEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 6
    end
    object edtPortFrom: TEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 4
      TabOrder = 7
    end
    object lblFieldLandingID: TLabel
      Tag = 15845
      Left = 24
      Top = 180
      Width = 152
      Height = 17
      Caption = 'Destination Airport'
    end
    object lblFieldLanding: TLabel
      Tag = 12256
      Left = 286
      Top = 180
      Width = 56
      Height = 17
      Caption = 'Landing'
    end
    object lblFieldPortTo: TLabel
      Left = 417
      Top = 180
      Width = 16
      Height = 17
      Caption = 'To'
    end
    object lkpLandingID: TButtonedEdit
      Left = 24
      Top = 200
      Width = 250
      Height = 25
      TabOrder = 8
    end
    object edtLanding: TEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 9
    end
    object edtPortTo: TEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 4
      TabOrder = 10
    end
    object lblFieldTransferID: TLabel
      Tag = 15929
      Left = 24
      Top = 236
      Width = 128
      Height = 17
      Caption = 'Transfer Airport'
    end
    object lblFieldTransferLanding: TLabel
      Left = 286
      Top = 236
      Width = 119
      Height = 17
      Caption = 'Transfer landing'
    end
    object lblFieldTransferTakeOff: TLabel
      Left = 417
      Top = 236
      Width = 119
      Height = 17
      Caption = 'Transfer takeoff'
    end
    object lkpTransferID: TButtonedEdit
      Left = 24
      Top = 256
      Width = 250
      Height = 25
      TabOrder = 11
    end
    object edtTransferLanding: TEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 12
    end
    object edtTransferTakeOff: TEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 13
    end
    object lblFieldConnectionID: TLabel
      Left = 24
      Top = 292
      Width = 80
      Height = 17
      Caption = 'Connection'
    end
    object lblFieldReturnID: TLabel
      Left = 286
      Top = 292
      Width = 104
      Height = 17
      Caption = 'Return flight'
    end
    object lkpConnectionID: TButtonedEdit
      Left = 24
      Top = 312
      Width = 250
      Height = 25
      TabOrder = 14
    end
    object lkpReturnID: TButtonedEdit
      Left = 286
      Top = 312
      Width = 250
      Height = 25
      TabOrder = 15
    end
    object lblFieldSeats: TLabel
      Tag = 12241
      Left = 24
      Top = 348
      Width = 40
      Height = 17
      Caption = 'Seats'
    end
    object lblFieldSeatsMax: TLabel
      Left = 155
      Top = 348
      Width = 72
      Height = 17
      Caption = 'Max seats'
    end
    object lblFieldCount: TLabel
      Tag = 11958
      Left = 286
      Top = 348
      Width = 40
      Height = 17
      Caption = 'Count'
    end
    object lblFieldOrder: TLabel
      Tag = 12239
      Left = 417
      Top = 348
      Width = 40
      Height = 17
      Caption = 'Order'
    end
    object spnSeats: TRzSpinEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 16
    end
    object spnSeatsMax: TRzSpinEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 17
    end
    object spnCount: TRzSpinEdit
      Left = 286
      Top = 368
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 18
    end
    object spnOrder: TRzSpinEdit
      Left = 417
      Top = 368
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 19
    end
    object lblFieldDateFrom: TLabel
      Tag = 10747
      Left = 24
      Top = 404
      Width = 72
      Height = 17
      Caption = 'Date from'
    end
    object lblFieldDateTo: TLabel
      Tag = 10748
      Left = 155
      Top = 404
      Width = 56
      Height = 17
      Caption = 'Date to'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 404
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 404
      Width = 40
      Height = 17
      Caption = 'Level'
    end
    object dtpDateFrom: TDateTimePicker
      Left = 24
      Top = 424
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 20
    end
    object dtpDateTo: TDateTimePicker
      Left = 155
      Top = 424
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 21
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 424
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 22
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 424
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 23
    end
    object lblFieldConnection: TLabel
      Left = 24
      Top = 460
      Width = 119
      Height = 17
      Caption = 'Connection code'
    end
    object lblFieldAlterCode: TLabel
      Tag = 19806
      Left = 155
      Top = 460
      Width = 80
      Height = 17
      Caption = 'Alter code'
    end
    object lblFieldIATACode: TLabel
      Left = 286
      Top = 460
      Width = 72
      Height = 17
      Caption = 'IATA code'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 460
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object edtConnection: TEdit
      Left = 24
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 12
      TabOrder = 24
    end
    object edtAlterCode: TEdit
      Left = 155
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 25
    end
    object edtIATACode: TEdit
      Left = 286
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 26
    end
    object lkpIconID: TButtonedEdit
      Tag = 188
      Left = 417
      Top = 480
      Width = 119
      Height = 25
      TabOrder = 27
    end
    object lblFieldTruvaID: TLabel
      Tag = 23720
      Left = 24
      Top = 516
      Width = 64
      Height = 17
      Caption = 'Truva ID'
    end
    object lblFieldReferenceID: TLabel
      Tag = 10906
      Left = 155
      Top = 516
      Width = 72
      Height = 17
      Caption = 'Reference'
    end
    object lblFieldOptionsID: TLabel
      Tag = 12069
      Left = 286
      Top = 516
      Width = 56
      Height = 17
      Caption = 'Options'
    end
    object spnTruvaID: TRzSpinEdit
      Left = 24
      Top = 536
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 28
    end
    object spnReferenceID: TRzSpinEdit
      Left = 155
      Top = 536
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 29
    end
    object spnOptionsID: TRzSpinEdit
      Left = 286
      Top = 536
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 30
    end
    object edtPortTransfer: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 31
      Visible = False
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 32
      Visible = False
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 572
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 592
      Width = 512
      Height = 81
      MaxLength = 120
      ScrollBars = ssVertical
      TabOrder = 33
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 684
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 34
    end
  end
end
