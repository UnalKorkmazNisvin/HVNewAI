import { useCallback, useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi } from '../../api/entities';
import { can, C_GLYPH_REFRESH } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import {
  cellAction,
  cleanCode,
  defaultSeason,
  filterRows,
  listBody,
  matrixOf,
  parseMatrix,
  saveBody,
  seasonOptions,
  type MatrixData,
  type MatrixOption,
} from './matrix';
import type { CustomScreenProps } from '../types';

// Çok satırlı matriste (binlerce otel) tablo bu kadar satırla sınırlanır; gerisi aramayla bulunur.
const C_MAX_ROWS = 500;
const C_EMPTY: MatrixData = { operators: [], rows: [], seasons: [], hotels: [] };

interface EditCell {
  rowId: number;
  op: number;
  text: string;
}

const cellKey = (ARowId: number, AOp: number) => `${ARowId}:${AOp}`;

/**
 * Eşleştirme matrisi (masaüstü TfrmMappingMatrix): satırlar otel / oda / pansiyon, sütunlar operatörler, hücre o
 * operatördeki kod(lar). Hücreye tıklayınca (ya da Enter / yazmaya başlayınca) düzenlenir; Enter ya da hücreden
 * çıkmak kaydeder, Escape vazgeçer. Yeni kod POST, değişen PUT, boşaltılan DELETE. Düzenleme Create ya da Update
 * yetkisi ister (masaüstüyle aynı); son denetim sunucudadır.
 */
