import type { EntityRow, ListRequest } from '../../api/entities';
import { showDate } from '../../lib/dateText';

/** Otel kontratları (form 10239 - 10245 ve 10247; Sql 093, 096, 099, 102 ve 107; masaüstü TfrmContracts). */
export const C_ENTITY_CONTRACTS = 'contracts';
export const C_ENTITY_REVISIONS = 'contractrevisions';
export const C_ENTITY_SHARES = 'contractshares';
export const C_ENTITY_CANCELLATIONS = 'contractcancellations';
export const C_ENTITY_PERIODS = 'contractperiods';
export const C_ENTITY_ROOMS = 'contractrooms';
export const C_ENTITY_ROOM_PAXES = 'contractroompaxes';
export const C_ENTITY_ROOM_SHARES = 'contractroomshares';
export const C_ENTITY_RATES = 'contractrates';
export const C_ENTITY_RATE_PAXES = 'contractratepaxes';
export const C_ENTITY_ACTIONS = 'contractactions';
export const C_ENTITY_ACTION_ROOMS = 'contractactionrooms';
export const C_ENTITY_ACTION_OPERATORS = 'contractactionoperators';
export const C_ENTITY_ACTION_PAYMENTS = 'contractactionpayments';
export const C_ENTITY_ACTION_COMBOS = 'contractactioncombos';
export const C_ENTITY_ALLOTMENTS = 'allotments';
export const C_ENTITY_ALLOTMENT_ACTIONS = 'allotmentactions';
export const C_ENTITY_ALLOTMENT_ACTION_ITEMS = 'allotmentactionitems';
export const C_ENTITY_ALLOTMENT_HISTORY = 'allotmenthistory';
/** Sayfa türleri ([system].[EntityFormID]): menüden açılan form ekranı kendi sekmesiyle açar. */
export const C_TYPE_PERIODS = 2;
export const C_TYPE_ROOMS = 3;
export const C_TYPE_RATES = 4;
export const C_TYPE_ACTIONS = 5;
export const C_TYPE_SPECIAL_OFFERS = 6;
export const C_TYPE_YIELD = 7;
/** Aksiyonun türü, tutar türü ve uzun konaklama kuralı (Commons numaraları; Sql 102 ve 104). */
export const C_ACTION_SPECIAL_OFFER = 14116;
const C_AMOUNT_PERCENT = 14041;
const C_RELATION_BETWEEN = 13982;
export const C_VIEW_CHOICES = 1;
export const C_PAGE_SIZE = 100;

export interface Choice {
  id: number;
  name: string;
  /** Yalnızca sezonlarda dolu (yyyy-mm-dd). */
  dateTo: string;
}

/** Seçim listeleri tek istekle gelir (@View = 1): Kind -> seçenekler, sunucunun sırasıyla. */
export type ContractChoices = ReadonlyMap<string, Choice[]>;

export interface ContractFilter {
  search: string;
  seasonId: number;
  operatorId: number;
  usageId: number;
  status: number;
  /** Yalnızca export edilenler; operatör seçiliyse onun paylaşımında da export açık olanlar. */
  exported: boolean;
}

export const C_NO_FILTER: ContractFilter = { search: '', seasonId: 0, operatorId: 0, usageId: 0, status: 0, exported: false };

/** Kartta gösterilen alan; value kullanıcı verisidir, yalnızca başlık (ve flag değeri) çevrilir. */
export interface ContractField {
  label: string;
  value: string;
  translate?: boolean;
  wide?: boolean;
}

export const text = (AValue: unknown) => (AValue === null || AValue === undefined ? '' : String(AValue));

/** 0 "belirtilmedi" demektir ve boş gösterilir. */
export const numberText = (AValue: unknown) => (Number(AValue ?? 0) === 0 ? '' : String(AValue));

export const flagText = (AValue: unknown) => (Number(AValue ?? 0) === 1 ? 'Yes' : 'No');

const joined = (ASeparator: string, ...AParts: string[]) => AParts.filter((P) => P !== '').join(ASeparator);

export function parseChoices(AItems: EntityRow[]): ContractChoices {
  const LResult = new Map<string, Choice[]>();
  for (const LRow of AItems) {
    const LKind = text(LRow.Kind);
    const LList = LResult.get(LKind) ?? [];
    LList.push({ id: Number(LRow.ID ?? 0), name: text(LRow.Name), dateTo: text(LRow.DateTo) });
    LResult.set(LKind, LList);
  }
  return LResult;
}

/**
 * Ekranın açıldığı sezon (masaüstü TfrmContracts.CurrentSeasonID): bitmemiş sezonlardan ilk bitecek olanı. Bütün
 * yılları kapsayan S9999 en son bittiği için başka sezon varken seçilmez. Bitmemiş sezon yoksa 0.
 */
