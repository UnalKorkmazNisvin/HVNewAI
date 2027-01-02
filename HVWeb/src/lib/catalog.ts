// Menü kataloğu: masaüstündeki TSystemCatalog / TUserGrants / TScreenDefs / TFormPages mantığının web karşılığı.
// Bu dosya saf fonksiyonlardan oluşur (ağ yok); veriyi src/catalog/CatalogContext.tsx yükler.
import type { IconName } from './icons';

export const C_SYSTEM_TYPE_MODULES = 1012;
export const C_SYSTEM_TYPE_FORMS = 1013;
export const C_SYSTEM_TYPE_REPORTS = 1014;
/** HappyVerse for Travel ürünü ([system].[System].[Product]). */
export const C_SYSTEM_PRODUCT_TRAVEL = 10118;

const C_STATUS_ACTIVE = 1;

/** [system].[System] satırı (entities 'system' listesi; masaüstü TSystemRow). */
export interface SystemRow {
  systemId: number;
  type: number;
  moduleId: number;
  order: number;
  iconId: number;
  name: string;
  /** İngilizce ad: kullanıcının dilinden bağımsız kurallar için (isOverviewName). */
  nameEN: string;
}

function num(AValue: unknown): number {
  const LNumber = Number(AValue);
  return Number.isFinite(LNumber) ? LNumber : 0;
}

function str(AValue: unknown): string {
  return typeof AValue === 'string' ? AValue : AValue == null ? '' : String(AValue);
}

/** Liste yanıtının satırları; yalnızca aktif kayıtlar alınır, sunucunun sırası korunur. */
export function parseSystemRows(AItems: Array<Record<string, unknown>>): SystemRow[] {
  return AItems
    .filter((R) => num(R.Status) === C_STATUS_ACTIVE)
    .map((R) => ({
      systemId: num(R.SystemID),
      type: num(R.Type),
      moduleId: num(R.Module),
      order: num(R.Order),
      iconId: num(R.IconID),
      name: str(R.NameUser) || str(R.NameEN),
      nameEN: str(R.NameEN),
    }));
}

export function rowsOf(ARows: SystemRow[], AType: number, AModuleId = 0): SystemRow[] {
  return ARows.filter((R) => R.type === AType && (AModuleId <= 0 || R.moduleId === AModuleId));
}

/** Ana modül: Module = 0 ya da kendi numarası. */
export function isMainModule(ARow: SystemRow): boolean {
  return ARow.moduleId === 0 || ARow.moduleId === ARow.systemId;
}

/** Alt modül: Module alanı ana modülün numarası olan başka bir kayıt (ör. Definitions > Hotels). */
export function isSubModuleOf(ARow: SystemRow, AMainId: number): boolean {
  return ARow.moduleId === AMainId && ARow.systemId !== AMainId;
}

// ---------------------------------------------------------------------------------------------
// Yetkiler (GET grants): {"format":1,"items":[[Form, SysType, Product, Module, Grants, Delete, Reports], ...]}

export const C_GRANT_ADMIN = 10439;
export const C_GRANT_READ = 10444;
/** Tam yetkili kullanıcı: Form = 0 satırı tüm formlar için geçerlidir. */
const C_ALL_FORMS = 0;

export type Grants = Map<number, number>;

export function parseGrants(AJson: unknown): Grants {
  const LResult: Grants = new Map();
  const LItems = (AJson as { items?: unknown })?.items;
  if (!Array.isArray(LItems)) throw new Error('Grants: unexpected response from the server');
  for (const LRow of LItems) {
    if (Array.isArray(LRow) && LRow.length >= 7) LResult.set(num(LRow[0]), num(LRow[4]));
  }
  return LResult;
}

export const C_GRANT_DELETE = 10441;
export const C_GRANT_UPDATE = 10442;
export const C_GRANT_CREATE = 10443;

export type GrantAction = 'read' | 'create' | 'update' | 'delete';

