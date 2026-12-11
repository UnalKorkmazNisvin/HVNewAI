object frmTourDetails: TfrmTourDetails
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Tour Details'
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
    Width = 336
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object grdTours: TStringGrid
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
    Left = 864
    Top = 56
    Width = 336
    Height = 584
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 3
    object pnlCategories: TPanel
      Left = 0
      Top = 0
      Width = 336
      Height = 128
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object grdCategories: TStringGrid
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
    object pnlCandidates: TPanel
      Left = 0
      Top = 128
      Width = 336
      Height = 456
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object pnlCandidateTools: TPanel
        Left = 0
        Top = 0
        Width = 336
        Height = 40
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object btnServiceAdd: TButton
          Tag = 14541
          Left = 196
          Top = 6
          Width = 130
          Height = 27
          Anchors = [akTop, akRight]
          Caption = 'Add Selected One'
          TabOrder = 0
          OnClick = btnServiceAddClick
        end
      end
      object grdCandidates: TStringGrid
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
        OnDblClick = grdCandidatesDblClick
        OnDrawCell = grdDrawCell
        OnExit = grdExit
        OnGetEditText = grdGetEditText
        OnSelectCell = grdSelectCell
        OnSetEditText = grdSetEditText
      end
    end
  end
  object pnlCenter: TPanel
    Left = 336
    Top = 56
    Width = 528
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlServiceTools: TPanel
      Left = 0
      Top = 0
      Width = 528
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object btnServiceDelete: TButton
        Tag = 14538
        Left = 8
        Top = 6
        Width = 130
        Height = 27
        Caption = 'Delete selected'
        TabOrder = 0
        OnClick = btnServiceDeleteClick
      end
    end
    object grdServices: TStringGrid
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
