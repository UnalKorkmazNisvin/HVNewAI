import type { EntityRow, ListRequest } from '../../api/entities';
import { cellText, displayText, num, type PaneColumn } from './cascade';
import { choicesOf, type FormField, type FormValues, type Option } from './ticketSales';

/** Tur transfer planı (masaüstü TfrmTransferPlans; Sql 154): 10319 Transferler. */
export const C_ENTITY_TASKS = 'transfertasks';
export const C_ENTITY_PLANS = 'ticketplans';
export const C_ENTITY_LOCKS = 'tourdaylocks';
export const C_VIEW_TASK_CHOICES = 1;
const C_VIEW_HOTELS = 1;
/** Turlar listesinin ilk satırı: günün bütün turları. */
export const C_ALL_TOURS = -1;
const C_TYPE_DAILY = '15804';
/** Plansız biletlerin ilk açılıştaki aralığı (gün). */
export const C_UNPLANNED_DAYS = 7;
export const C_PLANS_CLOSED = 'Tour transfers are still planned in the old system. This screen is view only.';

export type PlanTab = 'hotels' | 'tasks' | 'unplanned';
export const C_PLAN_TABS: { key: PlanTab; title: string }[] = [
  { key: 'hotels', title: 'Hotels' },
  { key: 'tasks', title: 'Tasks' },
  { key: 'unplanned', title: 'Unplanned' },
];

// ---------------------------------------------------------------- günün verisi

/** Günün listeleri bir kez okunur; tur ve sekme değişince yeniden okunmaz. */
export interface PlanDay {
  tours: EntityRow[];
  hotels: EntityRow[];
  tasks: EntityRow[];
  tickets: EntityRow[];
  unplanned: EntityRow[];
}
export const C_EMPTY_DAY: PlanDay = { tours: [], hotels: [], tasks: [], tickets: [], unplanned: [] };

export function dayRequests(ADay: string, ADateTo: string, ALanguage: string): { key: keyof PlanDay; entity: string; body: ListRequest }[] {
  const Language = ALanguage;
  // ISO tarihler metin olarak karşılaştırılır: bitiş, günden önce olamaz.
  const LDateTo = ADateTo < ADay ? ADay : ADateTo;
  return [
    { key: 'tours', entity: C_ENTITY_LOCKS, body: { Language, TourDate: ADay } },
    { key: 'hotels', entity: C_ENTITY_PLANS, body: { Language, View: C_VIEW_HOTELS, DateFrom: ADay } },
    { key: 'tasks', entity: C_ENTITY_TASKS, body: { Language, TourDate: ADay } },
    { key: 'tickets', entity: C_ENTITY_PLANS, body: { Language, DateFrom: ADay } },
    { key: 'unplanned', entity: C_ENTITY_PLANS, body: { Language, DateFrom: ADay, DateTo: LDateTo, Unplanned: 1 } },
  ];
}

export const idFieldOf = (ATab: PlanTab): string => (ATab === 'tasks' ? 'TransferTaskID' : 'TicketSaleID');

/** Sekmenin satırları; plansız biletler tarih aralığınındır, tur seçimine bakmaz. */
export function tabRows(ADay: PlanDay, ATab: PlanTab, ATourId: number): EntityRow[] {
  const LRows = ADay[ATab];
  return ATab === 'unplanned' || ATourId === C_ALL_TOURS ? LRows : LRows.filter((R) => num(R, 'ExcursionID') === ATourId);
}

/** Seçili otelin ya da görevin biletleri (görevde toplanan ya da dağıtılan). */
export function rowTickets(ADay: PlanDay, ATab: PlanTab, ARow: EntityRow | undefined): EntityRow[] {
  if (!ARow || ATab === 'unplanned') return [];
  if (ATab === 'tasks') {
    const LId = num(ARow, 'TransferTaskID');
    return ADay.tickets.filter((T) => num(T, 'PickupTaskID') === LId || num(T, 'DropTaskID') === LId);
  }
  const LIds = new Set(cellText(ARow, 'TicketSaleIDs').split(','));
  return ADay.tickets.filter((T) => LIds.has(cellText(T, 'TicketSaleID')));
}

/** İlk satır günün toplamıdır. */
export function tourRows(ATours: EntityRow[]): EntityRow[] {
  const LSum = (AField: string) => ATours.reduce((S, R) => S + num(R, AField), 0);
  return [{ ExcursionID: C_ALL_TOURS, ExcursionName: 'Total', TotalPax: LSum('TotalPax'), Unplanned: LSum('Unplanned') }, ...ATours];
}

