object frmOperatorDetails: TfrmOperatorDetails
  Left = 0
  Top = 0
  Caption = 'Operational'
  ClientHeight = 602
  ClientWidth = 536
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object sbxDetails: TScrollBox
    Left = 0
    Top = 0
    Width = 536
    Height = 602
    HorzScrollBar.Visible = False
    VertScrollBar.Margin = 8
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 0
    object lblSectionReservation: TLabel
      Tag = 12757
      Left = 8
      Top = 8
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Reservation Details'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionReservation: TBevel
      Left = 8
      Top = 30
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldClientCountry: TLabel
      Tag = 10664
      Left = 8
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Country'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldClientLanguage: TLabel
      Tag = 22039
      Left = 135
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Client Language'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldCurrency: TLabel
      Tag = 10845
      Left = 262
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Currency Unit'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldApiLanguage: TLabel
      Tag = 22043
      Left = 389
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Api Language'
      EllipsisPosition = epEndEllipsis
    end
    object lkpClientCountry: TButtonedEdit
      Left = 8
      Top = 60
      Width = 115
      Height = 25
      TabOrder = 0
    end
    object lkpClientLanguage: TButtonedEdit
      Left = 135
      Top = 60
      Width = 115
      Height = 25
      TabOrder = 1
    end
    object lkpCurrency: TButtonedEdit
      Left = 262
      Top = 60
      Width = 115
      Height = 25
      TabOrder = 2
    end
    object lkpApiLanguage: TButtonedEdit
      Left = 389
      Top = 60
      Width = 115
      Height = 25
      TabOrder = 3
    end
    object lblFieldServiceType: TLabel
      Tag = 10684
      Left = 8
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Service Type'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldReservationStatus: TLabel
      Tag = 11375
      Left = 135
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Reservation Status'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldSalesType: TLabel
      Tag = 15934
      Left = 262
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Sales Type'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldApplicationType: TLabel
      Tag = 14127
      Left = 389
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Applying Method'
      EllipsisPosition = epEndEllipsis
    end
    object lkpServiceType: TButtonedEdit
      Left = 8
      Top = 116
      Width = 115
      Height = 25
      TabOrder = 4
    end
    object lkpReservationStatus: TButtonedEdit
      Left = 135
      Top = 116
      Width = 115
      Height = 25
      TabOrder = 5
    end
    object lkpSalesType: TButtonedEdit
      Left = 262
      Top = 116
      Width = 115
      Height = 25
      TabOrder = 6
    end
    object lkpApplicationType: TButtonedEdit
      Left = 389
      Top = 116
      Width = 115
      Height = 25
      TabOrder = 7
    end
    object lblFieldContractUsage: TLabel
      Tag = 13805
      Left = 8
      Top = 152
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Contract Usage'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldTransferPolicy: TLabel
      Tag = 23243
      Left = 135
      Top = 152
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Transfer Policy'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldTransferHotel: TLabel
      Tag = 11612
      Left = 262
      Top = 152
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Transfer Hotel'
      EllipsisPosition = epEndEllipsis
    end
    object lkpContractUsage: TButtonedEdit
      Left = 8
      Top = 172
      Width = 115
      Height = 25
      TabOrder = 8
    end
    object lkpTransferPolicy: TButtonedEdit
      Left = 135
      Top = 172
      Width = 115
      Height = 25
      TabOrder = 9
    end
    object lkpTransferHotel: TButtonedEdit
      Left = 262
      Top = 172
      Width = 242
      Height = 25
      TabOrder = 10
    end
    object lblFieldFlightOnly: TLabel
      Tag = 10668
      Left = 8
      Top = 208
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Flight Only'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldRoundTrip: TLabel
      Tag = 13899
      Left = 262
      Top = 208
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Round Trip'
      EllipsisPosition = epEndEllipsis
    end
    object lkpFlightOnly: TButtonedEdit
      Left = 8
      Top = 228
      Width = 242
      Height = 25
      TabOrder = 11
    end
    object lkpRoundTrip: TButtonedEdit
      Left = 262
      Top = 228
      Width = 242
      Height = 25
      TabOrder = 12
    end
    object lblFieldMarkets: TLabel
      Tag = 10547
      Left = 8
      Top = 264
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Markets'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldCurrencies: TLabel
      Tag = 10530
      Left = 262
      Top = 264
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Currency Units'
      EllipsisPosition = epEndEllipsis
    end
    object lstMarkets: TButtonedEdit
      Left = 8
      Top = 284
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 13
    end
    object lstCurrencies: TButtonedEdit
      Left = 262
      Top = 284
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 14
    end
    object lblFieldLanguages: TLabel
      Tag = 10542
      Left = 8
      Top = 320
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Languages'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldOperators: TLabel
      Tag = 14632
      Left = 262
      Top = 320
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Tour Operators'
      EllipsisPosition = epEndEllipsis
    end
    object lstLanguages: TButtonedEdit
      Left = 8
      Top = 340
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 15
    end
    object lstOperators: TButtonedEdit
      Left = 262
      Top = 340
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 16
    end
    object lblSectionPayment: TLabel
      Tag = 12397
      Left = 8
      Top = 388
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Payment'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionPayment: TBevel
      Left = 8
      Top = 410
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldPaymentMethod: TLabel
      Tag = 13913
      Left = 8
      Top = 420
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Payment Type'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldPaymentDayType: TLabel
      Tag = 13921
      Left = 135
      Top = 420
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Payment Day Type'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldPaymentDay: TLabel
      Tag = 13917
      Left = 262
      Top = 420
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Payment Day'
      EllipsisPosition = epEndEllipsis
    end
    object lkpPaymentMethod: TButtonedEdit
      Left = 8
      Top = 440
      Width = 115
      Height = 25
      TabOrder = 17
    end
    object lkpPaymentDayType: TButtonedEdit
      Left = 135
      Top = 440
      Width = 115
      Height = 25
      TabOrder = 18
    end
    object spnPaymentDay: TRzSpinEdit
      Left = 262
      Top = 440
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 19
    end
    object lblSectionPax: TLabel
      Tag = 20009
      Left = 8
      Top = 488
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Pax Counts'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionPax: TBevel
      Left = 8
      Top = 510
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldMale: TLabel
      Tag = 10677
      Left = 8
      Top = 520
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Male'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldFemale: TLabel
      Tag = 10674
      Left = 135
      Top = 520
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Female'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldChild: TLabel
      Tag = 10675
      Left = 262
      Top = 520
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Child'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldInfant: TLabel
      Tag = 10676
      Left = 389
      Top = 520
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Infant'
      EllipsisPosition = epEndEllipsis
    end
    object spnMale: TRzSpinEdit
      Left = 8
      Top = 540
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 20
    end
    object spnFemale: TRzSpinEdit
      Left = 135
      Top = 540
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 21
    end
    object spnChild: TRzSpinEdit
      Left = 262
      Top = 540
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 22
    end
    object spnInfant: TRzSpinEdit
      Left = 389
      Top = 540
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 23
    end
    object lblFieldChildAgeMax: TLabel
      Tag = 11540
      Left = 8
      Top = 576
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Child Age'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldInfantAge: TLabel
      Tag = 11541
      Left = 135
      Top = 576
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Infant Age'
      EllipsisPosition = epEndEllipsis
    end
    object numChildAgeMax: TEdit
      Left = 8
      Top = 596
      Width = 115
      Height = 25
      MaxLength = 6
      TabOrder = 24
    end
    object numInfantAge: TEdit
      Left = 135
      Top = 596
      Width = 115
      Height = 25
      MaxLength = 6
      TabOrder = 25
    end
    object chkChildAllowed: TCheckBox
      Tag = 11162
      Left = 8
      Top = 632
      Width = 242
      Height = 17
      Caption = 'Child Allowed'
      TabOrder = 26
    end
    object chkInfantAllowed: TCheckBox
      Tag = 11161
      Left = 262
      Top = 632
      Width = 242
      Height = 17
      Caption = 'Infant Allowed'
      TabOrder = 27
    end
    object lblSectionOptions: TLabel
      Tag = 12493
      Left = 8
      Top = 672
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Options'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionOptions: TBevel
      Left = 8
      Top = 694
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldStdNights: TLabel
      Tag = 23908
      Left = 8
      Top = 704
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Standard Nights'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldMinStay: TLabel
      Tag = 14098
      Left = 135
      Top = 704
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Minimum Nights'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldMaxStay: TLabel
      Tag = 14099
      Left = 262
      Top = 704
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Maximum Nights'
      EllipsisPosition = epEndEllipsis
    end
    object spnStdNights: TRzSpinEdit
      Left = 8
      Top = 724
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 28
    end
    object spnMinStay: TRzSpinEdit
      Left = 135
      Top = 724
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 29
    end
    object spnMaxStay: TRzSpinEdit
      Left = 262
      Top = 724
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 30
    end
    object lblFieldMinRoom: TLabel
      Tag = 22040
      Left = 8
      Top = 760
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Min Rooms'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldMaxRoom: TLabel
      Tag = 12466
      Left = 135
      Top = 760
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Rooms'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldNameMin: TLabel
      Tag = 23909
      Left = 262
      Top = 760
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Min Chars'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldNameMax: TLabel
      Tag = 22042
      Left = 389
      Top = 760
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Chars'
      EllipsisPosition = epEndEllipsis
    end
    object spnMinRoom: TRzSpinEdit
      Left = 8
      Top = 780
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 31
    end
    object spnMaxRoom: TRzSpinEdit
      Left = 135
      Top = 780
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 32
    end
    object spnNameMin: TRzSpinEdit
      Left = 262
      Top = 780
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 33
    end
    object spnNameMax: TRzSpinEdit
      Left = 389
      Top = 780
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 34
    end
    object chkNameCorrection: TCheckBox
      Tag = 22041
      Left = 8
      Top = 816
      Width = 242
      Height = 17
      Caption = 'Name Correction'
      TabOrder = 35
    end
    object chkAutoNumbering: TCheckBox
      Tag = 10603
      Left = 262
      Top = 816
      Width = 242
      Height = 17
      Caption = 'Auto Numbering'
      TabOrder = 36
    end
    object chkBookingVoucherNum: TCheckBox
      Tag = 22045
      Left = 8
      Top = 844
      Width = 242
      Height = 17
      Caption = 'Booking = Voucher No'
      TabOrder = 37
    end
    object chkInvoiceToClient: TCheckBox
      Tag = 22044
      Left = 262
      Top = 844
      Width = 242
      Height = 17
      Caption = 'Invoice To Client'
      TabOrder = 38
    end
    object chkSalesOffices: TCheckBox
      Tag = 10683
      Left = 8
      Top = 872
      Width = 242
      Height = 17
      Caption = 'Sales Offices'
      TabOrder = 39
    end
    object chkPrintInfo: TCheckBox
      Tag = 12890
      Left = 262
      Top = 872
      Width = 242
      Height = 17
      Caption = 'Print Additional Info'
      TabOrder = 40
    end
    object chkPrintInfoMain: TCheckBox
      Tag = 12891
      Left = 8
      Top = 900
      Width = 242
      Height = 17
      Caption = 'Print Main Operator Only'
      TabOrder = 41
    end
  end
end
