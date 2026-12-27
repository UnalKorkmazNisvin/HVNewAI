unit uContractRows;

interface

uses
  System.JSON,
  uContractTexts,
  uFieldPanel,
  fContractRow;

type
  /// Kontrat satırlarının kayıt penceresi tanımları (fContractRow): hangi alanlar, hangi listeler. AItem düzenlenen
  /// satır (liste yordamının satırı), nil ise yeni satırdır; revizyonun yenisi fContractRevision ile açılır.
  /// Çağıran, dönen tanıma EntryOpen ile yeni satırın ParentID'sini ekler.
  TContractRows = class
  strict private
    class function BaseSetup(const AEntity: string; const AParentField: string; const AKeyField: string;
      const ATitle: string; AItem: TJSONObject): TContractRowSetup; static;
    class function Choices(const AChoices: TArray<TContractChoice>; const AKind: string): TArray<TFieldChoice>; static;
    class function DateFields: TArray<TContractRowField>; static;
    class function YesNo(const AName: string; const ACaption: string): TContractRowField; static;
  public
    class function Revision(const AChoices: TArray<TContractChoice>; AItem: TJSONObject): TContractRowSetup; static;
    class function Share(const AChoices: TArray<TContractChoice>; AItem: TJSONObject): TContractRowSetup; static;
    class function Cancellation(AItem: TJSONObject): TContractRowSetup; static;
    /// Kontrata eklenecek oda; ACards: otelin kontratta olmayan odaları (Sql\121). Var olan oda fContractRoom'dadır.
    class function Room(const ACards: TArray<TFieldChoice>): TContractRowSetup; static;
    /// Operatörün odadaki payı; AContractCode odanın kontrat kodudur.
    class function RoomShare(const AChoices: TArray<TContractChoice>; AItem: TJSONObject;
      const AContractCode: string): TContractRowSetup; static;
    /// AMainPeriods: fiyatı alınabilecek dönemler (aynı revizyonun kendi fiyatı olan dönemleri). AIsFirst:
    /// revizyonun ilk dönemi açılıyor; o, revizyonun bütün tarihlerini kaplar ve kendi fiyatı vardır.
    class function Period(const AChoices: TArray<TContractChoice>; const AMainPeriods: TArray<TFieldChoice>;
      AItem: TJSONObject; AIsFirst: Boolean): TContractRowSetup; static;
  end;

implementation

uses
  System.SysUtils,
  uJsonHelper,
  uLocalizer;

const
  C_CAP_NEW           = 10612;   // New (Yeni)
  C_CAP_YES           = 10002;   // Yes (Evet)
  C_CAP_NO            = 10003;   // No (Hayır)
  C_CAP_OPERATOR      = 10035;   // Tour Operator (Tur Operatörü)
  C_CAP_DATE_FROM     = 10747;   // Date From (Başlama Tarihi)
  C_CAP_DATE_TO       = 10748;   // Date To (Bitiş Tarihi)
  C_CAP_SALES_FROM    = 22320;   // Sales Start Date (Satış Başlama)
  C_CAP_SALES_TO      = 22321;   // Sales End Date (Satış Bitiş)
  C_CAP_SIGNED_DATE   = 22224;   // Signed Date (İmzalanma Tarihi)
  C_CAP_STATUS        = 10306;   // Status (Durum)
  C_CAP_HOTEL_STATUS  = 21930;   // Contract Hotel Status (Kontrat Otel Durumu)
  C_CAP_NOTES         = 10243;   // Notes (Notlar)
  C_CAP_REMARKS       = 22326;   // Contract Notes (Kontrat Notları)
  C_CAP_SHARING       = 14319;   // Sharing (Paylaşım)
  C_CAP_EXPORTABLE    = 12714;   // Exportable (Export Edilebilir)
  C_CAP_MIN_STAY      = 14207;   // Minimum Stay (Minimum Konaklama)
  C_CAP_RELEASE_DAYS  = 14382;   // Release Days (Opsiyon Günleri)
  C_CAP_PERIOD_CHANGE = 14311;   // Pricing on Season Change (Sezon Değişiminde Fiyatlandırma)
  C_CAP_NONE          = 15158;   // None (Yok)
  C_CAP_ROOM          = 10691;   // Room (Oda)
  C_CAP_ROOM_CODE     = 12085;   // Room Code (Oda Kodu)
  C_CAP_OPEN          = 12235;   // Open (Açık)
  C_CAP_ALLOTMENT     = 13934;   // Allotment (Kontenjan)
  C_CAP_SINGLE_USE    = 12086;   // Single Use (Single Kullanım)
  C_FIELD_CONTRACT    = 'ContractID';
  C_FIELD_REVISION    = 'RevisionID';
  C_WIDTH_DATE        = 120;
  C_WIDTH_NUMBER      = 130;
  C_WIDTH_CHOICE      = 200;
  C_MAX_NOTES         = 400;
  C_MAX_SHARE_REMARKS = 200;
  C_MAX_ROOM_CODE     = 20;

