object frmSalesParameters: TfrmSalesParameters
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'Sales Parameters'
  ClientHeight = 640
  ClientWidth = 1200
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1200
    Height = 56
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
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
    object lblInfo: TLabel
      Left = 500
      Top = 20
      Width = 576
      Height = 17
      Alignment = taRightJustify
      Anchors = [akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
    end
    object btnRefresh: TButton
      Tag = 10241
      Left = 1090
      Top = 14
      Width = 90
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Refresh'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
  end
  object pnlLeft: TPanel
    Left = 0
    Top = 56
    Width = 190
    Height = 584
    Align = alLeft
    BevelOuter = bvNone
    TabOrder = 1
    object lblDateFrom: TLabel
      Left = 12
      Top = 12
      Width = 166
      Height = 17
      AutoSize = False
    end
    object dtpDateFrom: TDateTimePicker
      Left = 12
      Top = 34
      Width = 166
      Height = 25
      Date = 46362.000000000000000000
      Time = 46362.000000000000000000
      TabOrder = 0
      OnChange = dtpDateFromChange
    end
    object grpWeekDays: TGroupBox
      Left = 12
      Top = 76
      Width = 166
      Height = 214
      Caption = 'Weekdays'
      TabOrder = 1
      object chkDay1: TCheckBox
        Left = 14
        Top = 26
        Width = 150
        Height = 20
        Caption = 'Monday'
        TabOrder = 0
      end
      object chkDay2: TCheckBox
        Left = 14
        Top = 52
        Width = 150
        Height = 20
        Caption = 'Tuesday'
        TabOrder = 1
      end
      object chkDay3: TCheckBox
        Left = 14
        Top = 78
        Width = 150
        Height = 20
        Caption = 'Wednesday'
        TabOrder = 2
      end
      object chkDay4: TCheckBox
        Left = 14
        Top = 104
        Width = 150
        Height = 20
        Caption = 'Thursday'
        TabOrder = 3
      end
      object chkDay5: TCheckBox
        Left = 14
        Top = 130
        Width = 150
        Height = 20
        Caption = 'Friday'
        TabOrder = 4
      end
      object chkDay6: TCheckBox
        Left = 14
        Top = 156
        Width = 150
        Height = 20
        Caption = 'Saturday'
        TabOrder = 5
      end
      object chkDay7: TCheckBox
        Left = 14
        Top = 182
        Width = 150
        Height = 20
        Caption = 'Sunday'
        TabOrder = 6
      end
    end
    object btnWeekDaysUpdate: TButton
      Tag = 15298
      Left = 12
      Top = 300
      Width = 166
      Height = 27
      Caption = 'Update'
      TabOrder = 2
      OnClick = btnWeekDaysUpdateClick
    end
  end
  object grdStops: TStringGrid
    Left = 190
    Top = 56
    Width = 1010
    Height = 584
    Align = alClient
    ColCount = 23
    DefaultDrawing = False
    DefaultRowHeight = 24
    FixedCols = 0
    RowCount = 3
    FixedRows = 2
    Options = [goFixedVertLine, goFixedHorzLine, goVertLine, goHorzLine, goColSizing]
    TabOrder = 2
    OnDrawCell = grdStopsDrawCell
    OnKeyPress = grdStopsKeyPress
    OnMouseUp = grdStopsMouseUp
    OnSelectCell = grdStopsSelectCell
  end
end
