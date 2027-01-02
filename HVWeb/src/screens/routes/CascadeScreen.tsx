import { useCallback, useEffect, useMemo, useRef, useState, type KeyboardEvent, type ReactNode } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { can, C_GLYPH_ADD, C_GLYPH_DELETE, C_GLYPH_REFRESH } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { cellText, descendantsOf, displayText, isEditableKind, num, parentOf, parseCell, pickRow, type CascadeConfig, type PickerSpec, type Selection } from './cascade';
import { PickerPanel } from './PickerPanel';

/** Bir tablonun başlığı ile tablosu arasına konan ek alanlara (ör. dönem düzenleme) verilenler. */
export interface PaneExtraContext {
  selection: Selection;
  busy: boolean;
  canCreate: boolean;
  canUpdate: boolean;
  canDelete: boolean;
  /** Tabloyu yeniden okur ve ASelectId kaydını seçer. */
  reload(ASelectId: number): Promise<void>;
  /** Bütün tabloları yeniden okur; kök tablonun seçimi korunur. */
  refresh(): void;
  setError(AMessage: string): void;
  setStatus(AMessage: string): void;
}

interface CascadeScreenProps {
  config: CascadeConfig;
  formId: number;
  listLanguage: string;
  extras?: Record<number, (AContext: PaneExtraContext) => ReactNode>;
  /** Kayıtlar bu sistemde girilmiyor: ekleme, değiştirme ve silme kapalıdır. */
  readOnly?: boolean;
}

interface EditCell {
  pane: number;
  id: number;
  col: number;
  text: string;
}

/**
 * Basamaklı tablolar (Route settings, Region combinations): bir tabloda satır seçilince alttaki tablolar o satıra
 * göre okunur. Sayı ve süre hücreleri tıklayınca düzenlenir; Enter ya da hücreden çıkmak yalnızca o alanı kaydeder
 * (PUT), Esc vazgeçer. Ekleme seçim listesinden (POST), silme iki adımlı onayla (DELETE; sunucu bağlı kayıtları da
 * siler). Düğmeler Create / Update / Delete yetkisine bağlıdır; son denetim sunucudadır.
 */