const C_REQUIRED_LEVEL: Record<GrantAction, number> = {
  read: C_GRANT_READ,
  create: C_GRANT_CREATE,
  update: C_GRANT_UPDATE,
  delete: C_GRANT_DELETE,
};

/** Seviyeler kümülatiftir: küçük numara daha geniş yetkidir (10439 Admin ... 10444 Read). Son söz sunucudadır. */
export function can(AGrants: Grants, AFormId: number, AAction: GrantAction): boolean {
  const LLevel = AGrants.get(AFormId) ?? AGrants.get(C_ALL_FORMS) ?? 0;
  return LLevel >= C_GRANT_ADMIN && LLevel <= C_REQUIRED_LEVEL[AAction];
}

export function canOpen(AGrants: Grants, AFormId: number): boolean {
  return can(AGrants, AFormId, 'read');
}

/** Modül tıklanabilir mi: aktif formlarından biri açılabiliyorsa ya da hiç formu yoksa. */
export function moduleEnabled(ARows: SystemRow[], AGrants: Grants, AModuleId: number): boolean {
  const LForms = rowsOf(ARows, C_SYSTEM_TYPE_FORMS, AModuleId);
  return LForms.length === 0 || LForms.some((F) => canOpen(AGrants, F.systemId));
}

// ---------------------------------------------------------------------------------------------
// Ekran tanımları (GET v1/meta/screens)

export interface ScreenColumn {
  fieldName: string;
  title: string;
  width: number;
  captionId: number;
}

export interface ScreenFilterOption {
  value: number;
  text: string;
}

export interface ScreenFilter {
  field: string;
  title: string;
  labelSet: string;
  /** Seçenekler bu tablonun aktif kayıtlarından gelir (ör. system); entityType o tablonun türüdür (ör. 1011 ürün). */
  entity: string;
  entityType: number;
  defaultValue: number;
  /** Seçilen değer yan listeyi de süzer (ör. ürüne göre modüller). */
  applyToSide: boolean;
  options: ScreenFilterOption[];
}

/** Liste ekranının solundaki seçim listesi: seçilen kayıt asıl listeyi FilterField ile süzer. */
export interface ScreenSide {
  entity: string;
  title: string;
  typeField: string;
  typeValue: number;
  keyField: string;
  filterField: string;
  /** True: satırlar Order'a göre girintilenmez. */
  flat: boolean;
}

/** Kayıt formundaki bir alanın seçim listesi: hedef tablonun (TargetEntity, TargetType) kayıtları. */
export interface ScreenLookup {
  entity: string;
  field: string;
  recordType: number;
  targetEntity: string;
  targetType: number;
  filterField: string;
  filterValue: number;
  labelSets: string;
}

export interface ScreenDef {
  entity: string;
  typeValue: number;
  title: string;
  formId: number;
  keyField: string;
  typeFilter: string;
  hasLanguage: boolean;
  hasSubTypes: boolean;
  serverOrder: boolean;
  columns: ScreenColumn[];
  /** Yan liste (master/detail); yoksa null. */
  side: ScreenSide | null;
  filter: ScreenFilter | null;
}

export interface FormPage {
  formId: number;
  entity: string;
  recordType: number;
}

export interface ScreenDefs {
  pages: FormPage[];
  defs: Map<string, ScreenDef>;
  lookups: ScreenLookup[];
}

function screenKey(AEntity: string, ATypeValue: number): string {
  return `${AEntity.toLowerCase()}|${ATypeValue}`;
}

