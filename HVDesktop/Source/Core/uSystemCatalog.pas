unit uSystemCatalog;

interface

uses
  uApiClient;

const
  C_SYSTEM_TYPE_MODULES   = 1012;
  C_SYSTEM_TYPE_FORMS     = 1013;
  C_SYSTEM_TYPE_REPORTS   = 1014;
  C_SYSTEM_PRODUCT_TRAVEL = 10118;  // HappyVerse for Travel
  C_START_DASHBOARD       = -1;     // TSystemCatalog.StartForm: kartlı Dashboard sayfası

type
  /// [system].[System] tablosundan bir modül, form ya da rapor kaydı.
  ///   ModuleID  kaydın Module alanı: modülde ana modül, form ve raporda bağlı olduğu modül
  ///   Order     0: başlık kaydı (ana modül, form grubu); > 0: başlığın altındaki kayıt
  ///   Name      kullanıcının dilindeki ad (yoksa İngilizcesi)
  ///   NameEN    İngilizce ad: kullanıcının dilinden bağımsız kurallar için (IsOverviewName)
  TSystemRow = record
    SystemID: Integer;
    RecordType: Integer;
    ModuleID: Integer;
    Order: Integer;
    IconID: Integer;
    Name: string;
    NameEN: string;
  end;

  /// Modülün açılış sayfası seçilirken bir form (TSystemCatalog.StartForm).
  ///   IsReady  formun bu istemcide açılabilen kendi ekranı var
  ///   CanOpen  kullanıcının formu açma yetkisi var
  TStartForm = record
    NameEN: string;
    IsReady: Boolean;
    CanOpen: Boolean;
    constructor Create(const ANameEN: string; AIsReady: Boolean; ACanOpen: Boolean);
  end;

  /// Kartın görünürlüğü: her zaman; yalnızca kart aramasında; hiçbir zaman.
  TCardShow = (csAlways, csSearch, csNever);

  /// Kartlı Dashboard'da bir formun yeri (TSystemCatalog.CardPlaces).
  ///   Index    formun, verilen listedeki sırası
  ///   Title    grup başlığı (form kaydındaki ad); boşsa kart gruba bağlı değildir
  ///   Show     kartın görünürlüğü
  TCardPlace = record
    Index: Integer;
    Title: string;
    Show: TCardShow;
  end;

  /// Ürünün (HappyVerse for Travel) modül, form ve rapor kayıtlarının bellekteki kopyası.
  /// Girişten sonra bir kez yüklenir (Load); menü ve modül ekranları sunucuya yeniden sormaz
  /// (kullanıcı kararı 02.12.2026). Yalnızca aktif (Status = 1) kayıtlar tutulur; sıra sunucunun
  /// standart sırasıdır (Type, Group, Lines, Order). Dil değişince ya da yeniden girişte Load yinelenir.
  /// Kullanım:
  ///   TSystemCatalog.Load(FClient, TLocalizer.Language);
  ///   LForms := TSystemCatalog.Rows(C_SYSTEM_TYPE_FORMS, LModuleID);
  TSystemCatalog = class
  strict private
    class var FRows: TArray<TSystemRow>;
    class procedure AddRows(const AJson: string); static;
  public
    class procedure Clear; static;
    /// Üç türü sunucudan okur. Hata olursa exception yükselir; o ana kadar okunan türler bellekte kalır.
    class procedure Load(AClient: THVApiClient; const ALanguage: string); static;
    /// Türün kayıtları; AModuleID > 0 ise yalnızca Module alanı bu olanlar.
    class function Rows(AType: Integer; AModuleID: Integer = 0): TArray<TSystemRow>; static;
    /// Kaydın yan menüdeki simgesi (simge yazı tipindeki karakter); atanmamışsa ADefault.
    /// Simgeler C_GLYPHS listesindedir; kodlar Other operations > Font icons sayfasından seçilir.
    ///   FNav.AddItem(LRow.Name, TSystemCatalog.Glyph(LRow.SystemID, C_GLYPH_PAGE), LRow.SystemID);
    class function Glyph(ASystemID: Integer; const ADefault: string): string; static;
    /// Form kartının simgesi: önce numarasına atanan (C_GLYPHS), yoksa İngilizce adına uyan (C_NAME_GLYPHS), o da
    /// yoksa ADefault. Web'de aynı kural: formCards.ts cardGlyphOf.
    class function FormGlyph(AFormID: Integer; const ANameEN: string; const ADefault: string): string; static;
    /// Modülün kartlarının sırası, grupları ve görünürlüğü. AFormIDs modülün formlarıdır (menü sırasıyla), AGroups
    /// aynı sırada her formun üstündeki başlık kaydının adı (yoksa boş), ACanOpen kullanıcının formu açabilmesi.
    /// Her form sonuçta bir kez yer alır; kartı görünmeyen form da (csNever) numarasıyla açılabilsin diye listededir.
    /// Web'de aynı kural: formCards.ts groupCards.
    ///   1. Kartları kodda tanımlı modül (C_CARDS; ör. Contracts > Hotel): o sıra, grupsuz
    ///   2. Birden çok başlığı olan modülde o başlıklar, kayıtların sırasıyla; başlıksız formlar en başta durur
    ///   3. Diğer modüllerde grup yoktur, menü sırası kalır
    class function CardPlaces(AModuleID: Integer; const AFormIDs: TArray<Integer>; const AGroups: TArray<string>;
      const ACanOpen: TArray<Boolean>): TArray<TCardPlace>; static;
    /// Form, modülün izleme formu mu: İngilizce adında "Monitor" ya da "Dashboard" kelimesi geçer (ör. Contract
    /// Monitor). Alt modüle tıklanınca bu form doğrudan açılır (StartForm).
    class function IsOverviewName(const ANameEN: string): Boolean; static;
    /// Form, modülün "Dashboard" kaydı mı (İngilizce adı tam olarak Dashboard). Kendi ekranı yoksa bu kayıt, modülün
    /// kartlı Dashboard sayfasının kendisidir.
    class function IsDashboardName(const ANameEN: string): Boolean; static;
    /// Modül açılırken gösterilecek formun AForms içindeki sırası; C_START_DASHBOARD: kartlı Dashboard sayfası.
    /// AForms menü sırasındadır. Web'de aynı kural: catalog.ts startFormOf.
    ///   1. Yetkisi olan ilk izleme formu. Ekranı olmayan Monitor atlanır; ekranı olmayan Dashboard kaydı atlanmaz,
    ///      kartlı Dashboard'u açar (kullanıcı isteği 29.12.2026)
    ///   2. İzleme formu yoksa tek formlu modülün o formu (yetki varsa)
    ///   3. Kartlı Dashboard
    class function StartForm(const AForms: TArray<TStartForm>): Integer; static;
    /// Alt modülün ana modülünün adı (yol metninin başı, ör. Contracts > Hotel); modülün ana modülü yoksa boş.
    /// Web'de aynı kural: catalog.ts mainModuleName.
    ///   TSystemCatalog.MainModuleName(TSystemCatalog.Rows(C_SYSTEM_TYPE_MODULES), LModuleID);
    class function MainModuleName(const AModules: TArray<TSystemRow>; AModuleID: Integer): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  System.StrUtils,
  uJsonHelper;

