object frmMappingMatrix: TfrmMappingMatrix
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Mappings'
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
  end
  object pnlTools: TPanel
    Left = 0
    Top = 56
    Width = 1000
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object cmbHotel: TComboBox
      Left = 24
      Top = 8
      Width = 320
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 0
      OnChange = cmbFilterChange
    end
    object cmbSeason: TComboBox
      Left = 356
      Top = 8
      Width = 200
      Height = 25
      Style = csDropDownList
      DropDownCount = 16
      TabOrder = 1
      OnChange = cmbFilterChange
    end
    object edtSearch: TEdit
      Left = 568
      Top = 8
      Width = 220
      Height = 25
      TabOrder = 2
      TextHint = 'Search'
      OnChange = edtSearchChange
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 800
      Top = 7
      Width = 90
      Height = 27
      Caption = 'Refresh'
      TabOrder = 3
      OnClick = btnRefreshClick
    end
  end
  object grdMatrix: TStringGrid
    Left = 0
    Top = 100
    Width = 1000
    Height = 500
    Align = alClient
    ColCount = 3
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 2
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goTabs, goAlwaysShowEditor]
    TabOrder = 2
    OnDrawCell = grdMatrixDrawCell
    OnExit = grdMatrixExit
    OnGetEditText = grdMatrixGetEditText
    OnSelectCell = grdMatrixSelectCell
    OnSetEditText = grdMatrixSetEditText
  end
end
