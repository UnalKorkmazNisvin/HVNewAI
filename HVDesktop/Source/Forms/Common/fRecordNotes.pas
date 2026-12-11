unit fRecordNotes;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids;

type
  /// Kayda bağlı notlar ([common].[Notes]; Sql\048, kullanıcı kararı 05.12.2026). Otel ve operatör giriş
  /// formlarının Notes sekmesine gömülür. Üstte notlar (yeniden eskiye: tarih, not, yazan), altta seçili notun
  /// metni; New boş not açar, Save yeni notu ekler ya da seçili notu günceller, Delete seçili notu siler.
  /// Not kaydı giriş formunun Save düğmesinden bağımsızdır: düğmeler hemen sunucuya yazar. Yeni (henüz
  /// kaydedilmemiş) kayıtta sayfa kapalıdır. Yetki: giriş formunun FormID'si (sahibin listesi).
  ///   FetchData : FNotesJson := TfrmRecordNotes.FetchJson(C_OWNER_..., RecordID);   (arka plan)
  ///   LoadData  : FNotes := TfrmRecordNotes.CreateEmbedded(tabNotes, C_OWNER_..., Tag) (ilk yüklemede);
  ///               FNotes.LoadNotes(RecordID, FNotesJson);
  TfrmRecordNotes = class(TForm)
    grdNotes: TDrawGrid;
    pnlEditor: TPanel;
    txtNote: TMemo;
    pnlButtons: TPanel;
    btnNew: TButton;
    btnSave: TButton;
    btnDelete: TButton;
    lblInfo: TLabel;
    procedure btnDeleteClick(Sender: TObject);
    procedure btnNewClick(Sender: TObject);
    procedure btnSaveClick(Sender: TObject);
    procedure grdNotesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect; AState: TGridDrawState);
    procedure grdNotesSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
  strict private
    FFormID: Integer;
    FOwnerKind: Integer;
    FOwnerID: Integer;
    // Notlar (paralel diziler, sunucunun sırasıyla) ve seçili notun sırası (-1 = yeni not)
    FIDs: TArray<Integer>;
    FTimes: TArray<string>;
    FTexts: TArray<string>;
    FUsers: TArray<string>;
    FCurrent: Integer;
    procedure EmbeddedResize(Sender: TObject);
    procedure FillGrid;
    procedure ReadNotes(const AJson: string);
    procedure Reload(ASelectID: Integer);
    procedure SelectNote(AIndex: Integer);
    procedure ShowInfo(const AText: string);
    procedure SizeColumns;
    procedure UpdateButtons;
  public
    const
      C_OWNER_HOTEL    = 1;   // NotesType 101 (Hotel Notes)
      C_OWNER_OPERATOR = 2;   // NotesType 201 (Operator Notes)
    /// Sahibin notlarını okur (JSON). Arka plan thread'inden çağrılabilir; AOwnerID <= 0 ise boş döner.
    class function FetchJson(AOwnerKind: Integer; AOwnerID: Integer): string; static;
    /// Notlar sayfasını AParent'a gömer. Dönen form AParent'a aittir, ayrıca serbest bırakılmaz.
    class function CreateEmbedded(AParent: TWinControl; AOwnerKind: Integer;
      AFormID: Integer): TfrmRecordNotes; static;
    /// Sayfayı sahibin notlarıyla doldurur (FetchJson'ın sonucu). AOwnerID <= 0: yeni kayıt, sayfa kapalı.
    procedure LoadNotes(AOwnerID: Integer; const AJson: string);
    destructor Destroy; override;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows,
  System.JSON,
  System.Math,
  System.DateUtils,
  System.Generics.Collections,
  Vcl.Graphics,
  uAppContext,
  uAppTheme,
  uJsonHelper,
  uLocalizer,
  uNavPane,
  uUserGrants,
  fMessage;

