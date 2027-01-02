import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { can } from '../../lib/catalog';
import type { CustomScreenProps } from '../types';
import { cellText, num } from './cascade';
import { SimpleFormPanel } from './RecordFormPanel';
import { RecordGrid, exportGrid } from './RecordGrid';
import { formValues, isEntryOpen, isoDay } from './ticketSales';
import {
  C_ALL_TOURS,
  C_DAY_COLUMNS,
  C_EMPTY_DAY,
  C_ENTITY_LOCKS,
  C_ENTITY_PLANS,
  C_ENTITY_TASKS,
  C_PLANS_CLOSED,
  C_PLAN_COLUMNS,
  C_PLAN_FIELDS,
  C_PLAN_TABS,
  C_PLAN_TICKET_COLUMNS,
  C_UNPLANNED_DAYS,
  C_VIEW_TASK_CHOICES,
  clearPlanBody,
  dayRequests,
  idFieldOf,
  isPlanned,
  isTaskClosed,
  lockBody,
  planCell,
  planExtra,
  planTotals,
  rowTickets,
  tabRows,
  taskClass,
  taskFields,
  taskValues,
  tourRows,
  type PlanDay,
  type PlanTab,
} from './transferPlans';
import { DateInput } from '../../components/DateInput';

type Panel = '' | 'plan' | 'planTicket' | 'newTask' | 'editTask';

const errorText = (E: unknown, ADefault: string) => (E instanceof ApiError ? E.message : ADefault);

