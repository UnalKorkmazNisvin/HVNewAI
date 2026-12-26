object frmManagerMain: TfrmManagerMain
  Left = 0
  Top = 0
  Caption = 'HappyVerse API Manager'
  ClientHeight = 120
  ClientWidth = 280
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  OnCreate = FormCreate
  TextHeight = 15
  object trayMain: TTrayIcon
    PopupMenu = pmTray
    Visible = True
    Left = 32
    Top = 24
  end
  object pmTray: TPopupMenu
    Left = 104
    Top = 24
    object miStatus: TMenuItem
      Caption = 'Status'
      Enabled = False
    end
    object miSep1: TMenuItem
      Caption = '-'
    end
    object miStart: TMenuItem
      Caption = 'Start'
      OnClick = miStartClick
    end
    object miStop: TMenuItem
      Caption = 'Stop'
      OnClick = miStopClick
    end
    object miRestart: TMenuItem
      Caption = 'Restart'
      OnClick = miRestartClick
    end
    object miInstall: TMenuItem
      Caption = 'Install service'
      OnClick = miInstallClick
    end
    object miSep2: TMenuItem
      Caption = '-'
    end
    object miSettings: TMenuItem
      Caption = 'Settings...'
      OnClick = miSettingsClick
    end
    object miApiKeys: TMenuItem
      Caption = 'API keys...'
      OnClick = miApiKeysClick
    end
    object miImportLegacy: TMenuItem
      Caption = 'Import legacy passwords...'
      OnClick = miImportLegacyClick
    end
    object miOpenLogs: TMenuItem
      Caption = 'Open log folder'
      OnClick = miOpenLogsClick
    end
    object miSep3: TMenuItem
      Caption = '-'
    end
    object miExit: TMenuItem
      Caption = 'Exit and stop service'
      OnClick = miExitClick
    end
  end
  object tmrStatus: TTimer
    Interval = 3000
    OnTimer = tmrStatusTimer
    Left = 176
    Top = 24
  end
end
