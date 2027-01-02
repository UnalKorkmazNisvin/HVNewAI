import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { uiText } from '../../lib/uiTexts';
import {
  C_ENTITY_ACTION_COMBOS,
  C_ENTITY_ACTION_OPERATORS,
  C_ENTITY_ACTION_PAYMENTS,
  C_ENTITY_ACTION_ROOMS,
  C_ENTITY_ACTIONS,
  actionAmountText,
  actionRuleText,
  choiceName,
  flagText,
  numberText,
  paymentText,
  priceText,
  text,
  type ContractChoices,
} from './contracts';
import { showDate } from '../../lib/dateText';

interface LoadedActions {
  contractId: number;
  categoryId: number;
  items: EntityRow[];
}

interface ActionDetail {
  actionId: number;
  rooms: EntityRow[];
  operators: EntityRow[];
  payments: EntityRow[];
  combos: EntityRow[];
}

interface ContractActionsProps {
  contractId: number;
  /** Special Offers formunda 14116, diğerlerinde 0 (hepsi). */
  categoryId: number;
  /** Kontrat yeniden okununca değişir; aksiyonlar da yeniden okunur. */
  version: unknown;
  choices: ContractChoices;
  listLanguage: string;
}

const emptyRow = (AColumns: number) => (
  <tr>
    <td className="empty" colSpan={AColumns}>No records.</td>
  </tr>
);
const errorText = (E: unknown) => (E instanceof ApiError ? E.message : 'The actions could not be loaded.');

/**
 * Kontratın aksiyonları (EB, SPO, zorunlu ücret, uzun konaklama ...); altında seçili aksiyonun odaları, operatörleri,
 * EB ödemeleri ve birlikte kullanılamadığı ya da çakıştığı aksiyonlar. Aksiyon revizyona değil kontrata bağlıdır.
 */