export function parseScreenDefs(AJson: unknown): ScreenDefs {
  const LRoot = AJson as { pages?: unknown; screens?: unknown };
  if (!LRoot || !Array.isArray(LRoot.screens)) throw new Error('Invalid screen definitions response');
  const LPages: FormPage[] = (Array.isArray(LRoot.pages) ? LRoot.pages : []).map((P: Record<string, unknown>) => ({
    formId: num(P.formId),
    entity: str(P.entity),
    recordType: num(P.recordType),
  }));
  const LDefs = new Map<string, ScreenDef>();
  for (const LItem of LRoot.screens as Array<Record<string, unknown>>) {
    const LFilter = LItem.filter as Record<string, unknown> | undefined;
    const LSide = LItem.side as Record<string, unknown> | undefined;
    const LDef: ScreenDef = {
      entity: str(LItem.entity),
      typeValue: num(LItem.typeValue),
      title: str(LItem.title),
      formId: num(LItem.formId),
      keyField: str(LItem.keyField),
      typeFilter: str(LItem.typeFilter),
      hasLanguage: LItem.hasLanguage === true,
      hasSubTypes: LItem.hasSubTypes === true,
      serverOrder: LItem.serverOrder === true,
      columns: (Array.isArray(LItem.columns) ? LItem.columns : []).map((C: Record<string, unknown>) => ({
        fieldName: str(C.fieldName),
        title: str(C.title),
        width: num(C.width),
        captionId: num(C.captionId),
      })),
      side:
        LSide && str(LSide.entity)
          ? {
              entity: str(LSide.entity),
              title: str(LSide.title),
              typeField: str(LSide.typeField),
              typeValue: num(LSide.typeValue),
              keyField: str(LSide.keyField),
              filterField: str(LSide.filterField),
              flat: LSide.flat === true,
            }
          : null,
      filter:
        LFilter && str(LFilter.field)
          ? {
              field: str(LFilter.field),
              title: str(LFilter.title),
              labelSet: str(LFilter.labelSet),
              entity: str(LFilter.entity),
              entityType: num(LFilter.entityType),
              defaultValue: num(LFilter.default),
              applyToSide: LFilter.applyToSide === true,
              options: (Array.isArray(LFilter.options) ? LFilter.options : []).map((O: Record<string, unknown>) => ({
                value: num(O.value),
                text: str(O.text),
              })),
            }
          : null,
    };
    LDefs.set(screenKey(LDef.entity, LDef.typeValue), LDef);
  }
  const LLookups: ScreenLookup[] = (Array.isArray((LRoot as { lookups?: unknown }).lookups)
    ? ((LRoot as { lookups: Array<Record<string, unknown>> }).lookups)
    : []
  ).map((L) => ({
    entity: str(L.entity),
    field: str(L.field),
    recordType: num(L.recordType),
    targetEntity: str(L.targetEntity),
    targetType: num(L.targetType),
    filterField: str(L.filterField),
    filterValue: num(L.filterValue),
    labelSets: str(L.labelSets),
  }));
  return { pages: LPages, defs: LDefs, lookups: LLookups };
}

/**
 * Kendi özel ekranı olan tablolar (masaüstü TfrmMain.FormItem): genel listeyle anlamlı açılmazlar,
 * web'de "henüz hazır değil" bilgisi gösterilir.
 */
const C_CUSTOM_SCREEN_ENTITIES = new Set([
  'usersgrants', 'captions', 'channels', 'notifications', 'notificationsettings',
  'mappshotel', 'mappsroom', 'mappsboard', 'routeregions', 'regions', 'excursiondetails',
  'pickuptimes', 'guidehotels', 'stops', 'cocktails', 'hotelfactsheets', 'contracts', 'edfcontracts',
  'contractreportcenter', 'tourcontracts', 'ticketsales', 'ticketbooklets',
  'transfertasks', 'tourreportcenter', 'operationtasks', 'operationplans',
  'transferreportcenter',
]);

export type FormScreen =
  | { kind: 'list'; page: FormPage; def: ScreenDef }
  | { kind: 'custom'; page: FormPage }
  | { kind: 'none' };

