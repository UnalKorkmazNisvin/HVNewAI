import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import { uiText } from '../../lib/uiTexts';
import {
  C_CONFIRMATION_NAMES,
  C_ENTITY_ALLOTMENT_ACTION_ITEMS,
  C_ENTITY_ALLOTMENT_ACTIONS,
  C_ENTITY_ALLOTMENT_HISTORY,
  C_ENTITY_ALLOTMENTS,
  C_FREE_SALE,
  C_PAGE_SIZE,
  C_YIELD_VALUES,
  addMonths,
  firstMonth,
  flagText,
  isWeekend,
  monthDays,
  numberText,
  rangeText,
  text,
  timeText,
  yieldRows,
  yieldState,
  type YieldField,
} from './contracts';
import { showDate } from '../../lib/dateText';

interface ContractYieldProps {
  contractId: number;
  dateFrom: string;
  dateTo: string;
  /** Kontratı kullanan operatörler (contractshares). */
  shares: EntityRow[];
  /** Kontrat yeniden okununca değişir; kontenjan da yeniden okunur. */
  version: unknown;
  listLanguage: string;
}

interface SelectedDay {
  roomId: number;
  date: string;
}

const today = () => new Date().toISOString().slice(0, 10);
const errorText = (E: unknown) => (E instanceof ApiError ? E.message : 'The allotment could not be loaded.');
const confirmationClass = (AValue: unknown) => `badge ${['badge-caution', 'badge-success', '', 'badge-neutral'][Number(AValue ?? 0)] ?? 'badge-neutral'}`;

/** İsteği okur; istek değişince önceki yanıt atılır. ARequest null ise okunmaz. */
function useList(AEntity: string, ARequest: ListRequest | null, AVersion: unknown) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [loaded, setLoaded] = useState<{ key: string; items: EntityRow[]; total: number } | null>(null);
  const [error, setError] = useState('');
  const LKey = ARequest ? JSON.stringify(ARequest) : '';

  useEffect(() => {
    setError('');
    if (LKey === '') return;
    const LAbort = new AbortController();
    api
      .list(AEntity, JSON.parse(LKey) as ListRequest, LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setLoaded({ key: LKey, items: R.items, total: R.total });
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E));
      });
    return () => LAbort.abort();
  }, [api, AEntity, LKey, AVersion]);

  const LCurrent = loaded?.key === LKey ? loaded : null;
  return { items: LCurrent?.items ?? null, total: LCurrent?.total ?? 0, error };
}

/**
 * Kontratın günlük kontenjanı ve satış durumu: seçilen ayın oda x gün tablosu (bütün kontrat ya da bir operatör),
 * seçilen günün değişiklik geçmişi ve kontratın kontenjan işlemleri (stop sale, release, minimum konaklama ...).
 * Kontrat girişi eski sistemde olduğu sürece yalnızca görüntüler.
 */
