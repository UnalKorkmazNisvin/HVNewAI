object frmNotifications: TfrmNotifications
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Notifications'
  ClientHeight = 600
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnDestroy = FormDestroy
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
    object btnRefresh: TButton
      Tag = 10241
      Left = 24
      Top = 6
      Width = 36
      Height = 30
      TabOrder = 0
      OnClick = btnRefreshClick
    end
    object btnMarkAll: TButton
      Tag = 23704
      Left = 68
      Top = 6
      Width = 160
      Height = 30
      Caption = 'Mark all as read'
      TabOrder = 1
      OnClick = btnMarkAllClick
    end
    object chkUnread: TCheckBox
      Tag = 23705
      Left = 244
      Top = 12
      Width = 220
      Height = 19
      Caption = 'Unread only'
      TabOrder = 2
      OnClick = chkUnreadClick
    end
  end
  object pnlList: TPanel
    Left = 0
    Top = 100
    Width = 1000
    Height = 500
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    OnResize = pnlListResize
    object lblEmpty: TLabel
      Left = 24
      Top = 24
      Width = 400
      Height = 17
      AutoSize = False
    end
    object grdItems: TDrawGrid
      Left = 0
      Top = 0
      Width = 1000
      Height = 500
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultColWidth = 1000
      DefaultDrawing = False
      DefaultRowHeight = 68
      FixedCols = 0
      RowCount = 1
      FixedRows = 0
      Options = []
      ScrollBars = ssVertical
      TabOrder = 0
      OnDblClick = grdItemsDblClick
      OnDrawCell = grdItemsDrawCell
      OnKeyDown = grdItemsKeyDown
      OnSelectCell = grdItemsSelectCell
    end
  end
end
