object frmBookingConfirmations: TfrmBookingConfirmations
  Left = 0
  Top = 0
  Caption = 'Hotel Confirmation'
  ClientHeight = 640
  ClientWidth = 1160
  Color = clBtnFace
  Constraints.MinHeight = 420
  Constraints.MinWidth = 700
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnResize = FormResize
  OnShow = FormShow
  TextHeight = 17
  object pnlActions: TPanel
    Left = 0
    Top = 0
    Width = 1160
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object lblSelected: TLabel
      Left = 658
      Top = 12
      Width = 160
      Height = 17
      AutoSize = False
    end
    object btnSent: TButton
      Left = 12
      Top = 7
      Width = 190
      Height = 27
      Caption = 'Mark as Sent'
      TabOrder = 0
      OnClick = btnSentClick
    end
    object btnAnswer: TButton
      Left = 208
      Top = 7
      Width = 160
      Height = 27
      Caption = 'Hotel Answer'
      TabOrder = 1
      OnClick = btnAnswerClick
    end
    object btnMailAgain: TButton
      Left = 374
      Top = 7
      Width = 150
      Height = 27
      Caption = 'Mail Again'
      TabOrder = 2
      OnClick = btnMailAgainClick
    end
    object btnOpen: TButton
      Left = 530
      Top = 7
      Width = 108
      Height = 27
      Caption = 'Show'
      TabOrder = 3
      OnClick = btnOpenClick
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 41
    Width = 1160
    Height = 491
    Align = alClient
    BorderStyle = bsNone
    ColCount = 12
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 2
    OnDblClick = grdListDblClick
    OnKeyDown = grdListKeyDown
    OnMouseUp = grdListMouseUp
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 532
    Width = 1160
    Height = 108
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 3
    object lblCount: TLabel
      Left = 12
      Top = 72
      Width = 150
      Height = 17
      AutoSize = False
    end
    object lblInfo: TLabel
      Left = 12
      Top = 6
      Width = 1136
      Height = 51
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
      ShowHint = True
      WordWrap = True
    end
    object btnPrevious: TButton
      Left = 842
      Top = 67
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
      Left = 880
      Top = 67
      Width = 34
      Height = 27
      Anchors = [akTop, akRight]
      Caption = '>'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnNextClick
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 924
      Top = 67
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 2
      OnClick = btnRefreshClick
    end
    object btnClose: TButton
      Tag = 10186
      Left = 1040
      Top = 67
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Close'
      ModalResult = 2
      TabOrder = 3
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 500
    OnTimer = tmrSearchTimer
    Left = 640
    Top = 200
  end
end
