object frmHotelFactsheets: TfrmHotelFactsheets
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'FactSheets'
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
      Width = 576
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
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
  object pnlLeft: TPanel
    Left = 0
    Top = 56
    Width = 380
    Height = 644
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object pnlFilter: TPanel
      Left = 0
      Top = 0
      Width = 380
      Height = 76
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblCount: TLabel
        Left = 200
        Top = 48
        Width = 168
        Height = 17
        Alignment = taRightJustify
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object edtSearch: TEdit
        Left = 12
        Top = 8
        Width = 260
        Height = 25
        Anchors = [akLeft, akTop, akRight]
        TabOrder = 0
        OnChange = edtSearchChange
      end
      object btnNew: TButton
        Tag = 10179
        Left = 280
        Top = 7
        Width = 88
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'New'
        TabOrder = 1
        OnClick = btnNewClick
      end
      object cmbStatus: TComboBox
        Left = 12
        Top = 43
        Width = 180
        Height = 25
        Style = csDropDownList
        DropDownCount = 24
        TabOrder = 2
        OnChange = cmbStatusChange
      end
    end
    object grdList: TDrawGrid
      Left = 0
      Top = 76
      Width = 380
      Height = 568
      Align = alClient
      BorderStyle = bsNone
      ColCount = 5
      DefaultDrawing = False
      DefaultRowHeight = 26
      FixedCols = 0
      Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
      TabOrder = 1
    end
  end
  object splMain: TSplitter
    Left = 380
    Top = 56
    Width = 5
    Height = 644
    OnMoved = splMainMoved
  end
  object pnlRight: TPanel
    Left = 385
    Top = 56
    Width = 815
    Height = 644
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlActions: TPanel
      Left = 0
      Top = 0
      Width = 815
      Height = 43
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblStatus: TLabel
        Left = 12
        Top = 13
        Width = 250
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -13
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object btnDelete: TButton
        Tag = 10187
        Left = 270
        Top = 8
        Width = 90
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Delete'
        TabOrder = 0
        OnClick = btnDeleteClick
      end
      object btnArchive: TButton
        Left = 366
        Top = 8
        Width = 96
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Archive'
        TabOrder = 1
        OnClick = btnArchiveClick
      end
      object btnDraft: TButton
        Left = 468
        Top = 8
        Width = 130
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Return to Draft'
        TabOrder = 2
        OnClick = btnDraftClick
      end
      object btnApprove: TButton
        Tag = 10251
        Left = 604
        Top = 8
        Width = 96
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Approve'
        TabOrder = 3
        OnClick = btnApproveClick
      end
      object btnSave: TButton
        Tag = 10177
        Left = 706
        Top = 8
        Width = 96
        Height = 27
        Anchors = [akTop, akRight]
        Caption = 'Save'
        TabOrder = 4
        OnClick = btnSaveClick
      end
    end
    object pnlHotel: TPanel
      Left = 0
      Top = 43
      Width = 815
      Height = 34
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 1
      object lblHotel: TLabel
        Left = 12
        Top = 8
        Width = 80
        Height = 17
        AutoSize = False
      end
      object lblCardRooms: TLabel
        Left = 474
        Top = 8
        Width = 328
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object edtHotel: TEdit
        Left = 96
        Top = 4
        Width = 330
        Height = 25
        ReadOnly = True
        TabStop = False
        TabOrder = 0
      end
      object btnHotel: TButton
        Left = 430
        Top = 3
        Width = 34
        Height = 27
        Caption = '...'
        TabOrder = 1
        OnClick = btnHotelClick
      end
    end
    object pgcDetails: TPageControl
      Left = 0
      Top = 77
      Width = 815
      Height = 567
      ActivePage = tabItems
      Align = alClient
      TabOrder = 2
      OnChange = pgcDetailsChange
      object tabItems: TTabSheet
        Tag = 22243
        Caption = 'Features'
        object grdItems: TDrawGrid
          Left = 0
          Top = 0
          Width = 807
          Height = 492
          Align = alClient
          BorderStyle = bsNone
          ColCount = 6
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object pnlItemButtons: TPanel
          Left = 0
          Top = 492
          Width = 807
          Height = 43
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 1
          object btnItemNew: TButton
            Tag = 10179
            Left = 12
            Top = 8
            Width = 90
            Height = 27
            Caption = 'New'
            TabOrder = 0
            OnClick = btnItemNewClick
          end
          object btnItemSave: TButton
            Tag = 10177
            Left = 108
            Top = 8
            Width = 90
            Height = 27
            Caption = 'Save'
            TabOrder = 1
            OnClick = btnItemSaveClick
          end
          object btnItemDelete: TButton
            Tag = 10187
            Left = 204
            Top = 8
            Width = 90
            Height = 27
            Caption = 'Delete'
            TabOrder = 2
            OnClick = btnItemDeleteClick
          end
        end
      end
      object tabRooms: TTabSheet
        Tag = 19238
        Caption = 'Rooms'
        ImageIndex = 1
        object grdRooms: TDrawGrid
          Left = 0
          Top = 0
          Width = 807
          Height = 382
          Align = alClient
          BorderStyle = bsNone
          ColCount = 7
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object pnlMatch: TPanel
          Left = 0
          Top = 382
          Width = 807
          Height = 110
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 1
          object lblMatch: TLabel
            Left = 12
            Top = 2
            Width = 300
            Height = 17
            AutoSize = False
          end
          object clbRooms: TCheckListBox
            Left = 12
            Top = 22
            Width = 783
            Height = 84
            Anchors = [akLeft, akTop, akRight]
            Columns = 3
            ItemHeight = 20
            TabOrder = 0
            OnClickCheck = clbRoomsClickCheck
          end
        end
        object pnlRoomButtons: TPanel
          Left = 0
          Top = 492
          Width = 807
          Height = 43
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 2
          object btnRoomNew: TButton
            Tag = 10179
            Left = 12
            Top = 8
            Width = 90
            Height = 27
            Caption = 'New'
            TabOrder = 0
            OnClick = btnRoomNewClick
          end
          object btnRoomSave: TButton
            Tag = 10177
            Left = 108
            Top = 8
            Width = 90
            Height = 27
            Caption = 'Save'
            TabOrder = 1
            OnClick = btnRoomSaveClick
          end
          object btnRoomDelete: TButton
            Tag = 10187
            Left = 204
            Top = 8
            Width = 90
            Height = 27
            Caption = 'Delete'
            TabOrder = 2
            OnClick = btnRoomDeleteClick
          end
        end
      end
      object tabFiles: TTabSheet
        Tag = 18349
        Caption = 'Documents'
        ImageIndex = 2
        object grdFiles: TDrawGrid
          Left = 0
          Top = 0
          Width = 807
          Height = 457
          Align = alClient
          BorderStyle = bsNone
          ColCount = 4
          DefaultDrawing = False
          DefaultRowHeight = 26
          FixedCols = 0
          Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
          TabOrder = 0
        end
        object pnlFiles: TPanel
          Left = 0
          Top = 457
          Width = 807
          Height = 78
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 1
          object lblLanguage: TLabel
            Left = 12
            Top = 12
            Width = 80
            Height = 17
            AutoSize = False
          end
          object cmbLanguage: TComboBox
            Left = 96
            Top = 8
            Width = 70
            Height = 25
            Style = csDropDownList
            DropDownCount = 24
            TabOrder = 0
          end
          object btnUpload: TButton
            Tag = 10245
            Left = 174
            Top = 7
            Width = 110
            Height = 27
            Caption = 'Add File'
            TabOrder = 1
            OnClick = btnUploadClick
          end
          object btnOpen: TButton
            Tag = 12235
            Left = 290
            Top = 7
            Width = 90
            Height = 27
            Caption = 'Open'
            TabOrder = 2
            OnClick = btnOpenClick
          end
          object btnFileSave: TButton
            Tag = 10177
            Left = 386
            Top = 7
            Width = 90
            Height = 27
            Caption = 'Save'
            TabOrder = 3
            OnClick = btnFileSaveClick
          end
          object btnUnlink: TButton
            Left = 482
            Top = 7
            Width = 120
            Height = 27
            Caption = 'Unlink'
            TabOrder = 4
            OnClick = btnUnlinkClick
          end
          object cmbAvailable: TComboBox
            Left = 96
            Top = 43
            Width = 380
            Height = 25
            Style = csDropDownList
            DropDownCount = 24
            TabOrder = 5
            OnChange = cmbAvailableChange
          end
          object btnLink: TButton
            Left = 482
            Top = 42
            Width = 120
            Height = 27
            Caption = 'Link File'
            TabOrder = 6
            OnClick = btnLinkClick
          end
          object btnExtract: TButton
            Left = 610
            Top = 7
            Width = 170
            Height = 27
            Caption = 'Read with AI'
            TabOrder = 7
            OnClick = btnExtractClick
          end
        end
      end
      object tabProposal: TTabSheet
        Tag = 19177
        Caption = 'Suggestions'
        ImageIndex = 3
        TabVisible = False
        object pnlProposal: TPanel
          Left = 0
          Top = 0
          Width = 807
          Height = 34
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 0
          object lblProposal: TLabel
            Left = 12
            Top = 8
            Width = 783
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
            ShowAccelChar = False
          end
        end
        object pnlSeason: TPanel
          Left = 0
          Top = 34
          Width = 807
          Height = 26
          Align = alTop
          BevelOuter = bvNone
          TabOrder = 4
          Visible = False
          object lblSeason: TLabel
            Left = 12
            Top = 3
            Width = 783
            Height = 17
            Anchors = [akLeft, akTop, akRight]
            AutoSize = False
            EllipsisPosition = epEndEllipsis
            ParentShowHint = False
            ShowAccelChar = False
            ShowHint = True
          end
        end
        object clbProposal: TCheckListBox
          Left = 0
          Top = 34
          Width = 807
          Height = 358
          Align = alClient
          ItemHeight = 20
          TabOrder = 1
          OnClick = clbProposalClick
          OnClickCheck = clbProposalClickCheck
        end
        object mmoProposal: TMemo
          Left = 0
          Top = 392
          Width = 807
          Height = 100
          Align = alBottom
          ReadOnly = True
          ScrollBars = ssVertical
          TabOrder = 2
        end
        object pnlProposalButtons: TPanel
          Left = 0
          Top = 492
          Width = 807
          Height = 43
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 3
          object btnProposalAdd: TButton
            Left = 12
            Top = 8
            Width = 150
            Height = 27
            Caption = 'Add Selected'
            TabOrder = 0
            OnClick = btnProposalAddClick
          end
          object btnProposalAll: TButton
            Tag = 12762
            Left = 168
            Top = 8
            Width = 120
            Height = 27
            Caption = 'Select All'
            TabOrder = 1
            OnClick = btnProposalAllClick
          end
          object btnProposalNone: TButton
            Left = 294
            Top = 8
            Width = 150
            Height = 27
            Caption = 'Clear Selection'
            TabOrder = 2
            OnClick = btnProposalNoneClick
          end
          object btnProposalDiscard: TButton
            Left = 450
            Top = 8
            Width = 170
            Height = 27
            Caption = 'Discard Suggestions'
            TabOrder = 3
            OnClick = btnProposalDiscardClick
          end
        end
      end
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 400
    OnTimer = tmrSearchTimer
    Left = 328
    Top = 8
  end
  object tmrProposal: TTimer
    Enabled = False
    Interval = 5000
    OnTimer = tmrProposalTimer
    Left = 400
    Top = 8
  end
end
