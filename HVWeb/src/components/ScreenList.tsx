import { useMemo, useState } from 'react';
import { EntityTable, type ColumnDef } from './EntityTable';
import { SideList } from './SideList';
import { RecordPanel } from './RecordPanel';
import { initialFilterValue, ListFilterSelect } from './ListFilterSelect';
import { Glyph } from './NavPane';
import { useCatalog } from '../catalog/CatalogContext';
import type { EntityRow, ListRequest } from '../api/entities';
import { can, C_GLYPH_ADD, type ScreenDef } from '../lib/catalog';
import { cellText, columnTitle, isStatusField } from '../lib/screenColumns';
import { C_STATUS_ACTIVE, statusText } from '../lib/operationCodes';

interface ScreenListProps {
  def: ScreenDef;
  formId: number;
  title: string;
  listLanguage: string;
}

/** Açık kayıt paneli: 0 yeni kayıt. */
type PanelState = { recordId: number } | null;

/**
 * Ekran tanımından (v1/meta/screens) genel liste: masaüstü TfrmEntityList'in web karşılığı.
 * Liste yordamına dil (tablo çok dilliyse), tür (TypeFilter = TypeValue), seçim kutusunun değeri ve yan listede
 * seçilen kayıt (Side.FilterField) gider. Satıra tıklamak kayıt formunu açar; New yeni kayıt açar (yetkiye göre).
 */
export function ScreenList({ def, formId, title, listLanguage }: ScreenListProps) {
  const catalog = useCatalog();
  const [filterValue, setFilterValue] = useState(() => initialFilterValue(def.filter));
  const [sideId, setSideId] = useState(0);
  const [panel, setPanel] = useState<PanelState>(null);
  const [reloadSignal, setReloadSignal] = useState(0);

  const columns = useMemo<ColumnDef[]>(
    () =>
      def.columns.map((C) => {
        const LField = C.fieldName;
        const LColumn: ColumnDef = {
          key: LField,
          title: columnTitle(C, listLanguage),
          width: C.width > 0 ? `${C.width}px` : undefined,
          value: (R: EntityRow) => cellText(R, LField),
        };
        if (isStatusField(LField)) {
          LColumn.render = (R: EntityRow) => (
            <span className={Number(R[LField]) === C_STATUS_ACTIVE ? 'badge badge-success' : 'badge badge-neutral'}>
              {statusText(R[LField])}
            </span>
          );
        }
        return LColumn;
      }),
    [def, listLanguage],
  );

  const filters = useMemo<ListRequest>(() => {
    const LBody: ListRequest = {};
    if (def.hasLanguage) LBody.Language = listLanguage;
    if (def.typeFilter && def.typeValue > 0) LBody[def.typeFilter] = def.typeValue;
    if (def.filter && filterValue > 0) LBody[def.filter.field] = filterValue;
    if (def.side && def.side.filterField && sideId > 0) LBody[def.side.filterField] = sideId;
    return LBody;
  }, [def, listLanguage, filterValue, sideId]);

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
    return LDefaults;
  }, [def, sideId, filterValue]);

  const canCreate = can(catalog.grants, formId, 'create');
  const keyOf = (R: EntityRow) => Number(R[def.keyField] ?? 0);

  return (
    <>
      <div className={def.side ? 'screen-split' : undefined}>
        {def.side && <SideList side={def.side} listLanguage={listLanguage} selected={sideId} onSelect={setSideId} filters={sideFilters} />}
        <EntityTable
          key={`${def.entity}|${def.typeValue}`}
          entity={def.entity}
          columns={columns}
          filters={filters}
          reloadSignal={reloadSignal}
          rowKey={(R) => String(R[def.keyField] ?? JSON.stringify(R))}
          tools={def.filter ? <ListFilterSelect filter={def.filter} listLanguage={listLanguage} value={filterValue} onChange={changeFilter} /> : undefined}
          onRowClick={def.keyField ? (R) => keyOf(R) > 0 && setPanel({ recordId: keyOf(R) }) : undefined}
          actions={
            canCreate && def.keyField ? (
              <button type="button" className="btn btn-accent" onClick={() => setPanel({ recordId: 0 })}>
                <Glyph glyph={C_GLYPH_ADD} />
                New
              </button>
            ) : undefined
          }
        />
      </div>
      {panel && (
        <RecordPanel
          def={def}
          formId={formId}
          title={title}
          recordId={panel.recordId}
          defaults={newDefaults}
          onClose={() => setPanel(null)}
          onChanged={() => setReloadSignal((S) => S + 1)}
        />
      )}
    </>
  );
}
