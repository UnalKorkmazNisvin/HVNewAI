inherited frmSubRegionEdit: TfrmSubRegionEdit
  Caption = 'Sub region combination'
  ClientHeight = 680
  ExplicitHeight = 719
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 620
    ExplicitTop = 620
  end
  inherited pnlContent: TPanel
    Height = 504
    ExplicitHeight = 504
    object lblFieldSubRegionFrom: TLabel
      Tag = 10539
      Left = 24
      Top = 12
      Width = 120
      Height = 17
      Caption = 'Sub region from'
    end
    object lblFieldSubRegionTo: TLabel
      Left = 286
      Top = 12
      Width = 104
      Height = 17
      Caption = 'Sub region to'
    end
    object lkpSubRegionFrom: TButtonedEdit
      Left = 24
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 0
    end
    object lkpSubRegionTo: TButtonedEdit
      Left = 286
      Top = 32
      Width = 250
      Height = 25
      TabOrder = 1
    end
    object lblFieldRegionID: TLabel
      Tag = 15880
      Left = 24
      Top = 68
      Width = 88
      Height = 17
      Caption = 'Region From'
    end
    object lblFieldRegionToID: TLabel
      Tag = 15882
      Left = 155
      Top = 68
      Width = 72
      Height = 17
      Caption = 'Region to'
    end
    object lblFieldCityID: TLabel
      Tag = 11074
      Left = 286
      Top = 68
      Width = 32
      Height = 17
      Caption = 'City'
    end
    object lblFieldCodes: TLabel
      Tag = 10615
      Left = 417
      Top = 68
      Width = 32
      Height = 17
      Caption = 'Code'
    end
    object lkpRegionID: TButtonedEdit
      Left = 24
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 2
    end
    object lkpRegionToID: TButtonedEdit
      Left = 155
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 3
    end
    object lkpCityID: TButtonedEdit
      Left = 286
      Top = 88
      Width = 119
      Height = 25
      TabOrder = 4
    end
    object edtCodes: TEdit
      Left = 417
      Top = 88
      Width = 119
      Height = 25
      MaxLength = 14
      TabOrder = 5
    end
    object lblFieldTime: TLabel
      Tag = 16047
      Left = 24
      Top = 124
      Width = 32
      Height = 17
      Caption = 'Time'
    end
    object lblFieldMinutes: TLabel
      Left = 155
      Top = 124
      Width = 56
      Height = 17
      Caption = 'Minutes'
    end
    object lblFieldReturnTime: TLabel
      Left = 286
      Top = 124
      Width = 88
      Height = 17
      Caption = 'Return time'
    end
    object lblFieldReturnMinutes: TLabel
      Left = 417
      Top = 124
      Width = 112
      Height = 17
      Caption = 'Return minutes'
    end
    object edtTime: TEdit
      Left = 24
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 6
    end
    object spnMinutes: TRzSpinEdit
      Left = 155
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 7
    end
    object edtReturnTime: TEdit
      Left = 286
      Top = 144
      Width = 119
      Height = 25
      MaxLength = 5
      Text = '00:00'
      TabOrder = 8
    end
    object spnReturnMinutes: TRzSpinEdit
      Left = 417
      Top = 144
      Width = 119
      Height = 25
      Max = 1439.000000000000000000
      TabOrder = 9
    end
    object lblFieldKilometer: TLabel
      Tag = 11926
      Left = 24
      Top = 180
      Width = 72
      Height = 17
      Caption = 'Kilometer'
    end
    object lblFieldReturnKilometer: TLabel
      Left = 155
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Return kilometer'
    end
    object lblFieldOrder: TLabel
      Tag = 15964
      Left = 286
      Top = 180
      Width = 112
      Height = 17
      Caption = 'Transfer Order'
    end
    object lblFieldReturnOrder: TLabel
      Tag = 15969
      Left = 417
      Top = 180
      Width = 119
      Height = 17
      Caption = 'Return Transfer Order'
    end
    object spnKilometer: TRzSpinEdit
      Left = 24
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 10
    end
    object spnReturnKilometer: TRzSpinEdit
      Left = 155
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 11
    end
    object spnOrder: TRzSpinEdit
      Left = 286
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 12
    end
    object spnReturnOrder: TRzSpinEdit
      Left = 417
      Top = 200
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 13
    end
    object lblFieldMultiply: TLabel
      Tag = 16413
      Left = 24
      Top = 236
      Width = 64
      Height = 17
      Caption = 'Multiply'
    end
    object lblFieldAmount: TLabel
      Tag = 16317
      Left = 155
      Top = 236
      Width = 48
      Height = 17
      Caption = 'Amount'
    end
    object lblFieldCategory: TLabel
      Tag = 10910
      Left = 286
      Top = 236
      Width = 64
      Height = 17
      Caption = 'Category'
    end
    object lblFieldLevel: TLabel
      Tag = 10782
      Left = 417
      Top = 236
      Width = 40
      Height = 17
      Caption = 'Level'
    end
    object numMultiply: TEdit
      Left = 24
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 14
    end
    object numAmount: TEdit
      Left = 155
      Top = 256
      Width = 119
      Height = 25
      MaxLength = 24
      Text = '0'
      TabOrder = 15
    end
    object spnCategory: TRzSpinEdit
      Left = 286
      Top = 256
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 16
    end
    object spnLevel: TRzSpinEdit
      Left = 417
      Top = 256
      Width = 119
      Height = 25
      Max = 255.000000000000000000
      Value = 1.000000000000000000
      TabOrder = 17
    end
    object lblFieldOption: TLabel
      Tag = 12069
      Left = 24
      Top = 292
      Width = 48
      Height = 17
      Caption = 'Option'
    end
    object spnOption: TRzSpinEdit
      Left = 24
      Top = 312
      Width = 119
      Height = 25
      Max = 32767.000000000000000000
      TabOrder = 18
    end
    object edtDetails: TEdit
      Left = 24
      Top = 0
      Width = 40
      Height = 25
      TabStop = False
      TabOrder = 19
      Visible = False
    end
    object lblFieldNotes: TLabel
      Tag = 11035
      Left = 24
      Top = 348
      Width = 40
      Height = 17
      Caption = 'Notes'
    end
    object txtNotes: TMemo
      Left = 24
      Top = 368
      Width = 512
      Height = 81
      MaxLength = 180
      ScrollBars = ssVertical
      TabOrder = 20
    end
    object chkStatus: TCheckBox
      Tag = 10306
      Left = 24
      Top = 460
      Width = 125
      Height = 20
      Caption = 'Status'
      Checked = True
      State = cbChecked
      TabOrder = 21
    end
  end
end
