import type { EntityRow, ListRequest } from '../../api/entities';
import { numberError, parseNumber } from '../../lib/numberText';
import { cellText, displayText, normalizeTime, num, type CascadeConfig, type PaneColumn } from './cascade';

/**
 * Tur biletleri (masaüstü TfrmTicketSales, TfrmTicketEdit, TfrmTicketBooklets; Sql 152): 10318 Satış (tür 0), 10317
 * Turlar Gezgini (tür 1), 10320 Bilet Koçanları.
 */
export const C_ENTITY_SALES = 'ticketsales';
export const C_ENTITY_PAXES = 'ticketpaxes';
export const C_ENTITY_BOOKLETS = 'ticketbooklets';
/** Bilet ve yolcu kayıt yetkisi her iki ekranda da Satış formunundur. */
export const C_FORM_SALES = 10318;
export const C_TYPE_EXPLORER = 1;
// GetTicketSalesList View değerleri.
export const C_VIEW_CHOICES = 1;
export const C_VIEW_HOTELS = 2;
export const C_VIEW_ROOMS = 3;
export const C_VIEW_TICKETS = 4;
export const C_VIEW_PRICE = 5;
const C_VIEW_PAXES = 6;
export const C_VIEW_OTHER = 7;
export const C_STATUS_ACTIVE = 1;
export const C_STATUS_CANCELLED = 3;
export const C_SELLING_NORMAL = '14184';
export const C_SELLING_MANUAL = '14185';
export const C_SELLING_FREE = '14186';
const C_PAYMENT_CASH = '16418';
const C_BOOKLET_SIZE = 50;
export const C_ENTRY_CLOSED = 'Tour tickets are still sold in the old system. This screen is view only.';

/** Turlar Gezgini'nin sekmeleri; Satış ekranında yalnızca ilki vardır. */
export type TicketTab = 'tickets' | 'names' | 'cancelled' | 'noShows';
export const C_TABS: { key: TicketTab; title: string }[] = [
  { key: 'tickets', title: 'Tickets' },
  { key: 'names', title: 'All Names' },
  { key: 'cancelled', title: 'Cancelled Tickets' },
  { key: 'noShows', title: 'No Shows' },
];
/** Satırları bilet değil yolcu olan sekmeler. */
export const isPaxTab = (ATab: TicketTab): boolean => ATab === 'names' || ATab === 'noShows';

// ---------------------------------------------------------------- form alanları

export interface Option {
  id: string;
  name: string;
}

export interface FormField {
  field: string;
  title: string;
  kind: 'choice' | 'date' | 'number' | 'integer' | 'clock' | 'text';
  options?: Option[];
  required?: boolean;
  maxLength?: number;
}

export type FormValues = Record<string, string>;
export type FormBody = { ok: true; body: EntityRow } | { ok: false; message: string; field: string };

/** Alanların kayıttaki değerleri (kayıt yoksa boş). */
export function formValues(AFields: FormField[], ARow?: EntityRow): FormValues {
  return Object.fromEntries(AFields.map((F) => [F.field, ARow ? cellText(ARow, F.field) : '']));
}

/** Kayıt gövdesi: boş liste, tarih ve sayı gönderilmez (sunucu kayıtlı değeri korur); metin ve saat boşaltılabilir. */
export function formBody(AFields: FormField[], AValues: FormValues): FormBody {
  const LBody: EntityRow = {};
  for (const F of AFields) {
    const LText = (AValues[F.field] ?? '').trim();
    // 0, yalnızca listede "yok" seçeneği varsa bir seçimdir.
    const LEmpty = LText === '' || (F.kind === 'choice' && LText === '0' && !F.options?.some((O) => O.id === '0'));
    if (LEmpty && F.required) return { ok: false, message: 'Fill in the required fields.', field: F.field };
    if (F.kind === 'text') LBody[F.field] = LText;
    else if (F.kind === 'clock') {
      const LTime = LEmpty ? '' : normalizeTime(LText);
      if (LTime === null) return { ok: false, message: 'Enter the time as HH:MM.', field: F.field };
      LBody[F.field] = LTime;
    } else if (LEmpty) continue;
    else if (F.kind === 'date') LBody[F.field] = LText;
    else if (F.kind === 'number') {
      const LValue = parseNumber(LText);
      if (LValue === null || LValue < 0) return { ok: false, message: numberError(LText, 'Enter a number (0 or more).'), field: F.field };
      LBody[F.field] = LValue;
    } else {
      if (!/^\d+$/.test(LText)) return { ok: false, message: 'Enter a whole number (0 or more).', field: F.field };
      LBody[F.field] = Number(LText);
    }
  }
  return { ok: true, body: LBody };
}

