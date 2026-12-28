// Genel kayıt formu kuralları: alanlar tablonun Crud yordamının parametrelerinden (v1/meta/entities/{Name}, save)
// üretilir. Masaüstünde her tablonun kendi giriş formu vardır; web'de tek genel form bu kurallarla kurulur.
//
// Önemli: Crud yordamları gönderilmeyen (NULL) alanı tablonun varsayılanıyla yazar. Bu yüzden değişiklikte
// kaydın okunan bütün alanları geri gönderilir; formda gösterilmeyen alanlar (Details, TruvaID ...) da korunur.
import type { EntityMetadata, EntityParam, EntityRow } from '../api/entities';
import type { ScreenDef, ScreenLookup } from './catalog';
import { entryText, numberError, parseNumber } from './numberText';

export type FieldKind = 'text' | 'textarea' | 'int' | 'decimal' | 'date' | 'datetime' | 'bool' | 'status' | 'lookup' | 'icon';

export interface FieldSpec {
  name: string;
  label: string;
  kind: FieldKind;
  readOnly: boolean;
  required: boolean;
  lookup?: ScreenLookup;
}

/** Form değerleri metin olarak tutulur (input değeri); kayıtta tipine çevrilir. */
export type FormValues = Record<string, string>;

const C_FIELD_LANGUAGE = 'Language';
const C_FIELD_ROW_VERSION = 'RowVersion';
const C_FIELD_STATUS = 'Status';
const C_FIELD_NAME_EN = 'NameEN';
const C_FIELD_NAMES_JSON = 'NamesJson';
const C_FIELD_HINTS_JSON = 'HintsJson';
/** Kaydın ikonu: ikon kütüphanesindeki sıra (src/lib/iconLibrary.ts), ikon arama penceresinden seçilir. */
const C_FIELD_ICON = 'IconID';
const C_STATUS_ACTIVE = '1';

/** Kayıtta taşınan ama formda gösterilmeyen alanlar (JSON gövdeler, eski sistem numarası, dil). */
const C_HIDDEN_FIELDS = new Set(['language', 'namesjson', 'hintsjson', 'rowversion', 'version', 'truvaid']);
const C_FIRST_FIELDS = ['NameEN', 'NameTR', 'NameUser', 'HintEN', 'HintTR', 'HintUser'];
const C_SECOND_LANGUAGES = new Set(['EN', 'TR']);
const C_LONG_TEXT = 500;

function isHidden(AName: string): boolean {
  const LLower = AName.toLowerCase();
  return C_HIDDEN_FIELDS.has(LLower) || LLower.endsWith('details') || LLower.endsWith('json');
}

/** "GroupCode" -> "Group code", "ReferenceID" -> "Reference ID", "NameEN" -> "Name (EN)". */
export function fieldLabel(AName: string, AUserLanguage: string): string {
  const LLang = /^(Name|Hint)(EN|TR)$/.exec(AName);
  if (LLang) return `${LLang[1]} (${LLang[2]})`;
  const LUser = /^(Name|Hint)User$/.exec(AName);
  if (LUser) return `${LUser[1]} (${AUserLanguage})`;
  const LWords = AName.replace(/([a-z0-9])([A-Z])/g, '$1 $2').replace(/([A-Z]+)([A-Z][a-z])/g, '$1 $2').split(' ');
  return LWords.map((W, I) => (I === 0 || /^[A-Z0-9]+$/.test(W) ? W : W.toLowerCase())).join(' ');
}

function kindOf(AParam: EntityParam): FieldKind {
  const LType = AParam.type.toLowerCase();
  const LName = AParam.name;
  if (LName === C_FIELD_STATUS) return 'status';
  if (LName === C_FIELD_ICON && LType === 'int') return 'icon';
  if (LType === 'bit' || (LType === 'tinyint' && /^Is[A-Z]/.test(LName))) return 'bool';
  if (LType === 'date') return 'date';
  if (LType.includes('datetime')) return 'datetime';
  if (['int', 'smallint', 'bigint', 'tinyint'].includes(LType)) return 'int';
  if (['numeric', 'decimal', 'float', 'real', 'money', 'smallmoney'].includes(LType)) return 'decimal';
  const LLong = AParam.maxLength < 0 || AParam.maxLength > C_LONG_TEXT;
  return LLong && !/^(Name|Hint)/.test(LName) ? 'textarea' : 'text';
}

