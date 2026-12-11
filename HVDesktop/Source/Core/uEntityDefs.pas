unit uEntityDefs;

interface

type
  /// Liste ekranındaki bir sütun. FieldName sunucudan gelen kolon adıdır. İki ad sütunu vardır:
  /// C_COLUMN_NAME İngilizce adı, C_COLUMN_NAME_USER ikinci dildeki adı gösterir (kullanıcının dili;
  /// kullanıcı İngilizce kullanıyorsa Türkçe). İkinci sütunun başlığı dil koduyla yazılır: "Name (TR)".
  /// Başlık: CaptionID > 0 ise o caption kaydının metni (kullanıcının dilinde), yoksa Title (İngilizce).
  /// Ekranda gösterilecek başlık her zaman TEntityDefs.ColumnTitle ile alınır.
  TEntityColumn = record
    FieldName: string;
    Title: string;
    Width: Integer;
    CaptionID: Integer;
  end;

  /// Liste ekranının solundaki seçim listesi: listede seçilen kayıt, asıl listeyi süzer.
  /// Örnek: System > Forms ekranında solda modüller durur; seçilen modülün formları listelenir.
  /// Entity boşsa yan liste yoktur.
  TEntitySideFilter = record
    /// Yan listenin okunduğu tablo (entities uçlarındaki ad) ve başlığı.
    Entity: string;
    Title: string;
    /// Yan listenin tür süzgeci (ör. 'Type' = 1012 modüller) ve kayıt numarası kolonu.
    TypeField: string;
    TypeValue: Integer;
    KeyField: string;
    /// Asıl listenin yordamındaki süzgeç parametresi (ör. 'Module'); seçilen kaydın numarası gönderilir.
    FilterField: string;
    /// True: satırlar [Order] değerine göre girintilenmez / kalın yazılmaz (ör. oteller: Order bir sıra
    /// numarasıdır, kırılım değildir).
    Flat: Boolean;
  end;

  /// Liste ekranındaki seçim kutusu (arama kutusunun solunda): listeyi bir alana göre süzer; ilk seçenek "All".
  /// Alt menüye ayrılmayan ama türlere göre süzülmek istenen tablolar içindir (ör. Operators: operatör tipi,
  /// Hotels: otel / otel grubu).
  TEntityListFilter = record
    /// Liste yordamının süzgeç parametresi (ör. 'CategoryID'); boşsa seçim kutusu yoktur.
    Field: string;
    /// Etiketin caption kaydı ve kayıt bulunamazsa gösterilecek metin.
    CaptionID: Integer;
    Title: string;
    /// Seçenekler bir seçim listesinden (TLabelSets) gelir; gönderilen değer öğenin CaptionID'sidir.
    LabelSet: string;
    /// LabelSet boşsa sabit seçenekler: gönderilecek değerler, adlarının caption kayıtları ve yedek metinleri
    /// (üç dizi aynı uzunluktadır).
    Values: TArray<Integer>;
    Captions: TArray<Integer>;
    Texts: TArray<string>;
    /// LabelSet boş, Entity doluysa seçenekler bir tablonun kayıtlarıdır (ör. 'system' + 1011: ürünler);
    /// gönderilen değer kaydın numarasıdır. Liste açılırken sunucudan okunur; pasif kayıtlar alınmaz.
    Entity: string;
    EntityType: Integer;
    /// Açılışta seçili gelecek değer (0 ya da seçeneklerde yoksa "All").
    DefaultValue: Integer;
    /// True: seçim, yan listenin (Side) yordamına da aynı parametreyle gönderilir (yan liste de süzülür).
    ApplyToSide: Boolean;
  end;

  /// Genel liste ekranının (TfrmEntityList) bir tanım için bilmesi gerekenler.
  /// Ana tablolar türle alt tanımlara ayrılır (ör. Commons: 1151 Board Types, 1152 Room Types).
  /// Tablonun sütunları ve alan adları TEntityDefs.TryTableDef ile gelir; alt tanımın türü, form
  /// numarası ve başlığı sunucudaki [system].[EntityForms] listesinden doldurulur.
  TEntityDef = record
    /// Sunucudaki ad (entities uçları): 'system', 'commons', ...
    Name: string;
    /// Form listesinde başlık bulunamazsa gösterilecek İngilizce başlık.
    Title: string;
    /// [system].[System].[SystemID]: başlık ve yetki bu numaradan gelir.
    FormID: Integer;
    /// Kayıt numarasının kolon adı.
    KeyField: string;
    /// Tür alanının adı: liste yordamının süzgeç parametresi ve giriş formundaki alan ('Type',
    /// 'CommonType', ...). Boşsa tablonun türü yoktur.
    TypeFilter: string;
    /// Alt tanımın türü. 0 ise liste tüm türleri gösterir ve tür kutusuyla süzülür; > 0 ise liste
    /// yalnızca bu türü gösterir, yeni kayıt bu türle açılır ve tür alanı değiştirilemez.
    TypeValue: Integer;
    /// False: tablonun çok dilli adı yoktur, listeye dil gönderilmez.
    HasLanguage: Boolean;
    /// True: tablo türle alt tanımlara ayrılır ve menüde alt tanımlarıyla görünür.
    /// False: tablo menüde tek öğedir (ör. Users).
    HasSubTypes: Boolean;
    /// True: liste ve bu tablodan açılan arama listeleri ada göre sıralanmaz; sunucunun sırasıyla gösterilir
    /// (ör. System: Type, Group, Lines, Order). Varsayılan False: ada göre.
    ServerOrder: Boolean;
    Columns: TArray<TEntityColumn>;
    /// Varsa liste ekranının solundaki seçim listesi (bkz. TEntityDefs.ApplyTypeRules).
    Side: TEntitySideFilter;
    /// Varsa liste ekranındaki seçim kutusu.
    ListFilter: TEntityListFilter;
  end;

  /// Tanım tablolarının liste ekranı ayarları. Yeni bir tablo için buraya bir fonksiyon eklenir.
  TEntityDefs = class
  public
    class function SystemDef: TEntityDef; static;
    class function CommonDef: TEntityDef; static;
    class function GeographicDef: TEntityDef; static;
    class function FinancialDef: TEntityDef; static;
    class function UserDef: TEntityDef; static;
    class function EntityFormDef: TEntityDef; static;
    /// [common].[Company]: şirket / cari kartları.
    class function CompanyDef: TEntityDef; static;
    /// [common].[Compania]: işyeri (kendi şirketlerimiz) kartları.
    class function CompaniaDef: TEntityDef; static;
    /// [common].[Operators]: tur operatörü kartları.
    class function OperatorsDef: TEntityDef; static;
    /// [common].[Hotels]: otel ve otel grubu kartları.
    class function HotelsDef: TEntityDef; static;
    /// [common].[Excursions]: tur ve diğer ürün kartları.
    class function ExcursionsDef: TEntityDef; static;
    /// [common].[Rooms]: otellerin oda tanımları.
    class function RoomsDef: TEntityDef; static;
    /// [workspace].[Contacts]: iletişim rehberi.
    class function ContactsDef: TEntityDef; static;
    /// [workspace].[Tasks]: işler, talepler ve tekrarlayan iş şablonları.
    class function TasksDef: TEntityDef; static;
    /// [workspace].[Events]: etkinlik, hatırlatma ve nöbet kayıtları (ajanda).
    class function EventsDef: TEntityDef; static;
    /// [workspace].[Notes]: notlar, vardiya devir notları ve mesaj şablonları.
    class function NotesDef: TEntityDef; static;
    /// [workspace].[Lists]: dağıtım listeleri.
    class function ListsDef: TEntityDef; static;
    /// [operation].[Persons]: operasyon personeli (rehberler, transfermanlar, sürücüler).
    class function PersonsDef: TEntityDef; static;
    /// [operation].[Operations]: araç / uçak marka, model, tip ve yakıt tipi sözlüğü.
    class function OperationsDef: TEntityDef; static;
    /// [operation].[Vehicles]: araç kartları.
    class function VehiclesDef: TEntityDef; static;
    /// [operation].[Regions]: bölge kombinasyonları (bölgeden bölgeye transfer süresi).
    class function RegionsDef: TEntityDef; static;
    /// [operation].[Flights]: uçuş kodları.
    class function FlightsDef: TEntityDef; static;
    /// [operation].[Parameters]: havalimanı / transfer şirketi bazında operasyon ayarları.
    class function ParametersDef: TEntityDef; static;
    /// [operation].[SubRegions]: alt bölge kombinasyonları.
    class function SubRegionsDef: TEntityDef; static;
    /// [operation].[AirportRegions]: havalimanından bölgeye ayarlar.
    class function AirportRegionsDef: TEntityDef; static;
    /// [operation].[RouteRegions] / [RouteSubRegions] / [RouteHotels]: güzergah ayarları.
    class function RouteRegionsDef: TEntityDef; static;
    class function RouteSubRegionsDef: TEntityDef; static;
    class function RouteHotelsDef: TEntityDef; static;
    /// [operation].[Defaults]: havalimanı / transfer şirketi bazında geliş ve dönüş varsayılanları.
    class function DefaultsDef: TEntityDef; static;
    /// Sütunun ekranda gösterilecek başlığı: caption kaydındaki metin (yoksa Title). Ad sütunlarında dil
    /// kodu eklenir: "Name (EN)" ve ikinci dil için "Name (TR)" (TLocalizer.ListLanguage).
    class function ColumnTitle(const AColumn: TEntityColumn): string; static;
    /// Ad sütununun başlığı: "<Name> (<ALanguage>)"; "Name" caption kaydından gelir.
    class function NameTitle(const ALanguage: string): string; static;
    /// Sunucudaki tablo adına göre (büyük/küçük harfe bakılmaz) tablonun tanımını verir.
    /// Giriş formu henüz yazılmamış tablolar için False döner.
    class function TryTableDef(const AEntity: string; out ADef: TEntityDef): Boolean; static;
    /// Alt tanıma (ADef.TypeValue) özgü ekran kurallarını uygular; TypeValue verildikten sonra çağrılır.
    /// System > Forms (1013) ve Reports (1014): solda modüller, seçilen modülün kayıtları listelenir.
    class procedure ApplyTypeRules(var ADef: TEntityDef); static;
  end;

