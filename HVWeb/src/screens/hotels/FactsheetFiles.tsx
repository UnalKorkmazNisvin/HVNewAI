import { useEffect, useRef, useState } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import type { EntityRow } from '../../api/entities';
import { Glyph } from '../../components/NavPane';
import { C_GLYPH_ADD } from '../../lib/catalog';
import { log } from '../../lib/log';
import { uiText } from '../../lib/uiTexts';
import { C_ENTITY_FILES, C_MAX_FILE_BYTES, C_VIEW_CHOICES, fileNameOf, fileSizeText, isPdf, shortFileName } from './factsheets';
import { useFactsheetRows, type FactsheetTabProps } from './useFactsheetRows';

const C_KEY = 'FactsheetFileID';
const C_FILE_TIMEOUT_MS = 120_000;
const C_LANGUAGES = ['', 'TR', 'EN', 'DE', 'RU', 'FR', 'NL', 'PL'];

interface FactsheetFilesProps extends FactsheetTabProps {
  hotelId: number;
  /** PDF'i yapay zekâya okutur; okuma sürerken ya da bekleyen öneri varken yoktur. */
  onExtract?: (AFileId: number) => void;
}

/**
 * Factsheet'in belgeleri: dosya otelin dosyalarına yüklenir ve buraya bağlanır. Otelin var olan dosyası ya da başka bir
 * factsheet'e bağlı dosya da seçilebilir (tek PDF birkaç oteli anlatıyorsa yeniden yüklenmez).
 */
