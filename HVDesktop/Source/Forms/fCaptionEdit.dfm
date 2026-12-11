inherited frmCaptionEdit: TfrmCaptionEdit
  Tag = 11300
  Caption = 'Caption'
  ClientHeight = 820
  ExplicitHeight = 859
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 760
    ExplicitTop = 760
  end
  inherited pnlContent: TPanel
    Height = 644
    ExplicitHeight = 644
    object lblNameEN: TLabel
      Left = 24
      Top = 12
      Width = 88
      Height = 17
      Caption = 'Name (English)'
    end
    object lblNameTR: TLabel
      Left = 286
      Top = 12
      Width = 88
      Height = 17
      Caption = 'Name (Turkish)'
    end
    object lblHintEN: TLabel
      Left = 24
      Top = 68
      Width = 76
      Height = 17
      Caption = 'Hint (English)'
    end
    object lblHintTR: TLabel
      Left = 286
      Top = 68
      Width = 76
      Height = 17
      Caption = 'Hint (Turkish)'
    end
    object lblNameUser: TLabel
      Left = 24
      Top = 124
      Width = 130
      Height = 17
      Caption = 'Name (user language)'
    end
    object lblHintUser: TLabel
      Left = 286
      Top = 124
      Width = 118
      Height = 17
      Caption = 'Hint (user language)'
    end
    object lblIconId: TLabel
      Left = 286
      Top = 216
      Width = 40
      Height = 17
      Caption = 'Icon ID'
    end
    object lblLevel: TLabel
      Left = 155
      Top = 328
      Width = 29
      Height = 17
      Caption = 'Level'
    end
    object lblType: TLabel
      Left = 24
      Top = 216
      Width = 27
      Height = 17
      Caption = 'Type'
    end
    object lblGroupCode: TLabel
      Left = 417
      Top = 216
      Width = 70
      Height = 17
      Caption = 'Group code'
    end
    object lblGroup: TLabel
      Left = 24
      Top = 272
      Width = 37
      Height = 17
      Caption = 'Group'
    end
    object lblLine: TLabel
      Left = 155
      Top = 272
      Width = 23
      Height = 17
      Caption = 'Line'
    end
    object lblOrder: TLabel
      Left = 286
      Top = 272
      Width = 35
      Height = 17
      Caption = 'Order'
    end
    object lblCategory: TLabel
      Left = 417
      Top = 272
      Width = 53
      Height = 17
      Caption = 'Category'
    end
    object lblTruvaId: TLabel
      Left = 24
      Top = 328
      Width = 47
      Height = 17
      Caption = 'Truva ID'
    end
    object lblReferenceId: TLabel
      Tag = 10838
      Left = 155
      Top = 216
      Width = 80
      Height = 17
      Caption = 'Type of Form'
    end
    object lblLabelSets: TLabel
      Left = 24
      Top = 384
      Width = 360
      Height = 17
      Caption = 'Label sets (check the sets this caption belongs to)'
    end
    object edtNameEN: TEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 0
      OnExit = TextFieldExit
    end
    object edtNameTR: TEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 1
      OnExit = TextFieldExit
    end
    object edtHintEN: TEdit
      Left = 24
      Top = 88
      Width = 250
      Height = 25
      TabOrder = 2
      OnExit = TextFieldExit
    end
    object edtHintTR: TEdit
      Left = 286
      Top = 88
      Width = 250
      Height = 25
      TabOrder = 3
      OnExit = TextFieldExit
    end
    object edtNameUser: TEdit
      Left = 24
      Top = 144
      Width = 250
      Height = 25
      TabOrder = 4
    end
    object edtHintUser: TEdit
      Left = 286
      Top = 144
      Width = 250
      Height = 25
      TabOrder = 5
    end
    object chkAutoTranslate: TCheckBox
      Left = 24
      Top = 184
      Width = 420
      Height = 20
      Caption = 'Translate automatically after the English text is entered'
      TabOrder = 6
      OnClick = chkAutoTranslateClick
    end
    object cbxType: TComboBox
      Left = 24
      Top = 236
      Width = 119
      Height = 25
      Style = csDropDownList
      TabOrder = 7
      OnChange = cbxTypeChange
      Items.Strings = (
        'Caption (1003)'
        'System message (1005)')
    end
    object cbxReference: TComboBox
      Left = 155
      Top = 236
      Width = 119
      Height = 25
      Style = csOwnerDrawFixed
      DropDownCount = 16
      ItemHeight = 19
      TabOrder = 8
      OnChange = cbxReferenceChange
      OnDrawItem = cbxReferenceDrawItem
    end
    object lkpIconID: TButtonedEdit
      Left = 286
      Top = 236
      Width = 119
      Height = 25
      TabOrder = 9
    end
    object edtGroupCode: TEdit
      Left = 417
      Top = 236
      Width = 119
      Height = 25
      MaxLength = 20
      TabOrder = 10
    end
    object edtGroup: TRzSpinEdit
      Left = 24
      Top = 292
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 11
    end
    object edtLine: TRzSpinEdit
      Left = 155
      Top = 292
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 12
    end
    object edtOrder: TRzSpinEdit
      Left = 286
      Top = 292
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 13
    end
    object edtCategory: TRzSpinEdit
      Left = 417
      Top = 292
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 14
    end
    object edtTruvaId: TRzSpinEdit
      Left = 24
      Top = 348
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 15
    end
    object edtLevel: TRzSpinEdit
      Left = 155
      Top = 348
      Width = 119
      Height = 25
      Max = 100.000000000000000000
      TabOrder = 16
    end
    object clbLabelSets: TCheckListBox
      Left = 24
      Top = 404
      Width = 512
      Height = 185
      Columns = 2
      ItemHeight = 17
      Sorted = True
      TabOrder = 17
      OnClickCheck = clbLabelSetsClickCheck
    end
    object chkStatus: TCheckBox
      Left = 24
      Top = 608
      Width = 125
      Height = 20
      Caption = 'Status'
      TabOrder = 18
    end
    object chkIsGroup: TCheckBox
      Left = 155
      Top = 608
      Width = 125
      Height = 20
      Caption = 'Is group'
      TabOrder = 19
    end
    object chkIsDefault: TCheckBox
      Left = 286
      Top = 608
      Width = 125
      Height = 20
      Caption = 'Is default'
      TabOrder = 20
    end
    object chkIsSpecial: TCheckBox
      Left = 417
      Top = 608
      Width = 125
      Height = 20
      Caption = 'Is special'
      TabOrder = 21
    end
  end
  object tmrTranslate: TTimer
    Enabled = False
    Interval = 50
    OnTimer = tmrTranslateTimer
    Left = 480
    Top = 16
  end
end
