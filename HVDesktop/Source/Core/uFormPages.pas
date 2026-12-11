unit uFormPages;

interface

type
  /// Bir form kaydının ([system].[System], Type 1013) istemcide açtığı ekran.
  ///   FormID      form kaydının numarası (yan menü öğesi ve yetki bu numarayladır)
  ///   Entity      sunucudaki tablo adı ('excursions', 'commons', ...)
  ///   RecordType  tablonun alt türü (0: alt türü yok)
  TFormPage = record
    FormID: Integer;
    Entity: string;
    RecordType: Integer;
  end;

  /// Form numarası -> ekran eşlemesi. [system].[EntityForms] tablosunun istemcideki yerini alır
  /// (kullanıcı kararı 02.12.2026): menü öğesi form numarasını taşır, açılacak ekran buradan bulunur.
  /// Yeni bir ekran yazıldığında C_PAGES listesine satırı eklenir; listede olmayan form menüde görünür
  /// ama "henüz hazır değil" bilgisiyle açılır.
  /// Kullanım:
  ///   if TFormPages.TryFind(LFormID, LPage) then ...
  TFormPages = class
  public
    class function TryFind(AFormID: Integer; out APage: TFormPage): Boolean; static;
    /// Tablonun (AEntity) alt türünü (ARecordType) açan ilk ekran; ör. bildirimden kaydın formunu bulmak için.
    class function TryFindEntity(const AEntity: string; ARecordType: Integer; out APage: TFormPage): Boolean; static;
    /// Listenin tamamı; sunucu eşlemesiyle tutarlılık testi için (HVTests\Source\Contracts).
    class function Pages: TArray<TFormPage>; static;
  end;

implementation

uses
  System.SysUtils;

