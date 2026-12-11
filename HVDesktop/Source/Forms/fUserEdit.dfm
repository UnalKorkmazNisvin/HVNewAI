inherited frmUserEdit: TfrmUserEdit
  Tag = 10475
  Caption = 'User'
  ClientHeight = 848
  ExplicitHeight = 887
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 788
    ExplicitTop = 788
  end
  inherited pnlContent: TPanel
    Height = 672
    ExplicitHeight = 672
    object lblFieldFirstName: TLabel
      Tag = 17622
      Left = 24
      Top = 12
      Width = 70
      Height = 17
      Caption = 'First name'
    end
    object lblFieldLastName: TLabel
      Tag = 17623
      Left = 286
      Top = 12
      Width = 63
      Height = 17
      Caption = 'Last name'
    end
    object edtFirstName: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 80
      TabOrder = 0
    end
    object edtLastName: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      MaxLength = 80
      TabOrder = 1
    end
    object lblFieldFullName: TLabel
      Tag = 17745
      Left = 24
      Top = 68
      Width = 224
      Height = 17
      Caption = 'Full name (empty = first + last)'
    end
    object lblFieldLoginName: TLabel
      Tag = 11877
      Left = 286
      Top = 68
      Width = 70
      Height = 17
      Caption = 'Login name'
    end
    object edtFullName: TEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 180
      TabOrder = 2
    end
    object edtLoginName: TEdit
      Left = 286
      Top = 88
      Width = 250
      Height = 25
      MaxLength = 120
      TabOrder = 3
    end
    object lblFieldPassword: TLabel
      Tag = 20500
      Left = 24
      Top = 124
      Width = 224
      Height = 17
      Caption = 'New password (empty = unchanged)'
    end
    object lblFieldEmailAddress: TLabel
      Tag = 11301
      Left = 286
      Top = 124
      Width = 42
      Height = 17
      Caption = 'E-mail'
    end
    object edtPassword: TEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 128
      PasswordChar = '*'
      TabOrder = 4
    end
    object edtEmailAddress: TEdit
      Left = 286
      Top = 144
      Width = 250
      Height = 25
      MaxLength = 120
      TabOrder = 5
    end
    object lblFieldUserType: TLabel
      Tag = 11881
      Left = 24
      Top = 180
      Width = 63
      Height = 17
      Caption = 'User type'
    end
    object lblFieldLevelID: TLabel
      Tag = 10068
      Left = 155
      Top = 180
      Width = 56
      Height = 17
      Caption = 'Level ID'
    end
    object lblFieldProfileID: TLabel
      Tag = 10714
      Left = 286
      Top = 180
      Width = 70
      Height = 17
      Caption = 'Profile ID'
    end
    object lblFieldManagerID: TLabel
      Tag = 10071
      Left = 417
      Top = 180
      Width = 70
      Height = 17
      Caption = 'Manager ID'
    end
    object spnUserType: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      Value = 101.000000000000000000
      TabOrder = 6
    end
    object spnLevelID: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 7
    end
    object lkpProfileID: TButtonedEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 8
    end
    object lkpManagerID: TButtonedEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object lblFieldDepartmentID: TLabel
      Tag = 11972
      Left = 24
      Top = 236
      Width = 91
      Height = 17
      Caption = 'Department ID'
    end
    object lblFieldLanguageID: TLabel
      Tag = 10717
      Left = 155
      Top = 236
      Width = 77
      Height = 17
      Caption = 'Language ID'
    end
    object lblFieldTruvaID: TLabel
      Tag = 22038
      Left = 286
      Top = 236
      Width = 56
      Height = 17
      Caption = 'Truva ID'
    end
    object lblFieldEmployeeID: TLabel
      Tag = 10350
      Left = 417
      Top = 236
      Width = 77
      Height = 17
      Caption = 'Employee ID'
    end
    object lkpDepartmentID: TButtonedEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 10
    end
    object lkpLanguageID: TButtonedEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      TabOrder = 11
    end
    object spnTruvaID: TRzSpinEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 12
    end
    object spnEmployeeID: TRzSpinEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      Max = 2147483647.000000000000000000
      TabOrder = 13
    end
    object lblFieldHireDate: TLabel
      Tag = 17915
      Left = 24
      Top = 292
      Width = 63
      Height = 17
      Caption = 'Hire date'
    end
    object lblFieldBirthDate: TLabel
      Tag = 10596
      Left = 155
      Top = 292
      Width = 70
      Height = 17
      Caption = 'Birth date'
    end
    object lblFieldGender: TLabel
      Tag = 13135
      Left = 286
      Top = 292
      Width = 42
      Height = 17
      Caption = 'Gender'
    end
    object lblFieldMaritalStatus: TLabel
      Tag = 11561
      Left = 417
      Top = 292
      Width = 98
      Height = 17
      Caption = 'Marital status'
    end
    object dtpHireDate: TDateTimePicker
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 14
    end
    object dtpBirthDate: TDateTimePicker
      Left = 155
      Top = 312
      Width = 119
      Height = 25
      Date = 46355.500000000000000000
      Time = 46355.500000000000000000
      ShowCheckbox = True
      Checked = False
      TabOrder = 15
    end
    object edtGender: TEdit
      Left = 286
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 1
      Text = 'M'
      TabOrder = 16
    end
    object edtMaritalStatus: TEdit
      Left = 417
      Top = 312
      Width = 119
      Height = 25
      MaxLength = 1
      Text = 'S'
      TabOrder = 17
    end
    object lblFieldLanguageCode: TLabel
      Tag = 13477
      Left = 24
      Top = 348
      Width = 91
      Height = 17
      Caption = 'Language code'
    end
    object lblFieldPhoneNumber: TLabel
      Tag = 10661
      Left = 155
      Top = 348
      Width = 35
      Height = 17
      Caption = 'Phone'
    end
    object lblFieldTitle: TLabel
      Tag = 13077
      Left = 286
      Top = 348
      Width = 35
      Height = 17
      Caption = 'Title'
    end
    object lblFieldPersonIdCode: TLabel
      Tag = 17728
      Left = 417
      Top = 348
      Width = 98
      Height = 17
      Caption = 'Person ID code'
    end
    object edtLanguageCode: TEdit
      Left = 24
      Top = 368
      Width = 119
      Height = 25
      TabStop = False
      MaxLength = 3
      ReadOnly = True
      Text = 'TR'
      TabOrder = 18
    end
    object edtPhoneNumber: TEdit
      Left = 155
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 40
      TabOrder = 19
    end
    object edtTitle: TEdit
      Left = 286
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 50
      TabOrder = 20
    end
    object edtPersonIdCode: TEdit
      Left = 417
      Top = 368
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 21
    end
    object lblFieldUserIDCode: TLabel
      Tag = 10710
      Left = 24
      Top = 404
      Width = 84
      Height = 17
      Caption = 'User ID code'
    end
    object lblFieldTerminalName: TLabel
      Tag = 11672
      Left = 155
      Top = 404
      Width = 91
      Height = 17
      Caption = 'Terminal name'
    end
    object lblFieldContactName: TLabel
      Tag = 10593
      Left = 286
      Top = 404
      Width = 84
      Height = 17
      Caption = 'Contact name'
    end
    object lblFieldContactPhone: TLabel
      Tag = 10594
      Left = 417
      Top = 404
      Width = 91
      Height = 17
      Caption = 'Contact phone'
    end
    object edtUserIDCode: TEdit
      Left = 24
      Top = 424
      Width = 119
      Height = 25
      MaxLength = 120
      TabOrder = 22
    end
    object edtTerminalName: TEdit
      Left = 155
      Top = 424
      Width = 119
      Height = 25
      MaxLength = 160
      TabOrder = 23
    end
    object edtContactName: TEdit
      Left = 286
      Top = 424
      Width = 119
      Height = 25
      MaxLength = 120
      TabOrder = 24
    end
    object edtContactPhone: TEdit
      Left = 417
      Top = 424
      Width = 119
      Height = 25
      MaxLength = 120
      TabOrder = 25
    end
    object lblFieldLanguages: TLabel
      Tag = 10542
      Left = 24
      Top = 460
      Width = 63
      Height = 17
      Caption = 'Languages'
    end
    object lblFieldTheme: TLabel
      Tag = 10600
      Left = 155
      Top = 460
      Width = 35
      Height = 17
      Caption = 'Theme'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 460
      Width = 56
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 460
      Width = 35
      Height = 17
      Caption = 'Level'
    end
    object edtLanguages: TEdit
      Left = 24
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 120
      TabOrder = 26
    end
    object edtTheme: TEdit
      Left = 155
      Top = 480
      Width = 119
      Height = 25
      MaxLength = 120
      TabOrder = 27
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 480
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 28
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 480
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 29
    end
    object lblFieldNotes: TLabel
      Tag = 10243
      Left = 24
      Top = 516
      Width = 35
      Height = 17
      Caption = 'Notes'
    end
    object lblFieldDetails: TLabel
      Tag = 10182
      Left = 286
      Top = 516
      Width = 49
      Height = 17
      Caption = 'Details'
    end
    object edtNotes: TEdit
      Left = 24
      Top = 536
      Width = 250
      Height = 25
      MaxLength = 512
      TabOrder = 30
    end
    object edtDetails: TEdit
      Left = 286
      Top = 536
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 31
    end
    object lblFieldGrants: TLabel
      Tag = 15331
      Left = 24
      Top = 572
      Width = 91
      Height = 17
      Caption = 'Grants (JSON)'
    end
    object lblFieldIconID: TLabel
      Tag = 10835
      Left = 286
      Top = 572
      Width = 49
      Height = 17
      Caption = 'Icon ID'
    end
    object edtGrants: TEdit
      Left = 24
      Top = 592
      Width = 250
      Height = 25
      MaxLength = 4000
      TabOrder = 32
    end
    object lkpIconID: TButtonedEdit
      Tag = 1653
      Left = 286
      Top = 592
      Width = 250
      Height = 25
      TabOrder = 33
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 636
      Width = 100
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 34
    end
    object chkIsBlackList: TCheckBox
      Tag = 11983
      Left = 128
      Top = 636
      Width = 100
      Height = 20
      Caption = 'Black list'
      TabOrder = 35
    end
    object chkIsExternal: TCheckBox
      Tag = 12500
      Left = 232
      Top = 636
      Width = 100
      Height = 20
      Caption = 'External'
      TabOrder = 36
    end
    object chkIsSpecial: TCheckBox
      Tag = 15240
      Left = 336
      Top = 636
      Width = 100
      Height = 20
      Caption = 'Special'
      TabOrder = 37
    end
    object chkIsDefault: TCheckBox
      Tag = 10652
      Left = 440
      Top = 636
      Width = 100
      Height = 20
      Caption = 'Default'
      TabOrder = 38
    end
  end
end
