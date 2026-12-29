// Kartlı Dashboard'un kart simgeleri ve grupları. Listeler masaüstündekilerle (HVDesktop/Source/Core/uSystemCatalog.pas:
// C_GLYPHS, C_NAME_GLYPHS, C_CARD_GROUPS) aynıdır; aynı form iki istemcide aynı simgeyi ve grubu alır. Aynı kaldıklarını
// formCards.test.ts denetler. code: masaüstündeki Segoe Fluent Icons kodu, icon: Fluent System Icons karşılığı.

import type { IconName } from './icons';

export interface CardGlyph {
  code: string;
  icon: IconName;
}

/** Form numarasına atanan simgeler. */
export const C_FORM_GLYPHS: Readonly<Record<number, CardGlyph>> = {
  10240: { code: 'E70F', icon: 'edit' }, // Contracts > Hotel > Contract Entry
  10239: { code: 'E7B3', icon: 'eye' }, // Contract Monitor
  10241: { code: 'E8D7', icon: 'key' }, // Contract Rooms
  10248: { code: 'E9F9', icon: 'documentData' }, // Contract Reports
  10242: { code: 'E787', icon: 'calendarLtr' }, // Contract Periods
  10243: { code: 'E8EC', icon: 'tag' }, // Contract Rates
  10244: { code: 'E945', icon: 'flash' }, // Actions
  10245: { code: 'E734', icon: 'star' }, // Special Offers
  10247: { code: 'EB05', icon: 'dataPie' }, // Yield
  10246: { code: 'E8C8', icon: 'copy' }, // Contract Copying
  12269: { code: 'E898', icon: 'arrowUpload' }, // Contract Imports
  12208: { code: 'E81C', icon: 'history' }, // Contract Revision
  12209: { code: 'E74D', icon: 'delete' }, // Contract Recycle
  10249: { code: 'E71B', icon: 'link' }, // EDF & Giata Control
  12107: { code: 'E721', icon: 'search' }, // PreBooking Query
  // Common Definitions > Geographical Definitions
  11201: { code: 'E909', icon: 'globe' }, // Continents
  11202: { code: 'E7C1', icon: 'flag' }, // Countries
  11203: { code: 'E731', icon: 'building' }, // Cities
  11204: { code: 'E707', icon: 'location' }, // Regions
  11205: { code: 'E81E', icon: 'layer' }, // Sub Regions
  11206: { code: 'E709', icon: 'airplane' }, // Airports
  11207: { code: 'E8AB', icon: 'arrowSwap' }, // Transfer Routes
  11208: { code: 'E8C1', icon: 'localLanguage' }, // Languages
  11209: { code: 'E81D', icon: 'locationTargetSquare' }, // Operation Areas
  11210: { code: 'E821', icon: 'briefcase' }, // Airport Terminals
  11211: { code: 'E716', icon: 'people' }, // Meeting Points
  11212: { code: 'E80F', icon: 'home' }, // Branch Offices
  12044: { code: 'EAFC', icon: 'dataTrending' }, // Markets
  12261: { code: 'E806', icon: 'vehicleBus' }, // Transfer Zones
  // Common Definitions > Financial Definitions
  11214: { code: 'E825', icon: 'buildingBank' }, // Banks
  11215: { code: 'E8CB', icon: 'arrowSort' }, // Currency Units
  11216: { code: 'E8EF', icon: 'calculator' }, // VAT and Tax Types
  11217: { code: 'ED5E', icon: 'ruler' }, // Units
  11218: { code: 'E80F', icon: 'home' }, // Bank Branches
  11936: { code: 'E8C7', icon: 'walletCreditCard' }, // Credit Cards
  12046: { code: 'E8EC', icon: 'tag' }, // Product/Service Tax Rates
  // Common Definitions > Common Definitions
  11221: { code: 'EC32', icon: 'drinkCoffee' }, // Board Types
  11222: { code: 'E8D7', icon: 'key' }, // Room Types
  11223: { code: 'E902', icon: 'peopleTeam' }, // Operational Groups
  11224: { code: 'E7BF', icon: 'cart' }, // Sales Types
  11225: { code: 'E8B7', icon: 'folder' }, // Transfer Types
  11226: { code: 'E90F', icon: 'wrench' }, // Service Types
  11227: { code: 'E7E3', icon: 'map' }, // Excursion Service Types
  11228: { code: 'E719', icon: 'gift' }, // Transfer Extras
  10236: { code: 'E9D5', icon: 'taskListLtr' }, // Service Details
  // Common Definitions > Common Categories
  11230: { code: 'E734', icon: 'star' }, // Hotel Stars
  11231: { code: 'E8B7', icon: 'folder' }, // Hotel Categories
  11232: { code: 'E930', icon: 'checkmarkCircle' }, // Hotel Features
  11233: { code: 'E805', icon: 'personWalking' }, // Hotel Activities
  11234: { code: 'E731', icon: 'building' }, // Hotel Buildings
  11235: { code: 'E8A9', icon: 'grid' }, // Room Categories
  11236: { code: 'E8B9', icon: 'image' }, // Room Views
  11237: { code: 'E9E9', icon: 'options' }, // Room Features
  11238: { code: 'E707', icon: 'location' }, // Hotel Locations
  // Common Definitions > Other Definitions
  12041: { code: 'F003', icon: 'organization' }, // Departments
  12042: { code: 'E8D4', icon: 'personBoard' }, // Department Positions
  11931: { code: 'E77B', icon: 'person' }, // Contact Names
  11932: { code: 'E8E1', icon: 'thumbLike' }, // Point Names
  11239: { code: 'E70B', icon: 'note' }, // Note Categories
  11240: { code: 'F000', icon: 'documentText' }, // EB Note Categories
  11241: { code: 'E706', icon: 'weatherSunny' }, // Seasons
  // System Definitions
  11302: { code: 'ED43', icon: 'box' }, // System Definitions > Products
  11303: { code: 'E8A9', icon: 'grid' }, // System Definitions > Modules
  11304: { code: 'E737', icon: 'form' }, // System Definitions > Forms
  11305: { code: 'E749', icon: 'print' }, // System Definitions > Reports
  10473: { code: 'E8D4', icon: 'personBoard' }, // System Definitions > Profiles
};

