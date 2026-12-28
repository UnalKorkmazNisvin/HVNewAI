// Kartların [Details] kolonundaki JSON'ı, kayıt formunun Operational sekmesinde alan alan düzenlenir: operatörde
// "operationals" (eski programın Operatör Detayları ekranı), otelde "Operationals" (Otel Detay Bilgileri) nesnesi.
// Masaüstü karşılığı fJsonDetails.pas, fOperatorDetails.pas ve fHotelDetails.pas; alanlar ve yazma kuralı aynıdır:
// anahtarlar büyük / küçük harfe bakılmadan bulunur ve kayıttaki yazılışıyla geri yazılır; yalnızca değişen (ya da
// eksik) anahtarlar yazılır, gösterilmeyen anahtarlar (Points, Options ...) korunur. Seçim listeleri ekran
// tanımındadır: <tablo> / Details.<anahtar> (Sql 086, 088).
import { parseRoot } from './contactDetails';
import { entryText, numberError, parseNumber } from './numberText';

/** lookup: kayıt numarası; codes: kod dizisi; bool: 0 / 1; day: yılı olmayan gün 'GG-AA'. */
export type DetailKind = 'lookup' | 'codes' | 'int' | 'decimal' | 'bool' | 'text' | 'day';

export interface DetailField {
  key: string;
  label: string;
  kind: DetailKind;
  /** İki sütun kaplar. */
  wide?: boolean;
}

export interface DetailSection {
  title: string;
  fields: DetailField[];
  /** Tablo olarak gösterilen bölümün sütun başlıkları; alanlar satır satır sıralıdır. */
  table?: string[];
}

export interface DetailConfig {
  /** Ekran tanımındaki tablo adı. */
  entity: string;
  /** JSON'da alanların bulunduğu nesne; kayıtta yoksa bu adla eklenir. */
  rootKey: string;
  sections: readonly DetailSection[];
}

/** Alan değerleri metin olarak tutulur; kodlar virgülle ayrılır, bool '1' / '0'. */
export type DetailState = Readonly<Record<string, string>>;

export const C_FIELD_DETAILS = 'Details';
export const C_DETAIL_LOOKUP_PREFIX = 'Details.';
export const C_DETAILS_TOO_LONG = 'The operational details are too long (4000 characters at most). Please shorten the code lists.';
// [Details] kolonları 4000 karakterdir: daha uzun metin sunucuda kesilir ve JSON bozulur.
const C_MAX_LENGTH = 4000;
const C_CODE_JOIN = ', ';

const D = (key: string, label: string, kind: DetailKind, wide = false): DetailField => ({ key, label, kind, wide });

const C_OPERATOR_SECTIONS: readonly DetailSection[] = [
  {
    title: 'Reservation Details',
    fields: [
      D('clientCountry', 'Country', 'lookup'), D('clientLanguage', 'Client Language', 'lookup'),
      D('currency', 'Currency Unit', 'lookup'), D('apiLanguage', 'Api Language', 'lookup'),
      D('serviceType', 'Service Type', 'lookup'), D('reservationStatus', 'Reservation Status', 'lookup'),
      D('salesType', 'Sales Type', 'lookup'), D('applicationType', 'Applying Method', 'lookup'),
      D('contractUsage', 'Contract Usage', 'lookup'), D('transferPolicy', 'Transfer Policy', 'lookup'),
      D('transferHotel', 'Transfer Hotel', 'lookup', true),
      D('flightOnly', 'Flight Only', 'lookup', true), D('roundTrip', 'Round Trip', 'lookup', true),
      D('markets', 'Markets', 'codes', true), D('currencies', 'Currency Units', 'codes', true),
      D('languages', 'Languages', 'codes', true), D('operators', 'Tour Operators', 'codes', true),
    ],
  },
  {
    title: 'Payment',
    fields: [
      D('paymentMethod', 'Payment Type', 'lookup'), D('paymentDayType', 'Payment Day Type', 'lookup'),
      D('paymentDay', 'Payment Day', 'int'),
    ],
  },
  {
    title: 'Pax Counts',
    fields: [
      D('male', 'Male', 'int'), D('female', 'Female', 'int'), D('child', 'Child', 'int'), D('infant', 'Infant', 'int'),
      D('childAgeMax', 'Max Child Age', 'decimal'), D('infantAge', 'Max Infant Age', 'decimal'),
      D('childAllowed', 'Child Allowed', 'bool'), D('infantAllowed', 'Infant Allowed', 'bool'),
    ],
  },
  {
    title: 'Options',
    fields: [
      D('stdNights', 'Standard Nights', 'int'), D('minStay', 'Minimum Nights', 'int'), D('maxStay', 'Maximum Nights', 'int'),
      D('minRoom', 'Min Rooms', 'int'), D('maxRoom', 'Max Rooms', 'int'),
      D('nameMin', 'Min Chars', 'int'), D('nameMax', 'Max Chars', 'int'),
      D('nameCorrection', 'Name Correction', 'bool'), D('autoNumbering', 'Auto Numbering', 'bool'),
      D('bookingVoucherNum', 'Booking = Voucher No', 'bool'), D('invoiceToClient', 'Invoice To Client', 'bool'),
      D('salesOffices', 'Sales Offices', 'bool'), D('printInfo', 'Print Additional Info', 'bool'),
      D('printInfoMain', 'Print Main Operator Only', 'bool'),
    ],
  },
];

