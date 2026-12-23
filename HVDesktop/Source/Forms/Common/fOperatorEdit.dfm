inherited frmOperatorEdit: TfrmOperatorEdit
  Caption = 'Operator'
  ClientHeight = 826
  ExplicitHeight = 865
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 766
    ExplicitTop = 766
  end
  inherited pnlContent: TPanel
    Height = 650
    ExplicitHeight = 650
    object pgcMain: TPageControl
      AlignWithMargins = True
      Left = 8
      Top = 8
      Width = 544
      Height = 634
      Margins.Left = 8
      Margins.Top = 8
      Margins.Right = 8
      Margins.Bottom = 8
      ActivePage = tabGeneral
      Align = alClient
      TabOrder = 0
      object tabGeneral: TTabSheet
        Tag = 10396
        Caption = 'General'
        object sbxGeneral: TScrollBox
          Left = 0
          Top = 0
          Width = 536
          Height = 602
          HorzScrollBar.Visible = False
          VertScrollBar.Margin = 8
          Align = alClient
          BorderStyle = bsNone
          TabOrder = 0
          object edtCommons: TEdit
            Left = 8
            Top = 0
            Width = 40
            Height = 25
            TabStop = False
            TabOrder = 0
            Visible = False
          end
          object lblSectionGeneral: TLabel
            Tag = 10396
            Left = 8
            Top = 8
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'General'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionGeneral: TBevel
            Left = 8
            Top = 30
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldNameEN: TLabel
            Tag = 11865
            Left = 8
            Top = 40
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Name (English)'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldNameTR: TLabel
            Tag = 11866
            Left = 262
            Top = 40
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Name (Turkish)'
            EllipsisPosition = epEndEllipsis
          end
          object edtNameEN: TEdit
            Left = 8
            Top = 60
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 1
          end
          object edtNameTR: TEdit
            Left = 262
            Top = 60
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 2
          end
          object lblFieldHintEN: TLabel
            Tag = 11145
            Left = 8
            Top = 96
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Hint (English)'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldHintTR: TLabel
            Tag = 11146
            Left = 262
            Top = 96
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Hint (Turkish)'
            EllipsisPosition = epEndEllipsis
          end
          object edtHintEN: TEdit
            Left = 8
            Top = 116
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 3
          end
          object edtHintTR: TEdit
            Left = 262
            Top = 116
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 4
          end
          object lblFieldNameUser: TLabel
            Tag = 15192
            Left = 8
            Top = 152
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Name (user language)'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldHintUser: TLabel
            Tag = 15725
            Left = 262
            Top = 152
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Hint (user language)'
            EllipsisPosition = epEndEllipsis
          end
          object edtNameUser: TEdit
            Left = 8
            Top = 172
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 5
          end
          object edtHintUser: TEdit
            Left = 262
            Top = 172
            Width = 242
            Height = 25
            MaxLength = 4000
            TabOrder = 6
          end
          object lblFieldOperatorCode: TLabel
            Tag = 10615
            Left = 8
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldCategoryID: TLabel
            Tag = 13213
            Left = 135
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Operator type'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldCountryID: TLabel
            Tag = 10664
            Left = 262
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Country'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldMarketID: TLabel
            Tag = 10549
            Left = 389
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Market'
            EllipsisPosition = epEndEllipsis
          end
          object edtOperatorCode: TEdit
            Left = 8
            Top = 228
            Width = 115
            Height = 25
            MaxLength = 14
            TabOrder = 7
          end
          object lkpCategoryID: TButtonedEdit
            Left = 135
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 8
          end
          object lkpCountryID: TButtonedEdit
            Left = 262
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 9
          end
          object lkpMarketID: TButtonedEdit
            Left = 389
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 10
          end
          object lblFieldMainOperatorID: TLabel
            Tag = 22037
            Left = 8
            Top = 264
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Main operator'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldOrder: TLabel
            Tag = 12239
            Left = 262
            Top = 264
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Order'
            EllipsisPosition = epEndEllipsis
          end
          object lkpMainOperatorID: TButtonedEdit
            Left = 8
            Top = 284
            Width = 242
            Height = 25
            TabOrder = 11
          end
          object spnOrder: TRzSpinEdit
            Left = 262
            Top = 284
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 12
          end
          object chkStatus: TCheckBox
            Tag = 10306
            Left = 389
            Top = 286
            Width = 115
            Height = 20
            Caption = 'Status'
            Checked = True
            State = cbChecked
            TabOrder = 13
          end
          object lblSectionCodes: TLabel
            Tag = 13731
            Left = 8
            Top = 328
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Other Codes'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionCodes: TBevel
            Left = 8
            Top = 350
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldGiataCode: TLabel
            Tag = 11977
            Left = 8
            Top = 360
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Giata code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldGroupCode: TLabel
            Tag = 10857
            Left = 135
            Top = 360
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Group code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldAlterCode: TLabel
            Tag = 19806
            Left = 262
            Top = 360
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Alter code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldAcctCode: TLabel
            Tag = 10768
            Left = 389
            Top = 360
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Account code'
            EllipsisPosition = epEndEllipsis
          end
          object edtGiataCode: TEdit
            Left = 8
            Top = 380
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 14
          end
          object edtGroupCode: TEdit
            Left = 135
            Top = 380
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 15
          end
          object edtAlterCode: TEdit
            Left = 262
            Top = 380
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 16
          end
          object edtAcctCode: TEdit
            Left = 389
            Top = 380
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 17
          end
          object lblSectionInvoicing: TLabel
            Tag = 12141
            Left = 8
            Top = 424
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Invoicing'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionInvoicing: TBevel
            Left = 8
            Top = 446
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldInvoicingID: TLabel
            Tag = 12141
            Left = 8
            Top = 456
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Invoicing'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldPaymentID: TLabel
            Tag = 12397
            Left = 262
            Top = 456
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Payment'
            EllipsisPosition = epEndEllipsis
          end
          object lkpInvoicingID: TButtonedEdit
            Left = 8
            Top = 476
            Width = 242
            Height = 25
            TabOrder = 18
          end
          object lkpPaymentID: TButtonedEdit
            Left = 262
            Top = 476
            Width = 242
            Height = 25
            TabOrder = 19
          end
          object lblFieldDateFrom: TLabel
            Tag = 10747
            Left = 8
            Top = 512
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Date from'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldDateTo: TLabel
            Tag = 10748
            Left = 135
            Top = 512
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Date to'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldStayMin: TLabel
            Tag = 14207
            Left = 262
            Top = 512
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Min stay'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldStayMax: TLabel
            Tag = 14424
            Left = 389
            Top = 512
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Max stay'
            EllipsisPosition = epEndEllipsis
          end
          object dtpDateFrom: TDateTimePicker
            Left = 8
            Top = 532
            Width = 115
            Height = 25
            Date = 46355.500000000000000000
            Time = 46355.500000000000000000
            ShowCheckbox = True
            Checked = False
            TabOrder = 20
          end
          object dtpDateTo: TDateTimePicker
            Left = 135
            Top = 532
            Width = 115
            Height = 25
            Date = 46355.500000000000000000
            Time = 46355.500000000000000000
            ShowCheckbox = True
            Checked = False
            TabOrder = 21
          end
          object spnStayMin: TRzSpinEdit
            Left = 262
            Top = 532
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 22
          end
          object spnStayMax: TRzSpinEdit
            Left = 389
            Top = 532
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 23
          end
          object lblFieldRateMin: TLabel
            Tag = 11182
            Left = 8
            Top = 568
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Min rate'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldRateMax: TLabel
            Tag = 11183
            Left = 135
            Top = 568
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Max rate'
            EllipsisPosition = epEndEllipsis
          end
          object numRateMin: TEdit
            Left = 8
            Top = 588
            Width = 115
            Height = 25
            MaxLength = 24
            Text = '0'
            TabOrder = 24
          end
          object numRateMax: TEdit
            Left = 135
            Top = 588
            Width = 115
            Height = 25
            MaxLength = 24
            Text = '0'
            TabOrder = 25
          end
          object lblSectionPermissions: TLabel
            Tag = 12946
            Left = 8
            Top = 632
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Permissions'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionPermissions: TBevel
            Left = 8
            Top = 654
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object chkIsDefault: TCheckBox
            Tag = 10652
            Left = 8
            Top = 664
            Width = 157
            Height = 20
            Caption = 'Is default'
            TabOrder = 26
          end
          object chkIsSpecial: TCheckBox
            Tag = 15240
            Left = 177
            Top = 664
            Width = 157
            Height = 20
            Caption = 'Is special'
            TabOrder = 27
          end
          object chkIsCommon: TCheckBox
            Tag = 10604
            Left = 346
            Top = 664
            Width = 157
            Height = 20
            Caption = 'Common'
            TabOrder = 28
          end
          object chkIsUnderMain: TCheckBox
            Tag = 11203
            Left = 8
            Top = 692
            Width = 157
            Height = 20
            Caption = 'Under main'
            TabOrder = 29
          end
          object chkIsVisibleToWeb: TCheckBox
            Tag = 22047
            Left = 177
            Top = 692
            Width = 157
            Height = 20
            Caption = 'Visible to web'
            TabOrder = 30
          end
          object chkIsContracting: TCheckBox
            Tag = 11204
            Left = 346
            Top = 692
            Width = 157
            Height = 20
            Caption = 'Contracting'
            Checked = True
            State = cbChecked
            TabOrder = 31
          end
          object chkIsPermitable: TCheckBox
            Tag = 11205
            Left = 8
            Top = 720
            Width = 157
            Height = 20
            Caption = 'Permitable'
            Checked = True
            State = cbChecked
            TabOrder = 32
          end
          object chkIsBuyingtoMain: TCheckBox
            Left = 177
            Top = 720
            Width = 157
            Height = 20
            Caption = 'Buying to main'
            TabOrder = 33
          end
          object chkIsSellingtoMain: TCheckBox
            Left = 346
            Top = 720
            Width = 157
            Height = 20
            Caption = 'Selling to main'
            TabOrder = 34
          end
          object chkIsOperational: TCheckBox
            Tag = 15205
            Left = 8
            Top = 748
            Width = 157
            Height = 20
            Caption = 'Operational'
            TabOrder = 35
          end
          object chkIsIntegrated: TCheckBox
            Tag = 22046
            Left = 177
            Top = 748
            Width = 157
            Height = 20
            Caption = 'Integrated'
            TabOrder = 36
          end
          object lblSectionOther: TLabel
            Tag = 21948
            Left = 8
            Top = 788
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Other'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionOther: TBevel
            Left = 8
            Top = 810
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldGroupID: TLabel
            Tag = 10031
            Left = 8
            Top = 820
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Group'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldOperationID: TLabel
            Tag = 10131
            Left = 135
            Top = 820
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Operation'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldAccountingID: TLabel
            Tag = 10130
            Left = 262
            Top = 820
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Accounting'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldLocationID: TLabel
            Left = 389
            Top = 820
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Location'
            EllipsisPosition = epEndEllipsis
            Visible = False
          end
          object lkpGroupID: TButtonedEdit
            Left = 8
            Top = 840
            Width = 115
            Height = 25
            TabOrder = 37
          end
          object lkpOperationID: TButtonedEdit
            Left = 135
            Top = 840
            Width = 115
            Height = 25
            TabOrder = 38
          end
          object lkpAccountingID: TButtonedEdit
            Left = 262
            Top = 840
            Width = 242
            Height = 25
            TabOrder = 39
          end
          object lkpLocationID: TButtonedEdit
            Left = 389
            Top = 840
            Width = 115
            Height = 25
            TabStop = False
            TabOrder = 40
            Visible = False
          end
          object lblFieldEInvoice: TLabel
            Tag = 22987
            Left = 8
            Top = 876
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'E-Invoice'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldTruvaID: TLabel
            Tag = 22038
            Left = 135
            Top = 876
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Truva ID'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldReferenceID: TLabel
            Tag = 10906
            Left = 262
            Top = 876
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Reference'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldCategory: TLabel
            Tag = 10910
            Left = 389
            Top = 876
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Category'
            EllipsisPosition = epEndEllipsis
          end
          object spnEInvoice: TRzSpinEdit
            Left = 8
            Top = 896
            Width = 115
            Height = 25
            Max = 255.000000000000000000
            TabOrder = 41
          end
          object spnTruvaID: TRzSpinEdit
            Left = 135
            Top = 896
            Width = 115
            Height = 25
            Max = 2147483647.000000000000000000
            TabOrder = 42
          end
          object lkpReferenceID: TButtonedEdit
            Left = 262
            Top = 896
            Width = 115
            Height = 25
            TabOrder = 43
          end
          object spnCategory: TRzSpinEdit
            Left = 389
            Top = 896
            Width = 115
            Height = 25
            Max = 255.000000000000000000
            Value = 1.000000000000000000
            TabOrder = 44
          end
          object lblFieldLevel: TLabel
            Tag = 10782
            Left = 8
            Top = 932
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Level'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldIconID: TLabel
            Tag = 10835
            Left = 135
            Top = 932
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Icon ID'
            EllipsisPosition = epEndEllipsis
          end
          object spnLevel: TRzSpinEdit
            Left = 8
            Top = 952
            Width = 115
            Height = 25
            Max = 255.000000000000000000
            Value = 1.000000000000000000
            TabOrder = 45
          end
          object lkpIconID: TButtonedEdit
            Tag = 1135
            Left = 135
            Top = 952
            Width = 115
            Height = 25
            TabOrder = 46
          end
          object edtDetails: TEdit
            Left = 262
            Top = 952
            Width = 242
            Height = 25
            TabStop = False
            MaxLength = 4000
            Text = '{}'
            TabOrder = 47
            Visible = False
          end
        end
      end
      object tabDetails: TTabSheet
        Tag = 15205
        Caption = 'Operational'
      end
      object tabContact: TTabSheet
        Tag = 18553
        Caption = 'Communication Details'
      end
      object tabNotes: TTabSheet
        Tag = 11035
        Caption = 'Notes'
      end
    end
  end
end
