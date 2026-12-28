unit uBookingSection;

interface

uses
  System.Classes,
  System.JSON,
  System.SysUtils,
  Vcl.Grids,
  uBookingDocument,
  uFieldPanel,
  uRecordGrid;

type
  TBookingFailed = procedure(const AText: string) of object;

  /// Giriş penceresinin bir listesi (odalar, misafirler, uçuşlar): üstte tablo, altta seçili satırın alanları.
  /// Alanlar satıra başka satıra geçerken ve TryCommit'te yazılır; yanlış yazılmış alan varken satır değişmez.
  TBookingSection = class(TComponent)
  strict private
    FEmptyListIsAll: Boolean;
    FFields: TFieldPanel;
    FGrid: TRecordGrid;
    FItems: TBookingItems;
    FOnCells: TFunc<TJSONObject, TArray<string>>;
    FOnFailed: TBookingFailed;
    FOnShow: TNotifyEvent;
    function CanLeave: Boolean;
    procedure GridSelect(Sender: TObject);
    procedure ShowCurrent;
    procedure ShowRows(ASelectID: Integer);
  public
    constructor CreateFor(AGrid: TDrawGrid; const ATitles: TArray<string>; const AWidths: TArray<Integer>;
      AFields: TFieldPanel);
    /// AItems'ın sahibi belgedir; ilk satır seçilir.
    procedure SetItems(AItems: TBookingItems);
    /// AItem listeye eklenir (sahibi liste olur) ve seçilir. Seçili satır yazılamıyorsa eklenmez ve AItem bırakılır.
    procedure Add(AItem: TJSONObject);
    procedure DeleteCurrent;
    /// Seçili satır; yoksa nil.
    function Current: TJSONObject;
    /// Tablonun metinlerini yeniler (ör. oda adları sonradan okununca).
    procedure RefreshCells;
    procedure SizeColumns;
    /// Değişmiş alanları satıra yazar.
    function TryCommit(out AMessage: string): Boolean;
    function IsDirty: Boolean;
    /// Boş misafir listesi "bütün misafirler" demektir (uçuşlar): alan yazılmaz.
    property EmptyListIsAll: Boolean read FEmptyListIsAll write FEmptyListIsAll;
    property OnCells: TFunc<TJSONObject, TArray<string>> read FOnCells write FOnCells;
    property OnFailed: TBookingFailed read FOnFailed write FOnFailed;
    /// Alanlar seçili satırla dolduruldu.
    property OnShow: TNotifyEvent read FOnShow write FOnShow;
  end;

const
  C_FIELD_GUEST_NOS = 'guestNos';

implementation

uses
  uJsonHelper,
  uLocalizer;

const
  C_NO_ID = 0;

constructor TBookingSection.CreateFor(AGrid: TDrawGrid; const ATitles: TArray<string>;
  const AWidths: TArray<Integer>; AFields: TFieldPanel);
begin
  inherited Create(AGrid.Owner);
  FFields        := AFields;
  FGrid          := TRecordGrid.CreateFor(AGrid, ATitles, AWidths, []);
  FGrid.OnLeave  := CanLeave;
  FGrid.OnSelect := GridSelect;
end;

procedure TBookingSection.SetItems(AItems: TBookingItems);
begin
  FItems := AItems;
  ShowRows(1);
  ShowCurrent;
end;

function TBookingSection.Current: TJSONObject;
begin
  Result := nil;
  if (FItems <> nil) and (FGrid.CurrentID > C_NO_ID) and (FGrid.CurrentID <= FItems.Count) then
    Result := FItems[FGrid.CurrentID - 1];
end;

procedure TBookingSection.ShowRows(ASelectID: Integer);
var
  LIndex: Integer;
  LRows: TArray<TRecordRow>;
begin
  SetLength(LRows, FItems.Count);
  for LIndex := 0 to FItems.Count - 1 do
    LRows[LIndex] := TRecordRow.Create(LIndex + 1, FOnCells(FItems[LIndex]));
  FGrid.SetRows(LRows, ASelectID);