/** Form numarasının açtığı ekran: sayfa eşlemesi + (tablo, tür) tanımı; alt tür satırı yoksa temel tanım. */
export function resolveFormScreen(AScreens: ScreenDefs | null, AFormId: number): FormScreen {
  const LPage = AScreens?.pages.find((P) => P.formId === AFormId);
  if (!AScreens || !LPage) return { kind: 'none' };
  if (C_CUSTOM_SCREEN_ENTITIES.has(LPage.entity.toLowerCase())) return { kind: 'custom', page: LPage };
  const LBase = AScreens.defs.get(screenKey(LPage.entity, 0));
  const LTyped = LPage.recordType > 0 ? AScreens.defs.get(screenKey(LPage.entity, LPage.recordType)) : undefined;
  const LDef = LTyped ?? LBase;
  if (!LDef || LDef.columns.length === 0) return { kind: 'custom', page: LPage };
  return { kind: 'list', page: LPage, def: { ...LDef, typeValue: LPage.recordType } };
}

/** Tablonun temel tanımı (tür 0); seçim listesinin hedefinin anahtar ve tür alanı buradan okunur. */
export function baseDef(AScreens: ScreenDefs | null, AEntity: string, ATypeValue = 0): ScreenDef | undefined {
  if (!AScreens) return undefined;
  return (ATypeValue > 0 ? AScreens.defs.get(screenKey(AEntity, ATypeValue)) : undefined) ?? AScreens.defs.get(screenKey(AEntity, 0));
}

/**
 * Kayıt formunda AField alanının seçim listesi: önce kaydın türüne özel satır, yoksa türsüz (RecordType = 0)
 * satır. Satırda LabelSets doluysa seçenekler seçim listelerinden, değilse hedef tablodan gelir.
 */
export function findLookup(AScreens: ScreenDefs | null, AEntity: string, ARecordType: number, AField: string): ScreenLookup | undefined {
  const LCandidates = (AScreens?.lookups ?? []).filter(
    (L) => L.entity.toLowerCase() === AEntity.toLowerCase() && L.field.toLowerCase() === AField.toLowerCase() && (L.targetEntity !== '' || L.labelSets !== ''),
  );
  return LCandidates.find((L) => L.recordType === ARecordType && ARecordType > 0) ?? LCandidates.find((L) => L.recordType === 0);
}

// ---------------------------------------------------------------------------------------------
// Menü ağacı

export interface NavNode {
  id: number;
  name: string;
  glyph: IconName;
  enabled: boolean;
  children: NavNode[];
}

/** Ana yan menünün modülleri: alt modülü olan ana modül açılır/kapanır grup, olmayan doğrudan sayfa. */
export function buildModuleNav(ARows: SystemRow[], AGrants: Grants): NavNode[] {
  const LModules = rowsOf(ARows, C_SYSTEM_TYPE_MODULES);
  const LResult: NavNode[] = [];
  for (const LRow of LModules) {
    if (!isMainModule(LRow)) continue;
    const LChildren = LModules
      .filter((C) => isSubModuleOf(C, LRow.systemId))
      .map((C) => ({
        id: C.systemId,
        name: C.name,
        glyph: glyphOf(C.systemId, C_GLYPH_PAGE),
        enabled: moduleEnabled(ARows, AGrants, C.systemId),
        children: [],
      }));
    LResult.push({
      id: LRow.systemId,
      name: LRow.name,
      glyph: glyphOf(LRow.systemId, LChildren.length > 0 ? C_GLYPH_LIST : C_GLYPH_PAGE),
      enabled: LChildren.length > 0 || moduleEnabled(ARows, AGrants, LRow.systemId),
      children: LChildren,
    });
  }
  return LResult;
}

export interface ModuleItem {
  formId: number;
  title: string;
  /** İngilizce ad: dilden bağımsız kurallar için (kart simgesi). */
  nameEN: string;
  /** Formun üstündeki başlık kaydının adı (kullanıcının dilinde); yoksa boş. Kart grupları: formCards.ts groupCards. */
  group: string;
  enabled: boolean;
  screen: FormScreen;
  /** Modülün izleme formu (Monitor / Dashboard): modül bu formla açılır (startFormOf). */
  isOverview: boolean;
  /** Modülün "Dashboard" kaydı (isDashboardName). */
  isDashboard: boolean;
}

