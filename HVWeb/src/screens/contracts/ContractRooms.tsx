import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { uiText } from '../../lib/uiTexts';
import {
  C_ENTITY_ROOM_PAXES,
  C_ENTITY_ROOM_SHARES,
  choiceName,
  flagText,
  limitText,
  numberText,
  roomOf,
  text,
  type ContractChoices,
} from './contracts';
import { showDate } from '../../lib/dateText';

const emptyRow = (AColumns: number) => (
  <tr>
    <td className="empty" colSpan={AColumns}>No records.</td>
  </tr>
);

/** Seçili revizyonun dönemleri. Aynı kodu taşıyan dönemlerin fiyatı ortaktır. */
export function ContractPeriods({ rows, choices }: { rows: EntityRow[]; choices: ContractChoices }) {
  return (
    <div className="table-wrap">
      <table className="grid cascade-grid">
        <thead>
          <tr>
            <th>Code</th>
            <th>Date From</th>
            <th>Date To</th>
            <th className="num">Days</th>
            <th className="num">Minimum Stay</th>
            <th className="num">Release Days</th>
            <th>Pricing on Season Change</th>
          </tr>
        </thead>
        <tbody>
          {rows.length === 0 && emptyRow(7)}
          {rows.map((R) => (
            <tr key={Number(R.PeriodID)} translate="no">
              <td>{text(R.Code)}</td>
              <td>{showDate(R.DateFrom)}</td>
              <td>{showDate(R.DateTo)}</td>
              <td className="num">{text(R.Days)}</td>
              <td className="num">{numberText(R.MinStay)}</td>
              <td className="num">{numberText(R.ReleaseDays)}</td>
              <td>{choiceName(choices, 'PeriodChange', R.ChangeID)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

interface RoomDetail {
  contractRoomId: number;
  paxes: EntityRow[];
  shares: EntityRow[];
}

interface ContractRoomsProps {
  contractId: number;
  rooms: EntityRow[];
  roomId: number;
  onSelect: (ARoomId: number) => void;
  listLanguage: string;
}

/** Seçili revizyonun odaları; altında seçili odanın kişi kombinasyonları ve operatör payları. */
export function ContractRooms({ contractId, rooms, roomId, onSelect, listLanguage }: ContractRoomsProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [detail, setDetail] = useState<RoomDetail | null>(null);
  const [error, setError] = useState('');
  const LRoom = roomOf(rooms, roomId);
  const LContractRoomId = Number(LRoom?.ContractRoomID ?? 0);
  const LRoomId = Number(LRoom?.RoomID ?? 0);
  const LVersion = Number(LRoom?.RowVersion ?? 0);

  useEffect(() => {
    setError('');
    if (LContractRoomId === 0) return;
    const LAbort = new AbortController();
    Promise.all([
      api.list(C_ENTITY_ROOM_PAXES, { Language: listLanguage, ContractRoomID: LContractRoomId }, LAbort.signal),
      api.list(C_ENTITY_ROOM_SHARES, { Language: listLanguage, ContractID: contractId, RoomID: LRoomId }, LAbort.signal),
    ])
      .then(([LPaxes, LShares]) => {
        if (!LAbort.signal.aborted) setDetail({ contractRoomId: LContractRoomId, paxes: LPaxes.items, shares: LShares.items });
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The room could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage, LContractRoomId, contractId, LRoomId, LVersion]);

  const flag = (AValue: unknown) => uiText(catalog.uiTexts, flagText(AValue));
  // Önceki odanın satırları yeni odanın altında görünmesin.
  const LDetail = detail?.contractRoomId === LContractRoomId ? detail : null;

  return (
    <>
      <div className="table-wrap contracts-rooms">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Room</th>
              <th>Code</th>
              <th>Base Room</th>
              <th>Formula</th>
              <th>Selling Room</th>
              <th>Adult</th>
              <th>Child</th>
              <th>Infant</th>
              <th className="num">Max Pax</th>
              <th>Extra Infant</th>
              <th className="num">Combinations</th>
              <th className="num">Allotment</th>
              <th className="num">Guaranteed</th>
              <th className="num">Single Use</th>
            </tr>
          </thead>
          <tbody>
            {rooms.length === 0 && emptyRow(14)}
            {rooms.map((R) => {
              const LId = Number(R.RoomID);
              return (
                <tr key={Number(R.ContractRoomID)} className={`row-link${LId === LRoomId ? ' selected' : ''}`} tabIndex={0} aria-selected={LId === LRoomId} translate="no"
                  onClick={() => onSelect(LId)} onKeyDown={(E) => E.key === 'Enter' && onSelect(LId)}>
                  <td>{text(R.RoomName)}</td>
                  <td>{text(R.ContractCode)}</td>
                  <td>{text(R.BaseCode)}</td>
                  <td>{text(R.BaseFormula)}</td>
                  <td>{text(R.SellingCode)}</td>
                  <td>{limitText(R.AdultMin, R.AdultMax)}</td>
                  <td>{limitText(R.ChildMin, R.ChildMax)}</td>
                  <td>{limitText(R.InfantMin, R.InfantMax)}</td>
                  <td className="num">{numberText(R.MaxPax)}</td>
                  <td>{flag(R.ExtraInfant)}</td>
                  <td className="num">{numberText(R.PaxCount)}</td>
                  <td className="num">{numberText(R.Allotment)}</td>
                  <td className="num">{numberText(R.Guaranteed)}</td>
                  <td className="num">{numberText(R.SingleUse)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {LContractRoomId > 0 && !error && !LDetail && <div className="empty-state muted">Loading…</div>}
      {LContractRoomId > 0 && !error && LDetail && (
        <div className="contracts-room">
          <section aria-label="Combinations">
            <h3 className="contracts-title">Combinations</h3>
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th className="num">Adult</th>
                    <th className="num">Child</th>
                    <th>Child and Infant Ages</th>
                    <th className="num">Adult Multiply</th>
                    <th className="num">Child Multiply</th>
                    <th>Open</th>
                    <th>Visible</th>
                  </tr>
                </thead>
                <tbody>
                  {LDetail.paxes.length === 0 && emptyRow(7)}
                  {LDetail.paxes.map((R) => (
                    <tr key={Number(R.ContractPaxID)} translate="no">
                      <td className="num">{text(R.Adult)}</td>
                      <td className="num">{numberText(R.Child)}</td>
                      <td>{text(R.ChildText)}</td>
                      <td className="num">{text(R.AdultMultiply)}</td>
                      <td className="num">{text(R.ChildMultiply)}</td>
                      <td>{flag(R.IsOpen)}</td>
                      <td>{flag(R.IsVisible)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
          <section aria-label="Contract Sharing">
            <h3 className="contracts-title">Contract Sharing</h3>
            <div className="table-wrap">
              <table className="grid cascade-grid">
                <thead>
                  <tr>
                    <th>Tour Operator</th>
                    <th>Room Code</th>
                    <th>Open</th>
                    <th>Exportable</th>
                    <th className="num">Allotment</th>
                    <th className="num">Guaranteed</th>
                    <th className="num">Single Use</th>
                    <th>Allotment Pool</th>
                  </tr>
                </thead>
                <tbody>
                  {LDetail.shares.length === 0 && emptyRow(8)}
                  {LDetail.shares.map((R) => (
                    <tr key={Number(R.RoomShareID)} translate="no">
                      <td title={text(R.OperatorName)}>{text(R.OperatorCode)}</td>
                      <td>{text(R.RoomCode)}</td>
                      <td>{flag(R.IsOpen)}</td>
                      <td>{flag(R.IsExporting)}</td>
                      <td className="num">{numberText(R.Allotment)}</td>
                      <td className="num">{numberText(R.Guaranteed)}</td>
                      <td className="num">{numberText(R.SingleUse)}</td>
                      <td>{text(R.PoolCode)}</td>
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
