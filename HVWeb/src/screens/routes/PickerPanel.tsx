import { useEffect, useMemo, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow, type ListRequest } from '../../api/entities';
import { baseDef, C_GLYPH_ADD, C_GLYPH_CLOSE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { num, pickerRows, rowCode, rowName, searchPicker, type PickerSpec } from './cascade';

// Ekran tanımı okunamazsa kullanılan anahtar ve tür alanları (ScreenDefs ile aynı).
const C_FALLBACK: Record<string, { keyField: string; typeFilter: string }> = {
  excursions: { keyField: 'ExcursionID', typeFilter: 'CategoryID' },
  geographics: { keyField: 'GeographicID', typeFilter: 'GeographicType' },
  hotels: { keyField: 'HotelID', typeFilter: '' },
};

interface PickerPanelProps {
  spec: PickerSpec;
  listLanguage: string;
  /** Tabloda zaten olan kayıtlar listede gösterilmez. */
  existing: Set<number>;
  onPick(AId: number): Promise<void>;
  onClose(): void;
}

/** Ekleme seçim listesi (masaüstü TfrmEntityPicker): hedef tablonun aktif kayıtları, arama ve tek seçim. */
export function PickerPanel({ spec, listLanguage, existing, onPick, onClose }: PickerPanelProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const def = baseDef(catalog.screens, spec.targetEntity, spec.targetType);
  const keyField = (spec.listBody ? 'ID' : def?.keyField) || C_FALLBACK[spec.targetEntity]?.keyField || 'ID';
  const typeFilter = def?.typeFilter ?? C_FALLBACK[spec.targetEntity]?.typeFilter ?? '';
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [search, setSearch] = useState('');
  const [picked, setPicked] = useState(0);

  useEffect(() => {
    const LAbort = new AbortController();
    const LBody: ListRequest = { Language: listLanguage, ...spec.listBody };
    if (!spec.listBody && typeFilter && spec.targetType > 0) LBody[typeFilter] = spec.targetType;
    api
      .list(spec.targetEntity, LBody, LAbort.signal)
      .then((R) => setRows(pickerRows(R.items, spec).filter((I) => I.Status === undefined || Number(I.Status) === 1)))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, spec, listLanguage, typeFilter]);

  useEffect(() => {
    const LKey = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LKey);
    return () => window.removeEventListener('keydown', LKey);
  }, [busy, onClose]);

  const visible = useMemo(
    () => searchPicker(rows, search).filter((R) => !existing.has(num(R, keyField))).sort((A, B) => rowName(A).localeCompare(rowName(B))),
    [rows, search, existing, keyField],
  );

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (picked === 0 || busy) return;
    setBusy(true);
    setError('');
    try {
      await onPick(picked);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be added.');
      setBusy(false);
    }
  }

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className="record-panel" onSubmit={handleSubmit} aria-label={spec.title} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">Select a record to add</div>
            <h2 className="panel-title">{spec.title}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>
        <div className="panel-body">
          <input className="search" type="search" placeholder="Search…" aria-label="Search records" value={search} autoFocus onChange={(E) => setSearch(E.target.value)} />
          {loading && <p className="muted">Loading…</p>}
          {!loading && (
            <fieldset className="field check-list user-list">
              <legend>{visible.length} record(s)</legend>
              {visible.map((R) => {
                const LId = num(R, keyField);
                const LCode = rowCode(R);
                return (
                  <label key={LId} className="check">
                    <input type="radio" name="picked" checked={picked === LId} disabled={busy} onChange={() => setPicked(LId)} />
                    {rowName(R)}
                    {LCode && <span className="muted small"> ({LCode})</span>}
                  </label>
                );
              })}
              {visible.length === 0 && <p className="muted small">No records to add.</p>}
            </fieldset>
          )}
        </div>
        {error && <div className="alert alert-critical panel-alert" role="alert">{error}</div>}
        <footer className="panel-foot">
          <span className="spacer" />
          <button type="button" className="btn" onClick={onClose} disabled={busy}>Cancel</button>
          <button type="submit" className="btn btn-accent" disabled={picked === 0 || busy}>
            <Glyph glyph={C_GLYPH_ADD} />
            {busy ? 'Adding…' : 'Add'}
          </button>
        </footer>
      </form>
    </div>
  );
}
