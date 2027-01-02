import type { EntityRow, ListRequest } from '../../api/entities';
import { entryText, isAmbiguousNumber, numberError, parseNumber } from '../../lib/numberText';
import { showDate } from '../../lib/dateText';

/** Otel FactSheet'leri (form 10190; Sql 091; masaüstü TfrmHotelFactsheets). */
export const C_ENTITY_FACTSHEETS = 'hotelfactsheets';
export const C_ENTITY_ITEMS = 'hotelfactsheetitems';
export const C_ENTITY_ROOMS = 'hotelfactsheetrooms';
export const C_ENTITY_FILES = 'hotelfactsheetfiles';
/** Yapay zekâ önerileri (Sql 092). */
export const C_ENTITY_PROPOSALS = 'hotelfactsheetproposals';
export const C_ENTITY_PROPOSAL_ROWS = 'hotelfactsheetproposalrows';

export const C_VIEW_DATA = 0;
export const C_VIEW_CHOICES = 1;

export const C_STATUS_DRAFT = 1;
export const C_STATUS_APPROVED = 2;
export const C_STATUS_ARCHIVED = 3;
export const C_STATUS_TEXTS: Readonly<Record<number, string>> = { 1: 'Draft', 2: 'Approved', 3: 'Archived' };

/** Bölümler sunucudaki Section numaralarıdır (1-7). */
export const C_SECTIONS: ReadonlyArray<{ id: number; text: string }> = [
  { id: 1, text: 'General' },
  { id: 2, text: 'Room Features' },
  { id: 3, text: 'Food and Beverage' },
  { id: 4, text: 'Pools and Beach' },
  { id: 5, text: 'Spa and Wellness' },
  { id: 6, text: 'Children' },
  { id: 7, text: 'Activities' },
];
export const C_FEE_TEXTS = ['Not Specified', 'Free', 'Paid Service', 'Conditional'];
export const C_RESERVATION_TEXTS = ['Not Specified', 'No Reservation Needed', 'Reservation Required'];

/** Öneri durumları; 4 (eklendi) ve 5 (vazgeçildi) gösterilmez. */
export const C_PROPOSAL_READING = 1;
export const C_PROPOSAL_READY = 2;
export const C_PROPOSAL_FAILED = 3;
export const C_HEADER_ROW_TEXTS: Readonly<Record<string, string>> = { Concept: 'Concept', TotalRooms: 'Rooms in Document', Period: 'Validity Period' };

export const C_MAX_FILE_BYTES = 30 * 1024 * 1024;
export const C_PAGE_SIZE = 100;

export interface FactsheetRow {
  id: number;
  hotelName: string;
  season: string;
  dateFrom: string;
  dateTo: string;
  status: number;
  itemCount: number;
  fileCount: number;
}

export interface Choice {
  id: number;
  name: string;
  section: number;
  dateFrom: string;
  dateTo: string;
}

export interface Choices {
  seasons: Choice[];
  boards: Choice[];
  views: Choice[];
  features: Choice[];
}

export const C_NO_CHOICES: Choices = { seasons: [], boards: [], views: [], features: [] };

/** Formdaki değerler metindir; sunucuya giderken türüne çevrilir (toBody). */
export type FormValues = Record<string, string>;

type FieldKind = 'text' | 'int' | 'decimal' | 'time' | 'date' | 'id';

export const C_HEADER_FIELDS: Readonly<Record<string, FieldKind>> = {
  HotelID: 'id', SeasonID: 'id', BoardID: 'id', Concept: 'text', DateFrom: 'date', DateTo: 'date', TotalRooms: 'id', Notes: 'text',
};
export const C_ITEM_FIELDS: Readonly<Record<string, FieldKind>> = {
  Section: 'id', FeatureID: 'id', ItemName: 'text', Quantity: 'int', FeeType: 'id', Reservation: 'id', TimeFrom: 'time', TimeTo: 'time',
  DateFrom: 'date', DateTo: 'date', Area: 'decimal', DepthFrom: 'decimal', DepthTo: 'decimal', Capacity: 'int', AgeFrom: 'int', AgeTo: 'int',
  Condition: 'text', PageNo: 'int', Quote: 'text', Order: 'int',
};
export const C_ROOM_FIELDS: Readonly<Record<string, FieldKind>> = {
  RoomName: 'text', RoomCount: 'int', Area: 'decimal', MaxPax: 'int', Beds: 'text', ViewID: 'id', Notes: 'text', PageNo: 'int', Order: 'int', RoomIDs: 'text',
};

const text = (AValue: unknown) => (AValue === null || AValue === undefined ? '' : String(AValue));

export function parseFactsheets(AItems: EntityRow[]): FactsheetRow[] {
  return AItems.map((R) => ({
    id: Number(R.FactsheetID ?? 0),
    hotelName: text(R.HotelName) || text(R.HotelCode),
    season: text(R.SeasonCode),
    dateFrom: text(R.DateFrom).slice(0, 10),
    dateTo: text(R.DateTo).slice(0, 10),
    status: Number(R.Status ?? 0),
    itemCount: Number(R.ItemCount ?? 0),
    fileCount: Number(R.FileCount ?? 0),
  }));
}

