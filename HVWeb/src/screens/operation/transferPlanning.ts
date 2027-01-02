import type { EntityRow, ListRequest } from '../../api/entities';
import { cellText, displayText, num, type PaneColumn } from '../routes/cascade';
import { choicesOf, type FormField, type Option } from '../routes/ticketSales';
import { isTaskClosed, taskFields as tourTaskFields } from '../routes/transferPlans';
import { unplannedText } from './transferMonitor';

/** Transfer planlama (masaüstü TfrmTransferPlanning; Sql 159): 12247 Transfer Planlama, 12249 İkili Planlama, 12252 Ara Transferler. */
export const C_ENTITY_PLANS = 'operationplans';
export const C_ENTITY_PLAN_TASKS = 'operationplantasks';
export const C_VIEW_LINES = 0;
export const C_VIEW_CHOICES = 1;
export const C_VIEW_GUESTS = 2;
export const C_VIEW_TASKS = 3;
export const C_TYPE_MATRIX = 1;
export const C_TYPE_DUAL = 2;
export const C_TYPE_SUB = 3;
export const C_ARRIVAL = 1;
export const C_DEPARTURE = 2;
export const C_SUB = 3;
export const C_PLANNING_CLOSED = 'Transfers are still planned in the old system. This screen is view only.';
/** Sunucunun sıradaki kodu bulması için gönderilen kod. */
const C_AUTO = '0';

export type PlanTab = 'arrivals' | 'departures' | 'pair' | 'sub' | 'tasks';
const C_TAB_TITLES: Record<PlanTab, string> = { arrivals: 'Arrivals', departures: 'Departures', pair: 'Plan', sub: 'Plan', tasks: 'Tasks' };

export function planTabs(AType: number): { key: PlanTab; title: string }[] {
  const LKeys: PlanTab[] = AType === C_TYPE_DUAL ? ['pair', 'tasks'] : AType === C_TYPE_SUB ? ['sub', 'tasks'] : ['arrivals', 'departures', 'tasks'];
  return LKeys.map((key) => ({ key, title: C_TAB_TITLES[key] }));
}

export const directionOf = (ATab: PlanTab): number => (ATab === 'departures' ? C_DEPARTURE : ATab === 'sub' ? C_SUB : C_ARRIVAL);

// ---------------------------------------------------------------- süzgeç

export interface PlanFilter {
  airportId: string;
  region: string;
  operatorId: string;
  unplanned: boolean;
}
export const C_NO_FILTER: PlanFilter = { airportId: '0', region: '', operatorId: '0', unplanned: false };

/** Plan kararı ekrandaki günün satırlarından verilir; süzgeç sunucuya sorulmaz. */
export function filterLines(ALines: EntityRow[], AFilter: PlanFilter): EntityRow[] {
  return ALines.filter(
    (L) =>
      (AFilter.airportId === '0' || cellText(L, 'AirportID') === AFilter.airportId) &&
      (AFilter.region === '' || cellText(L, 'RegionName') === AFilter.region) &&
      (AFilter.operatorId === '0' || cellText(L, 'OperatorID') === AFilter.operatorId) &&
      (!AFilter.unplanned || num(L, 'TransferTaskID') === 0),
  );
}

const byName = (A: Option, B: Option) => A.name.localeCompare(B.name);

/** Günün satırlarında geçen değerler: o gün olmayan bölge ve operatör seçilemez. */
export function lineOptions(ALines: EntityRow[], AIdField: string, ANameField: string): Option[] {
  const LFound = new Map<string, string>();
  for (const L of ALines) if (cellText(L, ANameField) !== '') LFound.set(cellText(L, AIdField), cellText(L, ANameField));
  return [...LFound].map(([id, name]) => ({ id, name })).sort(byName);
}

// ---------------------------------------------------------------- otel x uçak tablosu

export interface MatrixFlight {
  key: string;
  title: string;
  time: string;
  pax: number;
}
export interface MatrixHotel {
  key: string;
  name: string;
  region: string;
  className: string;
  pax: number;
}
export interface MatrixCell {
  key: string;
  lines: EntityRow[];
  pax: number;
  /** Görevsiz yolcular; kimse kalmamışsa boş. */
  unplanned: string;
  codes: string;
  closed: boolean;
}
export interface Matrix {
  flights: MatrixFlight[];
  hotels: MatrixHotel[];
  cells: Map<string, MatrixCell>;
}

const hotelKey = (ALine: EntityRow): string => `${num(ALine, 'HotelID')}/${num(ALine, 'ClassID')}`;
export const cellKey = (AHotelKey: string, AFlightKey: string): string => `${AHotelKey}#${AFlightKey}`;

