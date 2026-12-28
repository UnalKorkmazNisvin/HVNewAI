object frmBookingEdit: TfrmBookingEdit
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Reservation'
  ClientHeight = 740
  ClientWidth = 1120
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
  object sbxBody: TScrollBox
    Left = 0
    Top = 0
    Width = 1120
    Height = 686
    HorzScrollBar.Visible = False
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 0
    object pnlBody: TPanel
      Left = 0
      Top = 0
      Width = 1120
      Height = 686
      Align = alTop
      BevelOuter = bvNone
      ShowCaption = False
      TabOrder = 0
      object pgcItems: TPageControl
        Left = 0
        Top = 0
        Width = 1120
        Height = 686
        ActivePage = tabRooms
        Align = alClient
        TabOrder = 0
        OnChange = pgcItemsChange
        object tabRooms: TTabSheet
          Tag = 19238
          Caption = 'Rooms'
          object pnlRoomButtons: TPanel
            Left = 0
            Top = 0
            Width = 1112
            Height = 41
            Align = alTop
            BevelOuter = bvNone
            ShowCaption = False
            TabOrder = 0
            object btnAddRoom: TButton
              Tag = 10981
              Left = 8
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Add'
              TabOrder = 0
              OnClick = btnAddRoomClick
            end
            object btnDeleteRoom: TButton
              Tag = 10187
              Left = 124
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Delete'
              TabOrder = 1
              OnClick = btnDeleteRoomClick
            end
          end
          object grdRooms: TDrawGrid
            Left = 0
            Top = 41
            Width = 1112
            Height = 440
            Align = alClient
            BorderStyle = bsNone
            ColCount = 8
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 1
          end
        end
        object tabGuests: TTabSheet
          Tag = 19184
          Caption = 'Guests'
          object pnlGuestButtons: TPanel
            Left = 0
            Top = 0
            Width = 1112
            Height = 41
            Align = alTop
            BevelOuter = bvNone
            ShowCaption = False
            TabOrder = 0
            object btnAddGuest: TButton
              Tag = 10981
              Left = 8
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Add'
              TabOrder = 0
              OnClick = btnAddGuestClick
            end
            object btnDeleteGuest: TButton
              Tag = 10187
              Left = 124
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Delete'
              TabOrder = 1
              OnClick = btnDeleteGuestClick
            end
          end
          object grdGuests: TDrawGrid
            Left = 0
            Top = 41
            Width = 1112
            Height = 440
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
        object tabFlights: TTabSheet
          Tag = 12260
          Caption = 'Flights'
          object pnlFlightButtons: TPanel
            Left = 0
            Top = 0
            Width = 1112
            Height = 41
            Align = alTop
            BevelOuter = bvNone
            ShowCaption = False
            TabOrder = 0
            object btnAddFlight: TButton
              Tag = 10981
              Left = 8
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Add'
              TabOrder = 0
              OnClick = btnAddFlightClick
            end
            object btnDeleteFlight: TButton
              Tag = 10187
              Left = 124
              Top = 7
              Width = 110
              Height = 27
              Caption = 'Delete'
              TabOrder = 1
              OnClick = btnDeleteFlightClick
            end
          end
          object grdFlights: TDrawGrid
            Left = 0
            Top = 41
            Width = 1112
            Height = 440
            Align = alClient
            BorderStyle = bsNone
            ColCount = 8
            DefaultDrawing = False
            DefaultRowHeight = 26
            FixedCols = 0
            Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
            TabOrder = 1
          end
        end
      end
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 686
    Width = 1120
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 860
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ParentShowHint = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 884
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      TabOrder = 0
      OnClick = btnSaveClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1000
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
