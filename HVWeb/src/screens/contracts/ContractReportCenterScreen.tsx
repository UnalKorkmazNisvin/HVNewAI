import { useEffect, useMemo, useRef, useState, type FocusEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import {
  C_FORMAT_DATE,
  C_FORMAT_TEXT,
  C_REPORT_EXPORT_PAGES,
  C_REPORT_EXPORT_SIZE,
  C_REPORT_VIEW_SIZE,
  cellText,
  definitionsRequest,
  filterKey,
  filterValue,
  hasRequired,
  isNumeric,
  isTotalRow,
  parseDefinitions,
  reportCsv,
  reportFileName,
  reportRequest,
  type FilterValues,
  type ReportChoice,
  type ReportDefinitions,
  type ReportField,
} from './reportCenter';
import { printReport } from './reportPrint';
import type { CustomScreenProps } from '../types';
import { DateInput } from '../../components/DateInput';

const errorText = (E: unknown, AFallback: string) => (E instanceof ApiError ? E.message : AFallback);

/** Gösterilen rapor: süzgeçler sonradan değişse de sayfalar ve dosya bununla okunur. */
interface ShownReport {
  reportId: number;
  request: (APage: number, APageSize: number) => ListRequest;
  page: number;
}

/**
 * Kontrat Raporları, Turlar'ın ve transfer operasyonunun kontrol ekranlarıyla raporları (masaüstü TfrmContractReportCenter): solda gruplu rapor
 * listesi, sağda seçili raporun süzgeçleri ve satırları. Raporları, süzgeçlerini ve kolonlarını sunucu tanımlar. Formun
 * tek raporu varsa liste gösterilmez ve rapor kendiliğinden çalışır.
 */
export function ContractReportCenterScreen({ page, listLanguage }: CustomScreenProps) {
  const { entity, recordType } = page;
  const { authorizedRequest, user } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [defs, setDefs] = useState<ReportDefinitions | null>(null);
  const [reportId, setReportId] = useState(0);
  const [values, setValues] = useState<FilterValues>({});
  const [shown, setShown] = useState<ShownReport | null>(null);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(entity, definitionsRequest(entity, recordType, listLanguage), LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        const LDefs = parseDefinitions(R.items);
        setDefs(LDefs);
        const LFirst = LDefs.reports[0]?.id ?? 0;
        setReportId((I) => I || LFirst);
        const LFilters = LDefs.filters.filter((F) => F.reportId === LFirst);
        if (LDefs.reports.length === 1 && hasRequired(LFilters, {})) {
          setShown({
            reportId: LFirst,
            request: (APage, APageSize) => reportRequest(listLanguage, LFirst, LFilters, {}, APage, APageSize),
            page: 1,
          });
        }
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The reports could not be loaded.'));
      });
    return () => LAbort.abort();
  }, [api, entity, recordType, listLanguage]);

  useEffect(() => {
    if (!shown) return;
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    api
      .list(entity, shown.request(shown.page, C_REPORT_VIEW_SIZE), LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setRows(R.items);
        setTotal(R.total);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setRows([]);
        setTotal(0);
        setError(errorText(E, 'The report could not be loaded.'));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, entity, shown]);

  const report = defs?.reports.find((R) => R.id === reportId);
  const filters = useMemo(() => (defs?.filters ?? []).filter((F) => F.reportId === reportId), [defs, reportId]);
  const columns = useMemo(() => (defs?.columns ?? []).filter((C) => C.reportId === reportId), [defs, reportId]);
  const single = defs?.reports.length === 1;
  const pages = Math.max(1, Math.ceil(total / C_REPORT_VIEW_SIZE));

  function select(AId: number) {
    setReportId(AId);
    setShown(null);
    setRows([]);
    setTotal(0);
    setLoading(false);
    setError('');
  }

  function show() {
    setShown({
      reportId,
      request: (APage, APageSize) => reportRequest(listLanguage, reportId, filters, values, APage, APageSize),
      page: 1,
    });
  }

  /** Satırlar sayfa sayfa okunur; her sayfa raporu baştan çalıştırır. */
  async function readRows(ARequest: ShownReport['request'], AMaxRows: number) {
    const LRows: EntityRow[] = [];
    let LTotal = 0;
    let LPage = 1;
    do {
      const LResult = await api.list(entity, ARequest(LPage, C_REPORT_EXPORT_SIZE));
      LRows.push(...LResult.items);
      LTotal = LResult.total;
      LPage += 1;
    } while (LRows.length < Math.min(LTotal, AMaxRows) && LPage <= C_REPORT_EXPORT_PAGES);
    return { rows: LRows, total: LTotal };
  }

  async function exportCsv() {
    if (!shown || !report) return;
    setExporting(true);
    setError('');
    try {
      const { rows: LRows, total: LTotal } = await readRows(shown.request, C_REPORT_EXPORT_SIZE);
      const LUrl = URL.createObjectURL(new Blob([reportCsv(columns, LRows, listLanguage)], { type: 'text/csv' }));
      const LLink = document.createElement('a');
      LLink.href = LUrl;
      LLink.download = reportFileName(report.name, new Date().toISOString().slice(0, 10));
      LLink.click();
      URL.revokeObjectURL(LUrl);
      if (LRows.length < LTotal) setError(`Only the first ${LRows.length} of ${LTotal} rows were exported. Narrow the filters.`);
    } catch (E) {
      setError(errorText(E, 'The report could not be exported.'));
    } finally {
      setExporting(false);
    }
  }

  /** Çıktı ekrandaki satırlardan değil, süzgeçlerin şimdiki değerleriyle sunucudan gelir. Yarım liste basılmaz. */
  async function print() {
    setExporting(true);
    setError('');
    try {
      const LResult = await readRows(
        (APage, APageSize) => reportRequest(listLanguage, reportId, filters, values, APage, APageSize, true),
        Number.MAX_SAFE_INTEGER,
      );
      if (LResult.rows.length < LResult.total) setError('The printout is too long. Narrow the filters.');
      else if (LResult.rows.length === 0) setError('No records.');
      else await printReport(LResult.rows, user?.fullName ?? '');
    } catch (E) {
      setError(errorText(E, 'The report could not be printed.'));
    } finally {
      setExporting(false);
    }
  }

  return (
    <div className={single ? 'reports single' : 'reports'}>
      {!single && <nav className="card cascade-pane reports-list" aria-label="Reports">
        {!defs && !error && <div className="empty-state muted">Loading…</div>}
        {defs?.reports.map((R, I) => (
          <div key={R.id} translate="no">
            {R.groupName !== defs.reports[I - 1]?.groupName && <h2 className="reports-group">{R.groupName}</h2>}
            <button type="button" className={`reports-item${R.id === reportId ? ' selected' : ''}`} aria-current={R.id === reportId || undefined} onClick={() => select(R.id)}>{R.name}</button>
          </div>
        ))}
      </nav>}
      <div className="reports-main">
        {error && <div className="alert alert-critical" role="alert">{error}</div>}
        {report && defs && (
          <section className="card reports-filters" aria-label="Filters">
            <div className="reports-fields">
              {filters.map((F) => {
                const LKey = filterKey(F);
                const LValue = filterValue(F, values);
                if (F.format === C_FORMAT_TEXT) {
                  return (
                    <label key={LKey} className="reports-field">
                      <span translate="no">{F.isRequired ? `${F.name} *` : F.name}</span>
                      <input type="text" maxLength={50} value={LValue as string} onChange={(E) => setValues((V) => ({ ...V, [LKey]: E.target.value }))} />
                    </label>
                  );
                }
                return F.format === C_FORMAT_DATE ? (
                  <label key={LKey} className="reports-field">
                    <span translate="no">{F.isRequired ? `${F.name} *` : F.name}</span>
                    <DateInput value={LValue as string} onChange={(A) => setValues((V) => ({ ...V, [LKey]: A }))} />
                  </label>
                ) : (
                  <ChoiceFilter key={LKey} filter={F} choices={defs.choices.get(F.format) ?? []} selected={LValue as number[]} onChange={(A) => setValues((V) => ({ ...V, [LKey]: A }))} />
                );
              })}
            </div>
            <div className="reports-buttons">
              <span className="muted small" role="status">{loading ? 'Loading…' : shown && !error ? total : ''}</span>
              <span className="spacer" />
              {report.hasPrint && <button type="button" className="btn" disabled={loading || exporting || !hasRequired(filters, values)} onClick={() => void print()}>Print</button>}
              <button type="button" className="btn btn-accent" disabled={loading || !hasRequired(filters, values)} onClick={show}>Show</button>
              <button type="button" className="btn" disabled={loading || exporting || rows.length === 0} onClick={() => void exportCsv()}>Excel</button>
            </div>
          </section>
        )}
        {report && (
          <section className="card cascade-pane reports-rows" aria-label="Report">
            <div className="table-wrap cascade-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr translate="no">{columns.map((C, I) => <th key={I} className={isNumeric(C) ? 'num' : undefined}>{C.name}</th>)}</tr>
                </thead>
                <tbody>
                  {shown && !loading && !error && rows.length === 0 && <tr><td className="empty" colSpan={columns.length}>No records.</td></tr>}
                  {rows.map((R, I) => (
                    <tr key={I} className={isTotalRow(R) ? 'reports-total' : undefined} translate="no">
                      {columns.map((C, N) => <td key={N} className={isNumeric(C) ? 'num' : undefined}>{cellText(C, R, listLanguage)}</td>)}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            {shown && pages > 1 && (
              <div className="reports-buttons">
                <button type="button" className="btn" disabled={loading || shown.page <= 1} onClick={() => setShown({ ...shown, page: shown.page - 1 })}>Previous</button>
                <span className="muted small nowrap">{`${shown.page} / ${pages}`}</span>
                <button type="button" className="btn" disabled={loading || shown.page >= pages} onClick={() => setShown({ ...shown, page: shown.page + 1 })}>Next</button>
              </div>
            )}
          </section>
        )}
      </div>
    </div>
  );
}

interface ChoiceFilterProps {
  filter: ReportField;
  choices: ReportChoice[];
  selected: number[];
  onChange: (AIds: number[]) => void;
}

/** Çoklu seçim: açılan kutuda arama ve işaretler. Hiçbiri işaretli değilse süzgeç uygulanmaz. */
function ChoiceFilter({ filter, choices, selected, onChange }: ChoiceFilterProps) {
  const [open, setOpen] = useState(false);
  const [search, setSearch] = useState('');
  const box = useRef<HTMLDivElement>(null);
  const LSearch = search.trim().toLocaleLowerCase();
  const visible = open ? choices.filter((C) => `${C.code} ${C.name}`.toLocaleLowerCase().includes(LSearch)) : [];
  const checked = new Set(selected);

  function leave(E: FocusEvent) {
    if (!box.current?.contains(E.relatedTarget)) setOpen(false);
  }

  return (
    <div className="reports-field" ref={box} onBlur={leave} onKeyDown={(E) => E.key === 'Escape' && setOpen(false)}>
      <span translate="no">{filter.isRequired ? `${filter.name} *` : filter.name}</span>
      <button type="button" className="btn reports-pick" aria-expanded={open} onClick={() => setOpen(!open)}>
        {selected.length === 0 && <span>{filter.isRequired ? 'Select' : 'All'}</span>}
        {selected.length === 1 && <span translate="no">{choices.find((C) => C.id === selected[0])?.name ?? `#${selected[0]}`}</span>}
        {selected.length > 1 && <span><span>Selected</span>{`: ${selected.length}`}</span>}
      </button>
      {open && (
        <div className="reports-popup" tabIndex={-1}>
          <div className="reports-buttons">
            <input className="search" type="search" placeholder="Search…" aria-label="Search" autoFocus value={search} onChange={(E) => setSearch(E.target.value)} />
            <button type="button" className="btn" disabled={selected.length === 0} onClick={() => onChange([])}>Clear</button>
          </div>
          <div className="reports-options" translate="no">
            {visible.map((C) => (
              <label key={C.id}>
                <input type="checkbox" checked={checked.has(C.id)} onChange={() => onChange(checked.has(C.id) ? selected.filter((I) => I !== C.id) : [...selected, C.id])} />
                <span>{C.name}</span>
              </label>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