const
  C_COLUMN_NAME      = 'Name';      // İngilizce ad (ikon bu sütunda çizilir)
  C_COLUMN_NAME_USER = 'NameUser';  // ikinci dil sütunu: TLocalizer.ListLanguage dilindeki ad

implementation

uses
  System.SysUtils,
  uLocalizer;

const
  C_CAP_NAME          = 10587;   // Name / İsim
  C_TEXT_NAME         = 'Name';
  C_TITLE_NAME_FORMAT = '%s (%s)';
  C_LANGUAGE_EN       = 'EN';

function Column(const AFieldName: string; const ATitle: string; AWidth: Integer;
  ACaptionID: Integer = 0): TEntityColumn;
begin
  Result.FieldName := AFieldName;
  Result.Title     := ATitle;
  Result.Width     := AWidth;
  Result.CaptionID := ACaptionID;
end;

class function TEntityDefs.NameTitle(const ALanguage: string): string;
begin
  Result := Format(C_TITLE_NAME_FORMAT, [TLocalizer.Caption(C_CAP_NAME, C_TEXT_NAME), ALanguage]);
end;

class function TEntityDefs.ColumnTitle(const AColumn: TEntityColumn): string;
begin
  if AColumn.FieldName = C_COLUMN_NAME then
    Result := NameTitle(C_LANGUAGE_EN)
  else if AColumn.FieldName = C_COLUMN_NAME_USER then
    Result := NameTitle(TLocalizer.ListLanguage)
  else if AColumn.CaptionID > 0 then
    Result := TLocalizer.Caption(AColumn.CaptionID, AColumn.Title)
  else
    Result := AColumn.Title;
end;

class function TEntityDefs.SystemDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'system';
  Result.Title       := 'System definitions';
  Result.FormID      := 11302;
  Result.KeyField    := 'SystemID';
  Result.TypeFilter  := 'Type';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  // System tanımları Type, Group, Lines, Order sırasıyla listelenir ([system].[GetSystemList]).
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('SystemID', 'ID', 70, 12854),
    Column('Type', 'Type', 60, 10783),
    Column('Code', 'Code', 80, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 260),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 260),
    Column('Group', 'Group', 60, 10031),
    Column('Lines', 'Lines', 60, 12179),
    Column('Order', 'Order', 60, 11869),
    Column('Product', 'Product', 70, 11020),
    Column('Module', 'Module', 70, 11872),
    Column('Status', 'Status', 60, 10306)];
end;

class function TEntityDefs.CommonDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'commons';
  Result.Title       := 'Common definitions';
  Result.FormID      := 11221;
  Result.KeyField    := 'CommonID';
  Result.TypeFilter  := 'CommonType';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('CommonID', 'ID', 70, 12854),
    Column('CommonCode', 'Code', 90, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('Group', 'Group', 60, 10031),
    Column('Lines', 'Lines', 60, 12179),
    Column('Order', 'Order', 60, 11869),
    Column('GroupCode', 'Group code', 100, 10857),
    Column('Status', 'Status', 60, 10306)];
end;

class function TEntityDefs.GeographicDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'geographics';
  Result.Title       := 'Geographic definitions';
  Result.FormID      := 11201;
  Result.KeyField    := 'GeographicID';
  Result.TypeFilter  := 'GeographicType';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('GeographicID', 'ID', 70, 12854),
    Column('GeographicCode', 'Code', 90, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('UpperID', 'Upper ID', 80, 12152),
    Column('IsoAlpha2Code', 'ISO 2', 60, 10687),
    Column('IsoAlpha3Code', 'ISO 3', 60, 10688),
    Column('Status', 'Status', 60, 10306)];
end;

class function TEntityDefs.FinancialDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'financials';
  Result.Title       := 'Financial definitions';
  Result.FormID      := 11214;
  Result.KeyField    := 'FinancialID';
  Result.TypeFilter  := 'FinancialType';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('FinancialID', 'ID', 70, 12854),
    Column('FinancialCode', 'Code', 90, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('IsoAlpha3Code', 'ISO 3', 60, 10688),
    Column('Group', 'Group', 60, 10031),
    Column('Order', 'Order', 60, 11869),
    Column('Status', 'Status', 60, 10306)];
