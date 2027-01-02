import { useCallback, useEffect, useMemo, useState } from 'react';
import { Link } from 'react-router';
import { useAuth } from '../../src/auth/AuthContext';
import { ApiError } from '../../src/api/http';
import { BrandMark, BrandName } from '../../src/components/Brand';
import { Glyph } from '../../src/components/Glyph';
import { LanguageSwitch, useTexts } from './LanguageContext';
import { RequestPanel } from './RequestPanel';
import { errorText } from './texts';
import {
  C_PAGE_SIZE,
  C_STATUS_REJECTED,
  C_STATUS_WAITING,
  confirmAnswer,
  dateText,
  paxText,
  requestsApi,
  statusText,
  timeText,
  typeText,
  type PortalAnswer,
  type PortalRequestRow,
  type PortalUser,
  type RequestFilter,
  type RequestView,
} from './requests';
import { DateInput } from '../../src/components/DateInput';

const C_VIEWS: RequestView[] = ['waiting', 'answered', 'cancelled'];
const C_SEARCH_DELAY_MS = 400;
/** Açık duran sayfada yeni istekler görünsün; seçim ya da panel varken yenilenmez. */
const C_REFRESH_MS = 120000;
const C_FILTER: RequestFilter = { view: 'waiting', hotelID: 0, search: '', arrivalFrom: '', arrivalTo: '', page: 1 };
const C_HTTP_CONFLICT = 409;
const C_HTTP_NOT_FOUND = 404;