/** Numarasına simge atanmamış formun simgesi: İngilizce adına uyan ilk satır; özel sözcükler önce gelir. */
export const C_NAME_GLYPHS: readonly (CardGlyph & { pattern: string })[] = [
  { pattern: '\\b(dashboard|monitor)\\b', code: 'E7B3', icon: 'eye' },
  { pattern: '\\b(grants?|permissions?|authori[sz]ations?)\\b', code: 'E8D7', icon: 'key' },
  { pattern: '\\b(settings?|parameters?|defaults)\\b', code: 'E713', icon: 'settings' },
  { pattern: '\\b(mappings?|matching|giata|edf)\\b', code: 'E71B', icon: 'link' },
  { pattern: '\\b(query|quer(y|ies)|inquir(y|ies)|search)\\b', code: 'E721', icon: 'search' },
  { pattern: '\\b(reports?|statistics?|analysis)\\b', code: 'E9F9', icon: 'documentData' },
  { pattern: '\\b(copy|copying|copies)\\b', code: 'E8C8', icon: 'copy' },
  { pattern: '\\b(imports?|uploads?)\\b', code: 'E898', icon: 'arrowUpload' },
  { pattern: '\\b(recycle|deleted)\\b', code: 'E74D', icon: 'delete' },
  { pattern: '\\b(revisions?|history|logs?)\\b', code: 'E81C', icon: 'history' },
  { pattern: '\\b(entry|entries)\\b', code: 'E70F', icon: 'edit' },
  { pattern: '\\b(templates?|e-?mails?)\\b', code: 'E715', icon: 'mail' },
  { pattern: '\\b(notes?)\\b', code: 'E70B', icon: 'note' },
  { pattern: '\\b(notifications?|reminders?)\\b', code: 'EA8F', icon: 'alert' },
  { pattern: '\\b(announcements?)\\b', code: 'E789', icon: 'megaphone' },
  { pattern: '\\b(chat|channels?|messages?)\\b', code: 'E8BD', icon: 'chat' },
  { pattern: '\\b(emergency|phones?)\\b', code: 'E717', icon: 'call' },
  { pattern: '\\b(calendar|events?|periods?|seasons?)\\b', code: 'E787', icon: 'calendarLtr' },
  { pattern: '\\b(tasks?|checklists?|requests?)\\b', code: 'E9D5', icon: 'taskListLtr' },
  { pattern: '\\b(contacts?|drivers?|transferists?|persons?)\\b', code: 'E77B', icon: 'person' },
  { pattern: '\\b(guides?)\\b', code: 'E7BE', icon: 'hatGraduation' },
  { pattern: '\\b(users?)\\b', code: 'E716', icon: 'people' },
  { pattern: '\\b(lists?|groups?|departments?|operators?)\\b', code: 'E902', icon: 'peopleTeam' },
  { pattern: '\\b(cocktails?|restaurants?|boards?|meals?)\\b', code: 'EC32', icon: 'drinkCoffee' },
  { pattern: '\\b(roster|shifts?|times?|hours?)\\b', code: 'E917', icon: 'clock' },
  { pattern: '\\b(labels?|captions?|languages?)\\b', code: 'E8D2', icon: 'textFont' },
  { pattern: '\\b(allotments?|yield)\\b', code: 'EB05', icon: 'dataPie' },
  { pattern: '\\b(special offers?)\\b', code: 'E734', icon: 'star' },
  { pattern: '\\b(actions?)\\b', code: 'E945', icon: 'flash' },
  { pattern: '\\b(currenc(y|ies)|exchange|payments?|settlements?|invoices?|accounts?|credit cards?)\\b', code: 'E8C7', icon: 'walletCreditCard' },
  { pattern: '\\b(banks?|branch(es)?)\\b', code: 'E825', icon: 'buildingBank' },
  { pattern: '\\b(tax(es)?|vat|commissions?)\\b', code: 'E8EF', icon: 'calculator' },
  { pattern: '\\b(brands?)\\b', code: 'E8EC', icon: 'tag' },
  { pattern: '\\b(models?)\\b', code: 'E9E9', icon: 'options' },
  { pattern: '\\b(compan(y|ies)|providers?|positions?)\\b', code: 'E821', icon: 'briefcase' },
  { pattern: '\\b(flights?|aircrafts?|airlines?|airports?)\\b', code: 'E709', icon: 'airplane' },
  { pattern: '\\b(extras?|services?)\\b', code: 'E719', icon: 'gift' },
  { pattern: '\\b(vehicles?|transfers?)\\b', code: 'E806', icon: 'vehicleBus' },
  { pattern: '\\b(rates?|prices?|costs?|codes?)\\b', code: 'E8EC', icon: 'tag' },
  { pattern: '\\b(class(es)?|scores?)\\b', code: 'E734', icon: 'star' },
  { pattern: '\\b(categor(y|ies))\\b', code: 'E8B7', icon: 'folder' },
  { pattern: '\\b(views?|sights?)\\b', code: 'E7B3', icon: 'eye' },
  { pattern: '\\b(countr(y|ies)|markets?|nationalit(y|ies))\\b', code: 'E7C1', icon: 'flag' },
  { pattern: '\\b(continents?|areas?)\\b', code: 'E909', icon: 'globe' },
  { pattern: '\\b(routes?|directions?)\\b', code: 'E8AB', icon: 'arrowSwap' },
  { pattern: '\\b(regions?|zones?|places?)\\b', code: 'E707', icon: 'location' },
  { pattern: '\\b(rooms?)\\b', code: 'E8D7', icon: 'key' },
  { pattern: '\\b(hotels?|buildings?|cit(y|ies))\\b', code: 'E731', icon: 'building' },
  { pattern: '\\b(tours?|excursions?)\\b', code: 'E7E3', icon: 'map' },
  { pattern: '\\b(reservations?|bookings?)\\b', code: 'EADF', icon: 'clipboardTaskListLtr' },
  { pattern: '\\b(contracts?|documents?|factsheets?|files?)\\b', code: 'F000', icon: 'documentText' },
  { pattern: '\\b(products?|units?)\\b', code: 'F158', icon: 'box' },
];

