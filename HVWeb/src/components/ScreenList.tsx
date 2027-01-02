import { useCallback, useMemo, useRef, useState } from 'react';
import { EntityTable, type ColumnDef } from './EntityTable';
import { SideList } from './SideList';
import { RecordPanel, type RecordView } from './RecordPanel';
import { useLookupOptions } from './LookupSelect';
import { initialFilterValue, ListFilterSelect } from './ListFilterSelect';
import { Glyph } from './NavPane';
import { useCatalog } from '../catalog/CatalogContext';
import type { EntityRow, ListRequest } from '../api/entities';
import { can, C_GLYPH_ADD, findLookup, type ScreenDef, type ScreenLookup } from '../lib/catalog';
import { listFiltersOf } from '../lib/listFilters';
import { neighborId, recordLayoutOf } from '../lib/recordLayouts';
import { uiText } from '../lib/uiTexts';
import { cellText, columnTitle, isStatusField, sortText } from '../lib/screenColumns';
import { C_STATUS_ACTIVE, statusText } from '../lib/operationCodes';

interface ScreenListProps {
  def: ScreenDef;
  formId: number;
  title: string;
  listLanguage: string;
}

/** Açık kayıt paneli: 0 yeni kayıt. stamp her açılışta değişir; kayıt sunucudan baştan okunur. */
type PanelState = { recordId: number; stamp: number; saved: boolean } | null;

/** Düzenli ekranlarda liste kendi içinde kayar; sayfa çevirmeden gezilebilsin diye sayfa büyüktür. */
const C_LAYOUT_PAGE_SIZE = 100;
const C_STATUS_ALL = -1;
const C_STATUS_PASSIVE = 0;
const C_STATUS_CHOICES = [
  { value: C_STATUS_ACTIVE, text: 'Active' },
  { value: C_STATUS_PASSIVE, text: 'Passive' },
  { value: C_STATUS_ALL, text: 'All' },
];

/**
 * Ekran tanımından (v1/meta/screens) genel liste: masaüstü TfrmEntityList'in web karşılığı.
 * Liste yordamına dil (tablo çok dilliyse), tür (TypeFilter = TypeValue), seçim kutusunun değeri ve yan listede
 * seçilen kayıt (Side.FilterField) gider. Satıra tıklamak kayıt formunu açar; New yeni kayıt açar (yetkiye göre).
 * Düzeni olan ekranlarda (src/lib/recordLayouts.ts) kayıt listenin yanında açılır, liste görünür kalır.
 */
