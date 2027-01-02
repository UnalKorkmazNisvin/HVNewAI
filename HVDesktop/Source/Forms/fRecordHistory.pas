unit fRecordHistory;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls;

type
  /// Bir kaydın değişiklik geçmişi (sunucu: POST entities/history, Sql\078). Tasarım dosyası yoktur; denetimler
  /// kodda kurulur. Üstte sürüm / alan listesi (en yenisi başta), altta seçili satırın eski ve yeni değeri tam
  /// metin olarak. Saatler bilgisayarın yerel saatine çevrilerek gösterilir (sunucu UTC + "Z" gönderir).
  TfrmRecordHistory = class(TForm)
  strict private
    FList: TListView;
    FDetail: TMemo;
    FItems: TStringList;
    procedure BuildControls;
    procedure Fill(const AHistoryJson: string);
    procedure ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor CreateHistory(AOwner: TComponent; const ATitle: string; const AHistoryJson: string);
    destructor Destroy; override;
    /// Geçmişi modal gösterir. AHistoryJson sunucunun yanıtıdır: {"items":[...],"total":n}.
    class procedure ShowHistory(AOwner: TComponent; const ATitle: string; const AHistoryJson: string); static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.JSON,
  uAppTheme,
  uDateText,
  uJsonHelper;

const
  C_FORM_WIDTH    = 980;
  C_FORM_HEIGHT   = 620;
  C_DETAIL_HEIGHT = 150;
  C_MARGIN        = 12;
  C_CELL_MAX      = 80;    // listede gösterilen en uzun değer; tamamı alttaki kutuda
  C_ELLIPSIS      = '...';

  C_FIELD_ITEMS     = 'items';
  C_FIELD_VERSION   = 'VersionNo';
  C_FIELD_CHANGED   = 'ChangedAt';
  C_FIELD_ACTION    = 'Action';
  C_FIELD_USER      = 'ChangedByName';
  C_FIELD_USER_ID   = 'ChangedBy';
  C_FIELD_TERMINAL  = 'ChangedTerminal';
  C_FIELD_NAME      = 'FieldName';
  C_FIELD_OLD       = 'OldValue';
  C_FIELD_NEW       = 'NewValue';

  C_COLUMNS: array[0..7] of string = ('#', 'Time', 'Action', 'User', 'Terminal', 'Field', 'Old value', 'New value');
  C_WIDTHS: array[0..7] of Integer = (40, 140, 75, 140, 110, 130, 150, 150);
  C_EMPTY_TEXT = 'No changes are recorded for this record.';
  C_OLD_LABEL  = 'Old: ';
  C_NEW_LABEL  = 'New: ';

function ShortText(const AText: string): string;
begin
  if Length(AText) > C_CELL_MAX then
    Result := Copy(AText, 1, C_CELL_MAX) + C_ELLIPSIS
  else
    Result := AText;
end;

constructor TfrmRecordHistory.CreateHistory(AOwner: TComponent; const ATitle: string; const AHistoryJson: string);
begin
  inherited CreateNew(AOwner);
  FItems := TStringList.Create;
  Caption := ATitle;
  BuildControls;
  TAppTheme.ApplyTo(Self);
  Fill(AHistoryJson);
end;

destructor TfrmRecordHistory.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TfrmRecordHistory.BuildControls;
var
  LColumn: TListColumn;
  LIndex: Integer;
