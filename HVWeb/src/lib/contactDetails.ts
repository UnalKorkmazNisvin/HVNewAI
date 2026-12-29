/**
 * İletişim detayları (masaüstü TfrmContactDetails): şirket, işyeri, operatör ve otel kartlarının [Commons] JSON'ı.
 * {"commonaddress": {address, town, ..., email: {main, accounting, eInvoice}, phone: {main}, other: {main}},
 *  "contactnames": [{title: "<Commons 1193 no>", order, name, email, phone, other}]}
 * Gösterilmeyen anahtarlara ve satırlara dokunulmaz; aynı bilgiyi taşıyan kolonları (vergi no, e-posta ...)
 * sunucu JSON'dan yazar.
 */

export const C_CONTACT_ENTITIES = new Set(['company', 'compania', 'operators', 'hotels']);
export const C_FIELD_COMMONS = 'Commons';
export const C_ENTITY_COMMONS = 'commons';
export const C_TYPE_CONTACT_NAMES = 1193;
/** [Commons] nvarchar(4000): daha uzun metin sunucuda kesilir ve JSON bozulur. */
export const C_MAX_JSON_LENGTH = 4000;
export const C_TEXT_TOO_LONG = 'The contact details are too long. Please shorten the texts.';
const C_LEVEL_STANDARD = 1;

const C_KEY_ADDRESS = 'commonaddress';
const C_KEY_CONTACTS = 'contactnames';
const C_KEY_EMAIL = 'email';
const C_KEY_EINVOICE = 'eInvoice';
/** Eski kayıtların bir kısmında e-fatura adresi küçük harfli anahtarda durur. */
const C_KEY_EINVOICE_OLD = 'einvoice';

export interface AddressField {
  id: string;
  label: string;
  group: string;
  key: string;
}

/** Masaüstündeki sırayla: sol sütun, sağ sütun. */
export const C_ADDRESS_FIELDS: AddressField[] = [
  { id: 'address', label: 'Address', group: '', key: 'address' },
  { id: 'town', label: 'Town', group: '', key: 'town' },
  { id: 'city', label: 'City', group: '', key: 'city' },
  { id: 'country', label: 'Country', group: '', key: 'country' },
  { id: 'email', label: 'E-Mail', group: 'email', key: 'main' },
  { id: 'www', label: 'Web address', group: '', key: 'www' },
  { id: 'latitude', label: 'Latitude', group: '', key: 'latitude' },
  { id: 'longitude', label: 'Longitude', group: '', key: 'longitude' },
  { id: 'postcode', label: 'Post code', group: '', key: 'postcode' },
  { id: 'phone', label: 'Phone', group: 'phone', key: 'main' },
  { id: 'fax', label: 'Fax', group: 'other', key: 'main' },
  { id: 'taxoffice', label: 'Tax office', group: '', key: 'taxoffice' },
  { id: 'taxno', label: 'Tax no', group: '', key: 'taxno' },
  { id: 'accounting', label: 'Accounting e-mail', group: 'email', key: 'accounting' },
  { id: 'einvoice', label: 'E-invoice PK mail', group: C_KEY_EMAIL, key: C_KEY_EINVOICE },
  { id: 'notes', label: 'Notes', group: '', key: 'notes' },
];

/**
 * Sunucunun [Commons] JSON'ından yazdığı kolonlar (Sql 011 / 013 / 014 / 015): kart alanı -> adres alanı.
 * Bu alanlar Details sekmesinde salt okunurdur ve iletişim detayları değişince güncellenir.
 */
const C_COMPANY_MIRRORS: Record<string, string> = {
  PostalAddress: 'address', TaxNo: 'taxno', TaxOffice: 'taxoffice', Email: 'email', Phone: 'phone', Fax: 'fax', Www: 'www',
};
const C_CARD_MIRRORS: Record<string, string> = { TaxCode: 'taxno', TaxName: 'taxoffice', EInvMail: 'einvoice' };
export const C_CONTACT_MIRRORS: Record<string, Record<string, string>> = {
  company: { ...C_COMPANY_MIRRORS, EInvEmail: 'einvoice' },
  compania: { ...C_COMPANY_MIRRORS, EInvoiceEmail: 'einvoice' },
  operators: C_CARD_MIRRORS,
  hotels: C_CARD_MIRRORS,
};

/** Adres alanı değişen kolonların yeni değerleri (JSON'da anahtarı olmayan alan değişmez). */
export function mirrorValues(AEntity: string, AState: ContactState): Record<string, string> {
  const LResult: Record<string, string> = {};
  for (const [LField, LId] of Object.entries(C_CONTACT_MIRRORS[AEntity.toLowerCase()] ?? {})) LResult[LField] = (AState.address[LId] ?? '').trim();
  return LResult;
}

export interface ContactTitle {
  id: number;
  name: string;
  /** Her kartta gösterilen ünvan (Level = 1, aktif). */
  standard: boolean;
}

export interface ContactRow {
  titleId: number;
  title: string;
  name: string;
  email: string;
  phone: string;
  other: string;
}

export interface ContactState {
  address: Record<string, string>;
  rows: ContactRow[];
}

type JsonObject = Record<string, unknown>;

const isObject = (AValue: unknown): AValue is JsonObject => typeof AValue === 'object' && AValue !== null && !Array.isArray(AValue);

/** Anahtarın metin değeri (sayı da metne çevrilir); nesne / dizi / null ise boş. */
function textOf(AObject: unknown, AKey: string): string {
  if (!isObject(AObject)) return '';
  const LValue = AObject[AKey];
  return LValue == null || typeof LValue === 'object' ? '' : String(LValue);
}

