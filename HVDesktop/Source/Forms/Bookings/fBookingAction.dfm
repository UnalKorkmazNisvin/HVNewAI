object frmBookingAction: TfrmBookingAction
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  Caption = 'Reservation'
  ClientHeight = 420
  ClientWidth = 780
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnResize = FormResize
  TextHeight = 17
  object pnlHint: TPanel
    Left = 0
    Top = 0
    Width = 780
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object lblHint: TLabel
      Left = 12
      Top = 2
      Width = 756
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
  end
  object grdTargets: TDrawGrid
    Left = 0
    Top = 40
    Width = 780
    Height = 326
    Align = alClient
    BorderStyle = bsNone
    ColCount = 2
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 2
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 366
    Width = 780
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 3
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 460
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnRun: TButton
      Left = 484
      Top = 12
      Width = 168
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Run'
      TabOrder = 0
      OnClick = btnRunClick
    end
    object btnClose: TButton
      Tag = 10236
      Left = 660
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
