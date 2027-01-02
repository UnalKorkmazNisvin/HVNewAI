import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { DateInput } from '../../components/DateInput';
import { num } from '../routes/cascade';
import { RecordGrid, exportGrid } from '../routes/RecordGrid';
import { isoDay } from '../routes/ticketSales';
import type { CustomScreenProps } from '../types';
import {
  C_DETAIL_TABS,
  C_ENTITY_GUESTS,
  C_GUEST_COLUMNS,
  C_MAX_SEARCH,
  C_RANGE_DAYS,
  C_VIEW_ONLY,
  detailRequest,
  detailTitle,
  directionsOf,
  entityOf,
  firstDetail,
  hasRange,
  idFieldOf,
  monitorCell,
  monitorClass,
  monitorTotals,
  rowColumns,
  rowKey,
  rowsRequest,
  viewTitle,
  viewsOf,
  type DetailTab,
  type MonitorFilter,
  type MonitorView,
} from './transferMonitor';

const errorText = (E: unknown) => (E instanceof ApiError ? E.message : 'The list could not be loaded.');

/** operationtasks (10327, 10328, 10329, 12250, 12251): görevler, uçaklar ve yolcuları; ekranı kayıt türü seçer. */
export function TransferMonitorScreen(AProps: CustomScreenProps) {
  // Aynı ekranın başka türüne geçilince süzgeç ve seçim baştan başlar.
  return <MonitorPage key={AProps.page.recordType} {...AProps} />;
}

function MonitorPage({ page, title, listLanguage }: CustomScreenProps) {
  const type = page.recordType;
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const views = viewsOf(type);
  const [view, setView] = useState<MonitorView>(views[0]);
  const [form, setForm] = useState<MonitorFilter>(() => ({
    dateFrom: isoDay(new Date()), dateTo: isoDay(new Date(), hasRange(type) ? C_RANGE_DAYS - 1 : 0), direction: 0, search: '',
  }));
  /** Okunan süzgeç; tarih ve arama Refresh'i bekler. Her yenileme yeni nesnedir, aynı süzgeç de yeniden okunur. */
  const [shown, setShown] = useState(form);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [selectedKey, setSelectedKey] = useState('');
  const [tab, setTab] = useState<DetailTab>(() => firstDetail(type));
  const [details, setDetails] = useState<EntityRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [detailLoading, setDetailLoading] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    setRows([]);
    api
      .list(entityOf(view), rowsRequest(type, shown, listLanguage), LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setRows(R.items);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, shown, type, view]);

  // Seçilen kayıt yoksa ilk satır seçilidir.
  const row = useMemo(() => rows.find((R) => rowKey(view, R) === selectedKey) ?? rows[0], [rows, selectedKey, view]);

  useEffect(() => {
    setDetails([]);
    if (!row || view === 'guests') return;
    const LAbort = new AbortController();
    setDetailLoading(true);
    api
      .list(C_ENTITY_GUESTS, detailRequest(type, view, row, tab, listLanguage), LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setDetails(R.items);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setDetailLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, row, tab, type, view]);

  const change = (APart: Partial<MonitorFilter>) => setForm((F) => ({ ...F, ...APart }));

  function refresh(AEvent: FormEvent) {
    AEvent.preventDefault();
    const LForm = hasRange(type) && form.dateTo < form.dateFrom ? { ...form, dateTo: form.dateFrom } : { ...form };
    setForm(LForm);
    setShown(LForm);
  }

  // Yön hemen okunur.
  function changeDirection(ADirection: number) {
    change({ direction: ADirection });
    setShown((F) => ({ ...F, direction: ADirection }));
  }

  function changeView(AView: MonitorView) {
    // Görünüm değişince eski satırlar yeni kolonlarla görünmesin.
    setRows([]);
    setSelectedKey('');
    setView(AView);
    if (!directionsOf(type, AView).some((D) => D.id === form.direction)) changeDirection(0);
  }

  const columns = rowColumns(type, view);
  const idField = idFieldOf(view);
  return (
    <div className="cascade">
      <p className="muted">{C_VIEW_ONLY}</p>
      <form className="card reports-filters" onSubmit={refresh}>
        <div className="reports-fields">
          <label className="reports-field">
            {hasRange(type) ? 'Date From' : 'Date'}
            <DateInput value={form.dateFrom} onChange={(V) => change({ dateFrom: V })} />
          </label>
          {hasRange(type) && (
            <label className="reports-field">
              Date To
              <DateInput value={form.dateTo} onChange={(V) => change({ dateTo: V })} />
            </label>
          )}
          <label className="reports-field">
            Direction
            <select className="input" value={form.direction} onChange={(E) => changeDirection(Number(E.target.value))}>
              {directionsOf(type, view).map((D) => <option key={D.id} value={D.id}>{D.name}</option>)}
            </select>
          </label>
          <label className="reports-field">
            Search
            <input className="input" type="search" value={form.search} maxLength={C_MAX_SEARCH} onChange={(E) => change({ search: E.target.value })} />
          </label>
        </div>
        <div className="reports-buttons">
          <strong>{monitorTotals(view, rows)}</strong>
          <span className="spacer" />
          <button type="button" className="btn" disabled={loading || rows.length === 0}
            onClick={() => exportGrid(title || viewTitle(view), columns, rows, ['State', 'FreeSeats'], monitorCell, listLanguage)}>
            Excel
          </button>
          <button type="submit" className="btn" disabled={loading || form.dateFrom === '' || (hasRange(type) && form.dateTo === '')}>Refresh</button>
        </div>
      </form>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="cascade-columns" style={{ gridTemplateColumns: 'minmax(0, 1fr)' }}>
        <div className="cascade-column">
          <section className="card cascade-pane" aria-label={viewTitle(view)} style={{ flex: 3 }}>
            {views.length > 1 && (
              <div className="cascade-head">
                <div className="panel-tabs" role="tablist">
                  {views.map((V) => (
                    <button key={V} type="button" role="tab" aria-selected={view === V} className={`panel-tab${view === V ? ' active' : ''}`} onClick={() => changeView(V)}>
                      {viewTitle(V)}
                    </button>
                  ))}
                </div>
              </div>
            )}
            <RecordGrid columns={columns} rows={rows} idField={idField} selected={num(row, idField)} language={listLanguage} cell={monitorCell}
              rowClass={view === 'tasks' ? monitorClass : undefined} loading={loading}
              onSelect={(AId) => {
                const LRow = rows.find((R) => num(R, idField) === AId);
                if (LRow) setSelectedKey(rowKey(view, LRow));
              }} />
          </section>
          {view !== 'guests' && (
            <section className="card cascade-pane" aria-label="Details" style={{ flex: 2 }}>
              <div className="cascade-head">
                <div className="panel-tabs" role="tablist">
                  {C_DETAIL_TABS.map((T) => (
                    <button key={T.key} type="button" role="tab" aria-selected={tab === T.key} className={`panel-tab${tab === T.key ? ' active' : ''}`} onClick={() => setTab(T.key)}>
                      {T.title}
                    </button>
                  ))}
                </div>
                <span className="spacer" />
                <strong className="nowrap">{detailTitle(view, row)}</strong>
              </div>
              <RecordGrid columns={C_GUEST_COLUMNS[tab]} rows={details} idField="GuestTransferID" selected={0} language={listLanguage} cell={monitorCell}
                loading={detailLoading} />
            </section>
          )}
        </div>
      </div>
    </div>
  );
}
