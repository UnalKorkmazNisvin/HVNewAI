unit fContractPick;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  uContractTexts,
  uContractTickPanel;

type
  /// Kontrat Raporları süzgecinin seçim penceresi: listeden birden çok kayıt işaretlenir. Arama yalnızca satırları
  /// gizler; gizlenen satırın işareti kalır. Hiçbiri işaretli değilse süzgeç uygulanmaz.
  TfrmContractPick = class(TForm)
    edtSearch: TEdit;
    pnlRows: TPanel;
    lblCount: TLabel;
    btnClear: TButton;
    btnOk: TButton;
    btnCancel: TButton;
    procedure btnClearClick(Sender: TObject);
    procedure edtSearchChange(Sender: TObject);
  strict private
    FTicks: TContractTickPanel;
    procedure Setup(const ATitle: string; const AChoices: TArray<TContractChoice>; const ASelected: TArray<Integer>);
    procedure TicksChanged(Sender: TObject);
    function TickedIDs: TArray<Integer>;
  public
    /// OK ile kapandıysa True; ASelected işaretli kayıtların numaralarıdır.
    class function Execute(const ATitle: string; const AChoices: TArray<TContractChoice>;
      var ASelected: TArray<Integer>): Boolean; static;
  end;

implementation

{$R *.dfm}

uses
  System.Generics.Collections,
  System.SysUtils,
  uAppTheme,
  uLocalizer,
  uNavPane;

const
  C_CAP_CODE   = 10615;   // Code (Kodu)
  C_CAP_SEARCH = 10193;   // Search (Bul)
  C_WIDTH_CODE = 110;

class function TfrmContractPick.Execute(const ATitle: string; const AChoices: TArray<TContractChoice>;
  var ASelected: TArray<Integer>): Boolean;
var
  LForm: TfrmContractPick;
begin
  LForm := TfrmContractPick.Create(nil);
  try
    LForm.Setup(ATitle, AChoices, ASelected);
    Result := LForm.ShowModal = mrOk;
    if Result then
      ASelected := LForm.TickedIDs;
  finally
    LForm.Free;
  end;
end;

procedure TfrmContractPick.Setup(const ATitle: string; const AChoices: TArray<TContractChoice>;
  const ASelected: TArray<Integer>);
var
  LChoice: TContractChoice;
  LID: Integer;
  LSelected: TDictionary<Integer, Boolean>;
begin
  TAppTheme.ApplyTo(Self);
  TLocalizer.Apply(Self);
  TNavPane.ColorPanel(pnlRows, C_NAV_COLOR_CONTENT);
  Caption             := ATitle;
  lblCount.Font.Color := C_NAV_COLOR_SUBTLE;
  edtSearch.TextHint  := TLocalizer.Caption(C_CAP_SEARCH, 'Search');
  btnClear.Caption    := TLocalizer.Text('Reports.Clear', 'Clear');
  FTicks := TContractTickPanel.CreateIn(Self, pnlRows, [TLocalizer.Caption(C_CAP_CODE, 'Code'), ATitle],
    [C_WIDTH_CODE, 0], [TLocalizer.Text('Reports.Select', 'Select')], [], '', TicksChanged);
  LSelected := TDictionary<Integer, Boolean>.Create;
  try
    for LID in ASelected do
      LSelected.AddOrSetValue(LID, True);
    for LChoice in AChoices do
      FTicks.AddRow(LChoice.ID, [LChoice.Code, LChoice.Name], [LSelected.ContainsKey(LChoice.ID)]);
  finally
    LSelected.Free;
  end;
  FTicks.ShowRows;
  TicksChanged(nil);
end;

procedure TfrmContractPick.TicksChanged(Sender: TObject);
begin
  if FTicks <> nil then
    lblCount.Caption := Format(TLocalizer.Text('Reports.Selected', '%d selected'), [Length(TickedIDs)]);
end;

function TfrmContractPick.TickedIDs: TArray<Integer>;
var
  LRow: TTickRow;
begin
  Result := nil;
  for LRow in FTicks.Rows do
  begin
    if LRow.HasTick then
      Result := Result + [LRow.ID];
  end;
end;

procedure TfrmContractPick.edtSearchChange(Sender: TObject);
var
  LRow: TTickRow;
  LSearch: string;
begin
  LSearch := AnsiUpperCase(Trim(edtSearch.Text));
  for LRow in FTicks.Rows do
    LRow.IsHidden := (LSearch <> '') and (Pos(LSearch, AnsiUpperCase(LRow.Texts[0] + ' ' + LRow.Texts[1])) = 0);
  FTicks.ShowRows;
end;

procedure TfrmContractPick.btnClearClick(Sender: TObject);
var
  LRow: TTickRow;
begin
  for LRow in FTicks.Rows do
    LRow.Ticks[0] := False;
  FTicks.ShowRows;
  TicksChanged(nil);
end;

end.
