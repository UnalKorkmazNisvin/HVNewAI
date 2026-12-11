inherited frmListEdit: TfrmListEdit
  Caption = 'Distribution List'
  ClientHeight = 760
  ExplicitHeight = 799
  TextHeight = 17
  inherited pnlFooter: TPanel
    Top = 700
    ExplicitTop = 700
  end
  inherited pnlContent: TPanel
    Height = 584
    ExplicitHeight = 584
    object pgcMain: TPageControl
      Left = 8
      Top = 8
      Width = 544
      Height = 568
      ActivePage = tabGeneral
      TabOrder = 0
      object tabGeneral: TTabSheet
        Tag = 10396
        Caption = 'General'
        object edtMembersJson: TEdit
          Left = 8
          Top = 0
          Width = 40
          Height = 25
          TabStop = False
          TabOrder = 0
          Visible = False
        end
        object lblFieldListName: TLabel
          Tag = 18229
          Left = 8
          Top = 12
          Width = 32
          Height = 17
          Caption = 'Name'
        end
        object edtListName: TEdit
          Left = 8
          Top = 32
          Width = 512
          Height = 25
          MaxLength = 160
          TabOrder = 1
        end
        object lblFieldNotes: TLabel
          Tag = 11035
          Left = 8
          Top = 68
          Width = 40
          Height = 17
          Caption = 'Notes'
        end
        object txtNotes: TMemo
          Left = 8
          Top = 88
          Width = 512
          Height = 81
          MaxLength = 1024
          ScrollBars = ssVertical
          TabOrder = 2
        end
        object lblFieldIconID: TLabel
          Tag = 10835
          Left = 8
          Top = 180
          Width = 32
          Height = 17
          Caption = 'Icon'
        end
        object lkpIconID: TButtonedEdit
          Left = 8
          Top = 200
          Width = 119
          Height = 25
          TabOrder = 3
        end
        object chkIsPrivate: TCheckBox
          Tag = 10818
          Left = 8
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Private'
          TabOrder = 4
        end
        object chkStatus: TCheckBox
          Tag = 10306
          Left = 139
          Top = 236
          Width = 125
          Height = 20
          Caption = 'Status'
          Checked = True
          State = cbChecked
          TabOrder = 5
        end
      end
      object tabMembers: TTabSheet
        Tag = 23702
        Caption = 'Members'
        object lblFieldCategory: TLabel
          Tag = 10910
          Left = 8
          Top = 12
          Width = 64
          Height = 17
          Caption = 'Category'
        end
        object lblFieldSearch: TLabel
          Tag = 19060
          Left = 270
          Top = 12
          Width = 48
          Height = 17
          Caption = 'Search'
        end
        object cmbCategory: TComboBox
          Left = 8
          Top = 32
          Width = 250
          Height = 25
          Style = csDropDownList
          TabOrder = 6
        end
        object boxSearch: TEdit
          Left = 270
          Top = 32
          Width = 250
          Height = 25
          TabOrder = 7
        end
        object lblFieldMembers: TLabel
          Tag = 23702
          Left = 8
          Top = 68
          Width = 56
          Height = 17
          Caption = 'Members'
        end
        object grdMembers: TDrawGrid
          Left = 8
          Top = 88
          Width = 512
          Height = 361
          ColCount = 5
          DefaultRowHeight = 28
          DefaultDrawing = False
          FixedCols = 0
          Options = [goHorzLine, goRowSelect, goThumbTracking]
          RowCount = 2
          ScrollBars = ssVertical
          TabOrder = 8
        end
        object cbxSelectedOnly: TCheckBox
          Tag = 11791
          Left = 8
          Top = 460
          Width = 125
          Height = 20
          Caption = 'Selected'
          TabOrder = 9
        end
      end
    end
  end
end
