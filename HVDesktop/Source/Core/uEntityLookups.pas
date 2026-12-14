unit uEntityLookups;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  uApiClient,
  uEntityDefs;

type
  /// Bir giriş formundaki numara alanının hangi tanımdan seçileceği (arama ve seçme bağlantısı).
  /// Örnek: geographics / UpperID / 1113 (Cities) -> geographics 1112 (Countries).
  TEntityLookup = record
    /// Alanın bulunduğu tablo (entities uçlarındaki ad) ve alan adı (formdaki denetim: lkp<Field>).
    Entity: string;
    Field: string;
    /// Kaydın türü; 0 = tablonun her türünde geçerli.
    RecordType: Integer;
    /// Seçimin yapılacağı tablo ve tür (0 = tablonun tüm kayıtları).
    TargetEntity: string;
    TargetType: Integer;
    /// Boş değilse yalnızca satırdaki bu alanın değeri FilterValue olan kayıtlar listelenir.
    FilterField: string;
    FilterValue: Integer;
    /// Boş değilse seçim bir tablodan değil seçim listelerinden (TLabelSets) yapılır: virgülle ayrılmış set
    /// adları (ör. 'UserRights,UserLevels'); alanın değeri seçilen öğenin CaptionID'sidir. TargetEntity boştur.
    LabelSets: string;
  end;

  /// Seçme listesindeki bir kayıt.
  TEntityLookupRow = record
    ID: Integer;
    IconID: Integer;
    /// Kaydın kodu (listede adı Code ile biten ilk sütun; yoksa boş).
    Code: string;
    /// Kullanıcının dilindeki ad (yoksa İngilizce); giriş formunda numaranın yanında gösterilir.
    Name: string;
    /// Seçme formunun sütunları (TEntityLookups.Columns sırasıyla).
    Cells: TArray<string>;
    /// True: kayıt pasiftir (Status <> 1). Pasif kayıtlar seçim için açılan listelerde gösterilmez; önbellekte
    /// durmalarının nedeni, bir kayıtta daha önce seçilmiş pasif kaydın adının yine de yazılabilmesidir.
    Passive: Boolean;
  end;

  /// Arama ve seçme bağlantıları ile okunan listelerin önbelleği. Yeni bir bağlantı için Register
  /// içine bir satır eklenir; giriş formunda alanın denetimi lkp<Alan> adlı bir TButtonedEdit olmalıdır.
  /// Listeler ilk kullanımda sunucudan okunur ve oturum boyunca bellekte kalır; ilgili tabloya kayıt
  /// yazılınca (Invalidate) ya da dil / kullanıcı değişince (Clear) yeniden okunur.
  /// Önbellek kilitlidir: Load ve Ensure arka plan thread'inden çağrılabilir.
  TEntityLookups = class
  strict private
    class var FCache: TDictionary<string, TArray<TEntityLookupRow>>;
    class var FItems: TArray<TEntityLookup>;
    class var FLock: TObject;
    class procedure Add(const AEntity: string; const AField: string; ARecordType: Integer;
      const ATargetEntity: string; ATargetType: Integer; const AFilterField: string = '';
      AFilterValue: Integer = 0); static;
    class procedure AddLabelSet(const AEntity: string; const AField: string; ARecordType: Integer;
      const ASetNames: string); static;
    /// Seçme formunun sütunları. ATitles False ise başlıklar çevrilmez: arka plan thread'inde (ParseRows)
    /// yalnızca alan adları gerekir ve TLocalizer'ın sözlüğüne oradan dokunulmaz.
    class function BuildColumns(const ALookup: TEntityLookup; ATitles: Boolean): TArray<TEntityColumn>; static;
    class function CacheKey(const ALookup: TEntityLookup): string; static;
    class function LocalRows(const ALookup: TEntityLookup): TArray<TEntityLookupRow>; static;
    class function FilterJson(const ADef: TEntityDef): string; static;
    class function ParseRows(const ADef: TEntityDef; const ALookup: TEntityLookup;
      const AJson: string): TArray<TEntityLookupRow>; static;
    class procedure Register; static;
  public
    class constructor Create;
    class destructor Destroy;
    /// AEntity tablosunun AField alanı, ARecordType türündeki kayıtta bir tanıma bağlıysa True döner.
    class function TryFind(const AEntity: string; const AField: string; ARecordType: Integer;
      out ALookup: TEntityLookup): Boolean; static;
    /// AEntity tablosunun ARecordType türündeki kayıtları için geçerli bütün bağlantılar.
    class function ForEntity(const AEntity: string; ARecordType: Integer): TArray<TEntityLookup>; static;
    /// Bütün bağlantılar; veritabanındaki ekran tanımlarıyla ([system].[ScreenLookups]) karşılaştırma testi için.
    class function All: TArray<TEntityLookup>; static;
    /// True: liste sunucudan okunmaz, bellekteki seçim listelerinden (TLabelSets) kurulur. Böyle bağlantılarda
    /// TryRows ve TryRow yalnızca ana thread'den çağrılır; Ensure bir şey yapmaz, Load çağrılmaz.
    class function IsLocal(const ALookup: TEntityLookup): Boolean; static;
    /// Seçme formunun sütunları: numara, kod ve adlar (tablonun liste sütunlarından).
    class function Columns(const ALookup: TEntityLookup): TArray<TEntityColumn>; static;
    /// Listeyi sunucudan okur ve önbelleğe yazar.
    class function Load(AClient: THVApiClient; const ALookup: TEntityLookup): TArray<TEntityLookupRow>; static;
    /// Liste önbellekte yoksa okur.
    class procedure Ensure(AClient: THVApiClient; const ALookup: TEntityLookup); static;
    class function TryRows(const ALookup: TEntityLookup; out ARows: TArray<TEntityLookupRow>): Boolean; static;
    /// Kaydın satırı (ad, ikon); liste önbellekte değilse ya da kayıt listede yoksa False.
    class function TryRow(const ALookup: TEntityLookup; AID: Integer; out ARow: TEntityLookupRow): Boolean; static;
    /// AEntity tablosundan okunan listeleri önbellekten atar (tabloya kayıt yazıldı).
    class procedure Invalidate(const AEntity: string); static;
    class procedure Clear; static;
  end;

implementation

uses
  System.JSON,
  uJsonHelper,
  uLabelSets,
  uLocalizer;