/** Seçim listeleri tek istekle gelir (@View = 1); Kind satırın hangi listeye ait olduğunu söyler. */
export function parseChoices(AItems: EntityRow[]): Choices {
  const LAll = AItems.map((R) => ({
    kind: text(R.Kind),
    choice: { id: Number(R.ID ?? 0), name: text(R.Name), section: Number(R.Section ?? 0), dateFrom: text(R.DateFrom), dateTo: text(R.DateTo) },
  }));
  const pick = (AKind: string) => LAll.filter((C) => C.kind === AKind).map((C) => C.choice);
  return { seasons: pick('Season'), boards: pick('Board'), views: pick('View'), features: pick('Feature') };
}

export function factsheetsFilter(ALanguage: string, ASearch: string, AStatus: number): ListRequest {
  return { Language: ALanguage, Status: AStatus, Search: ASearch.trim(), Page: 1, PageSize: C_PAGE_SIZE };
}

/** Kaydın form değerleri; tarih yyyy-mm-dd, boş (NULL) sayı boş metindir. */
export function toForm(ARow: EntityRow, AFields: Readonly<Record<string, FieldKind>>): FormValues {
  const LForm: FormValues = {};
  for (const [LField, LKind] of Object.entries(AFields)) {
    const LText = text(ARow[LField]);
    LForm[LField] = LKind === 'date' ? LText.slice(0, 10) : LKind === 'id' ? LText || '0' : LKind === 'decimal' ? entryText(LText) : LText;
  }
  return LForm;
}

const C_INT = /^\d+$/;
const C_TIME = /^([01]\d|2[0-3]):[0-5]\d$/;

/** Biçimi hatalı alanların adları. */
export function invalidFields(AForm: FormValues, AFields: Readonly<Record<string, FieldKind>>): string[] {
  return Object.entries(AFields)
    .filter(([LField, LKind]) => {
      const LText = (AForm[LField] ?? '').trim();
      if (LText === '') return false;
      if (LKind === 'int' || LKind === 'id') return !C_INT.test(LText);
      if (LKind === 'decimal') return (parseNumber(LText) ?? -1) < 0;
      return LKind === 'time' && !C_TIME.test(LText);
    })
    .map(([LField]) => LField);
}

/** Hatalı alanların uyarısı: iki türlü okunabilen sayı varsa nasıl yazılacağı. */
export function invalidMessage(AForm: FormValues, AInvalid: string[], AFields: Readonly<Record<string, FieldKind>>): string {
  const LField = AInvalid.find((F) => AFields[F] === 'decimal' && isAmbiguousNumber(AForm[F] ?? ''));
  return numberError(LField ? AForm[LField] : '', 'Check the marked fields.');
}

/** Kaydet gövdesi: boş sayı, saat ve tarih NULL gider (sunucu alanı boşaltır); Order boşsa sunucu sıra verir. */
export function toBody(AForm: FormValues, AFields: Readonly<Record<string, FieldKind>>): EntityRow {
  const LBody: EntityRow = {};
  for (const [LField, LKind] of Object.entries(AFields)) {
    const LText = (AForm[LField] ?? '').trim();
    if (LKind === 'text') LBody[LField] = LText;
    else if (LKind === 'id') LBody[LField] = Number(LText || 0);
    else if (LText === '') LBody[LField] = null;
    else if (LKind === 'int') LBody[LField] = Number(LText);
    else if (LKind === 'decimal') LBody[LField] = parseNumber(LText);
    else LBody[LField] = LText;
  }
  return LBody;
}

/** Sezon seçilince geçerlilik dönemi sezonun tarihleriyle dolar; elle girilmiş dönem korunur. */
export function applySeason(AForm: FormValues, ASeasonId: string, ASeasons: Choice[]): FormValues {
  const LOld = ASeasons.find((S) => String(S.id) === AForm.SeasonID);
  const LNew = ASeasons.find((S) => String(S.id) === ASeasonId);
  const LUntouched = (AForm.DateFrom === '' && AForm.DateTo === '') || (!!LOld && AForm.DateFrom === LOld.dateFrom && AForm.DateTo === LOld.dateTo);
  const LForm = { ...AForm, SeasonID: ASeasonId };
  return LUntouched && LNew && LNew.dateFrom !== '' ? { ...LForm, DateFrom: LNew.dateFrom, DateTo: LNew.dateTo } : LForm;
}

/** Bölümün önerilen özellikleri önce, diğerleri sonra. */
export function featuresOf(AFeatures: Choice[], ASection: number): { own: Choice[]; other: Choice[] } {
  return { own: AFeatures.filter((F) => F.section === ASection), other: AFeatures.filter((F) => F.section !== ASection) };
}