/** "Hotels: 3 | 9 + 3 + 0". Toplama ve dağıtma aynı yolcuyu taşır: görevlerin yolcusu toplanmaz. */
export function planTotals(ARows: EntityRow[], ATab: PlanTab): string {
  const LTitle = C_PLAN_TABS.find((T) => T.key === ATab)?.title ?? '';
  const LSum = (AField: string) => ARows.reduce((S, R) => S + num(R, AField), 0);
  return ATab === 'tasks' ? `${LTitle}: ${ARows.length}` : `${LTitle}: ${ARows.length} | ${LSum('Adult')} + ${LSum('Child')} + ${LSum('Infant')}`;
}

// ---------------------------------------------------------------- tablolar

const text = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'text' });
const date = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'date' });
const count = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'integer' });
const C_TOUR = text('ExcursionName', 'Tour');
const C_PAX: PaneColumn[] = [count('Adult', 'Adult'), count('Child', 'Child'), count('Infant', 'Infant'), count('TotalPax', 'Total Pax')];
const C_CODES: PaneColumn[] = [
  text('PickupTime', 'Pick up time'), text('PlanTime', 'Time'), text('PickupCode', 'Collection'), text('DropCode', 'Distribution'),
];

export const C_DAY_COLUMNS: PaneColumn[] = [C_TOUR, count('TotalPax', 'Total Pax'), count('Unplanned', 'Unplanned'), text('IsLocked', 'Lock Status')];
export const C_PLAN_TICKET_COLUMNS: PaneColumn[] = [
  text('TicketCode', 'Ticket No'), text('ClientName', 'Client Name'), text('HotelName', 'Hotel'), text('RoomNumber', 'Room Nr'), ...C_PAX, ...C_CODES,
  text('OperatorCode', 'Operator'), text('Voucher', 'Voucher'), text('Notes', 'Notes'),
];
export const C_PLAN_COLUMNS: Record<PlanTab, PaneColumn[]> = {
  hotels: [text('HotelName', 'Hotel'), text('RegionName', 'Region'), text('SubRegionName', 'Sub Region'), ...C_CODES, ...C_PAX, count('Tickets', 'Tickets'), C_TOUR],
  tasks: [
    count('TaskNo', 'Task No'), text('PlanCode', 'Plan No'), text('TypeName', 'Type of Job'), C_TOUR, text('StartTime', 'Start Time'),
    text('EndTime', 'End Time'), ...C_PAX, count('FreeSeats', 'Free Seats'), text('VehicleTypeName', 'Vehicle Type'), text('VehicleCode', 'Vehicle'),
    text('Plate', 'Plate'), text('CarrierName', 'Transfer Company'), text('GuideName', 'Tour Guide'), text('TransferistName', 'Transferist'),
    text('DriverName', 'Driver'), text('State', 'Status'), text('HotelName', 'Hotel'), text('RegionName', 'Region'), count('MainTaskNo', 'Main Job'),
    text('TransferNotes', 'Transfer Notes'), text('InternalNotes', 'Internal Notes'),
  ],
  unplanned: [date('TourDate', 'Tour Date'), C_TOUR, ...C_PLAN_TICKET_COLUMNS, text('RegionName', 'Region'), date('SoldDate', 'Sales Date')],
};

export function planCell(ARow: EntityRow, AColumn: PaneColumn): string {
  switch (AColumn.field) {
    case 'IsLocked':
      return num(ARow, 'IsLocked') === 1 ? 'Locked' : '';
    case 'State':
      return num(ARow, 'IsFinished') === 1 ? 'Finished' : num(ARow, 'IsApproved') === 1 ? 'Approved' : '';
    // Araç tipi seçilmemişse boş koltuk bilinmez.
    case 'FreeSeats':
      return num(ARow, 'Seats') === 0 ? '' : cellText(ARow, 'FreeSeats');
    // Plansız bilet sayısı yalnızca varsa görünür.
    case 'Unplanned':
      return num(ARow, 'Unplanned') === 0 ? '' : cellText(ARow, 'Unplanned');
    default:
      return displayText(ARow, AColumn);
  }
}