export function FactsheetFiles({ factsheetId, hotelId, listLanguage, canCreate, canUpdate, canDelete, onSaved, onExtract }: FactsheetFilesProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const { api, rows, loading, busy, error, setError, run, save, remove } = useFactsheetRows(C_ENTITY_FILES, C_KEY, factsheetId, listLanguage, onSaved);
  const [available, setAvailable] = useState<EntityRow[]>([]);
  const [language, setLanguage] = useState('');
  const [fileId, setFileId] = useState(0);
  const [confirmId, setConfirmId] = useState(0);
  const [extractId, setExtractId] = useState(0);
  const input = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (!canCreate) return;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_FILES, { Language: listLanguage, FactsheetID: factsheetId, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => {
        setAvailable(R.items);
        setFileId(0);
      })
      .catch((E) => {
        if (!LAbort.signal.aborted) log.warn('available files failed', { error: String(E) });
      });
    return () => LAbort.abort();
    // Bağlı dosyalar değişince seçilebilecekler de değişir.
  }, [api, canCreate, factsheetId, listLanguage, rows]);

  async function upload(AFile: File | undefined) {
    if (input.current) input.current.value = '';
    if (!AFile) return;
    if (AFile.size === 0) return setError('The file is empty.');
    if (AFile.size > C_MAX_FILE_BYTES) return setError('The file is larger than 30 MB.');
    await run(async () => {
      const LQuery = new URLSearchParams({ HotelID: String(hotelId), FileName: shortFileName(AFile.name), FileDetail: 'FactSheet', FileOrder: '0' });
      const LResult = await authorizedRequest<{ value?: number } | number>(`hotelfiles/upload?${LQuery.toString()}`, { method: 'POST', rawBody: AFile, timeoutMs: C_FILE_TIMEOUT_MS });
      const LFileId = typeof LResult === 'number' ? LResult : Number(LResult?.value ?? 0);
      await api.save(C_ENTITY_FILES, 0, { FactsheetID: factsheetId, FileID: LFileId, LanguageCode: language });
      log.info('factsheet file uploaded', { factsheet: factsheetId, file: LFileId, bytes: AFile.size });
    });
  }

  async function download(ARow: EntityRow) {
    setError('');
    try {
      const LBlob = await authorizedRequest<Blob>(`hotelfiles/${Number(ARow.FileID)}/content`, { responseType: 'blob', timeoutMs: C_FILE_TIMEOUT_MS });
      const LUrl = URL.createObjectURL(LBlob);
      const LLink = document.createElement('a');
      LLink.href = LUrl;
      LLink.download = fileNameOf(String(ARow.FilePath ?? 'factsheet.pdf'));
      LLink.click();
      window.setTimeout(() => URL.revokeObjectURL(LUrl), 1000);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The file could not be downloaded.');
    }
  }

  async function unlink(ARow: EntityRow) {
    const LId = Number(ARow[C_KEY]);
    if (confirmId !== LId) return setConfirmId(LId);
    setConfirmId(0);
    await remove(ARow);
  }

  // Belge yapay zekâ servisine gönderilir; bu yüzden ikinci tıklamayla onaylanır.
  function extract(AFileId: number) {
    if (extractId !== AFileId) return setExtractId(AFileId);
    setExtractId(0);
    onExtract?.(AFileId);
  }

  const languageOptions = (ACurrent: string) =>
    [...new Set([...C_LANGUAGES, ACurrent])].map((L) => (
      <option key={L} value={L} translate="no">{L || '–'}</option>
    ));

  return (
    <>
      {canCreate && (
        <div className="cascade-head">
          <label className="inline-field">
            <span>Language</span>
            <select value={language} disabled={busy} onChange={(E) => setLanguage(E.target.value)}>{languageOptions(language)}</select>
          </label>
          <input ref={input} type="file" hidden onChange={(E) => void upload(E.target.files?.[0])} />
          <button type="button" className="btn btn-accent" disabled={busy} onClick={() => input.current?.click()}>
            <Glyph glyph={C_GLYPH_ADD} />
            Upload File
          </button>
          <span className="spacer" />
          {available.length > 0 && (
            <>
              <select className="factsheets-select" aria-label="File" value={fileId} disabled={busy} onChange={(E) => setFileId(Number(E.target.value))}>
                <option value={0}>–</option>
                {available.map((F) => (
                  <option key={String(F.FileID)} value={Number(F.FileID)} translate="no">{fileNameOf(String(F.FilePath ?? ''))} – {String(F.HotelName ?? '')}</option>
                ))}
              </select>
              <button type="button" className="btn" disabled={busy || fileId === 0} onClick={() => void save(null, { FileID: fileId, LanguageCode: language })}>Link File</button>
            </>
          )}
        </div>
      )}
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {extractId > 0 && (
        <div className="alert alert-caution factsheets-alert" role="alert">
          <span>The document will be sent to the AI service to be read. Continue?</span>
          <button type="button" className="btn" onClick={() => extract(extractId)}>Continue</button>
          <button type="button" className="btn btn-subtle" onClick={() => setExtractId(0)}>Cancel</button>
        </div>
      )}
      <div className="table-wrap">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>File Name</th>
              <th>Language</th>
              <th className="num">Size</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {!loading && rows.length === 0 && (
              <tr>
                <td className="empty" colSpan={4}>No records.</td>
              </tr>
            )}
            {rows.map((R) => (
              <tr key={String(R[C_KEY])}>
                <td><button type="button" className="btn btn-subtle" title={uiText(catalog.uiTexts, 'Download')} onClick={() => void download(R)}>{fileNameOf(String(R.FilePath ?? ''))}</button></td>
                <td>
                  <select className="factsheets-select" aria-label="Language" value={String(R.LanguageCode ?? '')} disabled={busy || !canUpdate} onChange={(E) => void save(R, { LanguageCode: E.target.value })}>{languageOptions(String(R.LanguageCode ?? ''))}</select>
                </td>
                <td className="num">{fileSizeText(Number(R.FileSize ?? 0))}</td>
                <td className="num">
                  {canCreate && onExtract && isPdf(String(R.FilePath ?? '')) && (
                    <button type="button" className="btn btn-subtle" disabled={busy || extractId > 0} onClick={() => extract(Number(R.FileID))}>{uiText(catalog.uiTexts, 'Read with AI')}</button>
                  )}
                  {canDelete && (
                    <button type="button" className={`btn ${confirmId === Number(R[C_KEY]) ? 'btn-critical' : 'btn-subtle'}`} disabled={busy} onClick={() => void unlink(R)}>
                      {uiText(catalog.uiTexts, confirmId === Number(R[C_KEY]) ? 'Confirm delete' : 'Unlink')}
                    </button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
