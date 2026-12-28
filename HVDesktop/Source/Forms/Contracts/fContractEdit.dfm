object frmContractEdit: TfrmContractEdit
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Contract Entry'
  ClientHeight = 970
  ClientWidth = 1268
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object sbxBody: TScrollBox
    Left = 0
    Top = 0
    Width = 1268
    Height = 916
    HorzScrollBar.Visible = False
    Align = alClient
    BorderStyle = bsNone
    TabOrder = 0
    OnResize = sbxBodyResize
    object pnlMarket: TPanel
      Left = 0
      Top = 0
      Width = 1268
      Height = 122
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      object lblHotel: TLabel
        Tag = 10740
        Left = 12
        Top = 8
        Width = 60
        Height = 17
        AutoSize = False
        Caption = 'Hotel'
        EllipsisPosition = epEndEllipsis
      end
      object lblHotelInfo: TLabel
        Left = 76
        Top = 8
        Width = 336
        Height = 17
        Alignment = taRightJustify
        AutoSize = False
        EllipsisPosition = epEndEllipsis
      end
      object lblMarket: TLabel
        Tag = 10549
        Left = 12
        Top = 62
        Width = 396
        Height = 17
        AutoSize = False
        Caption = 'Market'
        EllipsisPosition = epEndEllipsis
      end
      object lblCountries: TLabel
        Tag = 20518
        Left = 420
        Top = 8
        Width = 828
        Height = 17
        Anchors = [akLeft, akTop, akRight]
        AutoSize = False
        Caption = 'Countries'
        EllipsisPosition = epEndEllipsis
      end
      object edtHotel: TEdit
        Left = 12
        Top = 27
        Width = 364
        Height = 25
        ReadOnly = True
        TabStop = False
        TabOrder = 3
      end
      object btnHotel: TButton
        Left = 380
        Top = 26
        Width = 32
        Height = 27
        Caption = '...'
        TabOrder = 0
        OnClick = btnHotelClick
      end
      object edtMarket: TEdit
        Left = 12
        Top = 81
        Width = 364
        Height = 25
        ReadOnly = True
        TabStop = False
        TabOrder = 4
      end
      object btnMarket: TButton
        Left = 380
        Top = 80
        Width = 32
        Height = 27
        Caption = '...'
        TabOrder = 1
        OnClick = btnMarketClick
      end
      object clbCountries: TCheckListBox
        Left = 420
        Top = 27
        Width = 828
        Height = 88
        Anchors = [akLeft, akTop, akRight]
        Columns = 4
        ItemHeight = 21
        TabOrder = 2
        OnClickCheck = clbCountriesClickCheck
      end
    end
    object pnlFlags: TPanel
      Left = 0
      Top = 400
      Width = 1268
      Height = 34
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 1
      object chkExporting: TCheckBox
        Tag = 12714
        Left = 12
        Top = 5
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
        Left = 216
        Top = 5
        Width = 180
        Height = 21
        Caption = 'Direct Payment'
        TabOrder = 1
        OnClick = clbCountriesClickCheck
      end
      object chkShareable: TCheckBox
        Left = 420
        Top = 5
        Width = 180
        Height = 21
        Caption = 'Shareable'
        TabOrder = 2
        OnClick = clbCountriesClickCheck
      end
      object chkSharing: TCheckBox
        Left = 624
        Top = 5
        Width = 180
        Height = 21
        Caption = 'Shared Allotment'
        TabOrder = 3
        OnClick = clbCountriesClickCheck
      end
      object chkFreeSale: TCheckBox
        Left = 828
        Top = 5
        Width = 180
        Height = 21
        Caption = 'Free Sale'
        TabOrder = 4
        OnClick = clbCountriesClickCheck
      end
    end
    object pnlTerms: TPanel
      Left = 0
      Top = 440
      Width = 1268
      Height = 190
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 2
      object pnlRemarks: TPanel
        Left = 0
        Top = 0
        Width = 840
        Height = 190
        Align = alClient
        BevelOuter = bvNone
        TabOrder = 0
        object lblRemarks: TLabel
          Tag = 22326
          Left = 12
          Top = 6
          Width = 600
          Height = 17
          AutoSize = False
          Caption = 'Contract Notes'
          EllipsisPosition = epEndEllipsis
        end
        object mmoRemarks: TMemo
          Left = 12
          Top = 26
          Width = 828
          Height = 158
          Anchors = [akLeft, akTop, akRight, akBottom]
          MaxLength = 3200
          ScrollBars = ssVertical
          TabOrder = 0
          OnChange = clbCountriesClickCheck
        end
      end
      object pnlCancellations: TPanel
        Left = 840
        Top = 0
        Width = 428
        Height = 190
        Align = alRight
        BevelOuter = bvNone
        TabOrder = 1
        object lblCancellations: TLabel
          Tag = 22976
          Left = 8
          Top = 6
          Width = 400
          Height = 17
          AutoSize = False
          Caption = 'Cancel Rules'
          EllipsisPosition = epEndEllipsis
        end
        object grdCancellations: TStringGrid
          Left = 8
          Top = 26
          Width = 400
          Height = 158
          ColCount = 2
          DefaultColWidth = 188
          DefaultRowHeight = 24
          FixedCols = 0
          RowCount = 6
          Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goEditing, goTabs, goThumbTracking]
          TabOrder = 0
          OnSetEditText = grdCancellationsSetEditText
        end
      end
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 1268
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 1008
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 1032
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
      Left = 1148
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
