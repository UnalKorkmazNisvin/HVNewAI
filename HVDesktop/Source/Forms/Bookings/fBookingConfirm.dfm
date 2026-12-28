object frmBookingConfirm: TfrmBookingConfirm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Hotel Confirmation'
  ClientHeight = 284
  ClientWidth = 640
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlHint: TPanel
    Left = 0
    Top = 0
    Width = 640
    Height = 98
    Align = alTop
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 1
    object lblHint: TLabel
      Left = 12
      Top = 8
      Width = 616
      Height = 88
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowAccelChar = False
      WordWrap = True
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 230
    Width = 640
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    ShowCaption = False
    TabOrder = 2
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 298
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowAccelChar = False
      ShowHint = True
      WordWrap = True
    end
    object btnRun: TButton
      Left = 322
      Top = 12
      Width = 190
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      Default = True
      TabOrder = 0
      OnClick = btnRunClick
    end
    object btnClose: TButton
      Tag = 10236
      Left = 520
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
