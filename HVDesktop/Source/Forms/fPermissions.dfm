object frmPermissions: TfrmPermissions
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Permissions'
  ClientHeight = 640
  ClientWidth = 1160
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnDestroy = FormDestroy
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1160
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    DesignSize = (
      1160
      56)
    object lblTitle: TLabel
      Left = 24
      Top = 14
      Width = 560
      Height = 25
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -19
      Font.Name = 'Segoe UI Semibold'
      Font.Style = []
      ParentFont = False
    end
    object lblInfo: TLabel
      Left = 600
      Top = 22
      Width = 536
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
    end
  end
  object pnlOwners: TPanel
    Left = 0
    Top = 56
    Width = 300
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    DesignSize = (
      300
      584)
    object edtOwnerSearch: TEdit
      Left = 24
      Top = 16
      Width = 264
      Height = 25
      Anchors = [akLeft, akTop, akRight]
      TabOrder = 0
      TextHint = 'Search'
      OnChange = edtOwnerSearchChange
    end
    object lstOwners: TListBox
      Left = 24
      Top = 52
      Width = 264
      Height = 516
      Anchors = [akLeft, akTop, akRight, akBottom]
      ItemHeight = 17
      TabOrder = 1
      OnClick = lstOwnersClick
    end
  end
  object pnlForms: TPanel
    Left = 300
    Top = 56
    Width = 860
    Height = 584
    Align = alClient
    BevelOuter = bvNone
    TabOrder = 2
    object pnlTools: TPanel
      Left = 0
      Top = 0
      Width = 860
      Height = 52
      Align = alTop
      BevelOuter = bvNone
      TabOrder = 0
      DesignSize = (
        860
        52)
      object lblLevel: TLabel
        Left = 296
        Top = 20
        Width = 30
        Height = 17
        Caption = 'Level'
      end
      object edtFormSearch: TEdit
        Left = 12
        Top = 16
        Width = 260
        Height = 25
        TabOrder = 0
        TextHint = 'Search'
        OnChange = edtFormSearchChange
      end
      object cbxLevel: TComboBox
        Left = 340
        Top = 16
        Width = 180
        Height = 25
        Style = csDropDownList
        TabOrder = 1
      end
      object btnApply: TButton
        Left = 532
        Top = 15
        Width = 90
        Height = 27
        Caption = 'Apply'
        Enabled = False
        TabOrder = 2
        OnClick = btnApplyClick
      end
      object btnClose: TButton
        Tag = 10186
        Left = 748
        Top = 15
        Width = 88
        Height = 27
        Anchors = [akTop, akRight]
        Cancel = True
        Caption = 'Close'
        TabOrder = 3
        OnClick = btnCloseClick
      end
      object chkShowAll: TCheckBox
        Left = 634
        Top = 19
        Width = 108
        Height = 20
        Caption = 'All forms'
        TabOrder = 4
        OnClick = chkShowAllClick
      end
    end
    object grdForms: TStringGrid
      Left = 0
      Top = 52
      Width = 860
      Height = 532
      Align = alClient
      ColCount = 6
      DefaultRowHeight = 26
      FixedCols = 0
      RowCount = 2
      Options = [goFixedVertLine, goFixedHorzLine, goHorzLine, goRowSelect, goColSizing]
      TabOrder = 1
      OnSelectCell = grdFormsSelectCell
    end
  end
end
