object frmContractAverageRates: TfrmContractAverageRates
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Average Rates'
  ClientHeight = 680
  ClientWidth = 1280
  Color = clBtnFace
  Constraints.MinHeight = 320
  Constraints.MinWidth = 800
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnResize = FormResize
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Left = 16
      Top = 12
      Width = 1248
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
    end
  end
  object grdPeriods: TDrawGrid
    Left = 0
    Top = 41
    Width = 1280
    Height = 319
    Align = alClient
    BorderStyle = bsNone
    ColCount = 2
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
    TabOrder = 1
  end
  object splRooms: TSplitter
    Cursor = crVSplit
    Left = 0
    Top = 360
    Width = 1280
    Height = 5
    Align = alBottom
    MinSize = 100
    OnMoved = FormResize
  end
  object grdRooms: TDrawGrid
    Left = 0
    Top = 365
    Width = 1280
    Height = 261
    Align = alBottom
    BorderStyle = bsNone
    ColCount = 8
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 2
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 626
    Width = 1280
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblInfo: TLabel
      Left = 16
      Top = 10
      Width = 1132
      Height = 34
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1156
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 0
    end
  end
end
