import type { EntityRow, ListRequest } from '../../api/entities';

/** Satış Parametreleri (10208; Sql 068 GetStopsList; masaüstü TfrmSalesParameters): tur x gün tablosu. */
export const C_DAY_COUNT = 21;
export const C_WEEK_LENGTH = 7;
export const C_STATE_STOPPED = '3';
export const C_STATE_OPEN = '1';
export const C_WEEK_DAY_NAMES = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const C_VIEW_MATRIX = 0;

export interface StopRow {
  excursionId: number;
  code: string;
  name: string;
  /** Kartın çalıştığı günler: 7 karakter 0 / 1, Pazartesi ilk. */
  weekDays: string;
  /** Gün başına durum: '3' durdurulmuş, '1' turun çalıştığı gün, '0' çalışmadığı gün. */
  cells: string;
}

export function parseStops(AItems: EntityRow[]): { rows: StopRow[]; dateFrom: string } {
  const rows = AItems.map((R) => ({
    excursionId: Number(R.OwnerID ?? 0),
    code: String(R.OwnerCode ?? ''),
    name: String(R.OwnerName ?? ''),
    weekDays: String(R.WeekDays ?? ''),
    cells: String(R.Cells ?? ''),
  }));
  const LFirst = AItems.find((R) => typeof R.DateFrom === 'string' && R.DateFrom !== '');
  return { rows, dateFrom: LFirst ? String(LFirst.DateFrom).slice(0, 10) : '' };
}

export function stopsFilter(ALanguage: string, ADateFrom: string, AExcursionId = 0): ListRequest {
  const LBody: ListRequest = { Language: ALanguage, View: C_VIEW_MATRIX, DateFrom: ADateFrom, Days: C_DAY_COUNT };
  if (AExcursionId > 0) LBody.ExcursionID = AExcursionId;
  return LBody;
}

/** 'yyyy-mm-dd' + gün sayısı (yerel saat diliminden bağımsız, UTC ile hesaplanır). */
export function addDays(AIso: string, ADays: number): string {
  const [LYear, LMonth, LDay] = AIso.split('-').map(Number);
  const LDate = new Date(Date.UTC(LYear, LMonth - 1, LDay + ADays));
  return LDate.toISOString().slice(0, 10);
}

/** Gün başlığı: 'dd-mm' ve haftanın günü kısaltması (Pazartesi = 0). */
export function dayHeader(AIso: string): { label: string; weekDay: number } {
  const [LYear, LMonth, LDay] = AIso.split('-').map(Number);
  const LDate = new Date(Date.UTC(LYear, LMonth - 1, LDay));
  return { label: `${String(LDay).padStart(2, '0')}-${String(LMonth).padStart(2, '0')}`, weekDay: (LDate.getUTCDay() + 6) % 7 };
}

export function todayIso(ANow = new Date()): string {
  return `${ANow.getFullYear()}-${String(ANow.getMonth() + 1).padStart(2, '0')}-${String(ANow.getDate()).padStart(2, '0')}`;
}

export function weekDaysFlags(AText: string): boolean[] {
  return Array.from({ length: C_WEEK_LENGTH }, (_, I) => AText.charAt(I) === '1');
}

export function weekDaysText(AFlags: boolean[]): string {
  return AFlags.map((F) => (F ? '1' : '0')).join('');
}

/** Gün hücresine tıklamak o günün satışını durdurur / açar: sunucu (ExcursionID, Date) satırını çevirir. */
export function toggleBody(AExcursionId: number, ADateFrom: string, ADay: number): EntityRow {
  return { ExcursionID: AExcursionId, Date: addDays(ADateFrom, ADay) };
}

export function weekDaysBody(AExcursionId: number, AFlags: boolean[]): EntityRow {
  return { ExcursionID: AExcursionId, WeekDays: weekDaysText(AFlags) };
}
