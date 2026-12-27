object frmContractRateHistory: TfrmContractRateHistory
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Price History'
  ClientHeight = 480
  ClientWidth = 1100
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
    Width = 1100
    Height = 41
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Left = 16
      Top = 12
      Width = 852
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
    end
    object lblCount: TLabel
      Left = 884
      Top = 12
      Width = 200
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
  end
  object grdList: TDrawGrid
    Left = 0
    Top = 41
    Width = 1100
    Height = 385
    Align = alClient
    BorderStyle = bsNone
    ColCount = 9
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 426
    Width = 1100
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object lblInfo: TLabel
      Left = 16
      Top = 10
      Width = 952
      Height = 34
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 976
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
