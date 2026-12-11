object frmNotificationSettings: TfrmNotificationSettings
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Notification Settings'
  ClientHeight = 600
  ClientWidth = 1000
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1000
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 460
      Height = 25
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblInfo: TLabel
      Left = 500
      Top = 20
      Width = 476
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
  end
  object pnlBody: TPanel
    Left = 0
    Top = 56
    Width = 1000
    Height = 544
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 1
    object lblReminder: TLabel
      Tag = 23719
      Left = 24
      Top = 120
      Width = 560
      Height = 17
      AutoSize = False
      Caption = 'Default reminder for new calendar entries (minutes before start, -1 = none)'
    end
    object chkTaskAssigned: TCheckBox
      Tag = 23716
      Left = 24
      Top = 16
      Width = 560
      Height = 19
      Caption = 'Notify me when a task is assigned to me'
      TabOrder = 0
    end
    object chkTaskCompleted: TCheckBox
      Tag = 23717
      Left = 24
      Top = 48
      Width = 560
      Height = 19
      Caption = 'Notify me when a task I requested is completed'
      TabOrder = 1
    end
    object chkReminders: TCheckBox
      Tag = 23718
      Left = 24
      Top = 80
      Width = 560
      Height = 19
      Caption = 'Notify me of calendar reminders'
      TabOrder = 2
    end
    object spnReminder: TRzSpinEdit
      Left = 24
      Top = 142
      Width = 119
      Height = 25
      Max = 43200.000000000000000000
      Min = -1.000000000000000000
      Value = 5.000000000000000000
      TabOrder = 3
    end
    object btnSave: TButton
      Tag = 10177
      Left = 24
      Top = 192
      Width = 116
      Height = 30
      Caption = 'Save'
      TabOrder = 4
      OnClick = btnSaveClick
    end
  end
end