/** Yordam dil detaylarını alıyor mu (NamesJson parametresi)? */
export function supportsLanguageTexts(AMeta: EntityMetadata | undefined): boolean {
  return saveParams(AMeta).some((P) => P.name === C_FIELD_NAMES_JSON);
}

/** Crud yordamının yazılabilir parametreleri (rol 'field'). */
export function saveParams(AMeta: EntityMetadata | undefined): EntityParam[] {
  return (AMeta?.save?.parameters ?? []).filter((P) => P.role === 'field');
}

interface FieldOptions {
  def: ScreenDef;
  userLanguage: string;
  findLookup: (AField: string) => ScreenLookup | undefined;
}

/**
 * Formda gösterilecek alanlar: önce ad ve açıklama alanları, sonra yordamın sırası, en sonda Status.
 * İkinci dil alanları (NameUser, HintUser) yalnızca kullanıcının dili İngilizce ya da Türkçe değilse görünür.
 * Alt tanımın tür alanı (TypeFilter, TypeValue > 0) değiştirilemez.
 */
export function formFields(AMeta: EntityMetadata | undefined, AOptions: FieldOptions): FieldSpec[] {
  const { def, userLanguage } = AOptions;
  const LShowUser = !C_SECOND_LANGUAGES.has(userLanguage.toUpperCase());
  const LParams = saveParams(AMeta).filter((P) => {
    if (isHidden(P.name)) return false;
    if (/^(Name|Hint)User$/.test(P.name)) return LShowUser;
    return true;
  });
  const LRank = (AName: string) => {
    const LIndex = C_FIRST_FIELDS.indexOf(AName);
    if (LIndex >= 0) return LIndex;
    return AName === C_FIELD_STATUS ? 1000 : 100;
  };
  const LSorted = LParams.map((P, I) => ({ P, I })).sort((A, B) => LRank(A.P.name) - LRank(B.P.name) || A.I - B.I);
  return LSorted.map(({ P }) => {
    const LColumn = def.columns.find((C) => C.fieldName === P.name && C.title && C.fieldName !== 'Name');
    const LLookup = kindOf(P) === 'int' ? AOptions.findLookup(P.name) : undefined;
    return {
      name: P.name,
      label:
        P.name === def.typeFilter ? 'Type' : LColumn && !/^(Name|Hint)/.test(P.name) ? LColumn.title : fieldLabel(P.name, userLanguage),
      kind: LLookup ? 'lookup' : kindOf(P),
      readOnly: def.typeValue > 0 && P.name === def.typeFilter,
      required: P.name === C_FIELD_NAME_EN,
      lookup: LLookup,
    };
  });
}

function toInputValue(AKind: FieldKind | undefined, AValue: unknown): string {
  if (AValue == null) return '';
  if (AKind === 'bool') return Number(AValue) ? '1' : '0';
  const LText = String(AValue);
  if (AKind === 'date') return LText.slice(0, 10);
  if (AKind === 'datetime') return LText.slice(0, 16);
  if (AKind === 'decimal') return entryText(LText);
  return LText;
}

/** Kayıttan (ya da yeni kayıtta varsayılanlardan) form değerleri. */
/** Formda bir blok: tek alan ya da art arda gelen evet / hayır alanlarının tek kartı (Samsung ayarları gibi). */
export type FieldBlock = { kind: 'field'; field: FieldSpec } | { kind: 'bools'; fields: FieldSpec[] };

/** Alanları sırası bozulmadan bloklara ayırır: art arda gelen 'bool' alanları tek blokta toplanır. */
export function groupFields(AFields: FieldSpec[]): FieldBlock[] {
  const LBlocks: FieldBlock[] = [];
  for (const F of AFields) {
    const LLast = LBlocks[LBlocks.length - 1];
    if (F.kind === 'bool' && LLast?.kind === 'bools') LLast.fields.push(F);
    else if (F.kind === 'bool') LBlocks.push({ kind: 'bools', fields: [F] });
    else LBlocks.push({ kind: 'field', field: F });
  }
  return LBlocks;
}

