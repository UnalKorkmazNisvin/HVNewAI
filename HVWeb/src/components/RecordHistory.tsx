import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../auth/AuthContext';
import { ApiError } from '../api/http';
import { entitiesApi, type EntityRow } from '../api/entities';
import { cellText } from '../lib/screenColumns';

interface RecordHistoryProps {
  entity: string;
  recordId: number;
  language: string;
}

const C_HTTP_NOT_FOUND = 404;
const C_CELL_MAX = 80;

const C_ACTIONS: Record<string, string> = { I: 'Insert', U: 'Update', D: 'Delete' };

function actionText(ARow: EntityRow): string {
  const LCode = cellText(ARow, 'Action');
  return C_ACTIONS[LCode.toUpperCase()] ?? LCode;
}

// Sunucu sırasına güvenmeden en yeni sürüm başa alınır (aynı sürümde sunucu sırası korunur)
function newestFirst(ARows: EntityRow[]): EntityRow[] {
  return ARows
    .map((R, I) => ({ R, I }))
    .sort((A, B) => Number(B.R.VersionNo ?? 0) - Number(A.R.VersionNo ?? 0) || A.I - B.I)
    .map((X) => X.R);
}

function shortText(AText: string): string {
  return AText.length > C_CELL_MAX ? `${AText.slice(0, C_CELL_MAX)}…` : AText;
}

/**
 * Kaydın değişiklik geçmişi (masaüstü TfrmRecordHistory): sürüm / alan satırları, en yenisi başta.
 * Uzun değerin tamamı satıra tıklanınca altta gösterilir. Saatler yerel saate çevrilir (sunucu UTC + "Z" gönderir).
 */
export function RecordHistory({ entity, recordId, language }: RecordHistoryProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [rows, setRows] = useState<EntityRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [selected, setSelected] = useState(0);

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    setSelected(0);
    api
      .history(entity, recordId, language, LAbort.signal)
      .then((AResult) => setRows(newestFirst(AResult.items)))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        if (E instanceof ApiError && E.status === C_HTTP_NOT_FOUND) setRows([]);
        else setError(E instanceof ApiError ? E.message : 'The history could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, entity, recordId, language]);

  if (loading) return <p className="muted">Loading history…</p>;
  if (error) return <div className="alert alert-critical">{error}</div>;
  if (rows.length === 0) return <p className="muted">No changes have been recorded for this record.</p>;

  const LCurrent = selected >= 0 ? rows[selected] : null;
  return (
    <div className="history">
      <div className="table-wrap history-table">
        <table className="grid grid-compact">
          <thead>
            <tr>
              <th>Version</th>
              <th>Changed at</th>
              <th>Action</th>
              <th>User</th>
              <th>Field</th>
              <th>Old value</th>
              <th>New value</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((R, I) => (
              <tr key={I} className={`row-link${I === selected ? ' row-selected' : ''}`} tabIndex={0} onClick={() => setSelected(I)}
                onKeyDown={(E) => E.key === 'Enter' && setSelected(I)}>
                <td data-label="Version">{cellText(R, 'VersionNo')}</td>
                <td data-label="Changed at">{cellText(R, 'ChangedAt')}</td>
                <td data-label="Action">{actionText(R)}</td>
                <td data-label="User">{cellText(R, 'ChangedByName') || cellText(R, 'ChangedBy')}</td>
                <td data-label="Field">{cellText(R, 'FieldName')}</td>
                <td data-label="Old value">{shortText(cellText(R, 'OldValue'))}</td>
                <td data-label="New value">{shortText(cellText(R, 'NewValue'))}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {LCurrent && (
        <div className="history-detail">
          <div className="small muted">
            {[cellText(LCurrent, 'FieldName') || actionText(LCurrent), cellText(LCurrent, 'ChangedAt'), cellText(LCurrent, 'ChangedTerminal')]
              .filter(Boolean)
              .join(' · ')}
          </div>
          <div className="history-values">
            <div>
              <div className="small muted">Old value</div>
              <pre>{cellText(LCurrent, 'OldValue') || '—'}</pre>
            </div>
            <div>
              <div className="small muted">New value</div>
              <pre>{cellText(LCurrent, 'NewValue') || '—'}</pre>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
