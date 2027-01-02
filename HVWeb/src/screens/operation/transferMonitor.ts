import type { EntityRow, ListRequest } from '../../api/entities';
import { cellText, displayText, num, type PaneColumn } from '../routes/cascade';

/** Transfer operasyonunun izleme ekranları (masaüstü TfrmTransferMonitor; Sql 157). Salt okunurdur. */
export const C_ENTITY_TASKS = 'operationtasks';
export const C_ENTITY_FLIGHTS = 'operationflights';
export const C_ENTITY_GUESTS = 'operationguests';
/** Ekranın türü: 1 Operasyon Monitör, 2 Transfer Monitor, 3 Uçak İşlemleri, 4 Uçuşlar, 5 Transfer Detayı. */
const C_TYPE_OPERATIONS = 1;
const C_TYPE_AIRCRAFT = 3;
const C_TYPE_FLIGHTS = 4;
const C_TYPE_DETAILS = 5;
const C_TYPE_OTHERS = 6;
const isDetails = (AType: number): boolean => AType === C_TYPE_DETAILS || AType === C_TYPE_OTHERS;
const C_DIRECTION_TOUR = 4;
/** Tarih aralıklı ekranların ilk açılıştaki aralığı (gün). */
export const C_RANGE_DAYS = 7;
export const C_MAX_SEARCH = 40;
export const C_VIEW_ONLY = 'Transfers are still planned in the old system. This screen is view only.';

export type MonitorView = 'guests' | 'tasks' | 'flights';
export type DetailTab = 'guests' | 'hotels';
export const C_DETAIL_TABS: { key: DetailTab; title: string }[] = [
  { key: 'guests', title: 'Passengers' },
  { key: 'hotels', title: 'Hotels' },
];

export const hasRange = (AType: number): boolean => AType === C_TYPE_AIRCRAFT || isDetails(AType);
/** Yalnızca Operasyon Monitör'de iki görünüm vardır: günün yolcuları ve görevleri. */
export const viewsOf = (AType: number): MonitorView[] =>
  AType === C_TYPE_OPERATIONS ? ['guests', 'tasks'] : AType === C_TYPE_AIRCRAFT || AType === C_TYPE_FLIGHTS ? ['flights'] : ['tasks'];
export const firstDetail = (AType: number): DetailTab => (AType === C_TYPE_AIRCRAFT ? 'hotels' : 'guests');
export const viewTitle = (AView: MonitorView): string => ({ guests: 'Passengers', tasks: 'Tasks', flights: 'Flights' })[AView];
export const entityOf = (AView: MonitorView): string => ({ guests: C_ENTITY_GUESTS, tasks: C_ENTITY_TASKS, flights: C_ENTITY_FLIGHTS })[AView];
export const idFieldOf = (AView: MonitorView): string => ({ guests: 'GuestTransferID', tasks: 'TransferTaskID', flights: 'FlightID' })[AView];

/** Tur görevleri yalnızca Operasyon Monitör'ün görevlerindedir. */
export function directionsOf(AType: number, AView: MonitorView): { id: number; name: string }[] {
  const LList = [{ id: 0, name: 'All' }, { id: 1, name: 'Arrivals' }, { id: 2, name: 'Departures' }];
  return AType === C_TYPE_OPERATIONS && AView === 'tasks' ? [...LList, { id: C_DIRECTION_TOUR, name: 'Tours' }] : LList;
}

// ---------------------------------------------------------------- istekler

export interface MonitorFilter {
  dateFrom: string;
  dateTo: string;
  direction: number;
  search: string;
}

export function rowsRequest(AType: number, AFilter: MonitorFilter, ALanguage: string): ListRequest {
  // ISO tarihler metin olarak karşılaştırılır: bitiş, başlangıçtan önce olamaz.
  const DateTo = hasRange(AType) && AFilter.dateTo > AFilter.dateFrom ? AFilter.dateTo : AFilter.dateFrom;
  return { Language: ALanguage, Type: AType, DateFrom: AFilter.dateFrom, DateTo, Direction: AFilter.direction, Search: AFilter.search.trim() };
}

