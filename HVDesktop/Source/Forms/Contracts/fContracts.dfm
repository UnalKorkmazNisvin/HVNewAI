object frmContracts: TfrmContracts
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Contracts'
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
  object pnlFilter: TPanel
    Left = 0
    Top = 56
    Width = 1200
    Height = 43
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 1
    object lblCount: TLabel
      Left = 762
      Top = 13
      Width = 338
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object edtSearch: TEdit
      Left = 24
      Top = 8
      Width = 160
      Height = 25
      TabOrder = 0
      OnChange = edtSearchChange
    end
    object cmbSeason: TComboBox
      Left = 192
      Top = 8
      Width = 120
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 1
      OnChange = edtSearchChange
    end
    object cmbOperator: TComboBox
      Left = 320
      Top = 8
      Width = 170
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 2
      OnChange = edtSearchChange
    end
    object cmbUsage: TComboBox
      Left = 498
      Top = 8
      Width = 120
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 3
      OnChange = edtSearchChange
    end
    object cmbStatus: TComboBox
      Left = 626
      Top = 8
      Width = 120
      Height = 25
      Style = csDropDownList
      DropDownCount = 24
      TabOrder = 4
      OnChange = edtSearchChange
    end
    object btnPrevious: TButton
      Left = 1108
      Top = 7
      Width = 34
      Height = 27
      Anchors = [akTop, akRight]
      Caption = '<'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnClick = btnPreviousClick
    end
    object btnNext: TButton
      Left = 1146
      Top = 7
      Width = 34
      Height = 27
      Anchors = [akTop, akRight]
      Caption = '>'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 6
      OnClick = btnNextClick
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 99
    Width = 1200
    Height = 286
    Align = alClient
    BorderStyle = bsNone
    ColCount = 13
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 2
  end
  object splMain: TSplitter
    Cursor = crVSplit
    Left = 0
    Top = 385
    Width = 1200
    Height = 5
    Align = alBottom
    OnMoved = FormResize
  end
  object pnlDetail: TPanel
    Left = 0
    Top = 390
    Width = 1200
    Height = 310
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblContract: TLabel
      Left = 24
      Top = 9
      Width = 560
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
    object lblViewOnly: TLabel
      Left = 600
      Top = 9
      Width = 580
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      Visible = False
    end
    object pgcDetails: TPageControl
      Left = 0
      Top = 34
      Width = 1200
      Height = 276
      ActivePage = tabGeneral
      Anchors = [akLeft, akTop, akRight, akBottom]
      TabOrder = 0
      OnChange = pgcDetailsChange
      object tabGeneral: TTabSheet
        Tag = 10038
        Caption = 'General'
        object grdGeneral: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 192
          Align = alClient
          BorderStyle = bsNone
          ColCount = 4
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object mmoCountries: TMemo
          Left = 0
          Top = 192
          Width = 1192
          Height = 52
          Align = alBottom
          BorderStyle = bsNone
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 1
        end
      end
      object tabRevisions: TTabSheet
        Caption = 'Revisions'
        object grdRevisions: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 192
          Align = alClient
          BorderStyle = bsNone
          ColCount = 9
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object mmoRemarks: TMemo
          Left = 0
          Top = 192
          Width = 1192
          Height = 52
          Align = alBottom
          BorderStyle = bsNone
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 1
        end
      end
      object tabShares: TTabSheet
        Tag = 14484
        Caption = 'Contract Sharing'
        object grdShares: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 244
          Align = alClient
          BorderStyle = bsNone
          ColCount = 8
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
      end
      object tabCancellations: TTabSheet
        Caption = 'Cancellation Terms'
        object grdCancellations: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 244
          Align = alClient
          BorderStyle = bsNone
          ColCount = 3
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
      end
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 400
    OnTimer = tmrSearchTimer
    Left = 640
    Top = 16
  end
end