export function currentSeasonId(AChoices: ContractChoices, AToday: string): number {
  const LOpen = (AChoices.get('Season') ?? []).filter((C) => C.dateTo >= AToday);
  return LOpen.sort((A, B) => A.dateTo.localeCompare(B.dateTo))[0]?.id ?? 0;
}

/** Seçim listesinde olmayan (ör. pasif) kayıt numarasıyla gösterilir. */
export function choiceName(AChoices: ContractChoices, AKind: string, AId: unknown): string {
  const LId = Number(AId ?? 0);
  if (LId === 0) return '';
  return AChoices.get(AKind)?.find((C) => C.id === LId)?.name || `#${LId}`;
}

export function contractsRequest(ALanguage: string, AFilter: ContractFilter, APage: number): ListRequest {
  return {
    Language: ALanguage,
    SeasonID: AFilter.seasonId,
    OperatorID: AFilter.operatorId,
    UsageID: AFilter.usageId,
    Status: AFilter.status,
    ...(AFilter.exported ? { Exported: 1 } : {}),
    Search: AFilter.search.trim(),
    Page: APage,
    PageSize: C_PAGE_SIZE,
  };
}

/** "1 - 3"; iki sınır aynıysa tek sayı. */
export function limitText(AMin: unknown, AMax: unknown): string {
  const LMin = Number(AMin ?? 0);
  const LMax = Number(AMax ?? 0);
  return LMin === LMax ? String(LMax) : `${LMin} - ${LMax}`;
}

/** Seçilen oda; revizyonda yoksa ilk oda. Oda RoomID ile izlenir: revizyon değişince aynı oda seçili kalır. */
export function roomOf(ARooms: EntityRow[], ARoomId: number): EntityRow | undefined {
  return ARooms.find((R) => Number(R.RoomID) === ARoomId) ?? ARooms[0];
}

/** Kişi kombinasyonu: "2 + 1 | 0-6.99 %50". */
export function comboText(ARow: EntityRow): string {
  return joined(' | ', joined(' + ', text(ARow.Adult), numberText(ARow.Child)), text(ARow.ChildText));
}

/** Fiyat: en az iki, en çok üç ondalık. */
export function priceText(AValue: unknown): string {
  return Number(AValue ?? 0).toFixed(3).replace(/0$/, '');
}

/** Birim fiyat; dönemin kendi formülü varsa yanında: "125.00 (*1.25)". */
export function rateText(ARow: EntityRow): string {
  const LPrice = priceText(ARow.UnitRate);
  return Number(ARow.IsOwnFormula ?? 0) === 1 ? `${LPrice} (${text(ARow.BaseFormula)})` : LPrice;
}

/** Kombinasyon fiyatı: "225.00 (150.00 + 75.00)". Sonundaki ! elle yazılan fiyat, * döneme özel çarpandır. */
export function ratePaxText(ARow: EntityRow): string {
  const LParts = Number(ARow.ChildRate ?? 0) === 0 ? '' : ` (${priceText(ARow.AdultRate)} + ${priceText(ARow.ChildRate)})`;
  let LMark = '';
  if (Number(ARow.IsManual ?? 0) === 1) LMark = ' !';
  else if (Number(ARow.IsOwnMultiply ?? 0) === 1) LMark = ' *';
  return `${priceText(ARow.TotalRate)}${LParts}${LMark}`;
}

/** Aksiyonun tutarı: "15.00 %" ya da "7.50 + 3.50" (yetişkin + çocuk). Yönünü "Affect to Rate" söyler. */
export function actionAmountText(ARow: EntityRow): string {
  const LAmount = priceText(ARow.Amount);
  if (Number(ARow.AmountTypeID) === C_AMOUNT_PERCENT) return `${LAmount} %`;
  return Number(ARow.ChildAmount ?? 0) === 0 ? LAmount : `${LAmount} + ${priceText(ARow.ChildAmount)}`;
}

/** "7 kal 6 öde" satırları ([{"Stay":7,"Pay":6}]): "7/6, 14/12". */
export function stayPayText(AValue: unknown): string {
  try {
    const LRows: unknown = JSON.parse(text(AValue) || '[]');
    return Array.isArray(LRows) ? LRows.map((R: { Stay?: number; Pay?: number }) => `${R.Stay ?? ''}/${R.Pay ?? ''}`).join(', ') : '';
  } catch {
    return '';
  }
}

/** Aksiyonun koşulu: kuralı, pansiyonu, seçeneği, gece (Senior'da yaş) sınırı ve "7/6" satırları. */
export function actionRuleText(ARow: EntityRow, AChoices: ContractChoices): string {
  let LLimit = numberText(ARow.DayAgeMax);
  if (LLimit !== '') LLimit = Number(ARow.RelationID) === C_RELATION_BETWEEN ? `${text(ARow.DayAgeMin)} - ${LLimit}` : `>= ${LLimit}`;
  return joined(
    ' | ',
    choiceName(AChoices, 'ActionRelation', ARow.RelationID),
    choiceName(AChoices, 'Board', ARow.BoardID),
    choiceName(AChoices, 'ActionOption', ARow.OptionID),
    LLimit,
    stayPayText(ARow.StayPay),
  );
}