const
  C_ENTITY_SYSTEM      = 'system';
  C_ENTITY_COMMONS     = 'commons';
  C_ENTITY_GEOGRAPHICS = 'geographics';
  C_ENTITY_FINANCIALS  = 'financials';
  C_ENTITY_USERS       = 'users';
  C_ENTITY_COMPANY     = 'company';
  C_ENTITY_COMPANIA    = 'compania';
  C_ENTITY_OPERATORS   = 'operators';
  C_ENTITY_HOTELS      = 'hotels';
  C_ENTITY_EXCURSIONS  = 'excursions';
  C_ENTITY_ROOMS       = 'rooms';
  C_ENTITY_CONTACTS    = 'contacts';
  C_ENTITY_TASKS       = 'tasks';
  C_ENTITY_EVENTS      = 'events';
  C_ENTITY_NOTES       = 'notes';
  C_ENTITY_PERSONS     = 'persons';
  C_ENTITY_OPERATIONS  = 'operations';
  C_ENTITY_VEHICLES    = 'vehicles';
  C_ENTITY_REGIONS     = 'regions';
  C_ENTITY_FLIGHTS         = 'flights';
  C_ENTITY_PARAMETERS      = 'parameters';
  C_ENTITY_SUBREGIONS      = 'subregions';
  C_ENTITY_AIRPORTREGIONS  = 'airportregions';
  C_ENTITY_ROUTEREGIONS    = 'routeregions';
  C_ENTITY_ROUTESUBREGIONS = 'routesubregions';
  C_ENTITY_ROUTEHOTELS     = 'routehotels';
  C_ENTITY_DEFAULTS        = 'defaults';
  C_COMPANY_TRANSFER   = 5;   // Company.Category: transfer şirketleri
  C_PERSONS_DRIVERS    = 3;   // Persons: Drivers ekranı (View)
  C_COMPANY_AIRLINE    = 6;   // Company.Category: havayolları
  C_COMPANY_EXCURSION  = 7;   // Company.Category: tur şirketleri
  // ProductTypes setinden ürün tipleri (Excursions.CategoryID)
  C_PRODUCT_TOURS          = 10402;
  C_PRODUCT_RESTAURANT     = 10403;
  C_PRODUCT_VISITING_PLACE = 10404;
  C_PRODUCT_GENERAL        = 10409;   // General - Other
  C_FIELD_CATEGORY     = 'Category';
  C_CATEGORY_HOTEL       = 1;   // Hotels.Category: 1 otel, 2 otel grubu
  C_CATEGORY_HOTEL_GROUP = 2;

  C_FIELD_ITEMS     = 'items';
  C_FIELD_LANGUAGE  = 'Language';
  C_FIELD_NAME_EN   = 'NameEN';
  C_FIELD_NAME_USER = 'NameUser';
  C_FIELD_ICON_ID   = 'IconID';
  C_FIELD_LEVEL     = 'Level';
  C_FIELD_STATUS    = 'Status';
  C_STATUS_ACTIVE   = 1;
  C_FIELD_CODE_SUFFIX = 'Code';   // GeographicCode, CommonCode, FinancialCode, Code
  C_LANGUAGE_EN     = 'EN';
  C_KEY_SEPARATOR   = '|';
  C_SET_SEPARATOR   = ',';
  // Seçim listesi bağlantısında seçme formunun sütunları
  C_LOCAL_COL_ID    = 0;
  C_LOCAL_COL_NAME  = 1;
  C_LOCAL_COL_USER  = 2;
  C_LOCAL_FIELD_ID  = 'CaptionID';
  C_LOCAL_WIDTH_ID  = 90;
  C_LOCAL_WIDTH_NAME = 300;
  // Çok dilli adı olmayan tabloda (ör. users) gösterilecek sütun sayısı ve adın sütun sırası.
  C_PLAIN_COLUMN_COUNT = 3;
  C_PLAIN_NAME_COLUMN  = 1;
  C_LEVEL_ALLOWED      = 1;   // sistemde kullanımına izin verilen diller; operasyonel ülkeler ve şehirler

class constructor TEntityLookups.Create;
begin
  FLock  := TObject.Create;
  FCache := TDictionary<string, TArray<TEntityLookupRow>>.Create;
  Register;
end;

class destructor TEntityLookups.Destroy;
begin
  FCache.Free;
  FLock.Free;
end;

class procedure TEntityLookups.Add(const AEntity: string; const AField: string; ARecordType: Integer;
  const ATargetEntity: string; ATargetType: Integer; const AFilterField: string; AFilterValue: Integer);
var
  LItem: TEntityLookup;
begin
  LItem.Entity       := AEntity;
  LItem.Field        := AField;
  LItem.RecordType   := ARecordType;
  LItem.TargetEntity := ATargetEntity;
  LItem.TargetType   := ATargetType;
  LItem.FilterField  := AFilterField;
  LItem.FilterValue  := AFilterValue;
  FItems := FItems + [LItem];
end;

