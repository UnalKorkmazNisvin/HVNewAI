inherited frmDefaultEdit: TfrmDefaultEdit
  Caption = 'Operation default'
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
    object lblFieldOrder: TLabel
      Tag = 12239
      Left = 24
      Top = 68
      Width = 40
      Height = 17
      Caption = 'Order'
    end
    object lblFieldParamID: TLabel
      Left = 155
      Top = 68
      Width = 72
      Height = 17
      Caption = 'Parameter'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 68
      Width = 40
      Height = 17
      Caption = 'Level'
    end
    object spnOrder: TRzSpinEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 2
    end
    object spnParamID: TRzSpinEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 3
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 4
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 5
    end
    object lblFieldTimeArrival: TLabel
      Left = 24
      Top = 124
      Width = 96
      Height = 17
      Caption = 'Arrival time'
    end
    object lblFieldMinuteArrival: TLabel
      Left = 155
      Top = 124
      Width = 119
      Height = 17
      Caption = 'Arrival minutes'
    end
    object lblFieldCodeArrival: TLabel
      Left = 286
      Top = 124
      Width = 96
      Height = 17
      Caption = 'Arrival code'
    end
    object lblFieldStatusArrival: TLabel
      Left = 417
      Top = 124
      Width = 112
      Height = 17
      Caption = 'Arrival status'
    end
    object edtTimeArrival: TEdit
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 6
    end
    object spnMinuteArrival: TRzSpinEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 7
    end
    object edtCodeArrival: TEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      Text = 'A'
      TabOrder = 8
    end
    object spnStatusArrival: TRzSpinEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      TabOrder = 9
    end
    object lblFieldTimeDeparture: TLabel
      Left = 24
      Top = 180
      Width = 112
      Height = 17
      Caption = 'Departure time'
    end
    object lblFieldMinuteDeparture: TLabel
      Left = 155
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Departure minutes'
    end
    object lblFieldCodeDeparture: TLabel
      Left = 286
      Top = 180
      Width = 112
      Height = 17
      Caption = 'Departure code'
    end
    object lblFieldStatusDeparture: TLabel
      Left = 417
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Departure status'
    end
    object edtTimeDeparture: TEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 10
    end
    object spnMinuteDeparture: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 11
    end
    object edtCodeDeparture: TEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      MaxLength = 5
      Text = 'D'
      TabOrder = 12
    end
    object spnStatusDeparture: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      TabOrder = 13
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 14
      Visible = False
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 236
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 256
      Width = 512
      Height = 81
      MaxLength = 320
      ScrollBars = ssVertical
      TabOrder = 15
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 16
    end
  end
end
