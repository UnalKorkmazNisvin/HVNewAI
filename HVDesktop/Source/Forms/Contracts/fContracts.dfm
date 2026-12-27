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
      Width = 160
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
      Left = 192
      Top = 20
      Width = 160
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnContractFile: TButton
      Left = 360
      Top = 14
      Width = 160
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Contract File'
      TabOrder = 5
      OnClick = btnContractFileClick
    end
    object btnPriceQuery: TButton
      Left = 530
      Top = 14
      Width = 120
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Price Query'
      TabOrder = 4
      OnClick = btnPriceQueryClick
    end
    object btnReports: TButton
      Left = 660
      Top = 14
      Width = 100
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Reports'
      TabOrder = 3
      OnClick = btnReportsClick
    end
    object btnDeleted: TButton
      Left = 770
      Top = 14
      Width = 150
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Deleted Contracts'
      TabOrder = 2
      OnClick = btnDeletedClick
    end
    object btnCopy: TButton
      Left = 930
      Top = 14
      Width = 150
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Copy Contract'
      TabOrder = 1
      OnClick = btnCopyClick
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
      Left = 962
      Top = 13
      Width = 138
      Height = 17
      Alignment = taRightJustify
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
    object chkExported: TCheckBox
      Tag = 23409
      Left = 762
      Top = 10
      Width = 192
      Height = 21
      Caption = 'Exported Only'
      TabOrder = 5
      OnClick = edtSearchChange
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
      TabOrder = 6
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
      TabOrder = 7
      OnClick = btnNextClick
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 99
    Width = 1200
    Height = 206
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
    Top = 305
    Width = 1200
    Height = 5
    Align = alBottom
    OnMoved = FormResize
  end
  object pnlDetail: TPanel
    Left = 0
    Top = 310
    Width = 1200
    Height = 390
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblContract: TLabel
      Left = 24
      Top = 9
      Width = 390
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
      Left = 420
      Top = 9
      Width = 332
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      Visible = False
    end
    object btnAdd: TButton
      Tag = 10981
      Left = 762
      Top = 4
      Width = 100
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Add'
      TabOrder = 1
      OnClick = btnAddClick
    end
    object btnEdit: TButton
      Tag = 22584
      Left = 868
      Top = 4
      Width = 100
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Update'
      TabOrder = 2
      OnClick = btnEditClick
    end
    object btnDelete: TButton
      Tag = 22585
      Left = 974
      Top = 4
      Width = 100
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Delete'
      TabOrder = 3
      OnClick = btnDeleteClick
    end
    object btnPrint: TButton
      Tag = 10184
      Left = 1080
      Top = 4
      Width = 100
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Print'
      TabOrder = 4
      OnClick = btnPrintClick
    end
    object pgcDetails: TPageControl
      Left = 0
      Top = 34
      Width = 1200
      Height = 356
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
          Height = 272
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
          Top = 272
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
        object pnlRevisions: TPanel
          Left = 0
          Top = 0
          Width = 1192
          Height = 41
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          object btnRevision: TButton
            Left = 8
            Top = 7
            Width = 150
            Height = 27
            Caption = 'New Revision'
            TabOrder = 0
            OnClick = btnRevisionClick
          end
        end
        object grdRevisions: TDrawGrid
          Left = 0
          Top = 41
          Width = 1192
          Height = 231
          Align = alClient
          BorderStyle = bsNone
          ColCount = 9
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 1
        end
        object mmoRemarks: TMemo
          Left = 0
          Top = 272
          Width = 1192
          Height = 52
          Align = alBottom
          BorderStyle = bsNone
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 2
        end
      end
      object tabPeriods: TTabSheet
        Tag = 13855
        Caption = 'Periods'
        object pnlPeriodRevision: TPanel
          Left = 0
          Top = 0
          Width = 1192
          Height = 37
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          object lblPeriodRevision: TLabel
            Left = 8
            Top = 9
            Width = 90
            Height = 17
            AutoSize = False
            Caption = 'Revision'
          end
          object cmbPeriodRevision: TComboBox
            Left = 104
            Top = 6
            Width = 280
            Height = 25
            Style = csDropDownList
            TabOrder = 0
            OnChange = cmbRevisionChange
          end
        end
        object grdPeriods: TDrawGrid
          Left = 0
          Top = 37
          Width = 1192
          Height = 287
          Align = alClient
          BorderStyle = bsNone
          ColCount = 7
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 1
        end
      end
      object tabRooms: TTabSheet
        Tag = 19238
        Caption = 'Rooms'
        object pnlRoomRevision: TPanel
          Left = 0
          Top = 0
          Width = 1192
          Height = 37
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          object lblRoomRevision: TLabel
            Left = 8
            Top = 9
            Width = 90
            Height = 17
            AutoSize = False
            Caption = 'Revision'
          end
          object cmbRoomRevision: TComboBox
            Left = 104
            Top = 6
            Width = 280
            Height = 25
            Style = csDropDownList
            TabOrder = 0
            OnChange = cmbRevisionChange
          end
        end
        object grdRooms: TDrawGrid
          Left = 0
          Top = 37
          Width = 1192
          Height = 101
          Align = alClient
          BorderStyle = bsNone
          ColCount = 14
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 1
        end
        object splRooms: TSplitter
          Cursor = crVSplit
          Left = 0
          Top = 138
          Width = 1192
          Height = 5
          Align = alBottom
          OnMoved = FormResize
        end
        object pnlRoom: TPanel
          Left = 0
          Top = 143
          Width = 1192
          Height = 181
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 2
          object pnlRoomRows: TPanel
            Left = 0
            Top = 0
            Width = 1192
            Height = 41
            Align = alTop
            BevelOuter = bvNone
            TabOrder = 0
            object btnPaxOpen: TButton
              Left = 8
              Top = 7
              Width = 130
              Height = 27
              Caption = 'Open / Close'
              TabOrder = 0
              OnClick = btnPaxFlagClick
            end
            object btnPaxVisible: TButton
              Tag = 22157
              Left = 146
              Top = 7
              Width = 130
              Height = 27
              Caption = 'Show / Hide'
              TabOrder = 1
              OnClick = btnPaxFlagClick
            end
            object btnRoomShare: TButton
              Left = 633
              Top = 7
              Width = 210
              Height = 27
              Caption = 'Edit Operator Share'
              TabOrder = 2
              OnClick = btnRoomShareClick
            end
          end
          object grdPaxes: TDrawGrid
            Left = 0
            Top = 41
            Width = 620
            Height = 140
            Align = alLeft
            BorderStyle = bsNone
            ColCount = 7
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 1
          end
          object splRoom: TSplitter
            Left = 620
            Top = 41
            Width = 5
            Height = 140
            OnMoved = FormResize
          end
          object grdRoomShares: TDrawGrid
            Left = 625
            Top = 41
            Width = 567
            Height = 140
            Align = alClient
            BorderStyle = bsNone
            ColCount = 8
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 2
          end
        end
      end
      object tabRates: TTabSheet
        Tag = 14548
        Caption = 'Prices'
        object pnlRateRevision: TPanel
          Left = 0
          Top = 0
          Width = 1192
          Height = 37
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          object lblRateRevision: TLabel
            Left = 8
            Top = 9
            Width = 90
            Height = 17
            AutoSize = False
            Caption = 'Revision'
          end
          object lblRateLegend: TLabel
            Left = 968
            Top = 9
            Width = 212
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            Caption = '* multiplier of the period, ! price typed by hand'
            EllipsisPosition = epEndEllipsis
          end
          object lblRateView: TLabel
            Left = 400
            Top = 9
            Width = 80
            Height = 17
            AutoSize = False
            Caption = 'View'
            EllipsisPosition = epEndEllipsis
          end
          object cmbRateRevision: TComboBox
            Left = 104
            Top = 6
            Width = 280
            Height = 25
            Style = csDropDownList
            TabOrder = 0
            OnChange = cmbRevisionChange
          end
          object cmbRateView: TComboBox
            Left = 486
            Top = 6
            Width = 180
            Height = 25
            Style = csDropDownList
            TabOrder = 1
          end
          object btnRateHistory: TButton
            Left = 680
            Top = 5
            Width = 136
            Height = 27
            Caption = 'Price History'
            TabOrder = 2
            OnClick = btnRateHistoryClick
          end
          object btnAverageRates: TButton
            Tag = 22239
            Left = 820
            Top = 5
            Width = 136
            Height = 27
            Caption = 'Average Rates'
            TabOrder = 3
            OnClick = btnAverageRatesClick
          end
        end
        object grdRates: TDrawGrid
          Left = 0
          Top = 37
          Width = 1192
          Height = 85
          Align = alClient
          BorderStyle = bsNone
          ColCount = 2
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 1
          Options = [goFixedHorzLine, goHorzLine, goThumbTracking]
          TabOrder = 1
        end
        object splRates: TSplitter
          Cursor = crVSplit
          Left = 0
          Top = 122
          Width = 1192
          Height = 5
          Align = alBottom
          OnMoved = FormResize
        end
        object pnlRatePaxes: TPanel
          Left = 0
          Top = 127
          Width = 1192
          Height = 197
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 2
          object pnlPaxView: TPanel
            Left = 0
            Top = 0
            Width = 1192
            Height = 37
            Align = alTop
            BevelOuter = bvNone
            TabOrder = 0
            object lblPaxView: TLabel
              Left = 8
              Top = 9
              Width = 90
              Height = 17
              AutoSize = False
              Caption = 'View'
              EllipsisPosition = epEndEllipsis
            end
            object lblPriceEffect: TLabel
              Left = 756
              Top = 9
              Width = 120
              Height = 17
              AutoSize = False
              Caption = 'Price Effect (%)'
              EllipsisPosition = epEndEllipsis
              FocusControl = edtPriceEffect
            end
            object edtPriceEffect: TEdit
              Left = 884
              Top = 6
              Width = 72
              Height = 25
              Alignment = taRightJustify
              MaxLength = 7
              TabOrder = 3
              OnChange = edtPriceEffectChange
            end
            object cmbPaxView: TComboBox
              Left = 104
              Top = 6
              Width = 180
              Height = 25
              Style = csDropDownList
              TabOrder = 0
            end
            object chkAllPeriods: TCheckBox
              Left = 444
              Top = 8
              Width = 300
              Height = 21
              Caption = 'Apply to All Periods'
              TabOrder = 2
              Visible = False
            end
            object btnPaxHistory: TButton
              Left = 296
              Top = 5
              Width = 136
              Height = 27
              Caption = 'Price History'
              TabOrder = 1
              OnClick = btnRateHistoryClick
            end
          end
          object pnlEffectNote: TPanel
            Left = 0
            Top = 37
            Width = 1192
            Height = 24
            Align = alTop
            BevelOuter = bvNone
            TabOrder = 1
            Visible = False
            object lblEffectNote: TLabel
              Left = 8
              Top = 2
              Width = 1172
              Height = 17
              Anchors = [akLeft, akTop, akRight]
              AutoSize = False
              EllipsisPosition = epEndEllipsis
              ParentShowHint = False
              ShowHint = True
            end
          end
          object grdRatePaxes: TDrawGrid
            Left = 0
            Top = 37
            Width = 1192
            Height = 160
            Align = alClient
            BorderStyle = bsNone
            ColCount = 2
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 1
            Options = [goFixedHorzLine, goHorzLine, goThumbTracking]
            TabOrder = 2
          end
        end
      end
      object tabActions: TTabSheet
        Tag = 14330
        Caption = 'Actions'
        object grdActions: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 159
          Align = alClient
          BorderStyle = bsNone
          ColCount = 15
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object splActions: TSplitter
          Cursor = crVSplit
          Left = 0
          Top = 159
          Width = 1192
          Height = 5
          Align = alBottom
          OnMoved = FormResize
        end
        object pnlAction: TPanel
          Left = 0
          Top = 164
          Width = 1192
          Height = 160
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 1
          object grdActionRooms: TDrawGrid
            Left = 0
            Top = 0
            Width = 220
            Height = 160
            Align = alLeft
            BorderStyle = bsNone
            ColCount = 2
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 0
          end
          object splActionRooms: TSplitter
            Left = 220
            Top = 0
            Width = 5
            Height = 160
            OnMoved = FormResize
          end
          object grdActionOperators: TDrawGrid
            Left = 225
            Top = 0
            Width = 502
            Height = 160
            Align = alClient
            BorderStyle = bsNone
            ColCount = 10
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 1
          end
          object splActionCombos: TSplitter
            Left = 727
            Top = 0
            Width = 5
            Height = 160
            Align = alRight
            OnMoved = FormResize
          end
          object grdActionCombos: TDrawGrid
            Left = 732
            Top = 0
            Width = 460
            Height = 160
            Align = alRight
            BorderStyle = bsNone
            ColCount = 6
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 2
          end
        end
      end
      object tabYield: TTabSheet
        Tag = 19383
        Caption = 'Yield Management'
      end
      object tabShares: TTabSheet
        Tag = 14484
        Caption = 'Contract Sharing'
        object grdShares: TDrawGrid
          Left = 0
          Top = 0
          Width = 1192
          Height = 324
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
          Height = 324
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