export function MappingMatrixScreen({ page, formId, listLanguage }: CustomScreenProps) {
  const info = matrixOf(page.entity);
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [data, setData] = useState<MatrixData>(C_EMPTY);
  const [hotels, setHotels] = useState<MatrixOption[]>([]);
  const [seasons, setSeasons] = useState<MatrixOption[] | null>(null);
  const [hotelId, setHotelId] = useState(0);
  const [seasonId, setSeasonId] = useState(0);
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [reload, setReload] = useState(0);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [edit, setEdit] = useState<EditCell | null>(null);
  const [saving, setSaving] = useState<Set<string>>(() => new Set());
  const editRef = useRef<EditCell | null>(null);
  editRef.current = edit;
  const canEdit = can(catalog.grants, formId, 'create') || can(catalog.grants, formId, 'update');
  const needsHotel = !!info?.hasFilters && hotelId === 0;

  useEffect(() => {
    if (!info) return;
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    setStatus('');
    setEdit(null);
    api
      .list(info.entity, listBody(info, listLanguage, { hotelId, seasonId }), LAbort.signal)
      .then((R) => {
        const LData = parseMatrix(R.items, info.codeList);
        setData(LData);
        // Oteller yalnızca otel seçilmemişken, sezonlar her yanıtta gelir; seçenekler bir kez doldurulur.
        if (LData.hotels.length > 0) setHotels(LData.hotels);
        if (info.hasFilters) {
          setSeasons((S) => {
            if (S) return S;
            setSeasonId(defaultSeason(LData.seasons));
            return seasonOptions(LData.seasons);
          });
        }
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The mappings could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
    // seasonId yalnızca otel seçiliyken sorguyu etkiler; ilk sezon ataması yeniden okuma gerektirmez.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, info, listLanguage, hotelId, needsHotel ? 0 : seasonId, reload]);

  const shown = useMemo(() => filterRows(data.rows, search), [data.rows, search]);
  const visible = shown.slice(0, C_MAX_ROWS);

  const commit = useCallback(
    async (ACell: EditCell) => {
      if (!info) return;
      const LRow = data.rows.find((R) => R.id === ACell.rowId);
      const LOperator = data.operators[ACell.op];
      if (!LRow || !LOperator) return;
      const LOld = LRow.cells[ACell.op];
      const LCode = cleanCode(ACell.text, info.codeList);
      const LAction = cellAction(LOld, LCode);
      if (LAction === 'none') return;
      const LKey = cellKey(ACell.rowId, ACell.op);
      setSaving((S) => new Set(S).add(LKey));
      setError('');
      setStatus('');
      try {
        let LMappsId = 0;
        if (LAction === 'delete') await api.remove(info.entity, LOld.mappsId);
        else LMappsId = await api.save(info.entity, LAction === 'update' ? LOld.mappsId : 0, saveBody(info, LOperator.id, LRow.id, LCode, { hotelId, seasonId }));
        setData((D) => ({
          ...D,
          rows: D.rows.map((R) =>
            R.id !== ACell.rowId ? R : { ...R, cells: R.cells.map((C, I) => (I === ACell.op ? { mappsId: LAction === 'delete' ? 0 : LMappsId || C.mappsId, code: LCode } : C)) },
          ),
        }));
        setStatus('Saved.');
        log.info('mapping saved', { entity: info.entity, action: LAction, row: LRow.id, operator: LOperator.id });
      } catch (E) {
        setError(E instanceof ApiError ? E.message : 'The code could not be saved.');
      } finally {
        setSaving((S) => {
          const LNext = new Set(S);
          LNext.delete(LKey);
          return LNext;
        });
      }
    },
    [api, data.operators, data.rows, info, hotelId, seasonId],
  );

  function startEdit(ARowId: number, AOp: number, AText?: string) {
    if (!canEdit || saving.has(cellKey(ARowId, AOp))) return;
    const LRow = data.rows.find((R) => R.id === ARowId);
    if (!LRow) return;
    const LCurrent = editRef.current;
    if (LCurrent && (LCurrent.rowId !== ARowId || LCurrent.op !== AOp)) void commit(LCurrent);
    setEdit({ rowId: ARowId, op: AOp, text: AText ?? LRow.cells[AOp].code });
  }

  function finishEdit(ASave: boolean) {
    const LCurrent = editRef.current;
    // Enter'dan sonra düzenleyici kaldırılırken gelen blur ikinci kez kaydetmesin.
    editRef.current = null;
    setEdit(null);
    if (ASave && LCurrent) void commit(LCurrent);
  }

  function cellKeyDown(AEvent: KeyboardEvent<HTMLTableCellElement>, ARowId: number, AOp: number) {
    if (AEvent.key === 'Enter' || AEvent.key === 'F2') {
      AEvent.preventDefault();
      startEdit(ARowId, AOp);
    } else if (AEvent.key.length === 1 && !AEvent.ctrlKey && !AEvent.metaKey && !AEvent.altKey) {
      AEvent.preventDefault();
      startEdit(ARowId, AOp, AEvent.key);
    } else if (AEvent.key === 'Delete' || AEvent.key === 'Backspace') {
      AEvent.preventDefault();
      const LRow = data.rows.find((R) => R.id === ARowId);
      if (canEdit && LRow && LRow.cells[AOp].code !== '') void commit({ rowId: ARowId, op: AOp, text: '' });
    }
  }

  function editorKeyDown(AEvent: KeyboardEvent<HTMLInputElement>) {
    if (AEvent.key === 'Enter') {
      AEvent.preventDefault();
      const LCell = AEvent.currentTarget.closest('td');
      finishEdit(true);
      LCell?.focus();
    } else if (AEvent.key === 'Escape') {
      AEvent.preventDefault();
      const LCell = AEvent.currentTarget.closest('td');
      finishEdit(false);
      LCell?.focus();
    }
  }

  function changeHotel(AValue: number) {
    if (edit) finishEdit(true);
    setHotelId(AValue);
  }

  function changeSeason(AValue: number) {
    if (edit) finishEdit(true);
    setSeasonId(AValue);
  }

  if (!info) return <p className="muted empty-note">This mapping screen is not available on the web yet.</p>;

  const countText = loading
    ? 'Loading…'
    : shown.length > C_MAX_ROWS
      ? `Showing ${C_MAX_ROWS} of ${shown.length}; search to narrow`
      : `${shown.length} record(s)`;

  return (
    <section className="card list-card matrix-card">
      <div className="list-toolbar">
        {info.hasFilters && (
          <>
            <label className="inline-field">
              <span>Hotel</span>
              <select aria-label="Hotel" value={hotelId} onChange={(E) => changeHotel(Number(E.target.value))} disabled={loading && hotels.length === 0}>
                <option value={0}>Select a hotel…</option>
                {hotels.map((H) => (
                  <option key={H.id} value={H.id}>{H.name}</option>
                ))}
              </select>
            </label>
            <label className="inline-field">
              <span>Season</span>
              <select aria-label="Season" value={seasonId} onChange={(E) => changeSeason(Number(E.target.value))}>
                {(seasons ?? seasonOptions([])).map((S) => (
                  <option key={S.id} value={S.id}>{S.name}</option>
                ))}
              </select>
            </label>
          </>
        )}
        <input className="search" type="search" placeholder="Search…" aria-label="Search" value={search} onChange={(E) => setSearch(E.target.value)} />
        <span className="muted nowrap">{countText}</span>
        <span className="spacer" />
        {status && <span className="muted nowrap" role="status">{status}</span>}
        <button type="button" className="btn" onClick={() => setReload((R) => R + 1)} disabled={loading || saving.size > 0}>
          <Glyph glyph={C_GLYPH_REFRESH} />
          Refresh
        </button>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {!canEdit && <p className="muted small matrix-note">You can view these codes but not change them.</p>}
      {canEdit && data.operators.length > 0 && (
        <p className="muted small matrix-note">
          Click a cell to type the code{info.codeList ? 's, separated with ";"' : ''}. Enter saves, Esc cancels, an emptied cell is deleted.
        </p>
      )}
      {needsHotel ? (
        <p className="muted empty-note">Select a hotel to see its rooms.</p>
      ) : (
        <div className="table-wrap matrix-wrap">
          <table className="grid matrix">
            <thead>
              <tr>
                <th className="matrix-name">{info.rowCaption}</th>
                <th className="matrix-code">{info.codeCaption}</th>
                {data.operators.map((O) => (
                  <th key={O.id} className="matrix-op">{O.code}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {!loading && visible.length === 0 && (
                <tr>
                  <td className="empty" colSpan={2 + data.operators.length}>{search ? 'No records match the search.' : 'No records.'}</td>
                </tr>
              )}
              {visible.map((R) => (
                <tr key={R.id}>
                  <td className="matrix-name" title={R.name}>{R.name}</td>
                  <td className="matrix-code">{R.code}</td>
                  {R.cells.map((C, I) => {
                    const LKey = cellKey(R.id, I);
                    const LEditing = edit && edit.rowId === R.id && edit.op === I;
                    const LSaving = saving.has(LKey);
                    return (
                      <td
                        key={LKey}
                        className={`matrix-cell${canEdit ? ' editable' : ''}${LSaving ? ' saving' : ''}`}
                        tabIndex={canEdit ? 0 : undefined}
                        aria-label={`${R.name}, ${data.operators[I]?.code ?? ''}`}
                        onClick={() => !LEditing && startEdit(R.id, I)}
                        onKeyDown={(E) => !LEditing && cellKeyDown(E, R.id, I)}
                      >
                        {LEditing ? (
                          <input
                            autoFocus
                            className="matrix-input"
                            value={edit.text}
                            onChange={(E) => setEdit({ ...edit, text: E.target.value })}
                            onBlur={() => finishEdit(true)}
                            onKeyDown={editorKeyDown}
                            aria-label={`Code for ${data.operators[I]?.code ?? ''}`}
                          />
                        ) : (
                          C.code
                        )}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}
