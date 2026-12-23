import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import {
  can,
  C_GLYPH_ADD,
  C_GLYPH_CHEVRON_DOWN,
  C_GLYPH_CHEVRON_UP,
  C_GLYPH_CLOSE,
  C_GLYPH_DELETE,
  C_GLYPH_REFRESH,
} from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { uiText } from '../../lib/uiTexts';
import { C_NUMBER_COLUMNS, cellText, num, type CascadeConfig, type PickerSpec, type Selection } from './cascade';
import { NumberCells } from './NumberCells';
import { PickerPanel } from './PickerPanel';
import { C_HOTELS, C_OWNERS, C_REGIONS, C_SUBREGIONS } from './routeSettings';
import {
  buildRouteTree,
  findItem,
  hotelsOf,
  nameOrId,
  searchRows,
  selectionOf,
  visibleItems,
  type TreeItem,
  type TreeSelection,
} from './routeTree';

interface RouteTreeScreenProps {
  config: CascadeConfig;
  formId: number;
  listLanguage: string;
}

/** Silinmesi sorulan satır. */
interface RemoveAsk {
  pane: number;
  id: number;
  name: string;
}

// Otel tablosunda zone yoktur (masaüstü ile aynı).
const C_HOTEL_COLUMNS = C_NUMBER_COLUMNS.slice(0, 5);
const C_NO_ROWS: EntityRow[] = [];

/**
 * Rota Ayarları: solda rotalar, ortada bölge ve alt bölge ağacı, sağda seçili satırın otelleri. Seçili satırın
 * sayıları yerinde değiştirilir ve yalnızca değişen alan kaydedilir (PUT). Ekleme seçim listesinden (POST), silme
 * onayla (DELETE; sunucu bağlı kayıtları da siler). Düğmeler Create / Update / Delete yetkisine bağlıdır.
 */