/** İngilizce adında "Monitor" ya da "Dashboard" kelimesi geçen form (masaüstü TSystemCatalog.IsOverviewName). */
export function isOverviewName(ANameEN: string): boolean {
  return /\b(monitor|dashboard)\b/i.test(ANameEN);
}

/**
 * Modülün "Dashboard" kaydı mı (İngilizce adı tam olarak Dashboard). Kendi ekranı yoksa bu kayıt, modülün kartlı
 * Dashboard sayfasının kendisidir (masaüstü TSystemCatalog.IsDashboardName).
 */
export function isDashboardName(ANameEN: string): boolean {
  return ANameEN.trim().toLowerCase() === 'dashboard';
}

/**
 * Modül açılırken gösterilecek form; undefined: kartlı Dashboard (masaüstü TSystemCatalog.StartForm ile aynı kural).
 *  1. Yetkisi olan ilk izleme formu. Ekranı bu istemcide hazır olmayan (AIsReady) Monitor atlanır; ekranı olmayan
 *     Dashboard kaydı atlanmaz, kartlı Dashboard'u açar.
 *  2. İzleme formu yoksa tek formlu modülün o formu (yetki varsa).
 */
export function startFormOf(AItems: ModuleItem[], AIsReady: (AScreen: FormScreen) => boolean): ModuleItem | undefined {
  const LOverview = AItems.find((I) => I.isOverview && I.enabled && (I.isDashboard || AIsReady(I.screen)));
  if (LOverview) return AIsReady(LOverview.screen) ? LOverview : undefined;
  return AItems.length === 1 && AItems[0].enabled ? AItems[0] : undefined;
}

/**
 * Dashboard kartlarının formları. Kayıtlı Dashboard formunun açılabilen kendi ekranı yoksa kartı gösterilmez: o kayıt
 * kartlı Dashboard'un kendisidir.
 */
export function visibleItemsOf(AItems: ModuleItem[], AIsReady: (AScreen: FormScreen) => boolean): ModuleItem[] {
  return AItems.filter((I) => !I.isDashboard || (I.enabled && AIsReady(I.screen)));
}

/**
 * Modülün formları (masaüstü TfrmMain.ModuleItems): Order = 0 olan ve ardından Order > 0 kayıt gelen form
 * başlıktır; yalnızca kendi ekranı varsa eklenir. Başlığın adı, sonraki başlığa kadar gelen formların grubudur; altı boş
 * Order = 0 kaydı kendi başına sayfadır ve önceki grubu kapatır.
 */
export function buildModuleItems(ARows: SystemRow[], AGrants: Grants, AScreens: ScreenDefs | null, AModuleId: number): ModuleItem[] {
  const LForms = rowsOf(ARows, C_SYSTEM_TYPE_FORMS, AModuleId);
  const LResult: ModuleItem[] = [];
  let LGroup = '';
  LForms.forEach((LForm, LIndex) => {
    const LIsHeader = LForm.order === 0 && LIndex < LForms.length - 1 && LForms[LIndex + 1].order > 0;
    const LScreen = resolveFormScreen(AScreens, LForm.systemId);
    if (LIsHeader) LGroup = LForm.name;
    else if (LForm.order === 0) LGroup = '';
    if (LIsHeader && LScreen.kind === 'none') return;
    LResult.push({
      formId: LForm.systemId,
      title: LForm.name,
      nameEN: LForm.nameEN,
      group: LGroup,
      enabled: canOpen(AGrants, LForm.systemId),
      screen: LScreen,
      isOverview: isOverviewName(LForm.nameEN),
      isDashboard: isDashboardName(LForm.nameEN),
    });
  });
  return LResult;
}

