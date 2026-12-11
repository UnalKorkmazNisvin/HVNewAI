object frmLanguageTexts: TfrmLanguageTexts
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Languages Details'
  ClientHeight = 720
  ClientWidth = 1360
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poOwnerFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object lblSubtitle: TLabel
    Left = 24
    Top = 16
    Width = 1312
    Height = 17
    AutoSize = False
    Caption = 'Record'
    EllipsisPosition = epEndEllipsis
    ShowAccelChar = False
  end
  object grdTexts: TStringGrid
    Left = 24
    Top = 44
    Width = 1312
    Height = 608
    ColCount = 3
    DefaultRowHeight = 24
    FixedCols = 1
    FixedRows = 1
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing, goEditing, goTabs, goThumbTracking]
    RowCount = 2
    ScrollBars = ssVertical
    TabOrder = 0
    ColWidths = (
      170
      540
      574)
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 660
    Width = 1360
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object btnTranslate: TButton
      Tag = 23677
      Left = 24
      Top = 14
      Width = 140
      Height = 32
      Caption = 'Translate'
      TabOrder = 2
      OnClick = btnTranslateClick
    end
    object btnOk: TButton
      Tag = 10217
      Left = 1144
      Top = 14
      Width = 92
      Height = 32
      Caption = 'OK'
      ModalResult = 1
      TabOrder = 0
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1244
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