/** Operatörün EB ödemesi: "30.00 % | 31.12.2026". Yanıtta operatörün alış ve satış satırları ayrıdır. */
export function paymentText(APayments: EntityRow[], AOperatorId: unknown, AIsBuying: number): string {
  const LRow = APayments.find((P) => Number(P.OperatorID) === Number(AOperatorId) && Number(P.IsBuying) === AIsBuying);
  return LRow ? joined(' | ', `${priceText(LRow.PaymentRate)} %`, showDate(LRow.PaymentDate)) : '';
}

/** yyyy-mm-dd yılsız: "01.04". */
export function dayMonth(AValue: unknown): string {
  const LDate = text(AValue);
  return LDate === '' ? '' : `${LDate.slice(8, 10)}.${LDate.slice(5, 7)}`;
}

/** Kendi fiyatı olan dönemin ve fiyatını ondan alan (aynı kodlu) dönemlerin tarihleri: "05.06 - 06.06", "10.06 - 13.06". */
export function periodDates(APeriods: EntityRow[], APeriodId: number): string[] {
  return APeriods.filter((P) => Number(P.PeriodID) === APeriodId || Number(P.MainPeriodID) === APeriodId)
    .map((P) => `${dayMonth(P.DateFrom)} - ${dayMonth(P.DateTo)}`);
}

export interface PriceTable {
  /** lines: kolon başlığının satırları (kod ilk tarihin önünde); title: tek satırlık hali. */
  periods: { id: number; title: string; lines: string[] }[];
  rows: { id: number; item: EntityRow; cells: ReadonlyMap<number, EntityRow> }[];
}

/** Fiyat satırlarını AKeyField'e, kolonlarını döneme göre toplar; sıra sunucunun sırasıdır. Başlıkların tarihleri APeriods'tandır. */
export function priceTable(AItems: EntityRow[], AKeyField: string, APeriods: EntityRow[]): PriceTable {
  const LPeriods = new Map<number, string[]>();
  const LRows = new Map<number, { item: EntityRow; cells: Map<number, EntityRow> }>();
  for (const LItem of AItems) {
    const LPeriodId = Number(LItem.PeriodID);
    if (!LPeriods.has(LPeriodId)) {
      const LDates = periodDates(APeriods, LPeriodId);
      const [LFirst, ...LOthers] = LDates.length > 0 ? LDates : periodDates([LItem], LPeriodId);
      LPeriods.set(LPeriodId, [`${text(LItem.Code)} | ${LFirst}`, ...LOthers]);
    }
    const LId = Number(LItem[AKeyField]);
    const LRow = LRows.get(LId) ?? { item: LItem, cells: new Map<number, EntityRow>() };
    LRow.cells.set(LPeriodId, LItem);
    LRows.set(LId, LRow);
  }
  return {
    periods: [...LPeriods].map(([id, lines]) => ({ id, title: lines.join(' / '), lines })),
    rows: [...LRows].map(([id, R]) => ({ id, ...R })),
  };
}

/** Yield tablosunda gösterilebilen değerler: başlığı ve satırdaki alanı. */
export const C_YIELD_VALUES = [
  { field: 'Free', label: 'Remaining' },
  { field: 'Allotment', label: 'Allotment' },
  { field: 'Sold', label: 'Sold' },
  { field: 'ReleaseDays', label: 'Release Days' },
  { field: 'MinStay', label: 'Minimum Stay' },
] as const;
export type YieldField = (typeof C_YIELD_VALUES)[number]['field'];

/** Kontenjanı bu sayı olan gün serbest satıştır (Sql 107). */
export const C_FREE_SALE = 99;
export const C_CONFIRMATION_NAMES: Readonly<Record<number, string>> = { 0: 'Waiting', 1: 'Confirmed', 3: 'Rejected' };

const pad = (AValue: number) => String(AValue).padStart(2, '0');
const isoMonth = (AYear: number, AMonth: number) => `${AYear}-${pad(AMonth)}`;

/** Ay ("2026-07") üzerine AStep ay ekler. */
export function addMonths(AMonth: string, AStep: number): string {
  const LIndex = Number(AMonth.slice(0, 4)) * 12 + Number(AMonth.slice(5, 7)) - 1 + AStep;
  return isoMonth(Math.floor(LIndex / 12), (LIndex % 12) + 1);
}

