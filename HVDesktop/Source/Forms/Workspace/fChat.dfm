object frmChat: TfrmChat
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Chat'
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
  object pnlList: TPanel
    Left = 0
    Top = 56
    Width = 340
    Height = 544
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    OnResize = pnlListResize
    object pnlListTools: TPanel
      Left = 0
      Top = 0
      Width = 340
      Height = 44
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object btnNew: TButton
        Tag = 10179
        Left = 16
        Top = 6
        Width = 92
        Height = 30
        Caption = 'New'
        TabOrder = 0
        OnClick = btnNewClick
      end
      object btnRefresh: TButton
        Tag = 10241
        Left = 112
        Top = 6
        Width = 36
        Height = 30
        TabOrder = 1
        OnClick = btnRefreshClick
      end
      object edtSearch: TEdit
        Tag = 19060
        Left = 156
        Top = 8
        Width = 168
        Height = 25
        TabOrder = 2
        OnChange = edtSearchChange
      end
    end
    object grdChannels: TDrawGrid
      Left = 0
      Top = 44
      Width = 340
      Height = 500
      Align = alClient
      BorderStyle = bsNone
      ColCount = 1
      DefaultColWidth = 340
      DefaultDrawing = False
      DefaultRowHeight = 68
      FixedCols = 0
      RowCount = 1
      FixedRows = 0
      Options = []
      ScrollBars = ssVertical
      TabOrder = 1
      OnDrawCell = grdChannelsDrawCell
      OnSelectCell = grdChannelsSelectCell
    end
  end
  object pnlChat: TPanel
    Left = 340
    Top = 56
    Width = 660
    Height = 544
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlChatHeader: TPanel
      Left = 0
      Top = 0
      Width = 660
      Height = 56
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblChannel: TLabel
        Left = 16
        Top = 8
        Width = 500
        Height = 21
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -15
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object lblTopic: TLabel
        Left = 16
        Top = 31
        Width = 500
        Height = 17
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object btnMembers: TButton
        Tag = 23702
        Left = 528
        Top = 13
        Width = 116
        Height = 30
        Anchors = [akTop, akRight]
        Caption = 'Members'
        TabOrder = 0
        OnClick = btnMembersClick
      end
    end
    object pnlOlder: TPanel
      Left = 0
      Top = 56
      Width = 660
      Height = 38
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 1
      Visible = False
      object btnOlder: TButton
        Left = 16
        Top = 4
        Width = 220
        Height = 30
        Caption = 'Load earlier messages'
        TabOrder = 0
        OnClick = btnOlderClick
      end
    end
    object pnlCompose: TPanel
      Left = 0
      Top = 448
      Width = 660
      Height = 96
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 3
      object txtMessage: TMemo
        Left = 16
        Top = 8
        Width = 504
        Height = 80
        Anchors = [akLeft, akTop, akRight, akBottom]
        ScrollBars = ssVertical
        TabOrder = 0
        OnKeyDown = txtMessageKeyDown
      end
      object btnSend: TButton
        Tag = 10185
        Left = 528
        Top = 8
        Width = 116
        Height = 30
        Anchors = [akTop, akRight]
        Caption = 'Send'
        TabOrder = 1
        OnClick = btnSendClick
      end
    end
    object pnlMessages: TPanel
      Left = 0
      Top = 94
      Width = 660
      Height = 354
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 2
      OnResize = pnlMessagesResize
      object lblEmpty: TLabel
        Left = 24
        Top = 24
        Width = 400
        Height = 17
        AutoSize = False
      end
      object grdMessages: TDrawGrid
        Left = 0
        Top = 0
        Width = 660
        Height = 354
        Align = alClient
        BorderStyle = bsNone
        ColCount = 1
        DefaultColWidth = 640
        DefaultDrawing = False
        FixedCols = 0
        RowCount = 1
        FixedRows = 0
        Options = []
        ScrollBars = ssVertical
        TabOrder = 0
        OnDrawCell = grdMessagesDrawCell
      end
    end
  end
end
