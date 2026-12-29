object frmModuleMain: TfrmModuleMain
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Module'
  ClientHeight = 720
  ClientWidth = 1280
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 1280
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    Visible = False
    object btnBack: TButton
      Left = 12
      Top = 6
      Width = 100
      Height = 32
      Caption = 'Back'
      TabOrder = 0
      OnClick = btnBackClick
    end
  end
  object pnlBody: TPanel
    Left = 0
    Top = 44
    Width = 1280
    Height = 676
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 1
    object pnlHost: TPanel
      Left = 0
      Top = 0
      Width = 1280
      Height = 676
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      Visible = False
    end
    object pnlDashboard: TPanel
      Left = 0
      Top = 0
      Width = 1280
      Height = 676
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object lblDashTitle: TLabel
        Left = 32
        Top = 24
        Width = 800
        Height = 40
        AutoSize = False
        Caption = 'Dashboard'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -28
        Font.Name = 'Segoe UI Semibold'
        Font.Style = []
        ParentFont = False
      end
      object lblDashInfo: TLabel
        Left = 32
        Top = 76
        Width = 800
        Height = 20
        AutoSize = False
      end
    end
  end
end
