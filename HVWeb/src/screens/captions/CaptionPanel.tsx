import { useEffect, useMemo, useRef, useState, type FormEvent, type ReactNode } from 'react';
import { IconField } from '../../components/IconField';
import { useAuth } from '../../auth/AuthContext';
import { useCatalog } from '../../catalog/CatalogContext';
import { ApiError } from '../../api/http';
import { captionsApi } from '../../api/captions';
import { can, C_GLYPH_CLOSE, C_GLYPH_DELETE, C_GLYPH_SAVE } from '../../lib/catalog';
import { labelSetItems, parseTexts, textsToJson, type ActiveLanguage, type LabelItem, type LabelSets } from '../../lib/referenceData';
import { LanguageTexts } from '../../components/LanguageTexts';
import { Glyph } from '../../components/NavPane';
import { log } from '../../lib/log';
import {
  buildCaptionBody,
  C_MAX_LEVEL,
  C_SET_LABEL_SETS,
  C_SET_LABEL_TYPES,
  C_SET_MESSAGE_TYPES,
  hasUserLanguage,
  isMessageType,
  labelSetChoices,
  newValues,
  validateCaption,
  valuesFromItem,
  type CaptionValues,
} from './captionForm';

interface CaptionPanelProps {
  formId: number;
  title: string;
  captionType: number;
  /** 0: yeni kayıt. */
  captionId: number;
  seedGroup: number;
  seedLines: number;
  /** Yeni kayıtta ön değerlerin okunacağı kayıt (0: yok). */
  seedSourceId: number;
  onClose: () => void;
  onChanged: () => void;
}

type TextKey = 'NameEN' | 'NameTR' | 'NameUser' | 'HintEN' | 'HintTR' | 'HintUser' | 'IconID' | 'Level' | 'GroupCode' | 'Group' | 'Lines'
  | 'Order' | 'Category' | 'TruvaID' | 'ReferenceID';
type CheckKey = 'Status' | 'IsGroup' | 'IsDefault' | 'IsSpecial';

/**
 * Caption / sistem mesajı giriş formu (masaüstü TfrmCaptionEdit), listenin sağında panel. Reference alanı türün
 * setinden seçilir (caption: LabelTypes, mesaj: MessageTypes); mesajda ikon ve Level mesaj tipinden gelir.
 * "Label sets" yalnızca caption'da vardır. Diğer dillerin metinleri dil detaylarından, değiştiyse gönderilir.
 */
