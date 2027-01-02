import type { EntityRow, ListRequest } from '../../api/entities';
import { numberError, parseNumber } from '../../lib/numberText';

/**
 * Basamaklı tablo ekranları (masaüstü TfrmRouteSettings, TfrmRegionCombinations): her tabloda seçilen satır alttaki
 * tabloyu süzer. Sayı / süre sütunları hücrede değiştirilir ve yalnızca değişen alan kaydedilir (Crud yordamı
 * UPDATE'te gönderilmeyen alanı korur).
 */
/** time: süre (SS:DD), clock: saat (SS:DD); ikisi de 00:00-23:59. */
export type CellKind = 'text' | 'date' | 'integer' | 'time' | 'clock' | 'decimal';

/** text ve date hücrede düzenlenmez. */
export const isEditableKind = (AKind: CellKind): boolean => AKind !== 'text' && AKind !== 'date';

export interface PaneColumn {
  field: string;
  title: string;
  kind: CellKind;
  /** Kod taşıyan sütunda değerin gösterilen metni (ör. durum). */
  texts?: Record<string, string>;
}

/** Ekleme düğmesinin seçim listesi: hedef tablo + tür, satırda FilterField = FilterValue olanlar. */
export interface PickerSpec {
  title: string;
  targetEntity: string;
  targetType: number;
  filterField: string;
  filterValue: number;
  /** Tabloda zaten olan kayıtlar (PaneDef.keyField) listede gösterilmez. */
  excludeExisting?: boolean;
  /** Seçilebilecek kayıtları tablonun kendi yordamı veriyorsa isteği (satırlar ID, Code, Name); targetEntity okunur. */
  listBody?: ListRequest;
}

export interface PaneAdd {
  key: string;
  label: string;
}

export interface PaneDef {
  title: string;
  entity: string;
  idField: string;
  /** Satırın seçilen kaydı (bölge, alt bölge, otel): seçim listesinde zaten tabloda olanlar gösterilmez. */
  keyField: string;
  columns: PaneColumn[];
  /** Ekleme düğmeleri (anahtar ve metin); yoksa tabloya kayıt eklenmez. */
  adds?: PaneAdd[];
  /** "Remove from list" düğmesi. */
  canDelete?: boolean;
  /** Bu tabloyu süzen üst tablo (varsayılan bir önceki tablo; -1 = kök tablo). */
  parent?: number;
  /** Sütundaki göreli yüksekliği (varsayılan 1). */
  grow?: number;
  /** Silme üst tabloların sayılarını da değiştiriyorsa bütün tablolar yeniden okunur. */
  refreshAfterDelete?: boolean;
  /** Sunucu kaydedilen hücreden başka değerler de türetiyorsa satırlar kayıttan sonra yeniden okunur. */
  reloadAfterSave?: boolean;
}

/** Tablo sırasıyla seçili satırlar (yoksa undefined). */
export type Selection = (EntityRow | undefined)[];

export interface CascadeConfig {
  panes: PaneDef[];
  /** Ekran düzeni: sütunlar ve her sütundaki tablolar (tablo sırası). */
  layout: number[][];
  /** Sütunların göreli genişlikleri (yoksa eşit). */
  columnShares?: number[];
  /** Tablonun liste gövdesi; üst seçim yoksa null (tablo boş kalır). */
  listBody(APane: number, ASelection: Selection, ALanguage: string): ListRequest | null;
  /** AKey ekleme düğmesinin seçim listesi; ekleme yapılamıyorsa null. */
  picker(APane: number, AKey: string, ASelection: Selection, AOtherCity: boolean): PickerSpec | null;
  /** Seçilen kaydın yeni satır gövdesi. */
  addBody(APane: number, AKey: string, ASelection: Selection, APickedId: number): EntityRow;
  /** Seçim listesi açmadan eklenen kayıt (başka tablodaki seçili satırdan); yoksa null. */
  directAdd?(APane: number, AKey: string, ASelection: Selection): EntityRow | null;
  /** "Different city" seçeneği bu tablonun ekleme düğmesinin yanında görünür. */
  otherCityPane?: number;
}

/** Tablonun üst tablosu: PaneDef.parent, yoksa bir önceki tablo. */
export function parentOf(AConfig: CascadeConfig, APane: number): number {
  return AConfig.panes[APane].parent ?? APane - 1;
}

/** APane'in altındaki bütün tablolar (çocuklar, onların çocukları...). */
export function descendantsOf(AConfig: CascadeConfig, APane: number): number[] {
  const LResult: number[] = [];
  AConfig.panes.forEach((_, I) => {
    let LUp = parentOf(AConfig, I);
    while (LUp >= 0 && LUp !== APane) LUp = parentOf(AConfig, LUp);
    if (LUp === APane && I !== APane) LResult.push(I);
  });
  return LResult;
}

export const num = (R: EntityRow | undefined, AField: string): number => Number(R?.[AField] ?? 0) || 0;

