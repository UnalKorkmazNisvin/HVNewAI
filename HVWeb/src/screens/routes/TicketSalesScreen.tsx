import { useCallback, useEffect, useMemo, useRef, useState, type ComponentProps, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { can } from '../../lib/catalog';
import type { CustomScreenProps } from '../types';
import { cellText, num } from './cascade';
import { SimpleFormPanel } from './RecordFormPanel';
import { RecordGrid, exportGrid } from './RecordGrid';
import { TicketPanel } from './TicketPanel';
import {
  C_CANCEL_FIELDS,
  C_ENTITY_PAXES,
  C_ENTITY_SALES,
  C_ENTRY_CLOSED,
  C_FORM_SALES,
  C_NAMES_COLUMNS,
  C_NO_SHOW_FIELDS,
  C_OTHER_COLUMNS,
  C_PAX_COLUMNS,
  C_SALES_COLUMNS,
  C_STATUS_ACTIVE,
  C_STATUS_CANCELLED,
  C_TABS,
  C_TOUR_COLUMNS,
  C_TYPE_EXPLORER,
  C_VIEW_CHOICES,
  C_VIEW_OTHER,
  filterFields,
  firstFilter,
  formBody,
  formValues,
  isEntryOpen,
  isPaxTab,
  isoDay,
  paxFields,
  salesRequest,
  ticketActions,
  ticketCell,
  totalsText,
  tourTotals,
  type FormValues,
  type TicketTab,
} from './ticketSales';
import { DateInput } from '../../components/DateInput';

type GridProps = Omit<ComponentProps<typeof RecordGrid>, 'cell' | 'rowClass'>;

function Grid(AProps: GridProps) {
  return <RecordGrid {...AProps} cell={ticketCell} rowClass={(R) => (num(R, 'Status') === C_STATUS_CANCELLED ? 'row-muted' : '')} />;
}

type Panel = '' | 'new' | 'edit' | 'same' | 'cancel' | 'paxNew' | 'paxEdit' | 'noShow';
type Confirm = '' | 'free' | 'pax';

/** ticketsales: Satış (10318, tür 0) ve Turlar Gezgini (10317, tür 1); bilet girişi yalnızca Satış ekranındadır. */
export function TicketSalesScreen({ page, formId, title, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const { grants } = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const type = page.recordType;
  const isExplorer = type === C_TYPE_EXPLORER;
  const [choices, setChoices] = useState<EntityRow[]>([]);
  const [ready, setReady] = useState(false);
  const [filter, setFilter] = useState<FormValues>(() => firstFilter(type, isoDay(new Date())));
  const [tab, setTab] = useState<TicketTab>('tickets');
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [tourId, setTourId] = useState(-1);
  const [selectedId, setSelectedId] = useState(0);
  const [paxes, setPaxes] = useState<EntityRow[]>([]);
  const [paxId, setPaxId] = useState(0);
  const [others, setOthers] = useState<EntityRow[]>([]);
  const [loading, setLoading] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [status, setStatus] = useState('');
  const [panel, setPanel] = useState<Panel>('');
  const [confirm, setConfirm] = useState<Confirm>('');
  const gen = useRef(0);
  const [detailGen, setDetailGen] = useState(0);

  const isPax = isPaxTab(tab);
  const idField = isPax ? 'TicketPaxID' : 'TicketSaleID';
  const fields = useMemo(() => filterFields(type, choices, filter), [type, choices, filter]);
  const errorText = (E: unknown, ADefault: string) => (E instanceof ApiError ? E.message : ADefault);

  const load = useCallback(
    async (AFilter: FormValues, ATab: TicketTab, ASelectId: number) => {
      const LGen = ++gen.current;
      const LField = isPaxTab(ATab) ? 'TicketPaxID' : 'TicketSaleID';
      setRows([]);
      setSelectedId(0);
      setConfirm('');
      setError('');
      setLoading(true);
      try {
        const LResult = await api.list(C_ENTITY_SALES, salesRequest(type, ATab, filterFields(type, [], AFilter), AFilter, listLanguage));
        if (LGen !== gen.current) return;
        setRows(LResult.items);
        const LRow = LResult.items.find((R) => num(R, LField) === ASelectId) ?? LResult.items[0];
        setSelectedId(num(LRow, LField));
        setTourId((T) => (LResult.items.some((R) => num(R, 'ExcursionID') === T) ? T : -1));
        setDetailGen((G) => G + 1);
      } catch (E) {
        if (LGen === gen.current) setError(errorText(E, 'The list could not be loaded.'));
      } finally {
        if (LGen === gen.current) setLoading(false);
      }
    },
    [api, type, listLanguage],
  );

  // Ekran açılınca ya da tür değişince: seçim listeleri, sonra günün biletleri.
  useEffect(() => {
    const LAbort = new AbortController();
    const LFilter = firstFilter(type, isoDay(new Date()));
    setReady(false);
    setFilter(LFilter);
    setTab('tickets');
    api
      .list(C_ENTITY_SALES, { Language: listLanguage, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => {
        if (LAbort.signal.aborted) return;
        setChoices(R.items);
        setReady(true);
        void load(LFilter, 'tickets', 0);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The list could not be loaded.'));
      });
    return () => {
      LAbort.abort();
      gen.current++;
    };
  }, [api, type, listLanguage, load]);

  const shown = useMemo(() => (tourId === -1 ? rows : rows.filter((R) => num(R, 'ExcursionID') === tourId)), [rows, tourId]);
  const tours = useMemo(() => (isExplorer ? tourTotals(rows, isPax) : []), [isExplorer, rows, isPax]);
  const row = shown.find((R) => num(R, idField) === selectedId);
  const saleId = num(row, 'TicketSaleID');
  const rowPaxId = isPax ? selectedId : 0;

  // Seçili biletin yolcuları ve aynı misafirlerin öteki biletleri.
  useEffect(() => {
    setPaxes([]);
    setOthers([]);
    if (saleId === 0) return undefined;
    const LAbort = new AbortController();
    Promise.all([
      api.list(C_ENTITY_PAXES, { Language: listLanguage, TicketSaleID: saleId }, LAbort.signal),
      api.list(C_ENTITY_SALES, { Language: listLanguage, View: C_VIEW_OTHER, TicketSaleID: saleId }, LAbort.signal),
    ])
      .then(([P, O]) => {
        if (LAbort.signal.aborted) return;
        setPaxes(P.items);
        setPaxId((I) => num(P.items.find((R) => num(R, 'TicketPaxID') === (rowPaxId || I)) ?? P.items[0], 'TicketPaxID'));
        setOthers(O.items);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E, 'The list could not be loaded.'));
      });
    return () => LAbort.abort();
  }, [api, saleId, rowPaxId, listLanguage, detailGen]);

  // Listeden seçim hemen okunur; yazılan tarih ve bilet numarası Refresh'i bekler.
  function changeFilter(AField: string, AValue: string) {
    const LFilter = { ...filter, ...(AField === 'RegionID' ? { SubRegionID: '' } : {}), [AField]: AValue };
    setFilter(LFilter);
    if (AField !== 'DateFrom' && AField !== 'DateTo' && AField !== 'TicketCode') void load(LFilter, tab, 0);
  }

  function refresh(AEvent: FormEvent) {
    AEvent.preventDefault();
    setStatus('');
    void load(filter, tab, selectedId);
  }

  function selectTour(AId: number) {
    setTourId(AId);
    setConfirm('');
    const LRows = AId === -1 ? rows : rows.filter((R) => num(R, 'ExcursionID') === AId);
    setSelectedId(num(LRows[0], idField));
  }

  async function run(AWork: () => Promise<unknown>, AFailed: string) {
    setBusy(true);
    setError('');
    setStatus('');
    try {
      await AWork();
      await load(filter, tab, selectedId);
      setStatus('Saved.');
    } catch (E) {
      setError(errorText(E, AFailed));
    } finally {
      setBusy(false);
      setConfirm('');
    }
  }

  const saveFlag = (AFlag: string) =>
    run(() => api.save(C_ENTITY_SALES, saleId, { [AFlag]: 1, RowVersion: row?.RowVersion }), 'The record could not be saved.');

  function removeAfterConfirm(AKind: Confirm, AEntity: string, AId: number) {
    if (confirm !== AKind) setConfirm(AKind);
    else void run(() => api.remove(AEntity, AId), 'The record could not be removed.');
  }

  function saved(AId: number) {
    const LSelect = panel === 'new' || panel === 'edit' || panel === 'same' ? AId : selectedId;
    setPanel('');
    void load(filter, tab, LSelect).then(() => setStatus('Saved.'));
  }

  const exportRows = () =>
    exportGrid(title || 'Tickets', isPax ? C_NAMES_COLUMNS : C_SALES_COLUMNS, shown, ['State', 'IsNoShow'], ticketCell, listLanguage);

  const LOpen = isEntryOpen(choices);
  const canCreate = LOpen && can(grants, C_FORM_SALES, 'create');
  const canUpdate = LOpen && can(grants, C_FORM_SALES, 'update');
  const canDelete = LOpen && can(grants, C_FORM_SALES, 'delete');
  // Gelmeyen yolcuyu Turlar Gezgini yetkisi de işaretler.
  const canMark = canUpdate || (LOpen && can(grants, formId, 'update'));
  const LIdle = !busy && !loading;
  const LActions = ticketActions(isPax ? undefined : row);
  const LPax = paxes.find((P) => num(P, 'TicketPaxID') === paxId);
  const LCanEdit = LIdle && canUpdate && LActions.canEdit;
  const LCanMark = LIdle && canMark && LPax !== undefined && tab !== 'cancelled' && (isPax || num(row, 'Status') === C_STATUS_ACTIVE);
  const close = useCallback(() => setPanel(''), []);

  function renderPanel() {
    if (panel === 'new' || panel === 'edit' || panel === 'same')
      return <TicketPanel mode={panel} item={row} choices={choices} listLanguage={listLanguage} onSaved={saved} onClose={close} />;
    if (panel === 'cancel' && row)
      return (
        <SimpleFormPanel title="Cancel Ticket" subtitle={cellText(row, 'TicketCode')} entity={C_ENTITY_SALES} id={saleId} fields={C_CANCEL_FIELDS} first={{}}
          extra={{ Status: C_STATUS_CANCELLED, RowVersion: row.RowVersion }} onSaved={saved} onClose={close} />
      );
    if (panel === 'noShow' && LPax)
      return (
        <SimpleFormPanel title="No Show" subtitle={cellText(LPax, 'FullName')} entity={C_ENTITY_PAXES} id={paxId} fields={C_NO_SHOW_FIELDS}
          first={{ IsNoShow: '1', AllPaxes: '0' }} extra={{ RowVersion: LPax.RowVersion }} onSaved={saved} onClose={close} />
      );
    if (panel !== 'paxNew' && panel !== 'paxEdit') return null;
    const LFields = paxFields(choices);
    const LRow = panel === 'paxEdit' ? LPax : undefined;
    return (
      <SimpleFormPanel title="Passenger" subtitle={LRow ? cellText(LRow, 'FullName') : 'New'} entity={C_ENTITY_PAXES} id={num(LRow, 'TicketPaxID')} fields={LFields}
        first={LRow ? formValues(LFields, LRow) : { LanguageID: '0', NationalityID: '0' }}
        extra={LRow ? { RowVersion: LRow.RowVersion } : { TicketSaleID: saleId }} onSaved={saved} onClose={close} />
    );
  }

  if (!ready) return error ? <div className="alert alert-critical" role="alert">{error}</div> : <p className="muted">Loading…</p>;
  return (
    <div className="cascade">
      {!LOpen && <p className="muted">{C_ENTRY_CLOSED}</p>}
      <form className="card reports-filters" onSubmit={refresh}>
        <div className="reports-fields">
          {fields.map((F) => (
            <label key={F.field} className="reports-field">
              {F.title}
              {F.kind === 'choice' ? (
                <select value={filter[F.field] ?? ''} onChange={(E) => changeFilter(F.field, E.target.value)} disabled={busy}>
                  {!F.required && <option value="" />}
                  {(F.options ?? []).map((O) => <option key={O.id} value={O.id}>{O.name}</option>)}
                </select>
              ) : F.kind === 'date' ? (
                <DateInput value={filter[F.field] ?? ''} onChange={(V) => changeFilter(F.field, V)} disabled={busy} />
              ) : (
                <input type="text" value={filter[F.field] ?? ''} maxLength={F.maxLength} onChange={(E) => changeFilter(F.field, E.target.value)} disabled={busy} />
              )}
            </label>
          ))}
        </div>
        <div className="reports-buttons">
          <strong>{totalsText(shown, tab, listLanguage)}</strong>
          <span className="spacer" />
          {status && <span className="muted nowrap" role="status">{status}</span>}
          <button type="button" className="btn" onClick={exportRows} disabled={!LIdle || shown.length === 0}>Excel</button>
          <button type="submit" className="btn" disabled={!LIdle || !formBody(fields, filter).ok}>Refresh</button>
        </div>
      </form>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      <div className="cascade-columns" style={{ gridTemplateColumns: isExplorer ? 'minmax(0, 1fr) minmax(0, 4fr)' : 'minmax(0, 1fr)' }}>
        {isExplorer && (
          <div className="cascade-column">
            <section className="card cascade-pane" aria-label="Tours">
              <Grid columns={C_TOUR_COLUMNS} rows={tours} idField="ID" selected={tourId} language={listLanguage} loading={loading} onSelect={selectTour} />
            </section>
          </div>
        )}
        <div className="cascade-column">
          <section className="card cascade-pane" aria-label="Tickets" style={{ flex: 2 }}>
            {isExplorer ? (
              <div className="panel-tabs" role="tablist">
                {C_TABS.map((T) => (
                  <button key={T.key} type="button" role="tab" aria-selected={tab === T.key} className={`panel-tab${tab === T.key ? ' active' : ''}`} disabled={busy}
                    onClick={() => {
                      setTab(T.key);
                      void load(filter, T.key, 0);
                    }}>
                    {T.title}
                  </button>
                ))}
              </div>
            ) : (
              <div className="cascade-head">
                <h2 className="cascade-title">Tickets</h2>
                <span className="spacer" />
                <button type="button" className="btn btn-accent" onClick={() => setPanel('new')} disabled={!LIdle || !canCreate}>New Ticket</button>
                <button type="button" className="btn" onClick={() => setPanel('same')} disabled={!LIdle || !canCreate || !row}>Same Clients</button>
                <button type="button" className="btn" onClick={() => setPanel('edit')} disabled={!LCanEdit}>Edit</button>
                <button type="button" className="btn" onClick={() => void saveFlag('Recalculate')} disabled={!LCanEdit}>Recalculate</button>
                <button type="button" className="btn" onClick={() => setPanel('cancel')} disabled={!LCanEdit}>Cancel Ticket</button>
                <button type="button" className="btn" onClick={() => void saveFlag('Status')} disabled={!LIdle || !canUpdate || !LActions.canActivate}>Set Active</button>
                {confirm === 'free' && <button type="button" className="btn btn-subtle" onClick={() => setConfirm('')}>Keep</button>}
                <button type="button" className={`btn${confirm === 'free' ? ' btn-critical' : ''}`} title="Deletes the sale; the ticket can be sold again"
                  onClick={() => removeAfterConfirm('free', C_ENTITY_SALES, saleId)} disabled={!LIdle || !canDelete || !LActions.canFree}>
                  {confirm === 'free' ? 'Confirm set as free' : 'Set as Free'}
                </button>
              </div>
            )}
            <Grid columns={isPax ? C_NAMES_COLUMNS : C_SALES_COLUMNS} rows={shown} idField={idField} selected={selectedId} language={listLanguage} loading={loading}
              onSelect={(AId) => {
                setSelectedId(AId);
                setConfirm('');
              }} />
          </section>
          <div className="ticket-details">
            <section className="card cascade-pane" aria-label="Passengers">
              <div className="cascade-head">
                <h2 className="cascade-title">Passengers</h2>
                <span className="spacer" />
                {!isExplorer && (
                  <>
                    <button type="button" className="btn" onClick={() => setPanel('paxNew')} disabled={!LCanEdit}>New</button>
                    <button type="button" className="btn" onClick={() => setPanel('paxEdit')} disabled={!LCanEdit || !LPax}>Edit</button>
                    {confirm === 'pax' && <button type="button" className="btn btn-subtle" onClick={() => setConfirm('')}>Keep</button>}
                    <button type="button" className={`btn${confirm === 'pax' ? ' btn-critical' : ''}`} onClick={() => removeAfterConfirm('pax', C_ENTITY_PAXES, paxId)} disabled={!LCanEdit || !LPax}>
                      {confirm === 'pax' ? 'Confirm remove' : 'Remove'}
                    </button>
                  </>
                )}
                <button type="button" className="btn" onClick={() => setPanel('noShow')} disabled={!LCanMark}>No Show</button>
              </div>
              <Grid columns={C_PAX_COLUMNS} rows={paxes} idField="TicketPaxID" selected={paxId} language={listLanguage}
                onSelect={(AId) => {
                  setPaxId(AId);
                  setConfirm('');
                }} />
            </section>
            <section className="card cascade-pane" aria-label="Other Tickets">
              <div className="cascade-head"><h2 className="cascade-title">Other Tickets</h2></div>
              <Grid columns={C_OTHER_COLUMNS} rows={others} idField="TicketSaleID" selected={0} language={listLanguage} />
            </section>
          </div>
        </div>
      </div>
      {renderPanel()}
    </div>
  );
}