export function CascadeScreen({ config, formId, listLanguage, extras, readOnly = false }: CascadeScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [rows, setRows] = useState<EntityRow[][]>(() => config.panes.map(() => []));
  const [selected, setSelected] = useState<number[]>(() => config.panes.map(() => -1));
  const [loading, setLoading] = useState<boolean[]>(() => config.panes.map(() => false));
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [edit, setEdit] = useState<EditCell | null>(null);
  const [savingCells, setSavingCells] = useState(0);
  const [otherCity, setOtherCity] = useState(false);
  const [picker, setPicker] = useState<{ pane: number; key: string; spec: PickerSpec } | null>(null);
  const [confirmDelete, setConfirmDelete] = useState(-1);
  const [deleting, setDeleting] = useState(false);
  const rowsRef = useRef<EntityRow[][]>(rows);
  const selRef = useRef<Selection>([]);
  const gens = useRef<number[]>(config.panes.map(() => 0));
  const editRef = useRef<EditCell | null>(null);
  editRef.current = edit;
  // reloadAfterSave tablolarında hücreler yazıldıkları sırayla gönderilir; tablo başına bekleyen kayıt sayısı.
  const saveChain = useRef<Promise<void>>(Promise.resolve());
  const queued = useRef<Record<number, number>>({});
  const loadPaneRef = useRef<(APane: number, ASelectId: number) => Promise<void>>(async () => {});
  const canCreate = !readOnly && can(catalog.grants, formId, 'create');
  const canUpdate = !readOnly && can(catalog.grants, formId, 'update');
  const canDelete = !readOnly && can(catalog.grants, formId, 'delete');

  const descendants = useMemo(() => config.panes.map((_, I) => descendantsOf(config, I)), [config]);

  // Tablonun satırları yazılır, altındaki tablolar boşaltılır.
  const setPaneRows = useCallback(
    (APane: number, ARows: EntityRow[]) => {
      rowsRef.current = rowsRef.current.map((R, I) => (I === APane ? ARows : descendants[APane].includes(I) ? [] : R));
      setRows(rowsRef.current);
    },
    [descendants],
  );

  // Satır seçimi: seçim kaydedilir, alt tablolar boşaltılır ve doğrudan alttaki tablolar okunur.
  const selectRow = useCallback(
    (APane: number, AIndex: number) => {
      const LRow = AIndex >= 0 ? rowsRef.current[APane][AIndex] : undefined;
      selRef.current = config.panes.map((_, I) => (I === APane ? LRow : descendants[APane].includes(I) ? undefined : selRef.current[I]));
      setSelected((S) => S.map((V, I) => (I === APane ? AIndex : descendants[APane].includes(I) ? -1 : V)));
      setConfirmDelete(-1);
      // loadPane aşağıda tanımlı ve bu işlevi çağırır; döngü ref üzerinden kurulur.
      config.panes.forEach((_, I) => {
        if (parentOf(config, I) === APane) void loadPaneRef.current(I, 0);
      });
    },
    [config, descendants],
  );

  const loadPane = useCallback(
    async (APane: number, ASelectId: number) => {
      // Bu tablo ve altındakiler için önceki isteklerin yanıtı artık uygulanmaz.
      const LAffected = [APane, ...descendants[APane]];
      for (const I of LAffected) gens.current[I]++;
      const LGen = gens.current[APane];
      setPaneRows(APane, []);
      selRef.current = config.panes.map((_, I) => (LAffected.includes(I) ? undefined : selRef.current[I]));
      setSelected((S) => S.map((V, I) => (LAffected.includes(I) ? -1 : V)));
      const LBody = config.listBody(APane, selRef.current, listLanguage);
      if (!LBody) return;
      setLoading((L) => L.map((V, I) => (I === APane ? true : V)));
      try {
        const LResult = await api.list(config.panes[APane].entity, LBody);
        if (LGen !== gens.current[APane]) return;
        setPaneRows(APane, LResult.items);
        selectRow(APane, pickRow(LResult.items, config.panes[APane].idField, ASelectId));
      } catch (E) {
        if (LGen !== gens.current[APane]) return;
        setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      } finally {
        if (LGen === gens.current[APane]) setLoading((L) => L.map((V, I) => (I === APane ? false : V)));
      }
    },
    [api, config, descendants, listLanguage, selectRow, setPaneRows],
  );

  loadPaneRef.current = loadPane;

  const roots = useMemo(() => config.panes.map((_, I) => I).filter((I) => parentOf(config, I) < 0), [config]);

  useEffect(() => {
    setError('');
    for (const R of roots) void loadPane(R, 0);
  }, [loadPane, roots]);

  function refresh() {
    setError('');
    setStatus('');
    for (const R of roots) void loadPane(R, num(selRef.current[R], config.panes[R].idField));
  }

  // Satırlar seçim ve alt tablolar korunarak yenilenir.
  async function refreshRows(APane: number) {
    const LBody = config.listBody(APane, selRef.current, listLanguage);
    if (!LBody) return;
    const LGen = gens.current[APane];
    const LResult = await api.list(config.panes[APane].entity, LBody);
    // Bu arada başka kontrat seçildiyse ya da yeni bir hücre kaydedildiyse yanıt atılır.
    if (LGen !== gens.current[APane] || (queued.current[APane] ?? 0) > 0) return;
    const LSelected = num(selRef.current[APane], config.panes[APane].idField);
    rowsRef.current = rowsRef.current.map((P, I) => (I === APane ? LResult.items : P));
    setRows(rowsRef.current);
    const LIndex = pickRow(LResult.items, config.panes[APane].idField, LSelected);
    selRef.current = config.panes.map((_, I) => (I === APane ? LResult.items[LIndex] : selRef.current[I]));
    setSelected((S) => S.map((V, I) => (I === APane ? LIndex : V)));
  }

  function commit(ACell: EditCell): Promise<void> {
    if (!config.panes[ACell.pane].reloadAfterSave) return saveCell(ACell);
    queued.current[ACell.pane] = (queued.current[ACell.pane] ?? 0) + 1;
    const LRun = saveChain.current
      .then(() => saveCell(ACell))
      .then(() => {
        queued.current[ACell.pane]--;
        return queued.current[ACell.pane] === 0 ? refreshRows(ACell.pane) : undefined;
      })
      .catch((E) => setError(E instanceof ApiError ? E.message : 'The list could not be loaded.'));
    saveChain.current = LRun;
    return LRun;
  }

  async function saveCell(ACell: EditCell) {
    const LPane = config.panes[ACell.pane];
    const LColumn = LPane.columns[ACell.col];
    const LRow = rowsRef.current[ACell.pane].find((R) => num(R, LPane.idField) === ACell.id);
    if (!LRow || !LColumn) return;
    if (ACell.text.trim() === cellText(LRow, LColumn.field)) return;
    const LValue = parseCell(LColumn.kind, ACell.text);
    if (!LValue.ok) {
      setError(LValue.message);
      return;
    }
    if (LValue.shown === cellText(LRow, LColumn.field)) return;
    setError('');
    setStatus('');
    setSavingCells((N) => N + 1);
    try {
      // Yalnızca değişen alan gönderilir: Crud yordamı UPDATE'te gönderilmeyen alanları korur.
      await api.save(LPane.entity, ACell.id, { [LColumn.field]: LValue.value });
      // Yalnızca bu tablonun satırı güncellenir; alt tablolar (setPaneRows'un aksine) korunur.
      rowsRef.current = rowsRef.current.map((P, I) =>
        I !== ACell.pane ? P : P.map((R) => (num(R, LPane.idField) === ACell.id ? { ...R, [LColumn.field]: LValue.shown } : R)),
      );
      setRows(rowsRef.current);
      setStatus('Saved.');
      log.info('route cell saved', { entity: LPane.entity, id: ACell.id, field: LColumn.field });
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The value could not be saved.');
    } finally {
      setSavingCells((N) => N - 1);
    }
  }

  function startEdit(APane: number, AIndex: number, ACol: number, AText?: string) {
    const LPane = config.panes[APane];
    const LRow = rowsRef.current[APane][AIndex];
    if (!canUpdate || !LRow || !isEditableKind(LPane.columns[ACol].kind)) return;
    if (selected[APane] !== AIndex) selectRow(APane, AIndex);
    setEdit({ pane: APane, id: num(LRow, LPane.idField), col: ACol, text: AText ?? cellText(LRow, LPane.columns[ACol].field) });
  }

  function finishEdit(ASave: boolean) {
    const LCurrent = editRef.current;
    editRef.current = null;
    setEdit(null);
    if (ASave && LCurrent) void commit(LCurrent);
  }

  function editorKeyDown(AEvent: KeyboardEvent<HTMLInputElement>) {
    if (AEvent.key !== 'Enter' && AEvent.key !== 'Escape') return;
    AEvent.preventDefault();
    const LCell = AEvent.currentTarget.closest('td');
    finishEdit(AEvent.key === 'Enter');
    LCell?.focus();
  }

  function cellKeyDown(AEvent: KeyboardEvent<HTMLTableCellElement>, APane: number, AIndex: number, ACol: number) {
    if (AEvent.key === 'Enter' || AEvent.key === 'F2') {
      AEvent.preventDefault();
      startEdit(APane, AIndex, ACol);
    } else if (AEvent.key.length === 1 && /[\d:.,]/.test(AEvent.key) && !AEvent.ctrlKey && !AEvent.metaKey) {
      AEvent.preventDefault();
      startEdit(APane, AIndex, ACol, AEvent.key);
    }
  }

  function openPicker(APane: number, AKey: string) {
    setError('');
    setStatus('');
    const LDirect = config.directAdd?.(APane, AKey, selRef.current);
    if (LDirect) {
      void addDirect(APane, LDirect);
      return;
    }
    const LSpec = config.picker(APane, AKey, selRef.current, otherCity);
    if (LSpec) setPicker({ pane: APane, key: AKey, spec: LSpec });
  }

  async function addPicked(AId: number) {
    if (!picker) return;
    const LPane = picker.pane;
    const LNewId = await api.save(config.panes[LPane].entity, 0, config.addBody(LPane, picker.key, selRef.current, AId));
    log.info('route record added', { entity: config.panes[LPane].entity, id: LNewId });
    setPicker(null);
    setStatus('Saved.');
    await loadPane(LPane, LNewId);
  }

  async function addDirect(APane: number, ABody: EntityRow) {
    setDeleting(true);
    try {
      const LNewId = await api.save(config.panes[APane].entity, 0, ABody);
      log.info('record added', { entity: config.panes[APane].entity, id: LNewId });
      setStatus('Saved.');
      await loadPane(APane, LNewId);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be added.');
    } finally {
      setDeleting(false);
    }
  }

  async function removeSelected(APane: number) {
    const LRow = selRef.current[APane];
    if (!LRow) return;
    if (confirmDelete !== APane) {
      setConfirmDelete(APane);
      return;
    }
    setDeleting(true);
    setError('');
    try {
      await api.remove(config.panes[APane].entity, num(LRow, config.panes[APane].idField));
      if (config.panes[APane].refreshAfterDelete) refresh();
      else await loadPane(APane, 0);
      setStatus('Removed.');
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be removed.');
    } finally {
      setDeleting(false);
      setConfirmDelete(-1);
    }
  }

  const busy = loading.some(Boolean) || savingCells > 0 || deleting;

  function renderPane(APane: number) {
    const LPane = config.panes[APane];
    const LRows = rows[APane];
    const LParentMissing = parentOf(config, APane) >= 0 && config.listBody(APane, selRef.current, listLanguage) === null;
    const LAddSpec = (AKey: string) => config.directAdd?.(APane, AKey, selRef.current) ?? config.picker(APane, AKey, selRef.current, otherCity);
    return (
      <section key={APane} className="card cascade-pane" aria-label={LPane.title} style={LPane.grow ? { flex: LPane.grow } : undefined}>
        <div className="cascade-head">
          <h2 className="cascade-title">{LPane.title}</h2>
          <span className="muted small nowrap">{loading[APane] ? 'Loading…' : LParentMissing ? '' : `${LRows.length}`}</span>
          <span className="spacer" />
          {config.otherCityPane === APane && canCreate && (
            <label className="check small">
              <input type="checkbox" checked={otherCity} onChange={(E) => setOtherCity(E.target.checked)} disabled={!LAddSpec('add')} />
              Different city
            </label>
          )}
          {LPane.canDelete && canDelete && (
            <>
              {confirmDelete === APane && (
                <button type="button" className="btn btn-subtle" onClick={() => setConfirmDelete(-1)} disabled={deleting}>Keep</button>
              )}
              <button
                type="button"
                className={`btn${confirmDelete === APane ? ' btn-critical' : ''}`}
                onClick={() => void removeSelected(APane)}
                disabled={busy || selected[APane] < 0}
                title="Removes the selected row (with its sub regions and hotels)"
              >
                <Glyph glyph={C_GLYPH_DELETE} />
                {confirmDelete === APane ? 'Confirm remove' : 'Remove'}
              </button>
            </>
          )}
          {canCreate &&
            (LPane.adds ?? []).map((A) => (
              <button key={A.key} type="button" className="btn" onClick={() => openPicker(APane, A.key)} disabled={busy || !LAddSpec(A.key)}>
                <Glyph glyph={C_GLYPH_ADD} />
                {A.label}
              </button>
            ))}
        </div>
        {extras?.[APane]?.({
          selection: selRef.current,
          busy,
          canCreate,
          canUpdate,
          canDelete,
          reload: (ASelectId) => loadPane(APane, ASelectId),
          refresh,
          setError,
          setStatus,
        })}
        <div className="table-wrap cascade-wrap">
          <table className="grid cascade-grid">
            <thead>
              <tr>
                {LPane.columns.map((C) => (
                  <th key={C.field} className={isEditableKind(C.kind) ? 'num' : ''}>{C.title}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {!loading[APane] && LRows.length === 0 && (
                <tr>
                  <td className="empty" colSpan={LPane.columns.length}>{LParentMissing ? 'Select a row above.' : 'No records.'}</td>
                </tr>
              )}
              {LRows.map((R, I) => {
                const LId = num(R, LPane.idField);
                return (
                  <tr key={`${LId}-${I}`} className={`row-link${selected[APane] === I ? ' selected' : ''}`} onClick={() => selected[APane] !== I && selectRow(APane, I)} aria-selected={selected[APane] === I}>
                    {LPane.columns.map((C, ACol) => {
                      const LEditing = edit && edit.pane === APane && edit.id === LId && edit.col === ACol;
                      const LEditable = canUpdate && isEditableKind(C.kind);
                      return (
                        <td
                          key={C.field}
                          className={`${isEditableKind(C.kind) ? 'num' : ''}${LEditable ? ' editable' : ''}${LEditing ? ' editing' : ''}`}
                          tabIndex={LEditable ? 0 : undefined}
                          onClick={(E) => {
                            if (!LEditable || LEditing) return;
                            E.stopPropagation();
                            startEdit(APane, I, ACol);
                          }}
                          onKeyDown={(E) => LEditable && !LEditing && cellKeyDown(E, APane, I, ACol)}
                        >
                          {LEditing ? (
                            <input
                              autoFocus
                              className="cascade-input"
                              value={edit.text}
                              aria-label={C.title}
                              onChange={(E) => setEdit({ ...edit, text: E.target.value })}
                              onBlur={() => finishEdit(true)}
                              onKeyDown={editorKeyDown}
                            />
                          ) : (
                            displayText(R, C)
                          )}
                        </td>
                      );
                    })}
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </section>
    );
  }

  return (
    <div className="cascade">
      <div className="cascade-toolbar">
        {canUpdate && config.panes.some((P) => P.columns.some((C) => isEditableKind(C.kind))) && <span className="muted small">Click a number or duration to change it. Enter saves, Esc cancels.</span>}
        <span className="spacer" />
        {status && <span className="muted nowrap" role="status">{status}</span>}
        <button type="button" className="btn" onClick={refresh} disabled={busy}>
          <Glyph glyph={C_GLYPH_REFRESH} />
          Refresh
        </button>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="cascade-columns" style={{ gridTemplateColumns: config.layout.map((_, I) => `minmax(0, ${config.columnShares?.[I] ?? 1}fr)`).join(' ') }}>
        {config.layout.map((ACol, I) => (
          <div key={I} className="cascade-column">
            {ACol.map((P) => renderPane(P))}
          </div>
        ))}
      </div>
      {picker && (
        <PickerPanel
          spec={picker.spec}
          listLanguage={listLanguage}
          existing={new Set(picker.spec.excludeExisting ? rows[picker.pane].map((R) => num(R, config.panes[picker.pane].keyField)) : [])}
          onPick={addPicked}
          onClose={() => setPicker(null)}
        />
      )}
    </div>
  );
}
