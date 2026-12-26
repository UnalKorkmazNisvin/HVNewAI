object frmManagerApiKeys: TfrmManagerApiKeys
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'HappyVerse API Server - API keys'
  ClientHeight = 506
  ClientWidth = 960
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCreate = FormCreate
  TextHeight = 15
  object lvKeys: TListView
    Left = 8
    Top = 8
    Width = 944
    Height = 281
    Columns = <
      item
        Caption = 'Operator'
        Width = 180
      end
      item
        Caption = 'Name'
        Width = 150
      end
      item
        Caption = 'Key'
        Width = 90
      end
      item
        Caption = 'Per minute'
        Width = 80
      end
      item
        Caption = 'Created'
        Width = 115
      end
      item
        Caption = 'Expires'
        Width = 115
      end
      item
        Caption = 'Last used'
        Width = 115
      end
      item
        Caption = 'State'
        Width = 65
      end>
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 0
    ViewStyle = vsReport
    OnSelectItem = lvKeysSelectItem
  end
  object btnRevoke: TButton
    Left = 8
    Top = 297
    Width = 120
    Height = 27
    Caption = 'Revoke'
    Enabled = False
    TabOrder = 1
    OnClick = btnRevokeClick
  end
  object grpNew: TGroupBox
    Left = 8
    Top = 336
    Width = 944
    Height = 121
    Caption = 'New key'
    TabOrder = 2
    object lblOperator: TLabel
      Left = 16
      Top = 24
      Width = 47
      Height = 15
      Caption = 'Operator'
    end
    object lblNewKey: TLabel
      Left = 16
      Top = 86
      Width = 330
      Height = 15
      Caption = 'New key (shown only once; give it to the integrator now)'
    end
    object cbxOperator: TComboBox
      Left = 16
      Top = 42
      Width = 260
      Height = 23
      Style = csDropDownList
      DropDownCount = 20
      TabOrder = 0
    end
    object edtName: TLabeledEdit
      Left = 292
      Top = 42
      Width = 200
      Height = 23
      EditLabel.Width = 98
      EditLabel.Height = 15
      EditLabel.Caption = 'Name (integrator)'
      TabOrder = 1
      Text = ''
    end
    object edtPerMinute: TLabeledEdit
      Left = 508
      Top = 42
      Width = 110
      Height = 23
      EditLabel.Width = 112
      EditLabel.Height = 15
      EditLabel.Caption = 'Requests per minute'
      TabOrder = 2
      Text = ''
    end
    object chkExpires: TCheckBox
      Left = 634
      Top = 22
      Width = 130
      Height = 17
      Caption = 'Expires on'
      TabOrder = 3
      OnClick = chkExpiresClick
    end
    object dtpExpires: TDateTimePicker
      Left = 634
      Top = 42
      Width = 130
      Height = 23
      Date = 46000.000000000000000000
      Time = 46000.000000000000000000
      Enabled = False
      TabOrder = 4
    end
    object btnCreate: TButton
      Left = 784
      Top = 40
      Width = 144
      Height = 27
      Caption = 'Create key'
      TabOrder = 5
      OnClick = btnCreateClick
    end
    object edtNewKey: TEdit
      Left = 356
      Top = 83
      Width = 408
      Height = 23
      ReadOnly = True
      TabOrder = 6
    end
    object btnCopy: TButton
      Left = 784
      Top = 81
      Width = 144
      Height = 27
      Caption = 'Copy'
      Enabled = False
      TabOrder = 7
      OnClick = btnCopyClick
    end
  end
  object btnClose: TButton
    Left = 832
    Top = 468
    Width = 120
    Height = 27
    Cancel = True
    Caption = 'Close'
    ModalResult = 8
    TabOrder = 3
  end
end