// ---------------------------------------------------------------- seçim listeleri ve süzgeç

/** View 1 satırlarından AKind türündekiler; AParentId verilirse yalnızca ona bağlı olanlar. */
export function choicesOf(AChoices: EntityRow[], AKind: string, AParentId = 0): Option[] {
  return AChoices.filter((C) => C.Kind === AKind && (AParentId === 0 || num(C, 'ParentID') === AParentId)).map((C) => ({
    id: cellText(C, 'ID'),
    name: cellText(C, 'Name'),
  }));
}

export const isEntryOpen = (AChoices: EntityRow[]): boolean => AChoices.some((C) => C.Kind === 'EntryOpen' && num(C, 'ID') === 1);

const C_NONE: Option = { id: '0', name: '-' };

/** Yerel takvimin günü: yyyy-mm-dd. */
export function isoDay(ADate: Date, AAddDays = 0): string {
  const LDay = new Date(ADate.getFullYear(), ADate.getMonth(), ADate.getDate() + AAddDays);
  return `${LDay.getFullYear()}-${String(LDay.getMonth() + 1).padStart(2, '0')}-${String(LDay.getDate()).padStart(2, '0')}`;
}

/** Satış ekranı bugün satılanlarla, Turlar Gezgini bugünün turlarıyla açılır. */
export function firstFilter(AType: number, AToday: string): FormValues {
  return { DateType: AType === C_TYPE_EXPLORER ? '1' : '2', DateFrom: AToday, DateTo: AToday };
}

export function filterFields(AType: number, AChoices: EntityRow[], AFilter: FormValues): FormField[] {
  const LChoice = (AField: string, ATitle: string, AKind: string, AParentId = 0): FormField => ({
    field: AField,
    title: ATitle,
    kind: 'choice',
    options: choicesOf(AChoices, AKind, AParentId),
  });
  return [
    { field: 'DateType', title: 'Date Type', kind: 'choice', required: true, options: [{ id: '1', name: 'Tour Date' }, { id: '2', name: 'Sales Date' }] },
    { field: 'DateFrom', title: 'Date From', kind: 'date' },
    { field: 'DateTo', title: 'Date To', kind: 'date' },
    LChoice('GuideID', 'Guide', 'Guide'),
    ...(AType === C_TYPE_EXPLORER
      ? [LChoice('RegionID', 'Region', 'Region'), LChoice('SubRegionID', 'Sub Region', 'SubRegion', Number(AFilter.RegionID ?? 0))]
      : [LChoice('ExcursionID', 'Tour', 'Tour')]),
    LChoice('HotelID', 'Hotel', 'Hotel'),
    LChoice('OperatorID', 'Operator', 'Operator'),
    { field: 'TicketCode', title: 'Ticket No', kind: 'text', maxLength: 15 },
  ];
}

/** Bilet (ya da yolcu) listesinin isteği. */
export function salesRequest(AType: number, ATab: TicketTab, AFields: FormField[], AFilter: FormValues, ALanguage: string): ListRequest {
  const LBody = formBody(AFields, AFilter);
  const LStatus = ATab === 'cancelled' ? C_STATUS_CANCELLED : AType === C_TYPE_EXPLORER ? C_STATUS_ACTIVE : 0;
  return {
    ...(LBody.ok ? (LBody.body as ListRequest) : {}),
    Language: ALanguage,
    View: isPaxTab(ATab) ? C_VIEW_PAXES : 0,
    Status: LStatus,
    ...(ATab === 'noShows' ? { NoShow: 1 } : {}),
  };
}

// ---------------------------------------------------------------- tablolar

const text = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'text' });
const date = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'date' });
const count = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'integer' });
const C_AMOUNT: PaneColumn[] = [{ field: 'Amount', title: 'Amount', kind: 'decimal' }, text('CurrencyCode', 'Currency')];
/** Durum sütunu sunucudan gelmez; ticketState yazar. */
const C_STATE = text('State', 'Status');
const C_NO_SHOW: PaneColumn[] = [text('IsNoShow', 'No Show'), text('NoShowNote', 'Note')];
const C_PERSON: PaneColumn[] = [text('FullName', 'Client Name'), text('TitleName', 'Title'), count('Age', 'Age')];