const
  C_ENTITY_SYSTEM = 'system';
  C_STATUS_ACTIVE = 1;
  C_DASHBOARD_NAME   = 'Dashboard';
  C_OVERVIEW_PATTERN = '\b(monitor|dashboard)\b';

type
  TSystemGlyph = record
    SystemID: Integer;
    Glyph: string;
  end;

  TNameGlyph = record
    Pattern: string;
    Glyph: string;
  end;

  /// ckMain    kart; ckTab formlarının da açıldığı ana ekran
  /// ckCard    kart
  /// ckTab     ana ekranın sekmesi: kartı yalnızca aramada görünür; kullanıcı ana ekranların hiçbirini açamıyor ama
  ///           bu formu açabiliyorsa her zaman
  /// ckHidden  kendi ekranı yok, işi başka ekranın düğmesinden yapılır: kartı yok
  TCardKind = (ckMain, ckCard, ckTab, ckHidden);

  TCardRow = record
    ModuleID: Integer;
    FormID: Integer;
    Kind: TCardKind;
  end;

const
  // Modül ve form simgeleri (kullanıcı seçimi 02.12.2026). Yeni simge: satır eklenir, dizi sınırı artırılır.
  // Benzer adlı modüller aynı simgeyi taşır (ör. üç Tours modülü).
  C_GLYPHS: array[0..82] of TSystemGlyph = (
    (SystemID: 10126; Glyph: #$E9A4),   // Definitions
    (SystemID: 10127; Glyph: #$E7F4),   // System Definitions
    (SystemID: 10133; Glyph: #$E9F5),   // Common Definitions
    (SystemID: 10128; Glyph: #$E731),   // Tour Operators
    (SystemID: 10129; Glyph: #$EC0B),   // Hotels
    (SystemID: 10130; Glyph: #$E7E3),   // Excursions
    (SystemID: 10132; Glyph: #$E806),   // Transfer Operations
    (SystemID: 10131; Glyph: #$E709),   // Flights
    (SystemID: 10135; Glyph: #$EC0B),   // Contracts > Hotel
    (SystemID: 10136; Glyph: #$E7E3),   // Contracts > Tours
    (SystemID: 10137; Glyph: #$E806),   // Contracts > Transfer and Services
    (SystemID: 10144; Glyph: #$E7E3),   // Operations > Tours
    (SystemID: 10145; Glyph: #$E806),   // Operations > Transfer Operation
    (SystemID: 10138; Glyph: #$EB05),   // Contracts > Yield
    (SystemID: 10140; Glyph: #$E909),   // Contracts > Online
    (SystemID: 10146; Glyph: #$E909),   // Operations > Online Services
    (SystemID: 10151; Glyph: #$E909),   // Back Office > Online Transactions
    // Formlar (modülün kartları); web'deki karşılığı formCards.ts C_FORM_GLYPHS
    (SystemID: 10240; Glyph: #$E70F),   // Contracts > Hotel > Contract Entry
    (SystemID: 10239; Glyph: #$E7B3),   // Contract Monitor
    (SystemID: 10241; Glyph: #$E8D7),   // Contract Rooms
    (SystemID: 10248; Glyph: #$E9F9),   // Contract Reports
    (SystemID: 10242; Glyph: #$E787),   // Contract Periods
    (SystemID: 10243; Glyph: #$E8EC),   // Contract Rates
    (SystemID: 10244; Glyph: #$E945),   // Actions
    (SystemID: 10245; Glyph: #$E734),   // Special Offers
    (SystemID: 10247; Glyph: #$EB05),   // Yield
    (SystemID: 10246; Glyph: #$E8C8),   // Contract Copying
    (SystemID: 12269; Glyph: #$E898),   // Contract Imports
    (SystemID: 12208; Glyph: #$E81C),   // Contract Revision
    (SystemID: 12209; Glyph: #$E74D),   // Contract Recycle
    (SystemID: 10249; Glyph: #$E71B),   // EDF & Giata Control
    (SystemID: 12107; Glyph: #$E721),   // PreBooking Query
    // Common Definitions > Geographical Definitions
    (SystemID: 11201; Glyph: #$E909),   // Continents
    (SystemID: 11202; Glyph: #$E7C1),   // Countries
    (SystemID: 11203; Glyph: #$E731),   // Cities
    (SystemID: 11204; Glyph: #$E707),   // Regions
    (SystemID: 11205; Glyph: #$E81E),   // Sub Regions
    (SystemID: 11206; Glyph: #$E709),   // Airports
    (SystemID: 11207; Glyph: #$E8AB),   // Transfer Routes
    (SystemID: 11208; Glyph: #$E8C1),   // Languages
    (SystemID: 11209; Glyph: #$E81D),   // Operation Areas
    (SystemID: 11210; Glyph: #$E821),   // Airport Terminals
    (SystemID: 11211; Glyph: #$E716),   // Meeting Points
    (SystemID: 11212; Glyph: #$E80F),   // Branch Offices
    (SystemID: 12044; Glyph: #$EAFC),   // Markets
    (SystemID: 12261; Glyph: #$E806),   // Transfer Zones
    // Common Definitions > Financial Definitions
    (SystemID: 11214; Glyph: #$E825),   // Banks
    (SystemID: 11215; Glyph: #$E8CB),   // Currency Units
    (SystemID: 11216; Glyph: #$E8EF),   // VAT and Tax Types
    (SystemID: 11217; Glyph: #$ED5E),   // Units
    (SystemID: 11218; Glyph: #$E80F),   // Bank Branches
    (SystemID: 11936; Glyph: #$E8C7),   // Credit Cards
    (SystemID: 12046; Glyph: #$E8EC),   // Product/Service Tax Rates
    // Common Definitions > Common Definitions
    (SystemID: 11221; Glyph: #$EC32),   // Board Types
    (SystemID: 11222; Glyph: #$E8D7),   // Room Types
    (SystemID: 11223; Glyph: #$E902),   // Operational Groups
    (SystemID: 11224; Glyph: #$E7BF),   // Sales Types
    (SystemID: 11225; Glyph: #$E8B7),   // Transfer Types
    (SystemID: 11226; Glyph: #$E90F),   // Service Types
    (SystemID: 11227; Glyph: #$E7E3),   // Excursion Service Types
    (SystemID: 11228; Glyph: #$E719),   // Transfer Extras
    (SystemID: 10236; Glyph: #$E9D5),   // Service Details
    // Common Definitions > Common Categories
    (SystemID: 11230; Glyph: #$E734),   // Hotel Stars
    (SystemID: 11231; Glyph: #$E8B7),   // Hotel Categories
    (SystemID: 11232; Glyph: #$E930),   // Hotel Features
    (SystemID: 11233; Glyph: #$E805),   // Hotel Activities
    (SystemID: 11234; Glyph: #$E731),   // Hotel Buildings
    (SystemID: 11235; Glyph: #$E8A9),   // Room Categories
    (SystemID: 11236; Glyph: #$E8B9),   // Room Views
    (SystemID: 11237; Glyph: #$E9E9),   // Room Features
    (SystemID: 11238; Glyph: #$E707),   // Hotel Locations
    // Common Definitions > Other Definitions
    (SystemID: 12041; Glyph: #$F003),   // Departments
    (SystemID: 12042; Glyph: #$E8D4),   // Department Positions
    (SystemID: 11931; Glyph: #$E77B),   // Contact Names
    (SystemID: 11932; Glyph: #$E8E1),   // Point Names
    (SystemID: 11239; Glyph: #$E70B),   // Note Categories
    (SystemID: 11240; Glyph: #$F000),   // EB Note Categories
    (SystemID: 11241; Glyph: #$E706),   // Seasons
    // System Definitions
    (SystemID: 11302; Glyph: #$ED43),   // System Definitions > Products
    (SystemID: 11303; Glyph: #$E8A9),   // System Definitions > Modules
    (SystemID: 11304; Glyph: #$E737),   // System Definitions > Forms
    (SystemID: 11305; Glyph: #$E749),   // System Definitions > Reports
    (SystemID: 10473; Glyph: #$E8D4)    // System Definitions > Profiles
  );

  // Numarasına simge atanmamış formların simgesi İngilizce adından bulunur: ada uyan ilk satır geçerlidir, bu yüzden
  // özel sözcükler önce gelir (ör. "Flight Companies" şirket, "Hotel Mappings" eşleştirme simgesini alır).
  // Web'deki karşılığı formCards.ts C_NAME_GLYPHS; iki listenin aynı kaldığını formCards.test.ts denetler.
  C_NAME_GLYPHS: array[0..51] of TNameGlyph = (
    (Pattern: '\b(dashboard|monitor)\b'; Glyph: #$E7B3),
    (Pattern: '\b(grants?|permissions?|authori[sz]ations?)\b'; Glyph: #$E8D7),
    (Pattern: '\b(settings?|parameters?|defaults)\b'; Glyph: #$E713),
    (Pattern: '\b(mappings?|matching|giata|edf)\b'; Glyph: #$E71B),
    (Pattern: '\b(query|quer(y|ies)|inquir(y|ies)|search)\b'; Glyph: #$E721),
    (Pattern: '\b(reports?|statistics?|analysis)\b'; Glyph: #$E9F9),
    (Pattern: '\b(copy|copying|copies)\b'; Glyph: #$E8C8),
    (Pattern: '\b(imports?|uploads?)\b'; Glyph: #$E898),
    (Pattern: '\b(recycle|deleted)\b'; Glyph: #$E74D),
    (Pattern: '\b(revisions?|history|logs?)\b'; Glyph: #$E81C),
    (Pattern: '\b(entry|entries)\b'; Glyph: #$E70F),
    (Pattern: '\b(templates?|e-?mails?)\b'; Glyph: #$E715),
    (Pattern: '\b(notes?)\b'; Glyph: #$E70B),
    (Pattern: '\b(notifications?|reminders?)\b'; Glyph: #$EA8F),
    (Pattern: '\b(announcements?)\b'; Glyph: #$E789),
    (Pattern: '\b(chat|channels?|messages?)\b'; Glyph: #$E8BD),
    (Pattern: '\b(emergency|phones?)\b'; Glyph: #$E717),
    (Pattern: '\b(calendar|events?|periods?|seasons?)\b'; Glyph: #$E787),
    (Pattern: '\b(tasks?|checklists?|requests?)\b'; Glyph: #$E9D5),
    (Pattern: '\b(contacts?|drivers?|transferists?|persons?)\b'; Glyph: #$E77B),
    (Pattern: '\b(guides?)\b'; Glyph: #$E7BE),
    (Pattern: '\b(users?)\b'; Glyph: #$E716),
    (Pattern: '\b(lists?|groups?|departments?|operators?)\b'; Glyph: #$E902),
    (Pattern: '\b(cocktails?|restaurants?|boards?|meals?)\b'; Glyph: #$EC32),
    (Pattern: '\b(roster|shifts?|times?|hours?)\b'; Glyph: #$E917),
    (Pattern: '\b(labels?|captions?|languages?)\b'; Glyph: #$E8D2),
    (Pattern: '\b(allotments?|yield)\b'; Glyph: #$EB05),
    (Pattern: '\b(special offers?)\b'; Glyph: #$E734),
    (Pattern: '\b(actions?)\b'; Glyph: #$E945),
    (Pattern: '\b(currenc(y|ies)|exchange|payments?|settlements?|invoices?|accounts?|credit cards?)\b'; Glyph: #$E8C7),
    (Pattern: '\b(banks?|branch(es)?)\b'; Glyph: #$E825),
    (Pattern: '\b(tax(es)?|vat|commissions?)\b'; Glyph: #$E8EF),
    (Pattern: '\b(brands?)\b'; Glyph: #$E8EC),
    (Pattern: '\b(models?)\b'; Glyph: #$E9E9),
    (Pattern: '\b(compan(y|ies)|providers?|positions?)\b'; Glyph: #$E821),
    (Pattern: '\b(flights?|aircrafts?|airlines?|airports?)\b'; Glyph: #$E709),
    (Pattern: '\b(extras?|services?)\b'; Glyph: #$E719),
    (Pattern: '\b(vehicles?|transfers?)\b'; Glyph: #$E806),
    (Pattern: '\b(rates?|prices?|costs?|codes?)\b'; Glyph: #$E8EC),
    (Pattern: '\b(class(es)?|scores?)\b'; Glyph: #$E734),
    (Pattern: '\b(categor(y|ies))\b'; Glyph: #$E8B7),
    (Pattern: '\b(views?|sights?)\b'; Glyph: #$E7B3),
    (Pattern: '\b(countr(y|ies)|markets?|nationalit(y|ies))\b'; Glyph: #$E7C1),
    (Pattern: '\b(continents?|areas?)\b'; Glyph: #$E909),
    (Pattern: '\b(routes?|directions?)\b'; Glyph: #$E8AB),
    (Pattern: '\b(regions?|zones?|places?)\b'; Glyph: #$E707),
    (Pattern: '\b(rooms?)\b'; Glyph: #$E8D7),
    (Pattern: '\b(hotels?|buildings?|cit(y|ies))\b'; Glyph: #$E731),
    (Pattern: '\b(tours?|excursions?)\b'; Glyph: #$E7E3),
    (Pattern: '\b(reservations?|bookings?)\b'; Glyph: #$EADF),
    (Pattern: '\b(contracts?|documents?|factsheets?|files?)\b'; Glyph: #$F000),
    (Pattern: '\b(products?|units?)\b'; Glyph: #$F158)
  );

  // Kartlı Dashboard'da kartları kodda tanımlı modüller; satırlar kart sırasındadır (kullanıcı isteği 29.12.2026: Otel
  // modülünün kartları azaltıldı). Modülün burada olmayan formları sona, menüdeki sırayla eklenir ve görünür.
  // Web'deki karşılığı formCards.ts C_CARDS; iki listenin aynı kaldığını formCards.test.ts denetler.
  C_CARDS: array[0..14] of TCardRow = (
    (ModuleID: 10135; FormID: 10240; Kind: ckMain),  // Contract Entry
    (ModuleID: 10135; FormID: 10239; Kind: ckMain),  // Contract Monitor
    (ModuleID: 10135; FormID: 10241; Kind: ckTab),  // Contract Rooms
    (ModuleID: 10135; FormID: 10242; Kind: ckTab),  // Contract Periods
    (ModuleID: 10135; FormID: 10243; Kind: ckTab),  // Contract Rates
    (ModuleID: 10135; FormID: 10244; Kind: ckTab),  // Actions
    (ModuleID: 10135; FormID: 10245; Kind: ckTab),  // Special Offers
    (ModuleID: 10135; FormID: 10247; Kind: ckCard),  // Yield
    (ModuleID: 10135; FormID: 10248; Kind: ckCard),  // Contract Reports
    (ModuleID: 10135; FormID: 10249; Kind: ckCard),  // EDF & Giata Control
    (ModuleID: 10135; FormID: 10246; Kind: ckHidden),  // Contract Copying
    (ModuleID: 10135; FormID: 12269; Kind: ckHidden),  // Contract Imports
    (ModuleID: 10135; FormID: 12208; Kind: ckHidden),  // Contract Revision
    (ModuleID: 10135; FormID: 12209; Kind: ckHidden),  // Contract Recycle
    (ModuleID: 10135; FormID: 12107; Kind: ckHidden)   // PreBooking Query
  );

constructor TStartForm.Create(const ANameEN: string; AIsReady: Boolean; ACanOpen: Boolean);
begin
  NameEN  := ANameEN;
  IsReady := AIsReady;
  CanOpen := ACanOpen;
end;

class procedure TSystemCatalog.Clear;
begin
  FRows := nil;
end;

class procedure TSystemCatalog.AddRows(const AJson: string);
var
  LIndex: Integer;
  LItem: TSystemRow;
  LItems: TJSONValue;
  LJson: TJSONValue;
  LRow: TJSONObject;
begin
  LJson := TJSONObject.ParseJSONValue(AJson);
  try
    LItems := nil;
    if LJson is TJSONObject then
      LItems := TJsonHelper.Find(TJSONObject(LJson), 'items');
    if LItems is TJSONArray then
    begin
      for LIndex := 0 to TJSONArray(LItems).Count - 1 do
      begin
        if TJSONArray(LItems).Items[LIndex] is TJSONObject then
        begin
          LRow := TJSONObject(TJSONArray(LItems).Items[LIndex]);
          if TJsonHelper.Int(LRow, 'Status') = C_STATUS_ACTIVE then
          begin
            LItem.SystemID   := TJsonHelper.Int(LRow, 'SystemID');
            LItem.RecordType := TJsonHelper.Int(LRow, 'Type');
            LItem.ModuleID   := TJsonHelper.Int(LRow, 'Module');
            LItem.Order      := TJsonHelper.Int(LRow, 'Order');
            LItem.IconID     := TJsonHelper.Int(LRow, 'IconID');
            LItem.NameEN     := TJsonHelper.Str(LRow, 'NameEN');
            LItem.Name       := TJsonHelper.Str(LRow, 'NameUser');
            if LItem.Name = '' then
              LItem.Name := LItem.NameEN;
            FRows := FRows + [LItem];
          end;
        end;
      end;
    end;
  finally
    LJson.Free;
  end;
end;

class procedure TSystemCatalog.Load(AClient: THVApiClient; const ALanguage: string);
const
  C_TYPES: array[0..2] of Integer = (C_SYSTEM_TYPE_MODULES, C_SYSTEM_TYPE_FORMS, C_SYSTEM_TYPE_REPORTS);
var
  LType: Integer;
begin
  Clear;
  for LType in C_TYPES do
    AddRows(AClient.EntityList(C_ENTITY_SYSTEM, Format('{"Language":"%s","Type":%d,"Product":%d}',
      [ALanguage, LType, C_SYSTEM_PRODUCT_TRAVEL])));
end;

class function TSystemCatalog.Glyph(ASystemID: Integer; const ADefault: string): string;
var
  LGlyph: TSystemGlyph;
begin
  Result := ADefault;
  for LGlyph in C_GLYPHS do
  begin
    if LGlyph.SystemID = ASystemID then
      Result := LGlyph.Glyph;
  end;
end;

class function TSystemCatalog.FormGlyph(AFormID: Integer; const ANameEN: string; const ADefault: string): string;
var
  LIndex: Integer;
begin
  Result := ADefault;
  for LIndex := High(C_NAME_GLYPHS) downto 0 do
  begin
    if TRegEx.IsMatch(ANameEN, C_NAME_GLYPHS[LIndex].Pattern, [roIgnoreCase]) then
      Result := C_NAME_GLYPHS[LIndex].Glyph;
  end;
  Result := Glyph(AFormID, Result);
end;

// Form kayıtlarındaki başlıklara göre yerler: AGroups içindeki farklı adlar ilk geçtikleri sırayla grup olur.
function PlacesByHeader(const AGroups: TArray<string>): TArray<TCardPlace>;
var
  LIndex: Integer;
  LName: string;
  LNames: TArray<string>;
  LPlace: TCardPlace;
begin
  // Boş ad ilk sıradadır: başlıksız formlar grupların önünde kalır.
  LNames := [''];
  for LName in AGroups do
  begin
    if not MatchStr(LName, LNames) then
      LNames := LNames + [LName];
  end;
  Result := nil;
  LPlace := Default(TCardPlace);
  if Length(LNames) <= 2 then
  begin
    // Başlık yok ya da tek: gruplama bir şey ayırmaz.
    for LIndex := 0 to High(AGroups) do
    begin
      LPlace.Index := LIndex;
      Result := Result + [LPlace];
    end;
    Exit;
  end;
  for LName in LNames do
  begin
    LPlace.Title := LName;
    for LIndex := 0 to High(AGroups) do
    begin
      if AGroups[LIndex] = LName then
      begin
        LPlace.Index := LIndex;
        Result := Result + [LPlace];
      end;
    end;
  end;
end;

// Modülün kodda tanımlı kart satırları (C_CARDS)
function CardRows(AModuleID: Integer): TArray<TCardRow>;
var
  LRow: TCardRow;
begin
  Result := nil;
  for LRow in C_CARDS do
  begin
    if LRow.ModuleID = AModuleID then
      Result := Result + [LRow];
  end;
end;

// Kartın görünürlüğü. AMainOpen: kullanıcı ana ekranlardan (ckMain) en az birini açabiliyor.
function CardShow(AKind: TCardKind; ACanOpen: Boolean; AMainOpen: Boolean): TCardShow;
begin
  Result := csAlways;
  if AKind = ckHidden then
    Result := csNever
  else if (AKind = ckTab) and (AMainOpen or not ACanOpen) then
    Result := csSearch;
end;

class function TSystemCatalog.CardPlaces(AModuleID: Integer; const AFormIDs: TArray<Integer>;
  const AGroups: TArray<string>; const ACanOpen: TArray<Boolean>): TArray<TCardPlace>;
var
  LIndex: Integer;
  LMainOpen: Boolean;
  LPlace: TCardPlace;
  LPlaced: TArray<Boolean>;
  LRow: TCardRow;
  LRows: TArray<TCardRow>;
begin
  LRows := CardRows(AModuleID);
  if Length(LRows) = 0 then
    Exit(PlacesByHeader(AGroups));
  LMainOpen := False;
  for LRow in LRows do
  begin
    for LIndex := 0 to High(AFormIDs) do
      LMainOpen := LMainOpen or ((LRow.Kind = ckMain) and (AFormIDs[LIndex] = LRow.FormID) and ACanOpen[LIndex]);
  end;
  Result := nil;
  LPlace := Default(TCardPlace);
  SetLength(LPlaced, Length(AFormIDs));
  for LRow in LRows do
  begin
    for LIndex := 0 to High(AFormIDs) do
    begin
      if AFormIDs[LIndex] = LRow.FormID then
      begin
        LPlace.Index    := LIndex;
        LPlace.Show     := CardShow(LRow.Kind, ACanOpen[LIndex], LMainOpen);
        LPlaced[LIndex] := True;
        Result := Result + [LPlace];
      end;
    end;
  end;
  LPlace.Show := csAlways;
  for LIndex := 0 to High(AFormIDs) do
  begin
    if not LPlaced[LIndex] then
    begin
      LPlace.Index := LIndex;
      Result := Result + [LPlace];
    end;
  end;
end;

class function TSystemCatalog.IsOverviewName(const ANameEN: string): Boolean;
begin
  Result := TRegEx.IsMatch(ANameEN, C_OVERVIEW_PATTERN, [roIgnoreCase]);
end;

class function TSystemCatalog.IsDashboardName(const ANameEN: string): Boolean;
begin
  Result := SameText(Trim(ANameEN), C_DASHBOARD_NAME);
end;

class function TSystemCatalog.StartForm(const AForms: TArray<TStartForm>): Integer;
var
  LFound: Integer;
  LIndex: Integer;
begin
  Result := C_START_DASHBOARD;
  LFound := C_START_DASHBOARD;
  for LIndex := High(AForms) downto 0 do
  begin
    if AForms[LIndex].CanOpen and IsOverviewName(AForms[LIndex].NameEN) and
      (AForms[LIndex].IsReady or IsDashboardName(AForms[LIndex].NameEN)) then
      LFound := LIndex;
  end;
  if LFound <> C_START_DASHBOARD then
  begin
    if AForms[LFound].IsReady then
      Result := LFound;
  end
  else if (Length(AForms) = 1) and AForms[0].CanOpen then
    Result := 0;
end;

class function TSystemCatalog.MainModuleName(const AModules: TArray<TSystemRow>; AModuleID: Integer): string;
var
  LMainID: Integer;
  LRow: TSystemRow;
begin
  Result  := '';
  LMainID := 0;
  for LRow in AModules do
  begin
    if LRow.SystemID = AModuleID then
      LMainID := LRow.ModuleID;
  end;
  if (LMainID = 0) or (LMainID = AModuleID) then
    Exit;
  for LRow in AModules do
  begin
    if LRow.SystemID = LMainID then
      Result := LRow.Name;
  end;
end;

class function TSystemCatalog.Rows(AType: Integer; AModuleID: Integer): TArray<TSystemRow>;
var
  LRow: TSystemRow;
begin
  Result := nil;
  for LRow in FRows do
  begin
    if (LRow.RecordType = AType) and ((AModuleID <= 0) or (LRow.ModuleID = AModuleID)) then
      Result := Result + [LRow];
  end;
end;

end.