function openText(ALines: EntityRow[]): string {
  const LLines = ALines.filter((L) => num(L, 'TransferTaskID') === 0);
  const LSum = (AField: string) => LLines.reduce((S, L) => S + num(L, AField), 0);
  return unplannedText(LSum('TotalPax'), LSum('Infant'));
}

/** Satır otel ve transfer sınıfı, sütun uçaktır. Sıra sunucunundur: uçaklar saate, oteller bölgeye göre. */
export function buildMatrix(ALines: EntityRow[]): Matrix {
  const LFlights = new Map<string, MatrixFlight>();
  const LHotels = new Map<string, MatrixHotel>();
  const LCells = new Map<string, MatrixCell>();
  for (const L of ALines) {
    const LPax = num(L, 'TotalPax');
    const LFlightKey = cellText(L, 'FlightKey');
    const LHotelKey = hotelKey(L);
    const LKey = cellKey(LHotelKey, LFlightKey);
    const LFlight = LFlights.get(LFlightKey) ?? { key: LFlightKey, title: `${cellText(L, 'FlightCode')} ${cellText(L, 'Port')}`.trim(), time: cellText(L, 'FlightTime'), pax: 0 };
    const LHotel = LHotels.get(LHotelKey) ?? {
      key: LHotelKey, name: cellText(L, 'HotelName'), region: `${cellText(L, 'RegionName')} / ${cellText(L, 'SubRegionName')}`, className: cellText(L, 'ClassName'), pax: 0,
    };
    const LCell = LCells.get(LKey) ?? { key: LKey, lines: [], pax: 0, unplanned: '', codes: '', closed: false };
    LFlight.pax += LPax;
    LHotel.pax += LPax;
    LCell.pax += LPax;
    LCell.lines.push(L);
    LCell.unplanned = openText(LCell.lines);
    LCell.closed ||= isTaskClosed(L);
    LCell.codes = [...new Set(LCell.lines.map((X) => cellText(X, 'PlanCode')).filter(Boolean))].join(', ');
    LFlights.set(LFlightKey, LFlight);
    LHotels.set(LHotelKey, LHotel);
    LCells.set(LKey, LCell);
  }
  const LHotelRows = [...LHotels.values()].sort((A, B) => A.region.localeCompare(B.region) || A.name.localeCompare(B.name) || A.className.localeCompare(B.className));
  return { flights: [...LFlights.values()], hotels: LHotelRows, cells: LCells };
}

/** Başlığa tıklanınca satırın ya da sütunun dolu hücreleri birlikte seçilir; hepsi seçiliyse bırakılır. */
export function toggleKeys(ASelected: ReadonlySet<string>, AKeys: string[]): Set<string> {
  const LNext = new Set(ASelected);
  const LAll = AKeys.every((K) => LNext.has(K));
  for (const K of AKeys) {
    if (LAll) LNext.delete(K);
    else LNext.add(K);
  }
  return LNext;
}

// ---------------------------------------------------------------- seçim ve yolcular

export const lineKey = (ALine: EntityRow): string => cellText(ALine, 'RowKeys');
export const keysOf = (ALines: EntityRow[]): string[] => ALines.flatMap((L) => cellText(L, 'RowKeys').split(',').filter(Boolean));

/** Seçim tek uçak ya da tek otelse yalnızca onun yolcuları okunur; fazlası ekranda RowKeys ile ayıklanır. */
export function guestsRequest(AType: number, ADay: string, ALines: EntityRow[], ALanguage: string): ListRequest {
  const one = (AField: string) => (new Set(ALines.map((L) => cellText(L, AField))).size === 1 ? ALines[0][AField] : undefined);
  return {
    Language: ALanguage, Type: AType, View: C_VIEW_GUESTS, PlanDate: ADay, Direction: num(ALines[0], 'Direction'),
    FlightKey: String(one('FlightKey') ?? ''), HotelID: Number(one('HotelID') ?? 0),
  };
}

export const taskGuestsRequest = (AType: number, ADay: string, ATaskId: number, ALanguage: string): ListRequest => ({
  Language: ALanguage, Type: AType, View: C_VIEW_GUESTS, PlanDate: ADay, TransferTaskID: ATaskId,
});

export const dayRequest = (AType: number, AView: number, ADay: string, ALanguage: string): ListRequest => ({ Language: ALanguage, Type: AType, View: AView, PlanDate: ADay });

// ---------------------------------------------------------------- kayıt

export const planDayId = (ADay: string): number => Number(ADay.replaceAll('-', ''));

export interface PlanEntry {
  code: string;
  time: string;
  routeId: string;
}