export const C_SALES_COLUMNS: PaneColumn[] = [
  text('TicketCode', 'Ticket No'), text('ExcursionName', 'Tour'), date('TourDate', 'Tour Date'), text('HotelName', 'Hotel'),
  text('OperatorCode', 'Operator'), text('ClientName', 'Client Name'), text('RoomNumber', 'Room Nr'), text('PickupTime', 'Pick up time'),
  count('Adult', 'Adult'), count('Child', 'Child'), count('Infant', 'Infant'), count('TotalPax', 'Total Pax'), ...C_AMOUNT, C_STATE,
  text('SellingName', 'Selling Type'), text('PaymentName', 'Type of Payment'), date('SoldDate', 'Sales Date'), text('GuideName', 'Guide'),
  text('Voucher', 'Voucher'), text('RegionName', 'Region'), text('Notes', 'Notes'), date('CancelledOn', 'Cancellation Date'),
  text('CancelNote', 'Cancellation notes'),
];
export const C_NAMES_COLUMNS: PaneColumn[] = [
  text('TicketCode', 'Ticket No'), ...C_PERSON, text('ExcursionName', 'Tour'), date('TourDate', 'Tour Date'), text('HotelName', 'Hotel'),
  text('RoomNumber', 'Room Nr'), text('OperatorCode', 'Operator'), text('Voucher', 'Voucher'), text('PickupTime', 'Pick up time'), ...C_NO_SHOW,
];
export const C_PAX_COLUMNS: PaneColumn[] = [
  ...C_PERSON, date('BirthDate', 'Birth Date'), text('LanguageName', 'Language'), text('NationalityName', 'Nationality'),
  text('Voucher', 'Voucher'), text('Phone', 'Phone'), text('Email', 'E-Mail'), ...C_NO_SHOW,
];
export const C_OTHER_COLUMNS: PaneColumn[] = [
  text('TicketCode', 'Ticket No'), text('ExcursionName', 'Tour'), date('TourDate', 'Tour Date'), count('TotalPax', 'Total Pax'), ...C_AMOUNT, C_STATE,
];
export const C_TOUR_COLUMNS: PaneColumn[] = [text('Name', 'Tour'), count('Tickets', 'Tickets'), count('Pax', 'Total Pax')];

export function ticketState(ARow: EntityRow): string {
  if (num(ARow, 'Status') === C_STATUS_CANCELLED) return 'Cancelled';
  if (num(ARow, 'IsSettled') === 1) return 'Settled';
  return num(ARow, 'IsDayLocked') === 1 ? 'Locked' : '';
}

