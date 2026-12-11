inherited frmEventEdit: TfrmEventEdit
  Caption = 'Event'
  ClientHeight = 624
  ExplicitHeight = 663
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 564
    ExplicitTop = 564
  end
  inherited pnlContent: TPanel
    Height = 448
    ExplicitHeight = 448
    object lblFieldTitle: TLabel
      Tag = 11971
      Left = 24
      Top = 12
      Width = 56
      Height = 17
      Caption = 'Subject'
    end
    object edtTitle: TEdit
      Left = 24
      Top = 32
      Width = 512
      Height = 25
      MaxLength = 200
      TabOrder = 0
    end
    object lblFieldEventTypeID: TLabel
      Tag = 23698
      Left = 24
      Top = 68
      Width = 80
      Height = 17
      Caption = 'Event type'
    end
    object lblFieldLocation: TLabel
      Tag = 12568
      Left = 155
      Top = 68
      Width = 40
      Height = 17
      Caption = 'Place'
    end
    object lblFieldGeographicID: TLabel
      Tag = 10538
      Left = 417
      Top = 68
      Width = 48
      Height = 17
      Caption = 'Region'
    end
    object lkpEventTypeID: TButtonedEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 1
    end
    object edtLocation: TEdit
      Left = 155
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 200
      TabOrder = 2
    end
    object lkpGeographicID: TButtonedEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 3
    end
    object lblFieldStartDate: TLabel
      Tag = 10872
      Left = 24
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Start date'
    end
    object lblFieldStartTime: TLabel
      Tag = 23700
      Left = 155
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Start time'
    end
    object lblFieldEndDate: TLabel
      Tag = 11936
      Left = 286
      Top = 124
      Width = 64
      Height = 17
      Caption = 'End date'
    end
    object lblFieldEndTime: TLabel
      Tag = 12324
      Left = 417
      Top = 124
      Width = 64
      Height = 17
      Caption = 'End time'
    end
    object dtpStartDate: TDateTimePicker
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 4
    end
    object edtStartTime: TEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 5
    end
    object dtpEndDate: TDateTimePicker
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 6
    end
    object edtEndTime: TEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      TabOrder = 7
    end
    object lblFieldOrganizerID: TLabel
      Tag = 12514
      Left = 24
      Top = 180
      Width = 88
      Height = 17
      Caption = 'Responsible'
    end
    object lblFieldDepartmentID: TLabel
      Tag = 11972
      Left = 155
      Top = 180
      Width = 80
      Height = 17
      Caption = 'Department'
    end
    object lblFieldReminderMinutes: TLabel
      Tag = 12495
      Left = 286
      Top = 180
      Width = 64
      Height = 17
      Caption = 'Reminder'
    end
    object lblFieldView: TLabel
      Tag = 10783
      Left = 417
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Type'
    end
    object lkpOrganizerID: TButtonedEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 8
    end
    object lkpDepartmentID: TButtonedEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object spnReminderMinutes: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 43200.000000000000000000
      Min = -1.000000000000000000
      Value = 5.000000000000000000
      TabOrder = 10
    end
    object spnView: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 4.000000000000000000
      Value = 2.000000000000000000
      TabOrder = 11
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 24
      Top = 236
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object lkpIconID: TButtonedEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 12
    end
    object lblFieldNotes: TLabel
      Tag = 10915
      Left = 24
      Top = 292
      Width = 88
      Height = 17
      Caption = 'Description'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 312
      Width = 512
      Height = 81
      MaxLength = 2000
      ScrollBars = ssVertical
      TabOrder = 13
    end
    object chkIsAllDay: TCheckBox
      Tag = 23699
      Left = 24
      Top = 404
      Width = 125
      Height = 20
      Caption = 'All day'
      TabOrder = 14
    end
    object chkIsPrivate: TCheckBox
      Tag = 10818
      Left = 155
      Top = 404
      Width = 125
      Height = 20
      Caption = 'Private'
      TabOrder = 15
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 286
      Top = 404
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 16
    end
  end
end
