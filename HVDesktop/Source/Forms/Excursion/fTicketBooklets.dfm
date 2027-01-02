object frmTicketBooklets: TfrmTicketBooklets
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Ticket Booklets'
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
  object pnlGuides: TPanel
    Left = 0
    Top = 56
    Width = 260
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlGuidesTools: TPanel
      Left = 0
      Top = 0
      Width = 260
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblGuides: TLabel
        Left = 8
        Top = 12
        Width = 180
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
    object grdGuides: TDrawGrid
      Left = 0
      Top = 40
      Width = 260
      Height = 544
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
  object pnlBooklets: TPanel
    Left = 260
    Top = 56
    Width = 480
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 2
    object pnlBookletsTools: TPanel
      Left = 0
      Top = 0
      Width = 480
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblBooklets: TLabel
        Left = 8
        Top = 12
        Width = 180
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
        Tag = 10612
        Left = 230
        Top = 6
        Width = 70
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'New'
        TabOrder = 0
        OnClick = btnRecordClick
      end
      object btnEdit: TButton
        Left = 306
        Top = 6
        Width = 80
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Edit'
        TabOrder = 1
        OnClick = btnRecordClick
      end
      object btnDelete: TButton
        Tag = 10216
        Left = 392
        Top = 6
        Width = 80
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Remove'
        TabOrder = 2
        OnClick = btnDeleteClick
      end
    end
    object grdBooklets: TDrawGrid
      Left = 0
      Top = 40
      Width = 480
      Height = 544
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
  object pnlTickets: TPanel
    Left = 740
    Top = 56
    Width = 460
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 3
    object pnlTicketsTools: TPanel
      Left = 0
      Top = 0
      Width = 460
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblTickets: TLabel
        Left = 8
        Top = 12
        Width = 180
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
    object grdTickets: TDrawGrid
      Left = 0
      Top = 40
      Width = 460
      Height = 544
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
