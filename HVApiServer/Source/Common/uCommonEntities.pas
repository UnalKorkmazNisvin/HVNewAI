unit uCommonEntities;

interface

uses
  uEntityRepository;

type
  /// [common] şemasındaki tabloların (şirket, operatör, otel, oda ...) genel "entities" uçlarına kaydı.
  /// Bu tablolar da tanım tablolarıyla aynı genel servisle yönetilir (EntityService, TEntityRepository):
  /// tabloya özel servis ya da SQL metni yoktur; yordamın parametreleri veritabanından okunur.
  /// Yeni bir tablo = Sql klasöründe Get<X>List / Get<X>Item / Crud<X> yordamları + C_ENTITIES listesine
  /// bir satır. Genel kalıba sığmayan işlemler (ör. eşleştirme matrisi, toplu pax üretimi) için bu
  /// klasöre ayrı servis unit'leri eklenir.
  /// Yetki ve iş kuralları yordamların içindedir ([system].[RequireGrant], [system].[RaiseError]).
  TCommonEntities = class
  public
    /// Ad büyük/küçük harfe bakılmadan aranır; tablo bu listede yoksa False döner.
    class function TryFind(const AName: string; out AInfo: TEntityInfo): Boolean; static;
    /// Listedeki tüm tablolar (metadata ucu: GET v1/meta/entities).
    class function All: TArray<TEntityInfo>; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_SCHEMA = 'common';

  C_ENTITIES: array[0..18] of TEntityInfo = (
    // Şirket / cari kartları (Sql\011_common_company.sql). Liste ve tek kayıt Read yetkisi ister.
    (Name: 'company'; Schema: C_SCHEMA; ListProc: 'GetCompanyList'; ItemProc: 'GetCompanyItem';
     CrudProc: 'CrudCompany'; KeyParam: 'CompanyID'),
    // İşyeri (kendi şirketlerimiz) kartları (Sql\013_common_compania.sql). Anahtar kolonu da CompanyID'dir.
    (Name: 'compania'; Schema: C_SCHEMA; ListProc: 'GetCompaniaList'; ItemProc: 'GetCompaniaItem';
     CrudProc: 'CrudCompania'; KeyParam: 'CompanyID'),
    // Tur operatörü kartları (Sql\014_common_operators.sql; üretilmiş script). Adlar çok dillidir.
    (Name: 'operators'; Schema: C_SCHEMA; ListProc: 'GetOperatorsList'; ItemProc: 'GetOperatorsItem';
     CrudProc: 'CrudOperators'; KeyParam: 'OperatorID'),
    // Otel ve otel grubu kartları (Sql\015_common_hotels.sql; üretilmiş script). Adlar çok dillidir.
    (Name: 'hotels'; Schema: C_SCHEMA; ListProc: 'GetHotelsList'; ItemProc: 'GetHotelsItem';
     CrudProc: 'CrudHotels'; KeyParam: 'HotelID'),
    // Tur ve diğer ürün kartları (Sql\016_common_excursions.sql; üretilmiş script). Adlar çok dillidir.
    (Name: 'excursions'; Schema: C_SCHEMA; ListProc: 'GetExcursionsList'; ItemProc: 'GetExcursionsItem';
     CrudProc: 'CrudExcursions'; KeyParam: 'ExcursionID'),
    // Otellerin oda tanımları (Sql\039_common_rooms.sql). Adlar çok dillidir; liste otele göre süzülür.
    (Name: 'rooms'; Schema: C_SCHEMA; ListProc: 'GetRoomsList'; ItemProc: 'GetRoomsItem';
     CrudProc: 'CrudRooms'; KeyParam: 'RoomID'),
    // Odaların kişi kombinasyonları (Sql\041_common_roompaxes.sql). Kombinasyonları oda kaydı üretir; uçtan
    // yalnızca liste (@RoomID süzgeci) okunur ve Aktif / Görünüm işaretleri güncellenir (tek kayıt ucu yok).
    (Name: 'roompaxes'; Schema: C_SCHEMA; ListProc: 'GetRoomPaxesList'; ItemProc: '';
     CrudProc: 'CrudRoomPaxes'; KeyParam: 'RoomPaxID'),
    // Kayda bağlı notlar (Sql\048_common_notes.sql; otel / operatör formlarındaki Notes sekmesi). Liste
    // OwnerKind + OwnerID süzgeciyle okunur; tek kayıt ucu yok. 'notes' workspace notlarıdır.
    (Name: 'recordnotes'; Schema: C_SCHEMA; ListProc: 'GetRecordNotesList'; ItemProc: '';
     CrudProc: 'CrudRecordNotes'; KeyParam: 'NotesID'),
    // Otel dosyaları (Sql\049, 081; otel formundaki Documents sekmesi). Entity uçları yalnızca meta veri taşır:
    // dosyanın kendisi HotelFileService ile akış olarak yüklenir (POST hotelfiles/upload) ve indirilir
    // (GET hotelfiles/{FileID}/content).
    (Name: 'hotelfiles'; Schema: C_SCHEMA; ListProc: 'GetHotelFilesList'; ItemProc: 'GetHotelFilesItem';
     CrudProc: 'CrudHotelFiles'; KeyParam: 'FileID'),
    // Otellerin operatörlerdeki kodları (Sql\043_common_mappshotel.sql). Liste otel x operatör matrisidir
    // (operatör satırları + eşleşmeleri JSON olan otel satırları); tek kayıt ucu yok, hücre CREATE / UPDATE /
    // DELETE ile yazılır.
    (Name: 'mappshotel'; Schema: C_SCHEMA; ListProc: 'GetMappsHotelMatrix'; ItemProc: '';
     CrudProc: 'CrudMappsHotel'; KeyParam: 'MappsID'),
    // Odaların operatörlerdeki kodları (Sql\044_common_mappsroom.sql). Liste seçilen otelin odaları x operatör
    // matrisidir (@HotelID, @SeasonID); otel seçilmemişken otel ve sezon seçenekleri de döner.
    (Name: 'mappsroom'; Schema: C_SCHEMA; ListProc: 'GetMappsRoomMatrix'; ItemProc: '';
     CrudProc: 'CrudMappsRoom'; KeyParam: 'MappsID'),
    // Pansiyon tiplerinin operatörlerdeki kodları (Sql\045_common_mappsboard.sql; Code Mappings).
    (Name: 'mappsboard'; Schema: C_SCHEMA; ListProc: 'GetMappsBoardMatrix'; ItemProc: '';
     CrudProc: 'CrudMappsBoard'; KeyParam: 'MappsID'),
    // Otel FactSheet'leri (Sql\091; form 10190). Olanak, oda ve dosya bağlantıları FactsheetID süzgeciyle okunur ve
    // yalnızca taslakta değişir. @View = 1 seçim listelerini verir. PDF'in kendisi hotelfiles uçlarındadır.
    (Name: 'hotelfactsheets'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetsList'; ItemProc: 'GetHotelFactsheetsItem';
     CrudProc: 'CrudHotelFactsheets'; KeyParam: 'FactsheetID'),
    (Name: 'hotelfactsheetitems'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetItemsList'; ItemProc: '';
     CrudProc: 'CrudHotelFactsheetItems'; KeyParam: 'FactsheetItemID'),
    (Name: 'hotelfactsheetrooms'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetRoomsList'; ItemProc: '';
     CrudProc: 'CrudHotelFactsheetRooms'; KeyParam: 'FactsheetRoomID'),
    (Name: 'hotelfactsheetfiles'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetFilesList'; ItemProc: '';
     CrudProc: 'CrudHotelFactsheetFiles'; KeyParam: 'FactsheetFileID'),
    // Yapay zekâ önerileri (Sql\092): okuma POST factsheets/{FactsheetID}/extract ile başlar; UPDATE seçilen
    // satırları ekler, DELETE öneriden vazgeçer. Satırlar yalnızca okunur.
    (Name: 'hotelfactsheetproposals'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetProposalsList'; ItemProc: '';
     CrudProc: 'CrudHotelFactsheetProposals'; KeyParam: 'ProposalID'),
    (Name: 'hotelfactsheetproposalrows'; Schema: C_SCHEMA; ListProc: 'GetHotelFactsheetProposalRowsList'; ItemProc: '';
     CrudProc: ''; KeyParam: ''),
    // EDF listesindeki oteller (form 10249; Sql\146). @View 1: EDF'ye aktarılan kontratı olan oteller; CREATE,
    // @HotelIDs otellerini listeye ekler.
    (Name: 'edfhotels'; Schema: C_SCHEMA; ListProc: 'GetEdfHotelsList'; ItemProc: '';
     CrudProc: 'CrudEdfHotels'; KeyParam: 'RecordID'));

class function TCommonEntities.TryFind(const AName: string; out AInfo: TEntityInfo): Boolean;
var
  LIndex: Integer;
begin
  Result := False;
  AInfo  := Default(TEntityInfo);
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
  begin
    if not Result and SameText(C_ENTITIES[LIndex].Name, Trim(AName)) then
    begin
      AInfo  := C_ENTITIES[LIndex];
      Result := True;
    end;
  end;
end;

class function TCommonEntities.All: TArray<TEntityInfo>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_ENTITIES));
  for LIndex := Low(C_ENTITIES) to High(C_ENTITIES) do
    Result[LIndex - Low(C_ENTITIES)] := C_ENTITIES[LIndex];
end;

end.
