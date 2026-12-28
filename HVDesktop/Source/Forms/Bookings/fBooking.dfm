object frmBooking: TfrmBooking
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Reservation'
  ClientHeight = 720
  ClientWidth = 1120
  Color = clBtnFace
  Constraints.MinHeight = 460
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
    Width = 1120
    Height = 43
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 0
    object btnConfirm: TButton
      Left = 12
      Top = 8
      Width = 110
      Height = 27
      Caption = 'Confirm'
      TabOrder = 0
      OnClick = btnActionClick
    end
    object btnCancelBooking: TButton
      Left = 128
      Top = 8
      Width = 150
      Height = 27
      Caption = 'Cancel Reservation'
      TabOrder = 1
      OnClick = btnActionClick
    end
    object btnReopen: TButton
      Left = 284
      Top = 8
      Width = 120
      Height = 27
      Caption = 'Reopen'
      TabOrder = 2
      OnClick = btnActionClick
    end
    object btnNoShow: TButton
      Left = 410
      Top = 8
      Width = 100
      Height = 27
      Caption = 'No Show'
      TabOrder = 3
      OnClick = btnActionClick
    end
    object btnRecalculate: TButton
      Left = 516
      Top = 8
      Width = 140
      Height = 27
      Caption = 'Recalculate'
      TabOrder = 4
      OnClick = btnActionClick
    end
    object btnLock: TButton
      Left = 662
      Top = 8
      Width = 90
      Height = 27
      Caption = 'Lock'
      TabOrder = 5
      OnClick = btnActionClick
    end
    object btnUnlock: TButton
      Left = 758
      Top = 8
      Width = 110
      Height = 27
      Caption = 'Unlock'
      TabOrder = 6
      OnClick = btnActionClick
    end
    object chkAllRooms: TCheckBox
      Left = 884
      Top = 11
      Width = 220
      Height = 21
      Caption = 'All Rooms'
      Checked = True
      State = cbChecked
      TabOrder = 7
      OnClick = chkAllRoomsClick
    end
  end
  object sbxBody: TScrollBox
    Left = 0
    Top = 43
    Width = 1120
    Height = 623
    HorzScrollBar.Visible = False
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 1
    object pnlBody: TPanel
      Left = 0
      Top = 0
      Width = 1120
      Height = 623
      Align = alTop
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object grdGeneral: TDrawGrid
        Left = 0
        Top = 0
        Width = 1120
        Height = 216
        Align = alTop
        BorderStyle = bsNone
        ColCount = 4
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
        TabOrder = 0
      end
      object pgcDetails: TPageControl
        Left = 0
        Top = 216
        Width = 1120
        Height = 407
        ActivePage = tabRooms
        Align = alClient
        TabOrder = 1
        OnChange = pgcDetailsChange
        object tabRooms: TTabSheet
          Tag = 19238
          Caption = 'Rooms'
          object grdRooms: TDrawGrid
            Left = 0
            Top = 0
            Width = 1112
            Height = 155
            Align = alClient
            BorderStyle = bsNone
            ColCount = 13
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 0
          end
          object splRooms: TSplitter
            Cursor = crVSplit
            Left = 0
            Top = 155
            Width = 1112
            Height = 5
            Align = alBottom
            OnMoved = FormResize
          end
          object pnlRoom: TPanel
            Left = 0
            Top = 160
            Width = 1112
            Height = 215
            Align = alBottom
            BevelOuter = bvNone
            ShowCaption = False
            TabOrder = 1
            object grdNights: TDrawGrid
              Left = 0
              Top = 0
              Width = 400
              Height = 215
              Align = alLeft
              BorderStyle = bsNone
              ColCount = 3
              DefaultDrawing = False
              DefaultRowHeight = 26
              FixedCols = 0
              Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
              TabOrder = 0
            end
            object splNights: TSplitter
              Left = 400
              Top = 0
              Width = 5
              Height = 215
              OnMoved = FormResize
            end
            object grdExtras: TDrawGrid
              Left = 405
              Top = 0
              Width = 707
              Height = 215
              Align = alClient
              BorderStyle = bsNone
              ColCount = 3
              DefaultDrawing = False
              DefaultRowHeight = 26
              FixedCols = 0
              Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
              TabOrder = 1
            end
          end
        end
        object tabGuests: TTabSheet
          Tag = 19184
          Caption = 'Guests'
          object grdGuests: TDrawGrid
            Left = 0
            Top = 0
            Width = 1112
            Height = 375
            Align = alClient
            BorderStyle = bsNone
            ColCount = 7
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 0
          end
        end
        object tabFlights: TTabSheet
          Tag = 12260
          Caption = 'Flights'
          object grdFlights: TDrawGrid
            Left = 0
            Top = 0
            Width = 1112
            Height = 375
            Align = alClient
            BorderStyle = bsNone
            ColCount = 9
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 0
          end
        end
        object tabConfirmations: TTabSheet
          Tag = 10160
          Caption = 'Hotel Confirmation'
          object pnlConfirm: TPanel
            Left = 0
            Top = 0
            Width = 1112
            Height = 65
            Align = alTop
            BevelOuter = bvNone
            ShowCaption = False
            TabOrder = 0
            object lblConfirm: TLabel
              Left = 374
              Top = 7
              Width = 726
              Height = 51
              Anchors = [akLeft, akTop, akRight]
              AutoSize = False
              EllipsisPosition = epEndEllipsis
              ShowAccelChar = False
              ShowHint = True
              WordWrap = True
            end
            object btnConfirmSent: TButton
              Left = 12
              Top = 7
              Width = 190
              Height = 27
              Caption = 'Mark as Sent'
              TabOrder = 0
              OnClick = btnConfirmSentClick
            end
            object btnConfirmAnswer: TButton
              Left = 208
              Top = 7
              Width = 160
              Height = 27
              Caption = 'Hotel Answer'
              TabOrder = 1
              OnClick = btnConfirmAnswerClick
            end
          end
          object grdConfirmations: TDrawGrid
            Left = 0
            Top = 65
            Width = 1112
            Height = 310
            Align = alClient
            BorderStyle = bsNone
            ColCount = 10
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
          object grdHistory: TDrawGrid
            Left = 0
            Top = 0
            Width = 1112
            Height = 375
            Align = alClient
            BorderStyle = bsNone
            ColCount = 6
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 0
          end
        end
      end
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 666
    Width = 1120
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
    object lblInfo: TLabel
      Left = 12
      Top = 18
      Width = 628
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnEdit: TButton
      Tag = 22584
      Left = 652
      Top = 13
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Update'
      TabOrder = 0
      OnClick = btnEditClick
    end
    object btnCopy: TButton
      Tag = 23110
      Left = 768
      Top = 13
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Copy'
      TabOrder = 1
      OnClick = btnCopyClick
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 884
      Top = 13
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 2
      OnClick = btnRefreshClick
    end
    object btnClose: TButton
      Tag = 10186
      Left = 1000
      Top = 13
      Width = 108
      Height = 27
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Close'
      ModalResult = 2
      TabOrder = 3
    end
  end
end