/** Alt modülün ana modülünün adı (yol metninin başı, ör. Contracts > Hotel); yoksa boş (masaüstü TSystemCatalog.MainModuleName). */
export function mainModuleName(ARows: SystemRow[], AModuleId: number): string {
  const LModules = rowsOf(ARows, C_SYSTEM_TYPE_MODULES);
  const LModule = LModules.find((R) => R.systemId === AModuleId);
  if (!LModule || isMainModule(LModule)) return '';
  return LModules.find((R) => R.systemId === LModule.moduleId)?.name ?? '';
}

export function moduleName(ARows: SystemRow[], AModuleId: number): string {
  return ARows.find((R) => R.type === C_SYSTEM_TYPE_MODULES && R.systemId === AModuleId)?.name ?? '';
}

// ---------------------------------------------------------------------------------------------
// Simgeler: masaüstü uSystemCatalog.C_GLYPHS ve uNavPane sabitlerinin Fluent System Icons karşılıkları
// (yorumdaki kod masaüstündeki Segoe Fluent Icons kodudur). Form kartlarının simgeleri: formCards.ts.

export const C_GLYPH_HOME: IconName = 'home'; // E80F
export const C_GLYPH_REFRESH: IconName = 'arrowSync'; // E8EE
export const C_GLYPH_CONTACT: IconName = 'person'; // E77B
export const C_GLYPH_ALL_APPS: IconName = 'apps'; // E71D
export const C_GLYPH_PAGE: IconName = 'document'; // E7C3
export const C_GLYPH_LIST: IconName = 'textBulletListLtr'; // EA37
export const C_GLYPH_SIGN_OUT: IconName = 'signOut'; // F3B1
export const C_GLYPH_MENU: IconName = 'navigation'; // E700
export const C_GLYPH_SEARCH: IconName = 'search'; // E721
export const C_GLYPH_CHEVRON_DOWN: IconName = 'chevronDown'; // E70D
export const C_GLYPH_CHEVRON_UP: IconName = 'chevronUp'; // E70E
export const C_GLYPH_BACK: IconName = 'arrowLeft'; // E72B
export const C_GLYPH_LOCK: IconName = 'lockClosed'; // E72E
export const C_GLYPH_PERMISSIONS: IconName = 'shieldKeyhole'; // E8D7
export const C_GLYPH_ADD: IconName = 'add';
export const C_GLYPH_DELETE: IconName = 'delete';
export const C_GLYPH_SAVE: IconName = 'save';
export const C_GLYPH_CLOSE: IconName = 'dismiss';
export const C_GLYPH_EVENT: IconName = 'calendarLtr'; // E787
export const C_GLYPH_TASK: IconName = 'taskListLtr'; // E73E
export const C_GLYPH_SEND: IconName = 'send';
export const C_GLYPH_PEOPLE: IconName = 'people';
export const C_GLYPH_BELL: IconName = 'alert';
export const C_GLYPH_MARK_READ: IconName = 'mailRead';

const C_GLYPHS: Record<number, IconName> = {
  10126: 'library', // Definitions (E9A4)
  10127: 'desktop', // System Definitions (E7F4)
  10133: 'grid', // Common Definitions (E9F5)
  10128: 'peopleTeam', // Tour Operators (E731)
  10129: 'building', // Hotels (EC0B)
  10130: 'map', // Excursions (E7E3)
  10132: 'vehicleBus', // Transfer Operations (E806)
  10131: 'airplane', // Flights (E709)
  10135: 'building', // Contracts > Hotel
  10136: 'map', // Contracts > Tours
  10137: 'vehicleBus', // Contracts > Transfer and Services
  10144: 'map', // Operations > Tours
  10145: 'vehicleBus', // Operations > Transfer Operation
  10138: 'dataPie', // Contracts > Yield (EB05)
  10140: 'globe', // Contracts > Online (E909)
  10146: 'globe', // Operations > Online Services
  10151: 'globe', // Back Office > Online Transactions
};

export function glyphOf(ASystemId: number, ADefault: IconName): IconName {
  return C_GLYPHS[ASystemId] ?? ADefault;
}