/** Açılan ay: bugünün ayı; kontratın tarihlerinin dışındaysa en yakın ayı. */
export function firstMonth(AToday: string, ADateFrom: string, ADateTo: string): string {
  const LMonth = AToday.slice(0, 7);
  if (ADateFrom !== '' && LMonth < ADateFrom.slice(0, 7)) return ADateFrom.slice(0, 7);
  return ADateTo !== '' && LMonth > ADateTo.slice(0, 7) ? ADateTo.slice(0, 7) : LMonth;
}

/** Ayın bütün günleri, "2026-07-01" biçiminde. */
export function monthDays(AMonth: string): string[] {
  const LCount = new Date(Date.UTC(Number(AMonth.slice(0, 4)), Number(AMonth.slice(5, 7)), 0)).getUTCDate();
  return Array.from({ length: LCount }, (_, I) => `${AMonth}-${pad(I + 1)}`);
}

export const isWeekend = (ADate: string) => [0, 6].includes(new Date(`${ADate}T00:00:00Z`).getUTCDay());

export interface YieldRow {
  roomId: number;
  title: string;
  days: ReadonlyMap<string, EntityRow>;
}

/** Gün satırlarını odaya göre toplar; sıra sunucunun sırasıdır. */
export function yieldRows(AItems: EntityRow[]): YieldRow[] {
  const LRows = new Map<number, { title: string; days: Map<string, EntityRow> }>();
  for (const LItem of AItems) {
    const LId = Number(LItem.RoomID);
    const LRow = LRows.get(LId) ?? { title: joined(' | ', text(LItem.ContractCode), text(LItem.RoomName)), days: new Map<string, EntityRow>() };
    LRow.days.set(text(LItem.StayDate), LItem);
    LRows.set(LId, LRow);
  }
  return [...LRows].map(([roomId, R]) => ({ roomId, ...R }));
}

/** Günün rengi: satış kapalıysa stopped, kontratta ya da operatörde oda kalmadıysa full, diğerlerinde open. */
export function yieldState(ARow: EntityRow): 'stopped' | 'full' | 'open' {
  if (Number(ARow.IsStopped ?? 0) === 1) return 'stopped';
  return Math.min(Number(ARow.Free ?? 0), Number(ARow.ContractFree ?? ARow.Free ?? 0)) <= 0 ? 'full' : 'open';
}

/** "26.12.2026 10:59" (UTC); boşsa "". */
export const timeText = (AValue: unknown) => showDate(text(AValue).slice(0, 16));

/** "101 - 200 / 2764"; kayıt yoksa "0". */
export function rangeText(APage: number, ARowCount: number, ATotal: number): string {
  if (ARowCount === 0) return '0';
  const LFirst = (APage - 1) * C_PAGE_SIZE;
  return `${LFirst + 1} - ${LFirst + ARowCount} / ${ATotal}`;
}

/** Kontrat kartının alanları, masaüstündeki sırayla. */
export function contractFields(ARecord: EntityRow, AChoices: ContractChoices): ContractField[] {
  const choice = (ALabel: string, AKind: string): ContractField => ({ label: ALabel, value: choiceName(AChoices, AKind, ARecord[`${AKind}ID`]) });
  const flag = (ALabel: string, AName: string): ContractField => ({ label: ALabel, value: flagText(ARecord[AName]), translate: true });
  return [
    { label: 'Hotel', value: text(ARecord.HotelName) },
    { label: 'Tour Operator', value: text(ARecord.OperatorName) },
    choice('Company', 'Company'),
    choice('Season', 'Season'),
    choice('Board', 'Board'),
    choice('Currency', 'Currency'),
    choice('Market', 'Market'),
    choice('Usage', 'Usage'),
    { label: 'Buying Contract', value: numberText(ARecord.BuyingContractID) },
    { label: 'Signed By', value: text(ARecord.SignedBy) },
    { label: 'Signed for the Hotel By', value: joined(' / ', text(ARecord.HotelSignedBy), text(ARecord.HotelSignedByEx)) },
    flag('Exportable', 'IsExporting'),
    flag('Shareable', 'IsShareable'),
    choice('Payment', 'Payment'),
    { label: 'Payment Day', value: joined(' | ', numberText(ARecord.PaymentDay), choiceName(AChoices, 'PaymentDay', ARecord.PaymentDayID)) },
    flag('Direct Payment', 'IsDirectPayment'),
    choice('Pricing', 'Pricing'),
    choice('Application', 'Application'),
    choice('Duration', 'Duration'),
    choice('Children', 'Children'),
    { label: 'Age of Infant', value: numberText(ARecord.InfantAge) },
    { label: 'Min Rooms', value: numberText(ARecord.MinRooms) },
    { label: 'Minimum Stay', value: numberText(ARecord.MinStay) },
    { label: 'Countries', value: text(ARecord.Countries), wide: true },
  ];
}
