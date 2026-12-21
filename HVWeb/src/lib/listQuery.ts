// İstemci tarafı arama / sıralama / sayfalama. Liste yordamı Page/PageSize desteklemiyorsa
// (ör. GetOperationsList) tüm satırlar bir kez alınır ve bu fonksiyonlarla işlenir.

import type { EntityRow } from '../api/entities';

export type SortDirection = 'asc' | 'desc';

export interface SortState {
  column: string;
  direction: SortDirection;
}

const C_COLLATOR = new Intl.Collator('tr', { sensitivity: 'base', numeric: true });

function normalize(AValue: unknown): string {
  return AValue === null || AValue === undefined ? '' : String(AValue).toLocaleLowerCase('tr');
}

/** Aranan metin verilen kolonlardan birinde geçiyorsa satır kalır (Türkçe küçük harf, İ/ı doğru). */
export function filterRows(ARows: EntityRow[], ASearch: string, AColumns: string[]): EntityRow[] {
  const LTerm = ASearch.trim().toLocaleLowerCase('tr');
  if (!LTerm) return ARows;
  return ARows.filter((R) => AColumns.some((C) => normalize(R[C]).includes(LTerm)));
}

function compare(A: unknown, B: unknown): number {
  const LAEmpty = A === null || A === undefined || A === '';
  const LBEmpty = B === null || B === undefined || B === '';
  if (LAEmpty || LBEmpty) return LAEmpty === LBEmpty ? 0 : LAEmpty ? 1 : -1; // boşlar her yönde sonda
  if (typeof A === 'number' && typeof B === 'number') return A - B;
  return C_COLLATOR.compare(String(A), String(B));
}

/** Kararlı sıralama; boş değerler yönden bağımsız olarak en sonda. */
export function sortRows(ARows: EntityRow[], ASort: SortState | null): EntityRow[] {
  if (!ASort) return ARows;
  const LSign = ASort.direction === 'asc' ? 1 : -1;
  return ARows
    .map((R, I) => ({ R, I }))
    .sort((X, Y) => {
      const LA = X.R[ASort.column];
      const LB = Y.R[ASort.column];
      const LAEmpty = LA === null || LA === undefined || LA === '';
      const LBEmpty = LB === null || LB === undefined || LB === '';
      if (LAEmpty || LBEmpty) return compare(LA, LB) || X.I - Y.I;
      return LSign * compare(LA, LB) || X.I - Y.I;
    })
    .map((X) => X.R);
}

export function pageCount(ATotal: number, APageSize: number): number {
  return Math.max(1, Math.ceil(ATotal / APageSize));
}

/** APage 1'den başlar; aralık dışındaysa sınıra çekilir. */
export function paginate<T>(ARows: T[], APage: number, APageSize: number): T[] {
  const LPage = Math.min(Math.max(1, APage), pageCount(ARows.length, APageSize));
  const LStart = (LPage - 1) * APageSize;
  return ARows.slice(LStart, LStart + APageSize);
}