const
  C_ENTITY_NAME       = 'recordnotes';   // sunucudaki ad (Sql\048)
  C_FIELD_LANGUAGE    = 'Language';
  C_FIELD_ITEMS       = 'items';
  C_FIELD_OWNER_KIND  = 'OwnerKind';
  C_FIELD_OWNER_ID    = 'OwnerID';
  C_FIELD_NOTES_TYPE  = 'NotesType';
  C_FIELD_NOTES_ID    = 'NotesID';
  C_FIELD_NOTES_TIME  = 'NotesTime';
  C_FIELD_NOTES       = 'Notes';
  C_FIELD_USER        = 'CreatedByName';
  C_TYPE_OF_OWNER     = 100;             // NotesType = sahip türü x 100 + 1 (101 otel, 201 operatör)
  C_TIME_FORMAT       = 'dd.mm.yyyy hh:nn';
  C_NO_NOTE           = -1;

  C_MESSAGE_CONFIRM_DELETE = 20882;      // silme onayı (fBaseEdit ile aynı)
  C_CONFIRM_FOCUS_NO       = 2;

  // Tablo: tarih, not (ilk satır), yazan.
  C_COL_TIME   = 0;
  C_COL_NOTE   = 1;
  C_COL_USER   = 2;
  C_COL_COUNT  = 3;
  C_COLUMN_CAPTIONS: array[C_COL_TIME..C_COL_USER] of Integer = (10741, 12658, 10344);
  C_COLUMN_TEXTS: array[C_COL_TIME..C_COL_USER] of string = ('Date', 'Note', 'User');
  C_TIME_WIDTH = 130;   // 96 dpi
  C_USER_WIDTH = 150;
  C_FIXED_ROWS = 1;
  C_TEXT_PAD   = 6;
  C_BASE_PPI   = 96;

{ TfrmRecordNotes }

class function TfrmRecordNotes.FetchJson(AOwnerKind: Integer; AOwnerID: Integer): string;
var
  LFilter: TJSONObject;
begin
  Result := '';
  if AOwnerID <= 0 then
    Exit;
  LFilter := TJSONObject.Create;
  try
    LFilter.AddPair(C_FIELD_LANGUAGE, TLocalizer.Language);
    LFilter.AddPair(C_FIELD_OWNER_KIND, TJSONNumber.Create(AOwnerKind));
    LFilter.AddPair(C_FIELD_OWNER_ID, TJSONNumber.Create(AOwnerID));
    Result := TAppContext.Client.EntityList(C_ENTITY_NAME, LFilter.ToJSON);
  finally
    LFilter.Free;
  end;
end;

class function TfrmRecordNotes.CreateEmbedded(AParent: TWinControl; AOwnerKind: Integer;
  AFormID: Integer): TfrmRecordNotes;
begin
  Result := TfrmRecordNotes.Create(AParent);
  try
    Result.BorderStyle := bsNone;
    Result.Parent      := AParent;
    Result.Align       := alClient;
    Result.FOwnerKind  := AOwnerKind;
    Result.FFormID     := AFormID;
    Result.FCurrent    := C_NO_NOTE;
    Result.OnResize    := Result.EmbeddedResize;
    TAppTheme.ApplyTo(Result);
    TLocalizer.Apply(Result);
    Result.lblInfo.Font.Color := C_NAV_COLOR_SUBTLE;
    Result.Visible := True;
  except
    Result.Free;
    raise;
  end;
end;

// Kapanış: tablo yok edilirken olaylar tetiklenmesin (HV-Gelistirme-Kurallari: gömülü formların kapanışı).
destructor TfrmRecordNotes.Destroy;
begin
  OnResize := nil;
  if grdNotes <> nil then
  begin
    grdNotes.OnDrawCell   := nil;
    grdNotes.OnSelectCell := nil;
  end;
  inherited;
end;

procedure TfrmRecordNotes.LoadNotes(AOwnerID: Integer; const AJson: string);
begin
  FOwnerID := AOwnerID;
  ReadNotes(AJson);
  FillGrid;
  if FOwnerID <= 0 then
    ShowInfo(TLocalizer.Text('RecordNotes.SaveFirst', 'Notes can be added after the record is saved.'))
  else
    ShowInfo('');
  SelectNote(IfThen(Length(FIDs) > 0, 0, C_NO_NOTE));
end;

// Not listesini ({"items":[{...}, ...]}) dizilere açar.
procedure TfrmRecordNotes.ReadNotes(const AJson: string);
var
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LRoot: TJSONValue;
  LTime: TDateTime;
begin
  FIDs   := nil;
  FTimes := nil;
  FTexts := nil;
  FUsers := nil;
  LRoot := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LRoot is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LRoot), C_FIELD_ITEMS);
    if LItems is TJSONArray then
    begin
      SetLength(FIDs, TJSONArray(LItems).Count);
      SetLength(FTimes, TJSONArray(LItems).Count);
      SetLength(FTexts, TJSONArray(LItems).Count);
      SetLength(FUsers, TJSONArray(LItems).Count);
      LCount := 0;
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          FIDs[LCount]   := TJsonHelper.Int(LItem, C_FIELD_NOTES_ID);
          FTimes[LCount] := TJsonHelper.Str(LItem, C_FIELD_NOTES_TIME);
          // Sunucu tarihi ISO 8601 metni olarak verir; çözülemezse olduğu gibi gösterilir.
          if TryISO8601ToDate(FTimes[LCount], LTime, False) then
            FTimes[LCount] := FormatDateTime(C_TIME_FORMAT, LTime);
          FTexts[LCount] := TJsonHelper.Str(LItem, C_FIELD_NOTES);
          FUsers[LCount] := TJsonHelper.Str(LItem, C_FIELD_USER);
          Inc(LCount);
        end;
      end;
      SetLength(FIDs, LCount);
      SetLength(FTimes, LCount);
      SetLength(FTexts, LCount);
      SetLength(FUsers, LCount);
    end;
  finally
    LRoot.Free;
  end;