/** Kod yazılmamışsa: planlı yolculara yalnızca saat verilir, plansız varsa ya da saat de boşsa sıradaki kod istenir. */
export function planBody(AType: number, ALines: EntityRow[], AEntry: PlanEntry, ASkipLimits: boolean): EntityRow {
  const LCode = AEntry.code.trim();
  const LTime = AEntry.time.trim();
  const LTimeOnly = LCode === '' && LTime !== '' && ALines.every((L) => num(L, 'TransferTaskID') > 0);
  return {
    Type: AType,
    RowKeys: keysOf(ALines).join(','),
    ...(LTimeOnly ? {} : { PlanCode: LCode || C_AUTO, RouteID: Number(AEntry.routeId) || 0 }),
    ...(LTime ? { PlanTime: LTime } : {}),
    ...(ASkipLimits ? { SkipLimits: 1 } : {}),
  };
}

export const clearBody = (AType: number, ALines: EntityRow[]): EntityRow => ({ Type: AType, RowKeys: keysOf(ALines).join(','), PlanCode: '' });

/** Görevin alanları tur transferindekiyle aynıdır; görev planla açıldığı için yeni görev yoktur. */
export const planTaskFields = (AChoices: EntityRow[]): FormField[] => tourTaskFields(AChoices, false);

export const routesOf = (AChoices: EntityRow[], AAirportId: string): Option[] =>
  choicesOf(AAirportId === '0' ? AChoices : AChoices.filter((C) => C.Kind !== 'Route' || cellText(C, 'ParentID') === AAirportId), 'Route');

// ---------------------------------------------------------------- tablolar

const text = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'text' });
const count = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'integer' });
const C_PAX: PaneColumn[] = [count('Adult', 'Adult'), count('Child', 'Child'), count('Infant', 'Infant'), count('TotalPax', 'Total Pax')];
const C_FLIGHT: PaneColumn[] = [text('FlightTime', 'Time'), text('FlightCode', 'Flight'), text('Port', 'Airport')];
const C_PLAN: PaneColumn[] = [text('PlanCode', 'Plan No'), text('PlanTime', 'Pick up time')];
const C_TARGET = text('TargetHotelName', 'Target Hotel');

export function lineColumns(AType: number): PaneColumn[] {
  const LSub = AType === C_TYPE_SUB;
  return [
    ...(LSub ? [] : C_FLIGHT), text('HotelName', 'Hotel'), ...(LSub ? [C_TARGET] : []), text('RegionName', 'Region'), text('SubRegionName', 'Sub Region'),
    ...C_PLAN, ...C_PAX, text('OperatorCode', 'Operator'), text('ClassName', 'Transfer Class'), text('VehicleTypeName', 'Vehicle Type'), text('State', 'Status'),
  ];
}

export function guestColumns(AType: number): PaneColumn[] {
  const LSub = AType === C_TYPE_SUB;
  return [
    text('GuestName', 'Guest Name'), text('Voucher', 'Voucher'), ...(LSub ? [] : C_FLIGHT), text('HotelName', 'Hotel'), ...(LSub ? [C_TARGET] : []),
    ...C_PLAN, ...C_PAX, text('OperatorCode', 'Operator'), text('ClassName', 'Transfer Class'), text('Notes', 'Notes'),
  ];
}

export const C_TASK_COLUMNS: PaneColumn[] = [
  count('TaskNo', 'Task No'), text('PlanCode', 'Plan No'), text('DirectionName', 'Type of Job'), text('FlightCodes', 'Flights'), text('StartTime', 'Start Time'),
  text('EndTime', 'End Time'), ...C_PAX, count('FreeSeats', 'Free Seats'), count('Hotels', 'Hotels'), text('RegionName', 'Region'), text('ClassName', 'Transfer Class'),
  text('VehicleTypeName', 'Vehicle Type'), text('VehicleCode', 'Vehicle'), text('Plate', 'Plate'), text('CarrierName', 'Transfer Company'), text('DriverName', 'Driver'),
  text('GuideName', 'Tour Guide'), text('TransferistName', 'Transferist'), text('State', 'Status'), text('MeetingPoint', 'Meeting Point'), text('UetdsNo', 'UETDS No'),
  text('TransferNotes', 'Transfer Notes'), text('InternalNotes', 'Internal Notes'),
];

export function planningCell(ARow: EntityRow, AColumn: PaneColumn): string {
  if (AColumn.field === 'State') return num(ARow, 'IsFinished') === 1 ? 'Finished' : num(ARow, 'IsApproved') === 1 ? 'Approved' : '';
  if (AColumn.field === 'FreeSeats') return num(ARow, 'Seats') === 0 ? '' : cellText(ARow, 'FreeSeats');
  return displayText(ARow, AColumn);
}

/** "124 | 30 Unplanned"; plansız yoksa yalnızca yolcu sayısı. */
export function planningTotals(ALines: EntityRow[]): string {
  const LUnplanned = openText(ALines);
  return `Total Pax: ${ALines.reduce((S, L) => S + num(L, 'TotalPax'), 0)}${LUnplanned ? ` | Unplanned: ${LUnplanned}` : ''}`;
}