end;

class function TEntityDefs.UserDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'users';
  Result.Title       := 'Users';
  Result.FormID      := 10475;
  Result.KeyField    := 'UsersID';
  // Kullanıcılar profil aralığına göre üç ekrana ayrılır ([system].[UserGroupOf]): 1031 normal,
  // 1032 otel portal, 1033 API. Grup, liste yordamının süzgecidir; giriş formunda karşılığı yoktur.
  Result.TypeFilter  := 'UserGroup';
  Result.HasLanguage := False;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('UsersID', 'ID', 70, 12854),
    Column('FullName', 'Full name', 220, 17745),
    Column('LoginName', 'Login name', 200, 11877),
    Column('UserType', 'Type', 60, 11881),
    Column('ProfileID', 'Profile', 70, 10714),
    Column('DepartmentID', 'Department', 90, 11972),
    Column('Title', 'Title', 140, 13077),
    Column('Status', 'Status', 60, 10306)];
end;

// [common].[Company]: şirket / cari kartları. Tür alanı Category'dir: menüde alt tanımlara (ör. transfer, uçak,
// tur şirketleri) onunla ayrılır. Çok dilli adı yoktur. Ad sütunu ikinci sıradadır: arama alanlarında
// (TEntityLookups) kaydın adı olarak o gösterilir.
class function TEntityDefs.CompanyDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'company';
  Result.Title       := 'Companies';
  Result.KeyField    := 'CompanyID';
  Result.TypeFilter  := 'Category';
  Result.HasLanguage := False;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('CompanyID', 'ID', 70, 12854),
    Column('CompanyName', 'Company name', 280, 10647),
    Column('CompanyCode', 'Code', 90, 10615),
    Column('OfficialName', 'Official name', 280, 10649),
    Column('TaxNo', 'Tax no', 110, 11023),
    Column('TaxOffice', 'Tax office', 140, 11022),
    Column('Phone', 'Phone', 120, 10661),
    Column('Email', 'E-mail', 180, 11301),
    Column('Status', 'Status', 60, 10306)];
end;

// [common].[Compania]: işyeri (kendi şirketlerimiz) ve muhasebe ayarları kartları. Türü ve çok dilli adı yoktur;
// menüde tek öğedir (menü grubu verilmezse kendi başına modül). Ad sütunu ikinci sıradadır.
class function TEntityDefs.CompaniaDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'compania';
  Result.Title       := 'Compania';
  Result.KeyField    := 'CompanyID';
  Result.HasLanguage := False;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('CompanyID', 'ID', 70, 12854),
    Column('CompanyName', 'Company name', 280, 10647),
    Column('CompanyCode', 'Code', 90, 10615),
    Column('OfficialName', 'Official name', 280, 10649),
    Column('TaxNo', 'Tax no', 110, 11023),
    Column('TaxOffice', 'Tax office', 140, 11022),
    Column('DateFrom', 'Date from', 100, 10747),
    Column('DateTo', 'Date to', 100, 10748),
    Column('Status', 'Status', 60, 10306)];
end;

// [common].[Operators]: tur operatörü kartları. Adı çok dillidir; türü yoktur, menüde tek öğedir. Liste, operatör
// tipine (CategoryID: OperatorTypes seti) göre seçim kutusuyla süzülür.
class function TEntityDefs.OperatorsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'operators';
  Result.Title       := 'Operators';
  Result.KeyField    := 'OperatorID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('OperatorID', 'ID', 70, 12854),
    Column('OperatorCode', 'Code', 110, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('GiataCode', 'Giata code', 100, 11977),
    Column('GroupCode', 'Group code', 100, 10857),
    Column('Order', 'Order', 60, 11869),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field     := 'CategoryID';
  Result.ListFilter.CaptionID := 13213;   // Operator Types / Operatör Tipleri
  Result.ListFilter.Title     := 'Operator types';
  Result.ListFilter.LabelSet  := 'OperatorTypes';
end;

// [common].[Hotels]: otel ve otel grubu kartları (Category 1 = otel, 2 = otel grubu). Adı çok dillidir; menüde tek
// öğedir. Liste, türe (Category) göre seçim kutusuyla süzülür: Hotel / Hotel Group.
class function TEntityDefs.HotelsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'hotels';
  Result.Title       := 'Hotels';
  Result.KeyField    := 'HotelID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('HotelID', 'ID', 70, 12854),
    Column('HotelCode', 'Code', 110, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('GiataCode', 'Giata code', 100, 11977),
    Column('TotalRooms', 'Total rooms', 90),
    Column('Order', 'Order', 60, 11869),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field     := 'Category';
  Result.ListFilter.CaptionID := 10910;   // Category / Kategori
  Result.ListFilter.Title     := 'Category';
  Result.ListFilter.Values    := [1, 2];
  Result.ListFilter.Captions  := [10097, 22206];   // Hotel / Otel, Hotel Group / Otel Grubu
  Result.ListFilter.Texts     := ['Hotel', 'Hotel Group'];
end;

// [common].[Excursions]: tur ve diğer ürün kartları. Adı çok dillidir. Tür alanı ürün tipidir (CategoryID:
// ProductTypes seti); menüde alt tanımlara onunla ayrılır: 10402 Tours, 10403 Restaurant, 10404 Visiting Place,
// 10409 General - Other (Entities satırları). Giriş formu tektir, alanları ürün tipine göre açılıp kapanır.
class function TEntityDefs.ExcursionsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'excursions';
  Result.Title       := 'Excursions';
  Result.KeyField    := 'ExcursionID';
  Result.TypeFilter  := 'CategoryID';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('ExcursionID', 'ID', 70, 12854),
    Column('ExcursionCode', 'Code', 100, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 300),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 300),
    Column('TotalDays', 'Total days', 90, 22451),
    Column('Order', 'Order', 60, 11869),
    Column('Status', 'Status', 60, 10306)];
end;

// [common].[Rooms]: otellerin oda tanımları (Hotel Rooms 10184). Adı çok dillidir; menüde tek öğedir. Solda oteller
// (Hotels, Category 1) listelenir; seçilen otelin odaları gelir ("(All)": bütün oteller, otel adı sütunuyla). Sıra
// otel içindeki oda sırasıdır ve sunucu verir (otel adı, Order).
class function TEntityDefs.RoomsDef: TEntityDef;
const
  C_CAP_HOTELS = 11916;   // Hotels
  C_HOTEL      = 1;       // Hotels.Category: otel
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'rooms';
  Result.Title       := 'Hotel rooms';
  Result.KeyField    := 'RoomID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('RoomID', 'ID', 70, 12854),
    Column('HotelName', 'Hotel', 220, 10740),
    Column('Order', 'Order', 60, 11869),
    Column(C_COLUMN_NAME, 'Name (EN)', 260),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 260),
    Column('CategoryText', 'Room type', 160, 11950),
    Column('ViewText', 'Room view', 140, 11951),
    Column('AdultMin', 'Min adult', 70, 11129),
    Column('AdultMax', 'Max adult', 70, 11130),
    Column('ChildMax', 'Max child', 70, 11133),
    Column('InfantMax', 'Max infant', 70, 11193),
    Column('MaxPax', 'Max pax', 70),
    Column('RoomCount', 'Room count', 80, 11348),
    Column('Status', 'Status', 60, 10306)];
  Result.Side.Entity      := 'hotels';
  Result.Side.Title       := TLocalizer.Caption(C_CAP_HOTELS, 'Hotels');
  Result.Side.TypeField   := 'Category';
  Result.Side.TypeValue   := C_HOTEL;
  Result.Side.KeyField    := 'HotelID';
  Result.Side.FilterField := 'HotelID';
  Result.Side.Flat        := True;
