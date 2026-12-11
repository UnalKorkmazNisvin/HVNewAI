inherited frmTaskEdit: TfrmTaskEdit
  Caption = 'Task'
  ClientHeight = 568
  ExplicitHeight = 607
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 508
    ExplicitTop = 508
  end
  inherited pnlContent: TPanel
    Height = 392
    ExplicitHeight = 392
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
    object lblFieldTaskTypeID: TLabel
      Tag = 10910
      Left = 24
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldProgressID: TLabel
      Tag = 12042
      Left = 155
      Top = 68
      Width = 48
      Height = 17
      Caption = 'Status'
    end
    object lblFieldPriorityID: TLabel
      Tag = 12824
      Left = 286
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Priority'
    end
    object lblFieldCompletion: TLabel
      Tag = 10901
      Left = 417
      Top = 68
      Width = 64
      Height = 17
      Caption = 'Progress'
    end
    object lkpTaskTypeID: TButtonedEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 1
    end
    object lkpProgressID: TButtonedEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 2
    end
    object lkpPriorityID: TButtonedEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 3
    end
    object spnCompletion: TRzSpinEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 4
    end
    object lblFieldStartAt: TLabel
      Tag = 10872
      Left = 24
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Start date'
    end
    object lblFieldDueAt: TLabel
      Tag = 11936
      Left = 155
      Top = 124
      Width = 64
      Height = 17
      Caption = 'End date'
    end
    object lblFieldAssigneeID: TLabel
      Tag = 12514
      Left = 286
      Top = 124
      Width = 88
      Height = 17
      Caption = 'Responsible'
    end
    object lblFieldDepartmentID: TLabel
      Tag = 11972
      Left = 417
      Top = 124
      Width = 80
      Height = 17
      Caption = 'Department'
    end
    object dtpStartAt: TDateTimePicker
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 5
    end
    object dtpDueAt: TDateTimePicker
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 6
    end
    object lkpAssigneeID: TButtonedEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 7
    end
    object lkpDepartmentID: TButtonedEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      TabOrder = 8
    end
    object lblFieldView: TLabel
      Tag = 10783
      Left = 24
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Type'
    end
    object lblFieldParentID: TLabel
      Tag = 23697
      Left = 155
      Top = 180
      Width = 88
      Height = 17
      Caption = 'Parent task'
    end
    object lblFieldOrder: TLabel
      Tag = 11869
      Left = 286
      Top = 180
      Width = 64
      Height = 17
      Caption = 'Order no'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 180
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object spnView: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 4.000000000000000000
      Value = 2.000000000000000000
      TabOrder = 9
    end
    object spnParentID: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 10
    end
    object spnOrder: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 11
    end
    object lkpIconID: TButtonedEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 12
    end
    object lblFieldNotes: TLabel
      Tag = 10915
      Left = 24
      Top = 236
      Width = 88
      Height = 17
      Caption = 'Description'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 256
      Width = 512
      Height = 81
      MaxLength = 4000
      ScrollBars = ssVertical
      TabOrder = 13
    end
    object chkIsPrivate: TCheckBox
      Tag = 10818
      Left = 24
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Private'
      TabOrder = 14
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 155
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 15
    end
  end
end
