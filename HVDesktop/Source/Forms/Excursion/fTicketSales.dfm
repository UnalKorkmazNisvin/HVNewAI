object frmTicketSales: TfrmTicketSales
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Tickets'
  ClientHeight = 680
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
  object pnlTours: TPanel
    Left = 0
    Top = 56
    Width = 260
    Height = 424
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 2
    object grdTours: TDrawGrid
      Left = 0
      Top = 0
      Width = 260
      Height = 424
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
      TabOrder = 0
    end
  end
  object pnlSales: TPanel
    Left = 260
    Top = 56
    Width = 940
    Height = 424
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 3
    object pnlTools: TPanel
      Left = 0
      Top = 0
      Width = 1200
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblTotals: TLabel
        Left = 8
        Top = 12
        Width = 300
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
      object btnNew: TButton
        Left = 330
        Top = 6
        Width = 96
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'New Ticket'
        TabOrder = 0
        OnClick = btnTicketClick
      end
      object btnSameClients: TButton
        Left = 432
        Top = 6
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Same Clients'
        TabOrder = 1
        OnClick = btnTicketClick
      end
      object btnEdit: TButton
        Left = 568
        Top = 6
        Width = 80
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Edit'
        TabOrder = 2
        OnClick = btnTicketClick
      end
      object btnRecalculate: TButton
        Tag = 14671
        Left = 654
        Top = 6
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Recalculate'
        TabOrder = 3
        OnClick = btnRecalculateClick
      end
      object btnCancelTicket: TButton
        Left = 790
        Top = 6
        Width = 120
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Cancel Ticket'
        TabOrder = 4
        OnClick = btnCancelTicketClick
      end
      object btnSetActive: TButton
        Tag = 12963
        Left = 916
        Top = 6
        Width = 90
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Set Active'
        TabOrder = 5
        OnClick = btnSetActiveClick
      end
      object btnSetFree: TButton
        Left = 1012
        Top = 6
        Width = 110
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Set as Free'
        TabOrder = 6
        OnClick = btnSetFreeClick
      end
      object btnExcel: TButton
        Tag = 12974
        Left = 1128
        Top = 6
        Width = 64
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Excel'
        TabOrder = 7
        OnClick = btnExcelClick
      end
    end
    object tbcViews: TTabControl
      Left = 0
      Top = 40
      Width = 1200
      Height = 28
      Align = alTop
      TabOrder = 1
      OnChange = tbcViewsChange
    end
    object grdSales: TDrawGrid
      Left = 0
      Top = 68
      Width = 1200
      Height = 356
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
      TabOrder = 2
    end
  end
  object pnlBottom: TPanel
    Left = 0
    Top = 480
    Width = 1200
    Height = 200
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 4
    object pnlPaxes: TPanel
      Left = 0
      Top = 0
      Width = 690
      Height = 200
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      object pnlPaxTools: TPanel
        Left = 0
        Top = 0
        Width = 690
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblPaxes: TLabel
          Left = 8
          Top = 12
          Width = 200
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
        object btnPaxNew: TButton
          Tag = 10612
          Left = 330
          Top = 6
          Width = 70
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'New'
          TabOrder = 0
          OnClick = btnPaxClick
        end
        object btnPaxEdit: TButton
          Left = 406
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Edit'
          TabOrder = 1
          OnClick = btnPaxClick
        end
        object btnPaxDelete: TButton
          Tag = 10216
          Left = 492
          Top = 6
          Width = 80
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Remove'
          TabOrder = 2
          OnClick = btnPaxDeleteClick
        end
        object btnNoShow: TButton
          Tag = 10051
          Left = 578
          Top = 6
          Width = 100
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'No Show'
          TabOrder = 3
          OnClick = btnNoShowClick
        end
      end
      object grdPaxes: TDrawGrid
        Left = 0
        Top = 40
        Width = 690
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
    object pnlOther: TPanel
      Left = 690
      Top = 0
      Width = 510
      Height = 200
      Align = alRight
      BevelOuter = bvNone
      TabOrder = 1
      object pnlOtherTools: TPanel
        Left = 0
        Top = 0
        Width = 510
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblOther: TLabel
          Left = 8
          Top = 12
          Width = 480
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
      end
      object grdOther: TDrawGrid
        Left = 0
        Top = 40
        Width = 510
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
  end
end