end;

// [operation].[Persons]: operasyon personeli. Tür süzgeci 'View'dır (menü ekranı, [operation].[PersonViews]):
// 1 Guides (Tour Guide + Hotel Guide), 2 Transferists, 3 Drivers; üç ekran aynı tabloyu ve aynı formu kullanır.
// Kaydın kendi türü TypeID'dir (OperationPersons seti); Guides ekranında seçim kutusu iki rehber türünü süzer
// (ApplyTypeRules). Liste yordamı türün adını kullanıcının dilinde döndürür (TypeText), bu yüzden dil gönderilir;
// çok dilli ad sütunu yoktur, ad PersonName kolonundadır.
class function TEntityDefs.PersonsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'persons';
  Result.Title       := 'Operation persons';
  Result.KeyField    := 'PersonID';
  Result.TypeFilter  := 'View';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('PersonID', 'ID', 70, 12854),
    Column('PersonName', 'Name', 240, 10587),
    Column('TypeText', 'Type', 120, 10783),
    Column('Codes', 'Short code', 90, 10578),
    Column('CompanyName', 'Company', 200, 10766),
    Column('Phone', 'Phone', 130, 10661),
    Column('EMail', 'E-mail', 220, 10660),
    Column('DateFrom', 'Date from', 100, 10747),
    Column('DateTo', 'Date to', 100, 10748),
    Column('Status', 'Status', 60, 10306)];
end;

// [operation].[Operations]: operasyon sözlüğü. Tür süzgeci 'Types'tır (form kaydının Lines değeri): 1611 Aircraft
// Brands, 1612 Aircraft Models, 1631 Vehicle Brands, 1632 Vehicle Models, 1633 Vehicle Types, 1634 Vehicle Fuel Types;
// altı ekran aynı tabloyu ve aynı formu kullanır. Adı çok dillidir. ReferenceName üst kaydın (modelde marka, araç
// tipinde model), UsageText araç tipinin kullanımının adıdır; ikisi de kullanıcının dilinde gelir. Sütunlar ve soldaki
// üst kayıt listesi türe göre ApplyTypeRules'ta düzenlenir.
class function TEntityDefs.OperationsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'operations';
  Result.Title       := 'Operation definitions';
  Result.KeyField    := 'OperationID';
  Result.TypeFilter  := 'Types';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('OperationID', 'ID', 70, 12854),
    Column('Code', 'Code', 90, 10615),
    Column(C_COLUMN_NAME, 'Name (EN)', 240),
    Column(C_COLUMN_NAME_USER, 'Name (user)', 240),
    Column('ReferenceName', 'Brand', 160, 12245),
    Column('UsageText', 'Usage', 110, 11352),
    Column('Lines', 'Lines', 60, 12179),
    Column('Order', 'Order', 60, 12239),
    Column('GroupCode', 'Group code', 90, 10857),
    Column('Status', 'Status', 60, 10306)];
end;

// [operation].[Vehicles]: araç kartları. Türü yoktur, menüde tek öğedir (11249). Liste yordamı tip, model, yakıt ve
// çalışma şekli adlarını kullanıcının dilinde döndürür, bu yüzden dil gönderilir (HasLanguage); çok dilli ad sütunu
// yoktur (ad Names kolonundadır). Seçim kutusu transfer şirketidir (Company 5).
class function TEntityDefs.VehiclesDef: TEntityDef;
const
  C_COMPANY_TRANSFER = 5;   // Company.Category: transfer şirketleri
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'vehicles';
  Result.Title       := 'Vehicles';
  Result.KeyField    := 'VehiclesID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('VehiclesID', 'ID', 70, 12854),
    Column('Code', 'Vehicle No', 80, 16079),
    Column('Plate', 'Plate', 100, 16084),
    Column('Names', 'Name', 180, 10587),
    Column('TypeName', 'Vehicle Type', 110, 16054),
    Column('ModelName', 'Model', 120, 12358),
    Column('OperationName', 'Operation Type', 120, 16077),
    Column('ProviderName', 'Transfer Company', 180, 10392),
    Column('DriverName', 'Driver', 160, 12359),
    Column('SeatsMin', 'Min pax', 70, 12056),
    Column('SeatsMax', 'Max pax', 70),
    Column('DateInspection', 'Vehicle Check Date', 110, 16103),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'ProviderID';
  Result.ListFilter.CaptionID  := 10392;   // Transfer Company / Transfer Şirketi
  Result.ListFilter.Title      := 'Transfer company';
  Result.ListFilter.Entity     := 'company';
  Result.ListFilter.EntityType := C_COMPANY_TRANSFER;
end;

// [operation].[Regions]: bölge kombinasyonları (şehir içinde bölgeden bölgeye transfer süresi, mesafe ve sıra). Türü
// yoktur, menüde tek öğedir (12248 Region Combinations). Liste yordamı şehir ve bölge adlarını kullanıcının dilinde
// döndürür (HasLanguage). Seçim kutusu şehirdir (Geographics 1113); soldaki listede çıkış bölgesi seçilir
// (Geographics 1114). Liste şehir, çıkış ve varış adına göre sunucunun sırasıyla gelir.
class function TEntityDefs.RegionsDef: TEntityDef;
const
  C_TYPE_CITIES     = 1113;    // Geographics: Cities
  C_TYPE_REGIONS    = 1114;    // Geographics: Regions
  C_CAP_CITY        = 11074;   // City / Şehir
  C_CAP_REGION_FROM = 15880;   // Region From / Çıkış Bölgesi
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'regions';
  Result.Title       := 'Region combinations';
  Result.KeyField    := 'RegionsID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('RegionsID', 'ID', 70, 12854),
    Column('CityName', 'City', 110, C_CAP_CITY),
    Column('RegionName', 'Region From', 170, C_CAP_REGION_FROM),
    Column('RegionToName', 'Region to', 170, 15882),
    Column('Time', 'Time', 60, 16047),
    Column('ReturnTime', 'Return time', 80),
    Column('Kilometer', 'Kilometer', 70, 11926),
    Column('Order', 'Transfer Order', 90, 15964),
    Column('ReturnOrder', 'Return Transfer Order', 90, 15969),
    Column('Multiply', 'Multiply', 70, 16413),
    Column('Amount', 'Amount', 70, 16317),
    Column('Option', 'Option', 60, 12069),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'CityID';
  Result.ListFilter.CaptionID  := C_CAP_CITY;
  Result.ListFilter.Title      := 'City';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_CITIES;
  Result.Side.Entity      := 'geographics';
  Result.Side.Title       := TLocalizer.Caption(C_CAP_REGION_FROM, 'Region From');
  Result.Side.TypeField   := 'GeographicType';
  Result.Side.TypeValue   := C_TYPE_REGIONS;
  Result.Side.KeyField    := 'GeographicID';
  Result.Side.FilterField := 'RegionID';
  Result.Side.Flat        := True;
