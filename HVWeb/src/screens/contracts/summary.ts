import type { EntityRow } from '../../api/entities';
import { text } from './contracts';

/** Kontrat dashboard'unun özeti (Sql 149; masaüstü uContractSummary). Başlıkları da sunucu verir. */
export const C_ENTITY_SUMMARY = 'contractsummary';
/** Özetin gösterildiği modül: Kontratlar > Otel. */
export const C_MODULE_CONTRACTS = 10135;
export const C_AXIS_PARTS = 4;
export const C_TILES = ['ContractNew', 'ContractChanged', 'ActionNew', 'ActionChanged'] as const;
const C_DAYS_TO_SUNDAY = 6;

export type SummaryValue = (typeof C_TILES)[number];

/** Bir dönemin dört sayısı. code yalnızca toplamlarda: Today, ThisWeek, LastWeek; date gün ya da pazartesi. */
export type SummaryPeriod = { code: string; date: string } & Record<SummaryValue, number>;

export interface SummaryShare {
  name: string;
  count: number;
}

export interface ContractSummary {
  texts: ReadonlyMap<string, string>;
  totals: ReadonlyMap<string, SummaryPeriod>;
  days: SummaryPeriod[];
  weeks: SummaryPeriod[];
  /** ContractStatus, HotelStatus, ActionStatus, ActionCategory. */
  shares: ReadonlyMap<string, SummaryShare[]>;
  /** Eski sistemden aktarılan son hareketin günü; kontratlar bu sistemde giriliyorsa boş. */
  imported: string;
}

export function parseSummary(AItems: EntityRow[]): ContractSummary {
  const LTexts = new Map<string, string>();
  const LTotals = new Map<string, SummaryPeriod>();
  const LShares = new Map<string, SummaryShare[]>();
  const LDays: SummaryPeriod[] = [];
  const LWeeks: SummaryPeriod[] = [];
  let LImported = '';
  for (const LRow of AItems) {
    const LKind = text(LRow.Kind);
    const LPeriod: SummaryPeriod = {
      code: text(LRow.Code),
      date: text(LRow.Date),
      ContractNew: Number(LRow.ContractNew ?? 0),
      ContractChanged: Number(LRow.ContractChanged ?? 0),
      ActionNew: Number(LRow.ActionNew ?? 0),
      ActionChanged: Number(LRow.ActionChanged ?? 0),
    };
    if (LKind === 'Text') LTexts.set(LPeriod.code, text(LRow.Name));
    else if (LKind === 'Total') LTotals.set(LPeriod.code, LPeriod);
    else if (LKind === 'Day') LDays.push(LPeriod);
    else if (LKind === 'Week') LWeeks.push(LPeriod);
    else if (LKind === 'Imported') LImported = LPeriod.date;
    else LShares.set(LKind, [...(LShares.get(LKind) ?? []), { name: text(LRow.Name), count: Number(LRow.Count ?? 0) }]);
  }
  return { texts: LTexts, totals: LTotals, days: LDays, weeks: LWeeks, shares: LShares, imported: LImported };
}

/** Sayı ekseninin üst sınırı: AMax'ı aşan, dört eşit tam sayı aralığına bölünen yuvarlak sayı (en az 4). */
export function axisLimit(AMax: number): number {
  for (let LPower = 1; ; LPower *= 10) {
    const LStep = [1, 2, 5].map((F) => F * LPower).find((S) => S * C_AXIS_PARTS >= AMax);
    if (LStep) return LStep * C_AXIS_PARTS;
  }
}

/** 2026-12-24 -> 24.12 */
export function dayText(ADate: string): string {
  return `${ADate.slice(8, 10)}.${ADate.slice(5, 7)}`;
}

/** 2026-12-24 -> 24.12.2026 */
export function dateText(ADate: string): string {
  return `${dayText(ADate)}.${ADate.slice(0, 4)}`;
}

/** Sütunun dönemi: günlükte günün tarihi, haftalıkta pazartesi - pazar. */
export function periodText(ADate: string, AWeekly: boolean): string {
  if (!AWeekly) return dateText(ADate);
  const LSunday = new Date(`${ADate}T00:00:00Z`);
  LSunday.setUTCDate(LSunday.getUTCDate() + C_DAYS_TO_SUNDAY);
  return `${dayText(ADate)} - ${dateText(LSunday.toISOString().slice(0, 10))}`;
}