begin
  BorderStyle := bsSizeable;
  Position    := poOwnerFormCenter;
  ClientWidth  := MulDiv(C_FORM_WIDTH, CurrentPPI, Screen.DefaultPixelsPerInch);
  ClientHeight := MulDiv(C_FORM_HEIGHT, CurrentPPI, Screen.DefaultPixelsPerInch);
  KeyPreview := True;
  OnKeyDown  := FormKeyDown;

  FDetail := TMemo.Create(Self);
  FDetail.Parent      := Self;
  FDetail.Align       := alBottom;
  FDetail.Height      := MulDiv(C_DETAIL_HEIGHT, CurrentPPI, Screen.DefaultPixelsPerInch);
  FDetail.ReadOnly    := True;
  FDetail.ScrollBars  := ssVertical;
  FDetail.AlignWithMargins := True;
  FDetail.Margins.SetBounds(C_MARGIN, 0, C_MARGIN, C_MARGIN);

  FList := TListView.Create(Self);
  FList.Parent        := Self;
  FList.Align         := alClient;
  FList.ViewStyle     := vsReport;
  FList.ReadOnly      := True;
  FList.RowSelect     := True;
  FList.HideSelection := False;
  FList.AlignWithMargins := True;
  FList.Margins.SetBounds(C_MARGIN, C_MARGIN, C_MARGIN, C_MARGIN);
  for LIndex := Low(C_COLUMNS) to High(C_COLUMNS) do
  begin
    LColumn := FList.Columns.Add;
    LColumn.Caption := C_COLUMNS[LIndex];
    LColumn.Width   := MulDiv(C_WIDTHS[LIndex], CurrentPPI, Screen.DefaultPixelsPerInch);
  end;
  FList.OnSelectItem := ListSelectItem;
end;

// Her satırın tam eski / yeni değeri FItems'ta (satır sırasıyla) tutulur; listede kısaltılmış hâli görünür.
procedure TfrmRecordHistory.Fill(const AHistoryJson: string);
var
  LItems: TJSONArray;
  LJson: TJSONValue;
  LListItem: TListItem;
  LNew: string;
  LOld: string;
  LRow: TJSONObject;
  LUser: string;
  LValue: TJSONValue;
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    FItems.Clear;
    LJson := TJSONObject.ParseJSONValue(AHistoryJson);
    try
      if (LJson is TJSONObject) and (TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS) is TJSONArray) then
      begin
        LItems := TJSONArray(TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS));
        for LValue in LItems do
        begin
          if not (LValue is TJSONObject) then
            Continue;
          LRow  := TJSONObject(LValue);
          LOld  := TDateText.Show(TJsonHelper.Str(LRow, C_FIELD_OLD));
          LNew  := TDateText.Show(TJsonHelper.Str(LRow, C_FIELD_NEW));
          LUser := TJsonHelper.Str(LRow, C_FIELD_USER);
          if LUser = '' then
            LUser := TJsonHelper.Str(LRow, C_FIELD_USER_ID);
          LListItem := FList.Items.Add;
          LListItem.Caption := TJsonHelper.Str(LRow, C_FIELD_VERSION);
          LListItem.SubItems.Add(TDateText.Show(TJsonHelper.LocalTimeText(TJsonHelper.Str(LRow, C_FIELD_CHANGED))));
          LListItem.SubItems.Add(TJsonHelper.Str(LRow, C_FIELD_ACTION));
          LListItem.SubItems.Add(LUser);
          LListItem.SubItems.Add(TJsonHelper.Str(LRow, C_FIELD_TERMINAL));
          LListItem.SubItems.Add(TJsonHelper.Str(LRow, C_FIELD_NAME));
          LListItem.SubItems.Add(ShortText(LOld));
          LListItem.SubItems.Add(ShortText(LNew));
          FItems.Add(C_OLD_LABEL + LOld + sLineBreak + sLineBreak + C_NEW_LABEL + LNew);
        end;
      end;
    finally
      LJson.Free;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  if FList.Items.Count = 0 then
    FDetail.Text := C_EMPTY_TEXT;
end;

procedure TfrmRecordHistory.ListSelectItem(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if ASelected and (AItem <> nil) and (AItem.Index < FItems.Count) then
    FDetail.Text := FItems[AItem.Index];
end;

procedure TfrmRecordHistory.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

class procedure TfrmRecordHistory.ShowHistory(AOwner: TComponent; const ATitle: string; const AHistoryJson: string);
var
  LForm: TfrmRecordHistory;
begin
  LForm := TfrmRecordHistory.CreateHistory(AOwner, ATitle, AHistoryJson);
  try
    LForm.ShowModal;
  finally
    LForm.Free;
  end;
end;

end.
