object frmContractReports: TfrmContractReports
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Contract Reports'
  ClientHeight = 640
  ClientWidth = 1280
  Color = clBtnFace
  Constraints.MinHeight = 420
  Constraints.MinWidth = 1180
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
    Height = 111
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblStay: TLabel
      Left = 16
      Top = 81
      Width = 124
      Height = 17
      AutoSize = False
      Caption = 'Stay Between'
      EllipsisPosition = epEndEllipsis
    end
    object lblSale: TLabel
      Left = 410
      Top = 81
      Width = 96
      Height = 17
      AutoSize = False
      Caption = 'Sale Between'
      EllipsisPosition = epEndEllipsis
    end
    object lblSigned: TLabel
      Left = 776
      Top = 81
      Width = 156
      Height = 17
      AutoSize = False
      Caption = 'Signed Since'
      EllipsisPosition = epEndEllipsis
    end
    object cmbReport: TComboBox
      Left = 16
      Top = 8
      Width = 200
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      OnChange = cmbReportChange
      TabOrder = 0
    end
    object edtSearch: TEdit
      Left = 224
      Top = 8
      Width = 180
      Height = 25
      TabOrder = 1
    end
    object cmbSeason: TComboBox
      Left = 412
      Top = 8
      Width = 150
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 2
    end
    object cmbOperator: TComboBox
      Left = 570
      Top = 8
      Width = 190
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 3
    end
    object cmbGroup: TComboBox
      Left = 768
      Top = 8
      Width = 210
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 4
    end
    object cmbRegion: TComboBox
      Left = 986
      Top = 8
      Width = 150
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 5
    end
    object cmbUsage: TComboBox
      Left = 1144
      Top = 8
      Width = 120
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 6
    end
    object cmbStatus: TComboBox
      Left = 16
      Top = 43
      Width = 200
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 7
    end
    object cmbCategory: TComboBox
      Left = 224
      Top = 43
      Width = 180
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 8
    end
    object cmbBoard: TComboBox
      Left = 412
      Top = 43
      Width = 150
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 9
    end
    object cmbCurrency: TComboBox
      Left = 570
      Top = 43
      Width = 190
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 10
    end
    object cmbMarket: TComboBox
      Left = 768
      Top = 43
      Width = 210
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 11
    end
    object cmbSort: TComboBox
      Left = 986
      Top = 43
      Width = 278
      Height = 25
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 12
    end
    object dtpStayFrom: TDateTimePicker
      Left = 144
      Top = 78
      Width = 120
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      ShowCheckbox = True
      TabOrder = 13
    end
    object dtpStayTo: TDateTimePicker
      Left = 272
      Top = 78
      Width = 120
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      ShowCheckbox = True
      TabOrder = 14
    end
    object dtpSaleFrom: TDateTimePicker
      Left = 510
      Top = 78
      Width = 120
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      ShowCheckbox = True
      TabOrder = 15
    end
    object dtpSaleTo: TDateTimePicker
      Left = 638
      Top = 78
      Width = 120
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      ShowCheckbox = True
      TabOrder = 16
    end
    object dtpSignedFrom: TDateTimePicker
      Left = 936
      Top = 78
      Width = 120
      Height = 25
      Date = 46383.000000000000000000
      Time = 46383.000000000000000000
      ShowCheckbox = True
      TabOrder = 17
    end
    object btnShow: TButton
      Left = 1072
      Top = 77
      Width = 92
      Height = 27
      Caption = 'Show'
      Default = True
      TabOrder = 18
      OnClick = btnShowClick
    end
    object btnExcel: TButton
      Left = 1172
      Top = 77
      Width = 92
      Height = 27
      Caption = 'Excel'
      TabOrder = 19
      OnClick = btnExcelClick
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 111
    Width = 1280
    Height = 475
    Align = alClient
    BorderStyle = bsNone
    ColCount = 11
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
    OnDblClick = btnOpenClick
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 586
    Width = 1280
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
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
