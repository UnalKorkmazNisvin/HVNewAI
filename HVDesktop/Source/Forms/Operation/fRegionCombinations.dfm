object frmRegionCombinations: TfrmRegionCombinations
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Region Combinations'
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
    Width = 385
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object grdCities: TStringGrid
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
  object pnlRight: TPanel
    Left = 385
    Top = 56
    Width = 715
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlRegions: TPanel
      Left = 0
      Top = 0
      Width = 715
      Height = 292
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object pnlRegionTools: TPanel
        Left = 0
        Top = 0
        Width = 700
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object btnRegionAdd: TButton
          Tag = 10223
          Left = 570
          Top = 6
          Width = 120
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add Region'
          TabOrder = 0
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
    object pnlSubRegions: TPanel
      Left = 0
      Top = 292
      Width = 715
      Height = 292
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object pnlSubRegionTools: TPanel
        Left = 0
        Top = 0
        Width = 700
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object btnSubRegionAdd: TButton
          Tag = 23134
          Left = 560
          Top = 6
          Width = 130
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add Sub Region'
          TabOrder = 0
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
  end
end
