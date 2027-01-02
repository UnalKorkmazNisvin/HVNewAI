import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { C_GLYPH_REFRESH } from '../../lib/catalog';
import { uiText } from '../../lib/uiTexts';
import { Glyph } from '../../components/NavPane';
import {
  C_ACTION_SPECIAL_OFFER,
  C_ENTITY_CANCELLATIONS,
  C_ENTITY_CONTRACTS,
  C_ENTITY_PERIODS,
  C_ENTITY_REVISIONS,
  C_ENTITY_ROOMS,
  C_ENTITY_SHARES,
  C_NO_FILTER,
  C_PAGE_SIZE,
  C_TYPE_ACTIONS,
  C_TYPE_PERIODS,
  C_TYPE_RATES,
  C_TYPE_ROOMS,
  C_TYPE_SPECIAL_OFFERS,
  C_TYPE_YIELD,
  C_VIEW_CHOICES,
  choiceName,
  contractFields,
  contractsRequest,
  currentSeasonId,
  flagText,
  numberText,
  parseChoices,
  rangeText,
  text,
  type ContractChoices,
  type ContractFilter,
} from './contracts';
import { ContractActions } from './ContractActions';
import { ContractRates } from './ContractRates';
import { ContractPeriods, ContractRooms } from './ContractRooms';
import { ContractYield } from './ContractYield';
import { todayIso } from '../excursion/stops';
import type { CustomScreenProps } from '../types';
import { showDate } from '../../lib/dateText';

const C_SEARCH_DELAY_MS = 400;
const C_STATUS_PUBLISHED = 1;
const C_TABS = [
  { id: 'general', text: 'General' },
  { id: 'revisions', text: 'Revisions' },
  { id: 'periods', text: 'Periods' },
  { id: 'rooms', text: 'Rooms' },
  { id: 'prices', text: 'Prices' },
  { id: 'actions', text: 'Actions' },
  { id: 'yield', text: 'Yield Management' },
  { id: 'shares', text: 'Contract Sharing' },
  { id: 'cancellations', text: 'Cancellation Terms' },
] as const;
type TabId = (typeof C_TABS)[number]['id'];
const C_TYPE_TABS: Readonly<Record<number, TabId>> = {
  [C_TYPE_PERIODS]: 'periods',
  [C_TYPE_ROOMS]: 'rooms',
  [C_TYPE_RATES]: 'prices',
  [C_TYPE_ACTIONS]: 'actions',
  [C_TYPE_SPECIAL_OFFERS]: 'actions',
  [C_TYPE_YIELD]: 'yield',
};

interface ContractDetail {
  record: EntityRow;
  revisions: EntityRow[];
  shares: EntityRow[];
  cancellations: EntityRow[];
  periods: EntityRow[];
  rooms: EntityRow[];
}

const errorText = (E: unknown, AFallback: string) => (E instanceof ApiError ? E.message : AFallback);
const statusClass = (AStatus: unknown) => `badge ${Number(AStatus) === C_STATUS_PUBLISHED ? 'badge-success' : 'badge-neutral'}`;

/**
 * Otel kontratları (masaüstü TfrmContracts): üstte sunucuda sayfalanan kontrat listesi, altta seçili kontratın
 * bilgileri, revizyonları, dönemleri, odaları, fiyatları, aksiyonları, günlük kontenjanı, paylaşımları ve iptal
 * koşulları. Contract Periods, Contract Rooms, Contract Rates, Actions ve Yield formları aynı ekranı kendi sekmesiyle açar; Special Offers da
 * Actions sekmesidir, yalnızca SPO'ları listeler. Kontrat girişi 5. aşamaya kadar eski sistemdedir; ekran yalnızca
 * görüntüler.
 */