export function RequestsPage() {
  const { authorizedRequest, logout } = useAuth();
  const { language, T } = useTexts();
  const api = useMemo(() => requestsApi(authorizedRequest), [authorizedRequest]);

  const [me, setMe] = useState<PortalUser | null>(null);
  const [filter, setFilter] = useState<RequestFilter>(C_FILTER);
  const [searchText, setSearchText] = useState('');
  const [rows, setRows] = useState<PortalRequestRow[]>([]);
  const [total, setTotal] = useState(0);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<unknown>(null);
  const [answerError, setAnswerError] = useState<string | null>(null);
  const [selected, setSelected] = useState<ReadonlySet<number>>(new Set());
  const [asking, setAsking] = useState(false);
  const [busy, setBusy] = useState(false);
  const [openID, setOpenID] = useState<number | null>(null);
  const [version, setVersion] = useState(0);
  const reload = useCallback(() => setVersion((V) => V + 1), []);

  // Yazma bitince arar; sayfa başa döner.
  useEffect(() => {
    const LTimer = setTimeout(
      () => setFilter((F) => (F.search === searchText ? F : { ...F, search: searchText, page: 1 })),
      C_SEARCH_DELAY_MS,
    );
    return () => clearTimeout(LTimer);
  }, [searchText]);

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setSelected(new Set());
    setAsking(false);
    Promise.all([api.me(language, LAbort.signal), api.list(filter, language, LAbort.signal)])
      .then(([AUser, AList]) => {
        setMe(AUser);
        setRows(AList.rows);
        setTotal(AList.total);
        setError(null);
        // Son sayfadaki isteklerin hepsi cevaplanınca sayfa boş kalmasın.
        if (AList.rows.length === 0 && filter.page > 1) setFilter((F) => ({ ...F, page: 1 }));
      })
      .catch((E: unknown) => {
        if (LAbort.signal.aborted) return;
        // Eski satırlar yeni süzgecin sonucu sanılmasın.
        setRows([]);
        setTotal(0);
        setError(E);
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, filter, language, version]);

  const isIdle = openID === null && selected.size === 0 && !busy;
  useEffect(() => {
    if (!isIdle) return;
    const LTimer = setInterval(() => {
      if (document.visibilityState === 'visible') reload();
    }, C_REFRESH_MS);
    return () => clearInterval(LTimer);
  }, [isIdle, reload]);

  function change(AChange: Partial<RequestFilter>) {
    setAnswerError(null);
    setFilter((F) => ({ ...F, page: 1, ...AChange }));
  }

  function toggle(AID: number) {
    setAsking(false);
    setSelected((S) => {
      const LNext = new Set(S);
      if (!LNext.delete(AID)) LNext.add(AID);
      return LNext;
    });
  }

  /** Cevabı yazar; hatayı döndürür. Satır bu arada değiştiyse açık panel eskimiştir: kapanır, liste yenilenir. */
  const answer = useCallback(
    async (AAnswers: PortalAnswer[]): Promise<{ text: string } | null> => {
      try {
        await api.answer(AAnswers);
        setAnswerError(null);
        reload();
        return null;
      } catch (E) {
        const LText = errorText(E, T, 'answer');
        if (E instanceof ApiError && (E.status === C_HTTP_CONFLICT || E.status === C_HTTP_NOT_FOUND)) {
          setOpenID(null);
          setAnswerError(LText);
          reload();
        }
        return { text: LText };
      }
    },
    [api, reload, T],
  );

  const answerOne = useCallback(
    async (AAnswer: PortalAnswer) => {
      const LError = await answer([AAnswer]);
      if (LError === null) setOpenID(null);
      return LError?.text ?? null;
    },
    [answer],
  );

  async function confirmSelected() {
    if (busy) return;
    setBusy(true);
    const LError = await answer(rows.filter((R) => selected.has(R.confirmationID)).map((R) => confirmAnswer(R)));
    setAnswerError(LError?.text ?? null);
    setAsking(false);
    setBusy(false);
  }

  const loadDetail = useCallback((AID: number, ASignal: AbortSignal) => api.detail(AID, language, ASignal), [api, language]);
  const closePanel = useCallback(() => setOpenID(null), []);

  const hotels = me?.hotels ?? [];
  const isMany = hotels.length > 1;
  const counted = hotels.filter((H) => filter.hotelID === 0 || H.hotelID === filter.hotelID);
  const waiting = counted.reduce((ASum, H) => ASum + H.waiting, 0);
  const overdue = counted.reduce((ASum, H) => ASum + H.overdue, 0);
  const isWaitingView = filter.view === 'waiting';
  const canAnswer = me?.isOpen === true;
  const canSelect = isWaitingView && canAnswer;
  const pages = Math.max(1, Math.ceil(total / C_PAGE_SIZE));
  const columns = 9 + (canSelect ? 1 : 0) + (isMany ? 1 : 0);
  const isAllSelected = rows.length > 0 && rows.every((R) => selected.has(R.confirmationID));

  return (
    <div className="portal">
      <header className="nav-header portal-header">
        <BrandMark size={24} />
        <BrandName className="brand" />
        <span className="spacer" />
        <span className="header-user muted">{me?.fullName}</span>
        <LanguageSwitch />
        <Link className="icon-btn" to="/change-password" aria-label={T.changePassword} title={T.changePassword}>
          <Glyph glyph="lockClosed" />
        </Link>
        <button type="button" className="icon-btn" onClick={() => void logout()} aria-label={T.signOut} title={T.signOut}>
          <Glyph glyph="signOut" />
        </button>
      </header>

      <main className="portal-content">
        <div className="page-head">
          <h1 className="title">{T.title}</h1>
          {isMany && (
            <label className="inline-field">
              <span>{T.hotel}</span>
              <select value={filter.hotelID} onChange={(E) => change({ hotelID: Number(E.target.value) })}>
                <option value={0}>{T.allHotels}</option>
                {hotels.map((H) => (
                  <option key={H.hotelID} value={H.hotelID}>
                    {H.waiting > 0 ? `${H.hotelName} (${H.waiting})` : H.hotelName}
                  </option>
                ))}
              </select>
            </label>
          )}
          {!isMany && hotels.length === 1 && <span className="muted">{hotels[0].hotelName}</span>}
        </div>

        {me && !me.isOpen && <div className="alert alert-caution portal-alert">{T.notOpen}</div>}
        {me && hotels.length === 0 && <div className="alert alert-caution portal-alert">{T.noHotel}</div>}
        {error !== null && (
          <div className="alert alert-critical portal-alert" role="alert">
            {errorText(error, T, 'load')}{' '}
            <button type="button" className="btn btn-subtle" onClick={reload}>
              {T.retry}
            </button>
          </div>
        )}
        {answerError !== null && (
          <div className="alert alert-critical portal-alert" role="alert">
            {answerError}
          </div>
        )}

        <section className="card list-card">
          <div className="panel-tabs">
            {C_VIEWS.map((V) => (
              <button
                key={V}
                type="button"
                className={`panel-tab${filter.view === V ? ' active' : ''}`}
                aria-pressed={filter.view === V}
                onClick={() => change({ view: V })}
              >
                {T[V]}
                {V === 'waiting' && waiting > 0 && ` (${waiting})`}
              </button>
            ))}
          </div>
          <div className="list-toolbar">
            <input
              className="search"
              type="search"
              placeholder={T.search}
              aria-label={T.search}
              value={searchText}
              onChange={(E) => setSearchText(E.target.value)}
            />
            <label className="inline-field">
              <span>{T.arrivalFrom}</span>
              <DateInput className="search portal-date" value={filter.arrivalFrom} onChange={(V) => change({ arrivalFrom: V })} />
            </label>
            <label className="inline-field">
              <span>{T.arrivalTo}</span>
              <DateInput className="search portal-date" value={filter.arrivalTo} onChange={(V) => change({ arrivalTo: V })} />
            </label>
            {isWaitingView && overdue > 0 && (
              <span className="badge badge-caution">
                {T.overdue}: {overdue}
              </span>
            )}
            <span className="spacer" />
            {isWaitingView && selected.size > 0 && !asking && (
              <button type="button" className="btn btn-accent" onClick={() => setAsking(true)}>
                {T.confirmSelected} ({selected.size})
              </button>
            )}
            <button type="button" className="btn" onClick={reload} disabled={loading}>
              <Glyph glyph="arrowSync" />
              {T.refresh}
            </button>
          </div>
          {asking && (
            <div className="alert alert-caution portal-ask" role="alertdialog" aria-label={T.confirmSelected}>
              <span>
                {T.bulkQuestion} ({selected.size})
              </span>
              <button type="button" className="btn btn-accent" disabled={busy} autoFocus onClick={() => void confirmSelected()}>
                {busy ? T.saving : T.confirm}
              </button>
              <button type="button" className="btn" disabled={busy} onClick={() => setAsking(false)}>
                {T.cancel}
              </button>
            </div>
          )}

          <div className="table-wrap">
            <table className="grid" aria-busy={loading}>
              <thead>
                <tr>
                  {canSelect && (
                    <th>
                      <input
                        type="checkbox"
                        aria-label={T.selectAll}
                        checked={isAllSelected}
                        disabled={busy || rows.length === 0}
                        onChange={() => {
                          setAsking(false);
                          setSelected(isAllSelected ? new Set() : new Set(rows.map((R) => R.confirmationID)));
                        }}
                      />
                    </th>
                  )}
                  <th>{T.type}</th>
                  <th>{T.guest}</th>
                  <th>{T.voucher}</th>
                  {isMany && <th>{T.hotel}</th>}
                  <th>{T.room}</th>
                  <th>{T.arrival}</th>
                  <th>{T.departure}</th>
                  <th>{T.nights}</th>
                  <th title={T.pax}>{T.paxShort}</th>
                  <th>{isWaitingView ? T.dueAt : T.answer}</th>
                </tr>
              </thead>
              <tbody>
                {rows.map((R) => (
                  <tr key={R.confirmationID} className="row-link" onClick={() => setOpenID(R.confirmationID)}>
                    {canSelect && (
                      <td data-label={T.select} onClick={(E) => E.stopPropagation()}>
                        <input
                          type="checkbox"
                          aria-label={`${T.select}: ${R.voucher}`}
                          checked={selected.has(R.confirmationID)}
                          disabled={busy}
                          onChange={() => toggle(R.confirmationID)}
                        />
                      </td>
                    )}
                    <td data-label={T.type}>
                      <span className={`badge ${R.requestType === 1 ? 'badge-success' : R.requestType === 2 ? 'badge-caution' : 'badge-neutral'}`}>
                        {typeText(R.requestType, T)}
                      </span>
                    </td>
                    <td data-label={T.guest}>{R.guestName || '-'}</td>
                    <td data-label={T.voucher}>
                      {/* Klavyeyle açma: satırın kendisi yalnızca fareyle tıklanır. */}
                      <button type="button" className="portal-link">
                        {R.voucher || R.confirmationID}
                      </button>
                    </td>
                    {isMany && <td data-label={T.hotel}>{R.hotelName}</td>}
                    <td data-label={T.room}>{[R.roomName, R.boardCode].filter(Boolean).join(' / ') || '-'}</td>
                    <td data-label={T.arrival}>{dateText(R.arrivalDate) || '-'}</td>
                    <td data-label={T.departure}>{dateText(R.departureDate) || '-'}</td>
                    <td data-label={T.nights}>{R.nights ?? '-'}</td>
                    <td data-label={T.paxShort}>{paxText(R) || '-'}</td>
                    <td data-label={isWaitingView ? T.dueAt : T.answer}>
                      {R.status === C_STATUS_WAITING ? (
                        <>
                          {timeText(R.dueAt) || '-'} {R.isOverdue && <span className="badge badge-caution">{T.overdue}</span>}
                        </>
                      ) : (
                        <>
                          <span className={`badge ${R.status === C_STATUS_REJECTED ? 'badge-caution' : 'badge-success'}`}>{statusText(R.status, T)}</span>{' '}
                          {R.confirmationNo}
                        </>
                      )}
                    </td>
                  </tr>
                ))}
                {rows.length === 0 && (
                  <tr>
                    <td className="empty" colSpan={columns}>
                      {loading ? T.loading : isWaitingView && filter.search === '' && !filter.arrivalFrom && !filter.arrivalTo ? T.noWaiting : T.noRows}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
          {pages > 1 && (
            <div className="pager">
              <span className="muted">
                {filter.page} / {pages} ({total})
              </span>
              <button type="button" className="btn" disabled={loading || filter.page <= 1} onClick={() => change({ page: filter.page - 1 })}>
                {T.previous}
              </button>
              <button type="button" className="btn" disabled={loading || filter.page >= pages} onClick={() => change({ page: filter.page + 1 })}>
                {T.next}
              </button>
            </div>
          )}
        </section>
      </main>

      {openID !== null && <RequestPanel key={openID} confirmationID={openID} canAnswer={canAnswer} load={loadDetail} onAnswer={answerOne} onClose={closePanel} />}
    </div>
  );
}