// Kendi ekranı olan formun, adından simge bulunamazsa ekranına göre simgesi (masaüstü TfrmModuleMain.ItemGlyph).
const C_ENTITY_GLYPHS: Readonly<Record<string, IconName>> = {
  usersgrants: 'key', // E8D7
  users: 'people', // E716
  captions: 'textFont', // E8D2
  channels: 'chat', // E8BD
  notifications: 'alert', // EA8F
  notificationsettings: 'settings', // E713
};

const C_NAME_RULES = C_NAME_GLYPHS.map((G) => ({ expression: new RegExp(G.pattern, 'i'), icon: G.icon }));

/** Form kartının simgesi: numarası, İngilizce adı, ekranı; hiçbiri yoksa ADefault (masaüstü TSystemCatalog.FormGlyph). */
export function cardGlyphOf(AFormId: number, ANameEN: string, AEntity: string, ADefault: IconName): IconName {
  return (
    C_FORM_GLYPHS[AFormId]?.icon ??
    C_NAME_RULES.find((R) => R.expression.test(ANameEN))?.icon ??
    C_ENTITY_GLYPHS[AEntity.toLowerCase()] ??
    ADefault
  );
}

export interface CardGroup {
  /** Masaüstündeki TLocalizer.Text anahtarı. */
  key: string;
  title: string;
  /** Türkçesi (masaüstü Assets/Lang/tr.json ile aynı): caption kaydı gerektirmez. */
  titleTR: string;
  formIds: readonly number[];
}

