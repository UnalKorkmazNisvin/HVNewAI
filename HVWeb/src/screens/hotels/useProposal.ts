import { useCallback, useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { log } from '../../lib/log';
import { C_ENTITY_PROPOSALS, C_ENTITY_PROPOSAL_ROWS, C_PROPOSAL_READING, C_PROPOSAL_READY, openProposal, type Proposal } from './factsheets';

const C_POLL_MS = 5000;
const C_EXTRACT_TIMEOUT_MS = 120_000;

/**
 * Factsheet'in son yapay zekâ okuması ve bekleyen önerinin satırları (Sql 092). Okuma sunucuda sürerken durum
 * aralıklarla yoklanır; ekran kapansa da okuma sürer ve sonuç yeniden açıldığında görülür.
 */
export function useProposal(AFactsheetId: number, AListLanguage: string) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [proposal, setProposal] = useState<Proposal | null>(null);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [reload, setReload] = useState(0);

  useEffect(() => {
    setProposal(null);
    setRows([]);
    setError('');
  }, [AFactsheetId]);

  useEffect(() => {
    if (AFactsheetId === 0) return;
    const LAbort = new AbortController();
    let LTimer = 0;
    const read = async () => {
      try {
        const LFound = openProposal((await api.list(C_ENTITY_PROPOSALS, { Language: AListLanguage, FactsheetID: AFactsheetId }, LAbort.signal)).items);
        const LRows = LFound?.status === C_PROPOSAL_READY ? (await api.list(C_ENTITY_PROPOSAL_ROWS, { Language: AListLanguage, FactsheetID: AFactsheetId }, LAbort.signal)).items : [];
        if (LAbort.signal.aborted) return;
        setRows(LRows);
        setProposal(LFound);
        if (LFound?.status === C_PROPOSAL_READING) LTimer = window.setTimeout(() => void read(), C_POLL_MS);
      } catch (E) {
        if (LAbort.signal.aborted) return;
        // Geçici hatada yoklama sürer; okuma sunucuda devam ediyor olabilir.
        log.warn('factsheet proposal failed', { factsheet: AFactsheetId, error: String(E) });
        LTimer = window.setTimeout(() => void read(), C_POLL_MS);
      }
    };
    void read();
    return () => {
      LAbort.abort();
      window.clearTimeout(LTimer);
    };
  }, [api, AFactsheetId, AListLanguage, reload]);

  /** Başarılıysa durum yeniden okunur ve true döner. */
  const run = useCallback(async (AWork: () => Promise<unknown>): Promise<boolean> => {
    setBusy(true);
    setError('');
    try {
      await AWork();
      return true;
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
      return false;
    } finally {
      setBusy(false);
      setReload((R) => R + 1);
    }
  }, []);

  const extract = useCallback(
    (AFileId: number) =>
      run(async () => {
        await authorizedRequest(`factsheets/${AFactsheetId}/extract?FileID=${AFileId}`, { method: 'POST', timeoutMs: C_EXTRACT_TIMEOUT_MS });
        log.info('factsheet extraction started', { factsheet: AFactsheetId, file: AFileId });
      }),
    [run, authorizedRequest, AFactsheetId],
  );

  const apply = useCallback(
    (AProposal: Proposal, ARowKeys: string[]) =>
      run(async () => {
        await api.save(C_ENTITY_PROPOSALS, AProposal.id, { Rows: ARowKeys.join(','), RowVersion: AProposal.rowVersion });
        log.info('factsheet suggestions added', { proposal: AProposal.id, rows: ARowKeys.length });
      }),
    [run, api],
  );

  const discard = useCallback(
    (AProposal: Proposal) =>
      run(async () => {
        await api.remove(C_ENTITY_PROPOSALS, AProposal.id);
        log.info('factsheet suggestions discarded', { proposal: AProposal.id });
      }),
    [run, api],
  );

  /** Başlık kaydedilince: sezon uyarısı ve geçerli değerler factsheet'in yeni dönemine göre yeniden okunur. */
  const refresh = useCallback(() => setReload((R) => R + 1), []);

  return { proposal, rows, busy, error, extract, apply, discard, refresh };
}

export type ProposalState = ReturnType<typeof useProposal>;
