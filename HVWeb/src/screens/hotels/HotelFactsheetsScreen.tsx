import { useCallback, useEffect, useId, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { can, C_GLYPH_ADD, C_GLYPH_DELETE, C_GLYPH_REFRESH, C_GLYPH_SAVE, type ScreenLookup } from '../../lib/catalog';
import { useReportUnsaved } from '../../components/Unsaved';
import { Glyph } from '../../components/NavPane';
import { LookupSelect } from '../../components/LookupSelect';
import { log } from '../../lib/log';
import { uiText } from '../../lib/uiTexts';
import { FactsheetFiles } from './FactsheetFiles';
import { FactsheetItems } from './FactsheetItems';
import { FactsheetRooms } from './FactsheetRooms';
import { FactsheetSuggestions } from './FactsheetSuggestions';
import { useProposal } from './useProposal';
import {
  C_ENTITY_FACTSHEETS,
  C_HEADER_FIELDS,
  C_NO_CHOICES,
  C_PAGE_SIZE,
  C_PROPOSAL_FAILED,
  C_STATUS_APPROVED,
  C_STATUS_ARCHIVED,
  C_STATUS_DRAFT,
  C_STATUS_TEXTS,
  C_VIEW_CHOICES,
  applySeason,
  factsheetsFilter,
  invalidFields,
  parseChoices,
  parseFactsheets,
  roomsDiffer,
  toBody,
  toForm,
  type Choice,
  type Choices,
  type FactsheetRow,
  type FormValues,
} from './factsheets';
import type { CustomScreenProps } from '../types';
import { DateInput } from '../../components/DateInput';
import { showDate } from '../../lib/dateText';

const C_SEARCH_DELAY_MS = 400;
const C_HOTEL_LOOKUP: ScreenLookup = { entity: C_ENTITY_FACTSHEETS, field: 'HotelID', recordType: 0, targetEntity: 'hotels', targetType: 0, filterField: '', filterValue: 0, labelSets: '' };
const C_TABS = [
  { id: 'items', text: 'Features' },
  { id: 'rooms', text: 'Rooms' },
  { id: 'files', text: 'Documents' },
  { id: 'suggestions', text: 'Suggestions' },
] as const;
type TabId = (typeof C_TABS)[number]['id'];

const errorText = (E: unknown, AFallback: string) => (E instanceof ApiError ? E.message : AFallback);
const statusClass = (AStatus: number) => `badge ${AStatus === C_STATUS_APPROVED ? 'badge-success' : 'badge-neutral'}`;

/**
 * Otel FactSheet'leri (masaüstü TfrmHotelFactsheets): solda factsheet listesi, sağda seçilenin başlığı (otel, sezon,
 * geçerlilik dönemi, konsept) ve olanaklar / odalar / belgeler sekmeleri. Yalnızca taslak değişir; onay, aynı otelin
 * onaylı başka bir factsheet'iyle dönem çakışırsa sunucuda reddedilir.
 */
export function HotelFactsheetsScreen({ formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const formPrefix = useId();
  const [rows, setRows] = useState<FactsheetRow[]>([]);
  const [total, setTotal] = useState(0);
  const [choices, setChoices] = useState<Choices>(C_NO_CHOICES);
  const [search, setSearch] = useState('');
  const [searchText, setSearchText] = useState('');
  const [statusFilter, setStatusFilter] = useState(0);
  const [selectedId, setSelectedId] = useState(0);
  const [creating, setCreating] = useState(false);
  const [record, setRecord] = useState<EntityRow | null>(null);
  const [form, setForm] = useState<FormValues>(() => toForm({}, C_HEADER_FIELDS));
  const [dirty, setDirty] = useState(false);
  const [childDirty, setChildDirty] = useState(false);
  useReportUnsaved(dirty || childDirty);
  const [tab, setTab] = useState<TabId>('items');
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [listReload, setListReload] = useState(0);
  const [reload, setReload] = useState(0);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);
  // Kaydedilmemiş değişiklik varken istenen geçiş; kullanıcı onaylayınca çalışır.
  const [pending, setPending] = useState<{ run: () => void } | null>(null);
  const canCreate = can(catalog.grants, formId, 'create');
  const canUpdate = can(catalog.grants, formId, 'update');
  const canDelete = can(catalog.grants, formId, 'delete');
  const recordStatus = creating ? C_STATUS_DRAFT : Number(record?.Status ?? 0);
  const isDraft = recordStatus === C_STATUS_DRAFT;
  const editable = isDraft && (creating ? canCreate : canUpdate);
  const proposal = useProposal(selectedId, listLanguage);
  // Öneri kalmayınca sekmesi de kapanır.
  const activeTab: TabId = tab === 'suggestions' && !proposal.proposal ? 'items' : tab;
  const cardRooms = Number(record?.CardTotalRooms ?? 0);

  // Arama yazılırken her tuşta okunmaz (masaüstündeki zamanlayıcı gibi).
  useEffect(() => {
    const LTimer = window.setTimeout(() => setSearchText(search), C_SEARCH_DELAY_MS);
    return () => window.clearTimeout(LTimer);
  }, [search]);

  useEffect(() => {
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_FACTSHEETS, { Language: listLanguage, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => setChoices(parseChoices(R.items)))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The selection lists could not be loaded.'));
      });
    return () => LAbort.abort();
  }, [api, listLanguage]);

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    api
      .list(C_ENTITY_FACTSHEETS, factsheetsFilter(listLanguage, searchText, statusFilter), LAbort.signal)
      .then((R) => {
        setRows(parseFactsheets(R.items));
        setTotal(Number(R.items[0]?.TotalCount ?? 0));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The factsheets could not be loaded.'));
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, listLanguage, searchText, statusFilter, listReload]);

  useEffect(() => {
    // Aynı kayıt yeniden okunurken sekmeler kapanmaz (yarım kalan olanak girişi korunur).
    setRecord((R) => (R && Number(R.FactsheetID) === selectedId ? R : null));
    setConfirmDelete(false);
    setDirty(false);
    if (selectedId === 0) return;
    const LAbort = new AbortController();
    api
      .item(C_ENTITY_FACTSHEETS, selectedId, listLanguage, LAbort.signal)
      .then((R) => {
        setRecord(R);
        setForm(toForm(R, C_HEADER_FIELDS));
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The factsheet could not be loaded.'));
      });
    return () => LAbort.abort();
  }, [api, listLanguage, selectedId, reload]);

  /** Kaydedilmemiş değişiklik varsa geçişi bekletir. */
  function guard(ARun: () => void) {
    if (dirty || childDirty) setPending({ run: ARun });
    else ARun();
  }

  function select(AId: number) {
    setCreating(false);
    setSelectedId(AId);
    setError('');
    setStatus('');
  }

  function startNew() {
    setSelectedId(0);
    setCreating(true);
    setForm(toForm({}, C_HEADER_FIELDS));
    setError('');
    setStatus('');
  }

  function change(AField: string, AValue: string) {
    setForm((F) => (AField === 'SeasonID' ? applySeason(F, AValue, choices.seasons) : { ...F, [AField]: AValue }));
    setDirty(true);
    setStatus('');
  }

  async function send(AWork: () => Promise<void>, AFallback: string) {
    setBusy(true);
    setError('');
    setStatus('');
    try {
      await AWork();
    } catch (E) {
      setError(errorText(E, AFallback));
    } finally {
      setBusy(false);
    }
  }

  const save = () => {
    if (form.HotelID === '0') return setError('Select a hotel.');
    if (form.DateFrom === '' || form.DateTo === '') return setError('Enter the validity period.');
    if (form.DateFrom > form.DateTo) return setError('The start date cannot be later than the end date.');
    if (invalidFields(form, C_HEADER_FIELDS).length > 0) return setError('Enter the number of rooms as a whole number.');
    return void send(async () => {
      const LBody = toBody(form, C_HEADER_FIELDS);
      const LId = await api.save(C_ENTITY_FACTSHEETS, creating ? 0 : selectedId, creating ? LBody : { ...LBody, RowVersion: record?.RowVersion });
      log.info('factsheet saved', { id: LId });
      setDirty(false);
      setCreating(false);
      setSelectedId(LId);
      setReload((R) => R + 1);
      proposal.refresh();
      setListReload((R) => R + 1);
      setStatus('Saved.');
    }, 'The factsheet could not be saved.');
  };

  const changeStatus = (AStatus: number) =>
    send(async () => {
      await api.save(C_ENTITY_FACTSHEETS, selectedId, { Status: AStatus, RowVersion: record?.RowVersion });
      log.info('factsheet status changed', { id: selectedId, status: AStatus });
      setReload((R) => R + 1);
      setListReload((R) => R + 1);
      setStatus('Saved.');
    }, 'The status could not be changed.');

  const remove = () => {
    if (!confirmDelete) return setConfirmDelete(true);
    return void send(async () => {
      await api.remove(C_ENTITY_FACTSHEETS, selectedId);
      log.info('factsheet deleted', { id: selectedId });
      setDirty(false);
      setChildDirty(false);
      setSelectedId(0);
      setListReload((R) => R + 1);
      setStatus('Deleted.');
    }, 'The factsheet could not be deleted.');
  };

  // Olanak, oda ya da dosya değişince listedeki sayılar yenilenir; başlık formuna dokunulmaz.
  const childSaved = useCallback(() => setListReload((R) => R + 1), []);

  const extract = async (AFileId: number) => {
    if (await proposal.extract(AFileId)) setTab('suggestions');
  };

  // Ekleme başlığı da değiştirebilir: kayıt yeniden okunur.
  const suggestionsAdded = () => {
    setTab('items');
    setReload((R) => R + 1);
    childSaved();
  };

  const inputId = (AField: string) => `${formPrefix}-${AField}`;
  const choiceField = (AField: string, ALabel: string, AItems: Choice[], ACurrent: string) => (
    <div className="field">
      <label htmlFor={inputId(AField)}>{ALabel}</label>
      <select id={inputId(AField)} value={form[AField]} disabled={!editable || busy} onChange={(E) => change(AField, E.target.value)} translate="no">
        <option value="0">–</option>
        {form[AField] !== '0' && !AItems.some((C) => String(C.id) === form[AField]) && <option value={form[AField]}>{ACurrent}</option>}
        {AItems.map((C) => (
          <option key={C.id} value={C.id}>{C.name}</option>
        ))}
      </select>
    </div>
  );
  const opened = creating || record !== null;

  return (
    <div className="factsheets">
      <section className="card cascade-pane" aria-label="Factsheets">
        <div className="cascade-head">
          <input className="search" type="search" placeholder="Search…" aria-label="Search factsheets" value={search} onChange={(E) => setSearch(E.target.value)} />
          <label className="inline-field">
            <span>Status</span>
            <select value={statusFilter} onChange={(E) => setStatusFilter(Number(E.target.value))}>
              <option value={0}>All</option>
              {Object.entries(C_STATUS_TEXTS).map(([K, V]) => (
                <option key={K} value={K}>{V}</option>
              ))}
            </select>
          </label>
          <span className="spacer" />
          <span className="muted small nowrap">{loading ? 'Loading…' : total}</span>
          <button type="button" className="btn" onClick={() => setListReload((R) => R + 1)} disabled={loading}>
            <Glyph glyph={C_GLYPH_REFRESH} />
            Refresh
          </button>
          {canCreate && (
            <button type="button" className="btn btn-accent" onClick={() => guard(startNew)} disabled={busy}>
              <Glyph glyph={C_GLYPH_ADD} />
              New
            </button>
          )}
        </div>
        <div className="table-wrap cascade-wrap">
          <table className="grid cascade-grid">
            <thead>
              <tr>
                <th>Hotel</th>
                <th>Season</th>
                <th>Status</th>
              </tr>
            </thead>
            <tbody>
              {!loading && rows.length === 0 && (
                <tr>
                  <td className="empty" colSpan={3}>No records.</td>
                </tr>
              )}
              {rows.map((R) => (
                <tr key={R.id} className={`row-link${R.id === selectedId ? ' selected' : ''}`} tabIndex={0} aria-selected={R.id === selectedId}
                  onClick={() => R.id !== selectedId && guard(() => select(R.id))} onKeyDown={(E) => E.key === 'Enter' && R.id !== selectedId && guard(() => select(R.id))}>
                  <td>
                    {R.hotelName}
                    <div className="muted small nowrap">{R.dateFrom} – {R.dateTo}</div>
                  </td>
                  <td>{R.season}</td>
                  <td><span className={statusClass(R.status)}>{uiText(catalog.uiTexts, C_STATUS_TEXTS[R.status] ?? '')}</span></td>
                </tr>
              ))}
            </tbody>
          </table>
          {total > C_PAGE_SIZE && <p className="muted small empty-note">Only the first {C_PAGE_SIZE} records are listed. Use the search.</p>}
        </div>
      </section>

      <div className="factsheets-detail">
        {pending && (
          <div className="alert alert-caution factsheets-alert" role="alert">
            <span>Discard the unsaved changes?</span>
            <button type="button" className="btn btn-critical" onClick={() => { setDirty(false); setChildDirty(false); setPending(null); pending.run(); }}>Yes</button>
            <button type="button" className="btn btn-subtle" onClick={() => setPending(null)}>Cancel</button>
          </div>
        )}
        {error && <div className="alert alert-critical" role="alert">{error}</div>}
        {!opened && <div className="card empty-state muted">{status || (selectedId > 0 ? 'Loading…' : 'Select a factsheet or create a new one.')}</div>}
        {opened && (
          <section className="card factsheets-head" aria-label="Factsheet">
            <div className="factsheets-actions">
              <span className={statusClass(recordStatus)}>{C_STATUS_TEXTS[recordStatus]}</span>
              {recordStatus === C_STATUS_APPROVED && <span className="muted small" translate="no">{String(record?.ApprovedByName ?? '')} {showDate(String(record?.ApprovedAt ?? '').slice(0, 10))}</span>}
              <span className="spacer" />
              {status && <span className="muted nowrap" role="status">{status}</span>}
              {canDelete && !creating && recordStatus !== C_STATUS_APPROVED && (
                <>
                  {confirmDelete && <button type="button" className="btn btn-subtle" onClick={() => setConfirmDelete(false)} disabled={busy}>Keep</button>}
                  <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={remove} disabled={busy}>
                    <Glyph glyph={C_GLYPH_DELETE} />
                    {confirmDelete ? 'Confirm delete' : 'Delete'}
                  </button>
                </>
              )}
              {canUpdate && !creating && !isDraft && <button type="button" className="btn" onClick={() => void changeStatus(C_STATUS_DRAFT)} disabled={busy}>Return to Draft</button>}
              {canUpdate && !creating && recordStatus !== C_STATUS_ARCHIVED && <button type="button" className="btn" onClick={() => guard(() => void changeStatus(C_STATUS_ARCHIVED))} disabled={busy}>Archive</button>}
              {canUpdate && !creating && isDraft && (
                <button type="button" className="btn" onClick={() => void changeStatus(C_STATUS_APPROVED)} disabled={busy || dirty || childDirty} title={dirty || childDirty ? 'Save the changes first.' : undefined}>Approve</button>
              )}
              {editable && (
                <button type="button" className="btn btn-accent" onClick={save} disabled={busy || !dirty}>
                  <Glyph glyph={C_GLYPH_SAVE} />
                  Save
                </button>
              )}
            </div>
            <div className="form-grid">
              <div className="field field-wide">
                <label htmlFor={inputId('HotelID')}>Hotel</label>
                {creating ? (
                  <LookupSelect id={inputId('HotelID')} lookup={C_HOTEL_LOOKUP} value={form.HotelID} disabled={busy} listLanguage={listLanguage} onChange={(V) => change('HotelID', V)} />
                ) : (
                  <input id={inputId('HotelID')} value={String(record?.HotelName ?? '')} disabled readOnly />
                )}
              </div>
              {choiceField('SeasonID', 'Season', choices.seasons, `#${form.SeasonID}`)}
              {choiceField('BoardID', 'Board', choices.boards, `#${form.BoardID}`)}
              <div className="field">
                <label htmlFor={inputId('DateFrom')}>Date From</label>
                <DateInput id={inputId('DateFrom')} value={form.DateFrom} disabled={!editable || busy} onChange={(V) => change('DateFrom', V)} />
              </div>
              <div className="field">
                <label htmlFor={inputId('DateTo')}>Date To</label>
                <DateInput id={inputId('DateTo')} value={form.DateTo} disabled={!editable || busy} onChange={(V) => change('DateTo', V)} />
              </div>
              <div className="field">
                <label htmlFor={inputId('Concept')}>Concept</label>
                <input id={inputId('Concept')} value={form.Concept} maxLength={100} disabled={!editable || busy} onChange={(E) => change('Concept', E.target.value)} />
              </div>
              <div className="field">
                <label htmlFor={inputId('TotalRooms')}>Rooms in Document</label>
                <input id={inputId('TotalRooms')} inputMode="numeric" value={form.TotalRooms} disabled={!editable || busy} onChange={(E) => change('TotalRooms', E.target.value)} />
              </div>
              <div className="field factsheets-notes">
                <label htmlFor={inputId('Notes')}>Notes</label>
                <input id={inputId('Notes')} value={form.Notes} maxLength={1000} disabled={!editable || busy} onChange={(E) => change('Notes', E.target.value)} />
              </div>
            </div>
            {roomsDiffer(Number(form.TotalRooms), cardRooms) && (
              <p className="alert alert-caution small factsheets-diff"><span>Rooms on Hotel Card:</span> <span translate="no">{cardRooms}</span></p>
            )}
          </section>
        )}
        {record && (
          <section className="card factsheets-tabs" aria-label="Factsheet details">
            <div className="panel-tabs" role="tablist">
              {C_TABS.filter((T) => T.id !== 'suggestions' || proposal.proposal).map((T) => (
                <button key={T.id} type="button" role="tab" aria-selected={activeTab === T.id} className={`panel-tab${activeTab === T.id ? ' active' : ''}`} onClick={() => activeTab !== T.id && (childDirty ? setPending({ run: () => setTab(T.id) }) : setTab(T.id))}>
                  {T.text}
                </button>
              ))}
            </div>
            {activeTab === 'items' && <FactsheetItems key={selectedId} factsheetId={selectedId} features={choices.features} listLanguage={listLanguage} canCreate={isDraft && canCreate} canUpdate={isDraft && canUpdate} canDelete={isDraft && canDelete} onDirty={setChildDirty} onSaved={childSaved} />}
            {activeTab === 'rooms' && <FactsheetRooms key={selectedId} factsheetId={selectedId} views={choices.views} listLanguage={listLanguage} canCreate={isDraft && canCreate} canUpdate={isDraft && canUpdate} canDelete={isDraft && canDelete} onDirty={setChildDirty} onSaved={childSaved} />}
            {activeTab === 'files' && proposal.error && <div className="alert alert-critical" role="alert">{proposal.error}</div>}
            {activeTab === 'files' && <FactsheetFiles key={selectedId} factsheetId={selectedId} hotelId={Number(record.HotelID ?? 0)} listLanguage={listLanguage} canCreate={isDraft && canCreate} canUpdate={isDraft && canUpdate} canDelete={isDraft && canDelete} onSaved={childSaved} onExtract={proposal.busy || (proposal.proposal && proposal.proposal.status !== C_PROPOSAL_FAILED) ? undefined : (F) => void extract(F)} />}
            {activeTab === 'suggestions' && <FactsheetSuggestions key={selectedId} state={proposal} canAdd={isDraft && canCreate && canUpdate} canDiscard={canCreate} blocked={dirty} onAdded={suggestionsAdded} />}
          </section>
        )}
      </div>
    </div>
  );
}
