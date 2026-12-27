object frmDeletedContracts: TfrmDeletedContracts
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Deleted Contracts'
  ClientHeight = 560
  ClientWidth = 1280
  Color = clBtnFace
  Constraints.MinHeight = 320
  Constraints.MinWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnResize = FormResize
  TextHeight = 17
  object pnlFilter: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 43
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblCount: TLabel
      Left = 1064
      Top = 13
      Width = 200
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object edtSearch: TEdit
      Left = 16
      Top = 8
      Width = 260
      Height = 25
      TabOrder = 0
      OnChange = edtSearchChange
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 43
    Width = 1280
    Height = 463
    Align = alClient
    BorderStyle = bsNone
    ColCount = 14
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 506
    Width = 1280
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblInfo: TLabel
      Left = 16
      Top = 10
      Width = 984
      Height = 34
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
    object btnRestore: TButton
      Left = 1024
      Top = 12
      Width = 124
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Restore'
      TabOrder = 0
      OnClick = btnRestoreClick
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
      TabOrder = 1
    end
  end
  object tmrSearch: TTimer
    Enabled = False
    Interval = 400
    OnTimer = tmrSearchTimer
    Left = 640
    Top = 200
  end
end
