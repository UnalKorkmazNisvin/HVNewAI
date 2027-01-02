object frmContractReportCenter: TfrmContractReportCenter
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Contract Reports'
  ClientHeight = 700
  ClientWidth = 1200
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnResize = FormResize
  TextHeight = 17
  object splReports: TSplitter
    Left = 260
    Top = 45
    Width = 6
    Height = 655
    OnMoved = splReportsMoved
  end
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1200
    Height = 45
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 12
      Top = 12
      Width = 300
      Height = 20
      Caption = 'Contract Reports'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Segoe UI'
      Font.Style = [fsBold]
      ParentFont = False
      ShowAccelChar = False
    end
    object lblInfo: TLabel
      Left = 330
      Top = 14
      Width = 740
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 1084
      Top = 10
      Width = 104
      Height = 25
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
  end
  object grdReports: TDrawGrid
    Left = 0
    Top = 45
    Width = 260
    Height = 655
    Align = alLeft
    BorderStyle = bsNone
    ColCount = 1
    Constraints.MinWidth = 160
    DefaultDrawing = False
    DefaultRowHeight = 28
    FixedCols = 0
    RowCount = 2
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
  end
  object pnlReport: TPanel
    Left = 266
    Top = 45
    Width = 934
    Height = 655
    Align = alClient
    BevelOuter = bvNone
    Constraints.MinWidth = 400
    ShowCaption = False
    TabOrder = 2
    object pnlButtons: TPanel
      Left = 0
      Top = 0
      Width = 934
      Height = 41
      Align = alTop
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object lblReport: TLabel
        Left = 12
        Top = 11
        Width = 330
        Height = 17
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
        ShowAccelChar = False
      end
      object lblCount: TLabel
        Left = 350
        Top = 11
        Width = 242
        Height = 17
        Alignment = taRightJustify
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        ShowAccelChar = False
      end
      object btnPrint: TButton
        Tag = 10184
        Left = 602
        Top = 7
        Width = 104
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'Print'
        TabOrder = 2
        Visible = False
        OnClick = btnPrintClick
      end
      object btnShow: TButton
        Left = 712
        Top = 7
        Width = 104
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'Show'
        TabOrder = 0
        OnClick = btnShowClick
      end
      object btnExcel: TButton
        Left = 822
        Top = 7
        Width = 100
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'Excel'
        TabOrder = 1
        OnClick = btnExcelClick
      end
    end
    object pnlFilter: TPanel
      Left = 0
      Top = 41
      Width = 934
      Height = 150
      Align = alTop
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 1
    end
    object grdRows: TDrawGrid
      Left = 0
      Top = 191
      Width = 934
      Height = 464
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 28
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
      TabOrder = 2
    end
  end
end