export const amountText = (AAmount: number, ALanguage: string): string =>
  AAmount.toLocaleString(ALanguage.toLowerCase(), { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export function ticketCell(ARow: EntityRow, AColumn: PaneColumn, ALanguage: string): string {
  if (AColumn.field === 'State') return ticketState(ARow);
  if (AColumn.field === 'IsNoShow') return num(ARow, 'IsNoShow') === 1 ? 'No Show' : '';
  if (AColumn.field === 'Amount') return cellText(ARow, 'Amount') === '' ? '' : amountText(num(ARow, 'Amount'), ALanguage);
  return displayText(ARow, AColumn);
}

export interface TourTotal extends EntityRow {
  ID: number;
  Name: string;
  Tickets: number;
  Pax: number;
}

/** Turların bilet ve yolcu sayıları; ilk satır (ID -1) hepsidir. Yolcu satırlarında bilet bir kez sayılır. */
export function tourTotals(ARows: EntityRow[], AIsPax: boolean): TourTotal[] {
  const LAll: TourTotal = { ID: -1, Name: 'Total', Tickets: 0, Pax: 0 };
  const LTours = new Map<number, TourTotal>();
  const LSeen = new Set<number>();
  for (const R of ARows) {
    const LId = num(R, 'ExcursionID');
    const LTour = LTours.get(LId) ?? { ID: LId, Name: cellText(R, 'ExcursionName'), Tickets: 0, Pax: 0 };
    LTours.set(LId, LTour);
    const LIsNew = !LSeen.has(num(R, 'TicketSaleID'));
    LSeen.add(num(R, 'TicketSaleID'));
    for (const T of [LAll, LTour]) {
      T.Tickets += LIsNew ? 1 : 0;
      T.Pax += AIsPax ? 1 : num(R, 'TotalPax');
    }
  }
  return [LAll, ...LTours.values()];
}

/** "Tickets: 12 | 24 + 3 + 1 | 1.234,00 EUR": iptaller toplanmaz (iptal sekmesi dışında). */
export function totalsText(ARows: EntityRow[], ATab: TicketTab, ALanguage: string): string {
  if (isPaxTab(ATab)) return `Passengers: ${ARows.length}`;
  const LRows = ARows.filter((R) => ATab === 'cancelled' || num(R, 'Status') === C_STATUS_ACTIVE);
  const LSum = (AField: string) => LRows.reduce((S, R) => S + num(R, AField), 0);
  const LAmounts = new Map<string, number>();
  for (const R of LRows) LAmounts.set(cellText(R, 'CurrencyCode'), (LAmounts.get(cellText(R, 'CurrencyCode')) ?? 0) + num(R, 'Amount'));
  const LTexts = [...LAmounts].filter(([, A]) => A !== 0).map(([C, A]) => `${amountText(A, ALanguage)} ${C}`.trim());
  return [`Tickets: ${LRows.length}`, `${LSum('Adult')} + ${LSum('Child')} + ${LSum('Infant')}`, ...LTexts].join(' | ');
}

/** Hesaplaşmış bilet ve kilitli günün bileti değiştirilmez (sunucu da denetler). */
export function ticketActions(ARow: EntityRow | undefined): { canEdit: boolean; canActivate: boolean; canFree: boolean } {
  const LOpen = ARow !== undefined && num(ARow, 'IsSettled') === 0 && num(ARow, 'IsDayLocked') === 0;
  const LActive = LOpen && num(ARow, 'Status') === C_STATUS_ACTIVE;
  return { canEdit: LActive, canActivate: LOpen && !LActive, canFree: LOpen };
}

// ---------------------------------------------------------------- bilet, yolcu, gelmeyen, iptal

const C_COPIED = ['GuideID', 'HotelID', 'OperatorID', 'ClientName', 'Voucher', 'RoomNumber', 'Adult', 'Child', 'Infant', 'PaymentID', 'Provision'];

/** Bilet panelinin ilk değerleri: kaydın kendisi, aynı misafirlere yeni bilet ya da boş bilet. */
export function ticketValues(ARow: EntityRow | undefined, AIsNew: boolean, AToday: string, ATomorrow: string): FormValues {
  const LCopied = Object.fromEntries(C_COPIED.map((F) => [F, ARow ? cellText(ARow, F) : '']));
  if (ARow && !AIsNew) {
    const LManual = cellText(ARow, 'SellingID') === C_SELLING_MANUAL;
    const LOwn = ['TicketID', 'ExcursionID', 'PickupTime', 'SoldDate', 'TourDate', 'SellingID', 'Notes'];
    return {
      ...LCopied,
      ...Object.fromEntries(LOwn.map((F) => [F, cellText(ARow, F).slice(0, F.endsWith('Date') ? 10 : undefined)])),
      SellingAmount: LManual ? cellText(ARow, 'Amount') : '',
      CurrencyID: LManual ? cellText(ARow, 'CurrencyID') : '',
    };
  }
  const LNew = { SoldDate: AToday, TourDate: ATomorrow, SellingID: C_SELLING_NORMAL };
  return ARow ? { ...LCopied, ...LNew } : { ...LCopied, ...LNew, PaymentID: C_PAYMENT_CASH, Adult: '2', Child: '0', Infant: '0' };
}

export interface TicketLists {
  tickets: Option[];
  hotels: Option[];
  rooms: Option[] | null;
}

export function ticketFields(AChoices: EntityRow[], ALists: TicketLists, AValues: FormValues): FormField[] {
  const LGuideHotels = new Set(ALists.hotels.map((H) => H.id));
  const LHotels = [...ALists.hotels, ...choicesOf(AChoices, 'Hotel').filter((H) => !LGuideHotels.has(H.id))];
  const LManual = AValues.SellingID === C_SELLING_MANUAL;
  return [
    { field: 'GuideID', title: 'Guide', kind: 'choice', options: choicesOf(AChoices, 'Guide'), required: true },
    { field: 'TicketID', title: 'Ticket No', kind: 'choice', options: ALists.tickets, required: true },
    { field: 'SoldDate', title: 'Sales Date', kind: 'date', required: true },
    { field: 'TourDate', title: 'Tour Date', kind: 'date', required: true },
    { field: 'ExcursionID', title: 'Tour', kind: 'choice', options: choicesOf(AChoices, 'Tour'), required: true },
    { field: 'HotelID', title: 'Hotel', kind: 'choice', options: LHotels, required: true },
    ...(ALists.rooms ? [{ field: 'BookingRoomID', title: 'Guests in House', kind: 'choice', options: ALists.rooms } as FormField] : []),
    { field: 'ClientName', title: 'Client Name', kind: 'text', maxLength: 180 },
    { field: 'OperatorID', title: 'Operator', kind: 'choice', options: choicesOf(AChoices, 'Operator'), required: true },
    { field: 'Voucher', title: 'Voucher', kind: 'text', maxLength: 40 },
    { field: 'RoomNumber', title: 'Room Nr', kind: 'text', maxLength: 12 },
    { field: 'PickupTime', title: 'Pick up time', kind: 'clock', maxLength: 5 },
    { field: 'Adult', title: 'Adult', kind: 'integer' },
    { field: 'Child', title: 'Child', kind: 'integer' },
    { field: 'Infant', title: 'Infant', kind: 'integer' },
    { field: 'SellingID', title: 'Selling Type', kind: 'choice', options: choicesOf(AChoices, 'Selling'), required: true },
    // Tutar ve döviz yalnızca elle fiyatlı satışta yazılır; ötekilerde fiyatı sunucu bulur.
    ...(LManual
      ? [
          { field: 'SellingAmount', title: 'Price', kind: 'number', required: true } as FormField,
          { field: 'CurrencyID', title: 'Currency', kind: 'choice', options: choicesOf(AChoices, 'Currency'), required: true } as FormField,
        ]
      : []),
    { field: 'PaymentID', title: 'Type of Payment', kind: 'choice', options: choicesOf(AChoices, 'Payment'), required: true },
    { field: 'Provision', title: 'Provision number', kind: 'text', maxLength: 20 },
    { field: 'Notes', title: 'Notes', kind: 'text', maxLength: 1000 },
  ];
}

/** View 5 isteği; tur ya da otel seçilmemişse null. */
export function priceRequest(AValues: FormValues): ListRequest | null {
  if (!Number(AValues.ExcursionID) || !Number(AValues.HotelID)) return null;
  const LNumber = (AField: string) => Number(AValues[AField]) || 0;
  return {
    View: C_VIEW_PRICE,
    ExcursionID: LNumber('ExcursionID'),
    HotelID: LNumber('HotelID'),
    OperatorID: LNumber('OperatorID'),
    SellingID: LNumber('SellingID'),
    Adult: LNumber('Adult'),
    Child: LNumber('Child'),
    ...(AValues.SoldDate ? { DateFrom: AValues.SoldDate } : {}),
    ...(AValues.TourDate ? { DateTo: AValues.TourDate } : {}),
  };
}

/** Oteldeki misafirler: her oda bir kez, ilk misafirinin adıyla. */
export function roomRows(AGuests: EntityRow[]): EntityRow[] {
  const LSeen = new Set<number>();
  return AGuests.filter((G) => !LSeen.has(num(G, 'BookingRoomID')) && LSeen.add(num(G, 'BookingRoomID')));
}

export function roomName(ARoom: EntityRow): string {
  const LDate = (AField: string) => displayText(ARoom, date(AField, ''));
  const LPax = `${num(ARoom, 'Adult')}+${num(ARoom, 'Child')}+${num(ARoom, 'Infant')}`;
  return `${cellText(ARoom, 'FullName')} | ${cellText(ARoom, 'OperatorCode')} | ${cellText(ARoom, 'Voucher')} | ${LPax} | ${LDate('ArrivalDate')} - ${LDate('DepartureDate')}`;
}

export function paxFields(AChoices: EntityRow[]): FormField[] {
  return [
    { field: 'FullName', title: 'Client Name', kind: 'text', maxLength: 180 },
    { field: 'TitleID', title: 'Title', kind: 'choice', options: choicesOf(AChoices, 'Title'), required: true },
    { field: 'BirthDate', title: 'Birth Date', kind: 'date' },
    { field: 'Age', title: 'Age', kind: 'integer' },
    { field: 'LanguageID', title: 'Language', kind: 'choice', options: [C_NONE, ...choicesOf(AChoices, 'Language')] },
    { field: 'NationalityID', title: 'Nationality', kind: 'choice', options: [C_NONE, ...choicesOf(AChoices, 'Nationality')] },
    { field: 'Voucher', title: 'Voucher', kind: 'text', maxLength: 40 },
    { field: 'Phone', title: 'Phone', kind: 'text', maxLength: 24 },
    { field: 'Email', title: 'E-Mail', kind: 'text', maxLength: 80 },
  ];
}

export const C_NO_SHOW_FIELDS: FormField[] = [
  { field: 'IsNoShow', title: 'Status', kind: 'choice', options: [{ id: '1', name: 'No Show' }, { id: '0', name: 'Checked In' }], required: true },
  { field: 'AllPaxes', title: 'Passengers', kind: 'choice', options: [{ id: '0', name: 'Passenger' }, { id: '1', name: 'Whole Ticket' }], required: true },
  { field: 'NoShowNote', title: 'Note', kind: 'text', maxLength: 180 },
];
export const C_CANCEL_FIELDS: FormField[] = [{ field: 'CancelNote', title: 'Cancellation Reason', kind: 'text', maxLength: 400, required: true }];

// ---------------------------------------------------------------- bilet koçanları

export const C_GUIDES = 0;
export const C_BOOKLETS = 1;
export const C_BOOKLET_TICKETS = 2;
export const C_VIEW_GUIDES = 2;

export const C_BOOKLET_FIELDS: FormField[] = [
  { field: 'Serial', title: 'Serial', kind: 'text', maxLength: 5, required: true },
  { field: 'FirstNo', title: 'First No', kind: 'integer', required: true },
  { field: 'LastNo', title: 'Last No', kind: 'integer', required: true },
  { field: 'IssuedOn', title: 'Issue Date', kind: 'date' },
  { field: 'Notes', title: 'Notes', kind: 'text', maxLength: 300 },
];

/** Yeni koçanda rehberin serisi ve son numaradan sonrası önerilir. */
export function newBooklet(AGuide: EntityRow | undefined, AToday: string): FormValues {
  const LNext = num(AGuide, 'NextNo');
  return { Serial: AGuide ? cellText(AGuide, 'Serial') : '', FirstNo: String(LNext), LastNo: String(LNext + C_BOOKLET_SIZE - 1), IssuedOn: AToday, Notes: '' };
}

/** Rehberler > koçanlar > koçanın biletleri. Sayılar hücrede değiştirilmediği için metin sütunudur. */
export function bookletsConfig(): CascadeConfig {
  const LCounts = [text('Free', 'Unused'), text('Sold', 'Used'), text('Cancelled', 'Cancelled')];
  const LPane = { entity: C_ENTITY_BOOKLETS };
  return {
    panes: [
      { ...LPane, title: 'Guide', idField: 'GuideID', keyField: 'GuideID', parent: -1, columns: [text('GuideName', 'Guide'), text('Free', 'Unused')] },
      {
        ...LPane,
        title: 'Ticket Booklets',
        idField: 'BookletID',
        keyField: 'BookletID',
        columns: [text('Serial', 'Serial'), text('FirstNo', 'First No'), text('LastNo', 'Last No'), date('IssuedOn', 'Issue Date'), ...LCounts, text('Notes', 'Notes')],
        canDelete: true,
        // Rehberin boş bilet sayısı da değişir.
        refreshAfterDelete: true,
      },
      {
        ...LPane,
        title: 'Tickets',
        idField: 'TicketID',
        keyField: 'TicketID',
        columns: [
          text('TicketCode', 'Ticket No'),
          { ...text('Status', 'Status'), texts: { 0: 'Unused', 1: 'Used', 3: 'Cancelled' } },
          text('ExcursionName', 'Tour'), date('SoldDate', 'Sales Date'), date('TourDate', 'Tour Date'), text('HotelName', 'Hotel'),
          text('OperatorCode', 'Operator'), text('PaymentName', 'Type of Payment'), text('Amount', 'Amount'), text('CurrencyCode', 'Currency'),
        ],
      },
    ],
    layout: [[C_GUIDES], [C_BOOKLETS], [C_BOOKLET_TICKETS]],
    columnShares: [20, 40, 40],
    listBody(APane, ASelection, ALanguage): ListRequest | null {
      if (APane === C_GUIDES) return { Language: ALanguage, View: C_VIEW_GUIDES };
      const LField = APane === C_BOOKLETS ? 'GuideID' : 'BookletID';
      const LId = num(ASelection[APane - 1], LField);
      return LId > 0 ? { Language: ALanguage, View: APane === C_BOOKLETS ? 0 : 1, [LField]: LId } : null;
    },
    picker: () => null,
    addBody: () => ({}),
  };
}