const
  C_PAGES: array[0..117] of TFormPage = (
    // System Definitions
    (FormID: 11300; Entity: 'captions'; RecordType: 1003),     // Labels
    (FormID: 11301; Entity: 'captions'; RecordType: 1005),     // Messages
    (FormID: 11302; Entity: 'system'; RecordType: 1011),       // Products
    (FormID: 11303; Entity: 'system'; RecordType: 1012),       // Modules
    (FormID: 11304; Entity: 'system'; RecordType: 1013),       // Forms
    (FormID: 11305; Entity: 'system'; RecordType: 1014),       // Reports
    (FormID: 10473; Entity: 'system'; RecordType: 1021),       // Profiles
    (FormID: 10474; Entity: 'usersgrants'; RecordType: 1021),  // Profile Permissions
    (FormID: 10475; Entity: 'users'; RecordType: 1031),        // Users
    (FormID: 10476; Entity: 'usersgrants'; RecordType: 1031),  // User Permissions
    (FormID: 10477; Entity: 'users'; RecordType: 1032),        // Hotel Online Users
    (FormID: 10478; Entity: 'users'; RecordType: 1033),        // Hotel Api (API users)
    (FormID: 10484; Entity: 'compania'; RecordType: 0),        // Company (form kaydı şu an pasif)
    // Common Definitions: Geographics
    (FormID: 11201; Entity: 'geographics'; RecordType: 1111),
    (FormID: 11202; Entity: 'geographics'; RecordType: 1112),
    (FormID: 11203; Entity: 'geographics'; RecordType: 1113),
    (FormID: 11204; Entity: 'geographics'; RecordType: 1114),
    (FormID: 11205; Entity: 'geographics'; RecordType: 1115),
    (FormID: 11206; Entity: 'geographics'; RecordType: 1116),
    (FormID: 11207; Entity: 'geographics'; RecordType: 1117),
    (FormID: 11208; Entity: 'geographics'; RecordType: 1118),
    (FormID: 11209; Entity: 'geographics'; RecordType: 1119),
    (FormID: 11210; Entity: 'geographics'; RecordType: 1120),
    (FormID: 11211; Entity: 'geographics'; RecordType: 1121),
    (FormID: 11212; Entity: 'geographics'; RecordType: 1122),
    (FormID: 12044; Entity: 'geographics'; RecordType: 1123),
    (FormID: 12261; Entity: 'geographics'; RecordType: 1124),
    // Common Definitions: Financials
    (FormID: 11214; Entity: 'financials'; RecordType: 1131),
    (FormID: 11215; Entity: 'financials'; RecordType: 1132),
    (FormID: 11216; Entity: 'financials'; RecordType: 1133),
    (FormID: 11217; Entity: 'financials'; RecordType: 1134),
    (FormID: 11218; Entity: 'financials'; RecordType: 1135),
    (FormID: 11936; Entity: 'financials'; RecordType: 1136),
    (FormID: 12046; Entity: 'financials'; RecordType: 1137),
    // Common Definitions: Commons
    (FormID: 11221; Entity: 'commons'; RecordType: 1151),
    (FormID: 11222; Entity: 'commons'; RecordType: 1152),
    (FormID: 11223; Entity: 'commons'; RecordType: 1153),
    (FormID: 11224; Entity: 'commons'; RecordType: 1154),
    (FormID: 11225; Entity: 'commons'; RecordType: 1155),
    (FormID: 11226; Entity: 'commons'; RecordType: 1156),
    (FormID: 11227; Entity: 'commons'; RecordType: 1157),
    (FormID: 11228; Entity: 'commons'; RecordType: 1158),
    (FormID: 10236; Entity: 'commons'; RecordType: 1159),
    (FormID: 11230; Entity: 'commons'; RecordType: 1171),
    (FormID: 11231; Entity: 'commons'; RecordType: 1172),
    (FormID: 11232; Entity: 'commons'; RecordType: 1173),
    (FormID: 11233; Entity: 'commons'; RecordType: 1174),
    (FormID: 11234; Entity: 'commons'; RecordType: 1175),
    (FormID: 11235; Entity: 'commons'; RecordType: 1176),
    (FormID: 11236; Entity: 'commons'; RecordType: 1177),
    (FormID: 11237; Entity: 'commons'; RecordType: 1178),
    (FormID: 11238; Entity: 'commons'; RecordType: 1179),
    (FormID: 12041; Entity: 'commons'; RecordType: 1191),
    (FormID: 12042; Entity: 'commons'; RecordType: 1192),
    (FormID: 11931; Entity: 'commons'; RecordType: 1193),
    (FormID: 11932; Entity: 'commons'; RecordType: 1194),
    (FormID: 11239; Entity: 'commons'; RecordType: 1195),
    (FormID: 11240; Entity: 'commons'; RecordType: 1196),
    (FormID: 11241; Entity: 'commons'; RecordType: 1197),
    (FormID: 10491; Entity: 'commons'; RecordType: 1141),      // Workspace: Contact Categories
    (FormID: 10487; Entity: 'commons'; RecordType: 1143),      // Workspace: Task Categories
    (FormID: 10492; Entity: 'commons'; RecordType: 1144),      // Workspace: Event Types
    (FormID: 10218; Entity: 'contacts'; RecordType: 0),        // Workspace: Contacts
    (FormID: 10219; Entity: 'contacts'; RecordType: 1),        // Workspace: Emergency Numbers
    (FormID: 10220; Entity: 'lists'; RecordType: 0),           // Workspace: Distribution Lists
    (FormID: 10216; Entity: 'tasks'; RecordType: 1),           // Workspace: My Tasks
    (FormID: 10488; Entity: 'tasks'; RecordType: 2),           // Workspace: Team Tasks
    (FormID: 10485; Entity: 'tasks'; RecordType: 3),           // Workspace: Requests
    (FormID: 10486; Entity: 'tasks'; RecordType: 4),           // Workspace: Checklists
    (FormID: 10212; Entity: 'events'; RecordType: 1),          // Workspace: My Calendar
    (FormID: 10213; Entity: 'events'; RecordType: 2),          // Workspace: Team Calendar
    (FormID: 10214; Entity: 'events'; RecordType: 3),          // Workspace: Reminders
    (FormID: 10215; Entity: 'events'; RecordType: 4),          // Workspace: Duty Roster
    (FormID: 10490; Entity: 'notes'; RecordType: 1),           // Workspace: My Notes
    (FormID: 10460; Entity: 'notes'; RecordType: 2),           // Workspace: Handover Notes
    (FormID: 10456; Entity: 'notes'; RecordType: 3),           // Workspace: Message Templates
    (FormID: 10221; Entity: 'channels'; RecordType: 1),        // Workspace: Chat
    (FormID: 10222; Entity: 'channels'; RecordType: 2),        // Workspace: Channels
    (FormID: 11242; Entity: 'channels'; RecordType: 3),        // Workspace: Announcements
    (FormID: 10211; Entity: 'notifications'; RecordType: 0),   // Workspace: Notifications
    (FormID: 10170; Entity: 'notificationsettings'; RecordType: 0),   // Notification Settings
    // Tour Operators, Hotels: Order = 0 kayıtlar (10172, 10181) modülün dashboard'u ve grup başlığıdır, sayfa
    // açmaz; listeler Order 1 kayıtlarındadır (kullanıcı kararı 05.12.2026, Sql\047).
    (FormID: 10174; Entity: 'operators'; RecordType: 0),       // Tour Operators (liste)
    (FormID: 10183; Entity: 'hotels'; RecordType: 0),          // Hotels (liste)
    (FormID: 10184; Entity: 'rooms'; RecordType: 0),           // Hotel Rooms
    (FormID: 10186; Entity: 'mappshotel'; RecordType: 0),      // Hotel Mappings (otel x operatör matrisi)
    (FormID: 10187; Entity: 'mappsroom'; RecordType: 0),       // Hotel Room Mappings (oda x operatör, otel + sezon)
    (FormID: 10185; Entity: 'mappsboard'; RecordType: 0),      // Code Mappings (pansiyon tipi x operatör)
    // Excursions
    (FormID: 10199; Entity: 'excursions'; RecordType: 10402),  // Tours
    (FormID: 10201; Entity: 'excursions'; RecordType: 10403),  // Restaurants
    (FormID: 10202; Entity: 'excursions'; RecordType: 10404),  // Visiting Places
    (FormID: 10203; Entity: 'excursions'; RecordType: 10409),  // General / Other
    (FormID: 10209; Entity: 'company'; RecordType: 7),         // Tour Company
    (FormID: 10206; Entity: 'persons'; RecordType: 1),         // Guides (Tour Guide + Hotel Guide)
    // Transfer Operations, Flights
    (FormID: 11248; Entity: 'company'; RecordType: 5),         // Transfer companies
    (FormID: 11253; Entity: 'company'; RecordType: 6),         // Flight companies
    (FormID: 12241; Entity: 'persons'; RecordType: 2),         // Operation Persons: Transferists
    (FormID: 12242; Entity: 'persons'; RecordType: 3),         // Drivers
    // Operasyon sözlüğü ([operation].[Operations]; RecordType = Types)
    (FormID: 11244; Entity: 'operations'; RecordType: 1631),   // Vehicle Brands
    (FormID: 11245; Entity: 'operations'; RecordType: 1632),   // Vehicle Models
    (FormID: 11246; Entity: 'operations'; RecordType: 1633),   // Vehicle Types
    (FormID: 11247; Entity: 'operations'; RecordType: 1634),   // Vehicle Fuel Types
    (FormID: 11251; Entity: 'operations'; RecordType: 1611),   // Aircraft Brands
    (FormID: 11252; Entity: 'operations'; RecordType: 1612),   // Aircraft Models
    (FormID: 11249; Entity: 'vehicles'; RecordType: 0),        // Vehicles
    (FormID: 12248; Entity: 'regions'; RecordType: 0),         // Bölge Kombinasyonları (TfrmRegionCombinations)
    (FormID: 11254; Entity: 'flights'; RecordType: 1614),      // Flight Codes
    (FormID: 10226; Entity: 'parameters'; RecordType: 0),      // Operational Settings
    (FormID: 12260; Entity: 'routeregions'; RecordType: 103),  // Havaalanı Bölge Ayarları (TfrmRouteSettings; Sql\059)
    (FormID: 10224; Entity: 'routeregions'; RecordType: 101),  // Rota Ayarları (TfrmRouteSettings; Sql\060)
    (FormID: 10225; Entity: 'routehotels'; RecordType: 0),     // Hotel Settings
    (FormID: 12293; Entity: 'defaults'; RecordType: 0),        // Operation Defaults
    (FormID: 12295; Entity: 'routesubregions'; RecordType: 0), // Route Sub Region Settings
    // Excursions
    (FormID: 10204; Entity: 'excursiondetails'; RecordType: 0), // Tour Details (TfrmTourDetails; Sql\065)
    (FormID: 10205; Entity: 'pickuptimes'; RecordType: 0),      // Pick Up Times (TfrmPickUpTimes; Sql\066)
    (FormID: 10207; Entity: 'guidehotels'; RecordType: 0),      // Guides Hotels (TfrmGuideHotels; Sql\067)
    (FormID: 10208; Entity: 'stops'; RecordType: 0),            // Sales Parameters (TfrmSalesParameters; Sql\068)
    (FormID: 10210; Entity: 'cocktails'; RecordType: 0),        // Cocktail Times (TfrmCocktails; Sql\069)
    (FormID: 10323; Entity: 'cocktails'; RecordType: 1)         // Cocktail Hours, Operations > Tours: aynı ekran
  );

class function TFormPages.TryFind(AFormID: Integer; out APage: TFormPage): Boolean;
var
  LPage: TFormPage;
begin
  Result := False;
  APage  := Default(TFormPage);
  for LPage in C_PAGES do
  begin
    if (AFormID > 0) and (LPage.FormID = AFormID) and not Result then
    begin
      APage  := LPage;
      Result := True;
    end;
  end;
end;

class function TFormPages.TryFindEntity(const AEntity: string; ARecordType: Integer; out APage: TFormPage): Boolean;
var
  LPage: TFormPage;
begin
  Result := False;
  APage  := Default(TFormPage);
  for LPage in C_PAGES do
  begin
    if not Result and SameText(LPage.Entity, AEntity) and (LPage.RecordType = ARecordType) then
    begin
      APage  := LPage;
      Result := True;
    end;
  end;
end;

class function TFormPages.Pages: TArray<TFormPage>;
var
  LIndex: Integer;
begin
  SetLength(Result, Length(C_PAGES));
  for LIndex := Low(C_PAGES) to High(C_PAGES) do
    Result[LIndex - Low(C_PAGES)] := C_PAGES[LIndex];
end;

end.
