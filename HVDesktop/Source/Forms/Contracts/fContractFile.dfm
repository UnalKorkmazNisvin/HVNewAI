object frmContractFile: TfrmContractFile
  Left = 0
  Top = 0
  BorderStyle = bsSizeable
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'Contract File Preview'
  ClientHeight = 680
  ClientWidth = 1180
  Color = clBtnFace
  Constraints.MinHeight = 320
  Constraints.MinWidth = 800
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -13
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  OnResize = FormResize
  TextHeight = 17
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 1180
    Height = 45
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblFile: TLabel
      Left = 16
      Top = 14
      Width = 960
      Height = 17
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      EllipsisPosition = epEndEllipsis
      ShowAccelChar = False
    end
    object btnOpen: TButton
      Left = 994
      Top = 9
      Width = 170
      Height = 27
      Anchors = [akTop, akRight]
      Caption = 'Open Another File'
      TabOrder = 0
      OnClick = btnOpenClick
    end
  end
  object pgcDetails: TPageControl
    Left = 0
    Top = 45
    Width = 1180
    Height = 581
    ActivePage = tabGeneral
    Align = alClient
    TabOrder = 1
    OnChange = pgcDetailsChange
    object tabGeneral: TTabSheet
      Caption = 'General'
      ImageIndex = 0
      object grdGeneral: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
    object tabRooms: TTabSheet
      Caption = 'Rooms'
      ImageIndex = 1
      object grdRooms: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
    object tabPeriods: TTabSheet
      Caption = 'Periods'
      ImageIndex = 2
      object grdPeriods: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
    object tabPaxes: TTabSheet
      Caption = 'Extra Persons and Children'
      ImageIndex = 3
      object grdPaxes: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
    object tabActions: TTabSheet
      Caption = 'Actions'
      ImageIndex = 4
      object grdActions: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
    object tabNotes: TTabSheet
      Caption = 'Notes'
      ImageIndex = 5
      object mmoNotes: TMemo
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 0
      end
    end
    object tabChecks: TTabSheet
      Caption = 'Checks'
      ImageIndex = 6
      object grdChecks: TDrawGrid
        Left = 0
        Top = 0
        Width = 1172
        Height = 553
        Align = alClient
        BorderStyle = bsNone
        ColCount = 2
        DefaultDrawing = False
        DefaultRowHeight = 26
        FixedCols = 0
        Options = [goFixedHorzLine, goHorzLine, goThumbTracking, goRowSelect]
        TabOrder = 0
      end
    end
  end
  object pnlButtons: TPanel
    Left = 0
    Top = 626
    Width = 1180
    Height = 54
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblInfo: TLabel
      Left = 16
      Top = 10
      Width = 1032
      Height = 34
      Anchors = [akLeft, akTop, akRight]
      AutoSize = False
      WordWrap = True
    end
    object btnCancel: TButton
      Tag = 10236
      Left = 1056
      Top = 12
      Width = 108
      Height = 30
      Anchors = [akTop, akRight]
      Cancel = True
      Caption = 'Cancel'
      ModalResult = 2
      TabOrder = 0
    end
  end
end
