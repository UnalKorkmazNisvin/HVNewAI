object frmTransferPlanning: TfrmTransferPlanning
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
  object pnlTools: TPanel
    Left = 0
    Top = 56
    Width = 1200
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblTotals: TLabel
      Left = 8
      Top = 12
      Width = 420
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
    object chkUnplanned: TCheckBox
      Left = 440
      Top = 10
      Width = 190
      Height = 19
      Caption = 'Unplanned Only'
      TabOrder = 0
      OnClick = chkUnplannedClick
    end
    object btnAll: TButton
      Left = 746
      Top = 6
      Width = 120
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Select All'
      TabOrder = 1
      OnClick = btnAllClick
    end
    object btnPlan: TButton
      Left = 872
      Top = 6
      Width = 110
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Set Plan'
      TabOrder = 2
      OnClick = btnPlanClick
    end
    object btnClear: TButton
      Left = 988
      Top = 6
      Width = 130
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Clear Plan'
      TabOrder = 3
      OnClick = btnClearClick
    end
    object btnEdit: TButton
      Left = 664
      Top = 6
      Width = 80
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Edit'
      TabOrder = 4
      OnClick = btnEditClick
    end
    object btnApprove: TButton
      Left = 750
      Top = 6
      Width = 130
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Approve'
      TabOrder = 5
      OnClick = btnFlagClick
    end
    object btnFinish: TButton
      Left = 886
      Top = 6
      Width = 140
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Set as Finished'
      TabOrder = 6
      OnClick = btnFlagClick
    end
    object btnDelete: TButton
      Tag = 10216
      Left = 1032
      Top = 6
      Width = 86
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Remove'
      TabOrder = 7
      OnClick = btnDeleteClick
    end
    object btnExcel: TButton
      Tag = 12974
      Left = 1128
      Top = 6
      Width = 64
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Excel'
      TabOrder = 8
      OnClick = btnExcelClick
    end
  end
  object tbcViews: TTabControl
    Left = 0
    Top = 96
    Width = 1200
    Height = 28
    Align = alTop
    TabOrder = 2
    OnChange = tbcViewsChange
  end
  object pnlGuests: TPanel
    Left = 0
    Top = 460
    Width = 1200
    Height = 220
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 5
    object lblGuests: TLabel
      Left = 0
      Top = 0
      Width = 1200
      Height = 28
      AlignWithMargins = True
      Margins.Left = 6
      Margins.Top = 0
      Margins.Bottom = 0
      Align = alTop
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
      Layout = tlCenter
    end
    object grdGuests: TDrawGrid
      Left = 0
      Top = 28
      Width = 1200
      Height = 192
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
      TabOrder = 0
      OnKeyDown = GridKeyDown
      OnMouseUp = GridMouseUp
    end
  end
  object pnlLeft: TPanel
    Left = 0
    Top = 124
    Width = 600
    Height = 336
    Align = alLeft
    BevelOuter = bvNone
    Padding.Right = 8
    TabOrder = 3
    Visible = False
    object lblLeft: TLabel
      Left = 0
      Top = 0
      Width = 600
      Height = 28
      AlignWithMargins = True
      Margins.Left = 6
      Margins.Top = 0
      Margins.Bottom = 0
      Align = alTop
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
      Layout = tlCenter
    end
    object grdLeft: TDrawGrid
      Left = 0
      Top = 28
      Width = 600
      Height = 308
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
      TabOrder = 0
      OnKeyDown = GridKeyDown
      OnMouseUp = GridMouseUp
    end
  end
  object pnlRows: TPanel
    Left = 600
    Top = 124
    Width = 600
    Height = 336
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 4
    object lblRight: TLabel
      Left = 0
      Top = 0
      Width = 600
      Height = 28
      AlignWithMargins = True
      Margins.Left = 6
      Margins.Top = 0
      Margins.Bottom = 0
      Align = alTop
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
      Layout = tlCenter
    end
    object grdRows: TDrawGrid
      Left = 0
      Top = 28
      Width = 600
      Height = 308
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goThumbTracking]
      TabOrder = 0
      OnKeyDown = GridKeyDown
      OnMouseUp = GridMouseUp
    end
  end
end
