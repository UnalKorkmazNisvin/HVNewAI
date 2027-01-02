import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { can, C_GLYPH_REFRESH } from '../../lib/catalog';
import { log } from '../../lib/log';
import { Glyph } from '../../components/NavPane';
import { C_VIEW_CHOICES, choiceName, parseChoices, text, type ContractChoices } from './contracts';
import {
  addHotelsBody,
  C_DOCUMENTS,
  C_ENTITY_EDF_CONTRACTS,
  C_ENTITY_EDF_DOCUMENTS,
  C_ENTITY_EDF_HOTELS,
  C_VIEW_EXPORTED,
  C_VIEW_LISTED,
  defaultFilter,
  documentFileName,
  edfContractsRequest,
  type EdfFilter,
} from './edf';
import type { CustomScreenProps } from '../types';
import { showDate } from '../../lib/dateText';

const C_SEARCH_DELAY_MS = 400;
const errorText = (E: unknown, AFallback: string) => (E instanceof ApiError ? E.message : AFallback);
const dateTimeText = (AValue: unknown) => showDate(text(AValue).slice(0, 16));

/**
 * EDF & Giata Control (masaüstü TfrmEdfControl): iki sayfa. EDF Hotels aktarılan kontratı olan otelleri EDF listesiyle
 * karşılaştırır ve eksikleri ekler; XML Control seçilen kontratın sunucuda hazırlanan XML belgelerini gösterir.
 */
export function EdfControlScreen(AProps: CustomScreenProps) {
  const [page, setPage] = useState<'hotels' | 'xml'>('hotels');
  // İkinci sayfa ilk açılışında okunur; sonra sayfa değişince süzgeç ve seçim korunur.
  const [xmlOpened, setXmlOpened] = useState(false);
  return (
    <div className="edf">
      <div className="panel-tabs" role="tablist">
        <button type="button" role="tab" aria-selected={page === 'hotels'} className={`panel-tab${page === 'hotels' ? ' active' : ''}`} onClick={() => setPage('hotels')}>EDF Hotels</button>
        <button type="button" role="tab" aria-selected={page === 'xml'} className={`panel-tab${page === 'xml' ? ' active' : ''}`}
          onClick={() => {
            setPage('xml');
            setXmlOpened(true);
          }}>XML Control</button>
      </div>
      <div className="edf-page" hidden={page !== 'hotels'}><EdfHotels {...AProps} /></div>
      {xmlOpened && <div className="edf-page" hidden={page !== 'xml'}><EdfXml {...AProps} /></div>}
    </div>
  );
}