export function RouteTreeScreen({ config, formId, listLanguage }: RouteTreeScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [owners, setOwners] = useState<EntityRow[]>([]);
  const [ownerId, setOwnerId] = useState(0);
  const [ownerSearch, setOwnerSearch] = useState('');
  const [regions, setRegions] = useState<EntityRow[]>([]);
  const [subRegions, setSubRegions] = useState<EntityRow[]>([]);
  /** null: henüz okunmadı. */
  const [hotels, setHotels] = useState<EntityRow[] | null>(null);
  const [collapsed, setCollapsed] = useState<ReadonlySet<number>>(new Set());
  const [selection, setSelection] = useState<TreeSelection | null>(null);
  const [hotelId, setHotelId] = useState(0);
  const [hotelSearch, setHotelSearch] = useState('');
  const [focusField, setFocusField] = useState('');
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(0);
  const [removing, setRemoving] = useState(false);
  const [ask, setAsk] = useState<RemoveAsk | null>(null);
  const [otherCity, setOtherCity] = useState(false);
  const [picker, setPicker] = useState<{ pane: number; spec: PickerSpec; selection: Selection } | null>(null);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  // Rota değişince ya da yeniden okununca önceki isteklerin yanıtı uygulanmaz.
  const generation = useRef(0);
  const canCreate = can(catalog.grants, formId, 'create');
  const canUpdate = can(catalog.grants, formId, 'update');
  const canDelete = can(catalog.grants, formId, 'delete');

  // Tablo gövdeleri otomatik çevrilmez (uiTextDom); oradaki metinler burada çevrilir.
  const tr = useCallback((AText: string) => uiText(catalog.uiTexts, AText), [catalog.uiTexts]);
  const labels = useMemo(() => C_NUMBER_COLUMNS.map((C) => tr(C.title)), [tr]);

  const loadOwners = useCallback(
    async (ASignal?: AbortSignal) => {
      const LResult = await api.list('routeregions', config.listBody(C_OWNERS, [], listLanguage) ?? {}, ASignal);
      setOwners(LResult.items);
      setOwnerId((I) => (LResult.items.some((R) => num(R, 'OwnerID') === I) ? I : num(LResult.items[0], 'OwnerID')));
      return LResult.items.length;
    },
    [api, config, listLanguage],
  );

  useEffect(() => {
    const LAbort = new AbortController();
    loadOwners(LAbort.signal)
      .then((ACount) => ACount === 0 && setLoading(false))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
        setLoading(false);
      });
    return () => LAbort.abort();
  }, [loadOwners]);

  /** Rotanın üç listesi. Yeniden okumada eski satırlar yenileri gelene kadar ekranda kalır. */
  const loadRoute = useCallback(
    async (AOwnerId: number) => {
      const LGeneration = ++generation.current;
      const LCurrent = () => LGeneration === generation.current;
      const LBody: ListRequest | null = config.listBody(C_REGIONS, [{ OwnerID: AOwnerId }], listLanguage);
      if (!LBody) return;
      setLoading(true);
      const LTree = Promise.all([api.list('routeregions', LBody), api.list('routesubregions', LBody)]).then(([R, S]) => {
        if (!LCurrent()) return;
        setRegions(R.items);
        setSubRegions(S.items);
      });
      // Oteller en uzun listedir (bir rotada 1.300'e kadar); ağaç onu beklemeden görünür.
      const LHotels = api.list('routehotels', LBody).then((H) => {
        if (LCurrent()) setHotels(H.items);
      });
      const LResults = await Promise.allSettled([LTree, LHotels]);
      if (!LCurrent()) return;
      const LFailed = LResults.find((R) => R.status === 'rejected');
      if (LFailed) setError(LFailed.reason instanceof ApiError ? LFailed.reason.message : 'The list could not be loaded.');
      setLoading(false);
    },
    [api, config, listLanguage],
  );

  useEffect(() => {
    setRegions([]);
    setSubRegions([]);
    setHotels(null);
    setCollapsed(new Set());
    setSelection(null);
    setHotelId(0);
    setHotelSearch('');
    setAsk(null);
    if (ownerId > 0) void loadRoute(ownerId);
  }, [ownerId, loadRoute]);

  const tree = useMemo(() => buildRouteTree(regions, subRegions, hotels ?? C_NO_ROWS), [regions, subRegions, hotels]);
  const items = useMemo(() => visibleItems(tree, collapsed), [tree, collapsed]);
  const current = useMemo(() => findItem(tree, selection), [tree, selection]);
  const allHotels = useMemo(() => hotelsOf(hotels ?? C_NO_ROWS, current), [hotels, current]);
  const shownHotels = useMemo(() => searchRows(allHotels, ['HotelName'], hotelSearch), [allHotels, hotelSearch]);
  const shownOwners = useMemo(() => searchRows(owners, ['OwnerName', 'OwnerCode'], ownerSearch), [owners, ownerSearch]);
  const owner = owners.find((R) => num(R, 'OwnerID') === ownerId);
  const ownerAt = owners.findIndex((R) => num(R, 'OwnerID') === ownerId);
  const busy = loading || removing || saving > 0;

  function clearMessages() {
    setError('');
    setStatus('');
  }

  function selectOwner(AId: number) {
    clearMessages();
    setOwnerId(AId);
  }

  function selectItem(AItem: TreeItem, AField = '') {
    const LSelection = selectionOf(AItem);
    setFocusField(AField);
    setAsk(null);
    if (selection?.kind === LSelection.kind && selection.id === LSelection.id) return;
    setSelection(LSelection);
    setHotelId(0);
    setHotelSearch('');
  }

  function moveItem(ADirection: number, AField: string) {
    const LAt = items.findIndex((I) => {
      const LSelection = selectionOf(I);
      return LSelection.kind === selection?.kind && LSelection.id === selection.id;
    });
    // Kaydı olmayan bölge satırının sayıları yoktur, atlanır.
    let LTo = LAt + ADirection;
    while (items[LTo]?.kind === 'region' && items[LTo].region.id === 0) LTo += ADirection;
    if (LAt >= 0 && items[LTo]) selectItem(items[LTo], AField);
  }

  function selectHotel(AId: number, AField = '') {
    setFocusField(AField);
    setAsk(null);
    setHotelId(AId);
  }

  function moveHotel(ADirection: number, AField: string) {
    const LNext = shownHotels[shownHotels.findIndex((R) => num(R, 'RouteHotelsID') === hotelId) + ADirection];
    if (LNext) selectHotel(num(LNext, 'RouteHotelsID'), AField);
  }

  function toggle(ARegionId: number) {
    setCollapsed((S) => {
      const LNext = new Set(S);
      if (!LNext.delete(ARegionId)) LNext.add(ARegionId);
      return LNext;
    });
  }

  function refresh() {
    clearMessages();
    loadOwners().catch((E) => setError(E instanceof ApiError ? E.message : 'The list could not be loaded.'));
    if (ownerId > 0) void loadRoute(ownerId);
  }

  async function saveCell(APane: number, AId: number, AField: string, AValue: number | string, AShown: string): Promise<boolean> {
    const LPane = config.panes[APane];
    clearMessages();
    setSaving((N) => N + 1);
    try {
      // Yalnızca değişen alan gönderilir: Crud yordamı UPDATE'te gönderilmeyen alanları korur.
      await api.save(LPane.entity, AId, { [AField]: AValue });
      const LApply = (ARows: EntityRow[]) => ARows.map((R) => (num(R, LPane.idField) === AId ? { ...R, [AField]: AShown } : R));
      if (APane === C_REGIONS) setRegions(LApply);
      else if (APane === C_SUBREGIONS) setSubRegions(LApply);
      else setHotels((H) => H && LApply(H));
      setStatus('Saved.');
      log.info('route cell saved', { entity: LPane.entity, id: AId, field: AField });
      return true;
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The value could not be saved.');
      return false;
    } finally {
      setSaving((N) => N - 1);
    }
  }

  function openPicker(APane: number, AItem?: TreeItem) {
    clearMessages();
    const LSelection: Selection = [owner, AItem?.region.row, AItem?.kind === 'sub' ? AItem.sub.row : undefined];
    const LSpec = config.picker(APane, 'add', LSelection, otherCity);
    if (LSpec) setPicker({ pane: APane, spec: LSpec, selection: LSelection });
  }

  /** Rotada zaten olan kayıtlar seçim listesinde gösterilmez. */
  function existingIds(): Set<number> {
    if (!picker) return new Set();
    if (picker.pane === C_REGIONS) return new Set(regions.map((R) => num(R, 'RegionID')));
    if (picker.pane === C_SUBREGIONS) return new Set(subRegions.map((R) => num(R, 'SubRegionID')));
    const LSubRegion = num(picker.selection[C_SUBREGIONS], 'SubRegionID');
    return new Set((hotels ?? []).filter((R) => num(R, 'SubRegionID') === LSubRegion).map((R) => num(R, 'HotelID')));
  }

  async function addPicked(AId: number) {
    if (!picker) return;
    const { pane: LPane, selection: LSelection } = picker;
    const LNewId = await api.save(config.panes[LPane].entity, 0, config.addBody(LPane, 'add', LSelection, AId));
    log.info('route record added', { entity: config.panes[LPane].entity, id: LNewId });
    setPicker(null);
    setStatus('Saved.');
    setFocusField('');
    await loadRoute(ownerId);
    if (LPane === C_REGIONS) {
      setSelection({ kind: 'region', id: AId });
      setHotelId(0);
      setHotelSearch('');
    } else if (LPane === C_SUBREGIONS) {
      const LRegionId = num(LSelection[C_REGIONS], 'RegionID');
      setCollapsed((S) => new Set([...S].filter((I) => I !== LRegionId)));
      setSelection({ kind: 'sub', id: LNewId });
      setHotelId(0);
      setHotelSearch('');
    } else {
      setHotelSearch('');
      setHotelId(LNewId);
    }
  }

  async function removeAsked() {
    if (!ask) return;
    clearMessages();
    setRemoving(true);
    try {
      await api.remove(config.panes[ask.pane].entity, ask.id);
      log.info('route record removed', { entity: config.panes[ask.pane].entity, id: ask.id });
      setHotelId(0);
      if (ask.pane !== C_HOTELS) setSelection(null);
      setAsk(null);
      setStatus('Removed.');
      await loadRoute(ownerId);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be removed.');
    } finally {
      setRemoving(false);
    }
  }

  function removeButton(APane: number, AId: number, AName: string) {
    if (!canDelete) return null;
    const LText = `${tr('Remove')}: ${AName}`;
    return (
      <button
        type="button"
        className="icon-btn route-row-btn"
        disabled={busy}
        aria-label={LText}
        title={LText}
        onClick={(E) => {
          E.stopPropagation();
          setAsk({ pane: APane, id: AId, name: AName });
        }}
      >
        <Glyph glyph={C_GLYPH_DELETE} />
      </button>
    );
  }

  /** Silme onayı; sunucunun birlikte sileceği alt bölge ve otel sayıları yazılır. */
  function askBar() {
    const LItem = ask && ask.pane !== C_HOTELS ? current : undefined;
    const LCounts = [
      LItem?.kind === 'region' ? `${tr('Sub Region')}: ${LItem.region.subRegions.length}` : '',
      LItem ? `${tr('Hotel')}: ${hotels ? allHotels.length : '…'}` : '',
    ].filter(Boolean);
    return (
      <div className="alert alert-caution route-ask" role="alertdialog" aria-label="Remove">
        <span>
          <strong translate="no">{[ask?.name, ...LCounts].join(', ')}</strong> <span>Delete this record?</span>
        </span>
        <span className="spacer" />
        <button type="button" className="btn btn-critical" autoFocus disabled={removing} onClick={() => void removeAsked()}>Remove</button>
        <button type="button" className="btn" disabled={removing} onClick={() => setAsk(null)}>Cancel</button>
      </div>
    );
  }

  function renderItem(AItem: TreeItem) {
    const LIsRegion = AItem.kind === 'region';
    const LNode = LIsRegion ? AItem.region : AItem.sub;
    const LPane = LIsRegion ? C_REGIONS : C_SUBREGIONS;
    const LKey = selectionOf(AItem);
    const LSelected = selection?.kind === LKey.kind && selection.id === LKey.id;
    const LOpen = !collapsed.has(AItem.region.regionId);
    const LAddText = `${tr('Add Sub Region')}: ${LNode.name}`;
    return (
      <tr
        key={`${LKey.kind}-${LKey.id}`}
        className={`row-link${LIsRegion ? ' route-region' : ''}${LSelected ? ' row-selected' : ''}`}
        aria-selected={LSelected}
        onClick={() => selectItem(AItem)}
      >
        <th scope="row">
          <span className="route-name">
            {LIsRegion ? (
              <button
                type="button"
                className={`icon-btn route-row-btn route-toggle${LOpen ? '' : ' closed'}`}
                aria-expanded={LOpen}
                aria-label={LNode.name}
                onClick={(E) => {
                  E.stopPropagation();
                  toggle(AItem.region.regionId);
                }}
              >
                <Glyph glyph={C_GLYPH_CHEVRON_DOWN} />
              </button>
            ) : (
              <span className="route-indent" />
            )}
            <button type="button" className="route-link" title={LNode.name}>{LNode.name}</button>
            {LIsRegion && <span className="muted small" title={tr('Sub Region')}>{AItem.region.subRegions.length}</span>}
          </span>
        </th>
        {LNode.id === 0 ? (
          <td colSpan={C_NUMBER_COLUMNS.length} />
        ) : (
          <NumberCells
            row={LNode.row}
            columns={C_NUMBER_COLUMNS}
            labels={labels}
            rowName={LNode.name}
            editing={LSelected && canUpdate}
            focusField={focusField}
            onSelect={(F) => selectItem(AItem, F)}
            onSave={(F, V, S) => saveCell(LPane, LNode.id, F, V, S)}
            onError={setError}
            onMove={moveItem}
          />
        )}
        <td className="num" data-label={tr('Hotels')}>{hotels ? LNode.hotelCount : '…'}</td>
        <td className="route-actions">
          {LSelected && LNode.id > 0 && removeButton(LPane, LNode.id, LNode.name)}
          {LIsRegion && canCreate && (
            <button
              type="button"
              className="icon-btn route-row-btn"
              disabled={busy}
              aria-label={LAddText}
              title={LAddText}
              onClick={(E) => {
                E.stopPropagation();
                openPicker(C_SUBREGIONS, AItem);
              }}
            >
              <Glyph glyph={C_GLYPH_ADD} />
            </button>
          )}
        </td>
      </tr>
    );
  }

  const regionCount = (R: EntityRow) => (num(R, 'OwnerID') === ownerId && !loading ? regions.length : num(R, 'RecordCount'));
  const currentName = current ? (current.kind === 'sub' ? current.sub.name : current.region.name) : '';

  return (
    <div className={`route-split${current ? ' open' : ''}`}>
      <aside className="card route-owners" aria-label={config.panes[C_OWNERS].title}>
        <div className="route-owner-search">
          <input className="search" type="search" placeholder="Search" aria-label="Search" value={ownerSearch} onChange={(E) => setOwnerSearch(E.target.value)} />
        </div>
        <ul className="route-owner-list" translate="no">
          {shownOwners.map((R) => {
            const LId = num(R, 'OwnerID');
            return (
              <li key={LId}>
                <button type="button" className={`route-owner${LId === ownerId ? ' active' : ''}`} aria-current={LId === ownerId || undefined} onClick={() => selectOwner(LId)}>
                  <span className="route-owner-name" title={cellText(R, 'OwnerName')}>{nameOrId(R, 'OwnerName', 'OwnerID')}</span>
                  <span className="muted small">{cellText(R, 'OwnerCode')}</span>
                  <span className="muted small">{`${tr('Regions')}: ${regionCount(R)}`}</span>
                </button>
              </li>
            );
          })}
        </ul>
      </aside>

      <section className="card route-tree" aria-label={config.panes[C_REGIONS].title}>
        <header className="route-head">
          <div className="route-head-title" translate="no">
            <h2 className="panel-title">{owner ? nameOrId(owner, 'OwnerName', 'OwnerID') : ''}</h2>
            <div className="muted small">{owner ? [cellText(owner, 'OwnerCode'), cellText(owner, 'UpperName')].filter(Boolean).join(', ') : ''}</div>
          </div>
          <select className="route-owner-select" aria-label="Route" value={ownerId} onChange={(E) => selectOwner(Number(E.target.value))} translate="no">
            {owners.map((R) => (
              <option key={num(R, 'OwnerID')} value={num(R, 'OwnerID')}>{nameOrId(R, 'OwnerName', 'OwnerID')}</option>
            ))}
          </select>
          <span className="spacer" />
          <button type="button" className="icon-btn" disabled={ownerAt <= 0} onClick={() => selectOwner(num(owners[ownerAt - 1], 'OwnerID'))} aria-label="Previous" title="Previous">
            <Glyph glyph={C_GLYPH_CHEVRON_UP} />
          </button>
          <button type="button" className="icon-btn" disabled={ownerAt < 0 || ownerAt >= owners.length - 1} onClick={() => selectOwner(num(owners[ownerAt + 1], 'OwnerID'))} aria-label="Next" title="Next">
            <Glyph glyph={C_GLYPH_CHEVRON_DOWN} />
          </button>
          <button type="button" className="icon-btn" disabled={busy} onClick={refresh} aria-label="Refresh" title="Refresh">
            <Glyph glyph={C_GLYPH_REFRESH} />
          </button>
          {canCreate && (
            <>
              <label className="check small">
                <input type="checkbox" checked={otherCity} onChange={(E) => setOtherCity(E.target.checked)} />
                Different city
              </label>
              <button type="button" className="btn btn-accent" disabled={busy || !owner} onClick={() => openPicker(C_REGIONS)}>
                <Glyph glyph={C_GLYPH_ADD} />
                Add Region
              </button>
            </>
          )}
        </header>
        {ask && ask.pane !== C_HOTELS && askBar()}
        <div className="table-wrap route-wrap">
          <table className="grid route-grid">
            <colgroup>
              <col className="route-col-name" />
              {C_NUMBER_COLUMNS.map((C) => <col key={C.field} className={C.field === 'Kilometer' ? 'route-col-wide' : 'route-col-num'} />)}
              <col className="route-col-num" />
              <col className="route-col-actions" />
            </colgroup>
            <thead>
              <tr>
                <th>Region</th>
                {labels.map((L, I) => <th key={C_NUMBER_COLUMNS[I].field} className="num" title={L} translate="no">{L}</th>)}
                <th className="num">Hotel</th>
                <th aria-hidden />
              </tr>
            </thead>
            <tbody>
              {items.map(renderItem)}
              {items.length === 0 && (
                <tr><td className="empty" colSpan={C_NUMBER_COLUMNS.length + 3}>{loading ? 'Loading…' : 'No records'}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </section>

      {current && (
        <aside className="card route-hotels" aria-label={config.panes[C_HOTELS].title}>
          <header className="route-head">
            <div className="route-head-title" translate="no">
              <h2 className="panel-title">{currentName}</h2>
              <div className="muted small">
                {[current.kind === 'sub' ? current.region.name : '', `${tr('Hotel')}: ${hotels ? allHotels.length : '…'}`].filter(Boolean).join(', ')}
              </div>
            </div>
            <span className="spacer" />
            {canCreate && current.kind === 'sub' && (
              <button type="button" className="btn" disabled={busy || !hotels} onClick={() => openPicker(C_HOTELS, current)}>
                <Glyph glyph={C_GLYPH_ADD} />
                Add Hotel
              </button>
            )}
            <button type="button" className="icon-btn" onClick={() => { setSelection(null); setAsk(null); }} aria-label="Close" title="Close">
              <Glyph glyph={C_GLYPH_CLOSE} />
            </button>
          </header>
          <div className="route-hotel-search">
            <input className="search" type="search" placeholder="Search" aria-label="Search" value={hotelSearch} onChange={(E) => setHotelSearch(E.target.value)} />
          </div>
          {ask?.pane === C_HOTELS && askBar()}
          <div className="table-wrap route-wrap">
            <table className="grid route-grid">
              <colgroup>
                <col className="route-col-name" />
                {C_HOTEL_COLUMNS.map((C) => <col key={C.field} className={C.field === 'Kilometer' ? 'route-col-wide' : 'route-col-num'} />)}
                <col className="route-col-action" />
              </colgroup>
              <thead>
                <tr>
                  <th>Hotel</th>
                  {C_HOTEL_COLUMNS.map((C, I) => <th key={C.field} className="num" title={labels[I]} translate="no">{labels[I]}</th>)}
                  <th aria-hidden />
                </tr>
              </thead>
              <tbody>
                {shownHotels.map((R) => {
                  const LId = num(R, 'RouteHotelsID');
                  const LName = nameOrId(R, 'HotelName', 'HotelID');
                  const LSelected = LId === hotelId;
                  return (
                    <tr key={LId} className={`row-link${LSelected ? ' row-selected' : ''}`} aria-selected={LSelected} onClick={() => selectHotel(LId)}>
                      <th scope="row">
                        <button type="button" className="route-link" title={LName}>{LName}</button>
                        {current.kind === 'region' && <span className="muted small route-hotel-sub">{cellText(R, 'SubRegionName')}</span>}
                      </th>
                      <NumberCells
                        row={R}
                        columns={C_HOTEL_COLUMNS}
                        labels={labels}
                        rowName={LName}
                        editing={LSelected && canUpdate}
                        focusField={focusField}
                        onSelect={(F) => selectHotel(LId, F)}
                        onSave={(F, V, S) => saveCell(C_HOTELS, LId, F, V, S)}
                        onError={setError}
                        onMove={moveHotel}
                      />
                      <td className="route-actions">{LSelected && removeButton(C_HOTELS, LId, LName)}</td>
                    </tr>
                  );
                })}
                {shownHotels.length === 0 && (
                  <tr><td className="empty" colSpan={C_HOTEL_COLUMNS.length + 2}>{hotels ? 'No records' : 'Loading…'}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </aside>
      )}

      {/* Altta durur: hata çıkınca tablolar aşağı kaymaz, hatayı doğuran tıklama başka satıra düşmez. */}
      <div className="route-messages">
        {error ? <div className="alert alert-critical" role="alert">{error}</div> : <span className="muted small" role="status">{status}</span>}
      </div>

      {picker && (
        <PickerPanel spec={picker.spec} listLanguage={listLanguage} existing={existingIds()} onPick={addPicked} onClose={() => setPicker(null)} />
      )}
    </div>
  );
}