end;

// [operation].[Flights]: uçuş kodları. Tür süzgeci 'Types'tır (form kaydının Lines değeri; şimdilik yalnızca 1614
// Flight Codes, 11254). Liste yordamı havalimanı adlarını kullanıcının dilinde döndürür (HasLanguage). Seçim kutusu
// havayoludur (Company 6).
class function TEntityDefs.FlightsDef: TEntityDef;
const
  C_COMPANY_AIRLINE = 6;   // Company.Category: havayolları
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'flights';
  Result.Title       := 'Flight codes';
  Result.KeyField    := 'FlightsID';
  Result.TypeFilter  := 'Types';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.Columns     := [
    Column('FlightsID', 'ID', 70, 12854),
    Column('Code', 'Flight Code', 90, 12254),
    Column('Name', 'Name', 240, 10587),
    Column('CarrierName', 'Carrier Company', 160, 10552),
    Column('PortFrom', 'From', 50),
    Column('TakeOff', 'Takeoff', 60, 12255),
    Column('PortTo', 'To', 50),
    Column('Landing', 'Landing', 60, 12256),
    Column('TakeOffName', 'Origin Airport', 150, 15842),
    Column('LandingName', 'Destination Airport', 150, 15845),
    Column('Seats', 'Seats', 60, 12241),
    Column('DateFrom', 'Date from', 90, 10747),
    Column('DateTo', 'Date to', 90, 10748),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'CarrierID';
  Result.ListFilter.CaptionID  := 10552;   // Carrier Company
  Result.ListFilter.Title      := 'Carrier company';
  Result.ListFilter.Entity     := 'company';
  Result.ListFilter.EntityType := C_COMPANY_AIRLINE;
end;

// [operation].[Parameters]: operasyon ayarları. Türü yoktur, menüde tek öğedir (10226 Operational Settings). Kayıt
// havalimanı + transfer şirketi çiftidir (şirket boşsa havalimanının genel ayarı). Seçim kutusu havalimanıdır.
class function TEntityDefs.ParametersDef: TEntityDef;
const
  C_TYPE_AIRPORTS = 1116;   // Geographics: Airports
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'parameters';
  Result.Title       := 'Operational settings';
  Result.KeyField    := 'ParametersID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('ParametersID', 'ID', 70, 12854),
    Column('AirportCode', 'Airport Code', 70, 10849),
    Column('AirportName', 'Airport', 170, 10540),
    Column('CompanyName', 'Transfer Company', 170, 10392),
    Column('MeetMinuteArrival', 'Meeting (arr.)', 80),
    Column('MeetMinuteDeparture', 'Meeting (dep.)', 80),
    Column('FlightMinuteArrival', 'Flight (arr.)', 80),
    Column('FlightMinuteDeparture', 'Flight (dep.)', 80),
    Column('HotelMinuteArrival', 'Hotel (arr.)', 80),
    Column('HotelMinuteDeparture', 'Hotel (dep.)', 80),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'AirportID';
  Result.ListFilter.CaptionID  := 10540;   // Airport
  Result.ListFilter.Title      := 'Airport';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_AIRPORTS;
end;

// [operation].[SubRegions]: alt bölge kombinasyonları (alt bölgeden alt bölgeye süre, mesafe, sıra). Türü yoktur.
// Menüde 12294 Sub Region Combinations. Seçim kutusu şehir, soldaki liste çıkış bölgesidir.
class function TEntityDefs.SubRegionsDef: TEntityDef;
const
  C_TYPE_CITIES  = 1113;    // Geographics: Cities
  C_TYPE_REGIONS = 1114;    // Geographics: Regions
  C_CAP_CITY     = 11074;   // City / Şehir
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'subregions';
  Result.Title       := 'Sub region combinations';
  Result.KeyField    := 'SubRegionsID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('SubRegionsID', 'ID', 70, 12854),
    Column('RegionName', 'Region From', 140, 15880),
    Column('SubRegionFromName', 'Sub region from', 160, 10539),
    Column('RegionToName', 'Region to', 140, 15882),
    Column('SubRegionToName', 'Sub region to', 160),
    Column('Time', 'Time', 60, 16047),
    Column('ReturnTime', 'Return time', 80),
    Column('Kilometer', 'Kilometer', 70, 11926),
    Column('Order', 'Transfer Order', 90, 15964),
    Column('Option', 'Option', 60, 12069),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'CityID';
  Result.ListFilter.CaptionID  := C_CAP_CITY;
  Result.ListFilter.Title      := 'City';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_CITIES;
  Result.Side.Entity      := 'geographics';
  Result.Side.Title       := TLocalizer.Caption(15880, 'Region From');
  Result.Side.TypeField   := 'GeographicType';
  Result.Side.TypeValue   := C_TYPE_REGIONS;
  Result.Side.KeyField    := 'GeographicID';
  Result.Side.FilterField := 'RegionID';
  Result.Side.Flat        := True;
end;

// [operation].[AirportRegions]: havalimanından bölgeye ayarlar. Tek ekran (12260 Airport Region Settings). Seçim
// kutusu havalimanıdır.
class function TEntityDefs.AirportRegionsDef: TEntityDef;
const
  C_TYPE_AIRPORTS = 1116;   // Geographics: Airports
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'airportregions';
  Result.Title       := 'Airport region settings';
  Result.KeyField    := 'AirportRegionsID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('AirportRegionsID', 'ID', 70, 12854),
    Column('Airport', 'Airport Code', 70, 10849),
    Column('RegionName', 'Region', 170, 10538),
    Column('CityName', 'City', 120, 11074),
    Column('Zone', 'Zone', 60, 23274),
    Column('Time', 'Time', 60, 16047),
    Column('ReturnTime', 'Return time', 80),
    Column('Kilometer', 'Kilometer', 70, 11926),
    Column('Order', 'Transfer Order', 90, 15964),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'AirportID';
  Result.ListFilter.CaptionID  := 10540;   // Airport
  Result.ListFilter.Title      := 'Airport';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_AIRPORTS;
end;

// Güzergah ayarlarının ortak sütunları ve süzgeci: seçim kutusu havalimanı, soldaki liste güzergahtır (1117).
// Kayıt türü (101 güzergah, 103 havalimanından doğrudan) Type sütunundadır; tablo menüde tek öğedir.
function RouteDef(const AName, ATitle, AKeyField: string; const AColumns: TArray<TEntityColumn>): TEntityDef;
const
  C_TYPE_AIRPORTS = 1116;   // Geographics: Airports
  C_TYPE_ROUTES   = 1117;   // Geographics: Routes
begin
  Result             := Default(TEntityDef);
  Result.Name        := AName;
  Result.Title       := ATitle;
  Result.KeyField    := AKeyField;
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column(AKeyField, 'ID', 70, 12854),
    Column('Type', 'Type', 50, 10783),
    Column('Airport', 'Airport Code', 70, 10849),
    Column('RouteName', 'Route', 150, 10541)] + AColumns + [
    Column('Time', 'Time', 60, 16047),
    Column('ReturnTime', 'Return time', 80),
    Column('Kilometer', 'Kilometer', 70, 11926),
    Column('Order', 'Transfer Order', 90, 15964),
    Column('ReturnOrder', 'Return Transfer Order', 90, 15969),
    Column('Option', 'Option', 60, 12069),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'AirportID';
  Result.ListFilter.CaptionID  := 10540;   // Airport
  Result.ListFilter.Title      := 'Airport';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_AIRPORTS;
  Result.Side.Entity      := 'geographics';
  Result.Side.Title       := TLocalizer.Caption(10541, 'Route');
  Result.Side.TypeField   := 'GeographicType';
  Result.Side.TypeValue   := C_TYPE_ROUTES;
  Result.Side.KeyField    := 'GeographicID';
  Result.Side.FilterField := 'RouteID';
  Result.Side.Flat        := True;
end;

// [operation].[RouteRegions]: güzergahın bölgeleri (10224 Route Settings).
class function TEntityDefs.RouteRegionsDef: TEntityDef;
begin
  Result := RouteDef('routeregions', 'Route settings', 'RouteRegionsID', [
    Column('RegionName', 'Region', 170, 10538)]);
end;

// [operation].[RouteSubRegions]: güzergahın alt bölgeleri (12295 Route Sub Region Settings).
class function TEntityDefs.RouteSubRegionsDef: TEntityDef;
begin
  Result := RouteDef('routesubregions', 'Route sub region settings', 'RouteSubRegionsID', [
    Column('RegionName', 'Region', 140, 10538),
    Column('SubRegionName', 'Sub Region', 160, 10539)]);
end;

// [operation].[RouteHotels]: güzergahın otelleri (10225 Hotel Settings). 9.678 kayıt: soldan güzergah seçilir.
class function TEntityDefs.RouteHotelsDef: TEntityDef;
begin
  Result := RouteDef('routehotels', 'Hotel settings', 'RouteHotelsID', [
    Column('SubRegionName', 'Sub Region', 140, 10539),
    Column('HotelName', 'Hotel', 220, 10097)]);
end;

// [operation].[Defaults]: operasyon varsayılanları. Tek ekran (12293 Operation Defaults). Havalimanı (ve isteğe
// bağlı transfer şirketi) için sıralı geliş / dönüş satırları; liste havalimanı, şirket ve sıraya göre gelir.
class function TEntityDefs.DefaultsDef: TEntityDef;
const
  C_TYPE_AIRPORTS = 1116;   // Geographics: Airports
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'defaults';
  Result.Title       := 'Operation defaults';
  Result.KeyField    := 'DefaultID';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('DefaultID', 'ID', 70, 12854),
    Column('AirportCode', 'Airport Code', 70, 10849),
    Column('AirportName', 'Airport', 160, 10540),
    Column('CompanyName', 'Transfer Company', 160, 10392),
    Column('Order', 'Order', 60, 12239),
    Column('TimeArrival', 'Arrival time', 80),
    Column('CodeArrival', 'Arrival code', 80),
    Column('TimeDeparture', 'Departure time', 90),
    Column('CodeDeparture', 'Departure code', 90),
    Column('Status', 'Status', 60, 10306)];
  Result.ListFilter.Field      := 'AirportID';
  Result.ListFilter.CaptionID  := 10540;   // Airport
  Result.ListFilter.Title      := 'Airport';
  Result.ListFilter.Entity     := 'geographics';
  Result.ListFilter.EntityType := C_TYPE_AIRPORTS;
