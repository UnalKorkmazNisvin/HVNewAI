object frmPickUpTimes: TfrmPickUpTimes
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Pick Up Times'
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
    Width = 312
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object grdTours: TStringGrid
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
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goTabs]
      TabOrder = 0
      OnDrawCell = grdDrawCell
      OnExit = grdExit
      OnGetEditText = grdGetEditText
      OnSelectCell = grdSelectCell
      OnSetEditText = grdSetEditText
    end
  end
  object pnlRight: TPanel
    Left = 792
    Top = 56
    Width = 408
    Height = 584
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 3
    object pnlHotelTools: TPanel
      Left = 0
      Top = 0
      Width = 408
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object btnHotelDelete: TButton
        Tag = 22556
        Left = 8
        Top = 6
        Width = 130
        Height = 27
        Caption = 'Delete from list'
        TabOrder = 0
        OnClick = btnDeleteClick
      end
      object btnHotelAdd: TButton
        Tag = 10224
        Left = 270
        Top = 6
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Add Hotel'
        TabOrder = 1
        OnClick = btnAddClick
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
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goTabs]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnExit = grdExit
      OnGetEditText = grdGetEditText
      OnSelectCell = grdSelectCell
      OnSetEditText = grdSetEditText
    end
  end
  object pnlCenter: TPanel
    Left = 312
    Top = 56
    Width = 480
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlSubRegionTools: TPanel
      Left = 0
      Top = 0
      Width = 480
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object btnSubRegionDelete: TButton
        Tag = 22556
        Left = 8
        Top = 6
        Width = 120
        Height = 27
        Caption = 'Delete from list'
        TabOrder = 0
        OnClick = btnDeleteClick
      end
      object btnCopy: TButton
        Tag = 23110
        Left = 136
        Top = 6
        Width = 100
        Height = 27
        Caption = 'Copy'
        TabOrder = 1
        OnClick = btnAddClick
      end
      object btnRegionAdd: TButton
        Tag = 10223
        Left = 244
        Top = 6
        Width = 110
        Height = 27
        Caption = 'Add Region'
        TabOrder = 2
        OnClick = btnAddClick
      end
      object btnSubRegionAdd: TButton
        Tag = 23134
        Left = 362
        Top = 6
        Width = 110
        Height = 27
        Caption = 'Add Sub Region'
        TabOrder = 3
        OnClick = btnAddClick
      end
    end
    object grdSubRegions: TStringGrid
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
      Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goTabs]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnExit = grdExit
      OnGetEditText = grdGetEditText
      OnSelectCell = grdSelectCell
      OnSetEditText = grdSetEditText
    end
  end
end