export function ScreenList({ def, formId, title, listLanguage }: ScreenListProps) {
  const catalog = useCatalog();
  const [filterValue, setFilterValue] = useState(() => initialFilterValue(def.filter));
  const [sideId, setSideId] = useState(0);
  const [panel, setPanel] = useState<PanelState>(null);
  const [reloadSignal, setReloadSignal] = useState(0);

  const layout = recordLayoutOf(def);
  const extraFilters = listFiltersOf(def);
  const [status, setStatus] = useState(C_STATUS_ACTIVE);
  const [layoutFilters, setLayoutFilters] = useState<Record<string, number>>({});
  const [viewIds, setViewIds] = useState<number[]>([]);
  // Kaydedilmemiş değişiklik varken istenen geçiş: 0 yeni kayıt, null kapatma, undefined bekleyen yok.
  const [pending, setPending] = useState<number | null | undefined>(undefined);
  const dirtyRef = useRef(false);
  const stampRef = useRef(0);
  const viewRef = useRef<RecordView>('form');

  const lookups = useMemo<ScreenLookup[]>(() => {
    const LFields = new Set([...(layout?.lookupColumns ?? []), ...(extraFilters ?? [])].map((F) => F.field));
    return [...LFields].map((F) => findLookup(catalog.screens, def.entity, def.typeValue, F)).filter((L) => L !== undefined);
  }, [layout, extraFilters, catalog.screens, def]);
  const lookupOptions = useLookupOptions(lookups, listLanguage);

  const columns = useMemo<ColumnDef[]>(
    () => {
      const LColumns = def.columns.map((C) => {
        const LField = C.fieldName;
        const LColumn: ColumnDef = {
          key: LField,
          title: columnTitle(C, listLanguage),
          width: C.width > 0 ? `${C.width}px` : undefined,
          value: (R: EntityRow) => sortText(R, LField),
          render: (R: EntityRow) => cellText(R, LField),
        };
        if (isStatusField(LField)) {
          LColumn.render = (R: EntityRow) => (
            <span className={Number(R[LField]) === C_STATUS_ACTIVE ? 'badge badge-success' : 'badge badge-neutral'}>
              {statusText(R[LField])}
            </span>
          );
        }
        return LColumn;
      });
      for (const LExtra of layout?.lookupColumns ?? []) {
        const LNames = new Map((lookupOptions[LExtra.field] ?? []).map((O) => [O.id, O.name]));
        const LIndex = LColumns.findIndex((C) => C.key === LExtra.after);
        LColumns.splice(LIndex < 0 ? LColumns.length : LIndex + 1, 0, {
          key: LExtra.field,
          title: LExtra.title,
          value: (R: EntityRow) => LNames.get(Number(R[LExtra.field] ?? 0)) ?? '',
        });
      }
      return LColumns;
    },
    [def, listLanguage, layout, lookupOptions],
  );

  const filters = useMemo<ListRequest>(() => {
    const LBody: ListRequest = {};
    if (def.hasLanguage) LBody.Language = listLanguage;
    if (def.typeFilter && def.typeValue > 0) LBody[def.typeFilter] = def.typeValue;
    if (def.filter && filterValue > 0) LBody[def.filter.field] = filterValue;
    if (def.side && def.side.filterField && sideId > 0) LBody[def.side.filterField] = sideId;
    if (extraFilters) {
      LBody.Status = status;
      for (const [LField, LValue] of Object.entries(layoutFilters)) if (LValue > 0) LBody[LField] = LValue;
    }
    return LBody;
  }, [def, listLanguage, filterValue, sideId, extraFilters, status, layoutFilters]);

  // Seçim kutusu yan listeyi de süzüyorsa (ör. ürün -> modüller) yan listeye de gider.
  const sideFilters = useMemo<ListRequest | undefined>(
    () => (def.filter?.applyToSide && filterValue > 0 ? { [def.filter.field]: filterValue } : undefined),
    [def, filterValue],
  );

  function changeFilter(AValue: number) {
    setFilterValue(AValue);
    // Yan listede seçili kayıt yeni süzgeçte olmayabilir: seçim "All"a döner.
    if (def.filter?.applyToSide) setSideId(0);
  }

  // Yeni kayıt, listedeki seçimlerle açılır (masaüstü NewRecord ADefaultsJson): tür, yan liste, seçim kutusu.
  const newDefaults = useMemo<EntityRow>(() => {
    const LDefaults: EntityRow = {};
    if (def.typeFilter && def.typeValue > 0) LDefaults[def.typeFilter] = def.typeValue;
    if (def.side && def.side.filterField && sideId > 0) LDefaults[def.side.filterField] = sideId;
    if (def.filter && filterValue > 0) LDefaults[def.filter.field] = filterValue;
    for (const [LField, LValue] of Object.entries(layoutFilters)) if (LValue > 0) LDefaults[LField] = LValue;
    return LDefaults;
  }, [def, sideId, filterValue, layoutFilters]);

  const canCreate = can(catalog.grants, formId, 'create');
  const keyOf = (R: EntityRow) => Number(R[def.keyField] ?? 0);

  function showPanel(ARecordId: number | null, ASaved = false) {
    dirtyRef.current = false;
    stampRef.current += 1;
    setPending(undefined);
    setPanel(ARecordId === null ? null : { recordId: ARecordId, stamp: stampRef.current, saved: ASaved });
  }

  /** Başka kayda geçiş ya da kapatma: listenin yanındaki kayıtta kaydedilmemiş değişiklik varsa önce sorulur. */
  function requestPanel(ARecordId: number | null) {
    if (layout && panel && panel.recordId === ARecordId) return;
    if (layout && panel && dirtyRef.current) setPending(ARecordId);
    else showPanel(ARecordId);
  }

  const handleDirty = useCallback((ADirty: boolean) => {
    dirtyRef.current = ADirty;
  }, []);

  const previousId = panel ? neighborId(viewIds, panel.recordId, -1) : 0;
  const nextId = panel ? neighborId(viewIds, panel.recordId, 1) : 0;

  // Kayıt açıkken liste daralır: seçilmemiş süzgeçler gizlenir, etkin süzgeç görünür kalır.
  const extraTools = extraFilters && (
    <>
      <div className="segment" role="group" aria-label="Status">
        {C_STATUS_CHOICES.map((C) => (
          <button key={C.value} type="button" aria-pressed={status === C.value} onClick={() => setStatus(C.value)}>
            {C.text}
          </button>
        ))}
      </div>
      {extraFilters
        .filter((F) => lookupOptions[F.field] !== undefined || findLookup(catalog.screens, def.entity, def.typeValue, F.field) !== undefined)
        .filter((F) => !layout || !panel || (layoutFilters[F.field] ?? 0) > 0)
        .map((F) => (
          <label key={F.field} className="inline-field">
            <span className="muted">{F.title}</span>
            <select
              value={layoutFilters[F.field] ?? 0}
              onChange={(E) => setLayoutFilters((S) => ({ ...S, [F.field]: Number(E.target.value) }))}
            >
              <option value={0}>{uiText(catalog.uiTexts, 'All')}</option>
              {(lookupOptions[F.field] ?? []).map((O) => (
                <option key={O.id} value={O.id}>
                  {O.name}
                </option>
              ))}
            </select>
          </label>
        ))}
    </>
  );

  const LPanel = panel && (
    <RecordPanel
      key={panel.stamp}
      def={def}
      formId={formId}
      title={title}
      recordId={panel.recordId}
      defaults={newDefaults}
      onClose={() => showPanel(null)}
      onChanged={() => setReloadSignal((S) => S + 1)}
      dock={
        layout && {
          layout,
          saved: panel.saved,
          initialView: viewRef.current,
          onView: (V) => (viewRef.current = V),
          hasPrevious: previousId > 0,
          hasNext: nextId > 0,
          onStep: (D) => requestPanel(D < 0 ? previousId : nextId),
          onLeave: () => requestPanel(null),
          onDirty: handleDirty,
          onSaved: (AId) => (pending !== undefined ? showPanel(pending) : showPanel(AId, true)),
          asking: pending !== undefined,
          onDiscard: () => pending !== undefined && showPanel(pending),
          onStay: () => setPending(undefined),
        }
      }
    />
  );

  return (
    <>
      <div className={layout ? `record-split${panel ? ' open' : ''}` : def.side ? 'screen-split' : undefined}>
        {def.side && <SideList side={def.side} listLanguage={listLanguage} selected={sideId} onSelect={setSideId} filters={sideFilters} />}
        <EntityTable
          key={`${def.entity}|${def.typeValue}`}
          entity={def.entity}
          columns={columns}
          filters={filters}
          reloadSignal={reloadSignal}
          rowKey={(R) => String(R[def.keyField] ?? JSON.stringify(R))}
          tools={
            <>
              {def.filter && <ListFilterSelect filter={def.filter} listLanguage={listLanguage} value={filterValue} onChange={changeFilter} />}
              {extraTools}
            </>
          }
          clientPaging={layout !== undefined}
          pageSize={layout ? C_LAYOUT_PAGE_SIZE : undefined}
          visibleColumns={layout && panel ? layout.compactColumns : undefined}
          selectedKey={layout && panel && panel.recordId > 0 ? String(panel.recordId) : undefined}
          onView={layout ? (ARows) => setViewIds(ARows.map(keyOf)) : undefined}
          onRowClick={def.keyField ? (R) => keyOf(R) > 0 && requestPanel(keyOf(R)) : undefined}
          actions={
            canCreate && def.keyField ? (
              <button type="button" className="btn btn-accent" onClick={() => requestPanel(0)}>
                <Glyph glyph={C_GLYPH_ADD} />
                New
              </button>
            ) : undefined
          }
        />
        {layout && LPanel}
      </div>
      {!layout && LPanel}
    </>
  );
}
