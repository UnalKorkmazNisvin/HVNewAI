import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { DateInput } from '../../components/DateInput';
import { can } from '../../lib/catalog';
import { cellText, num, type PaneColumn } from '../routes/cascade';
import { SimpleFormPanel } from '../routes/RecordFormPanel';
import { RecordGrid, exportGrid } from '../routes/RecordGrid';
import { choicesOf, isEntryOpen, isoDay, type Option } from '../routes/ticketSales';
import { isTaskClosed, taskClass, taskValues } from '../routes/transferPlans';
import type { CustomScreenProps } from '../types';
import {
  C_ARRIVAL,
  C_DEPARTURE,
  C_ENTITY_PLANS,
  C_ENTITY_PLAN_TASKS,
  C_NO_FILTER,
  C_PLANNING_CLOSED,
  C_TASK_COLUMNS,
  C_TYPE_SUB,
  C_VIEW_CHOICES,
  C_VIEW_LINES,
  C_VIEW_TASKS,
  buildMatrix,
  cellKey,
  clearBody,
  dayRequest,
  directionOf,
  filterLines,
  guestColumns,
  guestsRequest,
  keysOf,
  lineColumns,
  lineKey,
  lineOptions,
  planBody,
  planDayId,
  planTabs,
  planTaskFields,
  planningCell,
  planningTotals,
  routesOf,
  taskGuestsRequest,
  toggleKeys,
  type Matrix,
  type PlanEntry,
  type PlanFilter,
  type PlanTab,
} from './transferPlanning';

const C_NO_KEYS: ReadonlySet<string> = new Set<string>();
const C_NO_ENTRY: PlanEntry = { code: '', time: '', routeId: '0' };
const C_LOAD_FAILED = 'The list could not be loaded.';
const errorText = (E: unknown, ADefault: string) => (E instanceof ApiError ? E.message : ADefault);

/** operationplans (12247, 12249, 12252): yolcuların araçlara dağıtılması; ekranı kayıt türü seçer. */
export function TransferPlanningScreen(AProps: CustomScreenProps) {
  return <PlanningPage key={AProps.page.recordType} {...AProps} />;
}

interface SelectGridProps {
  label: string;
  columns: PaneColumn[];
  rows: EntityRow[];
  selected: ReadonlySet<string>;
  loading: boolean;
  onToggle(AKeys: string[]): void;
}

