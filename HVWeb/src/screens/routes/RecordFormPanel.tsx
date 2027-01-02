import { useEffect, useMemo, useState, type FormEvent, type ReactNode } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { C_GLYPH_CLOSE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import { formBody, type FormField, type FormValues } from './ticketSales';
import { DateInput } from '../../components/DateInput';

interface RecordFormPanelProps {
  title: string;
  subtitle: string;
  entity: string;
  /** Değiştirilen kaydın numarası; yeni kayıtta 0. */
  id: number;
  fields: FormField[];
  values: FormValues;
  onChange(AField: string, AValue: string): void;
  /** Gösterilmeden kayıtla giden alanlar (üst kayıt, RowVersion...). */
  extra?: EntityRow;
  /** Kaydetmeden önce sorulacak uyarı; ikinci Save'de kayıt yapılır. */
  warning?(ABody: EntityRow): string;
  /** Listeler okunurken kayıt yapılmaz. */
  loading?: boolean;
  /** Alanların altındaki bilgi (ör. bulunan fiyat). */
  note?: ReactNode;
  onSaved(AId: number): void;
  onClose(): void;
}

/** Alanlardan oluşan kayıt paneli; değerleri çağıran tutar, denetim ve kayıt buradadır (masaüstü TfrmContractRow). */
export function RecordFormPanel({ title, subtitle, entity, id, fields, values, onChange, extra, warning, loading = false, note, onSaved, onClose }: RecordFormPanelProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [asked, setAsked] = useState('');

  useEffect(() => {
    const LKey = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LKey);
    return () => window.removeEventListener('keydown', LKey);
  }, [busy, onClose]);

  async function submit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy || loading) return;
    const LData = formBody(fields, values);
    if (!LData.ok) {
      setError(LData.message);
      document.getElementById(`record-${LData.field}`)?.focus();
      return;
    }
    const LWarning = warning?.(LData.body) ?? '';
    setError('');
    if (LWarning && LWarning !== asked) {
      setAsked(LWarning);
      return;
    }
    setBusy(true);
    try {
      const LSaved = await api.save(entity, id, { ...LData.body, ...extra });
      log.info('record saved', { entity, id: id || LSaved });
      onSaved(id || LSaved);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
      setBusy(false);
    }
  }

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className="record-panel" onSubmit={submit} aria-label={title} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">{subtitle}</div>
            <h2 className="panel-title">{title}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>
        <div className="panel-body">
          <div className="field-grid">
            {fields.map((F, I) => {
              const LProps = {
                id: `record-${F.field}`,
                value: values[F.field] ?? '',
                disabled: busy,
                autoFocus: I === 0,
                onChange: (E: { target: { value: string } }) => {
                  setAsked('');
                  onChange(F.field, E.target.value);
                },
              };
              const LHasNone = F.options?.some((O) => O.id === '0');
              return (
                <div key={F.field} className="field">
                  <label htmlFor={LProps.id}>
                    {F.title}
                    {F.required && <span className="req"> *</span>}
                  </label>
                  {F.kind === 'choice' ? (
                    <select {...LProps} value={LProps.value === '0' && !LHasNone ? '' : LProps.value}>
                      {!LHasNone && <option value="" />}
                      {(F.options ?? []).map((O) => <option key={O.id} value={O.id}>{O.name}</option>)}
                    </select>
                  ) : F.kind === 'date' ? (
                    <DateInput {...LProps} onChange={(V) => LProps.onChange({ target: { value: V } })} />
                  ) : (
                    <input {...LProps} type="text" inputMode={F.kind === 'integer' ? 'numeric' : F.kind === 'number' ? 'decimal' : undefined} maxLength={F.maxLength} />
                  )}
                </div>
              );
            })}
          </div>
          {note}
        </div>
        {(error || asked) && <div className="alert alert-critical panel-alert" role="alert">{error || asked}</div>}
        <footer className="panel-foot">
          <span className="spacer" />
          <button type="button" className="btn" onClick={onClose} disabled={busy}>Cancel</button>
          <button type="submit" className="btn btn-accent" disabled={busy || loading}>{busy ? 'Saving…' : asked ? 'Save anyway' : 'Save'}</button>
        </footer>
      </form>
    </div>
  );
}

type StaticPanelProps = Omit<RecordFormPanelProps, 'values' | 'onChange'> & { first: FormValues };

/** Alanları birbirine bağlı olmayan kayıtlar için: değerleri kendi tutar. */
export function SimpleFormPanel({ first, ...AProps }: StaticPanelProps) {
  const [values, setValues] = useState<FormValues>(first);
  return <RecordFormPanel {...AProps} values={values} onChange={(AField, AValue) => setValues((V) => ({ ...V, [AField]: AValue }))} />;
}
