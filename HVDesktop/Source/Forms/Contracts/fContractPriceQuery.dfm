object frmContractPriceQuery: TfrmContractPriceQuery
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Price Query'
  ClientHeight = 700
  ClientWidth = 1280
  Color = clBtnFace
  Constraints.MinHeight = 520
  Constraints.MinWidth = 1296
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnResize = FormResize
  TextHeight = 17
  object pnlFilter: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 78
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblArrival: TLabel
      Left = 640
      Top = 11
      Width = 84
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Arrival Date'
      EllipsisPosition = epEndEllipsis
    end
    object lblDeparture: TLabel
      Left = 850
      Top = 11
      Width = 92
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Departure Date'
      EllipsisPosition = epEndEllipsis
    end
    object lblSold: TLabel
      Left = 1068
      Top = 11
      Width = 80
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Sales Date'
      EllipsisPosition = epEndEllipsis
    end
    object lblRooms: TLabel
      Left = 16
      Top = 46
      Width = 104
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Number of Rooms'
      EllipsisPosition = epEndEllipsis
    end
    object lblAdult: TLabel
      Left = 166
      Top = 46
      Width = 60
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Adult'
      EllipsisPosition = epEndEllipsis
    end
    object lblAdultAges: TLabel
      Left = 272
      Top = 46
      Width = 104
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Adult Ages'
      EllipsisPosition = epEndEllipsis
    end
    object lblChildAges: TLabel
      Left = 472
      Top = 46
      Width = 90
      Height = 17
      Alignment = taRightJustify
      AutoSize = False
      Caption = 'Child Ages'
      EllipsisPosition = epEndEllipsis
    end
    object cmbHotel: TComboBox
      Left = 16
      Top = 8
      Width = 300
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 0
    end
    object cmbOperator: TComboBox
      Left = 324
      Top = 8
      Width = 170
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 1
    end
    object cmbBoard: TComboBox
      Left = 502
      Top = 8
      Width = 134
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 2
    end
    object dtpArrival: TDateTimePicker
      Left = 728
      Top = 8
      Width = 112
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      OnChange = dtpArrivalChange
      TabOrder = 3
    end
    object dtpDeparture: TDateTimePicker
      Left = 946
      Top = 8
      Width = 112
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      TabOrder = 4
    end
    object dtpSold: TDateTimePicker
      Left = 1152
      Top = 8
      Width = 112
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      TabOrder = 5
    end
    object edtRooms: TEdit
      Left = 124
      Top = 43
      Width = 36
      Height = 25
      MaxLength = 2
      NumbersOnly = True
      Text = '1'
      TabOrder = 6
    end
    object edtAdult: TEdit
      Left = 230
      Top = 43
      Width = 36
      Height = 25
      MaxLength = 2
      NumbersOnly = True
      Text = '2'
      TabOrder = 7
    end
    object edtAdultAges: TEdit
      Left = 380
      Top = 43
      Width = 90
      Height = 25
      MaxLength = 100
      TabOrder = 8
    end
    object edtChildAges: TEdit
      Left = 566
      Top = 43
      Width = 90
      Height = 25
      MaxLength = 100
      TabOrder = 9
    end
    object chkHoneymoon: TCheckBox
      Left = 672
      Top = 45
      Width = 140
      Height = 21
      Caption = 'Honeymooner'
      TabOrder = 10
    end
    object chkCompanyCard: TCheckBox
      Left = 816
      Top = 45
      Width = 140
      Height = 21
      Caption = 'Company Card'
      TabOrder = 11
    end
    object chkExpedient: TCheckBox
      Left = 960
      Top = 45
      Width = 200
      Height = 21
      Caption = 'Expedient Reduction'
      TabOrder = 12
    end
    object btnShow: TButton
      Left = 1172
      Top = 42
      Width = 92
      Height = 27
      Caption = 'Show'
      Default = True
      TabOrder = 13
      OnClick = btnShowClick
    end
  end
  object grdOffers: TDrawGrid
    Left = 0
    Top = 78
    Width = 1280
    Height = 313
    Align = alClient
    ColCount = 16
    BorderStyle = bsNone
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
    OnDblClick = btnOpenClick
  end
  object splDetail: TSplitter
    Cursor = crVSplit
    Left = 0
    Top = 391
    Width = 1280
    Height = 5
    Align = alBottom
    MinSize = 120
    OnMoved = FormResize
  end
  object pnlDetail: TPanel
    Left = 0
    Top = 396
    Width = 1280
    Height = 250
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object grdNights: TDrawGrid
      Left = 0
      Top = 0
      Width = 580
      Height = 250
      Align = alLeft
      ColCount = 6
      BorderStyle = bsNone
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
      TabOrder = 0
    end
    object splNights: TSplitter
      Left = 580
      Top = 0
      Width = 5
      Height = 250
      MinSize = 300
      OnMoved = FormResize
    end
    object grdActions: TDrawGrid
      Left = 585
      Top = 0
      Width = 695
      Height = 250
      Align = alClient
      ColCount = 11
      BorderStyle = bsNone
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
      TabOrder = 1
    end
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 646
    Width = 1280
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblInfo: TLabel
      Left = 16
      Top = 10
      Width = 984
      Height = 34
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
    object btnOpen: TButton
      Left = 1024
      Top = 12
      Width = 124
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Open Contract'
      TabOrder = 0
      OnClick = btnOpenClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1156
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