// Bağlantı listesi (01.12.2026'da kullanıcının verdiği tablo). Tür numaraları:
// Geographics 1111 Continents, 1112 Countries, 1113 Cities, 1114 Regions, 1115 Sub Regions, 1116 Airports,
// 1117 Transfer Routes, 1118 Languages, 1119 Operation Areas, 1121 Meeting Points, 1122 Branch Offices,
// 1123 Markets, 1124 Transfer Zones; Financials 1132 Currency Units; System 1011 Products, 1012 Modules,
// 1013 Forms, 1014 Reports, 1021 User Profiles; Commons 1191 Departments.
// Commons tablosunda numara yönlendirmesi yoktur.
class procedure TEntityLookups.Register;
begin
  // Geographics: UpperID
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1112, C_ENTITY_GEOGRAPHICS, 1111);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1113, C_ENTITY_GEOGRAPHICS, 1112);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1114, C_ENTITY_GEOGRAPHICS, 1113);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1115, C_ENTITY_GEOGRAPHICS, 1114);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1116, C_ENTITY_GEOGRAPHICS, 1113);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1117, C_ENTITY_GEOGRAPHICS, 1116);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1121, C_ENTITY_GEOGRAPHICS, 1114);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1122, C_ENTITY_GEOGRAPHICS, 1113);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1123, C_ENTITY_FINANCIALS, 1132);
  Add(C_ENTITY_GEOGRAPHICS, 'UpperID', 1124, C_ENTITY_GEOGRAPHICS, 1119);
  // Geographics: ReferID
  Add(C_ENTITY_GEOGRAPHICS, 'ReferID', 1112, C_ENTITY_GEOGRAPHICS, 1118);
  Add(C_ENTITY_GEOGRAPHICS, 'ReferID', 1113, C_ENTITY_GEOGRAPHICS, 1119);
  Add(C_ENTITY_GEOGRAPHICS, 'ReferID', 1114, C_ENTITY_GEOGRAPHICS, 1119);
  Add(C_ENTITY_GEOGRAPHICS, 'ReferID', 1115, C_ENTITY_GEOGRAPHICS, 1116);
  // Geographics: AlterID. Sub Regions (1115) transfermana bakar (Operation.Persons); o tablo yeni sistemde
  // henüz olmadığı için bağlı değildir.
  Add(C_ENTITY_GEOGRAPHICS, 'AlterID', 1112, C_ENTITY_FINANCIALS, 1132);
  Add(C_ENTITY_GEOGRAPHICS, 'AlterID', 1113, C_ENTITY_GEOGRAPHICS, 1116);
  Add(C_ENTITY_GEOGRAPHICS, 'AlterID', 1114, C_ENTITY_GEOGRAPHICS, 1121);
  Add(C_ENTITY_GEOGRAPHICS, 'AlterID', 1116, C_ENTITY_GEOGRAPHICS, 1119);
  // Geographics: ReferenceID
  Add(C_ENTITY_GEOGRAPHICS, 'ReferenceID', 1115, C_ENTITY_GEOGRAPHICS, 1124);
  // Users (LanguageCode'u sunucu dil kaydından alır)
  Add(C_ENTITY_USERS, 'ProfileID', 0, C_ENTITY_SYSTEM, 1021);
  Add(C_ENTITY_USERS, 'DepartmentID', 0, C_ENTITY_COMMONS, 1191);
  Add(C_ENTITY_USERS, 'LanguageID', 0, C_ENTITY_GEOGRAPHICS, 1118, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_USERS, 'ManagerID', 0, C_ENTITY_USERS, 0);
  // Company ([common] şeması). Alanların anlamı eski tscommon.GetCompanies yordamından çıkarıldı:
  // MainID -> Company, CountryID -> Geographics, CategoryID ve PaymentMethod -> Captions (seçim listesi).
  // Set adları (CompanyRoles, CompanyPaymentType, PaymentDayType) kullanıcı tarafından onaylandı (01.12.2026).
  Add(C_ENTITY_COMPANY, 'MainID', 0, C_ENTITY_COMPANY, 0);
  // Ülke: yalnızca operasyonel ülkeler (Level = 1; kullanıcı onayı 01.12.2026).
  Add(C_ENTITY_COMPANY, 'CountryID', 0, C_ENTITY_GEOGRAPHICS, 1112, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  AddLabelSet(C_ENTITY_COMPANY, 'CategoryID', 0, 'CompanyRoles');
  AddLabelSet(C_ENTITY_COMPANY, 'PaymentMethod', 0, 'CompanyPaymentType');
  AddLabelSet(C_ENTITY_COMPANY, 'PaymentDayType', 0, 'PaymentDayType');
  // Compania ([common] şeması). Kesin olanlar: LocalCurrency -> Financials 1132 (eski tspGetCompanias), ülke ve
  // ödeme alanları Company ile aynı. Ad benzerliğinden bağlananlar (kullanıcı onayı bekliyor): diğer döviz
  // alanları, MainID, ReceiptFormat, ReceiptOrdering, CurrencyRateType.
  // Henüz bağlı olmayanlar (düz numara): CurrencyRateBank, DateControlMethod, OperationID, NextID, PreviousID,
  // ReferenceID.
  Add(C_ENTITY_COMPANIA, 'MainID', 0, C_ENTITY_COMPANIA, 0);
  Add(C_ENTITY_COMPANIA, 'CountryID', 0, C_ENTITY_GEOGRAPHICS, 1112, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_COMPANIA, 'LocalCurrency', 0, C_ENTITY_FINANCIALS, 1132);
  Add(C_ENTITY_COMPANIA, 'FirstCurrency', 0, C_ENTITY_FINANCIALS, 1132);
  Add(C_ENTITY_COMPANIA, 'SecondCurrency', 0, C_ENTITY_FINANCIALS, 1132);
  Add(C_ENTITY_COMPANIA, 'ThirdCurrency', 0, C_ENTITY_FINANCIALS, 1132);
  AddLabelSet(C_ENTITY_COMPANIA, 'PaymentMethod', 0, 'CompanyPaymentType');
  AddLabelSet(C_ENTITY_COMPANIA, 'PaymentDayType', 0, 'PaymentDayType');
  AddLabelSet(C_ENTITY_COMPANIA, 'ReceiptFormat', 0, 'ReceiptFormat');
  AddLabelSet(C_ENTITY_COMPANIA, 'ReceiptOrdering', 0, 'ReceiptOrderingType');
  AddLabelSet(C_ENTITY_COMPANIA, 'CurrencyRateType', 0, 'ExchangeRateTypes');
  // Contacts ([workspace] şeması, 03.12.2026): CategoryID -> Commons 1141 (Contact Categories),
  // GeographicID -> Geographics 1114 (Regions; bölgeye göre acil numaralar için).
  Add(C_ENTITY_CONTACTS, 'CategoryID', 0, C_ENTITY_COMMONS, 1141);
  Add(C_ENTITY_CONTACTS, 'GeographicID', 0, C_ENTITY_GEOGRAPHICS, 1114);
  // Tasks ([workspace] şeması, 03.12.2026): TaskTypeID -> Commons 1143 (Task Categories), ProgressID -> TaskStatus
  // seti, PriorityID -> TaskPriority seti, AssigneeID -> Users, DepartmentID -> Commons 1191 (Departments).
  // Bağlı değil (düz numara): ParentID.
  Add(C_ENTITY_TASKS, 'TaskTypeID', 0, C_ENTITY_COMMONS, 1143);
  AddLabelSet(C_ENTITY_TASKS, 'ProgressID', 0, 'TaskStatus');
  AddLabelSet(C_ENTITY_TASKS, 'PriorityID', 0, 'TaskPriority');
  Add(C_ENTITY_TASKS, 'AssigneeID', 0, C_ENTITY_USERS, 0);
  Add(C_ENTITY_TASKS, 'DepartmentID', 0, C_ENTITY_COMMONS, 1191);
  // Events ([workspace] şeması, 04.12.2026): EventTypeID -> Commons 1144 (Event Types), OrganizerID -> Users,
  // DepartmentID -> Commons 1191 (Departments), GeographicID -> Geographics 1114 (Regions).
  Add(C_ENTITY_EVENTS, 'EventTypeID', 0, C_ENTITY_COMMONS, 1144);
  Add(C_ENTITY_EVENTS, 'OrganizerID', 0, C_ENTITY_USERS, 0);
  Add(C_ENTITY_EVENTS, 'DepartmentID', 0, C_ENTITY_COMMONS, 1191);
  Add(C_ENTITY_EVENTS, 'GeographicID', 0, C_ENTITY_GEOGRAPHICS, 1114);
  // Notes ([workspace] şeması, 04.12.2026): DepartmentID -> Commons 1191 (Departments).
  Add(C_ENTITY_NOTES, 'DepartmentID', 0, C_ENTITY_COMMONS, 1191);
  // Persons ([operation] şeması, 05.12.2026; değerler tablodaki kayıtlardan doğrulandı): TypeID -> OperationPersons
  // seti, GenderID -> Gender seti, LanguageID -> Geographics 1118 (Languages), NationalityID -> Geographics 1112
  // (Countries; bütün ülkeler), ProfileID -> System 1021 (Profiles). CompanyID -> Company (bütün türler);
  // eski kayıtlardaki bazı numaralar (ör. 1066) Company tablosunda yoktur, adları boş görünür.
  // Bağlı değil (düz numara): TruvaID, ReferenceID.
  AddLabelSet(C_ENTITY_PERSONS, 'TypeID', 0, 'OperationPersons');
  AddLabelSet(C_ENTITY_PERSONS, 'GenderID', 0, 'Gender');
  Add(C_ENTITY_PERSONS, 'CompanyID', 0, C_ENTITY_COMPANY, 0);
  // Dil: yalnızca operasyonel diller (Level = 1; Ünal 05.12.2026).
  Add(C_ENTITY_PERSONS, 'LanguageID', 0, C_ENTITY_GEOGRAPHICS, 1118, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_PERSONS, 'NationalityID', 0, C_ENTITY_GEOGRAPHICS, 1112);
  Add(C_ENTITY_PERSONS, 'ProfileID', 0, C_ENTITY_SYSTEM, 1021);
  // Operations ([operation] şeması, 06.12.2026; tablodaki kayıtlardan doğrulandı): ReferenceID üst kayıttır,
  // uçak ve araç modellerinde marka (1611 / 1631), araç tiplerinde model (1632). OptionsID araç tipinin
  // kullanımıdır (VehicleUsage seti); Category'yi sunucu kullanımın sırasından yazar.
  Add(C_ENTITY_OPERATIONS, 'ReferenceID', 1612, C_ENTITY_OPERATIONS, 1611);
  Add(C_ENTITY_OPERATIONS, 'ReferenceID', 1632, C_ENTITY_OPERATIONS, 1631);
  Add(C_ENTITY_OPERATIONS, 'ReferenceID', 1633, C_ENTITY_OPERATIONS, 1632);
  AddLabelSet(C_ENTITY_OPERATIONS, 'OptionsID', 1633, 'VehicleUsage');
  // Vehicles ([operation] şeması, 06.12.2026; aktarılan 21 kayıttan doğrulandı): TypeID / ModelID / BrandID / FuelID
  // -> Operations 1633 / 1632 / 1631 / 1634, ProviderID -> Company 5 (transfer şirketleri), DriverID -> Persons
  // Drivers ekranı, OperationID -> VehicleOperation seti (çalışma şekli). Bağlı değil (düz numara): ReferenceID,
  // TruvaID, OptionsID.
  Add(C_ENTITY_VEHICLES, 'TypeID', 0, C_ENTITY_OPERATIONS, 1633);
  Add(C_ENTITY_VEHICLES, 'ModelID', 0, C_ENTITY_OPERATIONS, 1632);
  Add(C_ENTITY_VEHICLES, 'BrandID', 0, C_ENTITY_OPERATIONS, 1631);
  Add(C_ENTITY_VEHICLES, 'FuelID', 0, C_ENTITY_OPERATIONS, 1634);
  Add(C_ENTITY_VEHICLES, 'ProviderID', 0, C_ENTITY_COMPANY, C_COMPANY_TRANSFER);
  Add(C_ENTITY_VEHICLES, 'DriverID', 0, C_ENTITY_PERSONS, C_PERSONS_DRIVERS);
  AddLabelSet(C_ENTITY_VEHICLES, 'OperationID', 0, 'VehicleOperation');
  // Regions ([operation] şeması, 06.12.2026; aktarılan 211 kayıttan doğrulandı): CityID -> Geographics 1113,
  // RegionID / RegionToID -> Geographics 1114. Yalnızca operasyonel şehir ve bölgeler (Level = 1): aktarılan
  // verideki 4 şehrin hepsi ve 28 bölgenin 27'si Level 1'dir.
  Add(C_ENTITY_REGIONS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_REGIONS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_REGIONS, 'RegionToID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  // Flights (06.12.2026; Sql\054): TakeOffID / LandingID / TransferID -> Geographics 1116 (havalimanı), CarrierID ->
  // Company 6 (havayolu), AircraftID -> Operations 1612 (uçak modeli), ConnectionID / ReturnID -> Flights 1614.
  Add(C_ENTITY_FLIGHTS, 'TakeOffID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_FLIGHTS, 'LandingID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_FLIGHTS, 'TransferID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_FLIGHTS, 'CarrierID', 0, C_ENTITY_COMPANY, C_COMPANY_AIRLINE);
  Add(C_ENTITY_FLIGHTS, 'AircraftID', 0, C_ENTITY_OPERATIONS, 1612);
  Add(C_ENTITY_FLIGHTS, 'ConnectionID', 0, C_ENTITY_FLIGHTS, 1614);
  Add(C_ENTITY_FLIGHTS, 'ReturnID', 0, C_ENTITY_FLIGHTS, 1614);
  // Parameters (Sql\055): AirportID -> Geographics 1116, CompanyID -> Company 5 (boşsa havalimanının genel ayarı).
  Add(C_ENTITY_PARAMETERS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_PARAMETERS, 'CompanyID', 0, C_ENTITY_COMPANY, C_COMPANY_TRANSFER);
  // SubRegions / AirportRegions (Sql\056): alt bölge 1115, bölge 1114, şehir 1113, havalimanı 1116 (Level 1).
  Add(C_ENTITY_SUBREGIONS, 'SubRegionFrom', 0, C_ENTITY_GEOGRAPHICS, 1115, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_SUBREGIONS, 'SubRegionTo', 0, C_ENTITY_GEOGRAPHICS, 1115, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_SUBREGIONS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_SUBREGIONS, 'RegionToID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_SUBREGIONS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_AIRPORTREGIONS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_AIRPORTREGIONS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_AIRPORTREGIONS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  // Güzergah ayarları (Sql\057): AirportID 1116, RouteID 1117 (güzergah), CityID 1113, RegionID 1114, SubRegionID
  // 1115, HotelID -> Hotels (yalnızca oteller: Category = 1).
  Add(C_ENTITY_ROUTEREGIONS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEREGIONS, 'RouteID', 0, C_ENTITY_GEOGRAPHICS, 1117, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEREGIONS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEREGIONS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTESUBREGIONS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTESUBREGIONS, 'RouteID', 0, C_ENTITY_GEOGRAPHICS, 1117, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTESUBREGIONS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTESUBREGIONS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTESUBREGIONS, 'SubRegionID', 0, C_ENTITY_GEOGRAPHICS, 1115, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'RouteID', 0, C_ENTITY_GEOGRAPHICS, 1117, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'CityID', 0, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'RegionID', 0, C_ENTITY_GEOGRAPHICS, 1114, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'SubRegionID', 0, C_ENTITY_GEOGRAPHICS, 1115, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_ROUTEHOTELS, 'HotelID', 0, C_ENTITY_HOTELS, 0, C_FIELD_CATEGORY, C_CATEGORY_HOTEL);
  // Defaults (Sql\058): AirportID -> Geographics 1116, CompanyID -> Company 5. ParamID düz numaradır.
  Add(C_ENTITY_DEFAULTS, 'AirportID', 0, C_ENTITY_GEOGRAPHICS, 1116, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_DEFAULTS, 'CompanyID', 0, C_ENTITY_COMPANY, C_COMPANY_TRANSFER);
  // Operators ([common] şeması). Eski tspGetOperators yordamından: CategoryID -> OperatorTypes seti,
  // CountryID -> Geographics 1112, MainOperatorID -> Operators. Kullanıcının onayladığı öneriler (02.12.2026):
  // MarketID -> Geographics 1123, InvoicingID -> InvoicingTypes, PaymentID -> PaymentType.
  // Henüz bağlı olmayanlar (düz numara): GroupID, OperationID, AccountingID, LocationID, ReferenceID.
  AddLabelSet(C_ENTITY_OPERATORS, 'CategoryID', 0, 'OperatorTypes');
  Add(C_ENTITY_OPERATORS, 'CountryID', 0, C_ENTITY_GEOGRAPHICS, 1112, C_FIELD_LEVEL, C_LEVEL_ALLOWED);
  Add(C_ENTITY_OPERATORS, 'MainOperatorID', 0, C_ENTITY_OPERATORS, 0);
  Add(C_ENTITY_OPERATORS, 'MarketID', 0, C_ENTITY_GEOGRAPHICS, 1123);
  AddLabelSet(C_ENTITY_OPERATORS, 'InvoicingID', 0, 'InvoicingTypes');
  AddLabelSet(C_ENTITY_OPERATORS, 'PaymentID', 0, 'PaymentType');
  // Hotels ([common] şeması). Eski tspGetHotels yordamından: ClassID -> Commons 1171 (Hotel Stars),
  // SubRegionID -> Geographics 1115, GroupID -> Hotels (yalnızca otel grupları: Category = 2),
  // BranchID -> Geographics 1122. Kullanıcının onayladığı öneriler (02.12.2026): CategoryID -> Commons 1172,
  // LocationID -> Commons 1179, PaymentID -> HotelPaymentMethod, InvoicingID -> InvoicingTypes,
  // PricingID -> RateType, DurationID -> DurationType, ChildrenID -> ChildCalculation.
  // Henüz bağlı olmayan (düz numara): ReferenceID.
  Add(C_ENTITY_HOTELS, 'ClassID', 0, C_ENTITY_COMMONS, 1171);
  Add(C_ENTITY_HOTELS, 'SubRegionID', 0, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_HOTELS, 'GroupID', 0, C_ENTITY_HOTELS, 0, C_FIELD_CATEGORY, C_CATEGORY_HOTEL_GROUP);
  Add(C_ENTITY_HOTELS, 'BranchID', 0, C_ENTITY_GEOGRAPHICS, 1122);
  Add(C_ENTITY_HOTELS, 'CategoryID', 0, C_ENTITY_COMMONS, 1172);
  Add(C_ENTITY_HOTELS, 'LocationID', 0, C_ENTITY_COMMONS, 1179);
  AddLabelSet(C_ENTITY_HOTELS, 'PaymentID', 0, 'HotelPaymentMethod');
  AddLabelSet(C_ENTITY_HOTELS, 'InvoicingID', 0, 'InvoicingTypes');
  AddLabelSet(C_ENTITY_HOTELS, 'PricingID', 0, 'RateType');
  AddLabelSet(C_ENTITY_HOTELS, 'DurationID', 0, 'DurationType');
  AddLabelSet(C_ENTITY_HOTELS, 'ChildrenID', 0, 'ChildCalculation');
  // Rooms ([common] şeması; eski tspCrudRooms varsayılanlarından, 05.12.2026): HotelID -> Hotels (yalnızca
  // oteller: Category = 1), CategoryID -> Commons 1152 (Room Types), ViewID -> Commons 1177 (Room Views),
  // BuildingID -> Commons 1175 (Hotel Buildings), DurationID -> DurationType, AllotmentID -> AllotmentType,
  // ChildrenID -> ChildCalculation, PricingID -> RateType (otel kartıyla aynı).
  // Henüz bağlı olmayan (düz numara): SellingID, BaseID, GroupID, CommonID, ReferenceID.
  Add(C_ENTITY_ROOMS, 'HotelID', 0, C_ENTITY_HOTELS, 0, C_FIELD_CATEGORY, C_CATEGORY_HOTEL);
  Add(C_ENTITY_ROOMS, 'CategoryID', 0, C_ENTITY_COMMONS, 1152);
  Add(C_ENTITY_ROOMS, 'ViewID', 0, C_ENTITY_COMMONS, 1177);
  Add(C_ENTITY_ROOMS, 'BuildingID', 0, C_ENTITY_COMMONS, 1175);
  AddLabelSet(C_ENTITY_ROOMS, 'DurationID', 0, 'DurationType');
  AddLabelSet(C_ENTITY_ROOMS, 'AllotmentID', 0, 'AllotmentType');
  AddLabelSet(C_ENTITY_ROOMS, 'ChildrenID', 0, 'ChildCalculation');
  AddLabelSet(C_ENTITY_ROOMS, 'PricingID', 0, 'RateType');
  // Excursions ([common] şeması). Eski tscommon.GetExcursions yordamından: CategoryID -> ProductTypes seti
  // (kolon varsayılanı 10402 Tours), InvoicingID -> Company (tur şirketleri: Category 7),
  // Bu tabloda kaydın türü ürün tipidir (CategoryID); bağlantılar ona göre değişir (kullanıcı kararları
  // 02.12.2026):
  //   BranchID     -> Geographics 1122 (Branch Offices)
  //   RegionFromID -> Tours (10402): operasyonel şehirler (Geographics 1113, Level = 1);
  //                   Restaurant (10403), Visiting Place (10404), General - Other (10409): Geographics 1115
  //   InvoicingID  -> Tours dışındaki tiplerde Company (tur şirketleri); Tours'ta alan kapalıdır
  //   ClassID / GroupID -> yalnızca Visiting Place'te: PlaceCategory / PlaceType setleri; diğerlerinde kapalı
  //   PaymentID, ReferenceID -> şimdilik bütün tiplerde boş (formda kapalı)
  AddLabelSet(C_ENTITY_EXCURSIONS, 'CategoryID', 0, 'ProductTypes');
  Add(C_ENTITY_EXCURSIONS, 'InvoicingID', C_PRODUCT_RESTAURANT, C_ENTITY_COMPANY, C_COMPANY_EXCURSION);
  Add(C_ENTITY_EXCURSIONS, 'InvoicingID', C_PRODUCT_VISITING_PLACE, C_ENTITY_COMPANY, C_COMPANY_EXCURSION);
  Add(C_ENTITY_EXCURSIONS, 'InvoicingID', C_PRODUCT_GENERAL, C_ENTITY_COMPANY, C_COMPANY_EXCURSION);
  Add(C_ENTITY_EXCURSIONS, 'RegionFromID', C_PRODUCT_TOURS, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL,
    C_LEVEL_ALLOWED);
  Add(C_ENTITY_EXCURSIONS, 'RegionFromID', C_PRODUCT_RESTAURANT, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionFromID', C_PRODUCT_VISITING_PLACE, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionFromID', C_PRODUCT_GENERAL, C_ENTITY_GEOGRAPHICS, 1115);
  // RegionToID ve RegionID formda kapalıdır; değerleri RegionFromID'den aktarılır (TfrmExcursionEdit). Adları
  // görünsün diye aynı listelere bağlıdırlar.
  Add(C_ENTITY_EXCURSIONS, 'RegionToID', C_PRODUCT_TOURS, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL,
    C_LEVEL_ALLOWED);
  Add(C_ENTITY_EXCURSIONS, 'RegionToID', C_PRODUCT_RESTAURANT, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionToID', C_PRODUCT_VISITING_PLACE, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionToID', C_PRODUCT_GENERAL, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionID', C_PRODUCT_TOURS, C_ENTITY_GEOGRAPHICS, 1113, C_FIELD_LEVEL,
    C_LEVEL_ALLOWED);
  Add(C_ENTITY_EXCURSIONS, 'RegionID', C_PRODUCT_RESTAURANT, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionID', C_PRODUCT_VISITING_PLACE, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'RegionID', C_PRODUCT_GENERAL, C_ENTITY_GEOGRAPHICS, 1115);
  Add(C_ENTITY_EXCURSIONS, 'BranchID', 0, C_ENTITY_GEOGRAPHICS, 1122);
  AddLabelSet(C_ENTITY_EXCURSIONS, 'ClassID', C_PRODUCT_VISITING_PLACE, 'PlaceCategory');
  AddLabelSet(C_ENTITY_EXCURSIONS, 'GroupID', C_PRODUCT_VISITING_PLACE, 'PlaceType');
  // System: Product her türde ürünlere bakar. Module: ürünlerde (1011) kaydın kendi numarasıdır, bağlı değil.
  Add(C_ENTITY_SYSTEM, 'Product', 0, C_ENTITY_SYSTEM, 1011);
  Add(C_ENTITY_SYSTEM, 'Module', 1012, C_ENTITY_SYSTEM, 1012);
  Add(C_ENTITY_SYSTEM, 'Module', 1013, C_ENTITY_SYSTEM, 1012);
  Add(C_ENTITY_SYSTEM, 'Module', 1014, C_ENTITY_SYSTEM, 1012);
  Add(C_ENTITY_SYSTEM, 'Module', 1021, C_ENTITY_SYSTEM, 1012);
  // System: seçim listelerinden (LabelSets) seçilen alanlar; değer CaptionID'dir.
  AddLabelSet(C_ENTITY_SYSTEM, 'Category', 1011, 'ProductTypes');
  AddLabelSet(C_ENTITY_SYSTEM, 'Category', 1012, 'ModuleTypes');
  AddLabelSet(C_ENTITY_SYSTEM, 'Category', 1013, 'FormTypes');
  AddLabelSet(C_ENTITY_SYSTEM, 'Category', 1014, 'FormTypes');
  AddLabelSet(C_ENTITY_SYSTEM, 'Category', 1021, 'UserLevels');
  AddLabelSet(C_ENTITY_SYSTEM, 'Grants', 0, 'UserRights');
  AddLabelSet(C_ENTITY_SYSTEM, 'Delete', 0, 'UserRights');
  AddLabelSet(C_ENTITY_SYSTEM, 'Method', 0, 'PermissionMethods');
end;

class procedure TEntityLookups.AddLabelSet(const AEntity: string; const AField: string; ARecordType: Integer;
  const ASetNames: string);
var
  LItem: TEntityLookup;
begin
  LItem            := Default(TEntityLookup);
  LItem.Entity     := AEntity;
  LItem.Field      := AField;
  LItem.RecordType := ARecordType;
  LItem.LabelSets  := ASetNames;
  FItems := FItems + [LItem];
end;

class function TEntityLookups.IsLocal(const ALookup: TEntityLookup): Boolean;
begin
  Result := ALookup.LabelSets <> '';
end;

function LocalColumn(const AFieldName: string; const ATitle: string; AWidth: Integer): TEntityColumn;
begin
  Result           := Default(TEntityColumn);
  Result.FieldName := AFieldName;
  Result.Title     := ATitle;
  Result.Width     := AWidth;
end;

// Seçim listesi bağlantısının satırları: adı geçen setlerin öğeleri, set sırasıyla. Önbelleğe alınmaz
// (TLabelSets zaten bellektedir ve caption değişince yenilenir). Yalnızca ana thread'den çağrılır.
class function TEntityLookups.LocalRows(const ALookup: TEntityLookup): TArray<TEntityLookupRow>;
var
  LColumns: TArray<TEntityColumn>;
  LItem: TLabelItem;
  LRow: TEntityLookupRow;
  LSetName: string;
begin
  Result   := nil;
  LColumns := Columns(ALookup);
  for LSetName in ALookup.LabelSets.Split([C_SET_SEPARATOR]) do
  begin
    for LItem in TLabelSets.Items(Trim(LSetName)) do
    begin
      LRow        := Default(TEntityLookupRow);
      LRow.ID     := LItem.CaptionID;
      LRow.IconID := LItem.IconID;
      LRow.Passive := False;   // seçim listeleri sunucudan yalnızca kullanımdaki öğelerle gelir
      LRow.Code   := LItem.Code;
      LRow.Name   := LItem.Name;
      SetLength(LRow.Cells, Length(LColumns));
      LRow.Cells[C_LOCAL_COL_ID]   := IntToStr(LItem.CaptionID);
      LRow.Cells[C_LOCAL_COL_NAME] := LItem.NameEN;
      if Length(LColumns) > C_LOCAL_COL_USER then
        LRow.Cells[C_LOCAL_COL_USER] := LItem.NameUser;
      Result := Result + [LRow];
    end;
  end;
end;

class function TEntityLookups.TryFind(const AEntity: string; const AField: string; ARecordType: Integer;
  out ALookup: TEntityLookup): Boolean;
var
  LIndex: Integer;
begin
  ALookup := Default(TEntityLookup);
  Result  := False;
  for LIndex := 0 to High(FItems) do
  begin
    if not Result and SameText(FItems[LIndex].Entity, AEntity) and SameText(FItems[LIndex].Field, AField) and
      ((FItems[LIndex].RecordType = 0) or (FItems[LIndex].RecordType = ARecordType)) then
    begin
      ALookup := FItems[LIndex];
      Result  := True;
    end;
  end;
end;

class function TEntityLookups.All: TArray<TEntityLookup>;
begin
  Result := Copy(FItems);
end;

class function TEntityLookups.ForEntity(const AEntity: string; ARecordType: Integer): TArray<TEntityLookup>;
var
  LIndex: Integer;
begin
  Result := nil;
  for LIndex := 0 to High(FItems) do
  begin
    if SameText(FItems[LIndex].Entity, AEntity) and
      ((FItems[LIndex].RecordType = 0) or (FItems[LIndex].RecordType = ARecordType)) then
      Result := Result + [FItems[LIndex]];
  end;
end;

class function TEntityLookups.CacheKey(const ALookup: TEntityLookup): string;
begin
  Result := LowerCase(ALookup.TargetEntity) + C_KEY_SEPARATOR + IntToStr(ALookup.TargetType) + C_KEY_SEPARATOR +
    ALookup.FilterField + C_KEY_SEPARATOR + IntToStr(ALookup.FilterValue);
end;

class function TEntityLookups.Columns(const ALookup: TEntityLookup): TArray<TEntityColumn>;
begin
  Result := BuildColumns(ALookup, True);
end;

class function TEntityLookups.BuildColumns(const ALookup: TEntityLookup; ATitles: Boolean): TArray<TEntityColumn>;
var
  LColumn: TEntityColumn;
  LDef: TEntityDef;
  LDone: Boolean;
  LIndex: Integer;
begin
  Result := nil;
  if IsLocal(ALookup) then
  begin
    // Seçim listesi: numara, İngilizce ad ve (kullanıcı İngilizce kullanmıyorsa) kullanıcının dilindeki ad.
    Result := [LocalColumn(C_LOCAL_FIELD_ID, 'ID', C_LOCAL_WIDTH_ID),
      LocalColumn(C_COLUMN_NAME, '', C_LOCAL_WIDTH_NAME)];
    if (TLocalizer.Language <> '') and not SameText(TLocalizer.Language, C_LANGUAGE_EN) then
      Result := Result + [LocalColumn(C_COLUMN_NAME_USER, '', C_LOCAL_WIDTH_NAME)];
    if ATitles then
    begin
      Result[C_LOCAL_COL_NAME].Title := TEntityDefs.NameTitle(C_LANGUAGE_EN);
      if Length(Result) > C_LOCAL_COL_USER then
        Result[C_LOCAL_COL_USER].Title := TEntityDefs.NameTitle(UpperCase(TLocalizer.Language));
    end;
    Exit;
  end;
  if not TEntityDefs.TryTableDef(ALookup.TargetEntity, LDef) then
    Exit;
  LDone := False;
  for LIndex := 0 to High(LDef.Columns) do
  begin
    LColumn := LDef.Columns[LIndex];
    // Çok dilli tabloda ikinci ad sütununa kadar, diğerlerinde ilk sütunlar; tür sütunu gösterilmez.
    if not LDone and ((LDef.TypeFilter = '') or not SameText(LColumn.FieldName, LDef.TypeFilter)) then
    begin
      // Başlık caption kaydından gelir (kullanıcının dilinde).
      if ATitles then
        LColumn.Title := TEntityDefs.ColumnTitle(LColumn);
      Result := Result + [LColumn];
      LDone  := (LColumn.FieldName = C_COLUMN_NAME_USER) or
        (not LDef.HasLanguage and (Length(Result) >= C_PLAIN_COLUMN_COUNT));
    end;
  end;
end;

class function TEntityLookups.FilterJson(const ADef: TEntityDef): string;
var
  LJson: TJSONObject;
begin
  LJson := TJSONObject.Create;
  try
    // İkinci ad sütununun dili: kullanıcının dili; kullanıcı İngilizce kullanıyorsa Türkçe.
    if ADef.HasLanguage then
      LJson.AddPair(C_FIELD_LANGUAGE, TLocalizer.ListLanguage);
    if (ADef.TypeFilter <> '') and (ADef.TypeValue > 0) then
      LJson.AddPair(ADef.TypeFilter, TJSONNumber.Create(ADef.TypeValue));
    Result := LJson.ToJSON;
  finally
    LJson.Free;
  end;
end;

// Sunucu yanıtını ({"items":[{...}, ...]}) seçme listesinin satırlarına çevirir.
class function TEntityLookups.ParseRows(const ADef: TEntityDef; const ALookup: TEntityLookup;
  const AJson: string): TArray<TEntityLookupRow>;
var
  LCol: Integer;
  LColumns: TArray<TEntityColumn>;
  LCount: Integer;
  LIndex: Integer;
  LItem: TJSONObject;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TEntityLookupRow;
  LUserIsEnglish: Boolean;
begin
  Result         := nil;
  LColumns       := BuildColumns(ALookup, False);
  LUserIsEnglish := SameText(TLocalizer.Language, C_LANGUAGE_EN) or (TLocalizer.Language = '');
  LJson          := TJSONObject.ParseJSONValue(AJson);
  try
    if not (LJson is TJSONObject) then
      Exit;
    LItems := TJsonHelper.Find(TJSONObject(LJson), C_FIELD_ITEMS);
    if not (LItems is TJSONArray) then
      Exit;
    SetLength(Result, TJSONArray(LItems).Count);
    LCount := 0;
    for LIndex := 0 to TJSONArray(LItems).Count - 1 do
    begin
      if TJSONArray(LItems).Items[LIndex] is TJSONObject then
      begin
        LItem := TJSONObject(TJSONArray(LItems).Items[LIndex]);
        if (ALookup.FilterField = '') or (TJsonHelper.Int(LItem, ALookup.FilterField) = ALookup.FilterValue) then
        begin
          LRow        := Default(TEntityLookupRow);
          LRow.ID     := TJsonHelper.Int(LItem, ADef.KeyField);
          LRow.IconID := TJsonHelper.Int(LItem, C_FIELD_ICON_ID);
          // Status kolonu olmayan tabloda (ör. EntityForms) kayıt pasif sayılmaz.
          LRow.Passive := (TJsonHelper.Find(LItem, C_FIELD_STATUS) <> nil) and
            (TJsonHelper.Int(LItem, C_FIELD_STATUS) <> C_STATUS_ACTIVE);
          SetLength(LRow.Cells, Length(LColumns));
          for LCol := 0 to High(LColumns) do
          begin
            if LColumns[LCol].FieldName = C_COLUMN_NAME then
              LRow.Cells[LCol] := TJsonHelper.Str(LItem, C_FIELD_NAME_EN)
            else
              LRow.Cells[LCol] := TJsonHelper.Str(LItem, LColumns[LCol].FieldName);
            if (LRow.Code = '') and LColumns[LCol].FieldName.EndsWith(C_FIELD_CODE_SUFFIX) then
              LRow.Code := LRow.Cells[LCol];
          end;
          if not ADef.HasLanguage then
          begin
            if Length(LRow.Cells) > C_PLAIN_NAME_COLUMN then
              LRow.Name := LRow.Cells[C_PLAIN_NAME_COLUMN];
          end
          else
          begin
            if not LUserIsEnglish then
              LRow.Name := TJsonHelper.Str(LItem, C_FIELD_NAME_USER);
            if LRow.Name = '' then
              LRow.Name := TJsonHelper.Str(LItem, C_FIELD_NAME_EN);
          end;
          Result[LCount] := LRow;
          Inc(LCount);
        end;
      end;
    end;
    SetLength(Result, LCount);
  finally
    LJson.Free;
  end;
end;

class function TEntityLookups.Load(AClient: THVApiClient; const ALookup: TEntityLookup): TArray<TEntityLookupRow>;
var
  LDef: TEntityDef;
begin
  if IsLocal(ALookup) then
    raise EArgumentException.Create('Label set lookups are not loaded from the server');
  if not TEntityDefs.TryTableDef(ALookup.TargetEntity, LDef) then
    raise EArgumentException.CreateFmt('Unknown lookup table: %s', [ALookup.TargetEntity]);
  LDef.TypeValue := ALookup.TargetType;
  Result := ParseRows(LDef, ALookup, AClient.EntityList(LDef.Name, FilterJson(LDef)));
  TMonitor.Enter(FLock);
  try
    FCache.AddOrSetValue(CacheKey(ALookup), Result);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TEntityLookups.TryRows(const ALookup: TEntityLookup; out ARows: TArray<TEntityLookupRow>): Boolean;
begin
  if IsLocal(ALookup) then
  begin
    ARows  := LocalRows(ALookup);
    Result := True;
    Exit;
  end;
  TMonitor.Enter(FLock);
  try
    Result := FCache.TryGetValue(CacheKey(ALookup), ARows);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TEntityLookups.Ensure(AClient: THVApiClient; const ALookup: TEntityLookup);
var
  LRows: TArray<TEntityLookupRow>;
begin
  // Seçim listeleri bellektedir ve yalnızca ana thread'den okunur; burada (arka planda) dokunulmaz.
  if IsLocal(ALookup) then
    Exit;
  if not TryRows(ALookup, LRows) then
    Load(AClient, ALookup);
end;

class function TEntityLookups.TryRow(const ALookup: TEntityLookup; AID: Integer;
  out ARow: TEntityLookupRow): Boolean;
var
  LIndex: Integer;
  LRows: TArray<TEntityLookupRow>;
begin
  ARow   := Default(TEntityLookupRow);
  Result := False;
  if not TryRows(ALookup, LRows) then
    Exit;
  for LIndex := 0 to High(LRows) do
  begin
    if not Result and (LRows[LIndex].ID = AID) then
    begin
      ARow   := LRows[LIndex];
      Result := True;
    end;
  end;
end;

class procedure TEntityLookups.Invalidate(const AEntity: string);
var
  LKey: string;
  LPrefix: string;
begin
  LPrefix := LowerCase(AEntity) + C_KEY_SEPARATOR;
  TMonitor.Enter(FLock);
  try
    for LKey in FCache.Keys.ToArray do
    begin
      if LKey.StartsWith(LPrefix) then
        FCache.Remove(LKey);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

class procedure TEntityLookups.Clear;
begin
  TMonitor.Enter(FLock);
  try
    FCache.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

end.