/** Seçili görevin ya da uçağın yolcuları. */
export function detailRequest(AType: number, AView: MonitorView, ARow: EntityRow, ATab: DetailTab, ALanguage: string): ListRequest {
  const LBody = { Language: ALanguage, Type: AType, View: ATab === 'hotels' ? 1 : 0 };
  const LDate = cellText(ARow, AView === 'flights' ? 'FlightDate' : 'TaskDate');
  const LKey: ListRequest = AView === 'flights'
    ? { FlightKey: cellText(ARow, 'FlightKey'), Direction: num(ARow, 'Direction') }
    : { TransferTaskID: num(ARow, 'TransferTaskID') };
  return { ...LBody, ...LKey, DateFrom: LDate, DateTo: LDate };
}

/** Kaydın yenilemeden sonra da bulunabildiği anahtarı; uçağın numarası yalnızca satır sırasıdır. */
export const rowKey = (AView: MonitorView, ARow: EntityRow): string =>
  AView === 'flights' ? `${cellText(ARow, 'FlightDate')}|${num(ARow, 'Direction')}|${cellText(ARow, 'FlightKey')}` : cellText(ARow, idFieldOf(AView));

// ---------------------------------------------------------------- tablolar

const text = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'text' });
const date = (AField: string): PaneColumn => ({ field: AField, title: 'Date', kind: 'date' });
const count = (AField: string, ATitle: string): PaneColumn => ({ field: AField, title: ATitle, kind: 'integer' });

const C_PAX = [count('Adult', 'Adult'), count('Child', 'Child'), count('Infant', 'Infant'), count('TotalPax', 'Total Pax')];
const C_PLACE = [text('HotelName', 'Hotel'), text('RegionName', 'Region'), text('SubRegionName', 'Sub Region')];
const C_VEHICLE = [text('VehicleTypeName', 'Vehicle Type'), text('VehicleCode', 'Vehicle'), text('Plate', 'Plate')];
const C_FLIGHT = [text('DirectionName', 'Direction'), text('FlightCode', 'Flight'), text('PortFrom', 'Origin'), text('PortTo', 'Destination')];
const C_TIME = text('FlightTime', 'Time');
const C_PLAN = [text('ClassName', 'Transfer Class'), text('PlanCode', 'Plan No'), text('PlanTime', 'Pick up time'), ...C_VEHICLE];

/** Yolcular sekmesinde satır rezervasyondur; Oteller'de adı, voucher'ı ve notu yoktur. */
export const C_GUEST_COLUMNS: Record<DetailTab, PaneColumn[]> = {
  guests: [
    ...C_FLIGHT, C_TIME, text('OperatorCode', 'Operator'), text('Voucher', 'Voucher'), text('GuestNames', 'Guest Name'), ...C_PAX, ...C_PLACE, ...C_PLAN,
    text('Notes', 'Notes'),
  ],
  hotels: [...C_PLACE, ...C_PAX, ...C_FLIGHT, C_TIME, ...C_PLAN],
};

export function rowColumns(AType: number, AView: MonitorView): PaneColumn[] {
  if (AView === 'guests') return C_GUEST_COLUMNS.guests;
  if (AView === 'flights')
    return [
      ...(hasRange(AType) ? [date('FlightDate')] : []), ...C_FLIGHT, text('TakeOff', 'Takeoff'), text('Landing', 'Landing'), ...C_PAX,
      count('Unplanned', 'Unplanned'), count('Hotels', 'Hotels'), count('Tasks', 'Tasks'),
    ];
  return [
    ...(hasRange(AType) ? [date('TaskDate')] : []),
    count('TaskNo', 'Task No'), text('PlanCode', 'Plan No'), text('TypeName', 'Type of Job'), text('StartTime', 'Start Time'), text('EndTime', 'End Time'),
    ...(AType === C_TYPE_OPERATIONS ? [text('ExcursionName', 'Tour')] : []),
    text('FlightCodes', 'Flights'), ...C_PAX, count('FreeSeats', 'Free Seats'), ...C_VEHICLE, text('CarrierName', 'Transfer Company'),
    text('DriverName', 'Driver'), text('TransferistName', 'Transferist'), text('GuideName', 'Tour Guide'), text('ClassName', 'Transfer Class'),
    text('RegionName', 'Region'), text('RouteName', 'Route'), text('AirportCode', 'Airport'), text('TerminalName', 'Terminal'), text('State', 'Status'),
    text('TransferNotes', 'Transfer Notes'),
    // Görevin geri kalan bilgileri yalnızca Transfer Detayı'ndadır.
    ...(isDetails(AType)
      ? [
          text('InternalNotes', 'Internal Notes'), text('MeetingPoint', 'Meeting Point'), text('ReturnPoint', 'Return Point'), count('Kilometer', 'Kilometer'),
          count('MainTaskNo', 'Main Job'),
        ]
      : []),
  ];
}

