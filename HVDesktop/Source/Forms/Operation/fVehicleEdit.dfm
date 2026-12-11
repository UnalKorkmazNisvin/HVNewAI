inherited frmVehicleEdit: TfrmVehicleEdit
  Caption = 'Vehicle'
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
        Tag = 10396
        Caption = 'General'
        object lblFieldCode: TLabel
          Tag = 16079
          Left = 8
          Top = 12
          Width = 80
          Height = 17
          Caption = 'Vehicle No'
        end
        object lblFieldPlate: TLabel
          Tag = 16084
          Left = 139
          Top = 12
          Width = 40
          Height = 17
          Caption = 'Plate'
        end
        object lblFieldNames: TLabel
          Tag = 10587
          Left = 270
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Name'
        end
        object edtCode: TEdit
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 10
          TabOrder = 0
        end
        object edtPlate: TEdit
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          MaxLength = 16
          TabOrder = 1
        end
        object edtNames: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 60
          TabOrder = 2
        end
        object lblFieldTypeID: TLabel
          Tag = 16054
          Left = 8
          Top = 68
          Width = 96
          Height = 17
          Caption = 'Vehicle Type'
        end
        object lblFieldModelID: TLabel
          Tag = 12358
          Left = 139
          Top = 68
          Width = 40
          Height = 17
          Caption = 'Model'
        end
        object lblFieldBrandID: TLabel
          Tag = 16080
          Left = 270
          Top = 68
          Width = 40
          Height = 17
          Caption = 'Brand'
        end
        object lblFieldFuelID: TLabel
          Tag = 16051
          Left = 401
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Fuel Type'
        end
        object lkpTypeID: TButtonedEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 3
        end
        object lkpModelID: TButtonedEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 4
        end
        object lkpBrandID: TButtonedEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 5
        end
        object lkpFuelID: TButtonedEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          TabOrder = 6
        end
        object lblFieldProviderID: TLabel
          Tag = 10392
          Left = 8
          Top = 124
          Width = 128
          Height = 17
          Caption = 'Transfer Company'
        end
        object lblFieldDriverID: TLabel
          Tag = 12359
          Left = 270
          Top = 124
          Width = 48
          Height = 17
          Caption = 'Driver'
        end
        object lblFieldOperationID: TLabel
          Tag = 16077
          Left = 401
          Top = 124
          Width = 112
          Height = 17
          Caption = 'Operation Type'
        end
        object lkpProviderID: TButtonedEdit
          Left = 8
          Top = 144
          Width = 250
          Height = 25
          TabOrder = 7
        end
        object lkpDriverID: TButtonedEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 8
        end
        object lkpOperationID: TButtonedEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 9
        end
        object lblFieldSeats: TLabel
          Tag = 16071
          Left = 8
          Top = 180
          Width = 88
          Height = 17
          Caption = 'Total Seats'
        end
        object lblFieldSeatsMin: TLabel
          Tag = 12056
          Left = 139
          Top = 180
          Width = 88
          Height = 17
          Caption = 'Minimum Pax'
        end
        object lblFieldSeatsMax: TLabel
          Left = 270
          Top = 180
          Width = 56
          Height = 17
          Caption = 'Max pax'
        end
        object lblFieldPhone: TLabel
          Tag = 16065
          Left = 401
          Top = 180
          Width = 40
          Height = 17
          Caption = 'Phone'
        end
        object spnSeats: TRzSpinEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 10
        end
        object spnSeatsMin: TRzSpinEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 11
        end
        object spnSeatsMax: TRzSpinEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 12
        end
        object edtPhone: TEdit
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 13
        end
        object lblFieldDateFrom: TLabel
          Tag = 10747
          Left = 8
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Date from'
        end
        object lblFieldDateTo: TLabel
          Tag = 10748
          Left = 139
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Date to'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 270
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 401
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object dtpDateFrom: TDateTimePicker
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 14
        end
        object dtpDateTo: TDateTimePicker
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 15
        end
        object spnCategory: TRzSpinEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 16
        end
        object spnLevel: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 17
        end
        object lblFieldNumberTag: TLabel
          Left = 8
          Top = 292
          Width = 80
          Height = 17
          Caption = 'Number tag'
        end
        object lblFieldOrder: TLabel
          Tag = 12239
          Left = 139
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Order'
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 270
          Top = 292
          Width = 32
          Height = 17
          Caption = 'Icon'
        end
        object edtNumberTag: TEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 16
          TabOrder = 18
        end
        object spnOrder: TRzSpinEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 19
        end
        object lkpIconID: TButtonedEdit
          Tag = 188
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          TabOrder = 20
        end
        object edtDetails: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 21
          Visible = False
        end
        object lblFieldNotes: TLabel
          Tag = 11035
          Left = 8
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Notes'
        end
        object txtNotes: TMemo
          Left = 8
          Top = 368
          Width = 512
          Height = 81
          MaxLength = 240
          ScrollBars = ssVertical
          TabOrder = 22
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
          TabOrder = 23
        end
      end
      object tabDetails: TTabSheet
        Tag = 10182
        Caption = 'Details'
        object lblFieldDateTraffic: TLabel
          Tag = 16101
          Left = 8
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Traffic Insurance'
        end
        object lblFieldDateInsurance: TLabel
          Tag = 16102
          Left = 139
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Vehicle Insurance'
        end
        object lblFieldDateInspection: TLabel
          Tag = 16103
          Left = 270
          Top = 12
          Width = 119
          Height = 17
          Caption = 'Vehicle Check Date'
        end
        object lblFieldInspection: TLabel
          Tag = 16067
          Left = 401
          Top = 12
          Width = 112
          Height = 17
          Caption = 'Check Duration'
        end
        object dtpDateTraffic: TDateTimePicker
          Left = 8
          Top = 32
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 24
        end
        object dtpDateInsurance: TDateTimePicker
          Left = 139
          Top = 32
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 25
        end
        object dtpDateInspection: TDateTimePicker
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 26
        end
        object spnInspection: TRzSpinEdit
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 27
        end
        object lblFieldKilometer: TLabel
          Tag = 11926
          Left = 8
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Kilometer'
        end
        object lblFieldKilometerFrom: TLabel
          Tag = 16068
          Left = 139
          Top = 68
          Width = 119
          Height = 17
          Caption = 'Begin Kilometer'
        end
        object lblFieldKilometerTo: TLabel
          Tag = 16069
          Left = 270
          Top = 68
          Width = 104
          Height = 17
          Caption = 'End Kilometer'
        end
        object lblFieldInspected: TLabel
          Left = 401
          Top = 68
          Width = 72
          Height = 17
          Caption = 'Inspected'
        end
        object spnKilometer: TRzSpinEdit
          Left = 8
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 28
        end
        object spnKilometerFrom: TRzSpinEdit
          Left = 139
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 29
        end
        object spnKilometerTo: TRzSpinEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 30
        end
        object spnInspected: TRzSpinEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 31
        end
        object lblFieldConsumption: TLabel
          Tag = 18498
          Left = 8
          Top = 124
          Width = 88
          Height = 17
          Caption = 'Consumption'
        end
        object lblFieldTankTotal: TLabel
          Tag = 16074
          Left = 139
          Top = 124
          Width = 80
          Height = 17
          Caption = 'Fuel Limit'
        end
        object lblFieldTotal: TLabel
          Tag = 12330
          Left = 270
          Top = 124
          Width = 40
          Height = 17
          Caption = 'Total'
        end
        object lblFieldDate: TLabel
          Tag = 10741
          Left = 401
          Top = 124
          Width = 32
          Height = 17
          Caption = 'Date'
        end
        object numConsumption: TEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 32
        end
        object numTankTotal: TEdit
          Left = 139
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 33
        end
        object numTotal: TEdit
          Left = 270
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 24
          Text = '0'
          TabOrder = 34
        end
        object dtpDate: TDateTimePicker
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 35
        end
        object lblFieldRFID: TLabel
          Left = 8
          Top = 180
          Width = 32
          Height = 17
          Caption = 'RFID'
        end
        object lblFieldNetID: TLabel
          Left = 139
          Top = 180
          Width = 48
          Height = 17
          Caption = 'Net ID'
        end
        object lblFieldTagID: TLabel
          Tag = 23131
          Left = 270
          Top = 180
          Width = 48
          Height = 17
          Caption = 'Tag ID'
        end
        object edtRFID: TEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 36
        end
        object edtNetID: TEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 37
        end
        object edtTagID: TEdit
          Left = 270
          Top = 200
          Width = 250
          Height = 25
          MaxLength = 80
          TabOrder = 38
        end
        object lblFieldBarcode: TLabel
          Tag = 23132
          Left = 8
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Barcode'
        end
        object edtBarcode: TEdit
          Left = 8
          Top = 256
          Width = 512
          Height = 25
          MaxLength = 480
          TabOrder = 39
        end
        object lblFieldGroupCode: TLabel
          Tag = 10857
          Left = 8
          Top = 292
          Width = 80
          Height = 17
          Caption = 'Group code'
        end
        object lblFieldAlterCode: TLabel
          Tag = 19806
          Left = 139
          Top = 292
          Width = 80
          Height = 17
          Caption = 'Alter code'
        end
        object lblFieldTruvaID: TLabel
          Tag = 23720
          Left = 270
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 401
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object edtGroupCode: TEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 40
          TabOrder = 40
        end
        object edtAlterCode: TEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 41
        end
        object spnTruvaID: TRzSpinEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 42
        end
        object spnReferenceID: TRzSpinEdit
          Left = 401
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 43
        end
        object lblFieldOptionsID: TLabel
          Tag = 12069
          Left = 8
          Top = 348
          Width = 56
          Height = 17
          Caption = 'Options'
        end
        object lblFieldGroup: TLabel
          Tag = 10031
          Left = 139
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Group'
        end
        object lblFieldLines: TLabel
          Tag = 12179
          Left = 270
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Lines'
        end
        object spnOptionsID: TRzSpinEdit
          Left = 8
          Top = 368
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 44
        end
        object spnGroup: TRzSpinEdit
          Left = 139
          Top = 368
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 45
        end
        object spnLines: TRzSpinEdit
          Left = 270
          Top = 368
          Width = 119
          Height = 25
          Max = 32767.000000000000000000
          TabOrder = 46
        end
      end
    end
  end
end