export function initialValues(AFields: FieldSpec[], AItem: EntityRow | null, ADefaults: EntityRow): FormValues {
  const LResult: FormValues = {};
  for (const LField of AFields) {
    let LValue: unknown = AItem ? AItem[LField.name] : ADefaults[LField.name];
    if (!AItem && LValue === undefined) {
      if (LField.kind === 'status') LValue = C_STATUS_ACTIVE;
      else if (LField.kind === 'bool') LValue = 0;
    }
    LResult[LField.name] = toInputValue(LField.kind, LValue);
  }
  return LResult;
}

function fromInputValue(AKind: FieldKind, AText: string): unknown {
  const LText = AText.trim();
  switch (AKind) {
    case 'int':
    case 'lookup':
    case 'status':
      return LText === '' ? null : Number.parseInt(LText, 10);
    case 'icon':
      return LText === '' ? 0 : Number.parseInt(LText, 10);
    case 'decimal':
      return parseNumber(LText);
    case 'bool':
      return LText === '1' ? 1 : 0;
    case 'date':
      return LText === '' ? null : LText;
    case 'datetime':
      return LText === '' ? null : LText.length === 16 ? `${LText}:00` : LText;
    default:
      return AText;
  }
}

/** Kaydetmeden önce denetim; hata metni ya da boş. Son denetim sunucudadır (yinelenen kod, ilişkiler ...). */
export function validate(AFields: FieldSpec[], AValues: FormValues): string {
  for (const LField of AFields) {
    const LText = (AValues[LField.name] ?? '').trim();
    if (LField.required && LText === '') return `${LField.label} is required.`;
    if ((LField.kind === 'int' || LField.kind === 'lookup') && LText !== '' && !/^-?\d+$/.test(LText)) {
      return `${LField.label} must be a whole number.`;
    }
    if (LField.kind === 'decimal' && LText !== '' && parseNumber(LText) === null) {
      return numberError(LText, `${LField.label} must be a number.`);
    }
  }
  return '';
}

/** Dil detaylarında değiştirilen metinler (sunucu biçiminde JSON dizileri). */
export interface LanguageTextsJson {
  names: string;
  hints: string;
}

/**
 * Kayıt gövdesi: yordamın bütün alanları için sırasıyla formdaki değer, kaydın okunan değeri, yeni kayıt
 * varsayılanı. Dil (NameUser / HintUser'ın dili) ve okunan sürüm (RowVersion, varsa) eklenir.
 * NamesJson / HintsJson geri gönderilmez (okunan biçim yazılan biçimden farklıdır ve NULL "diğer dillere
 * dokunma" demektir); yalnızca dil detayları değiştiyse ATexts ile gider.
 */
export function buildSaveBody(
  AParams: EntityParam[],
  AFields: FieldSpec[],
  AValues: FormValues,
  AItem: EntityRow | null,
  ADefaults: EntityRow,
  AUserLanguage: string,
  ATexts: LanguageTextsJson | null = null,
): EntityRow {
  const LBody: EntityRow = {};
  for (const LParam of AParams) {
    if (LParam.name === C_FIELD_NAMES_JSON || LParam.name === C_FIELD_HINTS_JSON) continue;
    const LField = AFields.find((F) => F.name === LParam.name);
    if (LField && !LField.readOnly) LBody[LParam.name] = fromInputValue(LField.kind, AValues[LParam.name] ?? '');
    else if (AItem && LParam.name in AItem) LBody[LParam.name] = AItem[LParam.name];
    else if (LParam.name in ADefaults) LBody[LParam.name] = ADefaults[LParam.name];
  }
  if (AParams.some((P) => P.name === C_FIELD_LANGUAGE)) LBody[C_FIELD_LANGUAGE] = AUserLanguage;
  if (AItem && AItem[C_FIELD_ROW_VERSION] != null) LBody[C_FIELD_ROW_VERSION] = AItem[C_FIELD_ROW_VERSION];
  if (ATexts && AParams.some((P) => P.name === C_FIELD_NAMES_JSON)) LBody[C_FIELD_NAMES_JSON] = ATexts.names;
  if (ATexts && AParams.some((P) => P.name === C_FIELD_HINTS_JSON)) LBody[C_FIELD_HINTS_JSON] = ATexts.hints;
  return LBody;
}
