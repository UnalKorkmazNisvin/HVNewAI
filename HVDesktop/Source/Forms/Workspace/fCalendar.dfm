object frmCalendar: TfrmCalendar
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Calendar'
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
    object lblPeriod: TLabel
      Left = 368
      Top = 10
      Width = 300
      Height = 21
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object btnNew: TButton
      Tag = 10179
      Left = 24
      Top = 6
      Width = 92
      Height = 30
      Caption = 'New'
      TabOrder = 0
      OnClick = btnNewClick
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 120
      Top = 6
      Width = 36
      Height = 30
      TabOrder = 1
      OnClick = btnRefreshClick
    end
    object btnPrev: TButton
      Tag = 10191
      Left = 176
      Top = 6
      Width = 36
      Height = 30
      TabOrder = 2
      OnClick = btnPrevClick
    end
    object btnToday: TButton
      Tag = 12561
      Left = 216
      Top = 6
      Width = 92
      Height = 30
      Caption = 'Today'
      TabOrder = 3
      OnClick = btnTodayClick
    end
    object btnNext: TButton
      Tag = 10189
      Left = 312
      Top = 6
      Width = 36
      Height = 30
      TabOrder = 4
      OnClick = btnNextClick
    end
    object btnMonth: TButton
      Tag = 12520
      Left = 696
      Top = 6
      Width = 92
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Month'
      TabOrder = 5
      OnClick = btnMonthClick
    end
    object btnWeek: TButton
      Tag = 12519
      Left = 792
      Top = 6
      Width = 92
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Week'
      TabOrder = 6
      OnClick = btnWeekClick
    end
    object btnList: TButton
      Tag = 11903
      Left = 888
      Top = 6
      Width = 92
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'List'
      TabOrder = 7
      OnClick = btnListClick
    end
  end
  object pnlCalendar: TPanel
    Left = 0
    Top = 100
    Width = 1000
    Height = 500
    Align = alClient
    BevelOuter = bvNone
    DoubleBuffered = True
    Padding.Left = 16
    Padding.Right = 16
    Padding.Bottom = 16
    TabOrder = 2
    OnResize = pnlCalendarResize
    object pbCalendar: TPaintBox
      Left = 16
      Top = 0
      Width = 968
      Height = 484
      Align = alClient
      OnDblClick = pbCalendarDblClick
      OnMouseDown = pbCalendarMouseDown
      OnPaint = pbCalendarPaint
    end
  end
  object pnlList: TPanel
    Left = 0
    Top = 100
    Width = 1000
    Height = 500
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 3
    Visible = False
  end
end
