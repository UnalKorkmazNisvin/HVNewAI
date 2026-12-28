object frmBookings: TfrmBookings
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Reservations'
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
    ShowCaption = False
    TabOrder = 0
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 300
      Height = 25
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblInfo: TLabel
      Left = 336
      Top = 20
      Width = 374
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowHint = True
    end
    object btnConfirmations: TButton
      Tag = 10160
      Left = 720
      Top = 14
      Width = 160
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Hotel Confirmation'
      TabOrder = 3
      OnClick = btnConfirmationsClick
    end
    object btnNew: TButton
      Tag = 10179
      Left = 890
      Top = 14
      Width = 90
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'New'
      TabOrder = 0
      OnClick = btnNewClick
    end
    object btnOpen: TButton
      Left = 990
      Top = 14
      Width = 90
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Show'
      TabOrder = 1
      OnClick = btnOpenClick
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 1090
      Top = 14
      Width = 90
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 2
      OnClick = btnRefreshClick
    end
  end
  object pnlActions: TPanel
    Left = 0
    Top = 56
    Width = 1200
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 4
    object lblSelected: TLabel
      Left = 818
      Top = 12
      Width = 140
      Height = 17
      AutoSize = False
    end
    object btnConfirm: TButton
      Left = 12
      Top = 7
      Width = 130
      Height = 27
      Caption = 'Confirm'
      TabOrder = 0
      OnClick = btnActionClick
    end
    object btnCancelBooking: TButton
      Left = 148
      Top = 7
      Width = 150
      Height = 27
      Caption = 'Cancel Reservation'
      TabOrder = 1
      OnClick = btnActionClick
    end
    object btnReopen: TButton
      Left = 304
      Top = 7
      Width = 130
      Height = 27
      Caption = 'Reopen'
      TabOrder = 2
      OnClick = btnActionClick
    end
    object btnRecalculate: TButton
      Left = 440
      Top = 7
      Width = 140
      Height = 27
      Caption = 'Recalculate'
      TabOrder = 3
      OnClick = btnActionClick
    end
    object btnLock: TButton
      Left = 586
      Top = 7
      Width = 110
      Height = 27
      Caption = 'Lock'
      TabOrder = 4
      OnClick = btnActionClick
    end
    object btnUnlock: TButton
      Left = 702
      Top = 7
      Width = 110
      Height = 27
      Caption = 'Unlock'
      TabOrder = 5
      OnClick = btnActionClick
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 97
    Width = 1200
    Height = 562
    Align = alClient
    BorderStyle = bsNone
    ColCount = 17
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 2
    OnDblClick = grdListDblClick
    OnKeyDown = grdListKeyDown
    OnMouseUp = grdListMouseUp
  end
  object pnlPager: TPanel
    Left = 0
    Top = 659
    Width = 1200
    Height = 41
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 3
    object lblCount: TLabel
      Left = 12
      Top = 12
      Width = 300
      Height = 17
      AutoSize = False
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
      TabOrder = 0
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
      TabOrder = 1
      OnClick = btnNextClick
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 500
    OnTimer = tmrSearchTimer
    Left = 640
    Top = 16
  end
end
