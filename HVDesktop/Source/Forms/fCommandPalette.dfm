object frmCommandPalette: TfrmCommandPalette
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Go to'
  ClientHeight = 420
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  TextHeight = 17
  object edtFilter: TEdit
    Left = 16
    Top = 16
    Width = 528
    Height = 25
    TabOrder = 0
    TextHint = 'Type a form or module name'
    OnChange = edtFilterChange
    OnKeyDown = edtFilterKeyDown
  end
  object lstCommands: TListBox
    Left = 16
    Top = 52
    Width = 528
    Height = 352
    ItemHeight = 22
    TabOrder = 1
    OnDblClick = lstCommandsDblClick
    OnKeyDown = lstCommandsKeyDown
  end
end