end;

// Notlar yeniden okunur (kayıttan sonra) ve ASelectID'li not seçilir (yoksa ilki).
procedure TfrmRecordNotes.Reload(ASelectID: Integer);
var
  LIndex: Integer;
  LSelect: Integer;
begin
  ReadNotes(FetchJson(FOwnerKind, FOwnerID));
  FillGrid;
  LSelect := IfThen(Length(FIDs) > 0, 0, C_NO_NOTE);
  for LIndex := 0 to High(FIDs) do
  begin
    if FIDs[LIndex] = ASelectID then
      LSelect := LIndex;
  end;
  SelectNote(LSelect);
end;

procedure TfrmRecordNotes.SizeColumns;
begin
  grdNotes.ColCount := C_COL_COUNT;
  grdNotes.ColWidths[C_COL_TIME] := MulDiv(C_TIME_WIDTH, CurrentPPI, C_BASE_PPI);
  grdNotes.ColWidths[C_COL_USER] := MulDiv(C_USER_WIDTH, CurrentPPI, C_BASE_PPI);
  grdNotes.ColWidths[C_COL_NOTE] := Max(grdNotes.DefaultColWidth, grdNotes.ClientWidth -
    GetSystemMetrics(SM_CXVSCROLL) - grdNotes.ColWidths[C_COL_TIME] - grdNotes.ColWidths[C_COL_USER]);
end;

// Not sütunu sayfanın genişliğine uyar.
procedure TfrmRecordNotes.EmbeddedResize(Sender: TObject);
begin
  SizeColumns;
end;

procedure TfrmRecordNotes.FillGrid;
begin
  SizeColumns;
  grdNotes.RowCount := Max(C_FIXED_ROWS + 1, Length(FIDs) + C_FIXED_ROWS);
  grdNotes.Invalidate;
end;

// AIndex: notun sırası; C_NO_NOTE yeni not (metin kutusu boşalır).
procedure TfrmRecordNotes.SelectNote(AIndex: Integer);
begin
  FCurrent := AIndex;
  if (FCurrent >= 0) and (FCurrent <= High(FIDs)) then
  begin
    grdNotes.OnSelectCell := nil;
    try
      grdNotes.Row := FCurrent + C_FIXED_ROWS;
    finally
      grdNotes.OnSelectCell := grdNotesSelectCell;
    end;
    txtNote.Text := FTexts[FCurrent];
  end
  else
  begin
    FCurrent := C_NO_NOTE;
    txtNote.Text := '';
  end;
  grdNotes.Invalidate;
  UpdateButtons;
end;

// Yeni not Create, seçili notun değişmesi Update, silinmesi Delete yetkisi ister.
procedure TfrmRecordNotes.UpdateButtons;
var
  LCanSave: Boolean;
  LHasOwner: Boolean;
begin
  LHasOwner := FOwnerID > 0;
  LCanSave  := LHasOwner and
    (((FCurrent = C_NO_NOTE) and TUserGrants.Can(FFormID, gaCreate)) or
     ((FCurrent <> C_NO_NOTE) and TUserGrants.Can(FFormID, gaUpdate)));
  txtNote.ReadOnly  := not LCanSave;
  btnSave.Enabled   := LCanSave;
  btnNew.Enabled    := LHasOwner and TUserGrants.Can(FFormID, gaCreate);
  btnDelete.Enabled := LHasOwner and (FCurrent <> C_NO_NOTE) and TUserGrants.Can(FFormID, gaDelete);
end;

procedure TfrmRecordNotes.ShowInfo(const AText: string);
begin
  lblInfo.Caption := AText;
end;

procedure TfrmRecordNotes.btnNewClick(Sender: TObject);
begin
  SelectNote(C_NO_NOTE);
  if txtNote.CanFocus then
    txtNote.SetFocus;
end;

