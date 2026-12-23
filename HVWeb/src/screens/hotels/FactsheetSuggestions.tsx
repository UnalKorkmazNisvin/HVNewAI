import { Fragment, useEffect, useState } from 'react';
import { useCatalog } from '../../catalog/CatalogContext';
import type { EntityRow } from '../../api/entities';
import { uiText } from '../../lib/uiTexts';
import { C_FEE_TEXTS, C_HEADER_ROW_TEXTS, C_PROPOSAL_FAILED, C_PROPOSAL_READING, C_PROPOSAL_READY, C_RESERVATION_TEXTS, initialRowKeys, itemSummary, proposalGroups, similarName } from './factsheets';
import type { ProposalState } from './useProposal';

interface FactsheetSuggestionsProps {
  state: ProposalState;
  canAdd: boolean;
  canDiscard: boolean;
  /** Başka bir alanda kaydedilmemiş değişiklik var; ekleme başlığı da değiştirebildiği için önce kaydedilir. */
  blocked: boolean;
  onAdded: () => void;
}

/**
 * Yapay zekânın PDF'ten çıkardığı satırlar (masaüstü Suggestions sekmesi). Hiçbir satır kendiliğinden eklenmez:
 * kullanıcı alıntı ve sayfayla karşılaştırıp seçer; seçilmeyenler atılır.
 */
export function FactsheetSuggestions({ state, canAdd, canDiscard, blocked, onAdded }: FactsheetSuggestionsProps) {
  const catalog = useCatalog();
  const { proposal, rows, busy, error, apply, discard } = state;
  const [selected, setSelected] = useState<ReadonlySet<string>>(() => initialRowKeys(rows));
  const [confirmDiscard, setConfirmDiscard] = useState(false);
  const T = (AText: string) => uiText(catalog.uiTexts, AText);

  useEffect(() => {
    setSelected(initialRowKeys(rows));
    setConfirmDiscard(false);
  }, [proposal?.id, rows]);

  if (!proposal) return null;
  const LCurrent = proposal;
  const LReady = LCurrent.status === C_PROPOSAL_READY;

  function toggle(AKey: string) {
    setSelected((S) => {
      const LNext = new Set(S);
      if (!LNext.delete(AKey)) LNext.add(AKey);
      return LNext;
    });
  }

  async function add() {
    if (await apply(LCurrent, rows.map((R) => String(R.RowKey)).filter((K) => selected.has(K)))) onAdded();
  }

  function drop() {
    if (LCurrent.status !== C_PROPOSAL_FAILED && !confirmDiscard) return setConfirmDiscard(true);
    void discard(LCurrent);
  }

  const details = (R: EntityRow) => {
    if (R.Kind === 'Header') return String(R.CurrentValue ?? '') === '' ? '' : `${T('Current Value')}: ${String(R.CurrentValue)}`;
    const LTexts = [Number(R.FeeType) > 0 ? T(C_FEE_TEXTS[Number(R.FeeType)] ?? '') : '', Number(R.Reservation) > 0 ? T(C_RESERVATION_TEXTS[Number(R.Reservation)] ?? '') : ''];
    return [...LTexts, String(R.Beds ?? ''), itemSummary(R)].filter((P) => P !== '').join(' · ');
  };

  return (
    <>
      <div className="cascade-head">
        {LReady && (
          <>
            {canAdd && <button type="button" className="btn btn-accent" disabled={busy || blocked || selected.size === 0} onClick={() => void add()}>Add Selected</button>}
            <button type="button" className="btn" disabled={busy} onClick={() => setSelected(new Set(rows.map((R) => String(R.RowKey))))}>Select All</button>
            <button type="button" className="btn" disabled={busy || selected.size === 0} onClick={() => setSelected(new Set())}>Clear Selection</button>
            <span className="muted small nowrap">{selected.size} / {rows.length}</span>
          </>
        )}
        <span className="spacer" />
        {canDiscard && (
          <button type="button" className={`btn ${confirmDiscard ? 'btn-critical' : 'btn-subtle'}`} disabled={busy} onClick={drop}>
            {confirmDiscard ? 'Discard the suggestions?' : 'Discard Suggestions'}
          </button>
        )}
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {blocked && LReady && <div className="alert alert-caution">Save the changes first.</div>}
      {LCurrent.status === C_PROPOSAL_FAILED && <div className="alert alert-critical" role="alert">{LCurrent.error}</div>}
      <p className="factsheets-note" role="status">
        {LCurrent.status === C_PROPOSAL_READING && 'The document is being read. This can take a few minutes; you can continue working.'}
        {LReady && 'The suggestions are ready. Check them against the document and add the ones you want.'}
      </p>
      {LReady && LCurrent.seasonDiffers && (
        <div className="alert alert-critical" role="alert">
          <span>The document is for another season. Check the validity period of the FactSheet before adding the rows.</span>{' '}
          <span>Season in Document</span>: <strong translate="no">{LCurrent.documentSeason}</strong>
        </div>
      )}
      {LReady && LCurrent.documentHotel !== '' && (
        <p className="factsheets-note">
          <span>Hotel in Document</span>: <strong translate="no">{LCurrent.documentHotel}</strong>
        </p>
      )}
      {LReady && (
        <div className="table-wrap">
          <table className="grid cascade-grid factsheets-suggestions">
            <thead>
              <tr>
                <th />
                <th>Name in Document</th>
                <th>Standard Feature</th>
                <th>Details</th>
                <th>Quote from Document</th>
                <th className="num">Page</th>
              </tr>
            </thead>
            <tbody>
              {rows.length === 0 && (
                <tr>
                  <td className="empty" colSpan={6}>No records.</td>
                </tr>
              )}
              {proposalGroups(rows).map((G) => (
                <Fragment key={G.text}>
                  <tr className="factsheets-group">
                    <td colSpan={6}>{T(G.text)}</td>
                  </tr>
                  {G.rows.map((R) => {
                    const LKey = String(R.RowKey);
                    const LName = R.Kind === 'Header' ? `${T(C_HEADER_ROW_TEXTS[String(R.ItemName)] ?? '')}: ${String(R.Value ?? '')}` : String(R.ItemName || R.FeatureText || '');
                    return (
                      <tr key={LKey} className="row-link" onClick={() => !busy && toggle(LKey)}>
                        <td><input type="checkbox" aria-label={LName} checked={selected.has(LKey)} disabled={busy} onClick={(E) => E.stopPropagation()} onChange={() => toggle(LKey)} /></td>
                        <td>
                          {LName}
                          {Number(R.Exists) > 0 && <> <span className="badge badge-neutral">{T('Already Added')}</span></>}
                          {similarName(R) !== '' && <> <span className="badge badge-caution">{T('Similar Row Exists')}: <span translate="no">{similarName(R)}</span></span></>}
                        </td>
                        <td>{String(R.FeatureText ?? '')}</td>
                        <td>{details(R)}</td>
                        <td className="muted small">{String(R.Quote ?? '')}</td>
                        <td className="num">{String(R.PageNo ?? '')}</td>
                      </tr>
                    );
                  })}
                </Fragment>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}
