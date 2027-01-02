import { useCallback, useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_REFRESH, C_GLYPH_SAVE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import {
  addDays,
  C_DAY_COUNT,
  C_STATE_OPEN,
  C_STATE_STOPPED,
  C_WEEK_DAY_NAMES,
  dayHeader,
  parseStops,
  stopsFilter,
  todayIso,
  toggleBody,
  weekDaysBody,
  weekDaysFlags,
  type StopRow,
} from './stops';
import type { CustomScreenProps } from '../types';
import { DateInput } from '../../components/DateInput';

const C_ENTITY_STOPS = 'stops';
const C_SHORT_DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/**
 * Satış Parametreleri (masaüstü TfrmSalesParameters): başlama tarihinden itibaren 21 günlük tur x gün tablosu. Gün
 * hücresine tıklamak (ya da boşluk / Enter) o günün satışını durdurur ya da açar; yeşil turun çalıştığı gün, kırmızı
 * satışı durdurulmuş gün. Soldaki haftanın günleri seçili turun kartındaki çalışma günleridir; Update kartın WeekDays
 * alanına yazar. İkisi de Create yetkisi ister (masaüstüyle aynı).
 */
export function SalesParametersScreen({ formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [dateFrom, setDateFrom] = useState(todayIso());
  const [firstDay, setFirstDay] = useState(todayIso());
  const [rows, setRows] = useState<StopRow[]>([]);
  const [selectedId, setSelectedId] = useState(0);
  const [weekDays, setWeekDays] = useState<boolean[]>(weekDaysFlags(''));
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [reload, setReload] = useState(0);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const canChange = can(catalog.grants, formId, 'create');
  const selectedRef = useRef(0);
  selectedRef.current = selectedId;

  useEffect(() => {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(dateFrom)) return;
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    api
      .list(C_ENTITY_STOPS, stopsFilter(listLanguage, dateFrom), LAbort.signal)
      .then((R) => {
        const LData = parseStops(R.items);
        setRows(LData.rows);
        setFirstDay(LData.dateFrom || dateFrom);
        // Seçili tur korunur; yoksa ilk tur seçilir.
        const LKeep = LData.rows.find((S) => S.excursionId === selectedRef.current) ?? LData.rows[0];
        setSelectedId(LKeep?.excursionId ?? 0);
        setWeekDays(weekDaysFlags(LKeep?.weekDays ?? ''));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The sales parameters could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, dateFrom, reload]);

  // Kayıttan sonra yalnızca o turun satırı yeniden okunur.
  const reloadRow = useCallback(
    async (AExcursionId: number) => {
      const LResult = await api.list(C_ENTITY_STOPS, stopsFilter(listLanguage, firstDay, AExcursionId));
      const LRow = parseStops(LResult.items).rows[0];
      if (!LRow) return;
      setRows((R) => R.map((S) => (S.excursionId === AExcursionId ? LRow : S)));
      if (AExcursionId === selectedRef.current) setWeekDays(weekDaysFlags(LRow.weekDays));
    },
    [api, listLanguage, firstDay],
  );

  async function save(AExcursionId: number, ABody: Record<string, unknown>, AWhat: string) {
    setBusy(true);
    setError('');
    setStatus('');
    try {
      await api.save(C_ENTITY_STOPS, 0, ABody);
      setStatus('Saved.');
      log.info('stops saved', { excursion: AExcursionId, what: AWhat });
      await reloadRow(AExcursionId);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The change could not be saved.');
    } finally {
      setBusy(false);
    }
  }

  function selectRow(ARow: StopRow) {
    setSelectedId(ARow.excursionId);
    setWeekDays(weekDaysFlags(ARow.weekDays));
  }

  function toggle(ARow: StopRow, ADay: number) {
    if (!canChange || busy) return;
    selectRow(ARow);
    void save(ARow.excursionId, toggleBody(ARow.excursionId, firstDay, ADay), 'day');
  }

  function cellKeyDown(AEvent: KeyboardEvent<HTMLTableCellElement>, ARow: StopRow, ADay: number) {
    if (AEvent.key === ' ' || AEvent.key === 'Enter') {
      AEvent.preventDefault();
      toggle(ARow, ADay);
    }
  }

  const days = useMemo(() => Array.from({ length: C_DAY_COUNT }, (_, I) => ({ iso: addDays(firstDay, I), ...dayHeader(addDays(firstDay, I)) })), [firstDay]);
  const selected = rows.find((R) => R.excursionId === selectedId);

  return (
    <div className="stops">
      <aside className="card stops-side">
        <div className="field">
          <label htmlFor="stops-from">Begin Date</label>
          <DateInput id="stops-from" value={dateFrom} disabled={busy} onChange={setDateFrom} />
        </div>
        <fieldset className="field check-list">
          <legend>Weekdays{selected ? ` – ${selected.name}` : ''}</legend>
          {C_WEEK_DAY_NAMES.map((N, I) => (
            <label key={N} className="check">
              <input
                type="checkbox"
                checked={weekDays[I]}
                disabled={!selected || !canChange || busy}
                onChange={(E) => setWeekDays((W) => W.map((V, J) => (J === I ? E.target.checked : V)))}
              />
              {N}
            </label>
          ))}
        </fieldset>
        {canChange && (
          <button type="button" className="btn btn-accent" disabled={!selected || busy} onClick={() => selected && void save(selected.excursionId, weekDaysBody(selected.excursionId, weekDays), 'weekdays')}>
            <Glyph glyph={C_GLYPH_SAVE} />
            Update
          </button>
        )}
        <div className="stops-legend small muted">
          <span><i className="stops-swatch open" /> Tour runs</span>
          <span><i className="stops-swatch stopped" /> Sales stopped</span>
        </div>
      </aside>
      <section className="card list-card stops-main">
        <div className="list-toolbar">
          <span className="muted nowrap">{loading ? 'Loading…' : `${rows.length} tour(s)`}</span>
          {canChange && <span className="muted small">Click a day to stop or reopen its sales.</span>}
          <span className="spacer" />
          {status && <span className="muted nowrap" role="status">{status}</span>}
          <button type="button" className="btn" onClick={() => setReload((R) => R + 1)} disabled={loading || busy}>
            <Glyph glyph={C_GLYPH_REFRESH} />
            Refresh
          </button>
        </div>
        {error && <div className="alert alert-critical" role="alert">{error}</div>}
        <div className="table-wrap stops-wrap">
          <table className="grid stops-grid">
            <thead>
              <tr>
                <th rowSpan={2} className="stops-name">Name of Tour</th>
                <th rowSpan={2} className="stops-id">Record Id</th>
                {days.map((D) => (
                  <th key={D.iso} className="stops-day">{D.label}</th>
                ))}
              </tr>
              <tr>
                {days.map((D) => (
                  <th key={D.iso} className={`stops-day${D.weekDay >= 5 ? ' weekend' : ''}`}>{C_SHORT_DAYS[D.weekDay]}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {!loading && rows.length === 0 && (
                <tr>
                  <td className="empty" colSpan={2 + C_DAY_COUNT}>No tours.</td>
                </tr>
              )}
              {rows.map((R) => (
                <tr key={R.excursionId} className={`row-link${R.excursionId === selectedId ? ' selected' : ''}`} onClick={() => selectRow(R)}>
                  <td className="stops-name" title={R.code}>{R.name}</td>
                  <td className="stops-id">{R.excursionId}</td>
                  {days.map((D, I) => {
                    const LState = R.cells.charAt(I);
                    const LClass = LState === C_STATE_STOPPED ? ' stopped' : LState === C_STATE_OPEN ? ' open' : '';
                    return (
                      <td
                        key={D.iso}
                        className={`stops-cell${LClass}${canChange ? ' editable' : ''}`}
                        tabIndex={canChange ? 0 : undefined}
                        aria-label={`${R.name}, ${D.iso}: ${LState === C_STATE_STOPPED ? 'sales stopped' : LState === C_STATE_OPEN ? 'tour runs' : 'no tour'}`}
                        onClick={(E) => {
                          E.stopPropagation();
                          toggle(R, I);
                        }}
                        onKeyDown={(E) => cellKeyDown(E, R, I)}
                      >
                        {LState === C_STATE_STOPPED ? 'Stop' : ''}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
}