const C_CANCEL_RULES = 5;

const C_HOTEL_SECTIONS: readonly DetailSection[] = [
  {
    title: 'Reservation And Contract Parameters',
    fields: [
      D('Male', 'Male', 'int'), D('Female', 'Female', 'int'), D('Child', 'Child', 'int'), D('Infant', 'Infant', 'int'),
      D('MinStay', 'Min Nights', 'int'), D('MinRoom', 'Min Rooms', 'int'), D('MaxRoom', 'Max Rooms', 'int'),
      D('SeasonBegin', 'Season From', 'day'), D('SeasonEnd', 'Season To', 'day'),
    ],
  },
  {
    title: 'Children',
    fields: [
      D('InfantAge', 'Age of Infant', 'decimal'), D('ChildAgeMax', 'Max Child Age', 'decimal'),
      D('InfantAllowed', 'Infant Allowed', 'bool'), D('ChildAllowed', 'Child Allowed', 'bool'),
    ],
  },
  {
    title: 'Options',
    fields: [
      D('markets', 'Markets', 'codes', true), D('currencies', 'Currency Units', 'codes', true),
      D('languages', 'Languages', 'codes', true), D('boards', 'Board Types', 'codes', true),
      D('creditCards', 'Credit Cards', 'codes', true), D('operators', 'Tour Operators', 'codes', true),
      D('groups', 'Group', 'codes', true),
    ],
  },
  {
    // Eski ekran üç satır gösterir; bazı kayıtlarda beş satır vardır.
    title: 'Cancel Rules',
    table: ['Day(s) To CheckIn', 'NoShow Night(s)'],
    fields: Array.from({ length: C_CANCEL_RULES }, (_, I) => [
      D(`Day${I + 1}`, 'Day(s) To CheckIn', 'int'), D(`NoShow${I + 1}`, 'NoShow Night(s)', 'int'),
    ]).flat(),
  },
  { title: 'Notes', fields: [D('Notes', 'Notes', 'text', true)] },
];

const C_CONFIGS: readonly DetailConfig[] = [
  { entity: 'operators', rootKey: 'operationals', sections: C_OPERATOR_SECTIONS },
  { entity: 'hotels', rootKey: 'Operationals', sections: C_HOTEL_SECTIONS },
];

/** Tablonun Operational sekmesi; yoksa undefined. */
export function detailConfigOf(AEntity: string): DetailConfig | undefined {
  return C_CONFIGS.find((C) => C.entity === AEntity.toLowerCase());
}

export const detailFields = (AConfig: DetailConfig): DetailField[] => AConfig.sections.flatMap((S) => S.fields);

type JsonObject = Record<string, unknown>;

/** Anahtarın nesnedeki yazılışı (otellerin bir bölümünde Male, bir bölümünde male); yoksa undefined. */
const keyIn = (AObject: JsonObject, AKey: string): string | undefined =>
  Object.keys(AObject).find((K) => K.toLowerCase() === AKey.toLowerCase());

function valuesOf(ARoot: JsonObject, AConfig: DetailConfig): JsonObject {
  const LValue = ARoot[keyIn(ARoot, AConfig.rootKey) ?? AConfig.rootKey];
  return typeof LValue === 'object' && LValue !== null && !Array.isArray(LValue) ? (LValue as JsonObject) : {};
}

/** Metin olarak duran sayı da okunur, "Y" 1'dir; sayı değilse 0. */
function numberOf(AValue: unknown): number {
  if (typeof AValue === 'boolean') return AValue ? 1 : 0;
  if (typeof AValue === 'string' && AValue.trim().toUpperCase() === 'Y') return 1;
  const LNumber = typeof AValue === 'number' || typeof AValue === 'string' ? Number(AValue) : 0;
  return Number.isFinite(LNumber) ? LNumber : 0;
}

/** Ayırıcı virgül, noktalı virgül ya da boşluktur; boşlar ve yinelenenler atılır, kodlar büyük harfe çevrilir. */
export function splitCodes(AText: string): string[] {
  return [...new Set(AText.split(/[,;\s]+/).filter(Boolean).map((C) => C.toUpperCase()))];
}

