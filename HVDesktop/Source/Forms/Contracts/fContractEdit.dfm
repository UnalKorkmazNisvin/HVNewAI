object frmContractEdit: TfrmContractEdit
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = 'Contract Entry'
  ClientHeight = 680
  ClientWidth = 1040
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  TextHeight = 17
  object pnlCountries: TPanel
    Left = 790
    Top = 0
    Width = 250
    Height = 626
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 3
    object lblCountries: TLabel
      Tag = 20518
      Left = 8
      Top = 12
      Width = 230
      Height = 17
      AutoSize = False
      Caption = 'Countries'
      EllipsisPosition = epEndEllipsis
    end
    object clbCountries: TCheckListBox
      Left = 8
      Top = 32
      Width = 230
      Height = 586
      Anchors = [akLeft, akTop, akRight, akBottom]
      ItemHeight = 21
      TabOrder = 0
      OnClickCheck = clbCountriesClickCheck
    end
  end
  object pnlHotel: TPanel
    Left = 0
    Top = 0
    Width = 790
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
  object pnlFlags: TPanel
    Left = 0
    Top = 400
    Width = 790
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
  object pnlRemarks: TPanel
    Left = 0
    Top = 438
    Width = 790
    Height = 188
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object lblRemarks: TLabel
      Tag = 22326
      Left = 12
      Top = 2
      Width = 400
      Height = 17
      AutoSize = False
      Caption = 'Contract Notes'
      EllipsisPosition = epEndEllipsis
    end
    object mmoRemarks: TMemo
      Left = 12
      Top = 22
      Width = 766
      Height = 160
      Anchors = [akLeft, akTop, akRight, akBottom]
      MaxLength = 3200
      ScrollBars = ssVertical
      TabOrder = 0
      OnChange = clbCountriesClickCheck
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 0
    Width = 1040
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 4
    object lblInfo: TLabel
      Left = 12
      Top = 10
      Width = 780
      Height = 36
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      ShowHint = True
      WordWrap = True
    end
    object btnSave: TButton
      Tag = 10177
      Left = 804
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
      Left = 920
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