export function ContractsScreen({ page: formPage, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [choices, setChoices] = useState<ContractChoices>(new Map());
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<ContractFilter>(C_NO_FILTER);
  // Ekran bugünün sezonuyla açılır; liste o seçilmeden okunmaz, kullanıcının sonraki seçimi de ezilmez.
  const [seasonReady, setSeasonReady] = useState(false);
  const [page, setPage] = useState(1);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [reload, setReload] = useState(0);
  const [selectedId, setSelectedId] = useState(0);
  const [detail, setDetail] = useState<ContractDetail | null>(null);
  const [revisionId, setRevisionId] = useState(0);
  const [roomId, setRoomId] = useState(0);
  const [tab, setTab] = useState<TabId>(C_TYPE_TABS[formPage.recordType] ?? 'general');
  const [listError, setListError] = useState('');
  const [error, setError] = useState('');

  // Arama yazılırken her tuşta okunmaz (masaüstündeki zamanlayıcı gibi).
  useEffect(() => {
    if (search === filter.search) return;
    const LTimer = window.setTimeout(() => {
      setFilter((F) => ({ ...F, search }));
      setPage(1);
    }, C_SEARCH_DELAY_MS);
    return () => window.clearTimeout(LTimer);
  }, [search, filter.search]);

  useEffect(() => {
    const LAbort = new AbortController();
    if (!seasonReady) setLoading(true);
    api
      .list(C_ENTITY_CONTRACTS, { Language: listLanguage, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        const LChoices = parseChoices(R.items);
        setChoices(LChoices);
        if (seasonReady) return;
        setFilter((F) => ({ ...F, seasonId: currentSeasonId(LChoices, todayIso()) }));
        setSeasonReady(true);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setListError(errorText(E, 'The selection lists could not be loaded.'));
        if (!seasonReady) setLoading(false);
      });
    return () => LAbort.abort();
    // seasonReady bağımlılık değildir: sezon seçilince seçim listesi yeniden okunmaz.
  }, [api, listLanguage, reload]);

  useEffect(() => {
    if (!seasonReady) return;
    const LAbort = new AbortController();
    setLoading(true);
    setListError('');
    api
      .list(C_ENTITY_CONTRACTS, contractsRequest(listLanguage, filter, page), LAbort.signal)
      .then((R) => {
        setRows(R.items);
        setTotal(R.total);
        // Listede kalmayan kontratın bilgileri de kapanır.
        setSelectedId((S) => (R.items.some((I) => Number(I.ContractID) === S) ? S : 0));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setRows([]);
        setTotal(0);
        setSelectedId(0);
        setListError(errorText(E, 'The contracts could not be loaded.'));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, seasonReady, filter, page, reload]);

  useEffect(() => {
    setDetail((D) => (D && Number(D.record.ContractID) === selectedId ? D : null));
    setError('');
    if (selectedId === 0) return;
    const LAbort = new AbortController();
    const LChild = { Language: listLanguage, ContractID: selectedId };
    Promise.all([
      api.item(C_ENTITY_CONTRACTS, selectedId, listLanguage, LAbort.signal),
      api.list(C_ENTITY_REVISIONS, LChild, LAbort.signal),
      api.list(C_ENTITY_SHARES, LChild, LAbort.signal),
      api.list(C_ENTITY_CANCELLATIONS, LChild, LAbort.signal),
      api.list(C_ENTITY_PERIODS, LChild, LAbort.signal),
      api.list(C_ENTITY_ROOMS, LChild, LAbort.signal),
    ])
      .then(([record, LRevisions, LShares, LCancellations, LPeriods, LRooms]) => {
        if (LAbort.signal.aborted) return;
        setDetail({
          record,
          revisions: LRevisions.items,
          shares: LShares.items,
          cancellations: LCancellations.items,
          periods: LPeriods.items,
          rooms: LRooms.items,
        });
        setRevisionId((I) => (LRevisions.items.some((R) => Number(R.RevisionID) === I) ? I : Number(LRevisions.items[0]?.RevisionID ?? 0)));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The contract could not be loaded.'));
      });
    return () => LAbort.abort();
  }, [api, listLanguage, selectedId, reload]);

  function changeFilter(AChange: Partial<ContractFilter>) {
    setFilter((F) => ({ ...F, ...AChange }));
    setPage(1);
  }

  const filterSelect = (ALabel: string, AKind: string, AValue: number, AChange: (AId: number) => void) => (
    <label className="inline-field">
      <span>{ALabel}</span>
      <select className="factsheets-select" value={AValue} onChange={(E) => AChange(Number(E.target.value))}>
        <option value={0}>All</option>
        {(choices.get(AKind) ?? []).map((C) => (
          <option key={C.id} value={C.id} translate="no">{C.name}</option>
        ))}
      </select>
    </label>
  );
  const revisionText = (AItem: EntityRow) => (Number(AItem.RevisionNo) === 0 ? uiText(catalog.uiTexts, 'First Price') : text(AItem.RevisionNo));
  // Dönemler ve odalar revizyona bağlıdır; seçim Revisions sekmesiyle ortaktır.
  const revisionRows = (ARows: EntityRow[]) => ARows.filter((R) => Number(R.RevisionID) === revisionId);
  const revisionSelect = detail && (
    <div className="contracts-revision">
      <label className="inline-field">
        <span>Revision</span>
        <select className="factsheets-select" value={revisionId} onChange={(E) => setRevisionId(Number(E.target.value))}>
          {detail.revisions.map((R) => (
            <option key={Number(R.RevisionID)} value={Number(R.RevisionID)} translate="no">{`${revisionText(R)} | ${showDate(R.DateFrom)} - ${showDate(R.DateTo)}`}</option>
          ))}
        </select>
      </label>
    </div>
  );
  const revision = detail?.revisions.find((R) => Number(R.RevisionID) === revisionId);

  return (
    <div className="contracts">
      <section className="card cascade-pane" aria-label="Contracts">
        <div className="cascade-head">
          <input className="search" type="search" placeholder="Search…" aria-label="Search contracts" value={search} onChange={(E) => setSearch(E.target.value)} />
          {filterSelect('Season', 'Season', filter.seasonId, (V) => changeFilter({ seasonId: V }))}
          {filterSelect('Tour Operator', 'Operator', filter.operatorId, (V) => changeFilter({ operatorId: V }))}
          {filterSelect('Usage', 'Usage', filter.usageId, (V) => changeFilter({ usageId: V }))}
          {filterSelect('Status', 'Status', filter.status, (V) => changeFilter({ status: V }))}
          <label className="check">
            <input type="checkbox" checked={filter.exported} onChange={(E) => changeFilter({ exported: E.target.checked })} />
            Exported Only
          </label>
          <span className="spacer" />
          <span className="muted small nowrap" role="status">{loading ? 'Loading…' : rangeText(page, rows.length, total)}</span>
          <button type="button" className="btn" onClick={() => setPage((P) => P - 1)} disabled={loading || page <= 1}>Previous</button>
          <button type="button" className="btn" onClick={() => setPage((P) => P + 1)} disabled={loading || page * C_PAGE_SIZE >= total}>Next</button>
          <button type="button" className="btn" onClick={() => setReload((R) => R + 1)} disabled={loading}>
            <Glyph glyph={C_GLYPH_REFRESH} />
            Refresh
          </button>
        </div>
        {listError && <div className="alert alert-critical" role="alert">{listError}</div>}
        <div className="table-wrap cascade-wrap">
          <table className="grid cascade-grid">
            <thead>
              <tr>
                <th className="num">Contract #</th>
                <th>Hotel</th>
                <th>Tour Operator</th>
                <th>Season</th>
                <th>Board</th>
                <th>Currency</th>
                <th>Usage</th>
                <th>Date From</th>
                <th>Date To</th>
                <th>Sales Start Date</th>
                <th>Sales End Date</th>
                <th className="num">Revisions</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {!loading && !listError && rows.length === 0 && (
                <tr>
                  <td className="empty" colSpan={13}>No records.</td>
                </tr>
              )}
              {rows.map((R) => {
                const LId = Number(R.ContractID);
                return (
                  <tr key={LId} className={`row-link${LId === selectedId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === selectedId} translate="no"
                    onClick={() => setSelectedId(LId)} onKeyDown={(E) => E.key === 'Enter' && setSelectedId(LId)}>
                    <td className="num">{LId}</td>
                    <td>{text(R.HotelName)}</td>
                    <td title={text(R.OperatorName)}>{text(R.OperatorCode)}</td>
                    <td>{text(R.SeasonCode)}</td>
                    <td>{text(R.BoardCode)}</td>
                    <td>{text(R.CurrencyCode)}</td>
                    <td>{choiceName(choices, 'Usage', R.UsageID)}</td>
                    <td>{showDate(R.DateFrom)}</td>
                    <td>{showDate(R.DateTo)}</td>
                    <td>{showDate(R.SalesFrom)}</td>
                    <td>{showDate(R.SalesTo)}</td>
                    <td className="num">{numberText(R.RevisionCount)}</td>
                    <td><span className={statusClass(R.Status)}>{choiceName(choices, 'Status', R.Status)}</span></td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </section>

      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {!detail && !error && <div className="card empty-state muted">{selectedId > 0 ? 'Loading…' : 'Select a contract.'}</div>}
      {detail && (
        <section className="card factsheets-tabs" aria-label="Contract">
          <div className="contracts-head">
            <h2 className="contracts-title" translate="no">{selectedId} | {text(detail.record.HotelName)} | {text(detail.record.OperatorName)}</h2>
            <span className="spacer" />
            {Number(detail.record.EntryOpen ?? 0) === 0 && <span className="muted small">Contracts are still entered in the old system. This screen is view only.</span>}
          </div>
          <div className="panel-tabs" role="tablist">
            {C_TABS.map((T) => (
              <button key={T.id} type="button" role="tab" aria-selected={tab === T.id} className={`panel-tab${tab === T.id ? ' active' : ''}`} onClick={() => setTab(T.id)}>{T.text}</button>
            ))}
          </div>
          {tab === 'general' && (
            <dl className="contracts-fields">
              {contractFields(detail.record, choices).map((F) => (
                <div key={F.label} className={F.wide ? 'wide' : undefined}>
                  <dt>{F.label}</dt>
                  <dd translate="no">{F.translate ? uiText(catalog.uiTexts, F.value) : F.value}</dd>
                </div>
              ))}
            </dl>
          )}
          {tab === 'revisions' && (
            <>
              <div className="table-wrap">
                <table className="grid cascade-grid">
                  <thead>
                    <tr>
                      <th>Revision No</th>
                      <th>Date From</th>
                      <th>Date To</th>
                      <th>Sales Start Date</th>
                      <th>Sales End Date</th>
                      <th>Signed Date</th>
                      <th>Status</th>
                      <th>Contract Hotel Status</th>
                      <th>Notes</th>
                    </tr>
                  </thead>
                  <tbody>
                    {detail.revisions.map((R) => {
                      const LId = Number(R.RevisionID);
                      return (
                        <tr key={LId} className={`row-link${LId === revisionId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === revisionId} translate="no"
                          onClick={() => setRevisionId(LId)} onKeyDown={(E) => E.key === 'Enter' && setRevisionId(LId)}>
                          <td>{revisionText(R)}</td>
                          <td>{showDate(R.DateFrom)}</td>
                          <td>{showDate(R.DateTo)}</td>
                          <td>{showDate(R.SalesFrom)}</td>
                          <td>{showDate(R.SalesTo)}</td>
                          <td>{showDate(R.Signed)}</td>
                          <td><span className={statusClass(R.Status)}>{choiceName(choices, 'Status', R.Status)}</span></td>
                          <td>{choiceName(choices, 'HotelStatus', R.HotelStatus)}</td>
                          <td>{text(R.Notes)}</td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
              {text(revision?.Remarks) !== '' && <p className="contracts-remarks" translate="no">{text(revision?.Remarks)}</p>}
            </>
          )}
          {tab === 'periods' && (
            <>
              {revisionSelect}
              <ContractPeriods rows={revisionRows(detail.periods)} choices={choices} />
            </>
          )}
          {tab === 'rooms' && (
            <>
              {revisionSelect}
              <ContractRooms key={selectedId} contractId={selectedId} rooms={revisionRows(detail.rooms)} roomId={roomId} onSelect={setRoomId} listLanguage={listLanguage} />
            </>
          )}
          {tab === 'prices' && (
            <>
              {revisionSelect}
              <ContractRates key={selectedId} contractId={selectedId} revisionId={revisionId} version={detail} periods={detail.periods} roomId={roomId} onSelect={setRoomId} listLanguage={listLanguage} />
            </>
          )}
          {tab === 'actions' && (
            <ContractActions key={selectedId} contractId={selectedId} categoryId={formPage.recordType === C_TYPE_SPECIAL_OFFERS ? C_ACTION_SPECIAL_OFFER : 0}
              version={detail} choices={choices} listLanguage={listLanguage} />
          )}
          {tab === 'yield' && (
            <ContractYield key={selectedId} contractId={selectedId} dateFrom={text(detail.record.DateFrom)} dateTo={text(detail.record.DateTo)} shares={detail.shares}
              version={detail} listLanguage={listLanguage} />
          )}
          {tab === 'shares' && (
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th>Tour Operator</th>
                    <th>Sharing</th>
                    <th>Exportable</th>
                    <th>Date From</th>
                    <th>Date To</th>
                    <th>Sales Start Date</th>
                    <th>Sales End Date</th>
                    <th>Notes</th>
                  </tr>
                </thead>
                <tbody>
                  {detail.shares.length === 0 && (
                    <tr>
                      <td className="empty" colSpan={8}>No records.</td>
                    </tr>
                  )}
                  {detail.shares.map((R) => (
                    <tr key={Number(R.ShareID)} translate="no">
                      <td>{text(R.OperatorName)}</td>
                      <td>{choiceName(choices, 'Sharing', R.SharingID)}</td>
                      <td>{uiText(catalog.uiTexts, flagText(R.IsExporting))}</td>
                      <td>{showDate(R.DateFrom)}</td>
                      <td>{showDate(R.DateTo)}</td>
                      <td>{showDate(R.SalesFrom)}</td>
                      <td>{showDate(R.SalesTo)}</td>
                      <td>{text(R.Remarks)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          {tab === 'cancellations' && (
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th className="num">Line</th>
                    <th className="num">Days Before Arrival</th>
                    <th className="num">Penalty Nights</th>
                  </tr>
                </thead>
                <tbody>
                  {detail.cancellations.length === 0 && (
                    <tr>
                      <td className="empty" colSpan={3}>No records.</td>
                    </tr>
                  )}
                  {detail.cancellations.map((R) => (
                    <tr key={Number(R.CancellationID)} translate="no">
                      <td className="num">{text(R.LineNo)}</td>
                      <td className="num">{text(R.DaysBefore)}</td>
                      <td className="num">{text(R.Nights)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </section>
      )}
    </div>
  );
}
