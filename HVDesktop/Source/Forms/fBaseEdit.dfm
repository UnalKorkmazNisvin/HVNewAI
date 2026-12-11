object frmBaseEdit: TfrmBaseEdit
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Edit'
  ClientHeight = 420
  ClientWidth = 560
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnCreate = FormCreate
  OnKeyDown = FormKeyDown
  OnKeyPress = FormKeyPress
  OnShow = FormShow
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 560
    Height = 72
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      560
      72)
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 460
      Height = 25
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblSubtitle: TLabel
      Left = 24
      Top = 44
      Width = 460
      Height = 17
      AutoSize = False
      StyleElements = [seClient, seBorder]
    end
    object aiBusy: TActivityIndicator
      Left = 504
      Top = 20
      Anchors = [akTop, akRight]
    end
  end
  object pnlInfo: TPanel
    Left = 0
    Top = 72
    Width = 560
    Height = 44
    Align = alTop
    BevelOuter = bvNone
    ParentBackground = False
    TabOrder = 1
    Visible = False
    StyleElements = [seFont, seBorder]
    object lblInfo: TLabel
      Left = 24
      Top = 5
      Width = 512
      Height = 34
      AutoSize = False
      WordWrap = True
      StyleElements = [seClient, seBorder]
    end
  end
  object pnlFooter: TPanel
    Left = 0
    Top = 360
    Width = 560
    Height = 60
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 3
    DesignSize = (
      560
      60)
    object btnNew: TButton
      Tag = 10179
      Left = 24
      Top = 14
      Width = 92
      Height = 32
      Caption = 'New'
      TabOrder = 0
      OnClick = btnNewClick
    end
    object btnSave: TButton
      Tag = 10177
      Left = 124
      Top = 14
      Width = 92
      Height = 32
      Caption = 'Update'
      TabOrder = 1
      OnClick = btnSaveClick
    end
    object btnDelete: TButton
      Tag = 10187
      Left = 224
      Top = 14
      Width = 92
      Height = 32
      Caption = 'Delete'
      TabOrder = 2
      OnClick = btnDeleteClick
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 344
      Top = 14
      Width = 92
      Height = 32
      Anchors = [akTop, akRight]
      Caption = 'Cancel'
      TabOrder = 3
      OnClick = btnCancelClick
    end
    object btnClose: TButton
      Tag = 10186
      Left = 444
      Top = 14
      Width = 92
      Height = 32
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Close'
      TabOrder = 4
      OnClick = btnCloseClick
    end
  end
  object pnlContent: TPanel
    Left = 0
    Top = 116
    Width = 560
    Height = 244
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
  end
end