export function cellText(R: EntityRow, AField: string): string {
  const LValue = R[AField];
  return LValue === null || LValue === undefined ? '' : String(LValue);
}

/** Tabloda gösterilen metin: date sütununda 'yyyy-mm-dd' -> 'dd.mm.yyyy'. */
export function displayText(R: EntityRow, AColumn: PaneColumn): string {
  const LText = cellText(R, AColumn.field);
  const LMatch = AColumn.kind === 'date' ? /^(\d{4})-(\d{2})-(\d{2})/.exec(LText) : null;
  return LMatch ? `${LMatch[3]}.${LMatch[2]}.${LMatch[1]}` : (AColumn.texts?.[LText] ?? LText);
}

const C_MAX_HOUR = 23;
const C_MAX_MINUTE = 59;

/** "S:DD" ya da "SS:DD" süresini "SS:DD" yapar; geçersizse null. */
export function normalizeTime(AText: string): string | null {
  const LMatch = /^(\d{1,2}):(\d{2})$/.exec(AText.trim());
  if (!LMatch) return null;
  const LHour = Number(LMatch[1]);
  const LMinute = Number(LMatch[2]);
  if (LHour > C_MAX_HOUR || LMinute > C_MAX_MINUTE) return null;
  return `${String(LHour).padStart(2, '0')}:${String(LMinute).padStart(2, '0')}`;
}

export type CellValue = { ok: true; value: number | string; shown: string } | { ok: false; message: string };

/** Hücreye yazılan değerin denetimi (masaüstü SaveCell ile aynı kurallar). */
export function parseCell(AKind: CellKind, AText: string): CellValue {
  const LText = AText.trim();
  if (AKind === 'integer') {
    if (!/^\d+$/.test(LText)) return { ok: false, message: 'Enter a whole number (0 or more).' };
    const LValue = Number(LText);
    return { ok: true, value: LValue, shown: String(LValue) };
  }
  if (AKind === 'time' || AKind === 'clock') {
    const LTime = normalizeTime(LText);
    if (LTime) return { ok: true, value: LTime, shown: LTime };
    return { ok: false, message: AKind === 'time' ? 'Enter the duration as HH:MM.' : 'Enter the time as HH:MM.' };
  }
  if (AKind === 'decimal') {
    const LValue = parseNumber(LText);
    if (LValue === null || LValue < 0) return { ok: false, message: numberError(LText, 'Enter a number (0 or more).') };
    return { ok: true, value: LValue, shown: String(LValue) };
  }
  return { ok: false, message: 'This column cannot be changed.' };
}

/** Seçim listesinin satırları: FilterField = FilterValue olanlar (masaüstü TEntityLookups; süzme istemcide). */
export function pickerRows(ARows: EntityRow[], ASpec: PickerSpec): EntityRow[] {
  return ASpec.filterField ? ARows.filter((R) => num(R, ASpec.filterField) === ASpec.filterValue) : ARows;
}

export function rowName(R: EntityRow): string {
  return String(R.NameUser || R.NameEN || R.Name || '');
}

/** Satırın kodu: adı "Code" ile biten ilk alan. */
export function rowCode(R: EntityRow): string {
  const LKey = Object.keys(R).find((K) => K.endsWith('Code'));
  return LKey ? cellText(R, LKey) : '';
}

export function searchPicker(ARows: EntityRow[], ASearch: string): EntityRow[] {
  const LText = ASearch.trim().toLocaleUpperCase();
  if (!LText) return ARows;
  return ARows.filter((R) => rowName(R).toLocaleUpperCase().includes(LText) || rowCode(R).toLocaleUpperCase().includes(LText));
}

/** Satırı yeniden okumadan sonra seçmek: önce ASelectId, yoksa ilk satır. */
export function pickRow(ARows: EntityRow[], AIdField: string, ASelectId: number): number {
  if (ARows.length === 0) return -1;
  const LAt = ASelectId > 0 ? ARows.findIndex((R) => num(R, AIdField) === ASelectId) : -1;
  return LAt >= 0 ? LAt : 0;
}

// Ortak sayı sütunları (sıra, süre, km, çarpan, ters sıra, zone).
export const C_NUMBER_COLUMNS: PaneColumn[] = [
  { field: 'Order', title: 'Order', kind: 'integer' },
  { field: 'Time', title: 'Duration', kind: 'time' },
  { field: 'Kilometer', title: 'Kilometer', kind: 'integer' },
  { field: 'Multiply', title: 'Multiply', kind: 'decimal' },
  { field: 'ReturnOrder', title: 'Reverse Order', kind: 'integer' },
  { field: 'Option', title: 'Zone', kind: 'integer' },
];

export const C_ENTITY_GEOGRAPHICS = 'geographics';
export const C_ENTITY_HOTELS = 'hotels';
export const C_GEO_REGION = 1114;
export const C_GEO_SUBREGION = 1115;
export const C_LEVEL_OPERATIONAL = 1;
