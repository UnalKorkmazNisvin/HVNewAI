import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { entitiesApi, type ListRequest } from '../api/entities';
import { baseDef, type ScreenFilter, type ScreenFilterOption } from '../lib/catalog';
import { labelSetItems } from '../lib/referenceData';
import { log } from '../lib/log';

/** Seçim kutusunun seçenekleri bir tablodan ya da seçim listesinden mi gelir (sabit seçenekler değil)? */
export function hasDynamicOptions(AFilter: ScreenFilter): boolean {
  return AFilter.options.length === 0 && (AFilter.entity !== '' || AFilter.labelSet !== '');
}

/** Ekran açılırken seçili gelecek değer: tablo / set seçeneklerinde varsayılan doğrudan, sabit seçeneklerde listede varsa. */
export function initialFilterValue(AFilter: ScreenFilter | null): number {
  if (!AFilter || AFilter.defaultValue <= 0) return 0;
  if (hasDynamicOptions(AFilter)) return AFilter.defaultValue;
  return AFilter.options.some((O) => O.value === AFilter.defaultValue) ? AFilter.defaultValue : 0;
}

interface ListFilterSelectProps {
  filter: ScreenFilter;
  listLanguage: string;
  value: number;
  onChange: (AValue: number) => void;
}

/**
 * Liste ekranının seçim kutusu (masaüstü TfrmEntityList FFilterBox): ilk satır "All", seçenekler sabit listeden,
 * seçim listesinden (labelSet) ya da bir tablonun aktif kayıtlarından (entity + entityType, ör. ürünler).
 * Arama kutusunun yanında durur.
 */
export function ListFilterSelect({ filter, listLanguage, value, onChange }: ListFilterSelectProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [loaded, setLoaded] = useState<ScreenFilterOption[]>([]);
  const dynamic = hasDynamicOptions(filter);

  useEffect(() => {
    if (!dynamic) return;
    let LActive = true;
    const LAbort = new AbortController();
    let LPromise: Promise<ScreenFilterOption[]>;
    if (filter.entity) {
      const LTarget = baseDef(catalog.screens, filter.entity, filter.entityType);
      const LKey = LTarget?.keyField || '';
      const LBody: ListRequest = { Language: listLanguage };
      if (LTarget?.typeFilter && filter.entityType > 0) LBody[LTarget.typeFilter] = filter.entityType;
      LPromise = api.list(filter.entity, LBody, LAbort.signal).then((R) =>
        R.items
          .filter((I) => I.Status === undefined || Number(I.Status) === 1)
          .map((I) => ({ value: Number(I[LKey] ?? 0), text: String(I.NameUser || I.NameEN || I.Name || I.Code || '') }))
          .filter((O) => O.value > 0),
      );
    } else {
      LPromise = catalog.loadLabelSets().then((S) => labelSetItems(S, filter.labelSet).map((I) => ({ value: I.captionId, text: I.name })));
    }
    LPromise
      .then((O) => LActive && setLoaded(O))
      .catch((E) => {
        if (!LAbort.signal.aborted) log.warn('filter options failed', { entity: filter.entity, labelSet: filter.labelSet, error: String(E) });
      });
    return () => {
      LActive = false;
      LAbort.abort();
    };
  }, [dynamic, filter, api, catalog, listLanguage]);

  const options = dynamic ? loaded : filter.options;
  // Seçili değer henüz yüklenmediyse kaybolmasın diye numarasıyla gösterilir.
  const known = value === 0 || options.some((O) => O.value === value);
  return (
    <label className="inline-field">
      <span className="muted">{filter.title || filter.field}</span>
      <select value={value} onChange={(E) => onChange(Number(E.target.value))} aria-label={filter.title || filter.field}>
        <option value={0}>All</option>
        {!known && <option value={value}>{dynamic && loaded.length === 0 ? 'Loading…' : `#${value}`}</option>}
        {options.map((O) => (
          <option key={O.value} value={O.value}>
            {O.text}
          </option>
        ))}
      </select>
    </label>
  );
}
