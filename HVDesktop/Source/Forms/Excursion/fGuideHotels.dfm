object frmGuideHotels: TfrmGuideHotels
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Guides Hotels'
  ClientHeight = 640
  ClientWidth = 1200
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnResize = FormResize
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
  object pnlLeft: TPanel
    Left = 0
    Top = 56
    Width = 288
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object grdGuides: TStringGrid
      Left = 0
      Top = 0
      Width = 400
      Height = 200
      Align = alClient
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 24
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
      TabOrder = 0
      OnDrawCell = grdDrawCell
      OnSelectCell = grdSelectCell
    end
  end
  object pnlRight: TPanel
    Left = 768
    Top = 56
    Width = 432
    Height = 584
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 3
    object pnlHotelTools: TPanel
      Left = 0
      Top = 0
      Width = 432
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object btnHotelDelete: TButton
        Tag = 22556
        Left = 8
        Top = 6
        Width = 100
        Height = 27
        Caption = 'Delete from list'
        TabOrder = 0
        OnClick = btnHotelDeleteClick
      end
      object btnRegionAdd: TButton
        Tag = 10223
        Left = 114
        Top = 6
        Width = 100
        Height = 27
        Caption = 'Add Region'
        TabOrder = 1
        OnClick = btnHotelAddClick
      end
      object btnSubRegionAdd: TButton
        Tag = 23134
        Left = 220
        Top = 6
        Width = 110
        Height = 27
        Caption = 'Add Sub Region'
        TabOrder = 2
        OnClick = btnHotelAddClick
      end
      object btnHotelAdd: TButton
        Tag = 10224
        Left = 336
        Top = 6
        Width = 90
        Height = 27
        Caption = 'Add Hotel'
        TabOrder = 3
        OnClick = btnHotelAddClick
      end
    end
    object grdHotels: TStringGrid
      Left = 0
      Top = 40
      Width = 400
      Height = 200
      Align = alClient
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 24
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnSelectCell = grdSelectCell
    end
  end
  object pnlCenter: TPanel
    Left = 288
    Top = 56
    Width = 480
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlPeriodEdit: TPanel
      Left = 0
      Top = 0
      Width = 480
      Height = 150
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblDateFrom: TLabel
        Left = 12
        Top = 12
        Width = 100
        Height = 17
        AutoSize = False
      end
      object dtpDateFrom: TDateTimePicker
        Left = 116
        Top = 8
        Width = 130
        Height = 25
        Date = 46362.000000000000000000
        Time = 46362.000000000000000000
        TabOrder = 0
      end
      object lblDateTo: TLabel
        Left = 260
        Top = 12
        Width = 100
        Height = 17
        AutoSize = False
      end
      object dtpDateTo: TDateTimePicker
        Left = 340
        Top = 8
        Width = 130
        Height = 25
        Date = 46362.000000000000000000
        Time = 46362.000000000000000000
        TabOrder = 1
      end
      object lblNotes: TLabel
        Left = 12
        Top = 46
        Width = 100
        Height = 17
        AutoSize = False
      end
      object edtNotes: TEdit
        Left = 116
        Top = 42
        Width = 354
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        MaxLength = 240
        TabOrder = 2
      end
      object btnPeriodAdd: TButton
        Tag = 10981
        Left = 12
        Top = 78
        Width = 100
        Height = 27
        Caption = 'Add'
        TabOrder = 3
        OnClick = btnPeriodClick
      end
      object btnPeriodUpdate: TButton
        Tag = 15298
        Left = 118
        Top = 78
        Width = 100
        Height = 27
        Caption = 'Update'
        TabOrder = 4
        OnClick = btnPeriodClick
      end
      object btnPeriodDelete: TButton
        Tag = 22585
        Left = 224
        Top = 78
        Width = 100
        Height = 27
        Caption = 'Delete'
        TabOrder = 5
        OnClick = btnPeriodClick
      end
      object btnPeriodCopy: TButton
        Tag = 23110
        Left = 330
        Top = 78
        Width = 100
        Height = 27
        Caption = 'Copy'
        TabOrder = 6
        OnClick = btnPeriodClick
      end
      object lblChanged: TLabel
        Left = 12
        Top = 118
        Width = 458
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
    end
    object pnlOperators: TPanel
      Left = 0
      Top = 400
      Width = 480
      Height = 184
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 2
      object grdOperators: TStringGrid
        Left = 0
        Top = 0
        Width = 400
        Height = 200
        Align = alClient
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 24
        FixedCols = 0
        RowCount = 2
        Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
        TabOrder = 0
        OnDrawCell = grdDrawCell
        OnSelectCell = grdSelectCell
      end
    end
    object grdPeriods: TStringGrid
      Left = 0
      Top = 150
      Width = 400
      Height = 200
      Align = alClient
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 24
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goRowSelect]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnSelectCell = grdSelectCell
    end
  end
end