end;

// [workspace].[Contacts]: iletişim rehberi. Kartlardan (otel, operatör, şirket, kullanıcı, kişi) gelen satırlar ve
// kullanıcının eklediği kayıtlar birlikte listelenir; kişisel kayıtları yalnızca sahibi görür (sunucu süzer).
// Tür süzgeci 'Emergency'dir: 0 Contacts (tüm rehber), 1 Emergency Numbers (kategorisi "acil" işaretli kayıtlar);
// kayıtta tür alanı yoktur, tür kategoriden türer (sunucu). Liste yordamı unvan, kategori ve bölge adlarını
// kullanıcının dilinde döndürür (TitleText, CategoryText, RegionText), bu yüzden dil gönderilir (HasLanguage);
// çok dilli ad sütunu yoktur. Seçim kutusu rehber kategorisidir (Commons 1141).
class function TEntityDefs.ContactsDef: TEntityDef;
const
  C_TYPE_CONTACT_CATEGORIES = 1141;   // Commons: Contact Categories
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'contacts';
  Result.Title       := 'Contacts';
  Result.KeyField    := 'ContactID';
  Result.TypeFilter  := 'Emergency';
  Result.HasLanguage := True;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('ContactID', 'ID', 70, 12854),
    Column('OwnerName', 'Organisation', 240, 11008),
    Column('ContactName', 'Contact name', 200, 10593),
    Column('TitleText', 'Title', 160, 13077),
    Column('Phone', 'Phone', 130, 10661),
    Column('Phone2', 'Phone 2', 120, 12489),
    Column('Email', 'E-mail', 220, 10660),
    Column('CategoryText', 'Category', 120, 10910),
    Column('RegionText', 'Region', 140, 10538)];
  Result.ListFilter.Field      := 'CategoryID';
  Result.ListFilter.CaptionID  := 10910;   // Category / Kategori
  Result.ListFilter.Title      := 'Category';
  Result.ListFilter.Entity     := 'commons';
  Result.ListFilter.EntityType := C_TYPE_CONTACT_CATEGORIES;
end;

// [workspace].[Tasks]: iş takibi. Tür süzgeci 'View'dır (kaydın ekranı): 1 My Tasks, 2 Team Tasks, 3 Requests,
// 4 Checklists; dört ekran aynı tabloyu ve aynı formu kullanır. Liste yordamı kategori, durum ve öncelik adlarını
// kullanıcının dilinde döndürür (TypeText, ProgressText, PriorityText), bu yüzden dil gönderilir (HasLanguage);
// çok dilli ad sütunu yoktur. Seçim kutusu iş kategorisidir (Commons 1143). Liste sunucunun sırasıyla gösterilir:
// durum, öncelik (yüksekten düşüğe), bitiş tarihi.
class function TEntityDefs.TasksDef: TEntityDef;
const
  C_TYPE_TASK_CATEGORIES = 1143;   // Commons: Task Categories
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'tasks';
  Result.Title       := 'Tasks';
  Result.KeyField    := 'TaskID';
  Result.TypeFilter  := 'View';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('TaskID', 'ID', 70, 12854),
    Column('Title', 'Subject', 320, 11971),
    Column('TypeText', 'Category', 130, 10910),
    Column('ProgressText', 'Status', 110, 12042),
    Column('PriorityText', 'Priority', 100, 12824),
    Column('AssigneeName', 'Responsible', 180, 12514),
    Column('DueAt', 'End date', 130, 11936),
    Column('Completion', 'Progress', 80, 10901)];
  Result.ListFilter.Field      := 'TaskTypeID';
  Result.ListFilter.CaptionID  := 10910;   // Category / Kategori
  Result.ListFilter.Title      := 'Category';
  Result.ListFilter.Entity     := 'commons';
  Result.ListFilter.EntityType := C_TYPE_TASK_CATEGORIES;
