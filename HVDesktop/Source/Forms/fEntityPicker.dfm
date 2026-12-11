object frmEntityPicker: TfrmEntityPicker
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Select'
  ClientHeight = 640
  ClientWidth = 960
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  OnCloseQuery = FormCloseQuery
  OnShow = FormShow
  TextHeight = 17
  object lblInfo: TLabel
    Left = 24
    Top = 552
    Width = 912
    Height = 17
    AutoSize = False
    Caption = 'Records'
    ShowAccelChar = False
  end
  object edtSearch: TEdit
    Tag = 19060
    Left = 24
    Top = 16
    Width = 912
    Height = 25
    TabOrder = 0
    TextHint = 'Search'
    OnChange = edtSearchChange
    OnKeyDown = edtSearchKeyDown
  end
  object grdRows: TDrawGrid
    Left = 24
    Top = 52
    Width = 912
    Height = 492
    ColCount = 4
    DefaultRowHeight = 28
    DefaultDrawing = False
    FixedCols = 0
    Options = [goHorzLine, goRowSelect, goThumbTracking]
    RowCount = 2
    ScrollBars = ssVertical
    TabOrder = 1
    OnDblClick = grdRowsDblClick
    OnDrawCell = grdRowsDrawCell
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 580
    Width = 960
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object btnRemove: TButton
      Tag = 10216
      Left = 24
      Top = 14
      Width = 120
      Height = 32
      Caption = 'Remove'
      TabOrder = 2
      OnClick = btnRemoveClick
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 152
      Top = 14
      Width = 120
      Height = 32
      Caption = 'Refresh'
      TabOrder = 3
      OnClick = btnRefreshClick
    end
    object btnOk: TButton
      Tag = 10217
      Left = 744
      Top = 14
      Width = 92
      Height = 32
      Caption = 'OK'
      Default = True
      TabOrder = 0
      OnClick = grdRowsDblClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 844
      Top = 14
      Width = 92
      Height = 32
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
    object lblVersion: TLabel
      Left = 288
      Top = 6
      Width = 440
      Height = 48
      Alignment = taCenter
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -11
      Font.Name = 'Segoe UI'
      Font.Style = []
      ParentFont = False
      ShowAccelChar = False
      StyleElements = [seClient, seBorder]
      WordWrap = True
    end
  end
end
