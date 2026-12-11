object frmCocktails: TfrmCocktails
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Cocktail Times'
  ClientHeight = 640
  ClientWidth = 1200
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1200
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 460
      Height = 25
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblInfo: TLabel
      Left = 500
      Top = 20
      Width = 576
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 1090
      Top = 14
      Width = 90
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
  end
  object pnlFilter: TPanel
    Left = 0
    Top = 56
    Width = 1200
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblGuide: TLabel
      Left = 24
      Top = 12
      Width = 100
      Height = 17
      AutoSize = False
    end
    object cmbGuide: TComboBox
      Left = 128
      Top = 8
      Width = 260
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 0
      OnChange = cmbGuideChange
    end
    object lblDate: TLabel
      Left = 408
      Top = 12
      Width = 100
      Height = 17
      AutoSize = False
    end
    object dtpDate: TDateTimePicker
      Left = 512
      Top = 8
      Width = 130
      Height = 25
      Date = 46362.000000000000000000
      Time = 46362.000000000000000000
      TabOrder = 1
      OnChange = dtpDateChange
    end
    object lblSearch: TLabel
      Left = 664
      Top = 12
      Width = 60
      Height = 17
      AutoSize = False
    end
    object edtSearch: TEdit
      Left = 728
      Top = 8
      Width = 220
      Height = 25
      TabOrder = 2
      OnChange = edtSearchChange
    end
    object chkAllHotels: TCheckBox
      Left = 964
      Top = 10
      Width = 200
      Height = 21
      Caption = 'All Hotels'
      TabOrder = 3
      OnClick = chkAllHotelsClick
    end
  end
  object pnlLeft: TPanel
    Left = 0
    Top = 100
    Width = 560
    Height = 540
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 2
    object pnlLangsHeader: TPanel
      Left = 0
      Top = 0
      Width = 560
      Height = 44
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblCocktails: TLabel
        Left = 24
        Top = 12
        Width = 140
        Height = 17
        AutoSize = False
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object btnAdd: TButton
        Tag = 10981
        Left = 168
        Top = 8
        Width = 90
        Height = 27
        Caption = 'Add'
        TabOrder = 0
        OnClick = btnAddClick
      end
      object btnUpdate: TButton
        Tag = 15298
        Left = 264
        Top = 8
        Width = 90
        Height = 27
        Caption = 'Update'
        TabOrder = 1
        OnClick = btnUpdateClick
      end
      object btnDelete: TButton
        Tag = 22585
        Left = 360
        Top = 8
        Width = 90
        Height = 27
        Caption = 'Delete'
        TabOrder = 2
        OnClick = btnDeleteClick
      end
      object lblDays: TLabel
        Left = 464
        Top = 12
        Width = 40
        Height = 17
        AutoSize = False
      end
      object edtDays: TEdit
        Left = 506
        Top = 8
        Width = 30
        Height = 25
        NumbersOnly = True
        ReadOnly = True
        TabOrder = 3
        Text = '1'
      end
      object udDays: TUpDown
        Left = 536
        Top = 8
        Width = 16
        Height = 25
        Associate = edtDays
        Max = 9
        Position = 1
        TabOrder = 4
      end
    end
    object grdLangs: TStringGrid
      Left = 0
      Top = 44
      Width = 560
      Height = 496
      Align = alClient
      ColCount = 4
      DefaultDrawing = False
      DefaultRowHeight = 24
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goTabs, goAlwaysShowEditor]
      TabOrder = 1
      OnDrawCell = grdLangsDrawCell
      OnSelectCell = grdLangsSelectCell
    end
  end
  object splMain: TSplitter
    Left = 560
    Top = 100
    Width = 5
    Height = 540
  end
  object pnlRight: TPanel
    Left = 565
    Top = 100
    Width = 635
    Height = 540
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 3
    object lblHotels: TLabel
      Left = 0
      Top = 0
      Width = 635
      Height = 30
      Align = alTop
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      Layout = tlCenter
      ParentFont = False
    end
    object grdHotels: TStringGrid
      Left = 0
      Top = 30
      Width = 635
      Height = 510
      Align = alClient
      ColCount = 4
      DefaultDrawing = False
      DefaultRowHeight = 24
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
      TabOrder = 0
      OnDrawCell = grdHotelsDrawCell
      OnSelectCell = grdHotelsSelectCell
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 400
    OnTimer = tmrSearchTimer
    Left = 1120
    Top = 560
  end
end