const range = (AFrom: string, ATo: string, ASeparator: string) => (AFrom === '' && ATo === '' ? '' : AFrom === ATo ? AFrom : `${AFrom}${ASeparator}${ATo}`);

/** Listedeki ayrıntı: adet, saat, dönem, alan, derinlik, kapasite, yaş ve koşul; dolu olanlar. */
export function itemSummary(ARow: EntityRow): string {
  const V = (AField: string) => text(ARow[AField]);
  return [
    V('Quantity') && `× ${V('Quantity')}`,
    range(V('TimeFrom'), V('TimeTo'), '–'),
    range(showDate(V('DateFrom').slice(0, 10)), showDate(V('DateTo').slice(0, 10)), ' – '),
    V('Area') && `${V('Area')} m²`,
    range(V('DepthFrom'), V('DepthTo'), '–') && `↕ ${range(V('DepthFrom'), V('DepthTo'), '–')} m`,
    V('Capacity') && `${V('Capacity')} pax`,
    range(V('AgeFrom'), V('AgeTo'), '–') && `(${range(V('AgeFrom'), V('AgeTo'), '–')})`,
    V('Condition'),
  ]
    .filter((P) => P !== '')
    .join(' · ');
}

export interface Proposal {
  id: number;
  status: number;
  error: string;
  documentHotel: string;
  /** Belgede yazan sezon ya da dönem; seasonDiffers: factsheet'in dönemiyle çakışmıyor. */
  documentSeason: string;
  seasonDiffers: boolean;
  rowVersion: unknown;
}

/** Son okuma listenin ilk satırıdır; eklenmiş ya da vazgeçilmişse açık öneri yoktur. */
export function openProposal(AItems: EntityRow[]): Proposal | null {
  const LRow = AItems[0];
  if (!LRow || Number(LRow.Status) > C_PROPOSAL_FAILED) return null;
  return { id: Number(LRow.ProposalID), status: Number(LRow.Status), error: text(LRow.Error), documentHotel: text(LRow.DocumentHotel), documentSeason: text(LRow.DocumentSeason), seasonDiffers: Number(LRow.SeasonDiffers) > 0, rowVersion: LRow.RowVersion };
}

/** Sunucunun önerdiği seçim: factsheet'te olmayan satırlar ve boş başlık alanları. */
export const initialRowKeys = (ARows: EntityRow[]): ReadonlySet<string> => new Set(ARows.filter((R) => Number(R.Selected) > 0).map((R) => String(R.RowKey)));

/** FactSheet'te aynı bölüm ve sayfadaki benzer adlı satır; yoksa boş. Böyle öneri işaretsiz gelir. */
export const similarName = (ARow: EntityRow): string => text(ARow.SimilarName);

/** Satırlar sunucunun sırasıyla: başlık, odalar, bölümlere göre olanaklar; boş grup gösterilmez. */
export function proposalGroups(ARows: EntityRow[]): Array<{ text: string; rows: EntityRow[] }> {
  return [
    { text: 'FactSheet', rows: ARows.filter((R) => R.Kind === 'Header') },
    { text: 'Rooms', rows: ARows.filter((R) => R.Kind === 'Room') },
    ...C_SECTIONS.map((S) => ({ text: S.text, rows: ARows.filter((R) => R.Kind === 'Item' && Number(R.Section) === S.id) })),
  ].filter((G) => G.rows.length > 0);
}

export const isPdf = (APath: string) => APath.toLowerCase().endsWith('.pdf');

export const roomIdsOf = (AText: string) => AText.split(',').map(Number).filter((N) => N > 0);

export function toggleRoom(AText: string, ARoomId: number): string {
  const LIds = roomIdsOf(AText);
  return (LIds.includes(ARoomId) ? LIds.filter((R) => R !== ARoomId) : [...LIds, ARoomId]).join(',');
}

/** Belgedeki oda sayısı otel kartındakinden farklı mı (ikisi de biliniyorsa)? */
export const roomsDiffer = (ADocument: number, ACard: number) => ADocument > 0 && ACard > 0 && ADocument !== ACard;

export const fileSizeText = (ABytes: number) => (ABytes >= 1048576 ? `${(ABytes / 1048576).toFixed(1)} MB` : `${Math.ceil(ABytes / 1024)} KB`);

export const fileNameOf = (APath: string) => APath.split(/[\\/]/).pop() ?? APath;

const C_MAX_FILE_NAME = 80;

/** Dosya adı sunucudaki kolona (80) sığacak biçimde kısaltılır; uzantı korunur (masaüstü ShortName). */
export function shortFileName(AName: string): string {
  if (AName.length <= C_MAX_FILE_NAME) return AName;
  const LDot = AName.lastIndexOf('.');
  const LExt = LDot > 0 ? AName.slice(LDot) : '';
  return AName.slice(0, C_MAX_FILE_NAME - LExt.length) + LExt;
}