end;

// [workspace].[Events]: ajanda. Tür süzgeci 'View'dır (kaydın ekranı): 1 My Calendar, 2 Team Calendar,
// 3 Reminders, 4 Duty Roster; dört ekran aynı tabloyu ve aynı formu kullanır. Liste yordamı tarih / saat metnini
// (WhenText) ve etkinlik türünün adını kullanıcının dilinde (TypeText) döndürür, bu yüzden dil gönderilir.
// Seçim kutusu etkinlik türüdür (Commons 1144). Liste sunucunun sırasıyla gösterilir (başlangıç zamanı);
// tarih aralığı gönderilmez: sunucu son 30 günden ileriye olan kayıtları verir.
class function TEntityDefs.EventsDef: TEntityDef;
const
  C_TYPE_EVENT_TYPES = 1144;   // Commons: Event Types
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'events';
  Result.Title       := 'Calendar';
  Result.KeyField    := 'EventID';
  Result.TypeFilter  := 'View';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('EventID', 'ID', 70, 12854),
    Column('WhenText', 'Start date', 210, 10872),
    Column('Title', 'Subject', 300, 11971),
    Column('TypeText', 'Event type', 120, 23698),
    Column('Location', 'Place', 160, 12568),
    Column('OrganizerName', 'Responsible', 180, 12514)];
  Result.ListFilter.Field      := 'EventTypeID';
  Result.ListFilter.CaptionID  := 23698;   // Event type / Olay türü
  Result.ListFilter.Title      := 'Event type';
  Result.ListFilter.Entity     := 'commons';
  Result.ListFilter.EntityType := C_TYPE_EVENT_TYPES;
end;

// [workspace].[Notes]: notlar. Tür süzgeci 'View'dır (kaydın ekranı = Category): 1 My Notes, 2 Handover Notes,
// 3 Message Templates; üç ekran aynı tabloyu ve aynı formu kullanır. Liste yordamı metnin başını (Preview) ve
// departmanın adını kullanıcının dilinde (DepartmentText) döndürür, bu yüzden dil gönderilir. Seçim kutusu
// departmandır (Commons 1191). Liste sunucunun sırasıyla gösterilir: sabitlenenler önce, sonra günü yeni olan.
class function TEntityDefs.NotesDef: TEntityDef;
const
  C_TYPE_DEPARTMENTS = 1191;   // Commons: Departments
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'notes';
  Result.Title       := 'Notes';
  Result.KeyField    := 'NoteID';
  Result.TypeFilter  := 'View';
  Result.HasLanguage := True;
  Result.HasSubTypes := True;
  Result.ServerOrder := True;
  Result.Columns     := [
    Column('NoteID', 'ID', 70, 12854),
    Column('NoteDate', 'Date', 100, 10741),
    Column('Title', 'Title', 240, 18045),
    Column('Preview', 'Note', 360, 17801),
    Column('DepartmentText', 'Department', 130, 11972),
    Column('AuthorName', 'User', 160, 10344)];
  Result.ListFilter.Field      := 'DepartmentID';
  Result.ListFilter.CaptionID  := 11972;   // Department / Departman
  Result.ListFilter.Title      := 'Department';
  Result.ListFilter.Entity     := 'commons';
  Result.ListFilter.EntityType := C_TYPE_DEPARTMENTS;
end;

// [workspace].[Lists]: dağıtım listeleri (tek ekran, türü yok). MemberCount: listenin üye sayısı.
class function TEntityDefs.ListsDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'lists';
  Result.Title       := 'Distribution Lists';
  Result.KeyField    := 'ListID';
  Result.HasLanguage := False;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('ListID', 'ID', 70, 12854),
    Column('ListName', 'Name', 300, 18229),
    Column('MemberCount', 'Count', 90, 11958),
    Column('Notes', 'Notes', 360, 11035)];
end;

// [system].[EntityForms]: tablo + tür -> form numarası, menü yeri ve menü grubu.
class function TEntityDefs.EntityFormDef: TEntityDef;
begin
  Result             := Default(TEntityDef);
  Result.Name        := 'entityforms';
  Result.Title       := 'Entities';
  Result.KeyField    := 'EntityFormsID';
  Result.HasLanguage := False;
  Result.HasSubTypes := False;
  Result.Columns     := [
    Column('EntityFormsID', 'ID', 60, 12854),
    Column('Entity', 'Entity', 120, 17364),
    Column('Type', 'Type', 70, 16988),
    Column('Title', 'Title', 220, 18045),
    Column('OwnFormID', 'Form ID', 80, 12540),
    Column('FormID', 'Effective form', 110, 20092),
    Column('Order', 'Order', 60, 12239),
    Column('MenuGroup', 'Menu', 110, 10521),
    Column('SubGroup', 'Menu group', 120, 13388)];
end;

class function TEntityDefs.TryTableDef(const AEntity: string; out ADef: TEntityDef): Boolean;
begin
  Result := True;
  if SameText(AEntity, 'system') then
    ADef := SystemDef
  else if SameText(AEntity, 'commons') then
    ADef := CommonDef
  else if SameText(AEntity, 'geographics') then
    ADef := GeographicDef
  else if SameText(AEntity, 'financials') then
    ADef := FinancialDef
  else if SameText(AEntity, 'users') then
    ADef := UserDef
  else if SameText(AEntity, 'entityforms') then
    ADef := EntityFormDef
  else if SameText(AEntity, 'company') then
    ADef := CompanyDef
  else if SameText(AEntity, 'compania') then
    ADef := CompaniaDef
  else if SameText(AEntity, 'operators') then
    ADef := OperatorsDef
  else if SameText(AEntity, 'hotels') then
    ADef := HotelsDef
  else if SameText(AEntity, 'excursions') then
    ADef := ExcursionsDef
  else if SameText(AEntity, 'rooms') then
    ADef := RoomsDef
  else if SameText(AEntity, 'contacts') then
    ADef := ContactsDef
  else if SameText(AEntity, 'tasks') then
    ADef := TasksDef
  else if SameText(AEntity, 'events') then
    ADef := EventsDef
  else if SameText(AEntity, 'notes') then
    ADef := NotesDef
  else if SameText(AEntity, 'lists') then
    ADef := ListsDef
  else if SameText(AEntity, 'persons') then
    ADef := PersonsDef
  else if SameText(AEntity, 'operations') then
    ADef := OperationsDef
  else if SameText(AEntity, 'vehicles') then
    ADef := VehiclesDef
  else if SameText(AEntity, 'regions') then
    ADef := RegionsDef
  else if SameText(AEntity, 'flights') then
    ADef := FlightsDef
  else if SameText(AEntity, 'parameters') then
    ADef := ParametersDef
  else if SameText(AEntity, 'subregions') then
    ADef := SubRegionsDef
  else if SameText(AEntity, 'airportregions') then
    ADef := AirportRegionsDef
  else if SameText(AEntity, 'routeregions') then
    ADef := RouteRegionsDef
  else if SameText(AEntity, 'routesubregions') then
    ADef := RouteSubRegionsDef
  else if SameText(AEntity, 'routehotels') then
    ADef := RouteHotelsDef
  else if SameText(AEntity, 'defaults') then
    ADef := DefaultsDef
  else
  begin
    ADef   := Default(TEntityDef);
    Result := False;
  end;
