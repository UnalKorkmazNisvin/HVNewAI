// Operatör kartının [Details] kolonundaki JSON'ı (eski programın Operatör Detayları ekranı): "operationals" nesnesi
// kayıt formunun Operational sekmesinde düzenlenir. Masaüstü karşılığı fOperatorDetails.pas; alanlar ve yazma kuralı
// aynıdır: yalnızca değişen (ya da eksik) anahtarlar yazılır, gösterilmeyen anahtarlar (market, boards, Points ...)
// korunur. Seçim listeleri ekran tanımındadır: operators / Details.<anahtar> (Sql 086).
import { parseRoot } from './contactDetails';

/** lookup: kayıt numarası; codes: kod dizisi; bool: 0 / 1. */
export type DetailKind = 'lookup' | 'codes' | 'int' | 'decimal' | 'bool';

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
}

/** Alan değerleri metin olarak tutulur; kodlar virgülle ayrılır, bool '1' / '0'. */
export type DetailState = Readonly<Record<string, string>>;

export const C_FIELD_DETAILS = 'Details';
export const C_DETAIL_ENTITY = 'operators';
export const C_DETAIL_LOOKUP_PREFIX = 'Details.';
export const C_DETAILS_TOO_LONG = 'The operational details are too long (4000 characters at most). Please shorten the code lists.';
// [common].[Operators].[Details] varchar(4000): daha uzun metin sunucuda kesilir ve JSON bozulur.
const C_MAX_LENGTH = 4000;
const C_KEY_OPERATIONALS = 'operationals';
const C_CODE_JOIN = ', ';

const D = (key: string, label: string, kind: DetailKind, wide = false): DetailField => ({ key, label, kind, wide });

export const C_DETAIL_SECTIONS: readonly DetailSection[] = [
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

const C_FIELDS: readonly DetailField[] = C_DETAIL_SECTIONS.flatMap((S) => S.fields);

type JsonObject = Record<string, unknown>;

function operationals(ARoot: JsonObject): JsonObject {
  const LValue = ARoot[C_KEY_OPERATIONALS];
  return typeof LValue === 'object' && LValue !== null && !Array.isArray(LValue) ? (LValue as JsonObject) : {};
}

/** Metin olarak duran sayı da okunur; sayı değilse 0. */
function numberOf(AValue: unknown): number {
  if (typeof AValue === 'boolean') return AValue ? 1 : 0;
  const LNumber = typeof AValue === 'number' || typeof AValue === 'string' ? Number(AValue) : 0;
  return Number.isFinite(LNumber) ? LNumber : 0;
}

/** Ayırıcı virgül, noktalı virgül ya da boşluktur; boşlar ve yinelenenler atılır, kodlar büyük harfe çevrilir. */
export function splitCodes(AText: string): string[] {
  return [...new Set(AText.split(/[,;\s]+/).filter(Boolean).map((C) => C.toUpperCase()))];
}

const joinCodes = (AValue: unknown): string => (Array.isArray(AValue) ? AValue.map(String).join(C_CODE_JOIN) : '');

export function detailState(AJson: unknown): DetailState {
  const LValues = operationals(parseRoot(AJson));
  return Object.fromEntries(
    C_FIELDS.map((F) => {
      const LValue = LValues[F.key];
      if (F.kind === 'codes') return [F.key, joinCodes(LValue)];
      if (F.kind === 'bool') return [F.key, numberOf(LValue) !== 0 ? '1' : '0'];
      return [F.key, String(numberOf(LValue))];
    }),
  );
}

/** Geçersiz alanın uyarısı (ALabel: başlığın kullanıcı dilindeki karşılığı); sorun yoksa boş metin. */
export function validateDetails(AState: DetailState, ALabel: (AText: string) => string): string {
  for (const F of C_FIELDS) {
    const LText = (AState[F.key] ?? '').trim();
    if ((F.kind === 'int' || F.kind === 'lookup') && !/^\d*$/.test(LText)) return `${ALabel(F.label)} must be a whole number.`;
    if (F.kind === 'decimal' && !/^\d*([.,]\d*)?$/.test(LText)) return `${ALabel(F.label)} must be a number.`;
  }
  return '';
}

/** Kaydın JSON'ı, formdaki değerlerle güncellenmiş. Değerler önce validateDetails ile denetlenir. */
export function detailJson(AJson: unknown, AState: DetailState): string {
  const LRoot = parseRoot(AJson);
  const LValues: JsonObject = { ...operationals(LRoot) };
  for (const F of C_FIELDS) {
    const LText = AState[F.key] ?? '';
    const LExists = F.key in LValues;
    if (F.kind === 'codes') {
      const LCodes = splitCodes(LText);
      if (!LExists || joinCodes(LValues[F.key]) !== LCodes.join(C_CODE_JOIN)) LValues[F.key] = LCodes;
    } else {
      const LNumber = numberOf(LText.trim().replace(',', '.'));
      const LCurrent = numberOf(LValues[F.key]);
      // İşaretin anlamı değişmediyse kayıttaki değere dokunulmaz.
      const LSame = F.kind === 'bool' ? (LCurrent !== 0) === (LNumber !== 0) : LCurrent === LNumber;
      if (!LExists || !LSame) LValues[F.key] = LNumber;
    }
  }
  return JSON.stringify({ ...LRoot, [C_KEY_OPERATIONALS]: LValues });
}

export const detailsTooLong = (AJson: string): boolean => AJson.length > C_MAX_LENGTH;
