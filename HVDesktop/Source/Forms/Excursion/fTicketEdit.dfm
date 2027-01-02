object frmTicketEdit: TfrmTicketEdit
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Ticket'
  ClientHeight = 420
  ClientWidth = 790
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlFooter: TPanel
    Left = 0
    Top = 346
    Width = 790
    Height = 74
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object lblPrice: TLabel
      Left = 12
      Top = 8
      Width = 530
      Height = 20
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -15
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblInfo: TLabel
      Left = 12
      Top = 32
      Width = 530
      Height = 36
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 554
      Top = 22
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      Default = True
      TabOrder = 0
      OnClick = btnSaveClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 670
      Top = 22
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