/** transfertasks (10319 Transferler): günün turları; oteller, araç görevleri ve plansız biletler. */
export function TransferPlansScreen({ formId, title, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const { grants } = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [choices, setChoices] = useState<EntityRow[]>([]);
  const [ready, setReady] = useState(false);
  const [day, setDay] = useState(() => isoDay(new Date()));
  const [dateTo, setDateTo] = useState(() => isoDay(new Date(), C_UNPLANNED_DAYS));
  /** Ekrandaki verinin günü; tarih alanı Refresh'i bekler. */
  const [shownDay, setShownDay] = useState('');
  const [data, setData] = useState<PlanDay>(C_EMPTY_DAY);
  const [tab, setTab] = useState<PlanTab>('hotels');
  const [tourId, setTourId] = useState(C_ALL_TOURS);
  const [selectedId, setSelectedId] = useState(0);
  const [ticketId, setTicketId] = useState(0);
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [panel, setPanel] = useState<Panel>('');
  const [confirm, setConfirm] = useState(false);
  const gen = useRef(0);

  const load = useCallback(
    async (ADay: string, ADateTo: string) => {
      const LGen = ++gen.current;
      setConfirm(false);
      setError('');
      setLoading(true);
      try {
        const LRequests = dayRequests(ADay, ADateTo, listLanguage);
        const LResults = await Promise.all(LRequests.map((R) => api.list(R.entity, R.body)));
        if (LGen !== gen.current) return;
        setData(Object.fromEntries(LRequests.map((R, I) => [R.key, LResults[I].items])) as unknown as PlanDay);
        setShownDay(ADay);
      } catch (E) {
        if (LGen !== gen.current) return;
        // Eksik veriyle plan gösterilmez.
        setData(C_EMPTY_DAY);
        setShownDay('');
        setError(errorText(E, 'The list could not be loaded.'));
      } finally {
        if (LGen === gen.current) setLoading(false);
      }
    },
    [api, listLanguage],
  );

  // Ekran bugünün turlarıyla açılır.
  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_TASKS, { Language: listLanguage, View: C_VIEW_TASK_CHOICES }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setChoices(R.items);
        setReady(true);
        void load(isoDay(new Date()), isoDay(new Date(), C_UNPLANNED_DAYS));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The list could not be loaded.'));
      });
    return () => {
      LAbort.abort();
      gen.current++;
    };
  }, [api, listLanguage, load]);

  // Seçilen kayıt yoksa ilk satır, seçilen tur o gün yoksa günün toplamı seçilidir.
  const tour = data.tours.find((T) => num(T, 'ExcursionID') === tourId);
  const shownTour = tour ? tourId : C_ALL_TOURS;
  const idField = idFieldOf(tab);
  const rows = useMemo(() => tabRows(data, tab, shownTour), [data, tab, shownTour]);
  const row = rows.find((R) => num(R, idField) === selectedId) ?? rows[0];
  const tickets = useMemo(() => rowTickets(data, tab, row), [data, tab, row]);
  const ticket = tickets.find((T) => num(T, 'TicketSaleID') === ticketId) ?? tickets[0];
  const tours = useMemo(() => tourRows(data.tours), [data]);

  function refresh(AEvent: FormEvent) {
    AEvent.preventDefault();
    setStatus('');
    if (dateTo < day) setDateTo(day);
    void load(day, dateTo);
  }

  async function run(AWork: () => Promise<unknown>, AFailed: string) {
    setBusy(true);
    setError('');
    setStatus('');
    setConfirm(false);
    try {
      await AWork();
      await load(shownDay, dateTo);
      setStatus('Saved.');
    } catch (E) {
      setError(errorText(E, AFailed));
    } finally {
      setBusy(false);
    }
  }

  const save = (AEntity: string, AId: number, ABody: EntityRow) => run(() => api.save(AEntity, AId, ABody), 'The record could not be saved.');
  const saveFlag = (AField: string) =>
    row && save(C_ENTITY_TASKS, num(row, 'TransferTaskID'), { [AField]: 1 - num(row, AField), RowVersion: row.RowVersion });
  const clearPlan = (ARow: EntityRow | undefined) => ARow && save(C_ENTITY_PLANS, num(ARow, 'TicketSaleID'), clearPlanBody(ARow));

  function removeTask() {
    if (!confirm) setConfirm(true);
    else void run(() => api.remove(C_ENTITY_TASKS, num(row, 'TransferTaskID')), 'The record could not be removed.');
  }

  function saved(AId: number) {
    if (panel === 'newTask') setSelectedId(AId);
    setPanel('');
    void load(shownDay, dateTo).then(() => setStatus('Saved.'));
  }

  function select(AId: number) {
    setSelectedId(AId);
    setConfirm(false);
  }

  const close = useCallback(() => setPanel(''), []);
  const LOpen = isEntryOpen(choices);
  const LIdle = !busy && !loading && shownDay !== '';
  const LUpdate = LIdle && LOpen && can(grants, formId, 'update');
  const LCreate = LIdle && LOpen && can(grants, formId, 'create');
  const LDelete = LIdle && LOpen && can(grants, formId, 'delete');
  const LTaskOpen = tab === 'tasks' && row !== undefined && !isTaskClosed(row);

  function renderPanel() {
    if (panel === 'plan' || panel === 'planTicket') {
      const LRow = panel === 'plan' ? row : ticket;
      if (!LRow) return null;
      const LName = panel === 'plan' && tab === 'hotels' ? 'HotelName' : 'TicketCode';
      return (
        <SimpleFormPanel title="Set Plan" subtitle={cellText(LRow, LName)} entity={C_ENTITY_PLANS} id={num(LRow, 'TicketSaleID')} fields={C_PLAN_FIELDS}
          first={formValues(C_PLAN_FIELDS, LRow)} extra={planExtra(LRow)} onSaved={saved} onClose={close} />
      );
    }
    if (panel !== 'newTask' && panel !== 'editTask') return null;
    const LRow = panel === 'editTask' ? row : undefined;
    const LFields = taskFields(choices, !LRow);
    return (
      <SimpleFormPanel title={LRow ? 'Edit' : 'New Task'} entity={C_ENTITY_TASKS} id={num(LRow, 'TransferTaskID')} fields={LFields}
        subtitle={LRow ? `${cellText(LRow, 'TaskNo')} ${cellText(LRow, 'PlanCode')} | ${cellText(LRow, 'ExcursionName')}` : shownDay}
        first={taskValues(LFields, LRow, shownTour)} extra={LRow ? { RowVersion: LRow.RowVersion } : { TourDate: shownDay }} onSaved={saved} onClose={close} />
    );
  }

  if (!ready) return error ? <div className="alert alert-critical" role="alert">{error}</div> : <p className="muted">Loading…</p>;
  const LIsUnplanned = tab === 'unplanned';
  return (
    <div className="cascade">
      {!LOpen && <p className="muted">{C_PLANS_CLOSED}</p>}
      <form className="card reports-filters" onSubmit={refresh}>
        <div className="reports-fields">
          <label className="reports-field">
            Tour Date
            <DateInput value={day} onChange={setDay} disabled={busy} />
          </label>
          {LIsUnplanned && (
            <label className="reports-field">
              Date To
              <DateInput value={dateTo} onChange={setDateTo} disabled={busy} />
            </label>
          )}
        </div>
        <div className="reports-buttons">
          <strong>{planTotals(rows, tab)}</strong>
          <span className="spacer" />
          {status && <span className="muted nowrap" role="status">{status}</span>}
          <button type="button" className="btn" disabled={!LIdle || rows.length === 0}
            onClick={() => exportGrid(title || 'Transfers', C_PLAN_COLUMNS[tab], rows, ['State', 'FreeSeats'], planCell, listLanguage)}>
            Excel
          </button>
          <button type="submit" className="btn" disabled={busy || loading || day === '' || dateTo === ''}>Refresh</button>
        </div>
      </form>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="cascade-columns" style={{ gridTemplateColumns: LIsUnplanned ? 'minmax(0, 1fr)' : 'minmax(0, 1fr) minmax(0, 3fr)' }}>
        {!LIsUnplanned && (
          <div className="cascade-column">
            <section className="card cascade-pane" aria-label="Tours">
              <div className="cascade-head">
                <h2 className="cascade-title">Tours</h2>
                <span className="spacer" />
                <button type="button" className="btn" disabled={!LUpdate || !tour}
                  onClick={() => tour && void save(C_ENTITY_LOCKS, num(tour, 'TourDayLockID'), lockBody(tour))}>
                  {num(tour, 'IsLocked') === 1 ? 'Unlock Day' : 'Lock Day'}
                </button>
              </div>
              <RecordGrid columns={C_DAY_COLUMNS} rows={tours} idField="ExcursionID" selected={shownTour} language={listLanguage} cell={planCell} loading={loading}
                onSelect={(AId) => {
                  setTourId(AId);
                  select(0);
                }} />
            </section>
          </div>
        )}
        <div className="cascade-column">
          <section className="card cascade-pane" aria-label="Plan" style={{ flex: 2 }}>
            <div className="cascade-head">
              <div className="panel-tabs" role="tablist">
                {C_PLAN_TABS.map((T) => (
                  <button key={T.key} type="button" role="tab" aria-selected={tab === T.key} className={`panel-tab${tab === T.key ? ' active' : ''}`} disabled={busy}
                    onClick={() => {
                      setTab(T.key);
                      select(0);
                    }}>
                    {T.title}
                  </button>
                ))}
              </div>
              <span className="spacer" />
              {tab === 'tasks' ? (
                <>
                  <button type="button" className="btn btn-accent" onClick={() => setPanel('newTask')} disabled={!LCreate}>New Task</button>
                  <button type="button" className="btn" onClick={() => setPanel('editTask')} disabled={!LUpdate || !LTaskOpen}>Edit</button>
                  <button type="button" className="btn" onClick={() => void saveFlag('IsApproved')} disabled={!LUpdate || !row}>
                    {num(row, 'IsApproved') === 1 ? 'Remove Approval' : 'Approve'}
                  </button>
                  <button type="button" className="btn" onClick={() => void saveFlag('IsFinished')} disabled={!LUpdate || !row}>
                    {num(row, 'IsFinished') === 1 ? 'Reopen Task' : 'Set as Finished'}
                  </button>
                  {confirm && <button type="button" className="btn btn-subtle" onClick={() => setConfirm(false)}>Keep</button>}
                  <button type="button" className={`btn${confirm ? ' btn-critical' : ''}`} title="Its tickets become unplanned" onClick={removeTask} disabled={!LDelete || !LTaskOpen}>
                    {confirm ? 'Confirm remove' : 'Remove'}
                  </button>
                </>
              ) : (
                <>
                  <button type="button" className="btn btn-accent" onClick={() => setPanel('plan')} disabled={!LUpdate || !row}>Set Plan</button>
                  {!LIsUnplanned && <button type="button" className="btn" onClick={() => void clearPlan(row)} disabled={!LUpdate || !isPlanned(row)}>Clear Plan</button>}
                </>
              )}
            </div>
            <RecordGrid columns={C_PLAN_COLUMNS[tab]} rows={rows} idField={idField} selected={num(row, idField)} language={listLanguage} cell={planCell}
              rowClass={tab === 'tasks' ? taskClass : undefined} loading={loading} onSelect={select} />
          </section>
          {!LIsUnplanned && (
            <section className="card cascade-pane" aria-label="Tickets">
              <div className="cascade-head">
                <h2 className="cascade-title">Tickets</h2>
                <span className="spacer" />
                <button type="button" className="btn" onClick={() => setPanel('planTicket')} disabled={!LUpdate || !ticket}>Set Plan</button>
                <button type="button" className="btn" onClick={() => void clearPlan(ticket)} disabled={!LUpdate || !isPlanned(ticket)}>Clear Plan</button>
              </div>
              <RecordGrid columns={C_PLAN_TICKET_COLUMNS} rows={tickets} idField="TicketSaleID" selected={num(ticket, 'TicketSaleID')} language={listLanguage} cell={planCell}
                loading={loading} onSelect={setTicketId} />
            </section>
          )}
        </div>
      </div>
      {renderPanel()}
    </div>
  );
}
