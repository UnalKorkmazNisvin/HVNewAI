inherited frmParameterEdit: TfrmParameterEdit
  Caption = 'Operational settings'
  ClientHeight = 624
  ExplicitHeight = 663
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 564
    ExplicitTop = 564
  end
  inherited pnlContent: TPanel
    Height = 448
    ExplicitHeight = 448
    object lblFieldAirportID: TLabel
      Tag = 10540
      Left = 24
      Top = 12
      Width = 56
      Height = 17
      Caption = 'Airport'
    end
    object lblFieldCompanyID: TLabel
      Tag = 10392
      Left = 286
      Top = 12
      Width = 128
      Height = 17
      Caption = 'Transfer Company'
    end
    object lkpAirportID: TButtonedEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 0
    end
    object lkpCompanyID: TButtonedEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 1
    end
    object lblFieldMeetMinuteArrival: TLabel
      Left = 24
      Top = 68
      Width = 119
      Height = 17
      Caption = 'Meeting min. (arrival)'
    end
    object lblFieldMeetMinuteDeparture: TLabel
      Left = 155
      Top = 68
      Width = 119
      Height = 17
      Caption = 'Meeting min. (departure)'
    end
    object lblFieldDayChangeMinuteArrival: TLabel
      Left = 286
      Top = 68
      Width = 119
      Height = 17
      Caption = 'Day change min. (arrival)'
    end
    object lblFieldDayChangeMinuteDeparture: TLabel
      Left = 417
      Top = 68
      Width = 119
      Height = 17
      Caption = 'Day change min. (departure)'
    end
    object spnMeetMinuteArrival: TRzSpinEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 2
    end
    object spnMeetMinuteDeparture: TRzSpinEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 3
    end
    object spnDayChangeMinuteArrival: TRzSpinEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 4
    end
    object spnDayChangeMinuteDeparture: TRzSpinEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 5
    end
    object lblFieldFlightMinuteArrival: TLabel
      Left = 24
      Top = 124
      Width = 119
      Height = 17
      Caption = 'Flight min. (arrival)'
    end
    object lblFieldFlightMinuteDeparture: TLabel
      Left = 155
      Top = 124
      Width = 119
      Height = 17
      Caption = 'Flight min. (departure)'
    end
    object lblFieldHotelMinuteArrival: TLabel
      Left = 286
      Top = 124
      Width = 119
      Height = 17
      Caption = 'Hotel min. (arrival)'
    end
    object lblFieldHotelMinuteDeparture: TLabel
      Left = 417
      Top = 124
      Width = 119
      Height = 17
      Caption = 'Hotel min. (departure)'
    end
    object spnFlightMinuteArrival: TRzSpinEdit
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 6
    end
    object spnFlightMinuteDeparture: TRzSpinEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 7
    end
    object spnHotelMinuteArrival: TRzSpinEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 8
    end
    object spnHotelMinuteDeparture: TRzSpinEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 9
    end
    object lblFieldHotelCountArrival: TLabel
      Left = 24
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Hotel count (arrival)'
    end
    object lblFieldHotelCountDeparture: TLabel
      Left = 155
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Hotel count (departure)'
    end
    object lblFieldFlightCountArrival: TLabel
      Left = 286
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Flight count (arrival)'
    end
    object lblFieldFlightCountDeparture: TLabel
      Left = 417
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Flight count (departure)'
    end
    object spnHotelCountArrival: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 10
    end
    object spnHotelCountDeparture: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 11
    end
    object spnFlightCountArrival: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 12
    end
    object spnFlightCountDeparture: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 13
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 24
      Top = 236
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 155
      Top = 236
      Width = 40
      Height = 17
      Caption = 'Level'
    end
    object spnCategory: TRzSpinEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 14
    end
    object spnLevel: TRzSpinEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 15
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 16
      Visible = False
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 292
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 312
      Width = 512
      Height = 81
      MaxLength = 320
      ScrollBars = ssVertical
      TabOrder = 17
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 404
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 18
    end
  end
end
