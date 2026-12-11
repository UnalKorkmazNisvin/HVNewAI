object frmLogin: TfrmLogin
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMinimize]
  BorderStyle = bsSingle
  Caption = 'HappyVerse'
  ClientHeight = 696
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
  OnShow = FormShow
  TextHeight = 17
  object imgBanner: TImage
    Left = 0
    Top = 0
    Width = 400
    Height = 136
  end
  object lblTitle: TLabel
    Left = 40
    Top = 160
    Width = 130
    Height = 37
    Caption = 'Sign in'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -27
    Font.Name = 'Segoe UI Semibold'
    Font.Style = []
    ParentFont = False
  end
  object lblSubtitle: TLabel
    Left = 40
    Top = 203
    Width = 210
    Height = 17
    Caption = 'Continue with your HappyVerse account'
    StyleElements = [seClient, seBorder]
  end
  object lblUserName: TLabel
    Left = 40
    Top = 248
    Width = 69
    Height = 17
    Caption = 'User name'
  end
  object lblPassword: TLabel
    Left = 40
    Top = 312
    Width = 37
    Height = 17
    Caption = 'Password'
  end
  object lblServer: TLabel
    Left = 40
    Top = 568
    Width = 81
    Height = 17
    Caption = 'Server address'
  end
  object edtUserName: TEdit
    Left = 40
    Top = 270
    Width = 320
    Height = 25
    TabOrder = 0
    TextHint = 'Your user name'
    OnChange = InputChange
  end
  object edtPassword: TEdit
    Left = 40
    Top = 334
    Width = 320
    Height = 25
    PasswordChar = #9679
    TabOrder = 1
    TextHint = 'Your password'
    OnChange = InputChange
  end
  object chkRemember: TCheckBox
    Left = 40
    Top = 376
    Width = 320
    Height = 20
    Caption = 'Keep me signed in'
    TabOrder = 2
  end
  object pnlInfo: TPanel
    Left = 40
    Top = 410
    Width = 320
    Height = 52
    BevelOuter = bvNone
    ParentBackground = False
    TabOrder = 5
    Visible = False
    StyleElements = [seFont, seBorder]
    object lblInfo: TLabel
      Left = 12
      Top = 8
      Width = 296
      Height = 36
      AutoSize = False
      WordWrap = True
      StyleElements = [seClient, seBorder]
    end
  end
  object btnLogin: TButton
    Left = 40
    Top = 476
    Width = 320
    Height = 32
    Caption = 'Sign in'
    Default = True
    TabOrder = 3
    OnClick = btnLoginClick
  end
  object aiBusy: TActivityIndicator
    Left = 184
    Top = 520
  end
  object edtServer: TEdit
    Left = 40
    Top = 590
    Width = 320
    Height = 25
    TabOrder = 4
    TextHint = 'http://server:2301/hv/api/'
    OnChange = InputChange
  end
  object lblVersion: TLabel
    Left = 20
    Top = 636
    Width = 360
    Height = 48
    Alignment = taCenter
    AutoSize = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    ShowAccelChar = False
    StyleElements = [seClient, seBorder]
    WordWrap = True
  end
end
