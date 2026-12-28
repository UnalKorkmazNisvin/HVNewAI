object frmManagerSettings: TfrmManagerSettings
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'HappyVerse API Server - Settings'
  ClientHeight = 412
  ClientWidth = 536
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  TextHeight = 15
  object pcSettings: TPageControl
    Left = 8
    Top = 8
    Width = 520
    Height = 356
    ActivePage = tsDatabase
    TabOrder = 0
    object tsServer: TTabSheet
      Caption = 'Server'
      object lblLogLevel: TLabel
        Left = 16
        Top = 136
        Width = 63
        Height = 15
        Caption = 'Log level'
      end
      object edtBaseUrl: TLabeledEdit
        Left = 16
        Top = 32
        Width = 428
        Height = 23
        EditLabel.Width = 288
        EditLabel.Height = 15
        EditLabel.Caption = 'Base URL (http.sys format, e.g. http://+:2301/hv/api/)'
        TabOrder = 0
        Text = ''
      end
      object chkCors: TCheckBox
        Left = 16
        Top = 72
        Width = 400
        Height = 17
        Caption = 'Enable CORS (when the web client is served from another origin)'
        TabOrder = 1
      end
      object chkSwagger: TCheckBox
        Left = 16
        Top = 100
        Width = 400
        Height = 17
        Caption = 'Enable Swagger UI (development only)'
        TabOrder = 2
      end
      object cbxLogLevel: TComboBox
        Left = 16
        Top = 154
        Width = 160
        Height = 23
        Style = csDropDownList
        TabOrder = 3
        Items.Strings = (
          'DEBUG'
          'INFO'
          'WARN'
          'ERROR')
      end
      object chkRequestLog: TCheckBox
        Left = 16
        Top = 192
        Width = 428
        Height = 17
        Caption = 'Log every request (slow requests are always logged)'
        TabOrder = 4
      end
      object edtSlowRequestMs: TLabeledEdit
        Left = 16
        Top = 240
        Width = 160
        Height = 23
        EditLabel.Width = 160
        EditLabel.Height = 15
        EditLabel.Caption = 'Slow request threshold (ms)'
        NumbersOnly = True
        TabOrder = 5
        Text = ''
      end
      object edtLogRetentionDays: TLabeledEdit
        Left = 200
        Top = 240
        Width = 160
        Height = 23
        EditLabel.Width = 160
        EditLabel.Height = 15
        EditLabel.Caption = 'Keep log files (days, 0 = forever)'
        NumbersOnly = True
        TabOrder = 6
        Text = ''
      end
      object edtRateLimit: TLabeledEdit
        Left = 16
        Top = 288
        Width = 160
        Height = 23
        EditLabel.Width = 176
        EditLabel.Height = 15
        EditLabel.Caption = 'Requests per minute (0 = off)'
        NumbersOnly = True
        TabOrder = 7
        Text = ''
      end
      object edtAuthRateLimit: TLabeledEdit
        Left = 200
        Top = 288
        Width = 160
        Height = 23
        EditLabel.Width = 230
        EditLabel.Height = 15
        EditLabel.Caption = 'Sign-in requests per minute per IP'
        NumbersOnly = True
        TabOrder = 8
        Text = ''
      end
    end
    object tsDatabase: TTabSheet
      Caption = 'Database'
      object edtDbServer: TLabeledEdit
        Left = 16
        Top = 32
        Width = 300
        Height = 23
        EditLabel.Width = 90
        EditLabel.Height = 15
        EditLabel.Caption = 'SQL Server address'
        TabOrder = 0
        Text = ''
      end
      object edtDbName: TLabeledEdit
        Left = 16
        Top = 80
        Width = 300
        Height = 23
        EditLabel.Width = 71
        EditLabel.Height = 15
        EditLabel.Caption = 'Database name'
        TabOrder = 1
        Text = ''
      end
      object chkDbOsAuth: TCheckBox
        Left = 16
        Top = 116
        Width = 400
        Height = 17
        Caption = 'Windows authentication (connect as the service account)'
        TabOrder = 2
      end
      object edtDbUser: TLabeledEdit
        Left = 16
        Top = 160
        Width = 300
        Height = 23
        EditLabel.Width = 64
        EditLabel.Height = 15
        EditLabel.Caption = 'User name'
        TabOrder = 3
        Text = ''
      end
      object edtDbPassword: TLabeledEdit
        Left = 16
        Top = 208
        Width = 300
        Height = 23
        EditLabel.Width = 33
        EditLabel.Height = 15
        EditLabel.Caption = 'Password'
        PasswordChar = '*'
        TabOrder = 4
        Text = ''
      end
      object edtDbPoolMax: TLabeledEdit
        Left = 16
        Top = 256
        Width = 120
        Height = 23
        EditLabel.Width = 144
        EditLabel.Height = 15
        EditLabel.Caption = 'Maximum pooled connections'
        TabOrder = 5
        Text = ''
      end
      object chkDbTrustCert: TCheckBox
        Left = 150
        Top = 259
        Width = 300
        Height = 17
        Caption = 'Trust server certificate (skip validation)'
        TabOrder = 7
      end
      object btnTestDb: TButton
        Left = 16
        Top = 292
        Width = 160
        Height = 27
        Caption = 'Test connection'
        TabOrder = 6
        OnClick = btnTestDbClick
      end
    end
    object tsAuth: TTabSheet
      Caption = 'Authentication'
      object lblLegacyFormat: TLabel
        Left = 16
        Top = 208
        Width = 142
        Height = 15
        Caption = 'Legacy client MD5 format'
      end
      object lblJwtState: TLabel
        Left = 240
        Top = 278
        Width = 68
        Height = 15
        Caption = 'JWT key'
      end
      object edtAccessMinutes: TLabeledEdit
        Left = 16
        Top = 32
        Width = 200
        Height = 23
        EditLabel.Width = 126
        EditLabel.Height = 15
        EditLabel.Caption = 'Access token lifetime (min)'
        TabOrder = 0
        Text = ''
      end
      object edtRefreshDesktopDays: TLabeledEdit
        Left = 240
        Top = 32
        Width = 200
        Height = 23
        EditLabel.Width = 161
        EditLabel.Height = 15
        EditLabel.Caption = 'Refresh lifetime: desktop (days)'
        TabOrder = 1
        Text = ''
      end
      object edtRefreshWebHours: TLabeledEdit
        Left = 16
        Top = 80
        Width = 200
        Height = 23
        EditLabel.Width = 132
        EditLabel.Height = 15
        EditLabel.Caption = 'Refresh lifetime: web (hours)'
        TabOrder = 2
        Text = ''
      end
      object edtRefreshMobileDays: TLabeledEdit
        Left = 240
        Top = 80
        Width = 200
        Height = 23
        EditLabel.Width = 141
        EditLabel.Height = 15
        EditLabel.Caption = 'Refresh lifetime: mobile (days)'
        TabOrder = 3
        Text = ''
      end
      object edtLockThreshold: TLabeledEdit
        Left = 16
        Top = 128
        Width = 200
        Height = 23
        EditLabel.Width = 133
        EditLabel.Height = 15
        EditLabel.Caption = 'Lockout threshold (failed attempts)'
        TabOrder = 4
        Text = ''
      end
      object edtLockMinutes: TLabeledEdit
        Left = 240
        Top = 128
        Width = 200
        Height = 23
        EditLabel.Width = 77
        EditLabel.Height = 15
        EditLabel.Caption = 'Lockout duration (min)'
        TabOrder = 5
        Text = ''
      end
      object edtPbkdf2Iterations: TLabeledEdit
        Left = 16
        Top = 176
        Width = 200
        Height = 23
        EditLabel.Width = 123
        EditLabel.Height = 15
        EditLabel.Caption = 'PBKDF2 iterations'
        TabOrder = 6
        Text = ''
      end
      object edtMinPasswordLength: TLabeledEdit
        Left = 240
        Top = 176
        Width = 200
        Height = 23
        EditLabel.Width = 125
        EditLabel.Height = 15
        EditLabel.Caption = 'Minimum password length'
        TabOrder = 7
        Text = ''
      end
      object cbxLegacyFormat: TComboBox
        Left = 16
        Top = 226
        Width = 200
        Height = 23
        Style = csDropDownList
        TabOrder = 8
        Items.Strings = (
          'utf8-lower'
          'utf8-upper'
          'utf16-lower'
          'utf16-upper'
          'ansi-lower'
          'ansi-upper')
      end
      object btnNewJwtSecret: TButton
        Left = 16
        Top = 272
        Width = 200
        Height = 27
        Caption = 'Generate new JWT key'
        TabOrder = 9
        OnClick = btnNewJwtSecretClick
      end
    end
    object tsTranslate: TTabSheet
      Caption = 'Translation'
      ImageIndex = 3
      object lblTranslateInfo: TLabel
        Left = 16
        Top = 12
        Width = 428
        Height = 15
        AutoSize = False
        Caption = 'Azure Translator (Text Translation v3.0). Leave the key empty to disable.'
      end
      object lblTranslateState: TLabel
        Left = 16
        Top = 300
        Width = 428
        Height = 15
        AutoSize = False
        Caption = 'Translation key'
      end
      object edtTranslateEndpoint: TLabeledEdit
        Left = 16
        Top = 60
        Width = 428
        Height = 23
        EditLabel.Width = 48
        EditLabel.Height = 15
        EditLabel.Caption = 'Endpoint'
        TabOrder = 0
        Text = ''
      end
      object edtTranslateRegion: TLabeledEdit
        Left = 16
        Top = 108
        Width = 200
        Height = 23
        EditLabel.Width = 331
        EditLabel.Height = 15
        EditLabel.Caption = 'Resource region (e.g. westeurope; empty for a global resource)'
        TabOrder = 1
        Text = ''
      end
      object edtTranslateKey: TLabeledEdit
        Left = 16
        Top = 156
        Width = 428
        Height = 23
        EditLabel.Width = 19
        EditLabel.Height = 15
        EditLabel.Caption = 'Key'
        PasswordChar = '*'
        TabOrder = 2
        Text = ''
      end
      object edtTranslateTimeout: TLabeledEdit
        Left = 16
        Top = 204
        Width = 120
        Height = 23
        EditLabel.Width = 96
        EditLabel.Height = 15
        EditLabel.Caption = 'Timeout (seconds)'
        TabOrder = 3
        Text = ''
      end
      object btnTestTranslate: TButton
        Left = 16
        Top = 248
        Width = 160
        Height = 27
        Caption = 'Test translation'
        TabOrder = 4
        OnClick = btnTestTranslateClick
      end
      object btnClearTranslateKey: TButton
        Left = 184
        Top = 248
        Width = 120
        Height = 27
        Caption = 'Clear key'
        TabOrder = 5
        OnClick = btnClearTranslateKeyClick
      end
    end
    object tsAi: TTabSheet
      Caption = 'AI assistant'
      object lblAiInfo: TLabel
        Left = 16
        Top = 12
        Width = 428
        Height = 15
        AutoSize = False
        Caption = 'Claude API (Anthropic). Leave the key empty to disable the assistant.'
      end
      object lblAiEffort: TLabel
        Left = 168
        Top = 90
        Width = 33
        Height = 15
        Caption = 'Effort'
      end
      object lblAiState: TLabel
        Left = 16
        Top = 300
        Width = 428
        Height = 15
        AutoSize = False
        Caption = 'AI key'
      end
      object edtAiKey: TLabeledEdit
        Left = 16
        Top = 60
        Width = 428
        Height = 23
        EditLabel.Width = 41
        EditLabel.Height = 15
        EditLabel.Caption = 'API key'
        PasswordChar = '*'
        TabOrder = 0
        Text = ''
      end
      object edtAiModel: TLabeledEdit
        Left = 16
        Top = 108
        Width = 136
        Height = 23
        EditLabel.Width = 34
        EditLabel.Height = 15
        EditLabel.Caption = 'Model'
        TabOrder = 1
        Text = ''
      end
      object cbxAiEffort: TComboBox
        Left = 168
        Top = 108
        Width = 104
        Height = 23
        Style = csDropDownList
        TabOrder = 2
        Items.Strings = (
          'low'
          'medium'
          'high'
          'xhigh'
          'max')
      end
      object edtAiFactsheetModel: TLabeledEdit
        Left = 288
        Top = 108
        Width = 156
        Height = 23
        EditLabel.Width = 90
        EditLabel.Height = 15
        EditLabel.Caption = 'FactSheet model'
        TabOrder = 3
        Text = ''
      end
      object edtAiTimeout: TLabeledEdit
        Left = 16
        Top = 156
        Width = 120
        Height = 23
        EditLabel.Width = 96
        EditLabel.Height = 15
        EditLabel.Caption = 'Timeout (seconds)'
        TabOrder = 4
        Text = ''
      end
      object edtAiToolRounds: TLabeledEdit
        Left = 152
        Top = 156
        Width = 120
        Height = 23
        EditLabel.Width = 98
        EditLabel.Height = 15
        EditLabel.Caption = 'Max tool rounds'
        TabOrder = 5
        Text = ''
      end
      object edtAiPerMinute: TLabeledEdit
        Left = 288
        Top = 156
        Width = 120
        Height = 23
        EditLabel.Width = 128
        EditLabel.Height = 15
        EditLabel.Caption = 'Questions per minute'
        TabOrder = 6
        Text = ''
      end
      object edtAiKnowledgeFolder: TLabeledEdit
        Left = 16
        Top = 204
        Width = 428
        Height = 23
        EditLabel.Width = 260
        EditLabel.Height = 15
        EditLabel.Caption = 'Knowledge folder (empty = default folder)'
        TabOrder = 7
        Text = ''
      end
      object chkAiFallback: TCheckBox
        Left = 16
        Top = 236
        Width = 428
        Height = 17
        Caption = 'Retry declined requests on the recommended fallback model'
        TabOrder = 8
      end
      object btnTestAi: TButton
        Left = 16
        Top = 262
        Width = 160
        Height = 27
        Caption = 'Test AI'
        TabOrder = 9
        OnClick = btnTestAiClick
      end
      object btnClearAiKey: TButton
        Left = 184
        Top = 262
        Width = 120
        Height = 27
        Caption = 'Clear key'
        TabOrder = 10
        OnClick = btnClearAiKeyClick
      end
    end
    object tsMail: TTabSheet
      Caption = 'Hotel mail'
      object lblMailInfo: TLabel
        Left = 16
        Top = 12
        Width = 428
        Height = 30
        AutoSize = False
        Caption =
          'SMTP2GO. While a test address is set, every mail goes there. Wit' +
          'hout it, mails go out only if real addresses are allowed.'
        WordWrap = True
      end
      object lblMailState: TLabel
        Left = 16
        Top = 302
        Width = 428
        Height = 15
        AutoSize = False
        Caption = 'Mail key'
      end
      object edtMailKey: TLabeledEdit
        Left = 16
        Top = 66
        Width = 428
        Height = 23
        EditLabel.Width = 41
        EditLabel.Height = 15
        EditLabel.Caption = 'API key'
        PasswordChar = '*'
        TabOrder = 0
        Text = ''
      end
      object edtMailSender: TLabeledEdit
        Left = 16
        Top = 114
        Width = 260
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'Sender address'
        TabOrder = 1
        Text = ''
      end
      object edtCompanyName: TLabeledEdit
        Left = 16
        Top = 162
        Width = 428
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'Company name (shown in the mails)'
        TabOrder = 3
        Text = ''
      end
      object edtMailTemplateNew: TLabeledEdit
        Left = 16
        Top = 210
        Width = 208
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'Template ID: new and changed'
        TabOrder = 4
        Text = ''
      end
      object edtMailTemplateCancelled: TLabeledEdit
        Left = 236
        Top = 210
        Width = 208
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'Template ID: cancelled'
        TabOrder = 5
        Text = ''
      end
      object btnClearMailKey: TButton
        Left = 288
        Top = 112
        Width = 156
        Height = 27
        Caption = 'Clear key'
        TabOrder = 2
        OnClick = btnClearMailKeyClick
      end
      object edtMailTestAddress: TLabeledEdit
        Left = 16
        Top = 258
        Width = 208
        Height = 23
        EditLabel.Width = 66
        EditLabel.Height = 15
        EditLabel.Caption = 'Test address (gets every mail)'
        TabOrder = 6
        Text = ''
      end
      object chkMailToHotels: TCheckBox
        Left = 236
        Top = 261
        Width = 208
        Height = 17
        Caption = 'Send to the real hotel addresses'
        TabOrder = 7
      end
    end
    object tsPortal: TTabSheet
      Caption = 'Hotel portal'
      object lblPortalInfo: TLabel
        Left = 16
        Top = 12
        Width = 428
        Height = 45
        AutoSize = False
        Caption =
          'IP addresses are separated by commas. An address cannot be in bo' +
          'th proxy lists: requests from the portal proxies are treated as ' +
          'external.'
        WordWrap = True
      end
      object edtPortalUrl: TLabeledEdit
        Left = 16
        Top = 82
        Width = 428
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'Portal address (https://)'
        TabOrder = 0
        Text = ''
      end
      object edtPortalProxies: TLabeledEdit
        Left = 16
        Top = 130
        Width = 428
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'IP addresses of the hotel portal proxy'
        TabOrder = 1
        Text = ''
      end
      object edtTrustedProxies: TLabeledEdit
        Left = 16
        Top = 178
        Width = 428
        Height = 23
        EditLabel.Width = 79
        EditLabel.Height = 15
        EditLabel.Caption = 'IP addresses of the staff web proxy'
        TabOrder = 2
        Text = ''
      end
    end
  end
  object btnSave: TButton
    Left = 332
    Top = 374
    Width = 94
    Height = 27
    Caption = 'Save'
    Default = True
    TabOrder = 1
    OnClick = btnSaveClick
  end
  object btnCancel: TButton
    Left = 434
    Top = 374
    Width = 94
    Height = 27
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