/** E-fatura adresi: yeni anahtar boşsa eskisindeki; yalnızca yenisi okunsaydı kayıtta eski adres silinirdi. */
const eInvoiceOf = (AEmail: unknown) => textOf(AEmail, C_KEY_EINVOICE).trim() || textOf(AEmail, C_KEY_EINVOICE_OLD).trim();

export function parseRoot(AJson: unknown): JsonObject {
  if (typeof AJson !== 'string' || AJson.trim() === '') return {};
  try {
    const LValue: unknown = JSON.parse(AJson);
    return isObject(LValue) ? LValue : {};
  } catch {
    return {};
  }
}

function contacts(ARoot: JsonObject): JsonObject[] {
  const LArray = ARoot[C_KEY_CONTACTS];
  return Array.isArray(LArray) ? LArray.filter(isObject) : [];
}

const hasData = (AContact: JsonObject) => ['name', 'email', 'phone', 'other'].some((K) => textOf(AContact, K) !== '');

/** Ünvanın satırı; aynı ünvan birden çok kez varsa dolu olan. */
function findContact(ARoot: JsonObject, ATitleId: number): JsonObject | undefined {
  let LResult: JsonObject | undefined;
  for (const LItem of contacts(ARoot)) {
    if (textOf(LItem, 'title') === String(ATitleId) && (!LResult || (!hasData(LResult) && hasData(LItem)))) LResult = LItem;
  }
  return LResult;
}

/** Ünvan listesi (Commons 1193, sunucunun sırasıyla). */
export function parseTitles(AItems: Record<string, unknown>[]): ContactTitle[] {
  return AItems.map((R) => ({
    id: Number(R.CommonID ?? 0),
    name: String(R.NameUser || R.NameEN || R.CommonID || ''),
    standard: Number(R.Level ?? 0) === C_LEVEL_STANDARD && (R.Status === undefined || Number(R.Status) === 1),
  })).filter((T) => T.id > 0);
}

/** Form değerleri: adres alanları ve satırlar (önce her kartta gösterilen ünvanlar, sonra kayıtta dolu olanlar). */
export function contactState(AJson: unknown, ATitles: ContactTitle[]): ContactState {
  const LRoot = parseRoot(AJson);
  const LAddress = isObject(LRoot[C_KEY_ADDRESS]) ? LRoot[C_KEY_ADDRESS] : {};
  const address: Record<string, string> = {};
  for (const F of C_ADDRESS_FIELDS) address[F.id] = textOf(F.group ? LAddress[F.group] : LAddress, F.key);
  address.einvoice = eInvoiceOf(LAddress[C_KEY_EMAIL]);
  const LIds = ATitles.filter((T) => T.standard).map((T) => T.id);
  for (const LItem of contacts(LRoot)) {
    const LId = Number.parseInt(textOf(LItem, 'title'), 10) || 0;
    if (LId > 0 && hasData(LItem) && !LIds.includes(LId)) LIds.push(LId);
  }
  const rows = LIds.map((LId) => {
    const LItem = findContact(LRoot, LId);
    return {
      titleId: LId,
      title: ATitles.find((T) => T.id === LId)?.name ?? String(LId),
      name: textOf(LItem, 'name'),
      email: textOf(LItem, 'email'),
      phone: textOf(LItem, 'phone'),
      other: textOf(LItem, 'other'),
    };
  });
  return { address, rows };
}

function child(AParent: JsonObject, AKey: string): JsonObject {
  if (!isObject(AParent[AKey])) AParent[AKey] = {};
  return AParent[AKey] as JsonObject;
}

/** Değer aynıysa dokunulmaz (sayı olarak duran değer sayı kalır). */
function setText(AObject: JsonObject, AKey: string, AText: string) {
  if (!(AKey in AObject) || textOf(AObject, AKey) !== AText) AObject[AKey] = AText;
}

/** Formdaki değerleri kaydın JSON'ına yazar (masaüstü TfrmContactDetails.Read). */
export function contactJson(AOriginal: unknown, AState: ContactState): string {
  const LRoot = parseRoot(AOriginal);
  const LAddress = child(LRoot, C_KEY_ADDRESS);
  const LEmail = child(LAddress, C_KEY_EMAIL);
  const LOldInvoice = eInvoiceOf(LEmail);
  const LInvoice = (AState.address.einvoice ?? '').trim();
  for (const F of C_ADDRESS_FIELDS) setText(F.group ? child(LAddress, F.group) : LAddress, F.key, (AState.address[F.id] ?? '').trim());
  // Eski anahtar yalnızca adres formda değiştirildiyse güncellenir.
  if (C_KEY_EINVOICE_OLD in LEmail && LInvoice !== LOldInvoice) setText(LEmail, C_KEY_EINVOICE_OLD, LInvoice);
  if (!Array.isArray(LRoot[C_KEY_CONTACTS])) LRoot[C_KEY_CONTACTS] = [];
  const LArray = LRoot[C_KEY_CONTACTS] as unknown[];
  AState.rows.forEach((R, I) => {
    let LItem = findContact(LRoot, R.titleId);
    if (!LItem) {
      // Yeni satır dizinin sonuna: var olan satırların sırası (eski sistem sıra numarasıyla okur) bozulmaz.
      LItem = { title: String(R.titleId), order: I + 1 };
      LArray.push(LItem);
    }
    setText(LItem, 'name', R.name.trim());
    setText(LItem, 'email', R.email.trim());
    setText(LItem, 'phone', R.phone.trim());
    setText(LItem, 'other', R.other.trim());
  });
  return JSON.stringify(LRoot);
}