end;

procedure TBookingSection.RefreshCells;
begin
  if FItems <> nil then
    ShowRows(FGrid.CurrentID);
end;

procedure TBookingSection.SizeColumns;
begin
  FGrid.SizeColumns;
end;

procedure TBookingSection.ShowCurrent;
var
  LItem: TJSONObject;
  LRow: TJSONObject;
begin
  LItem := Current;
  if LItem = nil then
    FFields.LoadRow(nil)
  else
  begin
    // Misafir numaraları kutuda metindir: [1,2] -> "1, 2".
    LRow := LItem.Clone as TJSONObject;
    try
      TBookingDocument.SetField(LRow, C_FIELD_GUEST_NOS,
        TJSONString.Create(TBookingDocument.NumberText(TJsonHelper.Find(LItem, C_FIELD_GUEST_NOS))));
      FFields.LoadRow(LRow);
    finally
      LRow.Free;
    end;
  end;
  FFields.Editable := LItem <> nil;
  if Assigned(FOnShow) then
    FOnShow(Self);
end;

function TBookingSection.IsDirty: Boolean;
begin
  Result := FFields.Dirty and (Current <> nil);
end;

function TBookingSection.TryCommit(out AMessage: string): Boolean;
var
  LBody: TJSONObject;
  LGuests: TJSONArray;
  LItem: TJSONObject;
  LPair: TJSONPair;
begin
  AMessage := '';
  LItem    := Current;
  if (LItem = nil) or not FFields.Dirty then
    Exit(True);
  if FFields.TryValidate(AMessage) then
  begin
    LBody := TJSONObject.Create;
    try
      FFields.WriteTo(LBody);
      LGuests := TBookingDocument.NumberList(TJsonHelper.Str(LBody, C_FIELD_GUEST_NOS));
      if LGuests = nil then
        AMessage := TLocalizer.Text('Bookings.GuestNosInvalid', 'Write the guest numbers like "1, 2".')
      else
      begin
        for LPair in LBody do
        begin
          if LPair.JsonString.Value <> C_FIELD_GUEST_NOS then
            TBookingDocument.SetField(LItem, LPair.JsonString.Value, LPair.JsonValue.Clone as TJSONValue);
        end;
        if (TJsonHelper.Find(LBody, C_FIELD_GUEST_NOS) = nil) or (FEmptyListIsAll and (LGuests.Count = 0)) then
          FreeAndNil(LGuests);
        // Misafir listesinin kendisinde bu alan yoktur; SetField nil'de alanı kaldırır.
        TBookingDocument.SetField(LItem, C_FIELD_GUEST_NOS, LGuests);
        FFields.LoadRow(nil);
        ShowRows(FGrid.CurrentID);
        ShowCurrent;
      end;
    finally
      LBody.Free;
    end;
  end;
  Result := AMessage = '';
end;

function TBookingSection.CanLeave: Boolean;
var
  LMessage: string;
begin
  Result := TryCommit(LMessage);
  if not Result and Assigned(FOnFailed) then
    FOnFailed(LMessage);
end;

procedure TBookingSection.GridSelect(Sender: TObject);
begin
  // TryCommit tabloyu yeniden doldurur ve odak eski satıra döner: yeni satıra getirilir.
  FGrid.SelectID(FGrid.CurrentID);
  ShowCurrent;
end;

procedure TBookingSection.Add(AItem: TJSONObject);
begin
  if CanLeave then
  begin
    FItems.Add(AItem);
    ShowRows(FItems.Count);
    ShowCurrent;
  end
  else
    AItem.Free;
end;

procedure TBookingSection.DeleteCurrent;
var
  LIndex: Integer;
begin
  if Current = nil then
    Exit;
  LIndex := FGrid.CurrentID - 1;
  FItems.Delete(LIndex);
  if LIndex >= FItems.Count then
    LIndex := FItems.Count - 1;
  ShowRows(LIndex + 1);
  ShowCurrent;
end;

end.