/** Modül numarası → kodda tanımlı grupları. Burada olmayan modülün grupları form kayıtlarındaki başlıklardır (groupCards). */
export const C_CARD_GROUPS: Readonly<Record<number, readonly CardGroup[]>> = {
  // Contracts > Hotel
  10135: [
    { key: 'Module.GroupContract', title: 'Contract', titleTR: 'Kontrat', formIds: [10240, 10239, 10241, 10248] },
    { key: 'Module.GroupRates', title: 'Rates and allotments', titleTR: 'Fiyat ve kontenjan', formIds: [10242, 10243, 10244, 10245, 10247] },
    { key: 'Module.GroupTools', title: 'Tools', titleTR: 'Araçlar', formIds: [10246, 12269, 12208, 12209, 10249, 12107] },
  ],
};

export interface CardSection<T> {
  /** Başlık (kullanıcının dilinde); boşsa başlık gösterilmez. */
  title: string;
  items: T[];
}

/**
 * Kartların grupları (masaüstü TSystemCatalog.CardPlaces ile aynı kural). AItems modülün bütün kartlarıdır, menü
 * sırasıyla (süzme sonra yapılır); formu olmayan grup sonuçta geçmez.
 *  1. Kodda tanımlı gruplar (C_CARD_GROUPS); burada olmayan form son gruba eklenir.
 *  2. Birden çok başlığı (group) olan modülde o başlıklar, kayıtların sırasıyla; başlıksız formlar en başta durur.
 *  3. Diğer modüllerde grup yoktur, menü sırası kalır.
 */
export function groupCards<T extends { formId: number; group: string }>(AModuleId: number, AItems: readonly T[], ALanguage: string): CardSection<T>[] {
  const LGroups = C_CARD_GROUPS[AModuleId];
  if (!LGroups) {
    const LNames = [...new Set(AItems.map((I) => I.group).filter(Boolean))];
    const LSections = LNames.length > 1
      ? ['', ...LNames].map((N) => ({ title: N, items: AItems.filter((I) => I.group === N) }))
      : [{ title: '', items: [...AItems] }];
    return LSections.filter((S) => S.items.length > 0);
  }
  const LKnown = new Set(LGroups.flatMap((G) => G.formIds));
  const LOthers = AItems.filter((I) => !LKnown.has(I.formId));
  return LGroups.map((G, LIndex) => ({
    title: ALanguage.toUpperCase() === 'TR' ? G.titleTR : G.title,
    items: [
      ...G.formIds.flatMap((F) => AItems.filter((I) => I.formId === F)),
      ...(LIndex === LGroups.length - 1 ? LOthers : []),
    ],
  })).filter((S) => S.items.length > 0);
}

/** Karttaki sayı: yalnızca sıfırdan büyükse yazılır. */
export function cardCountText(ACount: string | undefined): string {
  return Number(ACount) > 0 ? String(ACount) : '';
}
