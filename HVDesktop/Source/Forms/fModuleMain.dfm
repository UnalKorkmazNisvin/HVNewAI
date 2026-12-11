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
  object pnlNav: TPanel
    Left = 0
    Top = 0
    Width = 280
    Height = 720
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 0
    object lblModule: TLabel
      Left = 20
      Top = 18
      Width = 244
      Height = 25
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
  end
  object pnlBody: TPanel
    Left = 280
    Top = 0
    Width = 1000
    Height = 720
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 1
    object pnlHost: TPanel
      Left = 0
      Top = 0
      Width = 1000
      Height = 720
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 0
      Visible = False
    end
    object pnlDashboard: TPanel
      Left = 0
      Top = 0
      Width = 1000
      Height = 720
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
