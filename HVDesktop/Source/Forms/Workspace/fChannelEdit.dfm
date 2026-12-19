object frmChannelEdit: TfrmChannelEdit
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Channel'
  ClientHeight = 520
  ClientWidth = 520
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnDestroy = FormDestroy
  TextHeight = 17
  object lblName: TLabel
    Tag = 18229
    Left = 16
    Top = 16
    Width = 488
    Height = 17
    AutoSize = False
    Caption = 'Name'
  end
  object lblTopic: TLabel
    Tag = 17821
    Left = 16
    Top = 72
    Width = 488
    Height = 17
    AutoSize = False
    Caption = 'Topic'
  end
  object lblUsers: TLabel
    Tag = 23702
    Left = 16
    Top = 128
    Width = 488
    Height = 17
    AutoSize = False
    Caption = 'Members'
  end
  object lblInfo: TLabel
    Left = 16
    Top = 446
    Width = 488
    Height = 17
    AutoSize = False
    EllipsisPosition = epEndEllipsis
  end
  object edtName: TEdit
    Left = 16
    Top = 36
    Width = 488
    Height = 25
    MaxLength = 160
    TabOrder = 0
  end
  object edtTopic: TEdit
    Left = 16
    Top = 92
    Width = 488
    Height = 25
    MaxLength = 400
    TabOrder = 1
  end
  object edtSearch: TEdit
    Tag = 19060
    Left = 16
    Top = 148
    Width = 488
    Height = 25
    TabOrder = 2
    OnChange = edtSearchChange
  end
  object grdUsers: TDrawGrid
    Left = 16
    Top = 182
    Width = 488
    Height = 256
    ColCount = 1
    DefaultColWidth = 484
    DefaultDrawing = False
    DefaultRowHeight = 36
    FixedCols = 0
    RowCount = 1
    FixedRows = 0
    Options = []
    ScrollBars = ssVertical
    TabOrder = 3
    OnDblClick = grdUsersDblClick
    OnDrawCell = grdUsersDrawCell
    OnKeyPress = grdUsersKeyPress
    OnMouseUp = grdUsersMouseUp
  end
  object btnSave: TButton
    Tag = 10177
    Left = 284
    Top = 474
    Width = 108
    Height = 30
    Caption = 'Save'
    Default = True
    TabOrder = 4
    OnClick = btnSaveClick
  end
  object btnCancel: TButton
    Tag = 10236
    Left = 396
    Top = 474
    Width = 108
    Height = 30
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 5
  end
  object btnDelete: TButton
    Tag = 10187
    Left = 16
    Top = 474
    Width = 108
    Height = 30
    Caption = 'Delete'
    TabOrder = 6
    Visible = False
    OnClick = btnDeleteClick
  end
end
