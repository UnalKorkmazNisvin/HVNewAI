object frmContractEdit: TfrmContractEdit
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Contract Entry'
  ClientHeight = 900
  ClientWidth = 1240
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlRight: TPanel
    Left = 940
    Top = 0
    Width = 300
    Height = 846
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 1
    object pnlCancellations: TPanel
      Left = 0
      Top = 0
      Width = 300
      Height = 204
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblCancellations: TLabel
        Tag = 22976
        Left = 8
        Top = 12
        Width = 280
        Height = 17
        AutoSize = False
        Caption = 'Cancel Rules'
        EllipsisPosition = epEndEllipsis
      end
      object grdCancellations: TStringGrid
        Left = 8
        Top = 32
        Width = 280
        Height = 166
        ColCount = 2
        DefaultColWidth = 128
        DefaultRowHeight = 26
        FixedCols = 0
        RowCount = 6
        Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs, goThumbTracking]
        TabOrder = 0
        OnSetEditText = grdCancellationsSetEditText
      end
    end
    object pnlRemarks: TPanel
      Left = 0
      Top = 204
      Width = 300
      Height = 642
      Align = alClient
      BevelOuter = bvNone
      TabOrder = 1
      object lblRemarks: TLabel
        Tag = 22326
        Left = 8
        Top = 2
        Width = 280
        Height = 17
        AutoSize = False
        Caption = 'Contract Notes'
        EllipsisPosition = epEndEllipsis
      end
      object mmoRemarks: TMemo
        Left = 8
        Top = 22
        Width = 280
        Height = 612
        Anchors = [akLeft, akTop, akRight, akBottom]
        MaxLength = 3200
        ScrollBars = ssVertical
        TabOrder = 0
        OnChange = clbCountriesClickCheck
      end
    end
  end
  object pnlBody: TPanel
    Left = 0
    Top = 0
    Width = 940
    Height = 846
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 0
    object pnlHotel: TPanel
      Left = 0
      Top = 0
      Width = 940
      Height = 62
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblHotel: TLabel
        Tag = 10740
        Left = 12
        Top = 12
        Width = 400
        Height = 17
        AutoSize = False
        Caption = 'Hotel'
        EllipsisPosition = epEndEllipsis
      end
      object lblHotelInfo: TLabel
        Left = 552
        Top = 36
        Width = 376
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object edtHotel: TEdit
        Left = 12
        Top = 32
        Width = 484
        Height = 25
        ReadOnly = True
        TabStop = False
        TabOrder = 1
      end
      object btnHotel: TButton
        Left = 502
        Top = 31
        Width = 32
        Height = 27
        Caption = '...'
        TabOrder = 0
        OnClick = btnHotelClick
      end
    end
    object pnlMarket: TPanel
      Left = 0
      Top = 200
      Width = 940
      Height = 146
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 2
      object lblMarket: TLabel
        Tag = 10549
        Left = 12
        Top = 8
        Width = 240
        Height = 17
        AutoSize = False
        Caption = 'Market'
        EllipsisPosition = epEndEllipsis
      end
      object lblCountries: TLabel
        Tag = 20518
        Left = 300
        Top = 8
        Width = 628
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Countries'
        EllipsisPosition = epEndEllipsis
      end
      object edtMarket: TEdit
        Left = 12
        Top = 26
        Width = 236
        Height = 25
        ReadOnly = True
        TabStop = False
        TabOrder = 2
      end
      object btnMarket: TButton
        Left = 254
        Top = 25
        Width = 32
        Height = 27
        Caption = '...'
        TabOrder = 0
        OnClick = btnMarketClick
      end
      object clbCountries: TCheckListBox
        Left = 300
        Top = 26
        Width = 628
        Height = 112
        Anchors = [akLeft, akTop, akRight]
        Columns = 4
        ItemHeight = 21
        TabOrder = 1
        OnClickCheck = clbCountriesClickCheck
      end
    end
    object pnlFlags: TPanel
      Left = 0
      Top = 400
      Width = 940
      Height = 38
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 1
      object chkExporting: TCheckBox
        Tag = 12714
        Left = 12
        Top = 8
        Width = 180
        Height = 21
        Caption = 'Exportable'
        Checked = True
        State = cbChecked
        TabOrder = 0
        OnClick = clbCountriesClickCheck
      end
      object chkDirectPayment: TCheckBox
        Tag = 12713
        Left = 204
        Top = 8
        Width = 180
        Height = 21
        Caption = 'Direct Payment'
        TabOrder = 1
        OnClick = clbCountriesClickCheck
      end
      object chkShareable: TCheckBox
        Left = 396
        Top = 8
        Width = 180
        Height = 21
        Caption = 'Shareable'
        TabOrder = 2
        OnClick = clbCountriesClickCheck
      end
      object chkSharing: TCheckBox
        Left = 588
        Top = 8
        Width = 180
        Height = 21
        Caption = 'Shared Allotment'
        TabOrder = 3
        OnClick = clbCountriesClickCheck
      end
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 1240
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 980
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 1004
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save'
      Default = True
      TabOrder = 0
      OnClick = btnSaveClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1120
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 1
    end
  end
end
