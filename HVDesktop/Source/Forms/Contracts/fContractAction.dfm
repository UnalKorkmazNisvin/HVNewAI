object frmContractAction: TfrmContractAction
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Action'
  ClientHeight = 740
  ClientWidth = 1120
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnShow = FormShow
  TextHeight = 17
  object pgcParts: TPageControl
    Left = 0
    Top = 0
    Width = 1120
    Height = 686
    ActivePage = tabRooms
    Align = alClient
    TabOrder = 1
    object tabRooms: TTabSheet
      Caption = 'Rooms'
    end
    object tabOperators: TTabSheet
      Caption = 'Tour Operators'
      ImageIndex = 1
    end
    object tabPayments: TTabSheet
      Caption = 'Payments'
      ImageIndex = 2
    end
    object tabCombos: TTabSheet
      Caption = 'Combinations'
      ImageIndex = 3
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 1120
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 860
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 884
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      TabOrder = 0
      OnClick = btnSaveClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1000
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
