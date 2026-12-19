object frmCaptionList: TfrmCaptionList
  Left = 0
  Top = 0
  Caption = 'Captions'
  ClientHeight = 600
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      1000
      56)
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
      Left = 600
      Top = 22
      Width = 376
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
    end
  end
  object pnlTools: TPanel
    Left = 0
    Top = 56
    Width = 1000
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    DesignSize = (
      1000
      56)
    object edtSearch: TEdit
      Left = 24
      Top = 14
      Width = 320
      Height = 25
      TabOrder = 0
      TextHint = 'Search by ID or text'
      OnChange = edtSearchChange
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 356
      Top = 13
      Width = 90
      Height = 27
      Caption = 'Refresh'
      TabOrder = 1
      OnClick = btnRefreshClick
    end
    object btnExport: TButton
      Left = 458
      Top = 13
      Width = 80
      Height = 27
      Caption = 'Export'
      TabOrder = 2
      OnClick = btnExportClick
    end
    object btnNew: TButton
      Tag = 10179
      Left = 794
      Top = 13
      Width = 88
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'New'
      TabOrder = 3
      OnClick = btnNewClick
    end
    object btnDetails: TButton
      Tag = 10182
      Left = 888
      Top = 13
      Width = 88
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Details'
      TabOrder = 4
      OnClick = btnDetailsClick
    end
  end
  object pnlGroups: TPanel
    Left = 0
    Top = 112
    Width = 348
    Height = 488
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 2
    DesignSize = (
      348
      488)
    object lblGroups: TLabel
      Left = 24
      Top = 2
      Width = 300
      Height = 17
      AutoSize = False
    end
    object grdGroups: TDrawGrid
      Left = 24
      Top = 24
      Width = 316
      Height = 452
      Anchors = [akLeft, akTop, akRight, akBottom]
      ColCount = 3
      DefaultRowHeight = 28
      FixedCols = 0
      RowCount = 2
      Options = [goFixedHorzLine, goHorzLine, goColSizing, goRowSelect, goThumbTracking]
      TabOrder = 0
      OnDrawCell = grdGroupsDrawCell
      OnSelectCell = grdGroupsSelectCell
    end
  end
  object grdList: TDrawGrid
    Left = 348
    Top = 112
    Width = 652
    Height = 488
    Align = alClient
    ColCount = 9
    DefaultRowHeight = 28
    FixedCols = 0
    RowCount = 2
    Options = [goFixedHorzLine, goHorzLine, goColSizing, goRowSelect, goThumbTracking]
    TabOrder = 3
    OnDblClick = grdListDblClick
    OnDrawCell = grdListDrawCell
  end
end
