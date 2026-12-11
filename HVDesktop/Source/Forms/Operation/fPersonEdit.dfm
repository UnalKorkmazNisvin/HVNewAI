inherited frmPersonEdit: TfrmPersonEdit
  Caption = 'Person'
  ClientHeight = 760
  ExplicitHeight = 799
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 700
    ExplicitTop = 700
  end
  inherited pnlContent: TPanel
    Height = 584
    ExplicitHeight = 584
    object pgcMain: TPageControl
      Left = 8
      Top = 8
      Width = 544
      Height = 568
      ActivePage = tabGeneral
      TabOrder = 0
      object tabGeneral: TTabSheet
        Tag = 10396
        Caption = 'General'
        object lblFieldName: TLabel
          Tag = 10587
          Left = 8
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Name'
        end
        object lblFieldTypeID: TLabel
          Tag = 10783
          Left = 270
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Type'
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 401
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Icon'
        end
        object edtName: TEdit
          Left = 8
          Top = 32
          Width = 250
          Height = 25
          MaxLength = 80
          TabOrder = 0
        end
        object lkpTypeID: TButtonedEdit
          Left = 270
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 1
        end
        object lkpIconID: TButtonedEdit
          Tag = 1722
          Left = 401
          Top = 32
          Width = 119
          Height = 25
          TabOrder = 2
        end
        object lblFieldCompanyID: TLabel
          Tag = 10766
          Left = 8
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Company'
        end
        object lblFieldCodes: TLabel
          Tag = 10578
          Left = 270
          Top = 68
          Width = 80
          Height = 17
          Caption = 'Short code'
        end
        object lblFieldUserCode: TLabel
          Tag = 10711
          Left = 401
          Top = 68
          Width = 72
          Height = 17
          Caption = 'User name'
        end
        object lkpCompanyID: TButtonedEdit
          Left = 8
          Top = 88
          Width = 250
          Height = 25
          TabOrder = 3
        end
        object edtCodes: TEdit
          Left = 270
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 80
          TabOrder = 4
        end
        object edtUserCode: TEdit
          Left = 401
          Top = 88
          Width = 119
          Height = 25
          MaxLength = 80
          TabOrder = 5
        end
        object lblFieldPhone: TLabel
          Tag = 10661
          Left = 8
          Top = 124
          Width = 40
          Height = 17
          Caption = 'Phone'
        end
        object lblFieldEMail: TLabel
          Tag = 10660
          Left = 139
          Top = 124
          Width = 48
          Height = 17
          Caption = 'E-Mail'
        end
        object lblFieldGenderID: TLabel
          Tag = 10595
          Left = 401
          Top = 124
          Width = 48
          Height = 17
          Caption = 'Gender'
        end
        object edtPhone: TEdit
          Left = 8
          Top = 144
          Width = 119
          Height = 25
          MaxLength = 20
          TabOrder = 6
        end
        object edtEMail: TEdit
          Left = 139
          Top = 144
          Width = 250
          Height = 25
          MaxLength = 80
          TabOrder = 7
        end
        object lkpGenderID: TButtonedEdit
          Left = 401
          Top = 144
          Width = 119
          Height = 25
          TabOrder = 8
        end
        object lblFieldLanguageID: TLabel
          Tag = 10671
          Left = 8
          Top = 180
          Width = 64
          Height = 17
          Caption = 'Language'
        end
        object lblFieldNationalityID: TLabel
          Tag = 19731
          Left = 139
          Top = 180
          Width = 88
          Height = 17
          Caption = 'Nationality'
        end
        object lblFieldProfileID: TLabel
          Tag = 10730
          Left = 270
          Top = 180
          Width = 56
          Height = 17
          Caption = 'Profile'
        end
        object lblFieldBirthDate: TLabel
          Tag = 10596
          Left = 401
          Top = 180
          Width = 72
          Height = 17
          Caption = 'Birthdate'
        end
        object lkpLanguageID: TButtonedEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 9
        end
        object lkpNationalityID: TButtonedEdit
          Left = 139
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 10
        end
        object lkpProfileID: TButtonedEdit
          Left = 270
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 11
        end
        object dtpBirthDate: TDateTimePicker
          Left = 401
          Top = 200
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 12
        end
        object lblFieldDateFrom: TLabel
          Tag = 10747
          Left = 8
          Top = 236
          Width = 72
          Height = 17
          Caption = 'Date from'
        end
        object lblFieldDateTo: TLabel
          Tag = 10748
          Left = 139
          Top = 236
          Width = 56
          Height = 17
          Caption = 'Date to'
        end
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 270
          Top = 236
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldLevel: TLabel
          Tag = 10782
          Left = 401
          Top = 236
          Width = 40
          Height = 17
          Caption = 'Level'
        end
        object dtpDateFrom: TDateTimePicker
          Left = 8
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 13
        end
        object dtpDateTo: TDateTimePicker
          Left = 139
          Top = 256
          Width = 119
          Height = 25
          Date = 46355.500000000000000000
          Time = 46355.500000000000000000
          ShowCheckbox = True
          Checked = False
          TabOrder = 14
        end
        object spnCategory: TRzSpinEdit
          Left = 270
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 15
        end
        object spnLevel: TRzSpinEdit
          Left = 401
          Top = 256
          Width = 119
          Height = 25
          Max = 255.000000000000000000
          Value = 1.000000000000000000
          TabOrder = 16
        end
        object lblFieldTruvaID: TLabel
          Tag = 23720
          Left = 8
          Top = 292
          Width = 64
          Height = 17
          Caption = 'Truva ID'
        end
        object lblFieldReferenceID: TLabel
          Tag = 10906
          Left = 139
          Top = 292
          Width = 72
          Height = 17
          Caption = 'Reference'
        end
        object lblFieldItems: TLabel
          Tag = 23721
          Left = 270
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Items'
        end
        object spnTruvaID: TRzSpinEdit
          Left = 8
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 17
        end
        object spnReferenceID: TRzSpinEdit
          Left = 139
          Top = 312
          Width = 119
          Height = 25
          Max = 2147483647.000000000000000000
          TabOrder = 18
        end
        object edtItems: TEdit
          Left = 270
          Top = 312
          Width = 119
          Height = 25
          MaxLength = 12
          TabOrder = 19
        end
        object edtDetails: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 20
          Visible = False
        end
        object lblFieldNotes: TLabel
          Tag = 11035
          Left = 8
          Top = 348
          Width = 40
          Height = 17
          Caption = 'Notes'
        end
        object txtNotes: TMemo
          Left = 8
          Top = 368
          Width = 512
          Height = 81
          MaxLength = 400
          ScrollBars = ssVertical
          TabOrder = 21
        end
        object chkStatus: TCheckBox
          Tag = 10306
          Left = 8
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Status'
          Checked = True
          State = cbChecked
          TabOrder = 22
        end
      end
      object tabScope: TTabSheet
        Tag = 23722
        Caption = 'Languages and operators'
        object lblFieldLanguages: TLabel
          Tag = 10542
          Left = 8
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Languages'
        end
        object lblFieldOperators: TLabel
          Tag = 15378
          Left = 270
          Top = 12
          Width = 72
          Height = 17
          Caption = 'Operators'
        end
        object clbLanguages: TCheckListBox
          Left = 8
          Top = 32
          Width = 250
          Height = 249
          TabOrder = 23
        end
        object clbOperators: TCheckListBox
          Left = 270
          Top = 32
          Width = 250
          Height = 249
          TabOrder = 24
        end
        object lblFieldDetailsText: TLabel
          Tag = 10182
          Left = 8
          Top = 292
          Width = 56
          Height = 17
          Caption = 'Details'
        end
        object lblFieldDetailsOther: TLabel
          Tag = 21948
          Left = 270
          Top = 292
          Width = 40
          Height = 17
          Caption = 'Other'
        end
        object memDetailsText: TMemo
          Left = 8
          Top = 312
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 25
        end
        object memDetailsOther: TMemo
          Left = 270
          Top = 312
          Width = 250
          Height = 81
          MaxLength = 1000
          ScrollBars = ssVertical
          TabOrder = 26
        end
      end
    end
  end
end
