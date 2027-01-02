object frmTourPrices: TfrmTourPrices
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Tour Prices'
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
    Width = 400
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlPromotions: TPanel
      Left = 0
      Top = 384
      Width = 400
      Height = 200
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 1
      object pnlPromotionsTools: TPanel
        Left = 0
        Top = 0
        Width = 400
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblPromotions: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnPromotionsNew: TButton
          Tag = 10612
          Left = 150
          Top = 6
          Width = 70
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'New'
          TabOrder = 0
          OnClick = btnRecordClick
        end
        object btnPromotionsEdit: TButton
          Left = 226
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Edit'
          TabOrder = 1
          OnClick = btnRecordClick
        end
        object btnPromotionsDelete: TButton
          Tag = 10216
          Left = 312
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 2
          OnClick = btnDeleteClick
        end
      end
      object grdPromotions: TDrawGrid
        Left = 0
        Top = 40
        Width = 400
        Height = 160
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
    object pnlContracts: TPanel
      Left = 0
      Top = 0
      Width = 400
      Height = 384
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      object pnlContractsTools: TPanel
        Left = 0
        Top = 0
        Width = 400
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblContracts: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnContractsNew: TButton
          Tag = 10612
          Left = 150
          Top = 6
          Width = 70
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'New'
          TabOrder = 0
          OnClick = btnRecordClick
        end
        object btnContractsEdit: TButton
          Left = 226
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Edit'
          TabOrder = 1
          OnClick = btnRecordClick
        end
        object btnContractsDelete: TButton
          Tag = 10216
          Left = 312
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 2
          OnClick = btnDeleteClick
        end
      end
      object grdContracts: TDrawGrid
        Left = 0
        Top = 40
        Width = 400
        Height = 344
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
  end
  object pnlRight: TPanel
    Left = 920
    Top = 56
    Width = 280
    Height = 584
    Align = alRight
    BevelOuter = bvNone
    Padding.Left = 12
    TabOrder = 3
    object pnlPromoShares: TPanel
      Left = 0
      Top = 384
      Width = 280
      Height = 200
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 1
      object pnlPromoSharesTools: TPanel
        Left = 0
        Top = 0
        Width = 280
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblPromoShares: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnPromoSharesAdd: TButton
          Tag = 10981
          Left = 86
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add'
          TabOrder = 0
          OnClick = btnAddClick
        end
        object btnPromoSharesDelete: TButton
          Tag = 10216
          Left = 192
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 1
          OnClick = btnDeleteClick
        end
      end
      object grdPromoShares: TDrawGrid
        Left = 0
        Top = 40
        Width = 280
        Height = 160
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
    object pnlShares: TPanel
      Left = 0
      Top = 0
      Width = 280
      Height = 384
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      object pnlSharesTools: TPanel
        Left = 0
        Top = 0
        Width = 280
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblShares: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnSharesAdd: TButton
          Tag = 10981
          Left = 86
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add'
          TabOrder = 0
          OnClick = btnAddClick
        end
        object btnSharesDelete: TButton
          Tag = 10216
          Left = 192
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 1
          OnClick = btnDeleteClick
        end
      end
      object grdShares: TDrawGrid
        Left = 0
        Top = 40
        Width = 280
        Height = 344
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
  end
  object pnlCenter: TPanel
    Left = 400
    Top = 56
    Width = 520
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    Padding.Left = 12
    TabOrder = 2
    object pnlPromoPrices: TPanel
      Left = 0
      Top = 384
      Width = 520
      Height = 200
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 1
      object pnlPromoPricesTools: TPanel
        Left = 0
        Top = 0
        Width = 520
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblPromoPrices: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnPromoPricesAdd: TButton
          Tag = 10981
          Left = 114
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add'
          TabOrder = 0
          OnClick = btnAddClick
        end
        object btnPromoPricesRegion: TButton
          Tag = 10223
          Left = 220
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add Region'
          TabOrder = 1
          OnClick = btnAddClick
        end
        object btnPromoPricesAll: TButton
          Tag = 10221
          Left = 326
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add All'
          TabOrder = 2
          OnClick = btnAddAllClick
        end
        object btnPromoPricesDelete: TButton
          Tag = 10216
          Left = 432
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 3
          OnClick = btnDeleteClick
        end
      end
      object grdPromoPrices: TDrawGrid
        Left = 0
        Top = 40
        Width = 520
        Height = 160
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
    object pnlPrices: TPanel
      Left = 0
      Top = 0
      Width = 520
      Height = 384
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      object pnlPricesTools: TPanel
        Left = 0
        Top = 0
        Width = 520
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblPrices: TLabel
          Left = 8
          Top = 12
          Width = 130
          Height = 17
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -13
          Font.Name = 'Segoe UI Semibold'
          Font.Style = []
          ParentFont = False
        end
        object btnPricesAdd: TButton
          Tag = 10981
          Left = 114
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add'
          TabOrder = 0
          OnClick = btnAddClick
        end
        object btnPricesRegion: TButton
          Tag = 10223
          Left = 220
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add Region'
          TabOrder = 1
          OnClick = btnAddClick
        end
        object btnPricesAll: TButton
          Tag = 10221
          Left = 326
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add All'
          TabOrder = 2
          OnClick = btnAddAllClick
        end
        object btnPricesDelete: TButton
          Tag = 10216
          Left = 432
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 3
          OnClick = btnDeleteClick
        end
      end
      object grdPrices: TDrawGrid
        Left = 0
        Top = 40
        Width = 520
        Height = 344
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 2
        Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
        TabOrder = 1
      end
    end
  end
end
