object frmRecordNotes: TfrmRecordNotes
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Notes'
  ClientHeight = 600
  ClientWidth = 536
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object grdNotes: TDrawGrid
    Left = 0
    Top = 0
    Width = 536
    Height = 400
    Align = alClient
    ColCount = 3
    DefaultDrawing = False
    DefaultRowHeight = 28
    FixedCols = 0
    RowCount = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 0
    OnDrawCell = grdNotesDrawCell
    OnSelectCell = grdNotesSelectCell
  end
  object pnlEditor: TPanel
    Left = 0
    Top = 400
    Width = 536
    Height = 200
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object txtNote: TMemo
      Left = 0
      Top = 8
      Width = 536
      Height = 148
      Align = alClient
      AlignWithMargins = True
      Margins.Left = 0
      Margins.Top = 8
      Margins.Right = 0
      Margins.Bottom = 0
      MaxLength = 1024
      ScrollBars = ssVertical
      TabOrder = 0
    end
    object pnlButtons: TPanel
      Left = 0
      Top = 156
      Width = 536
      Height = 44
      Align = alBottom
      BevelOuter = bvNone
      TabOrder = 1
      object lblInfo: TLabel
        Left = 264
        Top = 14
        Width = 264
        Height = 17
        Alignment = taRightJustify
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object btnNew: TButton
        Tag = 10179
        Left = 0
        Top = 8
        Width = 80
        Height = 30
        Caption = 'New'
        TabOrder = 0
        OnClick = btnNewClick
      end
      object btnSave: TButton
        Tag = 10177
        Left = 88
        Top = 8
        Width = 80
        Height = 30
        Caption = 'Save'
        TabOrder = 1
        OnClick = btnSaveClick
      end
      object btnDelete: TButton
        Tag = 10187
        Left = 176
        Top = 8
        Width = 80
        Height = 30
        Caption = 'Delete'
        TabOrder = 2
        OnClick = btnDeleteClick
      end
    end
  end
end
