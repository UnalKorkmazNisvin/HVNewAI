object frmMessage: TfrmMessage
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'HappyVerse'
  ClientHeight = 300
  ClientWidth = 440
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  TextHeight = 17
  object imgBanner: TImage
    Left = 0
    Top = 0
    Width = 440
    Height = 150
  end
  object pbIcon: TPaintBox
    Left = 24
    Top = 170
    Width = 40
    Height = 40
    OnPaint = pbIconPaint
  end
  object lblMessage: TLabel
    Left = 80
    Top = 168
    Width = 336
    Height = 21
    AutoSize = False
    Caption = 'Message'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    ShowAccelChar = False
    WordWrap = True
  end
  object lblHint: TLabel
    Left = 80
    Top = 196
    Width = 336
    Height = 17
    AutoSize = False
    Caption = 'Hint'
    ShowAccelChar = False
    WordWrap = True
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 244
    Width = 440
    Height = 56
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 0
    object btnOk: TButton
      Tag = 10217
      Left = 332
      Top = 12
      Width = 92
      Height = 30
      Caption = 'OK'
      ModalResult = 1
      TabOrder = 0
    end
    object btnYes: TButton
      Tag = 10219
      Left = 232
      Top = 12
      Width = 92
      Height = 30
      Caption = 'Yes'
      ModalResult = 6
      TabOrder = 1
    end
    object btnNo: TButton
      Tag = 10220
      Left = 332
      Top = 12
      Width = 92
      Height = 30
      Caption = 'No'
      ModalResult = 7
      TabOrder = 2
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 132
      Top = 12
      Width = 92
      Height = 30
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 3
      Visible = False
    end
  end
end