end;

class procedure TEntityDefs.ApplyTypeRules(var ADef: TEntityDef);
const
  C_CAP_MODULES  = 10571;   // Modules / Modüller
  C_TYPE_MODULES = 1012;
  C_TYPE_FORMS   = 1013;
  C_TYPE_REPORTS = 1014;
  C_TYPE_PRODUCTS = 1011;
  C_CAP_PRODUCT   = 11020;   // Product / Ürün
  C_PRODUCT_DEFAULT = 10118; // HappyVerse for Travel: açılışta seçili ürün (kullanıcı kararı 02.12.2026)
  C_PERSONS_GUIDES  = 1;      // Persons: Guides ekranı (View)
  C_CAP_TYPE        = 10783;  // Type / Tip
  C_TOUR_GUIDE      = 10345;  // OperationPersons: Tour Guide (değer ve adının caption kaydı)
  C_HOTEL_GUIDE     = 10346;  // OperationPersons: Hotel Guide
  C_CAP_BRAND       = 12245;  // Brand / Marka
  C_CAP_MODEL       = 12358;  // Model
  C_CAP_MIN_PAX     = 12056;  // Minimum Pax / Minimum Kişi
  C_OP_AIRCRAFT_BRANDS = 1611;  // Operations: Types
  C_OP_AIRCRAFT_MODELS = 1612;
  C_OP_VEHICLE_BRANDS  = 1631;
  C_OP_VEHICLE_MODELS  = 1632;
  C_OP_VEHICLE_TYPES   = 1633;
var
  LParentType: Integer;
  LPaxRange: Boolean;
  LIndex: Integer;
begin
  // Operations (06.12.2026): modellerde solda markalar, araç tiplerinde modeller durur; seçilen üst kaydın alt
  // kayıtları listelenir (@ReferenceID). Araç model ve tiplerinde Lines / Order en az / en çok kişidir; araç
  // tiplerinde ReferenceName sütunu modeldir. Üst kaydı olmayan türlerde marka, araç tipi dışında kullanım
  // sütunu gösterilmez.
  if SameText(ADef.Name, 'operations') then
  begin
    case ADef.TypeValue of
      C_OP_AIRCRAFT_MODELS: LParentType := C_OP_AIRCRAFT_BRANDS;
      C_OP_VEHICLE_MODELS:  LParentType := C_OP_VEHICLE_BRANDS;
      C_OP_VEHICLE_TYPES:   LParentType := C_OP_VEHICLE_MODELS;
    else
      LParentType := 0;
    end;
    LPaxRange := (ADef.TypeValue = C_OP_VEHICLE_MODELS) or (ADef.TypeValue = C_OP_VEHICLE_TYPES);
    for LIndex := High(ADef.Columns) downto Low(ADef.Columns) do
    begin
      if ((ADef.Columns[LIndex].FieldName = 'ReferenceName') and (LParentType = 0)) or
        ((ADef.Columns[LIndex].FieldName = 'UsageText') and (ADef.TypeValue <> C_OP_VEHICLE_TYPES)) then
        Delete(ADef.Columns, LIndex, 1)
      else if (ADef.Columns[LIndex].FieldName = 'ReferenceName') and (ADef.TypeValue = C_OP_VEHICLE_TYPES) then
        ADef.Columns[LIndex] := Column('ReferenceName', 'Model', 160, C_CAP_MODEL)
      else if LPaxRange and (ADef.Columns[LIndex].FieldName = 'Lines') then
        ADef.Columns[LIndex] := Column('Lines', 'Min pax', 70, C_CAP_MIN_PAX)
      else if LPaxRange and (ADef.Columns[LIndex].FieldName = 'Order') then
        ADef.Columns[LIndex] := Column('Order', 'Max pax', 70);
    end;
    if LParentType > 0 then
    begin
      ADef.Side.Entity := 'operations';
      if LParentType = C_OP_VEHICLE_MODELS then
        ADef.Side.Title := TLocalizer.Caption(C_CAP_MODEL, 'Model')
      else
        ADef.Side.Title := TLocalizer.Caption(C_CAP_BRAND, 'Brand');
      ADef.Side.TypeField   := 'Types';
      ADef.Side.TypeValue   := LParentType;
      ADef.Side.KeyField    := 'OperationID';
      ADef.Side.FilterField := 'ReferenceID';
      ADef.Side.Flat        := True;
    end;
  end;
  // Persons > Guides: ekran iki türü (tur ve otel rehberi) gösterir; seçim kutusu türe göre süzer. Seçili tür
  // New ile açılan kayda yazılır (TypeID).
  if SameText(ADef.Name, 'persons') and (ADef.TypeValue = C_PERSONS_GUIDES) then
  begin
    ADef.ListFilter.Field     := 'TypeID';
    ADef.ListFilter.CaptionID := C_CAP_TYPE;
    ADef.ListFilter.Title     := 'Type';
    ADef.ListFilter.Values    := [C_TOUR_GUIDE, C_HOTEL_GUIDE];
    ADef.ListFilter.Captions  := [C_TOUR_GUIDE, C_HOTEL_GUIDE];
    ADef.ListFilter.Texts     := ['Tour Guide', 'Hotel Guide'];
  end;
  // System > Modules, Forms ve Reports: arama kutusunun yanında ürün seçimi; liste ve (varsa) yandaki modül
  // listesi seçilen ürüne göre gelir.
  if SameText(ADef.Name, 'system') and ((ADef.TypeValue = C_TYPE_MODULES) or (ADef.TypeValue = C_TYPE_FORMS) or
    (ADef.TypeValue = C_TYPE_REPORTS)) then
  begin
    ADef.ListFilter.Field        := 'Product';
    ADef.ListFilter.CaptionID    := C_CAP_PRODUCT;
    ADef.ListFilter.Title        := 'Product';
    ADef.ListFilter.Entity       := 'system';
    ADef.ListFilter.EntityType   := C_TYPE_PRODUCTS;
    ADef.ListFilter.DefaultValue := C_PRODUCT_DEFAULT;
    ADef.ListFilter.ApplyToSide  := True;
  end;
  if SameText(ADef.Name, 'system') and ((ADef.TypeValue = C_TYPE_FORMS) or (ADef.TypeValue = C_TYPE_REPORTS)) then
  begin
    ADef.Side.Entity      := 'system';
    // Başlık caption kaydından gelir (kullanıcının dilinde).
    ADef.Side.Title       := TLocalizer.Caption(C_CAP_MODULES, 'Modules');
    ADef.Side.TypeField   := 'Type';
    ADef.Side.TypeValue   := C_TYPE_MODULES;
    ADef.Side.KeyField    := 'SystemID';
    ADef.Side.FilterField := 'Module';
  end;
end;

end.
