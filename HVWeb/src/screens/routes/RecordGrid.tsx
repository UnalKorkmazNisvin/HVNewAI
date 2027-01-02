import type { EntityRow } from '../../api/entities';
import { log } from '../../lib/log';
import { reportCsv, reportFileName } from '../contracts/reportCenter';
import { num, type PaneColumn } from './cascade';
import { isoDay } from './ticketSales';

export type CellText = (ARow: EntityRow, AColumn: PaneColumn, ALanguage: string) => string;

interface RecordGridProps {
  columns: PaneColumn[];
  rows: EntityRow[];
  idField: string;
  selected: number;
  language: string;
  cell: CellText;
  /** Satırın ek sınıfı (ör. iptal bilet: row-muted). */
  rowClass?(ARow: EntityRow): string;
  loading?: boolean;
  onSelect?(AId: number): void;
}

const isNumber = (AColumn: PaneColumn) => AColumn.kind === 'integer' || AColumn.kind === 'decimal';

/** Salt okunur kayıt tablosu (masaüstü TRecordGrid): satır seçilir, kayıt panelde değişir. */
export function RecordGrid({ columns, rows, idField, selected, language, cell, rowClass, loading = false, onSelect }: RecordGridProps) {
  return (
    <div className="table-wrap cascade-wrap">
      <table className="grid cascade-grid">
        <thead>
          <tr>{columns.map((C) => <th key={C.field} className={isNumber(C) ? 'num' : ''}>{C.title}</th>)}</tr>
        </thead>
        <tbody>
          {rows.length === 0 && (
            <tr><td className="empty" colSpan={columns.length}>{loading ? 'Loading…' : 'No records.'}</td></tr>
          )}
          {rows.map((R) => {
            const LId = num(R, idField);
            const LClass = [onSelect ? 'row-link' : '', LId === selected ? 'selected' : '', rowClass?.(R) ?? ''].filter(Boolean).join(' ');
            return (
              <tr key={LId} className={LClass} aria-selected={LId === selected} onClick={() => onSelect?.(LId)}>
                {columns.map((C) => <td key={C.field} className={isNumber(C) ? 'num' : ''}>{cell(R, C, language)}</td>)}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

/** Tablodaki satırlar Excel'in açtığı dosya olarak indirilir; AComputed: sunucudan gelmeyen, cell'in yazdığı alanlar. */
export function exportGrid(ATitle: string, AColumns: PaneColumn[], ARows: EntityRow[], AComputed: string[], ACell: CellText, ALanguage: string) {
  const LColumns = AColumns.map((C) => ({ reportId: 0, code: C.field, name: C.title, format: isNumber(C) ? 'N' : 'T', isRequired: false, value: '' }));
  const LRows = ARows.map((R) => ({
    ...R,
    ...Object.fromEntries(AComputed.map((F) => [F, ACell(R, { field: F, title: '', kind: 'text' }, ALanguage)])),
  }));
  const LUrl = URL.createObjectURL(new Blob([reportCsv(LColumns, LRows, ALanguage)], { type: 'text/csv' }));
  const LLink = document.createElement('a');
  LLink.href = LUrl;
  LLink.download = reportFileName(ATitle, isoDay(new Date()));
  LLink.click();
  URL.revokeObjectURL(LUrl);
  log.info('rows exported', { title: ATitle, rows: LRows.length });
}
