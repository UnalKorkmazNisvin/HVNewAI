object frmContractPrint: TfrmContractPrint
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Print'
  ClientHeight = 460
  ClientWidth = 1040
  Color = clBtnFace
  Constraints.MinHeight = 480
  Constraints.MinWidth = 900
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnResize = FormResize
  TextHeight = 17
  object pnlTitle: TPanel
    Left = 0
    Top = 0
    Width = 1040
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblTitle: TLabel
      Tag = 22506
      Left = 16
      Top = 13
      Width = 1008
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      Caption = 'Please select contract print options.'
      EllipsisPosition = epEndEllipsis
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -13
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
  end
  object grdShares: TDrawGrid
    Left = 0
    Top = 44
    Width = 790
    Height = 362
    Align = alClient
    BorderStyle = bsNone
    ColCount = 7
    DefaultDrawing = False
    DefaultRowHeight = 26
    FixedCols = 0
    Options = [goFixedHorzLine, goHorzLine, goRowSelect, goThumbTracking]
    TabOrder = 1
  end
  object pnlOptions: TPanel
    Left = 790
    Top = 44
    Width = 250
    Height = 362
    Align = alRight
    BevelOuter = bvNone
    TabOrder = 2
    object chkCombinations: TCheckBox
      Tag = 22505
      Left = 20
      Top = 10
      Width = 214
      Height = 21
      Caption = 'Room Combinations'
      Checked = True
      State = cbChecked
      TabOrder = 0
    end
    object chkRooms: TCheckBox
      Tag = 19504
      Left = 20
      Top = 46
      Width = 214
      Height = 21
      Caption = 'Rooms'
      Checked = True
      State = cbChecked
      TabOrder = 1
    end
    object chkPeriods: TCheckBox
      Tag = 13855
      Left = 20
      Top = 82
      Width = 214
      Height = 21
      Caption = 'Periods'
      Checked = True
      State = cbChecked
      TabOrder = 2
    end
    object chkChildPolicies: TCheckBox
      Tag = 22507
      Left = 20
      Top = 118
      Width = 214
      Height = 21
      Caption = 'Child Policy'
      Checked = True
      State = cbChecked
      TabOrder = 3
    end
    object chkOtherTerms: TCheckBox
      Tag = 22644
      Left = 20
      Top = 154
      Width = 214
      Height = 21
      Caption = 'Other Terms'
      Checked = True
      State = cbChecked
      TabOrder = 4
    end
    object chkRoomFeatures: TCheckBox
      Tag = 20584
      Left = 20
      Top = 190
      Width = 214
      Height = 21
      Caption = 'Room Features'
      Checked = True
      State = cbChecked
      TabOrder = 5
    end
    object chkOperatorBased: TCheckBox
      Tag = 14747
      Left = 20
      Top = 226
      Width = 214
      Height = 21
      Caption = 'Tour Operator Based'
      OnClick = chkOperatorBasedClick
      TabOrder = 6
    end
    object chkAverages: TCheckBox
      Tag = 22239
      Left = 20
      Top = 262
      Width = 214
      Height = 21
      Caption = 'Average Rates'
      Checked = True
      State = cbChecked
      TabOrder = 7
    end
    object chkHotelChain: TCheckBox
      Tag = 12953
      Left = 20
      Top = 298
      Width = 214
      Height = 21
      Caption = 'Hotel Chain'
      Checked = True
      State = cbChecked
      TabOrder = 8
    end
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 406
    Width = 1040
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    object btnExcel: TButton
      Tag = 10249
      Left = 476
      Top = 12
      Width = 144
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save as Excel'
      OnClick = btnExcelClick
      TabOrder = 0
    end
    object btnPrint: TButton
      Tag = 10184
      Left = 628
      Top = 12
      Width = 132
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Print'
      OnClick = btnPrintClick
      TabOrder = 1
    end
    object btnPdf: TButton
      Tag = 20612
      Left = 768
      Top = 12
      Width = 132
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Save As Pdf'
      OnClick = btnPdfClick
      TabOrder = 2
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 916
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Caption = 'Cancel'
      Cancel = True
      ModalResult = 2
      TabOrder = 3
    end
  end
end
