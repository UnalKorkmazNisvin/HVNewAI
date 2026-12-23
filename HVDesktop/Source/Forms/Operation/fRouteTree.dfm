object frmRouteTree: TfrmRouteTree
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Route Settings'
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
  object splOwners: TSplitter
    Left = 240
    Top = 56
    Width = 5
    Height = 584
    OnMoved = splOwnersMoved
  end
  object splHotels: TSplitter
    Left = 830
    Top = 56
    Width = 5
    Height = 584
    Align = alRight
    OnMoved = splHotelsMoved
  end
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
      Width = 630
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 1144
      Top = 12
      Width = 36
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
  end
  object pnlOwners: TPanel
    Left = 0
    Top = 56
    Width = 240
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlOwnerSearch: TPanel
      Left = 0
      Top = 0
      Width = 240
      Height = 41
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object edtOwnerSearch: TEdit
        Tag = 19060
        Left = 8
        Top = 8
        Width = 224
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        TabOrder = 0
        TextHint = 'Search'
        OnChange = edtOwnerSearchChange
      end
    end
    object lstOwners: TListBox
      Left = 0
      Top = 41
      Width = 240
      Height = 543
      Style = lbOwnerDrawFixed
      Align = alClient
      BorderStyle = bsNone
      ItemHeight = 46
      TabOrder = 1
      OnClick = lstOwnersClick
      OnDrawItem = lstOwnersDrawItem
    end
  end
  object pnlHotels: TPanel
    Left = 835
    Top = 56
    Width = 365
    Height = 584
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 3
    object pnlHotelTools: TPanel
      Left = 0
      Top = 0
      Width = 365
      Height = 88
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblNode: TLabel
        Left = 8
        Top = 6
        Width = 349
        Height = 22
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -15
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object lblNodeInfo: TLabel
        Left = 8
        Top = 29
        Width = 349
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object btnHotelAdd: TButton
        Tag = 10224
        Left = 8
        Top = 52
        Width = 90
        Height = 27
        Caption = 'Add Hotel'
        TabOrder = 0
        OnClick = btnHotelAddClick
      end
      object btnHotelDelete: TButton
        Tag = 22556
        Left = 104
        Top = 52
        Width = 108
        Height = 27
        Caption = 'Delete from list'
        TabOrder = 1
        OnClick = btnHotelDeleteClick
      end
      object edtHotelSearch: TEdit
        Tag = 19060
        Left = 220
        Top = 53
        Width = 137
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        TabOrder = 2
        TextHint = 'Search'
        OnChange = edtHotelSearchChange
      end
    end
    object grdHotels: TStringGrid
      Left = 0
      Top = 88
      Width = 365
      Height = 496
      Align = alClient
      BorderStyle = bsNone
      ColCount = 2
      DefaultDrawing = False
      DefaultRowHeight = 28
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goTabs, goThumbTracking]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnExit = grdExit
      OnGetEditText = grdGetEditText
      OnKeyPress = grdKeyPress
      OnSelectCell = grdSelectCell
      OnSetEditText = grdSetEditText
    end
  end
  object pnlTree: TPanel
    Left = 245
    Top = 56
    Width = 585
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlTreeTools: TPanel
      Left = 0
      Top = 0
      Width = 585
      Height = 88
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblOwner: TLabel
        Left = 8
        Top = 6
        Width = 569
        Height = 22
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -15
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object lblOwnerInfo: TLabel
        Left = 8
        Top = 29
        Width = 569
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object btnRegionAdd: TButton
        Tag = 10223
        Left = 8
        Top = 52
        Width = 100
        Height = 27
        Caption = 'Add Region'
        TabOrder = 0
        OnClick = btnRegionAddClick
      end
      object chkOtherCity: TCheckBox
        Left = 116
        Top = 56
        Width = 110
        Height = 19
        Caption = 'Different city'
        TabOrder = 1
      end
      object btnSubRegionAdd: TButton
        Tag = 23134
        Left = 232
        Top = 52
        Width = 120
        Height = 27
        Caption = 'Add Sub Region'
        TabOrder = 2
        OnClick = btnSubRegionAddClick
      end
      object btnNodeDelete: TButton
        Tag = 22556
        Left = 358
        Top = 52
        Width = 108
        Height = 27
        Caption = 'Delete from list'
        TabOrder = 3
        OnClick = btnNodeDeleteClick
      end
    end
    object grdTree: TStringGrid
      Left = 0
      Top = 88
      Width = 585
      Height = 496
      Align = alClient
      BorderStyle = bsNone
      ColCount = 2
      DefaultDrawing = False
      DefaultRowHeight = 28
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goTabs, goThumbTracking]
      TabOrder = 1
      OnDrawCell = grdDrawCell
      OnExit = grdExit
      OnGetEditText = grdGetEditText
      OnKeyDown = grdTreeKeyDown
      OnKeyPress = grdKeyPress
      OnMouseUp = grdTreeMouseUp
      OnSelectCell = grdSelectCell
      OnSetEditText = grdSetEditText
    end
  end
end
