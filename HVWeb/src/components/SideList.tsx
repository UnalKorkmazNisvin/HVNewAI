import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../auth/AuthContext';
import { ApiError } from '../api/http';
import { entitiesApi, type ListRequest } from '../api/entities';
import type { ScreenSide } from '../lib/catalog';

interface SideRow {
  id: number;
  name: string;
  order: number;
}

interface SideListProps {
  side: ScreenSide;
  listLanguage: string;
  selected: number;
  onSelect: (AId: number) => void;
  /** Ek süzgeç (ör. seçim kutusundaki ürün; ScreenFilter.applyToSide). */
  filters?: ListRequest;
}

/**
 * Liste ekranının solundaki seçim listesi (masaüstü TfrmEntityList yan listesi): seçilen kayıt asıl listeyi süzer.
 * Order = 0 satırlar kırılım başlığıdır (kalın), diğerleri girintilidir; Flat tanımda girinti yoktur.
 * En üstte tüm kayıtları gösteren "All" satırı vardır.
 */
export function SideList({ side, listLanguage, selected, onSelect, filters }: SideListProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [rows, setRows] = useState<SideRow[]>([]);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const filtersKey = JSON.stringify(filters ?? {});

  useEffect(() => {
    const LAbort = new AbortController();
    const LBody: ListRequest = { Language: listLanguage, ...(JSON.parse(filtersKey) as ListRequest) };
    if (side.typeField && side.typeValue > 0) LBody[side.typeField] = side.typeValue;
    setLoading(true);
    setError('');
    api
      .list(side.entity, LBody, LAbort.signal)
      .then((AResult) => {
        setRows(
          AResult.items
            // Pasif kayıtlar yan listede gösterilmez (Status kolonu yoksa hepsi alınır).
            .filter((R) => R.Status === undefined || Number(R.Status) === 1)
            .map((R) => ({
              id: Number(R[side.keyField] ?? 0),
              name: String(R.NameUser || R.NameEN || R.Name || R.Code || R[side.keyField] || ''),
              order: Number(R.Order ?? 1),
            })),
        );
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, side, listLanguage, filtersKey]);

  const visible = useMemo(() => {
    const LText = search.trim().toLocaleLowerCase('tr');
    return LText ? rows.filter((R) => R.name.toLocaleLowerCase('tr').includes(LText)) : rows;
  }, [rows, search]);

  return (
    <aside className="side-list card" aria-label={side.title || 'Filter'}>
      <div className="side-head">
        <span className="side-title">{side.title}</span>
        <input className="search" type="search" placeholder="Filter…" aria-label={`Filter ${side.title}`} value={search} onChange={(E) => setSearch(E.target.value)} />
      </div>
      {error && <div className="alert alert-critical">{error}</div>}
      <ul className="side-items">
        <li>
          <button type="button" className={`side-item${selected === 0 ? ' active' : ''}`} onClick={() => onSelect(0)}>
            All
          </button>
        </li>
        {visible.map((R) => (
          <li key={R.id}>
            <button
              type="button"
              className={`side-item${selected === R.id ? ' active' : ''}${!side.flat && R.order === 0 ? ' side-item-header' : ''}${!side.flat && R.order > 0 ? ' side-item-nested' : ''}`}
              onClick={() => onSelect(R.id)}
              title={R.name}
            >
              {R.name}
            </button>
          </li>
        ))}
        {loading && <li className="muted small side-note">Loading…</li>}
        {!loading && visible.length === 0 && !error && <li className="muted small side-note">No records</li>}
      </ul>
    </aside>
  );
}
