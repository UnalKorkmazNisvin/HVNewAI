object frmEntityList: TfrmEntityList
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Definitions'
  ClientHeight = 600
  ClientWidth = 900
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 900
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      900
      56)
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 560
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
      Width = 276
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
    end
  end
  object pnlTools: TPanel
    Left = 0
    Top = 56
    Width = 900
    Height = 68
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    DesignSize = (
      900
      68)
    object lblType: TLabel
      Tag = 10614
      Left = 24
      Top = 6
      Width = 76
      Height = 17
      Caption = 'Type (0 = all)'
    end
    object spnType: TRzSpinEdit
      Left = 24
      Top = 28
      Width = 110
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 0
    end
    object edtSearch: TEdit
      Left = 146
      Top = 28
      Width = 260
      Height = 25
      TabOrder = 1
      TextHint = 'Search'
      OnChange = edtSearchChange
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 418
      Top = 27
      Width = 90
      Height = 27
      Caption = 'Refresh'
      TabOrder = 2
      OnClick = btnRefreshClick
    end
    object btnExport: TButton
      Left = 514
      Top = 27
      Width = 80
      Height = 27
      Caption = 'Export'
      TabOrder = 3
      OnClick = btnExportClick
    end
    object btnNew: TButton
      Tag = 10179
      Left = 600
      Top = 27
      Width = 88
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'New'
      TabOrder = 4
      OnClick = btnNewClick
    end
    object btnDetails: TButton
      Tag = 10182
      Left = 694
      Top = 27
      Width = 88
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Details'
      TabOrder = 5
      OnClick = btnDetailsClick
    end
    object btnClose: TButton
      Tag = 10186
      Left = 788
      Top = 27
      Width = 88
      Height = 27
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Close'
      TabOrder = 6
      OnClick = btnCloseClick
    end
  end
  object pnlSide: TPanel
    Left = 0
    Top = 124
    Width = 240
    Height = 476
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 3
    Visible = False
    DesignSize = (
      240
      476)
    object lblSide: TLabel
      Left = 24
      Top = 6
      Width = 200
      Height = 17
      AutoSize = False
    end
    object lstSide: TListBox
      Left = 24
      Top = 28
      Width = 208
      Height = 436
      Anchors = [akLeft, akTop, akRight, akBottom]
      ItemHeight = 17
      TabOrder = 0
      OnClick = lstSideClick
    end
  end
  object grdList: TStringGrid
    Left = 240
    Top = 124
    Width = 660
    Height = 476
    Align = alClient
    DefaultRowHeight = 26
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goHorzLine, goRangeSelect, goColSizing, goRowSelect]
    TabOrder = 2
    OnDblClick = grdListDblClick
    OnDrawCell = grdListDrawCell
    ExplicitLeft = 0
    ExplicitWidth = 900
  end
end