/**
 * Görevsiz yolcular. Bebek koltuk tutmadığı için sayıya girmez; yalnızca bebek kalmışsa ayrıca yazılır, yoksa görevsiz
 * bebek fark edilmez. Kimse kalmamışsa boştur.
 */
export const unplannedText = (APax: number, AInfants: number): string => (APax > 0 ? String(APax) : AInfants > 0 ? `${AInfants} Infant` : '');

export function monitorCell(ARow: EntityRow, AColumn: PaneColumn): string {
  switch (AColumn.field) {
    case 'State':
      return num(ARow, 'IsFinished') === 1 ? 'Finished' : num(ARow, 'IsApproved') === 1 ? 'Approved' : '';
    // Araç tipi seçilmemişse boş koltuk bilinmez.
    case 'FreeSeats':
      return num(ARow, 'Seats') === 0 ? '' : cellText(ARow, 'FreeSeats');
    // Plansız yolcu sayısı yalnızca varsa görünür.
    case 'Unplanned':
      return unplannedText(num(ARow, 'Unplanned'), num(ARow, 'UnplannedInfant'));
    default:
      return displayText(ARow, AColumn);
  }
}

/** Koltuğu yetmeyen görev kırmızı, onaylı ya da bitmiş görev soluk. */
export function monitorClass(ARow: EntityRow): string {
  if (num(ARow, 'FreeSeats') < 0) return 'row-critical';
  return num(ARow, 'IsApproved') === 1 || num(ARow, 'IsFinished') === 1 ? 'row-muted' : '';
}

/** Toplama ve dağıtma aynı yolcuyu taşır: görevlerin yolcusu toplanmaz. */
export function monitorTotals(AView: MonitorView, ARows: EntityRow[]): string {
  const LSum = (AField: string) => ARows.reduce((S, R) => S + num(R, AField), 0);
  const LPax = `${LSum('Adult')} + ${LSum('Child')} + ${LSum('Infant')}`;
  const LTitle = viewTitle(AView);
  if (AView === 'guests') return `${LTitle}: ${LPax}`;
  if (AView === 'tasks') return `${LTitle}: ${ARows.length}`;
  const LUnplanned = unplannedText(LSum('Unplanned'), LSum('UnplannedInfant'));
  return `${LTitle}: ${ARows.length} | ${LPax}${LUnplanned ? ` | Unplanned: ${LUnplanned}` : ''}`;
}

/** Alttaki tablonun başlığı: seçili uçak ya da görev. */
export function detailTitle(AView: MonitorView, ARow: EntityRow | undefined): string {
  if (!ARow) return '';
  const LDay = displayText(ARow, date(AView === 'flights' ? 'FlightDate' : 'TaskDate'));
  return AView === 'flights'
    ? `${cellText(ARow, 'FlightCode')} | ${cellText(ARow, 'PortFrom')} - ${cellText(ARow, 'PortTo')} | ${LDay}`
    : `${cellText(ARow, 'TaskNo')} ${cellText(ARow, 'PlanCode')} | ${cellText(ARow, 'TypeName')} | ${LDay}`;
}
