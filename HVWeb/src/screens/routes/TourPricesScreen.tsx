import { useCallback, useEffect, useMemo, useState, type FormEvent } from 'react';
import { useAuth } from '../../auth/AuthContext';
import { ApiError } from '../../api/http';
import { entitiesApi, type EntityRow } from '../../api/entities';
import { C_GLYPH_CLOSE } from '../../lib/catalog';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import type { CustomScreenProps } from '../types';
import { CascadeScreen, type PaneExtraContext } from './CascadeScreen';
import { cellText, displayText, num } from './cascade';
import {
  C_CONTRACTS,
  C_ENTITY_TOUR_CONTRACTS,
  C_PROMOTIONS,
  C_VIEW_CHOICES,
  contractBody,
  contractFields,
  contractValues,
  tourPricesConfig,
  type ContractValues,
} from './tourPrices';
import { DateInput } from '../../components/DateInput';

interface ContractPanelProps {
  type: number;
  isPromotion: boolean;
  /** Değiştirilen kayıt; yeni kayıtta undefined. */
  row: EntityRow | undefined;
  /** Seçili kontrat: promosyonun bağlanacağı, yeni kontratın önerilerinin alınacağı kayıt. */
  contract: EntityRow | undefined;
  choices: EntityRow[];
  listLanguage: string;
  canSave: boolean;
  onSaved(AId: number): void;
  onClose(): void;
}

/** Kontrat ve promosyon bilgileri (masaüstü TfrmContractRow). */
function ContractPanel({ type, isPromotion, row, contract, choices, listLanguage, canSave, onSaved, onClose }: ContractPanelProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const fields = useMemo(() => contractFields(type, isPromotion, !row), [type, isPromotion, row]);
  const [values, setValues] = useState<ContractValues>(() => contractValues(fields, row, contract, isPromotion));
  const [sources, setSources] = useState<EntityRow[]>([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const LTitle = isPromotion ? 'Promotion' : 'Tour Contract';
  const LContractId = num(contract, 'ContractID');

  // Fiyatları kopyalanabilecek kayıtlar yalnızca yeni kayıtta gerekir.
  useEffect(() => {
    if (row) return undefined;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_TOUR_CONTRACTS, { Language: listLanguage, Type: type, View: isPromotion ? 1 : 0, MainID: isPromotion ? LContractId : 0 }, LAbort.signal)
      .then((R) => setSources(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, row, listLanguage, type, isPromotion, LContractId]);

  useEffect(() => {
    const LKey = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LKey);
    return () => window.removeEventListener('keydown', LKey);
  }, [busy, onClose]);

  function options(AKind: string): { id: string; name: string }[] {
    if (AKind !== 'Source') return choices.filter((C) => C.Kind === AKind).map((C) => ({ id: cellText(C, 'ID'), name: cellText(C, 'Name') }));
    const LDate = (R: EntityRow, AField: string) => displayText(R, { field: AField, title: '', kind: 'date' });
    return sources.map((S) => ({
      id: cellText(S, 'ContractID'),
      name: `${cellText(S, isPromotion ? 'RateBaseName' : 'PartyName')} | ${LDate(S, 'DateFrom')} - ${LDate(S, 'DateTo')} | ${cellText(S, 'ContractID')}`,
    }));
  }

  async function submit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy || !canSave) return;
    const LData = contractBody(fields, values);
    if (!LData.ok) {
      setError(LData.message);
      document.getElementById(`tour-${LData.field}`)?.focus();
      return;
    }
    const LId = num(row, 'ContractID');
    const LBody = row ? { ...LData.body, RowVersion: row.RowVersion } : { ...LData.body, ...(isPromotion ? { MainID: LContractId } : { Type: type }) };
    setBusy(true);
    setError('');
    try {
      const LSaved = await api.save(C_ENTITY_TOUR_CONTRACTS, LId, LBody);
      log.info('tour contract saved', { id: LSaved || LId, promotion: isPromotion });
      onSaved(LId || LSaved);
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
      setBusy(false);
    }
  }

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className="record-panel" onSubmit={submit} aria-label={LTitle} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">{row ? cellText(row, 'ContractID') : 'New'}</div>
            <h2 className="panel-title">{LTitle}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>
        <div className="panel-body">
          <div className="field-grid">
            {fields.map((F, I) => {
              const LProps = {
                id: `tour-${F.field}`,
                value: values[F.field] ?? '',
                disabled: busy || !canSave,
                autoFocus: I === 0,
                onChange: (E: { target: { value: string } }) => setValues({ ...values, [F.field]: E.target.value }),
              };
              return (
                <div key={F.field} className="field">
                  <label htmlFor={LProps.id}>
                    {F.title}
                    {F.required && <span className="req"> *</span>}
                  </label>
                  {F.kind === 'choice' ? (
                    <select {...LProps}>
                      <option value="" />
                      {options(F.choices ?? '').map((O) => (
                        <option key={O.id} value={O.id}>{O.name}</option>
                      ))}
                    </select>
                  ) : F.kind === 'date' ? (
                    <DateInput {...LProps} onChange={(V) => LProps.onChange({ target: { value: V } })} />
                  ) : (
                    <input {...LProps} type="text" inputMode={F.kind === 'number' ? 'decimal' : undefined} maxLength={F.kind === 'text' ? 180 : undefined} />
                  )}
                </div>
              );
            })}
          </div>
        </div>
        {error && <div className="alert alert-critical panel-alert" role="alert">{error}</div>}
        <footer className="panel-foot">
          <span className="spacer" />
          <button type="button" className="btn" onClick={onClose} disabled={busy}>Cancel</button>
          <button type="submit" className="btn btn-accent" disabled={busy || !canSave}>{busy ? 'Saving…' : 'Save'}</button>
        </footer>
      </form>
    </div>
  );
}