export function CaptionPanel({ formId, title, captionType, captionId, seedGroup, seedLines, seedSourceId, onClose, onChanged }: CaptionPanelProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => captionsApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = (user?.languageCode || 'EN').toUpperCase();
  const isNew = captionId <= 0;
  const isMessage = isMessageType(captionType);
  const showUser = hasUserLanguage(userLanguage);

  const [values, setValues] = useState<CaptionValues | null>(null);
  const [sets, setSets] = useState<LabelSets>(new Map());
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [names, setNames] = useState<Map<string, string>>(new Map());
  const [hints, setHints] = useState<Map<string, string>>(new Map());
  const [textsEdited, setTextsEdited] = useState(false);
  const [languages, setLanguages] = useState<ActiveLanguage[]>([]);
  const bodyRef = useRef<HTMLDivElement | null>(null);

  const canSave = can(catalog.grants, formId, isNew ? 'create' : 'update');
  const canDelete = !isNew && can(catalog.grants, formId, 'delete');
  const readOnly = !canSave;

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    const LItem = isNew
      ? seedSourceId > 0
        ? api.item(seedSourceId, userLanguage, LAbort.signal).catch(() => null) // okunamazsa ön değersiz başlar
        : Promise.resolve(null)
      : api.item(captionId, userLanguage, LAbort.signal);
    Promise.all([LItem, catalog.loadLabelSets().catch(() => new Map() as LabelSets)])
      .then(([AItem, ASets]) => {
        setSets(ASets);
        if (isNew) {
          setValues(newValues(captionType, { group: seedGroup, lines: seedLines, source: AItem }));
          setNames(new Map());
          setHints(new Map());
        } else {
          setValues(valuesFromItem(AItem ?? {}));
          setNames(parseTexts(AItem?.NamesJson));
          setHints(parseTexts(AItem?.HintsJson));
        }
        setTextsEdited(false);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The record could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, captionId, seedSourceId, userLanguage]);

  useEffect(() => {
    if (loading) return;
    bodyRef.current?.querySelector<HTMLElement>('input:not([disabled]), select:not([disabled])')?.focus();
  }, [loading]);

  useEffect(() => {
    const LHandler = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LHandler);
    return () => window.removeEventListener('keydown', LHandler);
  }, [busy, onClose]);

  const referenceItems = useMemo<LabelItem[]>(() => labelSetItems(sets, isMessage ? C_SET_MESSAGE_TYPES : C_SET_LABEL_TYPES), [sets, isMessage]);
  const setChoices = useMemo(() => labelSetChoices(labelSetItems(sets, C_SET_LABEL_SETS), values?.LabelSets ?? []), [sets, values?.LabelSets]);

  function setText(AKey: TextKey, AValue: string) {
    setValues((V) => (V ? { ...V, [AKey]: AValue } : V));
  }

  function setCheck(AKey: CheckKey, AValue: boolean) {
    setValues((V) => (V ? { ...V, [AKey]: AValue } : V));
  }

  // Mesaj tipi seçilince ikon ve Level o tipten gelir (masaüstü cbxReferenceChange).
  function changeReference(AValue: string) {
    setValues((V) => {
      if (!V) return V;
      const LItem = isMessage ? referenceItems.find((I) => I.captionId === Number(AValue)) : undefined;
      return LItem ? { ...V, ReferenceID: AValue, IconID: String(LItem.iconId), Level: String(Math.min(LItem.order, C_MAX_LEVEL)) } : { ...V, ReferenceID: AValue };
    });
  }

  function toggleSet(AName: string, AChecked: boolean) {
    setValues((V) => (V ? { ...V, LabelSets: AChecked ? [...V.LabelSets, AName] : V.LabelSets.filter((N) => N.toLowerCase() !== AName.toLowerCase()) } : V));
  }

  function changeText(ACode: string, AKind: 'name' | 'hint', AText: string) {
    (AKind === 'name' ? setNames : setHints)((M) => new Map(M).set(ACode, AText));
    setTextsEdited(true);
  }

  const formLanguages = ['EN', 'TR', ...(showUser ? [userLanguage] : [])];

  function languageTextsJson(AValues: CaptionValues) {
    if (!textsEdited || languages.length === 0) return null;
    const LNames = new Map(names).set('EN', AValues.NameEN).set('TR', AValues.NameTR);
    const LHints = new Map(hints).set('EN', AValues.HintEN).set('TR', AValues.HintTR);
    if (showUser) {
      LNames.set(userLanguage, AValues.NameUser);
      LHints.set(userLanguage, AValues.HintUser);
    }
    return { names: textsToJson(languages, LNames), hints: textsToJson(languages, LHints) };
  }

  async function handleSave(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (!values || !canSave || busy) return;
    const LMessage = validateCaption(values, captionType);
    if (LMessage) {
      setError(LMessage);
      return;
    }
    setBusy(true);
    setError('');
    try {
      const LBody = buildCaptionBody(isNew ? 0 : captionId, captionType, userLanguage, values, languageTextsJson(values));
      if (isNew) {
        const LId = await api.create(LBody);
        log.info('caption created', { id: LId, captionType });
      } else {
        await api.update(LBody);
        log.info('caption saved', { id: captionId });
      }
      onChanged();
      onClose();
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
    } finally {
      setBusy(false);
    }
  }

  async function handleDelete() {
    if (!canDelete || busy) return;
    if (!confirmDelete) {
      setConfirmDelete(true);
      return;
    }
    setBusy(true);
    setError('');
    try {
      await api.remove(captionId);
      log.info('caption deleted', { id: captionId });
      onChanged();
      onClose();
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be deleted.');
      setConfirmDelete(false);
    } finally {
      setBusy(false);
    }
  }

  const disabled = readOnly || busy;
  const text = (AKey: TextKey, ALabel: string, AOptions: { required?: boolean; numeric?: boolean; disabled?: boolean; wide?: boolean } = {}) => (
    <Field id={`cap-${AKey}`} label={ALabel} required={AOptions.required} wide={AOptions.wide}>
      <input
        id={`cap-${AKey}`}
        type="text"
        inputMode={AOptions.numeric ? 'numeric' : undefined}
        value={values?.[AKey] ?? ''}
        disabled={disabled || AOptions.disabled}
        onChange={(E) => setText(AKey, E.target.value)}
      />
    </Field>
  );
  const check = (AKey: CheckKey, ALabel: string) => (
    <label className="check form-check">
      <input id={`cap-${AKey}`} type="checkbox" checked={values?.[AKey] ?? false} disabled={disabled} onChange={(E) => setCheck(AKey, E.target.checked)} />
      {ALabel}
    </label>
  );

  const LReference = Number(values?.ReferenceID || 0);
  const LReferenceKnown = LReference === 0 || referenceItems.some((I) => I.captionId === LReference);
  const LHeading = isNew ? (isMessage ? 'New system message' : 'New caption') : values?.NameEN || `#${captionId}`;

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className="record-panel" onSubmit={handleSave} aria-label={title} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">
              {title} · {isNew ? 'The number is assigned when the record is saved' : `${isMessage ? 'System message' : 'Caption'} ${captionId}`}
            </div>
            <h2 className="panel-title">{LHeading}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>

        <div className="panel-body" ref={bodyRef}>
          {loading && <p className="muted">Loading…</p>}
          {readOnly && !loading && <div className="alert alert-caution">You can view this record but not {isNew ? 'add records' : 'change it'}.</div>}
          {!loading && values && (
            <>
              {text('NameEN', 'Name (EN)', { required: true })}
              {text('NameTR', 'Name (TR)')}
              {showUser && text('NameUser', `Name (${userLanguage})`)}
              {text('HintEN', 'Hint (EN)')}
              {text('HintTR', 'Hint (TR)')}
              {showUser && text('HintUser', `Hint (${userLanguage})`)}
              <Field id="cap-ReferenceID" label={isMessage ? 'Message type' : 'Type of form'}>
                <select id="cap-ReferenceID" value={String(LReference)} disabled={disabled} onChange={(E) => changeReference(E.target.value)}>
                  <option value="0">(None)</option>
                  {!LReferenceKnown && <option value={String(LReference)}>#{LReference}</option>}
                  {referenceItems.map((I) => (
                    <option key={I.captionId} value={String(I.captionId)}>
                      {I.name}
                    </option>
                  ))}
                </select>
              </Field>
              <div className="field-grid">
                {text('Group', 'Group', { numeric: true })}
                {text('Lines', 'Line', { numeric: true })}
                {text('Order', 'Order', { numeric: true })}
                {text('Level', 'Level', { numeric: true })}
                {text('Category', 'Category', { numeric: true })}
                {text('GroupCode', 'Group code')}
                {text('TruvaID', 'Truva ID', { numeric: true })}
                <Field id="cap-IconID" label="Icon" wide>
                  <IconField id="cap-IconID" value={values?.IconID ?? ''} disabled={disabled || isMessage} onChange={(V) => setText('IconID', V)} />
                </Field>
              </div>
              {!isMessage && (
                <fieldset className="field check-list">
                  <legend>Label sets</legend>
                  {setChoices.length === 0 && <p className="muted small">No label sets are defined.</p>}
                  {setChoices.map((N) => (
                    <label key={N} className="check">
                      <input type="checkbox" checked={values.LabelSets.some((S) => S.toLowerCase() === N.toLowerCase())} disabled={disabled}
                        onChange={(E) => toggleSet(N, E.target.checked)} />
                      {N}
                    </label>
                  ))}
                </fieldset>
              )}
              <div className="check-row">
                {check('Status', 'Active')}
                {check('IsGroup', 'Is group')}
                {check('IsDefault', 'Is default')}
                {check('IsSpecial', 'Is special')}
              </div>
              <LanguageTexts formLanguages={formLanguages} hasHints names={names} hints={hints} disabled={disabled} onLanguages={setLanguages} onChange={changeText} />
            </>
          )}
        </div>

        {error && (
          <div className="alert alert-critical panel-alert" role="alert">
            {error}
          </div>
        )}
        <footer className="panel-foot">
          {canDelete && (
            <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={handleDelete} disabled={busy || loading}>
              <Glyph glyph={C_GLYPH_DELETE} />
              {confirmDelete ? 'Confirm delete' : 'Delete'}
            </button>
          )}
          {confirmDelete && (
            <button type="button" className="btn btn-subtle" onClick={() => setConfirmDelete(false)} disabled={busy}>
              Keep
            </button>
          )}
          <span className="spacer" />
          <button type="button" className="btn" onClick={onClose} disabled={busy}>
            Cancel
          </button>
          {canSave && (
            <button type="submit" className="btn btn-accent" disabled={busy || loading || !values}>
              <Glyph glyph={C_GLYPH_SAVE} />
              {busy ? 'Saving…' : 'Save'}
            </button>
          )}
        </footer>
      </form>
    </div>
  );
}

function Field({ id, label, required, wide, children }: { id: string; label: string; required?: boolean; wide?: boolean; children: ReactNode }) {
  return (
    <div className={`field${wide ? ' field-wide' : ''}`}>
      <label htmlFor={id}>
        {label}
        {required && <span className="req" aria-hidden> *</span>}
      </label>
      {children}
    </div>
  );
}
