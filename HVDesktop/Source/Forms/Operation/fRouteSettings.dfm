object frmRouteSettings: TfrmRouteSettings
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Airport Region Settings'
  ClientHeight = 640
  ClientWidth = 1100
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
    Width = 1100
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
      Width = 476
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 990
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
    Width = 550
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlOwners: TPanel
      Left = 0
      Top = 0
      Width = 500
      Height = 230
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object grdOwners: TStringGrid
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
    object pnlRegions: TPanel
      Left = 0
      Top = 0
      Width = 500
      Height = 354
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object pnlRegionTools: TPanel
        Left = 0
        Top = 0
        Width = 400
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object btnRegionDelete: TButton
          Tag = 22556
          Left = 8
          Top = 6
          Width = 120
          Height = 27
          Caption = 'Delete from list'
          TabOrder = 0
          OnClick = btnDeleteClick
        end
        object chkOtherCity: TCheckBox
          Left = 140
          Top = 10
          Width = 130
          Height = 19
          Caption = 'Different city'
          TabOrder = 1
        end
        object btnRegionAdd: TButton
          Tag = 10223
          Left = 280
          Top = 6
          Width = 120
          Height = 27
          Caption = 'Add Region'
          TabOrder = 2
          OnClick = btnAddClick
        end
      end
      object grdRegions: TStringGrid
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
        TabOrder = 1
        OnDrawCell = grdDrawCell
        OnExit = grdExit
        OnGetEditText = grdGetEditText
        OnSelectCell = grdSelectCell
        OnSetEditText = grdSetEditText
      end
    end
  end
  object pnlRight: TPanel
    Left = 550
    Top = 56
    Width = 550
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlSubRegions: TPanel
      Left = 0
      Top = 0
      Width = 500
      Height = 292
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object pnlSubRegionTools: TPanel
        Left = 0
        Top = 0
        Width = 400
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
        object btnSubRegionAdd: TButton
          Tag = 23134
          Left = 140
          Top = 6
          Width = 130
          Height = 27
          Caption = 'Add Sub Region'
          TabOrder = 1
          OnClick = btnAddClick
        end
      end
      object grdSubRegions: TStringGrid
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
        TabOrder = 1
        OnDrawCell = grdDrawCell
        OnExit = grdExit
        OnGetEditText = grdGetEditText
        OnSelectCell = grdSelectCell
        OnSetEditText = grdSetEditText
      end
    end
    object pnlHotels: TPanel
      Left = 0
      Top = 0
      Width = 500
      Height = 292
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object pnlHotelTools: TPanel
        Left = 0
        Top = 0
        Width = 400
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object btnHotelDelete: TButton
          Tag = 22556
          Left = 8
          Top = 6
          Width = 120
          Height = 27
          Caption = 'Delete from list'
          TabOrder = 0
          OnClick = btnDeleteClick
        end
        object btnHotelAdd: TButton
          Tag = 10224
          Left = 140
          Top = 6
          Width = 120
          Height = 27
          Caption = 'Add Hotel'
          TabOrder = 1
          OnClick = btnAddClick
        end
      end
      object grdHotels: TStringGrid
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
        TabOrder = 1
        OnDrawCell = grdDrawCell
        OnExit = grdExit
        OnGetEditText = grdGetEditText
        OnSelectCell = grdSelectCell
        OnSetEditText = grdSetEditText
      end
    end
  end
end