class function TContractRows.BaseSetup(const AEntity: string; const AParentField: string; const AKeyField: string;
  const ATitle: string; AItem: TJSONObject): TContractRowSetup;
begin
  Result             := Default(TContractRowSetup);
  Result.Entity      := AEntity;
  Result.ParentField := AParentField;
  Result.Values      := '{}';
  if AItem <> nil then
  begin
    Result.ID     := TJsonHelper.Int(AItem, AKeyField);
    Result.Values := AItem.ToJSON;
    Result.Title  := ATitle;
  end
  else
    Result.Title := ATitle + ' | ' + TLocalizer.Caption(C_CAP_NEW, 'New');
end;

class function TContractRows.Choices(const AChoices: TArray<TContractChoice>;
  const AKind: string): TArray<TFieldChoice>;
var
  LChoice: TContractChoice;
begin
  Result := nil;
  for LChoice in AChoices do
  begin
    if LChoice.Kind = AKind then
      Result := Result + [TFieldChoice.Create(LChoice.ID, LChoice.Name)];
  end;
end;

// Konaklama ve satış tarihleri.
class function TContractRows.DateFields: TArray<TContractRowField>;
begin
  Result := [
    TContractRowField.Create('DateFrom', TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate, C_WIDTH_DATE),
    TContractRowField.Create('DateTo', TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_DATE),
    TContractRowField.Create('SalesFrom', TLocalizer.Caption(C_CAP_SALES_FROM, 'Sales Start Date'), fkDate,
      C_WIDTH_DATE),
    TContractRowField.Create('SalesTo', TLocalizer.Caption(C_CAP_SALES_TO, 'Sales End Date'), fkDate, C_WIDTH_DATE)];
end;

class function TContractRows.YesNo(const AName: string; const ACaption: string): TContractRowField;
begin
  Result := TContractRowField.CreateChoice(AName, ACaption, C_WIDTH_NUMBER,
    [TFieldChoice.Create(1, TLocalizer.Caption(C_CAP_YES, 'Yes')),
    TFieldChoice.Create(0, TLocalizer.Caption(C_CAP_NO, 'No'))]);
end;

class function TContractRows.Revision(const AChoices: TArray<TContractChoice>;
  AItem: TJSONObject): TContractRowSetup;
begin
  Result := BaseSetup('contractrevisions', C_FIELD_CONTRACT, C_FIELD_REVISION,
    TLocalizer.Text('Contracts.Revision', 'Revision') + ' ' + TJsonHelper.Str(AItem, 'RevisionNo'), AItem);
  Result.Fields := DateFields + [
    TContractRowField.Create('Signed', TLocalizer.Caption(C_CAP_SIGNED_DATE, 'Signed Date'), fkDate, C_WIDTH_DATE),
    TContractRowField.CreateChoice('Status', TLocalizer.Caption(C_CAP_STATUS, 'Status'), C_WIDTH_CHOICE,
      Choices(AChoices, 'Status')),
    TContractRowField.CreateChoice('HotelStatus', TLocalizer.Caption(C_CAP_HOTEL_STATUS, 'Contract Hotel Status'),
      C_WIDTH_CHOICE, Choices(AChoices, 'HotelStatus')),
    TContractRowField.Create('Notes', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 640, C_MAX_NOTES)];
  Result.MemoField   := 'Remarks';
  Result.MemoCaption := TLocalizer.Caption(C_CAP_REMARKS, 'Contract Notes');