interface RecordToolsProps {
  ctx: PaneExtraContext;
  type: number;
  isPromotion: boolean;
  choices: EntityRow[];
  listLanguage: string;
}

/** Kontratlar ve Promosyonlar tablosunun New / Edit düğmeleri. */
function RecordTools({ ctx, type, isPromotion, choices, listLanguage }: RecordToolsProps) {
  const [open, setOpen] = useState<'' | 'new' | 'edit'>('');
  const LContract = ctx.selection[C_CONTRACTS];
  const LRow = isPromotion ? ctx.selection[C_PROMOTIONS] : LContract;
  const close = useCallback(() => setOpen(''), []);
  return (
    <div className="period-editor">
      <button type="button" className="btn" onClick={() => setOpen('new')} disabled={ctx.busy || !ctx.canCreate || (isPromotion && !LContract)}>New</button>
      <button type="button" className="btn" onClick={() => setOpen('edit')} disabled={ctx.busy || !LRow}>Edit</button>
      {open && (
        <ContractPanel
          type={type}
          isPromotion={isPromotion}
          row={open === 'edit' ? LRow : undefined}
          contract={LContract}
          choices={choices}
          listLanguage={listLanguage}
          canSave={open === 'edit' ? ctx.canUpdate : ctx.canCreate}
          onSaved={(AId) => {
            close();
            ctx.setError('');
            void ctx.reload(AId).then(() => ctx.setStatus('Saved.'));
          }}
          onClose={close}
        />
      )}
    </div>
  );
}

/** tourcontracts: Costs (10254, tür 1) ve Selling Rates (10257, tür 2). */
export function TourPricesScreen({ page, formId, listLanguage }: CustomScreenProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const type = page.recordType;
  const config = useMemo(() => tourPricesConfig(type), [type]);
  const [choices, setChoices] = useState<EntityRow[] | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    const LAbort = new AbortController();
    setChoices(null);
    setError('');
    api
      .list(C_ENTITY_TOUR_CONTRACTS, { Language: listLanguage, Type: type, View: C_VIEW_CHOICES }, LAbort.signal)
      .then((R) => setChoices(R.items))
      .catch((E) => {
        if (!LAbort.signal.aborted) setError(E instanceof ApiError ? E.message : 'The list could not be loaded.');
      });
    return () => LAbort.abort();
  }, [api, listLanguage, type]);

  const extras = useMemo(
    () => ({
      [C_CONTRACTS]: (ctx: PaneExtraContext) => <RecordTools ctx={ctx} type={type} isPromotion={false} choices={choices ?? []} listLanguage={listLanguage} />,
      [C_PROMOTIONS]: (ctx: PaneExtraContext) => <RecordTools ctx={ctx} type={type} isPromotion choices={choices ?? []} listLanguage={listLanguage} />,
    }),
    [type, choices, listLanguage],
  );

  if (error) return <div className="alert alert-critical" role="alert">{error}</div>;
  if (!choices) return <p className="muted">Loading…</p>;
  const LOpen = choices.some((C) => C.Kind === 'EntryOpen' && Number(C.ID) === 1);
  return (
    <>
      {!LOpen && <p className="muted">Tour contracts are still entered in the old system. This screen is view only.</p>}
      <CascadeScreen key={type} config={config} formId={formId} listLanguage={listLanguage} extras={extras} readOnly={!LOpen} />
    </>
  );
}