/** Koltuğu yetmeyen görev kırmızı, onaylı ya da bitmiş görev soluk. */
export function taskClass(ARow: EntityRow): string {
  if (num(ARow, 'FreeSeats') < 0) return 'row-critical';
  return isTaskClosed(ARow) ? 'row-muted' : '';
}

export const isTaskClosed = (ARow: EntityRow): boolean => num(ARow, 'IsApproved') === 1 || num(ARow, 'IsFinished') === 1;
export const isPlanned = (ARow: EntityRow | undefined): boolean => ARow !== undefined && cellText(ARow, 'PickupCode') + cellText(ARow, 'DropCode') !== '';

// ---------------------------------------------------------------- kayıt

const C_NONE: Option = { id: '0', name: '-' };

/** Plansız bilette tek kod yazmak yeter: araç hem toplar hem dağıtır. */
export const C_PLAN_FIELDS: FormField[] = [
  { field: 'PickupCode', title: 'Collection', kind: 'text', maxLength: 6 },
  { field: 'DropCode', title: 'Distribution', kind: 'text', maxLength: 6 },
  { field: 'PlanTime', title: 'Pick up time', kind: 'clock', maxLength: 5 },
];

/** Otelde plan, satırdaki bütün biletlere verilir. */
export const planExtra = (ARow: EntityRow): EntityRow => ({ OtherSales: cellText(ARow, 'TicketSaleIDs') });
export const clearPlanBody = (ARow: EntityRow): EntityRow => ({ PickupCode: '', DropCode: '', ...planExtra(ARow) });

export const lockBody = (ATour: EntityRow): EntityRow => ({
  ExcursionID: num(ATour, 'ExcursionID'),
  TourDate: cellText(ATour, 'TourDate').slice(0, 10),
  IsLocked: 1 - num(ATour, 'IsLocked'),
});

/** Görevin alanları; türü, turu ve plan numarası yalnızca yeni görevde verilir. */
export function taskFields(AChoices: EntityRow[], AIsNew: boolean): FormField[] {
  const LChoice = (AField: string, ATitle: string, AKind: string): FormField => ({
    field: AField, title: ATitle, kind: 'choice', options: [C_NONE, ...choicesOf(AChoices, AKind)],
  });
  const LKey: FormField[] = [
    { field: 'TypeID', title: 'Type of Job', kind: 'choice', required: true, options: choicesOf(AChoices, 'Type') },
    { field: 'ExcursionID', title: 'Tour', kind: 'choice', required: true, options: choicesOf(AChoices, 'Tour') },
    { field: 'PlanCode', title: 'Plan No', kind: 'text', required: true, maxLength: 6 },
  ];
  return [
    ...(AIsNew ? LKey : []),
    { field: 'StartTime', title: 'Start Time', kind: 'clock', maxLength: 5 },
    { field: 'EndTime', title: 'End Time', kind: 'clock', maxLength: 5 },
    LChoice('VehicleID', 'Vehicle', 'Vehicle'),
    LChoice('VehicleTypeID', 'Vehicle Type', 'VehicleType'),
    LChoice('CarrierID', 'Transfer Company', 'Carrier'),
    { field: 'Plate', title: 'Plate', kind: 'text', maxLength: 16 },
    LChoice('DriverID', 'Driver', 'Driver'),
    LChoice('GuideID', 'Tour Guide', 'Guide'),
    LChoice('TransferistID', 'Transferist', 'Transferist'),
    { field: 'MeetingPoint', title: 'Meeting Point', kind: 'text', maxLength: 80 },
    { field: 'ReturnPoint', title: 'Return Point', kind: 'text', maxLength: 80 },
    { field: 'TransferNotes', title: 'Transfer Notes', kind: 'text', maxLength: 540 },
    { field: 'InternalNotes', title: 'Internal Notes', kind: 'text', maxLength: 180 },
  ];
}

/** Panelin ilk değerleri: görevin kendisi ya da seçili turun yeni görevi. */
export function taskValues(AFields: FormField[], ARow: EntityRow | undefined, ATourId: number): FormValues {
  const LEmpty = Object.fromEntries(AFields.map((F) => [F.field, F.options?.some((O) => O.id === '0') ? '0' : '']));
  if (!ARow) return { ...LEmpty, TypeID: C_TYPE_DAILY, ExcursionID: ATourId > 0 ? String(ATourId) : '' };
  return Object.fromEntries(AFields.map((F) => [F.field, cellText(ARow, F.field) || LEmpty[F.field]]));
}