function EdfHotels({ formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [exported, setExported] = useState<EntityRow[]>([]);
  const [listed, setListed] = useState<EntityRow[]>([]);
  const [checked, setChecked] = useState<ReadonlySet<number>>(new Set());
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [reload, setReload] = useState(0);
  const [error, setError] = useState('');
  const [added, setAdded] = useState<number | null>(null);
  const canAdd = can(catalog.grants, formId, 'create');

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    Promise.all([
      api.list(C_ENTITY_EDF_HOTELS, { Language: listLanguage, View: C_VIEW_EXPORTED }, LAbort.signal),
      api.list(C_ENTITY_EDF_HOTELS, { Language: listLanguage, View: C_VIEW_LISTED }, LAbort.signal),
    ])
      .then(([LExported, LListed]) => {
        if (LAbort.signal.aborted) return;
        setExported(LExported.items);
        setListed(LListed.items);
        setChecked(new Set());
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The hotels could not be loaded.'));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, reload]);

  function toggle(AId: number) {
    setChecked((C) => {
      const LNext = new Set(C);
      if (!LNext.delete(AId)) LNext.add(AId);
      return LNext;
    });
  }

  async function add() {
    setBusy(true);
    setError('');
    setAdded(null);
    try {
      const LAdded = await api.save(C_ENTITY_EDF_HOTELS, 0, addHotelsBody(checked));
      log.info('edf hotels added', { added: LAdded });
      setAdded(LAdded);
      setReload((R) => R + 1);
    } catch (E) {
      setError(errorText(E, 'The hotels could not be added.'));
    } finally {
      setBusy(false);
    }
  }

  const missing = exported.filter((R) => Number(R.IsListed) !== 1).length;
  const allChecked = exported.length > 0 && checked.size === exported.length;
  const hotelHeads = (
    <>
      <th className="num">Record Id</th>
      <th>Hotel Code</th>
      <th>Hotel</th>
      <th>Giata Code</th>
      <th>Truva ID</th>
    </>
  );
  const hotelCells = (ARow: EntityRow) => (
    <>
      <td className="num">{text(ARow.HotelID)}</td>
      <td>{text(ARow.HotelCode)}</td>
      <td>{text(ARow.HotelName)}</td>
      <td>{text(ARow.GiataCode)}</td>
      <td>{text(ARow.TruvaID)}</td>
    </>
  );

  return (
    <>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="edf-split">
        <section className="card cascade-pane" aria-label="Exported Hotels">
          <div className="cascade-head">
            <h2 className="contracts-title">Exported Hotels</h2>
            <span className="muted small nowrap" role="status">{loading ? 'Loading…' : `${exported.length} (${missing})`}</span>
            <span className="edf-missing small">Not in the EDF list</span>
            <span className="spacer" />
            {added !== null && <span className="muted small nowrap" role="status"><span>Added</span>{`: ${added}`}</span>}
            {canAdd && <button type="button" className="btn btn-accent" disabled={loading || busy || checked.size === 0} onClick={() => void add()}>Add</button>}
            <button type="button" className="btn" disabled={loading || busy} onClick={() => setReload((R) => R + 1)}>
              <Glyph glyph={C_GLYPH_REFRESH} />
              Refresh
            </button>
          </div>
          <div className="table-wrap cascade-wrap">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  {canAdd && (
                    <th><input type="checkbox" aria-label="Select All" checked={allChecked} disabled={busy} onChange={() => setChecked(allChecked ? new Set() : new Set(exported.map((R) => Number(R.HotelID))))} /></th>
                  )}
                  {hotelHeads}
                </tr>
              </thead>
              <tbody>
                {!loading && exported.length === 0 && <tr><td className="empty" colSpan={6}>No records.</td></tr>}
                {exported.map((R) => {
                  const LId = Number(R.HotelID);
                  return (
                    <tr key={LId} className={Number(R.IsListed) === 1 ? undefined : 'edf-missing'} translate="no">
                      {canAdd && <td><input type="checkbox" aria-label={text(R.HotelName)} checked={checked.has(LId)} disabled={busy} onChange={() => toggle(LId)} /></td>}
                      {hotelCells(R)}
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
        <section className="card cascade-pane" aria-label="EDF Hotel List">
          <div className="cascade-head">
            <h2 className="contracts-title">EDF Hotel List</h2>
            <span className="muted small nowrap">{loading ? '' : listed.length}</span>
          </div>
          <div className="table-wrap cascade-wrap">
            <table className="grid cascade-grid">
              <thead><tr>{hotelHeads}<th>User</th><th>Terminal</th><th>Date</th></tr></thead>
              <tbody>
                {!loading && listed.length === 0 && <tr><td className="empty" colSpan={8}>No records.</td></tr>}
                {listed.map((R) => (
                  <tr key={Number(R.RecordID)} translate="no">
                    {hotelCells(R)}
                    <td>{text(R.UserName)}</td>
                    <td>{text(R.UserTerminal)}</td>
                    <td className="nowrap">{dateTimeText(R.UserDate)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      </div>
    </>
  );
}

function EdfXml({ listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [choices, setChoices] = useState<ContractChoices>(new Map());
  const [filter, setFilter] = useState<EdfFilter | null>(null);
  const [search, setSearch] = useState('');
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [reload, setReload] = useState(0);
  const [selectedId, setSelectedId] = useState(0);
  const [documentId, setDocumentId] = useState(1);
  const [edfDocument, setEdfDocument] = useState<EntityRow | null>(null);
  const [error, setError] = useState('');
  const [documentError, setDocumentError] = useState('');
  const operatorId = filter?.operatorId ?? 0;

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_EDF_CONTRACTS, { Language: listLanguage, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        const LChoices = parseChoices(R.items);
        setChoices(LChoices);
        setFilter((F) => F ?? defaultFilter(R.items, LChoices));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(errorText(E, 'The selection lists could not be loaded.'));
        setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, reload]);

  // Arama yazılırken her tuşta okunmaz.
  useEffect(() => {
    const LTimer = window.setTimeout(() => setFilter((F) => (F && F.search !== search ? { ...F, search } : F)), C_SEARCH_DELAY_MS);
    return () => window.clearTimeout(LTimer);
  }, [search]);

  useEffect(() => {
    if (!filter) return;
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    api
      .list(C_ENTITY_EDF_CONTRACTS, edfContractsRequest(listLanguage, filter), LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setRows(R.items);
        setTotal(R.total);
        setSelectedId((S) => (R.items.some((I) => Number(I.RevisionID) === S) ? S : 0));
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setRows([]);
        setTotal(0);
        setSelectedId(0);
        setError(errorText(E, 'The contracts could not be loaded.'));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, filter, reload]);

  useEffect(() => {
    setEdfDocument(null);
    setDocumentError('');
    if (selectedId === 0 || operatorId === 0) return;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_EDF_DOCUMENTS, { Language: listLanguage, RevisionID: selectedId, OperatorID: operatorId, Document: documentId }, LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setEdfDocument(R.items[0] ?? {});
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setDocumentError(errorText(E, 'The document could not be prepared.'));
      });
    return () => LAbort.abort();
  }, [api, listLanguage, selectedId, operatorId, documentId, reload]);

  function saveAs() {
    if (!edfDocument) return;
    const LUrl = URL.createObjectURL(new Blob([text(edfDocument.XmlText)], { type: 'application/xml' }));
    const LLink = document.createElement('a');
    LLink.href = LUrl;
    LLink.download = documentFileName(edfDocument);
    LLink.click();
    URL.revokeObjectURL(LUrl);
  }

  const filterSelect = (ALabel: string, AKind: string, AValue: number, AHasAll: boolean, AChange: (AId: number) => Partial<EdfFilter>) => (
    <label className="inline-field">
      <span>{ALabel}</span>
      <select className="factsheets-select" value={AValue} disabled={!filter}
        onChange={(E) => {
          const LChange = AChange(Number(E.target.value));
          setFilter((F) => F && { ...F, ...LChange });
        }}>
        {AHasAll && <option value={0}>All</option>}
        {(choices.get(AKind) ?? []).map((C) => <option key={C.id} value={C.id} translate="no">{C.name}</option>)}
      </select>
    </label>
  );
  const xml = text(edfDocument?.XmlText);

  return (
    <>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="edf-split">
        <section className="card cascade-pane" aria-label="Contracts">
          <div className="cascade-head">
            <input className="search" type="search" placeholder="Search…" aria-label="Search contracts" value={search} onChange={(E) => setSearch(E.target.value)} />
            {filterSelect('Season', 'Season', filter?.seasonId ?? 0, true, (V) => ({ seasonId: V }))}
            {filterSelect('Tour Operator', 'Operator', operatorId, false, (V) => ({ operatorId: V }))}
            {filterSelect('Status', 'Status', filter?.status ?? 0, true, (V) => ({ status: V }))}
            <span className="spacer" />
            <span className="muted small nowrap" role="status">{loading ? 'Loading…' : `${rows.length} / ${total}`}</span>
            <button type="button" className="btn" disabled={loading} onClick={() => setReload((R) => R + 1)}>
              <Glyph glyph={C_GLYPH_REFRESH} />
              Refresh
            </button>
          </div>
          <div className="table-wrap cascade-wrap">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  <th>Hotel</th>
                  <th className="num">Contract #</th>
                  <th className="num">Revision No</th>
                  <th>Region</th>
                  <th>Season</th>
                  <th>Tour Operator</th>
                  <th>Board</th>
                  <th>Currency</th>
                  <th>Date From</th>
                  <th>Date To</th>
                  <th>Sales Start Date</th>
                  <th>Sales End Date</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {!loading && !error && rows.length === 0 && <tr><td className="empty" colSpan={13}>No records.</td></tr>}
                {rows.map((R) => {
                  const LId = Number(R.RevisionID);
                  return (
                    <tr key={LId} className={`row-link${LId === selectedId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === selectedId} translate="no"
                      onClick={() => setSelectedId(LId)} onKeyDown={(E) => E.key === 'Enter' && setSelectedId(LId)}>
                      <td>{text(R.HotelName)}</td>
                      <td className="num">{text(R.ContractID)}</td>
                      <td className="num">{text(R.RevisionNo)}</td>
                      <td>{text(R.RegionName)}</td>
                      <td>{text(R.SeasonCode)}</td>
                      <td>{text(R.OperatorCode)}</td>
                      <td>{text(R.BoardCode)}</td>
                      <td>{text(R.CurrencyCode)}</td>
                      <td>{showDate(R.DateFrom)}</td>
                      <td>{showDate(R.DateTo)}</td>
                      <td>{showDate(R.SalesFrom)}</td>
                      <td>{showDate(R.SalesTo)}</td>
                      <td>{choiceName(choices, 'Status', R.Status)}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
        <section className="card cascade-pane edf-document" aria-label="XML">
          <div className="panel-tabs" role="tablist">
            {C_DOCUMENTS.map((D) => (
              <button key={D.id} type="button" role="tab" aria-selected={documentId === D.id} className={`panel-tab${documentId === D.id ? ' active' : ''}`} onClick={() => setDocumentId(D.id)}>{D.text}</button>
            ))}
            <span className="spacer" />
            <button type="button" className="btn" disabled={xml === ''} onClick={() => void navigator.clipboard?.writeText(xml)}>Copy</button>
            <button type="button" className="btn" disabled={xml === ''} onClick={saveAs}>Save As...</button>
          </div>
          {documentError && <div className="alert alert-critical" role="alert">{documentError}</div>}
          {xml !== '' && <textarea className="edf-xml" readOnly wrap="off" spellCheck={false} aria-label="XML" value={xml} />}
          {xml === '' && !documentError && (
            <div className="empty-state muted">
              {selectedId === 0 ? 'Select a contract.' : edfDocument ? 'The contract is not exported to this operator.' : 'Loading…'}
            </div>
          )}
        </section>
      </div>
    </>
  );
}
