inherited frmRouteHotelEdit: TfrmRouteHotelEdit
  Caption = 'Route hotel setting'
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
    object lblFieldType: TLabel
      Left = 24
      Top = 12
      Width = 119
      Height = 17
      Caption = 'Type (101 route, 103 airport)'
    end
    object lblFieldAirportID: TLabel
      Tag = 10540
      Left = 155
      Top = 12
      Width = 56
      Height = 17
      Caption = 'Airport'
    end
    object lblFieldHotelID: TLabel
      Tag = 10097
      Left = 286
      Top = 12
      Width = 40
      Height = 17
      Caption = 'Hotel'
    end
    object spnType: TRzSpinEdit
      Left = 24
      Top = 32
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      Value = 101.000000000000000000
      TabOrder = 0
    end
    object lkpAirportID: TButtonedEdit
      Left = 155
      Top = 32
      Width = 119
      Height = 25
      TabOrder = 1
    end
    object lkpHotelID: TButtonedEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 2
    end
    object lblFieldRouteID: TLabel
      Tag = 10541
      Left = 24
      Top = 68
      Width = 40
      Height = 17
      Caption = 'Route'
    end
    object lblFieldAirport: TLabel
      Tag = 10849
      Left = 286
      Top = 68
      Width = 96
      Height = 17
      Caption = 'Airport Code'
    end
    object lkpRouteID: TButtonedEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      TabOrder = 3
    end
    object edtAirport: TEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      MaxLength = 4
      TabOrder = 4
    end
    object lblFieldSubRegionID: TLabel
      Tag = 10539
      Left = 24
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Sub Region'
    end
    object lblFieldRegionID: TLabel
      Tag = 10538
      Left = 155
      Top = 124
      Width = 48
      Height = 17
      Caption = 'Region'
    end
    object lblFieldCityID: TLabel
      Tag = 11074
      Left = 286
      Top = 124
      Width = 32
      Height = 17
      Caption = 'City'
    end
    object lblFieldOption: TLabel
      Tag = 12069
      Left = 417
      Top = 124
      Width = 48
      Height = 17
      Caption = 'Option'
    end
    object lkpSubRegionID: TButtonedEdit
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 5
    end
    object lkpRegionID: TButtonedEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 6
    end
    object lkpCityID: TButtonedEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 7
    end
    object spnOption: TRzSpinEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 8
    end
    object lblFieldTime: TLabel
      Tag = 16047
      Left = 24
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Time'
    end
    object lblFieldMinutes: TLabel
      Left = 155
      Top = 180
      Width = 56
      Height = 17
      Caption = 'Minutes'
    end
    object lblFieldReturnTime: TLabel
      Left = 286
      Top = 180
      Width = 88
      Height = 17
      Caption = 'Return time'
    end
    object lblFieldReturnMinutes: TLabel
      Left = 417
      Top = 180
      Width = 112
      Height = 17
      Caption = 'Return minutes'
    end
    object edtTime: TEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 9
    end
    object spnMinutes: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 10
    end
    object edtReturnTime: TEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 11
    end
    object spnReturnMinutes: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 12
    end
    object lblFieldKilometer: TLabel
      Tag = 11926
      Left = 24
      Top = 236
      Width = 72
      Height = 17
      Caption = 'Kilometer'
    end
    object lblFieldReturnKilometer: TLabel
      Left = 155
      Top = 236
      Width = 119
      Height = 17
      Caption = 'Return kilometer'
    end
    object lblFieldOrder: TLabel
      Tag = 15964
      Left = 286
      Top = 236
      Width = 112
      Height = 17
      Caption = 'Transfer Order'
    end
    object lblFieldReturnOrder: TLabel
      Tag = 15969
      Left = 417
      Top = 236
      Width = 119
      Height = 17
      Caption = 'Return Transfer Order'
    end
    object spnKilometer: TRzSpinEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 13
    end
    object spnReturnKilometer: TRzSpinEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 14
    end
    object spnOrder: TRzSpinEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 15
    end
    object spnReturnOrder: TRzSpinEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 16
    end
    object lblFieldMultiply: TLabel
      Tag = 16413
      Left = 24
      Top = 292
      Width = 64
      Height = 17
      Caption = 'Multiply'
    end
    object lblFieldAmount: TLabel
      Tag = 16317
      Left = 155
      Top = 292
      Width = 48
      Height = 17
      Caption = 'Amount'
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
    object numMultiply: TEdit
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 17
    end
    object numAmount: TEdit
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 18
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 19
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 20
    end
    object lblFieldReferenceID: TLabel
      Tag = 10906
      Left = 24
      Top = 348
      Width = 72
      Height = 17
      Caption = 'Reference'
    end
    object lblFieldCodes: TLabel
      Tag = 10615
      Left = 155
      Top = 348
      Width = 32
      Height = 17
      Caption = 'Code'
    end
    object spnReferenceID: TRzSpinEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 21
    end
    object edtCodes: TEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 14
      TabOrder = 22
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 23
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
      MaxLength = 180
      ScrollBars = ssVertical
      TabOrder = 24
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
      TabOrder = 25
    end
  end
end
