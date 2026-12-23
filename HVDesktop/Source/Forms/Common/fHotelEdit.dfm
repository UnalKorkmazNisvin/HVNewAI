inherited frmHotelEdit: TfrmHotelEdit
  Caption = 'Hotel'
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
            Width = 496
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
          object lblFieldHotelCode: TLabel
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
            Tag = 13478
            Left = 135
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Hotel Category'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldClassID: TLabel
            Tag = 10916
            Left = 262
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Class'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldSubRegionID: TLabel
            Tag = 10539
            Left = 389
            Top = 208
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Sub Region'
            EllipsisPosition = epEndEllipsis
          end
          object edtHotelCode: TEdit
            Left = 8
            Top = 228
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 7
          end
          object lkpCategoryID: TButtonedEdit
            Left = 135
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 8
          end
          object lkpClassID: TButtonedEdit
            Left = 262
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 9
          end
          object lkpSubRegionID: TButtonedEdit
            Left = 389
            Top = 228
            Width = 115
            Height = 25
            TabOrder = 10
          end
          object lblFieldGroupID: TLabel
            Tag = 12953
            Left = 8
            Top = 264
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Hotel Chain'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldBranchID: TLabel
            Tag = 10653
            Left = 262
            Top = 264
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Branch'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldLocationID: TLabel
            Tag = 13416
            Left = 389
            Top = 264
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Hotel Position'
            EllipsisPosition = epEndEllipsis
          end
          object lkpGroupID: TButtonedEdit
            Left = 8
            Top = 284
            Width = 242
            Height = 25
            TabOrder = 11
          end
          object lkpBranchID: TButtonedEdit
            Left = 262
            Top = 284
            Width = 115
            Height = 25
            TabOrder = 12
          end
          object lkpLocationID: TButtonedEdit
            Left = 389
            Top = 284
            Width = 115
            Height = 25
            TabOrder = 13
          end
          object chkStatus: TCheckBox
            Tag = 10306
            Left = 8
            Top = 320
            Width = 115
            Height = 20
            Caption = 'Status'
            Checked = True
            State = cbChecked
            TabOrder = 14
          end
          object chkIsDefault: TCheckBox
            Tag = 11204
            Left = 135
            Top = 320
            Width = 115
            Height = 20
            Caption = 'Contracting'
            TabOrder = 15
          end
          object chkIsSpecial: TCheckBox
            Tag = 11066
            Left = 262
            Top = 320
            Width = 115
            Height = 20
            Caption = 'Transactional'
            TabOrder = 16
          end
          object chkIsCommon: TCheckBox
            Tag = 10604
            Left = 389
            Top = 320
            Width = 115
            Height = 20
            Caption = 'Common'
            TabOrder = 17
          end
          object lblSectionCodes: TLabel
            Tag = 13731
            Left = 8
            Top = 360
            Width = 496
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
            Top = 382
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldGiataCode: TLabel
            Tag = 11977
            Left = 8
            Top = 392
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Giata code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldAlterCode: TLabel
            Tag = 19806
            Left = 135
            Top = 392
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Alter code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldAcctCode: TLabel
            Tag = 10768
            Left = 262
            Top = 392
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Account code'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldEInvoice: TLabel
            Tag = 22987
            Left = 389
            Top = 392
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'E-Invoice'
            EllipsisPosition = epEndEllipsis
          end
          object edtGiataCode: TEdit
            Left = 8
            Top = 412
            Width = 115
            Height = 25
            MaxLength = 10
            TabOrder = 18
          end
          object edtAlterCode: TEdit
            Left = 135
            Top = 412
            Width = 115
            Height = 25
            MaxLength = 120
            TabOrder = 19
          end
          object edtAcctCode: TEdit
            Left = 262
            Top = 412
            Width = 115
            Height = 25
            MaxLength = 20
            TabOrder = 20
          end
          object edtEInvoice: TEdit
            Left = 389
            Top = 412
            Width = 115
            Height = 25
            MaxLength = 2
            TabOrder = 21
          end
          object lblFieldTruvaID: TLabel
            Tag = 22038
            Left = 8
            Top = 448
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Truva ID'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldReferenceID: TLabel
            Tag = 10906
            Left = 135
            Top = 448
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Reference'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldOrder: TLabel
            Tag = 12239
            Left = 262
            Top = 448
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Order'
            EllipsisPosition = epEndEllipsis
          end
          object spnTruvaID: TRzSpinEdit
            Left = 8
            Top = 468
            Width = 115
            Height = 25
            Max = 2147483647.000000000000000000
            TabOrder = 22
          end
          object lkpReferenceID: TButtonedEdit
            Left = 135
            Top = 468
            Width = 115
            Height = 25
            TabOrder = 23
          end
          object spnOrder: TRzSpinEdit
            Left = 262
            Top = 468
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 24
          end
          object lblSectionInvoicing: TLabel
            Tag = 12141
            Left = 8
            Top = 516
            Width = 496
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
            Top = 538
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldInvoicingID: TLabel
            Tag = 12141
            Left = 8
            Top = 548
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Invoicing'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldPaymentID: TLabel
            Tag = 12397
            Left = 262
            Top = 548
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Payment'
            EllipsisPosition = epEndEllipsis
          end
          object lkpInvoicingID: TButtonedEdit
            Left = 8
            Top = 568
            Width = 242
            Height = 25
            TabOrder = 25
          end
          object lkpPaymentID: TButtonedEdit
            Left = 262
            Top = 568
            Width = 242
            Height = 25
            TabOrder = 26
          end
          object lblSectionContract: TLabel
            Tag = 12676
            Left = 8
            Top = 616
            Width = 496
            Height = 17
            AutoSize = False
            Caption = 'Reservation And Contract Parameters'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionContract: TBevel
            Left = 8
            Top = 638
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldPricingID: TLabel
            Tag = 12092
            Left = 8
            Top = 648
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Pricing'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldDurationID: TLabel
            Tag = 11928
            Left = 135
            Top = 648
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Duration'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldChildrenID: TLabel
            Tag = 13212
            Left = 262
            Top = 648
            Width = 242
            Height = 17
            AutoSize = False
            Caption = 'Child Calculation'
            EllipsisPosition = epEndEllipsis
          end
          object lkpPricingID: TButtonedEdit
            Left = 8
            Top = 668
            Width = 115
            Height = 25
            TabOrder = 27
          end
          object lkpDurationID: TButtonedEdit
            Left = 135
            Top = 668
            Width = 115
            Height = 25
            TabOrder = 28
          end
          object lkpChildrenID: TButtonedEdit
            Left = 262
            Top = 668
            Width = 242
            Height = 25
            TabOrder = 29
          end
          object lblFieldRateMin: TLabel
            Tag = 11182
            Left = 8
            Top = 704
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Min rate'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldRateMax: TLabel
            Tag = 11183
            Left = 135
            Top = 704
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Max rate'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldStayMin: TLabel
            Tag = 14207
            Left = 262
            Top = 704
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Min stay'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldStayMax: TLabel
            Tag = 14424
            Left = 389
            Top = 704
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Max stay'
            EllipsisPosition = epEndEllipsis
          end
          object numRateMin: TEdit
            Left = 8
            Top = 724
            Width = 115
            Height = 25
            MaxLength = 24
            Text = '0'
            TabOrder = 30
          end
          object numRateMax: TEdit
            Left = 135
            Top = 724
            Width = 115
            Height = 25
            MaxLength = 24
            Text = '0'
            TabOrder = 31
          end
          object spnStayMin: TRzSpinEdit
            Left = 262
            Top = 724
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 32
          end
          object spnStayMax: TRzSpinEdit
            Left = 389
            Top = 724
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 33
          end
          object lblSectionCapacity: TLabel
            Tag = 11297
            Left = 8
            Top = 772
            Width = 496
            Height = 17
            AutoSize = False
            Caption = 'Capacity'
            Font.Charset = DEFAULT_CHARSET
            Font.Color = clWindowText
            Font.Height = -13
            Font.Name = 'Segoe UI Semibold'
            Font.Style = []
            ParentFont = False
          end
          object bvlSectionCapacity: TBevel
            Left = 8
            Top = 794
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldTotalRooms: TLabel
            Tag = 12698
            Left = 8
            Top = 804
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Total Rooms'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldTotalFloors: TLabel
            Tag = 14236
            Left = 135
            Top = 804
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Total Floor'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldTotalBlocks: TLabel
            Tag = 12445
            Left = 262
            Top = 804
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Total Blocks'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldPoints: TLabel
            Tag = 19140
            Left = 389
            Top = 804
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Points'
            EllipsisPosition = epEndEllipsis
          end
          object spnTotalRooms: TRzSpinEdit
            Left = 8
            Top = 824
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 34
          end
          object spnTotalFloors: TRzSpinEdit
            Left = 135
            Top = 824
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 35
          end
          object spnTotalBlocks: TRzSpinEdit
            Left = 262
            Top = 824
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 36
          end
          object numPoints: TEdit
            Left = 389
            Top = 824
            Width = 115
            Height = 25
            MaxLength = 24
            Text = '0'
            TabOrder = 37
          end
          object lblFieldDistanceToCity: TLabel
            Tag = 11280
            Left = 8
            Top = 860
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Distance to City'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldMinutesToCity: TLabel
            Tag = 12666
            Left = 135
            Top = 860
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Minutes To City'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldDistanceToAirport: TLabel
            Tag = 10690
            Left = 262
            Top = 860
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Airport KM'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldMinutesToAirport: TLabel
            Tag = 11504
            Left = 389
            Top = 860
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Duration to Airport'
            EllipsisPosition = epEndEllipsis
          end
          object spnDistanceToCity: TRzSpinEdit
            Left = 8
            Top = 880
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 38
          end
          object spnMinutesToCity: TRzSpinEdit
            Left = 135
            Top = 880
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 39
          end
          object spnDistanceToAirport: TRzSpinEdit
            Left = 262
            Top = 880
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 40
          end
          object spnMinutesToAirport: TRzSpinEdit
            Left = 389
            Top = 880
            Width = 115
            Height = 25
            Max = 32767.000000000000000000
            TabOrder = 41
          end
          object lblFieldDateFrom: TLabel
            Tag = 12665
            Left = 8
            Top = 916
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'First Opened'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldDateTo: TLabel
            Tag = 11823
            Left = 135
            Top = 916
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Close Date'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldDateRenovated: TLabel
            Tag = 12664
            Left = 262
            Top = 916
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Last Renovated'
            EllipsisPosition = epEndEllipsis
          end
          object dtpDateFrom: TDateTimePicker
            Left = 8
            Top = 936
            Width = 115
            Height = 25
            Date = 46355.500000000000000000
            Time = 46355.500000000000000000
            ShowCheckbox = True
            Checked = False
            TabOrder = 42
          end
          object dtpDateTo: TDateTimePicker
            Left = 135
            Top = 936
            Width = 115
            Height = 25
            Date = 46355.500000000000000000
            Time = 46355.500000000000000000
            ShowCheckbox = True
            Checked = False
            TabOrder = 43
          end
          object dtpDateRenovated: TDateTimePicker
            Left = 262
            Top = 936
            Width = 115
            Height = 25
            Date = 46355.500000000000000000
            Time = 46355.500000000000000000
            ShowCheckbox = True
            Checked = False
            TabOrder = 44
          end
          object lblSectionOther: TLabel
            Tag = 21948
            Left = 8
            Top = 984
            Width = 496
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
            Top = 1006
            Width = 496
            Height = 2
            Shape = bsTopLine
          end
          object lblFieldCategory: TLabel
            Tag = 10910
            Left = 8
            Top = 1016
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Category'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldLevel: TLabel
            Tag = 10782
            Left = 135
            Top = 1016
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Level'
            EllipsisPosition = epEndEllipsis
          end
          object lblFieldIconID: TLabel
            Tag = 10835
            Left = 262
            Top = 1016
            Width = 115
            Height = 17
            AutoSize = False
            Caption = 'Icon ID'
            EllipsisPosition = epEndEllipsis
          end
          object cmbCategory: TComboBox
            Left = 8
            Top = 1036
            Width = 115
            Height = 25
            Style = csDropDownList
            TabOrder = 45
            OnChange = cmbCategoryChange
          end
          object spnLevel: TRzSpinEdit
            Left = 135
            Top = 1036
            Width = 115
            Height = 25
            Max = 255.000000000000000000
            Value = 1.000000000000000000
            TabOrder = 46
          end
          object lkpIconID: TButtonedEdit
            Tag = 774
            Left = 262
            Top = 1036
            Width = 115
            Height = 25
            TabOrder = 47
          end
          object lblFieldFactsheet: TLabel
            Tag = 23910
            Left = 8
            Top = 1072
            Width = 496
            Height = 17
            AutoSize = False
            Caption = 'Factsheet'
            EllipsisPosition = epEndEllipsis
          end
          object edtFactsheet: TEdit
            Left = 8
            Top = 1092
            Width = 496
            Height = 25
            MaxLength = 4000
            Text = '{}'
            TabOrder = 48
          end
          object edtDetails: TEdit
            Left = 389
            Top = 1016
            Width = 115
            Height = 25
            TabStop = False
            MaxLength = 4000
            Text = '{}'
            TabOrder = 49
            Visible = False
          end
          object spnCategory: TRzSpinEdit
            Left = 262
            Top = 1016
            Width = 115
            Height = 25
            TabStop = False
            Max = 255.000000000000000000
            Value = 1.000000000000000000
            TabOrder = 50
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
      object tabFiles: TTabSheet
        Tag = 18349
        Caption = 'Documents'
      end
    end
  end
end