export function ContractActions({ contractId, categoryId, version, choices, listLanguage }: ContractActionsProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [loaded, setLoaded] = useState<LoadedActions | null>(null);
  const [selectedId, setSelectedId] = useState(0);
  const [detail, setDetail] = useState<ActionDetail | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    setError('');
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_ACTIONS, { Language: listLanguage, ContractID: contractId, CategoryID: categoryId }, LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setLoaded({ contractId, categoryId, items: R.items });
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E));
      });
    return () => LAbort.abort();
  }, [api, listLanguage, contractId, categoryId, version]);

  // Önceki kontratın aksiyonları yeni kontratın altında görünmesin.
  const LActions = loaded?.contractId === contractId && loaded.categoryId === categoryId ? loaded.items : null;
  const LAction = LActions?.find((R) => Number(R.ActionID) === selectedId) ?? LActions?.[0];
  const LActionId = Number(LAction?.ActionID ?? 0);

  useEffect(() => {
    if (LActionId === 0) return;
    setError('');
    const LAbort = new AbortController();
    const LRequest = { Language: listLanguage, ActionID: LActionId };
    Promise.all([
      api.list(C_ENTITY_ACTION_ROOMS, LRequest, LAbort.signal),
      api.list(C_ENTITY_ACTION_OPERATORS, LRequest, LAbort.signal),
      api.list(C_ENTITY_ACTION_PAYMENTS, LRequest, LAbort.signal),
      api.list(C_ENTITY_ACTION_COMBOS, LRequest, LAbort.signal),
    ])
      .then(([LRooms, LOperators, LPayments, LCombos]) => {
        if (LAbort.signal.aborted) return;
        // Sunucu kontratın bütün oda ve operatörlerini verir; aksiyona dahil olmayanlar listelenmez.
        setDetail({
          actionId: LActionId,
          rooms: LRooms.items.filter((R) => Number(R.IsApplied) === 1),
          operators: LOperators.items.filter((R) => Number(R.ActionOperatorID) > 0),
          payments: LPayments.items,
          combos: LCombos.items,
        });
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(errorText(E));
      });
    return () => LAbort.abort();
  }, [api, listLanguage, LActionId, loaded]);

  const caption = (AText: string) => uiText(catalog.uiTexts, AText);
  const flag = (AValue: unknown) => caption(flagText(AValue));
  const LDetail = detail?.actionId === LActionId ? detail : null;

  return (
    <>
      <div className="table-wrap contracts-rooms">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Category</th>
              <th>Status</th>
              <th>Date From</th>
              <th>Date To</th>
              <th>Sales Start Date</th>
              <th>Sales End Date</th>
              <th>Application</th>
              <th>Affect to Rate</th>
              <th className="num">Amount</th>
              <th>Condition</th>
              <th className="num">Calculation Order</th>
              <th className="num">Rooms</th>
              <th className="num">Tour Operator</th>
              <th className="num">Conflicting Promos</th>
              <th>Notes</th>
            </tr>
          </thead>
          <tbody>
            {LActions?.length === 0 && emptyRow(15)}
            {LActions?.map((R) => {
              const LId = Number(R.ActionID);
              return (
                <tr key={LId} className={`row-link${LId === LActionId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === LActionId} translate="no"
                  onClick={() => setSelectedId(LId)} onKeyDown={(E) => E.key === 'Enter' && setSelectedId(LId)}>
                  <td>{choiceName(choices, 'ActionCategory', R.CategoryID)}</td>
                  <td><span className={`badge ${Number(R.Status) === 1 ? 'badge-success' : 'badge-neutral'}`}>{choiceName(choices, 'ActionStatus', R.Status)}</span></td>
                  <td>{showDate(R.DateFrom)}</td>
                  <td>{showDate(R.DateTo)}</td>
                  <td>{showDate(R.SalesFrom)}</td>
                  <td>{showDate(R.SalesTo)}</td>
                  <td>{choiceName(choices, 'ActionApplication', R.ApplicationID)}</td>
                  <td>{choiceName(choices, 'ActionAffecting', R.AffectingID)}</td>
                  <td className="num">{actionAmountText(R)}</td>
                  <td>{actionRuleText(R, choices)}</td>
                  <td className="num">{text(R.Calculation)}</td>
                  <td className="num">{text(R.RoomCount)}</td>
                  <td className="num">{text(R.OperatorCount)}</td>
                  <td className="num">{numberText(R.ConflictCount)}</td>
                  <td>{text(R.Notes)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {!error && (!LActions || (LActionId > 0 && !LDetail)) && <div className="empty-state muted">Loading…</div>}
      {!error && LActionId > 0 && LDetail && (
        <div className="contracts-room contracts-action">
          <section aria-label="Rooms">
            <h3 className="contracts-title">Rooms</h3>
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th>Room</th>
                    <th>Code</th>
                  </tr>
                </thead>
                <tbody>
                  {LDetail.rooms.length === 0 && emptyRow(2)}
                  {LDetail.rooms.map((R) => (
                    <tr key={Number(R.RoomID)} translate="no">
                      <td>{text(R.RoomName)}</td>
                      <td>{text(R.ContractCode)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
          <section aria-label="Not Combinable">
            <h3 className="contracts-title">Not Combinable</h3>
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th>Category</th>
                    <th className="num">Amount</th>
                    <th>Date From</th>
                    <th>Date To</th>
                    <th>Not Combinable</th>
                    <th>Conflict</th>
                  </tr>
                </thead>
                <tbody>
                  {LDetail.combos.length === 0 && emptyRow(6)}
                  {LDetail.combos.map((R) => (
                    <tr key={Number(R.OtherActionID)} translate="no">
                      <td>{choiceName(choices, 'ActionCategory', R.CategoryID)}</td>
                      <td className="num">{actionAmountText(R)}</td>
                      <td>{showDate(R.DateFrom)}</td>
                      <td>{showDate(R.DateTo)}</td>
                      <td>{caption(Number(R.ActionComboID) > 0 ? 'Yes' : 'No')}</td>
                      <td>{flag(R.IsConflict)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
          <section className="wide" aria-label="Tour Operator">
            <h3 className="contracts-title">Tour Operator</h3>
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th>Tour Operator</th>
                    <th>Buying</th>
                    <th>Selling</th>
                    <th className="num">Amount</th>
                    <th>Date From</th>
                    <th>Date To</th>
                    <th>Sales Start Date</th>
                    <th>Sales End Date</th>
                    <th translate="no">{caption('Payments')} | {caption('Buying')}</th>
                    <th translate="no">{caption('Payments')} | {caption('Selling')}</th>
                  </tr>
                </thead>
                <tbody>
                  {LDetail.operators.length === 0 && emptyRow(10)}
                  {LDetail.operators.map((R) => (
                    <tr key={Number(R.OperatorID)} translate="no">
                      <td title={text(R.OperatorCode)}>{text(R.OperatorName)}</td>
                      <td>{flag(R.IsBuying)}</td>
                      <td>{flag(R.IsSelling)}</td>
                      <td className="num">{priceText(R.Amount)}</td>
                      <td>{showDate(R.DateFrom)}</td>
                      <td>{showDate(R.DateTo)}</td>
                      <td>{showDate(R.SalesFrom)}</td>
                      <td>{showDate(R.SalesTo)}</td>
                      <td>{paymentText(LDetail.payments, R.OperatorID, 1)}</td>
                      <td>{paymentText(LDetail.payments, R.OperatorID, 0)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
        </div>
      )}
    </>
  );
}
