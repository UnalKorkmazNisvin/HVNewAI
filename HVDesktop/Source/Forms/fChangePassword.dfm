object frmChangePassword: TfrmChangePassword
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'HappyVerse'
  ClientHeight = 456
  ClientWidth = 400
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCloseQuery = FormCloseQuery
  OnCreate = FormCreate
  TextHeight = 17
  object lblTitle: TLabel
    Left = 32
    Top = 24
    Width = 260
    Height = 28
    Caption = 'Change your password'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -20
    Font.Name = 'Segoe UI Semibold'
    Font.Style = []
    ParentFont = False
  end
  object lblSubtitle: TLabel
    Left = 32
    Top = 60
    Width = 336
    Height = 36
    AutoSize = False
    Caption = 
      'You need to choose a new password before you can continue. Your o' +
      'ther sessions will be closed.'
    StyleElements = [seClient, seBorder]
    WordWrap = True
  end
  object lblCurrentPassword: TLabel
    Left = 32
    Top = 112
    Width = 320
    Height = 17
    Caption = 'Current password'
  end
  object lblNewPassword: TLabel
    Left = 32
    Top = 176
    Width = 320
    Height = 17
    Caption = 'New password'
  end
  object lblConfirmPassword: TLabel
    Left = 32
    Top = 240
    Width = 320
    Height = 17
    Caption = 'New password again'
  end
  object edtCurrentPassword: TEdit
    Left = 32
    Top = 134
    Width = 336
    Height = 25
    PasswordChar = #9679
    TabOrder = 0
    TextHint = 'Current password'
    OnChange = InputChange
  end
  object edtNewPassword: TEdit
    Left = 32
    Top = 198
    Width = 336
    Height = 25
    PasswordChar = #9679
    TabOrder = 1
    TextHint = 'New password'
    OnChange = InputChange
  end
  object edtConfirmPassword: TEdit
    Left = 32
    Top = 262
    Width = 336
    Height = 25
    PasswordChar = #9679
    TabOrder = 2
    TextHint = 'New password again'
    OnChange = InputChange
  end
  object pnlInfo: TPanel
    Left = 32
    Top = 304
    Width = 336
    Height = 70
    BevelOuter = bvNone
    ParentBackground = False
    TabOrder = 5
    Visible = False
    StyleElements = [seFont, seBorder]
    object lblInfo: TLabel
      Left = 12
      Top = 8
      Width = 312
      Height = 54
      AutoSize = False
      WordWrap = True
      StyleElements = [seClient, seBorder]
    end
  end
  object btnSave: TButton
    Left = 72
    Top = 396
    Width = 180
    Height = 32
    Caption = 'Change password'
    Default = True
    TabOrder = 3
    OnClick = btnSaveClick
  end
  object btnCancel: TButton
    Left = 260
    Top = 396
    Width = 108
    Height = 32
    Cancel = True
    Caption = 'Sign out'
    ModalResult = 2
    TabOrder = 4
  end
  object aiBusy: TActivityIndicator
    Left = 32
    Top = 396
    Visible = False
  end
end
