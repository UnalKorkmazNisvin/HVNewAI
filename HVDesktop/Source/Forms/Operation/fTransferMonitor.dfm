object frmTransferMonitor: TfrmTransferMonitor
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Transfer Monitor'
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
      Width = 500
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
      Default = True
      TabOrder = 0
      OnClick = btnRefreshClick
    end
    object btnExcel: TButton
      Tag = 12974
      Left = 1016
      Top = 14
      Width = 68
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Excel'
      TabOrder = 1
      OnClick = btnExcelClick
    end
  end
  object pnlTools: TPanel
    Left = 0
    Top = 56
    Width = 1200
    Height = 32
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblTotals: TLabel
      Left = 24
      Top = 8
      Width = 900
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
  object tbcViews: TTabControl
    Left = 0
    Top = 88
    Width = 1200
    Height = 28
    Align = alTop
    TabOrder = 2
    OnChange = tbcViewsChange
  end
  object pnlDetails: TPanel
    Left = 0
    Top = 400
    Width = 1200
    Height = 280
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 4
    object pnlDetailsTools: TPanel
      Left = 0
      Top = 0
      Width = 1200
      Height = 32
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblDetails: TLabel
        Left = 24
        Top = 8
        Width = 900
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
    object tbcDetails: TTabControl
      Left = 0
      Top = 32
      Width = 1200
      Height = 28
      Align = alTop
      TabOrder = 1
      OnChange = tbcDetailsChange
    end
    object grdDetails: TDrawGrid
      Left = 0
      Top = 60
      Width = 1200
      Height = 220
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
  object grdRows: TDrawGrid
    Left = 0
    Top = 116
    Width = 1200
    Height = 284
    Align = alClient
    BorderStyle = bsNone
    ColCount = 1
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    RowCount = 2
    Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
    TabOrder = 3
  end
end
