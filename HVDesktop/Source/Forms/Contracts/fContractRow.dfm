object frmContractRow: TfrmContractRow
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Contract'
  ClientHeight = 400
  ClientWidth = 680
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object lblMemo: TLabel
    Left = 12
    Top = 120
    Width = 656
    Height = 17
    AutoSize = False
    Caption = 'Notes'
    EllipsisPosition = epEndEllipsis
  end
  object mmoText: TMemo
    Left = 12
    Top = 142
    Width = 656
    Height = 190
    MaxLength = 3200
    ScrollBars = ssVertical
    TabOrder = 1
    WantReturns = True
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 680
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 420
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 444
      Top = 12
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
      Left = 560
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
