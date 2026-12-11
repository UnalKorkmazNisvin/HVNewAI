object frmUserProfile: TfrmUserProfile
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'My profile'
  ClientHeight = 548
  ClientWidth = 520
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  TextHeight = 17
  object pbAvatar: TPaintBox
    Left = 24
    Top = 20
    Width = 48
    Height = 48
    OnPaint = pbAvatarPaint
  end
  object lblFullName: TLabel
    Left = 88
    Top = 22
    Width = 408
    Height = 21
    AutoSize = False
    Caption = 'Full name'
    EllipsisPosition = epEndEllipsis
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
    ShowAccelChar = False
  end
  object lblLoginName: TLabel
    Left = 88
    Top = 46
    Width = 408
    Height = 17
    AutoSize = False
    Caption = 'Login name'
    EllipsisPosition = epEndEllipsis
    ShowAccelChar = False
  end
  object lblLanguage: TLabel
    Tag = 10717
    Left = 24
    Top = 88
    Width = 57
    Height = 17
    Caption = 'Language'
    FocusControl = cbxLanguage
  end
  object lblIcon: TLabel
    Tag = 10835
    Left = 24
    Top = 148
    Width = 24
    Height = 17
    Caption = 'Icon'
    FocusControl = edtIconSearch
  end
  object lblIconName: TLabel
    Left = 24
    Top = 392
    Width = 360
    Height = 17
    AutoSize = False
    Caption = 'No icon'
    EllipsisPosition = epEndEllipsis
    ShowAccelChar = False
  end
  object lblPassword: TLabel
    Tag = 20502
    Left = 24
    Top = 432
    Width = 472
    Height = 17
    AutoSize = False
    Caption = 'Change password (leave empty to keep the current password)'
  end
  object cbxLanguage: TComboBox
    Left = 24
    Top = 108
    Width = 472
    Height = 25
    Style = csDropDownList
    TabOrder = 0
  end
  object edtIconSearch: TEdit
    Tag = 19060
    Left = 24
    Top = 168
    Width = 472
    Height = 25
    TabOrder = 1
    TextHint = 'Search icons'
    OnChange = edtIconSearchChange
  end
  object grdIcons: TDrawGrid
    Left = 24
    Top = 200
    Width = 472
    Height = 184
    ColCount = 10
    DefaultColWidth = 44
    DefaultRowHeight = 44
    DefaultDrawing = False
    FixedCols = 0
    FixedRows = 0
    Options = [goThumbTracking]
    RowCount = 1
    ScrollBars = ssVertical
    TabOrder = 2
    OnClick = grdIconsClick
    OnDrawCell = grdIconsDrawCell
    OnSelectCell = grdIconsSelectCell
  end
  object btnNoIcon: TButton
    Tag = 23668
    Left = 396
    Top = 388
    Width = 100
    Height = 28
    Caption = 'Remove icon'
    TabOrder = 3
    OnClick = btnNoIconClick
  end
  object edtCurrentPassword: TEdit
    Tag = 20499
    Left = 24
    Top = 454
    Width = 150
    Height = 25
    PasswordChar = '*'
    TabOrder = 4
    TextHint = 'Current password'
  end
  object edtNewPassword: TEdit
    Tag = 20500
    Left = 185
    Top = 454
    Width = 150
    Height = 25
    PasswordChar = '*'
    TabOrder = 5
    TextHint = 'New password'
  end
  object edtConfirmPassword: TEdit
    Tag = 10992
    Left = 346
    Top = 454
    Width = 150
    Height = 25
    PasswordChar = '*'
    TabOrder = 6
    TextHint = 'New password again'
  end
  object btnSave: TButton
    Tag = 10177
    Left = 300
    Top = 502
    Width = 92
    Height = 30
    Caption = 'Save'
    Default = True
    TabOrder = 7
    OnClick = btnSaveClick
  end
  object btnClose: TButton
    Tag = 10186
    Left = 404
    Top = 502
    Width = 92
    Height = 30
    Cancel = True
    Caption = 'Close'
    ModalResult = 2
    TabOrder = 8
  end
end
