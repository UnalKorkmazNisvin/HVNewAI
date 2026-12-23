object frmHotelDetails: TfrmHotelDetails
  Left = 0
  Top = 0
  Caption = 'Operational'
  ClientHeight = 602
  ClientWidth = 536
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object sbxDetails: TScrollBox
    Left = 0
    Top = 0
    Width = 536
    Height = 602
    HorzScrollBar.Visible = False
    VertScrollBar.Margin = 8
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 0
    object lblSectionContract: TLabel
      Tag = 12676
      Left = 8
      Top = 8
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
      Top = 30
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldMale: TLabel
      Tag = 10677
      Left = 8
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Male'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldFemale: TLabel
      Tag = 10674
      Left = 135
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Female'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldChild: TLabel
      Tag = 10675
      Left = 262
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Child'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldInfant: TLabel
      Tag = 10676
      Left = 389
      Top = 40
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Infant'
      EllipsisPosition = epEndEllipsis
    end
    object spnMale: TRzSpinEdit
      Left = 8
      Top = 60
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 0
    end
    object spnFemale: TRzSpinEdit
      Left = 135
      Top = 60
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 1
    end
    object spnChild: TRzSpinEdit
      Left = 262
      Top = 60
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 2
    end
    object spnInfant: TRzSpinEdit
      Left = 389
      Top = 60
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 3
    end
    object lblFieldMinStay: TLabel
      Tag = 11759
      Left = 8
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Min Nights'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldMinRoom: TLabel
      Tag = 12467
      Left = 135
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Min Rooms'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldMaxRoom: TLabel
      Tag = 12466
      Left = 262
      Top = 96
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Rooms'
      EllipsisPosition = epEndEllipsis
    end
    object spnMinStay: TRzSpinEdit
      Left = 8
      Top = 116
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 4
    end
    object spnMinRoom: TRzSpinEdit
      Left = 135
      Top = 116
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 5
    end
    object spnMaxRoom: TRzSpinEdit
      Left = 262
      Top = 116
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 6
    end
    object lblFieldSeasonBegin: TLabel
      Tag = 12117
      Left = 8
      Top = 152
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Season From'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldSeasonEnd: TLabel
      Tag = 12153
      Left = 135
      Top = 152
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Season To'
      EllipsisPosition = epEndEllipsis
    end
    object daySeasonBegin: TEdit
      Left = 8
      Top = 172
      Width = 115
      Height = 25
      MaxLength = 5
      TabOrder = 7
      TextHint = '01-04'
    end
    object daySeasonEnd: TEdit
      Left = 135
      Top = 172
      Width = 115
      Height = 25
      MaxLength = 5
      TabOrder = 8
      TextHint = '31-10'
    end
    object lblSectionChildren: TLabel
      Tag = 13832
      Left = 8
      Top = 220
      Width = 496
      Height = 17
      AutoSize = False
      Caption = 'Children'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionChildren: TBevel
      Left = 8
      Top = 242
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldInfantAge: TLabel
      Tag = 10679
      Left = 8
      Top = 252
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Age of Infant'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldChildAgeMax: TLabel
      Tag = 11540
      Left = 135
      Top = 252
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Max Child Age'
      EllipsisPosition = epEndEllipsis
    end
    object numInfantAge: TEdit
      Left = 8
      Top = 272
      Width = 115
      Height = 25
      MaxLength = 6
      TabOrder = 9
    end
    object numChildAgeMax: TEdit
      Left = 135
      Top = 272
      Width = 115
      Height = 25
      MaxLength = 6
      TabOrder = 10
    end
    object chkInfantAllowed: TCheckBox
      Tag = 11161
      Left = 8
      Top = 308
      Width = 242
      Height = 17
      Caption = 'Infant Allowed'
      TabOrder = 11
    end
    object chkChildAllowed: TCheckBox
      Tag = 11162
      Left = 262
      Top = 308
      Width = 242
      Height = 17
      Caption = 'Child Allowed'
      TabOrder = 12
    end
    object lblSectionLists: TLabel
      Tag = 12493
      Left = 8
      Top = 348
      Width = 496
      Height = 17
      AutoSize = False
      Caption = 'Options'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionLists: TBevel
      Left = 8
      Top = 370
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldMarkets: TLabel
      Tag = 10547
      Left = 8
      Top = 380
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Markets'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldCurrencies: TLabel
      Tag = 10530
      Left = 262
      Top = 380
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Currency Units'
      EllipsisPosition = epEndEllipsis
    end
    object lstMarkets: TButtonedEdit
      Left = 8
      Top = 400
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 13
    end
    object lstCurrencies: TButtonedEdit
      Left = 262
      Top = 400
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 14
    end
    object lblFieldLanguages: TLabel
      Tag = 10542
      Left = 8
      Top = 436
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Languages'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldBoards: TLabel
      Tag = 10545
      Left = 262
      Top = 436
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Board Types'
      EllipsisPosition = epEndEllipsis
    end
    object lstLanguages: TButtonedEdit
      Left = 8
      Top = 456
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 15
    end
    object lstBoards: TButtonedEdit
      Left = 262
      Top = 456
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 16
    end
    object lblFieldCreditCards: TLabel
      Tag = 14680
      Left = 8
      Top = 492
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Credit Cards'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldOperators: TLabel
      Tag = 14632
      Left = 262
      Top = 492
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Tour Operators'
      EllipsisPosition = epEndEllipsis
    end
    object lstCreditCards: TButtonedEdit
      Left = 8
      Top = 512
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 17
    end
    object lstOperators: TButtonedEdit
      Left = 262
      Top = 512
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 18
    end
    object lblFieldGroups: TLabel
      Tag = 10031
      Left = 8
      Top = 548
      Width = 242
      Height = 17
      AutoSize = False
      Caption = 'Group'
      EllipsisPosition = epEndEllipsis
    end
    object lstGroups: TButtonedEdit
      Left = 8
      Top = 568
      Width = 242
      Height = 25
      CharCase = ecUpperCase
      TabOrder = 19
    end
    object lblSectionCancel: TLabel
      Tag = 22976
      Left = 8
      Top = 616
      Width = 496
      Height = 17
      AutoSize = False
      Caption = 'Cancel Rules'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionCancel: TBevel
      Left = 8
      Top = 638
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object lblFieldDay1: TLabel
      Tag = 22977
      Left = 8
      Top = 648
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'Day(s) To CheckIn'
      EllipsisPosition = epEndEllipsis
    end
    object lblFieldNoShow1: TLabel
      Tag = 22978
      Left = 135
      Top = 648
      Width = 115
      Height = 17
      AutoSize = False
      Caption = 'NoShow Night(s)'
      EllipsisPosition = epEndEllipsis
    end
    object spnDay1: TRzSpinEdit
      Left = 8
      Top = 668
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 20
    end
    object spnNoShow1: TRzSpinEdit
      Left = 135
      Top = 668
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 21
    end
    object spnDay2: TRzSpinEdit
      Left = 8
      Top = 699
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 22
    end
    object spnNoShow2: TRzSpinEdit
      Left = 135
      Top = 699
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 23
    end
    object spnDay3: TRzSpinEdit
      Left = 8
      Top = 730
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 24
    end
    object spnNoShow3: TRzSpinEdit
      Left = 135
      Top = 730
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 25
    end
    object spnDay4: TRzSpinEdit
      Left = 8
      Top = 761
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 26
    end
    object spnNoShow4: TRzSpinEdit
      Left = 135
      Top = 761
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 27
    end
    object spnDay5: TRzSpinEdit
      Left = 8
      Top = 792
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 28
    end
    object spnNoShow5: TRzSpinEdit
      Left = 135
      Top = 792
      Width = 115
      Height = 25
      Max = 999.000000000000000000
      TabOrder = 29
    end
    object lblSectionNotes: TLabel
      Tag = 11035
      Left = 8
      Top = 835
      Width = 496
      Height = 17
      AutoSize = False
      Caption = 'Notes'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object bvlSectionNotes: TBevel
      Left = 8
      Top = 857
      Width = 496
      Height = 2
      Shape = bsTopLine
    end
    object edtNotes: TEdit
      Left = 8
      Top = 867
      Width = 496
      Height = 25
      MaxLength = 1000
      TabOrder = 30
    end
  end
end
