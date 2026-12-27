import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import { uiText } from '../../lib/uiTexts';
import {
  C_ENTITY_RATE_PAXES,
  C_ENTITY_RATES,
  comboText,
  flagText,
  priceTable,
  ratePaxText,
  rateText,
  text,
} from './contracts';

interface Loaded {
  key: string;
  items: EntityRow[];
}

/** Listeyi okur; AKey 0 ise istek gitmez. Anahtar değişince önceki satırlar gösterilmez. */
function usePrices(AEntity: string, AKey: number, ARequest: ListRequest, AVersion: unknown) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [loaded, setLoaded] = useState<Loaded | null>(null);
  const [error, setError] = useState('');
  const LRequest = JSON.stringify(ARequest);

  useEffect(() => {
    setError('');
    if (AKey === 0) return;
    const LAbort = new AbortController();
    api
      .list(AEntity, JSON.parse(LRequest) as ListRequest, LAbort.signal)
      .then((R) => {
        if (!LAbort.signal.aborted) setLoaded({ key: LRequest, items: R.items });
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The prices could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, AEntity, AKey, LRequest, AVersion]);

  return { items: loaded?.key === LRequest ? loaded.items : null, error };
}

interface ContractRatesProps {
  contractId: number;
  revisionId: number;
  /** Kontrat yeniden okununca değişir; fiyatlar da yeniden okunur. */
  version: unknown;
  /** Kontratın dönemleri; fiyatı ortak dönemlerin tarihleri kolon başlığına buradan gelir. */
  periods: EntityRow[];
  roomId: number;
  onSelect: (ARoomId: number) => void;
  listLanguage: string;
}

/**
 * Seçili revizyonun oda x dönem birim fiyatları; altında seçili odanın kombinasyon x dönem fiyatları. Yalnızca kendi
 * fiyatı olan dönemler kolondur; fiyatı ortak (aynı kodlu) dönemlerin tarihleri o kolonun başlığındadır.
 */
export function ContractRates({ contractId, revisionId, version, periods, roomId, onSelect, listLanguage }: ContractRatesProps) {
  const catalog = useCatalog();
  const LRates = usePrices(C_ENTITY_RATES, revisionId, { Language: listLanguage, ContractID: contractId, RevisionID: revisionId }, version);
  const LTable = useMemo(() => priceTable(LRates.items ?? [], 'ContractRoomID', periods), [LRates.items, periods]);
  const LRoom = LTable.rows.find((R) => Number(R.item.RoomID) === roomId) ?? LTable.rows[0];
  const LContractRoomId = LRoom?.id ?? 0;
  const LPaxes = usePrices(C_ENTITY_RATE_PAXES, LContractRoomId, { Language: listLanguage, ContractRoomID: LContractRoomId }, version);
  const LPaxTable = useMemo(() => priceTable(LPaxes.items ?? [], 'ContractPaxID', periods), [LPaxes.items, periods]);
  const LError = LRates.error || LPaxes.error;

  return (
    <>
      <div className="table-wrap contracts-rooms contracts-prices">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Room</th>
              <th>Base Room</th>
              {LTable.periods.map((P) => <th key={P.id} className="num" translate="no">{P.lines.map((L) => <div key={L}>{L}</div>)}</th>)}
            </tr>
          </thead>
          <tbody>
            {LRates.items?.length === 0 && (
              <tr>
                <td className="empty" colSpan={2}>No records.</td>
              </tr>
            )}
            {LTable.rows.map((R) => {
              const LId = Number(R.item.RoomID);
              const LSelected = R.id === LContractRoomId;
              return (
                <tr key={R.id} className={`row-link${LSelected ? ' selected' : ''}`} tabIndex={0} aria-selected={LSelected} translate="no"
                  onClick={() => onSelect(LId)} onKeyDown={(E) => E.key === 'Enter' && onSelect(LId)}>
                  <td>{text(R.item.ContractCode)} | {text(R.item.RoomName)}</td>
                  <td>{text(R.item.BaseCode)} {text(R.item.RoomFormula)}</td>
                  {LTable.periods.map((P) => {
                    const LCell = R.cells.get(P.id);
                    return <td key={P.id} className="num" data-label={P.title}>{LCell ? rateText(LCell) : ''}</td>;
                  })}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {LError && <div className="alert alert-critical" role="alert">{LError}</div>}
      {!LError && (!LRates.items || (LContractRoomId > 0 && !LPaxes.items)) && <div className="empty-state muted">Loading…</div>}
      {!LError && LPaxes.items && LContractRoomId > 0 && (
        <section aria-label="Combinations">
          <div className="contracts-head contracts-prices-head">
            <h3 className="contracts-title">Combinations</h3>
            <span className="muted small">* multiplier of the period, ! price typed by hand</span>
          </div>
          <div className="table-wrap contracts-prices">
            <table className="grid cascade-grid">
              <thead>
                <tr>
                  <th>Combinations</th>
                  <th>Open</th>
                  {LPaxTable.periods.map((P) => <th key={P.id} className="num" translate="no">{P.lines.map((L) => <div key={L}>{L}</div>)}</th>)}
                </tr>
              </thead>
              <tbody>
                {LPaxTable.rows.length === 0 && (
                  <tr>
                    <td className="empty" colSpan={2}>No records.</td>
                  </tr>
                )}
                {LPaxTable.rows.map((R) => (
                  <tr key={R.id} translate="no">
                    <td>{comboText(R.item)}</td>
                    <td data-label={uiText(catalog.uiTexts, 'Open')}>{uiText(catalog.uiTexts, flagText(R.item.IsOpen))}</td>
                    {LPaxTable.periods.map((P) => {
                      const LCell = R.cells.get(P.id);
                      return <td key={P.id} className="num" data-label={P.title}>{LCell ? ratePaxText(LCell) : ''}</td>;
                    })}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </>
  );
}
