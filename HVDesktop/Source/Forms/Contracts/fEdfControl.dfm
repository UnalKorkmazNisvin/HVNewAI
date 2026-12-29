object frmEdfControl: TfrmEdfControl
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'EDF & Giata Control'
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
      Caption = 'EDF & Giata Control'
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
      Left = 1084
      Top = 10
      Width = 104
      Height = 25
      Tag = 10241
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
  end
  object pgcPages: TPageControl
    Left = 0
    Top = 45
    Width = 1200
    Height = 655
    ActivePage = tabHotels
    Align = alClient
    TabOrder = 1
    OnChange = pgcPagesChange
    object tabHotels: TTabSheet
      Caption = 'EDF Hotels'
      object splHotels: TSplitter
        Left = 560
        Top = 0
        Width = 6
        Height = 623
        OnMoved = splitterMoved
      end
      object pnlExported: TPanel
        Left = 0
        Top = 0
        Width = 560
        Height = 623
        Align = alLeft
        BevelOuter = bvNone
        ShowCaption = False
        Constraints.MinWidth = 300
        TabOrder = 0
        object pnlExportedTitle: TPanel
          Left = 0
          Top = 0
          Width = 560
          Height = 41
          Align = alTop
          BevelOuter = bvNone
          ShowCaption = False
          TabOrder = 0
          object lblExported: TLabel
            Left = 12
            Top = 12
            Width = 420
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
            ShowAccelChar = False
          end
          object btnAdd: TButton
            Left = 444
            Top = 8
            Width = 104
            Height = 25
            Anchors = [akTop, akRight]
            Caption = 'Add'
            TabOrder = 0
            OnClick = btnAddClick
          end
        end
        object pnlTicks: TPanel
          Left = 0
          Top = 41
          Width = 560
          Height = 582
          Align = alClient
          BevelOuter = bvNone
          ShowCaption = False
          TabOrder = 1
        end
      end
      object pnlListed: TPanel
        Left = 566
        Top = 0
        Width = 626
        Height = 623
        Align = alClient
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 1
        object pnlListedTitle: TPanel
          Left = 0
          Top = 0
          Width = 626
          Height = 41
          Align = alTop
          BevelOuter = bvNone
          ShowCaption = False
          TabOrder = 0
          object lblListed: TLabel
            Left = 12
            Top = 12
            Width = 600
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
            ShowAccelChar = False
          end
        end
        object grdListed: TDrawGrid
          Left = 0
          Top = 41
          Width = 626
          Height = 582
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
    end
    object tabXml: TTabSheet
      Caption = 'XML Control'
      ImageIndex = 1
      object splContracts: TSplitter
        Left = 666
        Top = 41
        Width = 6
        Height = 582
        Align = alRight
        OnMoved = splitterMoved
      end
      object pnlFilter: TPanel
        Left = 0
        Top = 0
        Width = 1192
        Height = 41
        Align = alTop
        BevelOuter = bvNone
        ShowCaption = False
        TabOrder = 0
        object cmbSeason: TComboBox
          Left = 12
          Top = 8
          Width = 170
          Height = 25
          Style = csDropDownList
          TabOrder = 0
        end
        object cmbOperator: TComboBox
          Left = 190
          Top = 8
          Width = 220
          Height = 25
          Style = csDropDownList
          TabOrder = 1
        end
        object cmbStatus: TComboBox
          Left = 418
          Top = 8
          Width = 170
          Height = 25
          Style = csDropDownList
          TabOrder = 2
        end
        object edtSearch: TEdit
          Left = 596
          Top = 8
          Width = 180
          Height = 25
          MaxLength = 100
          TabOrder = 3
          OnKeyPress = edtSearchKeyPress
        end
        object btnShow: TButton
          Left = 784
          Top = 8
          Width = 104
          Height = 25
          Caption = 'Show'
          TabOrder = 4
          OnClick = btnShowClick
        end
        object lblCount: TLabel
          Left = 900
          Top = 12
          Width = 280
          Height = 17
          Anchors = [akLeft, akTop, akRight]
          AutoSize = False
          EllipsisPosition = epEndEllipsis
          ShowAccelChar = False
        end
      end
      object grdContracts: TDrawGrid
        Left = 0
        Top = 41
        Width = 666
        Height = 582
        Align = alClient
        BorderStyle = bsNone
        ColCount = 13
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
        TabOrder = 1
      end
      object pnlDocument: TPanel
        Left = 672
        Top = 41
        Width = 520
        Height = 582
        Align = alRight
        BevelOuter = bvNone
        ShowCaption = False
        Constraints.MinWidth = 300
        TabOrder = 2
        object tbcDocuments: TTabControl
          Left = 0
          Top = 0
          Width = 520
          Height = 541
          Align = alClient
          TabOrder = 0
          Tabs.Strings = (
            'Contract'
            'Min Stay'
            'Allotment')
          TabIndex = 0
          OnChange = tbcDocumentsChange
          object mmoXml: TMemo
            Left = 4
            Top = 28
            Width = 512
            Height = 509
            Align = alClient
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -12
            Font.Name = 'Consolas'
            Font.Style = []
            ParentFont = False
            ReadOnly = True
            ScrollBars = ssBoth
            TabOrder = 0
            WordWrap = False
            OnKeyPress = mmoXmlKeyPress
          end
        end
        object pnlDocumentButtons: TPanel
          Left = 0
          Top = 541
          Width = 520
          Height = 41
          Align = alBottom
          BevelOuter = bvNone
          ShowCaption = False
          TabOrder = 1
          object lblDocument: TLabel
            Left = 12
            Top = 12
            Width = 270
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
            ShowAccelChar = False
          end
          object btnCopy: TButton
            Left = 292
            Top = 8
            Width = 104
            Height = 25
            Anchors = [akTop, akRight]
            Caption = 'Copy'
            TabOrder = 0
            OnClick = btnCopyClick
          end
          object btnSaveAs: TButton
            Left = 404
            Top = 8
            Width = 104
            Height = 25
            Anchors = [akTop, akRight]
            Caption = 'Save As...'
            TabOrder = 1
            OnClick = btnSaveAsClick
          end
        end
      end
    end
  end
end
