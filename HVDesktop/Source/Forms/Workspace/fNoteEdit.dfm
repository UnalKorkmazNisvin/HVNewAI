inherited frmNoteEdit: TfrmNoteEdit
  Caption = 'Note'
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
      Tag = 18045
      Left = 24
      Top = 12
      Width = 40
      Height = 17
      Caption = 'Title'
    end
    object edtTitle: TEdit
      Left = 24
      Top = 32
      Width = 512
      Height = 25
      MaxLength = 200
      TabOrder = 0
    end
    object lblFieldBody: TLabel
      Tag = 17801
      Left = 24
      Top = 68
      Width = 32
      Height = 17
      Caption = 'Note'
    end
    object txtBody: TMemo
      Left = 24
      Top = 88
      Width = 512
      Height = 193
      ScrollBars = ssVertical
      TabOrder = 1
    end
    object lblFieldNoteDate: TLabel
      Tag = 10741
      Left = 24
      Top = 292
      Width = 32
      Height = 17
      Caption = 'Date'
    end
    object lblFieldDepartmentID: TLabel
      Tag = 11972
      Left = 155
      Top = 292
      Width = 80
      Height = 17
      Caption = 'Department'
    end
    object lblFieldView: TLabel
      Tag = 10783
      Left = 286
      Top = 292
      Width = 32
      Height = 17
      Caption = 'Type'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 417
      Top = 292
      Width = 32
      Height = 17
      Caption = 'Icon'
    end
    object dtpNoteDate: TDateTimePicker
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 2
    end
    object lkpDepartmentID: TButtonedEdit
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 3
    end
    object spnView: TRzSpinEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      Max = 3.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 4
    end
    object lkpIconID: TButtonedEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      TabOrder = 5
    end
    object chkIsPinned: TCheckBox
      Tag = 23701
      Left = 24
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Pinned'
      TabOrder = 6
    end
    object chkIsPrivate: TCheckBox
      Tag = 10818
      Left = 155
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Private'
      TabOrder = 7
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 286
      Top = 348
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 8
    end
  end
end
