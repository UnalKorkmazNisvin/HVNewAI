import { useCallback, useEffect, useMemo, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { log } from '../../lib/log';

/** Factsheet'in alt kayıtları (olanak, oda, belge): listeyi okur, kaydeder, siler ve yeniden okur. */
export function useFactsheetRows(AEntity: string, AKeyField: string, AFactsheetId: number, AListLanguage: string, AOnSaved: () => void) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [reload, setReload] = useState(0);

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    api
      .list(AEntity, { Language: AListLanguage, FactsheetID: AFactsheetId }, LAbort.signal)
      .then((R) => setRows(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The records could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, AEntity, AFactsheetId, AListLanguage, reload]);

  /** İşi çalıştırır; başarılıysa liste yenilenir ve true döner, hata ekranda gösterilir. */
  const run = useCallback(
    async (AWork: () => Promise<unknown>): Promise<boolean> => {
      setBusy(true);
      setError('');
      try {
        await AWork();
        setReload((R) => R + 1);
        AOnSaved();
        return true;
      } catch (E) {
        setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
        return false;
      } finally {
        setBusy(false);
      }
    },
    [AOnSaved],
  );

  /** ARow yoksa yeni kayıt; varsa RowVersion ile günceller (başkası değiştirdiyse 409). */
  const save = useCallback(
    (ARow: EntityRow | null, ABody: EntityRow) =>
      run(async () => {
        const LId = Number(ARow?.[AKeyField] ?? 0);
        const LSaved = await api.save(AEntity, LId, LId > 0 ? { ...ABody, RowVersion: ARow?.RowVersion } : { ...ABody, FactsheetID: AFactsheetId });
        log.info('factsheet row saved', { entity: AEntity, id: LSaved });
      }),
    [run, api, AEntity, AKeyField, AFactsheetId],
  );

  const remove = useCallback(
    (ARow: EntityRow) =>
      run(async () => {
        await api.remove(AEntity, Number(ARow[AKeyField]));
        log.info('factsheet row deleted', { entity: AEntity, id: ARow[AKeyField] });
      }),
    [run, api, AEntity, AKeyField],
  );

  return { api, rows, loading, busy, error, setError, run, save, remove };
}

/** Alt sekmelerin ortak özellikleri; yetkiler factsheet taslak değilken kapalı gelir. */
export interface FactsheetTabProps {
  factsheetId: number;
  listLanguage: string;
  canCreate: boolean;
  canUpdate: boolean;
  canDelete: boolean;
  onSaved: () => void;
}