// Yeni not CREATE (sahip ve tür ile), seçili not UPDATE (yalnızca metin) gönderir.
procedure TfrmRecordNotes.btnSaveClick(Sender: TObject);
var
  LData: TJSONObject;
  LID: Integer;
begin
  if Trim(txtNote.Text) = '' then
  begin
    ShowInfo(TLocalizer.Text('RecordNotes.Empty', 'The note text is required.'));
    Exit;
  end;
  LID := 0;
  if FCurrent <> C_NO_NOTE then
    LID := FIDs[FCurrent];
  LData := TJSONObject.Create;
  try
    if LID = 0 then
    begin
      LData.AddPair(C_FIELD_NOTES_TYPE, TJSONNumber.Create(FOwnerKind * C_TYPE_OF_OWNER + 1));
      LData.AddPair(C_FIELD_OWNER_ID, TJSONNumber.Create(FOwnerID));
    end;
    LData.AddPair(C_FIELD_NOTES, Trim(txtNote.Text));
    try
      LID := TAppContext.Client.EntitySave(C_ENTITY_NAME, LID, LData.ToJSON);
      Reload(LID);
      ShowInfo(TLocalizer.Text('Common.Saved', 'Saved.'));
    except
      on E: Exception do
        ShowInfo(E.Message);
    end;
  finally
    LData.Free;
  end;
end;

procedure TfrmRecordNotes.btnDeleteClick(Sender: TObject);
begin
  if FCurrent = C_NO_NOTE then
    Exit;
  if not TfrmMessage.Confirm(C_MESSAGE_CONFIRM_DELETE, C_CONFIRM_FOCUS_NO,
    TLocalizer.Message(C_MESSAGE_CONFIRM_DELETE, 'Delete this record?')) then
    Exit;
  try
    TAppContext.Client.EntityDelete(C_ENTITY_NAME, FIDs[FCurrent]);
    Reload(0);
    ShowInfo('');
  except
    on E: Exception do
      ShowInfo(E.Message);
  end;
end;

procedure TfrmRecordNotes.grdNotesSelectCell(Sender: TObject; ACol, ARow: LongInt; var CanSelect: Boolean);
begin
  if (ARow - C_FIXED_ROWS >= 0) and (ARow - C_FIXED_ROWS <= High(FIDs)) then
    SelectNote(ARow - C_FIXED_ROWS);
end;

procedure TfrmRecordNotes.grdNotesDrawCell(Sender: TObject; ACol, ARow: LongInt; ARect: TRect;
  AState: TGridDrawState);
var
  LBreak: Integer;
  LIndex: Integer;
  LText: string;
  LTextRect: TRect;
begin
  LIndex := ARow - C_FIXED_ROWS;
  grdNotes.Canvas.Brush.Style := bsSolid;
  if ARow < C_FIXED_ROWS then
    grdNotes.Canvas.Brush.Color := C_NAV_COLOR_PANE
  else if (LIndex = FCurrent) and (FCurrent <> C_NO_NOTE) then
    grdNotes.Canvas.Brush.Color := C_NAV_COLOR_SELECTED
  else
    grdNotes.Canvas.Brush.Color := C_NAV_COLOR_CARD;
  grdNotes.Canvas.FillRect(ARect);
  // DefaultDrawing kapalıyken tuval tablonun yazı tipini kendiliğinden almaz.
  grdNotes.Canvas.Font.Assign(grdNotes.Font);
  grdNotes.Canvas.Font.Color := C_NAV_COLOR_TEXT;
  LText := '';
  if ARow < C_FIXED_ROWS then
  begin
    if ACol < C_COL_COUNT then
      LText := TLocalizer.Caption(C_COLUMN_CAPTIONS[ACol], C_COLUMN_TEXTS[ACol]);
  end
  else if (LIndex >= 0) and (LIndex <= High(FIDs)) then
  begin
    case ACol of
      C_COL_TIME:
        LText := FTimes[LIndex];
      C_COL_NOTE:
        begin
          // Tabloda notun ilk satırı görünür; tamamı alttaki kutudadır.
          LText  := FTexts[LIndex];
          LBreak := LText.IndexOfAny([#13, #10]);
          if LBreak >= 0 then
            LText := LText.Substring(0, LBreak);
        end;
      C_COL_USER:
        LText := FUsers[LIndex];
    end;
  end;
  if LText <> '' then
  begin
    LTextRect := ARect;
    LTextRect.Inflate(-MulDiv(C_TEXT_PAD, CurrentPPI, C_BASE_PPI), 0);
    grdNotes.Canvas.Brush.Style := bsClear;
    DrawText(grdNotes.Canvas.Handle, PChar(LText), Length(LText), LTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  end;
end;

end.