/** Birden çok satırın seçildiği tablo; başlıktaki kutu görünen satırların hepsini seçer. */
function SelectGrid({ label, columns, rows, selected, loading, onToggle }: SelectGridProps) {
  const LKeys = rows.map(lineKey);
  const LNumber = (C: PaneColumn) => (C.kind === 'integer' ? 'num' : '');
  return (
    <div className="table-wrap cascade-wrap">
      <table className="grid cascade-grid">
        <thead>
          <tr>
            <th>
              <input type="checkbox" aria-label={`Select all: ${label}`} disabled={rows.length === 0} checked={rows.length > 0 && LKeys.every((K) => selected.has(K))} onChange={() => onToggle(LKeys)} />
            </th>
            {columns.map((C) => <th key={C.field} className={LNumber(C)}>{C.title}</th>)}
          </tr>
        </thead>
        <tbody>
          {rows.length === 0 && <tr><td className="empty" colSpan={columns.length + 1}>{loading ? 'Loading…' : 'No records.'}</td></tr>}
          {rows.map((R) => {
            const LKey = lineKey(R);
            const LSelected = selected.has(LKey);
            return (
              <tr key={LKey} className={`row-link${LSelected ? ' selected' : ''}${isTaskClosed(R) ? ' row-muted' : ''}`} aria-selected={LSelected} onClick={() => onToggle([LKey])}>
                <td><input type="checkbox" aria-label="Select" checked={LSelected} readOnly tabIndex={-1} /></td>
                {columns.map((C) => <td key={C.field} className={LNumber(C)}>{planningCell(R, C)}</td>)}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

interface MatrixGridProps {
  matrix: Matrix;
  selected: ReadonlySet<string>;
  loading: boolean;
  onToggle(AKeys: string[]): void;
}

/** Otel x uçak: dolu hücreye, otele ya da uçağa tıklanarak seçilir. */
function MatrixGrid({ matrix, selected, loading, onToggle }: MatrixGridProps) {
  const LFilled = (AKeys: string[]) => AKeys.filter((K) => matrix.cells.has(K));
  return (
    <div className="table-wrap cascade-wrap">
      <table className="grid cascade-grid plan-matrix">
        <thead>
          <tr>
            <th>Hotel</th>
            {matrix.flights.map((F) => (
              <th key={F.key}>
                <button type="button" className="plan-head" onClick={() => onToggle(LFilled(matrix.hotels.map((H) => cellKey(H.key, F.key))))}>
                  {F.time}<br />{F.title}<br />{F.pax}
                </button>
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {matrix.hotels.length === 0 && <tr><td className="empty" colSpan={matrix.flights.length + 1}>{loading ? 'Loading…' : 'No records.'}</td></tr>}
          {matrix.hotels.map((H) => (
            <tr key={H.key}>
              <th scope="row">
                <button type="button" className="plan-head" title={H.region} onClick={() => onToggle(LFilled(matrix.flights.map((F) => cellKey(H.key, F.key))))}>
                  {H.name} <span className="muted">{H.className} | {H.pax}</span>
                </button>
              </th>
              {matrix.flights.map((F) => {
                const LCell = matrix.cells.get(cellKey(H.key, F.key));
                if (!LCell) return <td key={F.key} />;
                const LSelected = selected.has(LCell.key);
                return (
                  <td key={F.key} className={`${LSelected ? 'selected' : ''}${LCell.closed ? ' closed' : ''}`}>
                    <button type="button" className="plan-cell" aria-pressed={LSelected} onClick={() => onToggle([LCell.key])}>
                      <strong>{LCell.pax}</strong> {LCell.codes}
                      {LCell.codes !== '' && LCell.unplanned !== '' && <span className="muted"> + {LCell.unplanned}</span>}
                    </button>
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function PlanningPage({ page, formId, title, listLanguage }: CustomScreenProps) {
  const type = page.recordType;
  const { authorizedRequest } = useAuth();
  const { grants } = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const tabs = planTabs(type);
  const [choices, setChoices] = useState<EntityRow[]>([]);
  const [ready, setReady] = useState(false);
  const [day, setDay] = useState(() => isoDay(new Date()));
  /** Ekrandaki verinin günü; tarih alanı Refresh'i bekler. */
  const [shownDay, setShownDay] = useState('');
  const [lines, setLines] = useState<EntityRow[]>([]);
  const [tasks, setTasks] = useState<EntityRow[]>([]);
  const [filter, setFilter] = useState<PlanFilter>(C_NO_FILTER);
  const [tab, setTab] = useState<PlanTab>(tabs[0].key);
  /** Seçili satırların (type 1: hücrelerin) anahtarları; hepsi aynı yöndedir. */
  const [selected, setSelected] = useState(C_NO_KEYS);
  const [side, setSide] = useState(C_DEPARTURE);
  const [taskId, setTaskId] = useState(0);
  const [guests, setGuests] = useState<EntityRow[]>([]);
  const [picked, setPicked] = useState(C_NO_KEYS);
  const [entry, setEntry] = useState<PlanEntry>(C_NO_ENTRY);
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [editing, setEditing] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const gen = useRef(0);

  const load = useCallback(
    async (ADay: string) => {
      const LGen = ++gen.current;
      setLoading(true);
      setError('');
      setConfirm(false);
      try {
        const [LLines, LTasks] = await Promise.all([
          api.list(C_ENTITY_PLANS, dayRequest(type, C_VIEW_LINES, ADay, listLanguage)),
          api.list(C_ENTITY_PLAN_TASKS, dayRequest(type, C_VIEW_TASKS, ADay, listLanguage)),
        ]);
        if (LGen !== gen.current) return;
        setLines(LLines.items);
        setTasks(LTasks.items);
        setShownDay(ADay);
      } catch (E) {
        if (LGen !== gen.current) return;
        // Eksik veriyle plan gösterilmez.
        setLines([]);
        setTasks([]);
        setShownDay('');
        setError(errorText(E, C_LOAD_FAILED));
      } finally {
        if (LGen === gen.current) {
          setSelected(C_NO_KEYS);
          setPicked(C_NO_KEYS);
          setLoading(false);
        }
      }
    },
    [api, listLanguage, type],
  );

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_PLANS, { Language: listLanguage, Type: type, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setChoices(R.items);
        setReady(true);
        void load(isoDay(new Date()));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, C_LOAD_FAILED));
      });
    return () => {
      LAbort.abort();
      gen.current++;
    };
  }, [api, listLanguage, load, type]);

  const isTasks = tab === 'tasks';
  const isMatrix = tab === 'arrivals' || tab === 'departures';
  const direction = tab === 'pair' ? side : directionOf(tab);
  const shown = useMemo(() => filterLines(lines, filter), [lines, filter]);
  const tabLines = useMemo(() => (tab === 'pair' || isTasks ? shown : shown.filter((L) => num(L, 'Direction') === direction)), [shown, tab, isTasks, direction]);
  const matrix = useMemo(() => buildMatrix(isMatrix ? tabLines : []), [isMatrix, tabLines]);
  const chosen = useMemo(
    () => (isMatrix ? [...matrix.cells.values()].filter((C) => selected.has(C.key)).flatMap((C) => C.lines) : tabLines.filter((L) => num(L, 'Direction') === direction && selected.has(lineKey(L)))),
    [isMatrix, matrix, tabLines, selected, direction],
  );
  const task = tasks.find((T) => num(T, 'TransferTaskID') === taskId) ?? tasks[0];
  const shownTaskId = isTasks ? num(task, 'TransferTaskID') : 0;

  // Alttaki yolcular: görevin ya da seçili satırların yolcuları.
  useEffect(() => {
    setPicked(C_NO_KEYS);
    setGuests([]);
    if (shownDay === '' || (isTasks ? shownTaskId === 0 : chosen.length === 0)) return;
    const LAbort = new AbortController();
    const LKeys = new Set(keysOf(chosen));
    api
      .list(C_ENTITY_PLANS, isTasks ? taskGuestsRequest(type, shownDay, shownTaskId, listLanguage) : guestsRequest(type, shownDay, chosen, listLanguage), LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setGuests(isTasks ? R.items : R.items.filter((G) => LKeys.has(lineKey(G))));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, C_LOAD_FAILED));
      });
    return () => LAbort.abort();
  }, [api, type, shownDay, isTasks, shownTaskId, chosen, listLanguage, tasks]);

  async function run(AWork: () => Promise<unknown>, AFailed = 'The record could not be saved.') {
    setBusy(true);
    setError('');
    setStatus('');
    setConfirm(false);
    try {
      await AWork();
      await load(shownDay);
      setStatus('Saved.');
      setEntry((E) => ({ ...C_NO_ENTRY, routeId: E.routeId }));
    } catch (E) {
      setError(errorText(E, AFailed));
    } finally {
      setBusy(false);
    }
  }

  function toggle(AKeys: string[], ASide = direction) {
    // Gelen ve dönen yolcu aynı araca yazılmaz: öbür tarafta seçim yeniden başlar.
    setSelected((S) => toggleKeys(ASide === direction ? S : C_NO_KEYS, AKeys));
    setSide(ASide);
    setStatus('');
  }

  function openTab(ATab: PlanTab) {
    setTab(ATab);
    setSelected(C_NO_KEYS);
    setConfirm(false);
  }

  function changeFilter(AChange: Partial<PlanFilter>) {
    setFilter((F) => ({ ...F, ...AChange }));
    setSelected(C_NO_KEYS);
  }

  const pickedGuests = guests.filter((G) => picked.has(lineKey(G)));
  // Tek tek seçilen yolcuda sınırlar aranmaz.
  const target = pickedGuests.length > 0 ? pickedGuests : isTasks ? [] : chosen;
  const isPicked = pickedGuests.length > 0;
  const savePlan = (ABody: EntityRow) => void run(() => api.save(C_ENTITY_PLANS, planDayId(shownDay), ABody));
  const saveFlag = (AField: string) =>
    task && void run(() => api.save(C_ENTITY_PLAN_TASKS, num(task, 'TransferTaskID'), { Type: type, [AField]: 1 - num(task, AField), RowVersion: task.RowVersion }));

  function removeTask() {
    if (!confirm) setConfirm(true);
    else void run(() => api.remove(C_ENTITY_PLAN_TASKS, shownTaskId), 'The record could not be removed.');
  }

  const close = useCallback(() => setEditing(false), []);
  const LOpen = isEntryOpen(choices);
  const LIdle = !busy && !loading && shownDay !== '';
  const LUpdate = LIdle && LOpen && can(grants, formId, 'update');
  const LDelete = LIdle && LOpen && can(grants, formId, 'delete');
  const LTaskOpen = task !== undefined && !isTaskClosed(task);
  const select = (ALabel: string, AValue: string, AOptions: Option[], AChange: (AValue: string) => void, AAll = '-') => (
    <label className="reports-field">
      {ALabel}
      <select value={AValue} disabled={busy} onChange={(E) => AChange(E.target.value)}>
        <option value={AAll === '' ? '' : '0'}>-</option>
        {AOptions.map((O) => <option key={O.id} value={O.id}>{O.name}</option>)}
      </select>
    </label>
  );

  if (!ready) return error ? <div className="alert alert-critical" role="alert">{error}</div> : <p className="muted">Loading…</p>;
  const LColumns = lineColumns(type);
  const LFields = planTaskFields(choices);
  const sideGrid = (ASide: number, ATitle: string) => (
    <div className="cascade-column">
      <section className="card cascade-pane" aria-label={ATitle}>
        <div className="cascade-head">
          <h2 className="cascade-title">{ATitle}</h2>
          <span className="muted">{planningTotals(tabLines.filter((L) => num(L, 'Direction') === ASide))}</span>
        </div>
        <SelectGrid label={ATitle} columns={LColumns} rows={tabLines.filter((L) => num(L, 'Direction') === ASide)} selected={selected} loading={loading} onToggle={(K) => toggle(K, ASide)} />
      </section>
    </div>
  );
  return (
    <div className="cascade">
      {!LOpen && <p className="muted">{C_PLANNING_CLOSED}</p>}
      <form className="card reports-filters"
        onSubmit={(E: FormEvent) => {
          E.preventDefault();
          setStatus('');
          void load(day);
        }}>
        <div className="reports-fields">
          <label className="reports-field">
            Plan Date
            <DateInput value={day} onChange={setDay} disabled={busy} />
          </label>
          {type !== C_TYPE_SUB && select('Airport', filter.airportId, choicesOf(choices, 'Airport'), (airportId) => changeFilter({ airportId }))}
          {select('Region', filter.region, lineOptions(lines, 'RegionName', 'RegionName'), (region) => changeFilter({ region }), '')}
          {select('Operator', filter.operatorId, lineOptions(lines, 'OperatorID', 'OperatorCode'), (operatorId) => changeFilter({ operatorId }))}
          <label className="reports-field plan-check">
            <span><input type="checkbox" checked={filter.unplanned} onChange={(E) => changeFilter({ unplanned: E.target.checked })} /> Unplanned Only</span>
          </label>
        </div>
        <div className="reports-buttons">
          <strong>{isTasks ? `Tasks: ${tasks.length}` : planningTotals(tabLines)}</strong>
          <span className="spacer" />
          {status && <span className="muted nowrap" role="status">{status}</span>}
          <button type="button" className="btn" disabled={!LIdle || (isTasks ? tasks : tabLines).length === 0}
            onClick={() => exportGrid(title || 'Transfers', isTasks ? C_TASK_COLUMNS : LColumns, isTasks ? tasks : tabLines, isTasks ? ['State', 'FreeSeats'] : ['State'], planningCell, listLanguage)}>
            Excel
          </button>
          <button type="submit" className="btn" disabled={busy || loading || day === ''}>Refresh</button>
        </div>
      </form>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <section className="card plan-bar">
        <div className="panel-tabs" role="tablist">
          {tabs.map((T) => (
            <button key={T.key} type="button" role="tab" aria-selected={tab === T.key} className={`panel-tab${tab === T.key ? ' active' : ''}`} disabled={busy} onClick={() => openTab(T.key)}>{T.title}</button>
          ))}
        </div>
        <span className="spacer" />
        {isTasks ? (
          <>
            <button type="button" className="btn btn-accent" onClick={() => setEditing(true)} disabled={!LUpdate || !LTaskOpen}>Edit</button>
            <button type="button" className="btn" onClick={() => saveFlag('IsApproved')} disabled={!LUpdate || !task}>{num(task, 'IsApproved') === 1 ? 'Remove Approval' : 'Approve'}</button>
            <button type="button" className="btn" onClick={() => saveFlag('IsFinished')} disabled={!LUpdate || !task}>{num(task, 'IsFinished') === 1 ? 'Reopen Task' : 'Set as Finished'}</button>
            {confirm && <button type="button" className="btn btn-subtle" onClick={() => setConfirm(false)}>Keep</button>}
            <button type="button" className={`btn${confirm ? ' btn-critical' : ''}`} title="Its passengers become unplanned" onClick={removeTask} disabled={!LDelete || !LTaskOpen}>
              {confirm ? 'Confirm remove' : 'Remove'}
            </button>
          </>
        ) : (
          <>
            <input id="plan-code" aria-label="Plan No" placeholder="Automatic Code" maxLength={6} value={entry.code} disabled={!LUpdate} onChange={(E) => setEntry({ ...entry, code: E.target.value })} />
            <input id="plan-time" aria-label="Pick up time" placeholder="00:00" maxLength={5} value={entry.time} disabled={!LUpdate} onChange={(E) => setEntry({ ...entry, time: E.target.value })} />
            {type !== C_TYPE_SUB && (
              <select id="plan-route" aria-label="Route" value={entry.routeId} disabled={!LUpdate} onChange={(E) => setEntry({ ...entry, routeId: E.target.value })}>
                <option value="0">Route</option>
                {routesOf(choices, filter.airportId).map((O) => <option key={O.id} value={O.id}>{O.name}</option>)}
              </select>
            )}
            <button type="button" className="btn btn-accent" disabled={!LUpdate || target.length === 0} onClick={() => savePlan(planBody(type, target, entry, isPicked))}>Set Plan</button>
            <button type="button" className="btn" disabled={!LUpdate || !target.some((L) => num(L, 'TransferTaskID') > 0)} onClick={() => savePlan(clearBody(type, target))}>Clear Plan</button>
          </>
        )}
      </section>
      <div className="cascade-columns plan-columns" style={{ gridTemplateColumns: tab === 'pair' ? 'minmax(0, 1fr) minmax(0, 1fr)' : 'minmax(0, 1fr)' }}>
        {tab === 'pair' ? (
          <>
            {sideGrid(C_DEPARTURE, 'Departures')}
            {sideGrid(C_ARRIVAL, 'Arrivals')}
          </>
        ) : (
          <div className="cascade-column">
            <section className="card cascade-pane" aria-label={isTasks ? 'Tasks' : 'Plan'}>
              {isTasks ? (
                <RecordGrid columns={C_TASK_COLUMNS} rows={tasks} idField="TransferTaskID" selected={shownTaskId} language={listLanguage} cell={planningCell} rowClass={taskClass} loading={loading}
                  onSelect={(AId) => {
                    setTaskId(AId);
                    setConfirm(false);
                  }} />
              ) : isMatrix ? (
                <MatrixGrid matrix={matrix} selected={selected} loading={loading} onToggle={toggle} />
              ) : (
                <SelectGrid label="Plan" columns={LColumns} rows={tabLines} selected={selected} loading={loading} onToggle={toggle} />
              )}
            </section>
          </div>
        )}
      </div>
      {(isTasks || chosen.length > 0) && (
        <section className="card cascade-pane plan-guests" aria-label="Passengers">
          <div className="cascade-head"><h2 className="cascade-title">Passengers{guests.length > 0 ? `: ${guests.length}` : ''}</h2></div>
          <SelectGrid label="Passengers" columns={guestColumns(type)} rows={guests} selected={picked} loading={false} onToggle={(K) => setPicked((P) => toggleKeys(P, K))} />
        </section>
      )}
      {editing && task && (
        <SimpleFormPanel title="Edit" subtitle={`${cellText(task, 'TaskNo')} ${cellText(task, 'PlanCode')} | ${cellText(task, 'FlightCodes')}`} entity={C_ENTITY_PLAN_TASKS} id={num(task, 'TransferTaskID')}
          fields={LFields} first={taskValues(LFields, task, 0)} extra={{ Type: type, RowVersion: task.RowVersion }} onClose={close}
          onSaved={() => {
            close();
            void load(shownDay).then(() => setStatus('Saved.'));
          }} />
      )}
    </div>
  );
}