const joinCodes = (AValue: unknown): string => (Array.isArray(AValue) ? AValue.map(String).join(C_CODE_JOIN) : '');

const textOf = (AValue: unknown): string => (AValue === undefined || AValue === null ? '' : String(AValue));

/** '1.4', '01/04' ve '01-04' kabul edilir, 'GG-AA' döner; boş metin geçerlidir. Geçersizse undefined. */
export function normalizeDay(AText: string): string | undefined {
  if (AText.trim() === '') return '';
  const LParts = /^(\d{1,2})[-./](\d{1,2})$/.exec(AText.trim());
  if (!LParts) return undefined;
  const [LDay, LMonth] = [Number(LParts[1]), Number(LParts[2])];
  // Artık yıl: 29 Şubat da geçerli bir gündür.
  const LDate = new Date(Date.UTC(2000, LMonth - 1, LDay));
  if (LDate.getUTCMonth() !== LMonth - 1 || LDate.getUTCDate() !== LDay) return undefined;
  return `${String(LDay).padStart(2, '0')}-${String(LMonth).padStart(2, '0')}`;
}

export function detailState(AConfig: DetailConfig, AJson: unknown): DetailState {
  const LValues = valuesOf(parseRoot(AJson), AConfig);
  return Object.fromEntries(
    detailFields(AConfig).map((F) => {
      const LValue = LValues[keyIn(LValues, F.key) ?? F.key];
      if (F.kind === 'codes') return [F.key, joinCodes(LValue)];
      if (F.kind === 'bool') return [F.key, numberOf(LValue) !== 0 ? '1' : '0'];
      if (F.kind === 'text' || F.kind === 'day') return [F.key, textOf(LValue)];
      return [F.key, F.kind === 'decimal' ? entryText(String(numberOf(LValue))) : String(numberOf(LValue))];
    }),
  );
}

/** Geçersiz alanın uyarısı (ALabel: başlığın kullanıcı dilindeki karşılığı); sorun yoksa boş metin. */
export function validateDetails(AConfig: DetailConfig, AState: DetailState, ALabel: (AText: string) => string): string {
  for (const F of detailFields(AConfig)) {
    const LText = (AState[F.key] ?? '').trim();
    if ((F.kind === 'int' || F.kind === 'lookup') && !/^\d*$/.test(LText)) return `${ALabel(F.label)} must be a whole number.`;
    if (F.kind === 'decimal' && LText !== '' && (parseNumber(LText) ?? -1) < 0) return numberError(LText, `${ALabel(F.label)} must be a number.`);
    if (F.kind === 'day' && normalizeDay(LText) === undefined) return `${ALabel(F.label)} must be a day and month (DD-MM).`;
  }
  return '';
}

/** Kaydın JSON'ı, formdaki değerlerle güncellenmiş. Değerler önce validateDetails ile denetlenir. */
export function detailJson(AConfig: DetailConfig, AJson: unknown, AState: DetailState): string {
  const LRoot = parseRoot(AJson);
  const LValues: JsonObject = { ...valuesOf(LRoot, AConfig) };
  for (const F of detailFields(AConfig)) {
    const LText = AState[F.key] ?? '';
    const LExisting = keyIn(LValues, F.key);
    const LKey = LExisting ?? F.key;
    const LValue = LValues[LKey];
    let LNew: unknown;
    let LSame: boolean;
    if (F.kind === 'codes') {
      const LCodes = splitCodes(LText);
      LNew = LCodes;
      LSame = joinCodes(LValue) === LCodes.join(C_CODE_JOIN);
    } else if (F.kind === 'text') {
      LNew = LText.trim();
      LSame = textOf(LValue) === LNew;
    } else if (F.kind === 'day') {
      // Aynı günün başka yazılışı ("31.10") değişiklik sayılmaz.
      LNew = normalizeDay(LText) ?? '';
      LSame = normalizeDay(textOf(LValue)) === LNew;
    } else {
      const LNumber = F.kind === 'decimal' ? (parseNumber(LText) ?? 0) : numberOf(LText.trim());
      LNew = LNumber;
      // İşaretin anlamı değişmediyse kayıttaki değere dokunulmaz.
      LSame = F.kind === 'bool' ? (numberOf(LValue) !== 0) === (LNumber !== 0) : numberOf(LValue) === LNumber;
    }
    if (LExisting === undefined || !LSame) LValues[LKey] = LNew;
  }
  return JSON.stringify({ ...LRoot, [keyIn(LRoot, AConfig.rootKey) ?? AConfig.rootKey]: LValues });
}

export const detailsTooLong = (AJson: string): boolean => AJson.length > C_MAX_LENGTH;
