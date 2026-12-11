object frmIconPicker: TfrmIconPicker
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Icons'
  ClientHeight = 640
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  OnShow = FormShow
  TextHeight = 17
  object lblInfo: TLabel
    Left = 24
    Top = 552
    Width = 512
    Height = 17
    AutoSize = False
    Caption = 'Icons'
    ShowAccelChar = False
  end
  object edtSearch: TEdit
    Tag = 19060
    Left = 24
    Top = 16
    Width = 512
    Height = 25
    TabOrder = 0
    TextHint = 'Search'
    OnChange = edtSearchChange
    OnKeyDown = edtSearchKeyDown
  end
  object grdIcons: TDrawGrid
    Left = 24
    Top = 52
    Width = 512
    Height = 492
    ColCount = 3
    DefaultRowHeight = 32
    DefaultDrawing = False
    FixedCols = 0
    FixedRows = 1
    Options = [goHorzLine, goRowSelect, goThumbTracking]
    RowCount = 2
    ScrollBars = ssVertical
    TabOrder = 1
    OnDblClick = grdIconsDblClick
    OnDrawCell = grdIconsDrawCell
    ColWidths = (
      56
      70
      360)
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 580
    Width = 560
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object btnNoIcon: TButton
      Tag = 23668
      Left = 24
      Top = 14
      Width = 140
      Height = 32
      Caption = 'Remove icon'
      TabOrder = 2
      OnClick = btnNoIconClick
    end
    object btnOk: TButton
      Tag = 10217
      Left = 344
      Top = 14
      Width = 92
      Height = 32
      Caption = 'OK'
      Default = True
      TabOrder = 0
      OnClick = grdIconsDblClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 444
      Top = 14
      Width = 92
      Height = 32
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
