object frmTransferPlans: TfrmTransferPlans
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Transfers'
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
    Width = 300
    Height = 624
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlToursTools: TPanel
      Left = 0
      Top = 0
      Width = 300
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblTours: TLabel
        Left = 8
        Top = 12
        Width = 150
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
      object btnLock: TButton
        Left = 172
        Top = 6
        Width = 120
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Lock Day'
        TabOrder = 0
        OnClick = btnLockClick
      end
    end
    object grdTours: TDrawGrid
      Left = 0
      Top = 40
      Width = 300
      Height = 584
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
  object pnlRows: TPanel
    Left = 300
    Top = 56
    Width = 900
    Height = 624
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlTools: TPanel
      Left = 0
      Top = 0
      Width = 900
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
      object btnPlan: TButton
        Left = 560
        Top = 6
        Width = 110
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Set Plan'
        TabOrder = 0
        OnClick = btnPlanClick
      end
      object btnClear: TButton
        Left = 676
        Top = 6
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Clear Plan'
        TabOrder = 1
        OnClick = btnClearClick
      end
      object btnNew: TButton
        Left = 200
        Top = 6
        Width = 100
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'New Task'
        TabOrder = 2
        OnClick = btnTaskClick
      end
      object btnEdit: TButton
        Left = 306
        Top = 6
        Width = 80
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Edit'
        TabOrder = 3
        OnClick = btnTaskClick
      end
      object btnApprove: TButton
        Left = 392
        Top = 6
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Approve'
        TabOrder = 4
        OnClick = btnFlagClick
      end
      object btnFinish: TButton
        Left = 528
        Top = 6
        Width = 140
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Set as Finished'
        TabOrder = 5
        OnClick = btnFlagClick
      end
      object btnDelete: TButton
        Tag = 10216
        Left = 674
        Top = 6
        Width = 80
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Remove'
        TabOrder = 6
        OnClick = btnDeleteClick
      end
      object btnExcel: TButton
        Tag = 12974
        Left = 828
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
      Width = 900
      Height = 28
      Align = alTop
      TabOrder = 1
      OnChange = tbcViewsChange
    end
    object pnlTickets: TPanel
      Left = 0
      Top = 384
      Width = 900
      Height = 240
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 3
      object pnlTicketsTools: TPanel
        Left = 0
        Top = 0
        Width = 900
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblTickets: TLabel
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
        object btnPlanTicket: TButton
          Left = 646
          Top = 6
          Width = 110
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Set Plan'
          TabOrder = 0
          OnClick = btnPlanClick
        end
        object btnClearTicket: TButton
          Left = 762
          Top = 6
          Width = 130
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Clear Plan'
          TabOrder = 1
          OnClick = btnClearClick
        end
      end
      object grdTickets: TDrawGrid
        Left = 0
        Top = 40
        Width = 900
        Height = 200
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
    object grdRows: TDrawGrid
      Left = 0
      Top = 68
      Width = 900
      Height = 316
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
end