end;

// Paylaşımın operatörü sonradan değişmez.
class function TContractRows.Share(const AChoices: TArray<TContractChoice>; AItem: TJSONObject): TContractRowSetup;
var
  LTitle: string;
begin
  LTitle := TLocalizer.Caption(C_CAP_SHARING, 'Sharing');
  if AItem <> nil then
    LTitle := LTitle + ' | ' + TJsonHelper.Str(AItem, 'OperatorName');
  Result := BaseSetup('contractshares', C_FIELD_CONTRACT, 'ShareID', LTitle, AItem);
  if AItem = nil then
  begin
    // Yordamın varsayılanları (Sql\093)
    Result.Values := '{"SharingID":14319,"IsExporting":1}';
    Result.Fields := [TContractRowField.CreateChoice('OperatorID',
      TLocalizer.Caption(C_CAP_OPERATOR, 'Tour Operator'), 260, Choices(AChoices, 'Operator'))];
  end;
  Result.Fields := Result.Fields + [
    TContractRowField.CreateChoice('SharingID', TLocalizer.Caption(C_CAP_SHARING, 'Sharing'), C_WIDTH_CHOICE,
      Choices(AChoices, 'Sharing')),
    YesNo('IsExporting', TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable'))] + DateFields +
    [TContractRowField.Create('Remarks', TLocalizer.Caption(C_CAP_NOTES, 'Notes'), fkText, 640, C_MAX_SHARE_REMARKS)];
end;

class function TContractRows.Cancellation(AItem: TJSONObject): TContractRowSetup;
begin
  Result := BaseSetup('contractcancellations', C_FIELD_CONTRACT, 'CancellationID',
    TLocalizer.Text('Contracts.CancellationTerms', 'Cancellation Terms'), AItem);
  Result.Fields := [
    TContractRowField.Create('DaysBefore', TLocalizer.Text('Contracts.DaysBefore', 'Days Before Arrival'), fkInteger,
      180),
    TContractRowField.Create('Nights', TLocalizer.Text('Contracts.PenaltyNights', 'Penalty Nights'), fkInteger, 180)];
end;

// Yeni oda, kartındaki kapasiteyle kontratın bütün revizyonlarına eklenir.
class function TContractRows.Room(const ACards: TArray<TFieldChoice>): TContractRowSetup;
begin
  Result := BaseSetup('contractrooms', C_FIELD_CONTRACT, 'ContractRoomID', TLocalizer.Caption(C_CAP_ROOM, 'Room'),
    nil);
  Result.Fields := [TContractRowField.CreateChoice('RoomID', TLocalizer.Caption(C_CAP_ROOM, 'Room'), 560, ACards)];
end;

// Kendi kodu olmayan pay listede odanın kontrat koduyla gelir. O kod kutuya yazılmaz: kaydedilirse oda kodu
// sonradan değişince pay eski kodda kalırdı.
class function TContractRows.RoomShare(const AChoices: TArray<TContractChoice>; AItem: TJSONObject;
  const AContractCode: string): TContractRowSetup;
var
  LChoice: TFieldChoice;
  LPools: TArray<TFieldChoice>;
  LValues: TJSONObject;
begin
  LPools := [TFieldChoice.Create(0, TLocalizer.Caption(C_CAP_NONE, 'None'))];
  for LChoice in Choices(AChoices, 'Operator') do
  begin
    if LChoice.ID <> TJsonHelper.Int(AItem, 'OperatorID') then
      LPools := LPools + [LChoice];
  end;
  Result := BaseSetup('contractroomshares', '', 'RoomShareID',
    AContractCode + ' | ' + TJsonHelper.Str(AItem, 'OperatorName'), AItem);
  if SameText(TJsonHelper.Str(AItem, 'RoomCode'), AContractCode) then
  begin
    LValues := TJSONObject(AItem.Clone);
    try
      LValues.RemovePair('RoomCode').Free;
      Result.Values := LValues.ToJSON;
    finally
      LValues.Free;
    end;
  end;
  Result.Fields := [
    TContractRowField.Create('RoomCode', TLocalizer.Caption(C_CAP_ROOM_CODE, 'Room Code'), fkText, C_WIDTH_NUMBER,
      C_MAX_ROOM_CODE),
    YesNo('IsOpen', TLocalizer.Caption(C_CAP_OPEN, 'Open')),
    YesNo('IsExporting', TLocalizer.Caption(C_CAP_EXPORTABLE, 'Exportable')),
    TContractRowField.Create('Allotment', TLocalizer.Caption(C_CAP_ALLOTMENT, 'Allotment'), fkInteger,
      C_WIDTH_NUMBER),
    TContractRowField.Create('Guaranteed', TLocalizer.Text('Contracts.Guaranteed', 'Guaranteed'), fkInteger,
      C_WIDTH_NUMBER),
    TContractRowField.Create('SingleUse', TLocalizer.Caption(C_CAP_SINGLE_USE, 'Single Use'), fkInteger,
      C_WIDTH_NUMBER),
    TContractRowField.CreateChoice('PoolOperatorID', TLocalizer.Text('Contracts.AllotmentPool', 'Allotment Pool'),
      260, LPools)];
end;

// Yeni dönem, başladığı günü kapsayan dönemi böler; boş bırakılan değerler o dönemden gelir.
class function TContractRows.Period(const AChoices: TArray<TContractChoice>;
  const AMainPeriods: TArray<TFieldChoice>; AItem: TJSONObject; AIsFirst: Boolean): TContractRowSetup;
var
  LMains: TArray<TFieldChoice>;
  LTitle: string;
begin
  LMains := [TFieldChoice.Create(0, TLocalizer.Text('Contracts.OwnPrices', 'Own Prices'))];
  LMains := LMains + AMainPeriods;
  LTitle := TLocalizer.Text('Contracts.Period', 'Period');
  if AItem <> nil then
    LTitle := LTitle + ' ' + TJsonHelper.Str(AItem, 'Code');
  Result := BaseSetup('contractperiods', C_FIELD_REVISION, 'PeriodID', LTitle, AItem);
  if not AIsFirst then
    Result.Fields := [TContractRowField.Create('DateFrom', TLocalizer.Caption(C_CAP_DATE_FROM, 'Date From'), fkDate,
      C_WIDTH_DATE)];
  if AItem <> nil then
    Result.Fields := Result.Fields + [TContractRowField.Create('DateTo',
      TLocalizer.Caption(C_CAP_DATE_TO, 'Date To'), fkDate, C_WIDTH_DATE)];
  Result.Fields := Result.Fields + [
    TContractRowField.Create('MinStay', TLocalizer.Caption(C_CAP_MIN_STAY, 'Minimum Stay'), fkInteger,
      C_WIDTH_NUMBER),
    TContractRowField.Create('ReleaseDays', TLocalizer.Caption(C_CAP_RELEASE_DAYS, 'Release Days'), fkInteger,
      C_WIDTH_NUMBER),
    TContractRowField.CreateChoice('ChangeID', TLocalizer.Caption(C_CAP_PERIOD_CHANGE, 'Pricing on Season Change'),
      260, Choices(AChoices, 'PeriodChange'))];
  if not AIsFirst then
    Result.Fields := Result.Fields + [TContractRowField.CreateChoice('MainPeriodID',
      TLocalizer.Text('Contracts.PricesOf', 'Prices Taken From'), 260, LMains)];
end;

end.
