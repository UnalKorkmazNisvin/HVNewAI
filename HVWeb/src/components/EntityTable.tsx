import { useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { useAuth } from '../auth/AuthContext';
import { ApiError } from '../api/http';
import { entitiesApi, supportsServerPaging, type EntityMetadata, type EntityRow, type ListRequest } from '../api/entities';
import { filterRows, pageCount, paginate, sortRows, type SortState } from '../lib/listQuery';
import { log } from '../lib/log';

export interface ColumnDef {
  /** Satırdaki alan adı (liste yordamının kolon adı). */
  key: string;
  title: string;
  /** Hücre metni; verilmezse alanın değeri. */
  render?: (ARow: EntityRow) => ReactNode;
  /** Sıralama ve arama için kullanılacak değer; verilmezse alanın değeri. */
  value?: (ARow: EntityRow) => unknown;
  align?: 'start' | 'end';
  width?: string;
}

interface EntityTableProps {
  /** v1 entity adı (ör. "operations"). */
  entity: string;
  columns: ColumnDef[];
  /** Liste yordamının süzgeç parametreleri (role = filter). */
  filters?: ListRequest;
  pageSize?: number;
  rowKey: (ARow: EntityRow) => string | number;
  /** Satıra tıklanınca (ya da Enter) çağrılır; verilirse satırlar tıklanabilir görünür. */
  onRowClick?: (ARow: EntityRow) => void;
  /** Araç çubuğunda Refresh'in soluna eklenecek düğmeler (ör. New). */
  actions?: ReactNode;
  /** Arama kutusunun hemen yanına eklenecek denetimler (ör. ürün seçim kutusu). */
  tools?: ReactNode;
  /** Dışarıdan yeniden okuma: değer değişince liste yeniden çekilir (kayıt sonrası). */
  reloadSignal?: number;
  /** Sunucudan gelen satırlar (süzgeç / sayfa uygulanmadan önce): özel ekranlar ön değer hesaplar. */
  onRows?: (ARows: EntityRow[]) => void;
  /** Bütün satırlar bir kez çekilir; arama, sıralama ve sayfalama istemcide yapılır (az kayıtlı listeler). */
  clientPaging?: boolean;
  /** Yalnızca bu sütunlar gösterilir; arama ve sıralama yine bütün sütunlarda çalışır. */
  visibleColumns?: string[];
  /** Seçili satır (rowKey değeri): vurgulanır, başka sayfadaysa o sayfaya geçilir. */
  selectedKey?: string;
  /** Arama ve sıralamadan sonraki satırlar (istemci sayfalamasında bütün sayfalar). */
  onView?: (ARows: EntityRow[]) => void;
}

const C_SEARCH_DELAY_MS = 300;

/**
 * Herhangi bir v1 entity'si için liste: arama, kolon başlığından sıralama, sayfalama.
 * Liste yordamı Page/PageSize alıyorsa (metadata'daki paging rolü) sayfalama ve arama sunucuda yapılır;
 * almıyorsa satırlar bir kez çekilir, istemcide süzülür.
 */
export function EntityTable({
  entity, columns, filters, pageSize = 25, rowKey, onRowClick, actions, tools, reloadSignal = 0, onRows,
  clientPaging = false, visibleColumns, selectedKey, onView,
}: EntityTableProps) {
  const { authorizedRequest, user } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);

  const [meta, setMeta] = useState<EntityMetadata>();
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [searchInput, setSearchInput] = useState('');
  const [search, setSearch] = useState('');
  const [sort, setSort] = useState<SortState | null>(null);
  const [page, setPage] = useState(1);
  const [reloadKey, setReloadKey] = useState(0);

  const serverPaging = !clientPaging && supportsServerPaging(meta);
  const filtersKey = JSON.stringify(filters ?? {});
  // Sunucu sayfalamasında arama/sıralama/sayfa değişimi yeni istek demektir; istemci sayfalamasında değil.
  const serverQueryKey = serverPaging ? JSON.stringify({ search, page, sort, pageSize }) : '';

  // Arama kutusu: her tuşta istek atmamak için bekletme.
  useEffect(() => {
    const LTimer = setTimeout(() => {
      setSearch(searchInput);
      setPage(1);
    }, C_SEARCH_DELAY_MS);
    return () => clearTimeout(LTimer);
  }, [searchInput]);

  // Süzgeç değişince ilk sayfaya dönülür; eski sayfa yeni sonuçta olmayabilir.
  useEffect(() => setPage(1), [filtersKey]);

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .metadata(entity, LAbort.signal)
      .then(setMeta)
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        // Metadata alınamazsa istemci sayfalamasıyla devam edilir.
        log.warn('metadata failed', { entity, error: String(E) });
        setMeta({ entity, schema: '', key: '' });
      });
    return () => LAbort.abort();
  }, [api, entity]);

  useEffect(() => {
    if (!meta) return;
    const LAbort = new AbortController();
    // Süzgeçte dil verilmişse (ekran tanımı: liste dili) o kullanılır.
    const LBody: ListRequest = { Language: user?.languageCode ?? 'TR', ...(filters ?? {}) };
    if (serverPaging) {
      Object.assign(LBody, {
        Search: search,
        Page: page,
        PageSize: pageSize,
        SortBy: sort ? `${sort.column}${sort.direction === 'desc' ? ' DESC' : ''}` : '',
      });
    }
    setLoading(true);
    setError('');
    api
      .list(entity, LBody, LAbort.signal)
      .then((AResult) => {
        setRows(AResult.items);
        onRows?.(AResult.items);
        setTotal(AResult.total);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, entity, meta, filtersKey, reloadKey, reloadSignal, user?.languageCode, serverQueryKey]);

  const valueOf = (ARow: EntityRow, AColumn: string) => {
    const LDef = columns.find((C) => C.key === AColumn);
    return LDef?.value ? LDef.value(ARow) : ARow[AColumn];
  };

  // İstemci tarafı işleme: arama ve sıralama hesaplanan değerler üzerinden.
  const view = useMemo(() => {
    if (serverPaging) return { ordered: rows, count: total };
    const LProjected = rows.map((R) => ({ ...R, ...Object.fromEntries(columns.map((C) => [`__${C.key}`, valueOf(R, C.key)])) }));
    const LFiltered = filterRows(LProjected, search, columns.map((C) => `__${C.key}`));
    const LSorted = sortRows(LFiltered, sort ? { column: `__${sort.column}`, direction: sort.direction } : null);
    return { ordered: LSorted, count: LSorted.length };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [serverPaging, rows, total, search, sort, columns]);
  const pageRows = useMemo(
    () => (serverPaging ? view.ordered : paginate(view.ordered, page, pageSize)),
    [serverPaging, view, page, pageSize],
  );
  const shownColumns = visibleColumns ? columns.filter((C) => visibleColumns.includes(C.key)) : columns;

  useEffect(() => {
    onView?.(view.ordered);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view]);

  // Seçim değişince ve arama temizlenince bir kez: satırın sayfasına geçilir, satır görünür alana kaydırılır.
  const locatedKey = useRef('');
  const selectedRow = useRef<HTMLTableRowElement | null>(null);
  useEffect(() => {
    const LLocate = selectedKey ? `${selectedKey}|${search === ''}` : '';
    if (LLocate === '') locatedKey.current = '';
    if (LLocate === '' || locatedKey.current === LLocate) return;
    const LIndex = view.ordered.findIndex((R) => String(rowKey(R)) === selectedKey);
    if (LIndex < 0) return;
    const LPage = serverPaging ? page : Math.floor(LIndex / pageSize) + 1;
    if (LPage !== page) {
      setPage(LPage);
      return;
    }
    locatedKey.current = LLocate;
    selectedRow.current?.scrollIntoView({ block: 'nearest' });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedKey, view, page]);

  const pages = pageCount(view.count, pageSize);

  function toggleSort(AColumn: string) {
    setPage(1);
    setSort((S) =>
      !S || S.column !== AColumn ? { column: AColumn, direction: 'asc' } :
      S.direction === 'asc' ? { column: AColumn, direction: 'desc' } : null,
    );
  }

  return (
    <section className="card list-card">
      <div className="list-toolbar">
        <input
          className="search"
          type="search"
          placeholder="Search…"
          aria-label="Search"
          value={searchInput}
          onChange={(E) => setSearchInput(E.target.value)}
        />
        {tools}
        <span className="muted nowrap">{loading ? 'Loading…' : `${view.count} records`}</span>
        {actions}
        <button className="btn" type="button" onClick={() => setReloadKey((K) => K + 1)} disabled={loading}>
          Refresh
        </button>
      </div>

      {error && (
        <div className="alert alert-critical" role="alert">
          {error}
        </div>
      )}

      <div className="table-wrap">
        <table className="grid">
          <thead>
            <tr>
              {shownColumns.map((C) => (
                <th key={C.key} style={{ width: C.width, textAlign: C.align === 'end' ? 'right' : 'left' }}>
                  <button type="button" className="th-sort" onClick={() => toggleSort(C.key)}>
                    {C.title}
                    <span className="sort-mark" aria-hidden>
                      {sort?.column === C.key ? (sort.direction === 'asc' ? '▲' : '▼') : ''}
                    </span>
                  </button>
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {pageRows.map((R) => (
              <tr
                key={rowKey(R)}
                ref={selectedKey === String(rowKey(R)) ? selectedRow : undefined}
                aria-selected={selectedKey ? selectedKey === String(rowKey(R)) : undefined}
                className={[onRowClick && 'row-link', selectedKey === String(rowKey(R)) && 'row-selected'].filter(Boolean).join(' ') || undefined}
                tabIndex={onRowClick ? 0 : undefined}
                onClick={onRowClick ? () => onRowClick(R) : undefined}
                onKeyDown={onRowClick ? (E) => E.key === 'Enter' && onRowClick(R) : undefined}
              >
                {shownColumns.map((C) => (
                  <td key={C.key} data-label={C.title} style={{ textAlign: C.align === 'end' ? 'right' : 'left' }}>
                    {C.render ? C.render(R) : String(valueOf(R, C.key) ?? '')}
                  </td>
                ))}
              </tr>
            ))}
            {!loading && pageRows.length === 0 && !error && (
              <tr>
                <td colSpan={shownColumns.length} className="empty">
                  {search ? 'No records match your search.' : 'No records.'}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      <div className="pager">
        <button className="btn" type="button" onClick={() => setPage((P) => Math.max(1, P - 1))} disabled={page <= 1 || loading}>
          Previous
        </button>
        <span className="muted">
          Page {Math.min(page, pages)} of {pages}
        </span>
        <button className="btn" type="button" onClick={() => setPage((P) => Math.min(pages, P + 1))} disabled={page >= pages || loading}>
          Next
        </button>
      </div>
    </section>
  );
}
