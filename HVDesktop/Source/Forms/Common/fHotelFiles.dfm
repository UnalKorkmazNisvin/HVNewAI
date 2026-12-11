object frmHotelFiles: TfrmHotelFiles
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Documents'
  ClientHeight = 600
  ClientWidth = 536
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object grdFiles: TDrawGrid
    Left = 0
    Top = 0
    Width = 536
    Height = 556
    Align = alClient
    ColCount = 5
    DefaultDrawing = False
    DefaultRowHeight = 28
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 0
    OnDblClick = grdFilesDblClick
    OnDrawCell = grdFilesDrawCell
    OnSelectCell = grdFilesSelectCell
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 556
    Width = 536
    Height = 44
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object lblInfo: TLabel
      Left = 360
      Top = 14
      Width = 168
      Height = 17
      Alignment = taRightJustify
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnAdd: TButton
      Tag = 10245
      Left = 0
      Top = 8
      Width = 84
      Height = 30
      Caption = 'Add File'
      TabOrder = 0
      OnClick = btnAddClick
    end
    object btnOpen: TButton
      Tag = 12235
      Left = 90
      Top = 8
      Width = 84
      Height = 30
      Caption = 'Open'
      TabOrder = 1
      OnClick = btnOpenClick
    end
    object btnSaveAs: TButton
      Tag = 10183
      Left = 180
      Top = 8
      Width = 84
      Height = 30
      Caption = 'Save as'
      TabOrder = 2
      OnClick = btnSaveAsClick
    end
    object btnDelete: TButton
      Tag = 10187
      Left = 270
      Top = 8
      Width = 84
      Height = 30
      Caption = 'Delete'
      TabOrder = 3
      OnClick = btnDeleteClick
    end
  end
end