export function ContractYield({ contractId, dateFrom, dateTo, shares, version, listLanguage }: ContractYieldProps) {
  const catalog = useCatalog();
  const [month, setMonth] = useState(() => firstMonth(today(), dateFrom, dateTo));
  const [operatorId, setOperatorId] = useState(0);
  const [field, setField] = useState<YieldField>('Free');
  const [day, setDay] = useState<SelectedDay | null>(null);
  const [page, setPage] = useState(1);
  const [selectedId, setSelectedId] = useState(0);
  const caption = (AText: string) => uiText(catalog.uiTexts, AText);

  const LDays = useMemo(() => monthDays(month), [month]);
  const LAllotments = useList(
    C_ENTITY_ALLOTMENTS,
    { Language: listLanguage, ContractID: contractId, OperatorID: operatorId, DateFrom: LDays[0], DateTo: LDays[LDays.length - 1] },
    version,
  );
  const LRows = useMemo(() => yieldRows(LAllotments.items ?? []), [LAllotments.items]);
  const LHistory = useList(
    C_ENTITY_ALLOTMENT_HISTORY,
    day && { Language: listLanguage, ContractID: contractId, OperatorID: operatorId, RoomID: day.roomId, StayDate: day.date },
    version,
  );
  const LActions = useList(C_ENTITY_ALLOTMENT_ACTIONS, { Language: listLanguage, ContractID: contractId, Page: page, PageSize: C_PAGE_SIZE }, version);
  const LAction = LActions.items?.find((R) => Number(R.AllotmentActionID) === selectedId) ?? LActions.items?.[0];
  const LActionId = Number(LAction?.AllotmentActionID ?? 0);
  const LItems = useList(
    C_ENTITY_ALLOTMENT_ACTION_ITEMS,
    LActionId > 0 ? { Language: listLanguage, AllotmentActionID: LActionId, ContractID: contractId } : null,
    version,
  );
  const LTotal = LActions.total;
  const LError = LAllotments.error || LHistory.error || LActions.error || LItems.error;
  const LRoom = LRows.find((R) => R.roomId === day?.roomId);

  function changeMonth(AStep: number) {
    setMonth((M) => addMonths(M, AStep));
    setDay(null);
  }

  return (
    <div className="contracts-yield">
      <div className="contracts-head">
        <label className="inline-field">
          <span>Tour Operator</span>
          <select className="factsheets-select" value={operatorId} onChange={(E) => { setOperatorId(Number(E.target.value)); setDay(null); }}>
            <option value={0}>Whole Contract</option>
            {shares.map((S) => (
              <option key={Number(S.OperatorID)} value={Number(S.OperatorID)} translate="no">{text(S.OperatorName)}</option>
            ))}
          </select>
        </label>
        <label className="inline-field">
          <span>Show</span>
          <select className="factsheets-select" value={field} onChange={(E) => setField(E.target.value as YieldField)}>
            {C_YIELD_VALUES.map((V) => <option key={V.field} value={V.field}>{V.label}</option>)}
          </select>
        </label>
        <button type="button" className="btn" onClick={() => changeMonth(-1)}>Previous</button>
        <input type="month" className="factsheets-select" aria-label="Month" value={month}
          onChange={(E) => { if (E.target.value !== '') { setMonth(E.target.value); setDay(null); } }} />
        <button type="button" className="btn" onClick={() => changeMonth(1)}>Next</button>
        <span className="spacer" />
        <span className="small nowrap"><span className="stops-swatch stopped" /> <span>Stop Sale</span></span>
        <span className="small nowrap"><span className="stops-swatch full" /> <span>No Rooms Left</span></span>
        <span className="small nowrap" translate="no">{C_FREE_SALE} = {caption('Free Sale')}</span>
      </div>
      {LError && <div className="alert alert-critical" role="alert">{LError}</div>}
      <div className="table-wrap contracts-prices">
        <table className="grid cascade-grid stops-grid">
          <thead>
            <tr>
              <th className="stops-name">Room</th>
              {LDays.map((D) => <th key={D} className={isWeekend(D) ? 'weekend' : undefined} title={D} translate="no">{Number(D.slice(8))}</th>)}
            </tr>
          </thead>
          <tbody>
            {!LAllotments.error && LRows.length === 0 && (
              <tr>
                <td className="empty" colSpan={LDays.length + 1}>{LAllotments.items ? 'No records.' : 'Loading…'}</td>
              </tr>
            )}
            {LRows.map((R) => (
              <tr key={R.roomId} translate="no">
                <td className="stops-name">{R.title}</td>
                {LDays.map((D) => {
                  const LCell = R.days.get(D);
                  if (!LCell) return <td key={D} />;
                  const LSelected = day?.roomId === R.roomId && day.date === D;
                  return (
                    <td key={D} className={`num stops-cell ${yieldState(LCell)}${LSelected ? ' selected' : ''}`} data-label={D} aria-selected={LSelected}
                      title={C_YIELD_VALUES.map((V) => `${caption(V.label)}: ${text(LCell[V.field])}`).join('\n')} tabIndex={0}
                      onClick={() => setDay({ roomId: R.roomId, date: D })} onKeyDown={(E) => E.key === 'Enter' && setDay({ roomId: R.roomId, date: D })}>
                      {text(LCell[field])}
                    </td>
                  );
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {day && (
        <section aria-label="History">
          <h3 className="contracts-title"><span>History</span> <span translate="no">| {LRoom?.title} | {day.date}</span></h3>
          <div className="table-wrap contracts-rooms">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  <th translate="no">{caption('Changed at')} (UTC)</th>
                  <th>Action</th>
                  <th className="num">Allotment</th>
                  <th className="num">Sold</th>
                  <th className="num">Release Days</th>
                  <th className="num">Minimum Stay</th>
                  <th>Stop Sale</th>
                  <th>User</th>
                </tr>
              </thead>
              <tbody>
                {!LHistory.error && !LHistory.items?.length && (
                  <tr>
                    <td className="empty" colSpan={8}>{LHistory.items ? 'No records.' : 'Loading…'}</td>
                  </tr>
                )}
                {LHistory.items?.map((R, I) => (
                  <tr key={I} translate="no">
                    <td>{timeText(R.ChangedAt)}</td>
                    <td>{text(R.TypeName) || numberText(R.AllotmentActionID)}{Number(R.IsRevert) === 1 ? ` (${caption('Undone')})` : ''}</td>
                    <td className="num">{text(R.Allotment)}</td>
                    <td className="num">{text(R.Sold)}</td>
                    <td className="num">{text(R.ReleaseDays)}</td>
                    <td className="num">{text(R.MinStay)}</td>
                    <td>{caption(flagText(R.IsStopped))}</td>
                    <td>{text(R.ChangedByName)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
      <div className="contracts-head">
        <h3 className="contracts-title">Allotment Actions</h3>
        <span className="spacer" />
        <span className="muted small nowrap">{rangeText(page, LActions.items?.length ?? 0, LTotal)}</span>
        <button type="button" className="btn" onClick={() => setPage((P) => P - 1)} disabled={page <= 1}>Previous</button>
        <button type="button" className="btn" onClick={() => setPage((P) => P + 1)} disabled={page * C_PAGE_SIZE >= LTotal}>Next</button>
      </div>
      <div className="table-wrap contracts-rooms">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Action</th>
              <th>Date</th>
              <th>Date From</th>
              <th>Date To</th>
              <th className="num">Allotment</th>
              <th className="num">Rooms</th>
              <th className="num">Operators</th>
              <th className="num">Waiting</th>
              <th className="num">Confirmed</th>
              <th className="num">Rejected</th>
              <th>User</th>
              <th>Notes</th>
            </tr>
          </thead>
          <tbody>
            {!LActions.error && !LActions.items?.length && (
              <tr>
                <td className="empty" colSpan={12}>{LActions.items ? 'No records.' : 'Loading…'}</td>
              </tr>
            )}
            {LActions.items?.map((R) => {
              const LId = Number(R.AllotmentActionID);
              return (
                <tr key={LId} className={`row-link${LId === LActionId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === LActionId} translate="no"
                  onClick={() => setSelectedId(LId)} onKeyDown={(E) => E.key === 'Enter' && setSelectedId(LId)}>
                  <td title={String(LId)}>{text(R.TypeName)}</td>
                  <td>{showDate(R.ActionDate)}</td>
                  <td>{showDate(R.DateFrom)}</td>
                  <td>{showDate(R.DateTo)}</td>
                  <td className="num">{text(R.Quantity)}</td>
                  <td className="num">{text(R.Rooms)}</td>
                  <td className="num">{text(R.Operators)}</td>
                  <td className="num">{numberText(R.Waiting)}</td>
                  <td className="num">{numberText(R.Confirmed)}</td>
                  <td className="num">{numberText(R.Rejected)}</td>
                  <td>{text(R.CreatedByName)}</td>
                  <td>{text(R.Notes)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {LActionId > 0 && (
        <div className="table-wrap contracts-rooms">
          <table className="grid cascade-grid">
            <thead>
              <tr>
                <th>Room</th>
                <th>Tour Operator</th>
                <th className="num">Allotment</th>
                <th>Confirmation</th>
                <th>Notes</th>
              </tr>
            </thead>
            <tbody>
              {!LItems.error && !LItems.items && (
                <tr>
                  <td className="empty" colSpan={5}>Loading…</td>
                </tr>
              )}
              {LItems.items?.map((R) => (
                <tr key={Number(R.AllotmentActionItemID)} translate="no">
                  <td>{text(R.RoomCode)} | {text(R.RoomName)}</td>
                  <td>{Number(R.OperatorID) === 0 ? caption('Whole Contract') : text(R.OperatorCode)}</td>
                  <td className="num">{text(R.Quantity)}</td>
                  <td><span className={confirmationClass(R.Confirmation)}>{caption(C_CONFIRMATION_NAMES[Number(R.Confirmation)] ?? '')}</span></td>
                  <td>{text(R.Reply)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
