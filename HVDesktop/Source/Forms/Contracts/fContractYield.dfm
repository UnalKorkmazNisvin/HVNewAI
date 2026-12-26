object frmContractYield: TfrmContractYield
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Yield Management'
  ClientHeight = 460
  ClientWidth = 1192
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnResize = FormResize
  TextHeight = 17
  object pnlTool: TPanel
    Left = 0
    Top = 0
    Width = 1192
    Height = 37
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblOperator: TLabel
      Tag = 10035
      Left = 8
      Top = 9
      Width = 96
      Height = 17
      AutoSize = False
      Caption = 'Tour Operator'
    end
    object lblShow: TLabel
      Tag = 13012
      Left = 352
      Top = 9
      Width = 60
      Height = 17
      AutoSize = False
      Caption = 'Show'
    end
    object lblMonth: TLabel
      Left = 634
      Top = 9
      Width = 72
      Height = 17
      Alignment = taCenter
      AutoSize = False
    end
    object lblLegend: TLabel
      Left = 756
      Top = 9
      Width = 428
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object cmbOperator: TComboBox
      Left = 108
      Top = 6
      Width = 230
      Height = 25
      Style = csDropDownList
      TabOrder = 0
      OnChange = cmbOperatorChange
    end
    object cmbShow: TComboBox
      Left = 416
      Top = 6
      Width = 170
      Height = 25
      Style = csDropDownList
      TabOrder = 1
      OnChange = cmbShowChange
    end
    object btnPrevious: TButton
      Left = 602
      Top = 6
      Width = 30
      Height = 25
      Caption = '<'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      OnClick = btnPreviousClick
    end
    object btnNext: TButton
      Left = 708
      Top = 6
      Width = 30
      Height = 25
      Caption = '>'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
      OnClick = btnNextClick
    end
  end
  object grdDays: TDrawGrid
    Left = 0
    Top = 37
    Width = 1192
    Height = 218
    Align = alClient
    BorderStyle = bsNone
    ColCount = 2
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 1
    Options = [goFixedHorzLine, goVertLine, goHorzLine, goThumbTracking]
    TabOrder = 1
  end
  object splMain: TSplitter
    Cursor = crVSplit
    Left = 0
    Top = 255
    Width = 1192
    Height = 5
    Align = alBottom
    OnMoved = FormResize
  end
  object pgcBottom: TPageControl
    Left = 0
    Top = 260
    Width = 1192
    Height = 200
    ActivePage = tabActions
    Align = alBottom
    TabOrder = 2
    OnChange = FormResize
    object tabActions: TTabSheet
      Caption = 'Allotment Actions'
      object grdActions: TDrawGrid
        Left = 0
        Top = 0
        Width = 779
        Height = 168
        Align = alClient
        BorderStyle = bsNone
        ColCount = 12
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
        TabOrder = 0
      end
      object splItems: TSplitter
        Left = 779
        Top = 0
        Width = 5
        Height = 168
        Align = alRight
        OnMoved = FormResize
      end
      object grdItems: TDrawGrid
        Left = 784
        Top = 0
        Width = 400
        Height = 168
        Align = alRight
        BorderStyle = bsNone
        ColCount = 4
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
        TabOrder = 1
      end
    end
    object tabHistory: TTabSheet
      Tag = 19073
      Caption = 'History'
      object lblHistory: TLabel
        Left = 0
        Top = 0
        Width = 1184
        Height = 17
        Align = alTop
        EllipsisPosition = epEndEllipsis
      end
      object grdHistory: TDrawGrid
        Left = 0
        Top = 17
        Width = 1184
        Height = 151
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
  end
end
