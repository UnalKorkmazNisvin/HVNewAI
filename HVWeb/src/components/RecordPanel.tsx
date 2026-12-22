import { useEffect, useMemo, useRef, useState, type FormEvent, type ReactNode } from 'react';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { ApiError } from '../api/http';
import { entitiesApi, type EntityMetadata, type EntityRow, type ListRequest } from '../api/entities';
import { baseDef, can, C_GLYPH_CLOSE, C_GLYPH_DELETE, C_GLYPH_SAVE, findLookup, type ScreenDef, type ScreenLookup } from '../lib/catalog';
import {
  buildSaveBody,
  formFields,
  groupFields,
  initialValues,
  saveParams,
  supportsLanguageTexts,
  validate,
  type FieldSpec,
  type FormValues,
} from '../lib/recordForm';
import { labelSetItems, parseTexts, textsToJson, type ActiveLanguage } from '../lib/referenceData';
import { LanguageTexts } from './LanguageTexts';
import { RecordHistory } from './RecordHistory';
import { ContactDetails } from './ContactDetails';
import { IconField } from './IconField';
import {
  C_CONTACT_ENTITIES,
  C_CONTACT_MIRRORS,
  C_ENTITY_COMMONS,
  C_FIELD_COMMONS,
  C_MAX_JSON_LENGTH,
  C_TEXT_TOO_LONG,
  C_TYPE_CONTACT_NAMES,
  contactJson,
  contactState,
  mirrorValues,
  parseTitles,
  type ContactState,
} from '../lib/contactDetails';
import { Glyph } from './NavPane';
import { log } from '../lib/log';
import { uiText } from '../lib/uiTexts';

interface RecordPanelProps {
  def: ScreenDef;
  /** Yetki bu form numarasıyla denetlenir. */
  formId: number;
  title: string;
  /** 0: yeni kayıt. */
  recordId: number;
  /** Yeni kayıtta alanlara yazılacak başlangıç değerleri (tür, yan listede seçilen kayıt). */
  defaults: EntityRow;
  onClose: () => void;
  /** Kayıt eklendi, değişti ya da silindi: liste yeniden okunur. */
  onChanged: () => void;
}

const C_HTTP_CONFLICT = 409;

/**
 * Genel kayıt formu (masaüstü TfrmEntityEdit karşılığı), listenin sağında açılan panel.
 * Alanlar tablonun Crud parametrelerinden gelir (src/lib/recordForm.ts). Düğmeler yetkiye göre açılır;
 * son denetim sunucudadır, sunucunun hata metni olduğu gibi gösterilir.
 */
export function RecordPanel({ def, formId, title, recordId, defaults, onClose, onChanged }: RecordPanelProps) {
  const { authorizedRequest, user } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const userLanguage = user?.languageCode || 'EN';
  const isNew = recordId <= 0;

  const [meta, setMeta] = useState<EntityMetadata>();
  const [item, setItem] = useState<EntityRow | null>(null);
  const [values, setValues] = useState<FormValues>({});
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [view, setView] = useState<'form' | 'contact' | 'history'>('form');
  const [contact, setContact] = useState<ContactState | null>(null);
  const [contactEdited, setContactEdited] = useState(false);
  // Dil detayları: kayıttaki metinler; textsEdited olmadıkça sunucuya gönderilmez.
  const [names, setNames] = useState<Map<string, string>>(new Map());
  const [hints, setHints] = useState<Map<string, string>>(new Map());
  const [textsEdited, setTextsEdited] = useState(false);
  const [languages, setLanguages] = useState<ActiveLanguage[]>([]);
  const bodyRef = useRef<HTMLDivElement | null>(null);

  // Şirket, işyeri, operatör ve otel kartlarında [Commons] JSON'ı ayrı sekmede düzenlenir (masaüstü TContactDetails).
  const hasContact = C_CONTACT_ENTITIES.has(def.entity.toLowerCase()) && saveParams(meta).some((P) => P.name === C_FIELD_COMMONS);

  const fields = useMemo<FieldSpec[]>(
    () =>
      formFields(meta, {
        def,
        userLanguage,
        findLookup: (AField) => findLookup(catalog.screens, def.entity, def.typeValue, AField),
      })
        .filter((F) => !(hasContact && F.name === C_FIELD_COMMONS))
        // İletişim detaylarından yazılan alanlar burada değiştirilmez.
        .map((F) => (hasContact && F.name in (C_CONTACT_MIRRORS[def.entity.toLowerCase()] ?? {}) ? { ...F, readOnly: true } : F))
        // Başlık kullanıcının dilinde (caption setinde İngilizce metniyle eşleşen label kaydı).
        .map((F) => ({ ...F, label: uiText(catalog.uiTexts, F.label) })),
    [meta, def, userLanguage, catalog.screens, catalog.uiTexts, hasContact],
  );

  const canSave = can(catalog.grants, formId, isNew ? 'create' : 'update');
  const canDelete = !isNew && can(catalog.grants, formId, 'delete');

  useEffect(() => {
    const LAbort = new AbortController();
    setLoading(true);
    setError('');
    setConfirmDelete(false);
    Promise.all([
      api.metadata(def.entity, LAbort.signal),
      isNew ? Promise.resolve(null) : api.item(def.entity, recordId, userLanguage, LAbort.signal),
    ])
      .then(([AMeta, AItem]) => {
        setMeta(AMeta);
        setItem(AItem);
        setNames(parseTexts(AItem?.NamesJson));
        setHints(parseTexts(AItem?.HintsJson));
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
  }, [api, def.entity, recordId, isNew, userLanguage]);

  // İletişim detayları: ünvan listesi (Commons 1193) okununca kaydın JSON'ıyla doldurulur.
  useEffect(() => {
    setContact(null);
    setContactEdited(false);
    if (loading || !hasContact) return;
    const LAbort = new AbortController();
    api
      .list(C_ENTITY_COMMONS, { Language: catalog.listLanguage, CommonType: C_TYPE_CONTACT_NAMES }, LAbort.signal)
      .then((R) => setContact(contactState(item?.[C_FIELD_COMMONS], parseTitles(R.items))))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        log.warn('contact titles could not be loaded', { error: String(E) });
        setContact(contactState(item?.[C_FIELD_COMMONS], []));
      });
    return () => LAbort.abort();
  }, [api, loading, hasContact, item, catalog.listLanguage]);

  // Alanlar ve kayıt hazır olunca form değerleri bir kez yazılır.
  useEffect(() => {
    if (loading) return;
    setValues(initialValues(fields, item, defaults));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [loading, fields, item]);

  // İlk düzenlenebilir alana odaklanılır.
  useEffect(() => {
    if (loading) return;
    bodyRef.current?.querySelector<HTMLElement>('input:not([disabled]), select:not([disabled]), textarea:not([disabled])')?.focus();
  }, [loading, fields]);

  useEffect(() => {
    const LHandler = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) onClose();
    };
    window.addEventListener('keydown', LHandler);
    return () => window.removeEventListener('keydown', LHandler);
  }, [busy, onClose]);

  function setValue(AName: string, AValue: string) {
    setValues((V) => ({ ...V, [AName]: AValue }));
  }

  // Formda kendi alanı olan diller: EN, TR ve (NameUser görünüyorsa) kullanıcının dili.
  const formLanguages = ['EN', 'TR', ...(fields.some((F) => F.name === 'NameUser') ? [userLanguage.toUpperCase()] : [])];

  function changeText(ACode: string, AKind: 'name' | 'hint', AText: string) {
    const LSetter = AKind === 'name' ? setNames : setHints;
    LSetter((M) => new Map(M).set(ACode, AText));
    setTextsEdited(true);
  }

  /** Gönderilecek dil metinleri: formdaki dillerin metni formdan, diğerleri dil detaylarından. */
  function languageTextsJson() {
    if (!textsEdited || languages.length === 0) return null;
    const LNames = new Map(names);
    const LHints = new Map(hints);
    const LFromForm: Array<[string, string]> = [['EN', 'EN'], ['TR', 'TR'], [userLanguage.toUpperCase(), 'User']];
    for (const [LCode, LSuffix] of LFromForm) {
      if (`Name${LSuffix}` in values) LNames.set(LCode, values[`Name${LSuffix}`]);
      if (`Hint${LSuffix}` in values) LHints.set(LCode, values[`Hint${LSuffix}`]);
    }
    return { names: textsToJson(languages, LNames), hints: textsToJson(languages, LHints) };
  }

  async function handleSave(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (!canSave || busy) return;
    const LMessage = validate(fields, values);
    if (LMessage) {
      setError(LMessage);
      return;
    }
    setBusy(true);
    setError('');
    try {
      const LBody = buildSaveBody(saveParams(meta), fields, values, item, defaults, userLanguage, languageTextsJson());
      if (hasContact && contact && contactEdited) {
        const LJson = contactJson(item?.[C_FIELD_COMMONS], contact);
        if (LJson.length > C_MAX_JSON_LENGTH) {
          setError(C_TEXT_TOO_LONG);
          setView('contact');
          return;
        }
        LBody[C_FIELD_COMMONS] = LJson;
        for (const [LField, LText] of Object.entries(mirrorValues(def.entity, contact))) if (LField in LBody) LBody[LField] = LText;
      }
      const LId = await api.save(def.entity, isNew ? 0 : recordId, LBody);
      log.info('record saved', { entity: def.entity, id: LId, isNew });
      onChanged();
      onClose();
    } catch (E) {
      if (E instanceof ApiError && E.status === C_HTTP_CONFLICT) setError(`${E.message} Reload the record and try again.`);
      else setError(E instanceof ApiError ? E.message : 'The record could not be saved.');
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
      await api.remove(def.entity, recordId);
      log.info('record deleted', { entity: def.entity, id: recordId });
      onChanged();
      onClose();
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'The record could not be deleted.');
      setConfirmDelete(false);
    } finally {
      setBusy(false);
    }
  }

  const readOnlyForm = !canSave;

  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      <form className={`record-panel${hasContact ? ' wide' : ''}`} onSubmit={handleSave} aria-label={title} noValidate>
        <header className="panel-head">
          <div>
            <div className="small muted">{title}</div>
            <h2 className="panel-title">{isNew ? 'New record' : String(item?.NameUser || item?.NameEN || item?.Code || `#${recordId}`)}</h2>
          </div>
          <button type="button" className="icon-btn" onClick={onClose} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>

        {(!isNew || hasContact) && (
          <div className="panel-tabs" role="tablist">
            <button type="button" role="tab" aria-selected={view === 'form'} className={`panel-tab${view === 'form' ? ' active' : ''}`} onClick={() => setView('form')}>
              Details
            </button>
            {hasContact && (
              <button type="button" role="tab" aria-selected={view === 'contact'} className={`panel-tab${view === 'contact' ? ' active' : ''}`} onClick={() => setView('contact')}>
                Contact details
              </button>
            )}
            {!isNew && (
              <button type="button" role="tab" aria-selected={view === 'history'} className={`panel-tab${view === 'history' ? ' active' : ''}`} onClick={() => setView('history')}>
                History
              </button>
            )}
          </div>
        )}

        {view === 'contact' && hasContact && (
          <div className="panel-body">
            {!contact && <p className="muted">Loading…</p>}
            {contact && (
              <ContactDetails
                state={contact}
                disabled={readOnlyForm || busy}
                onChange={(AState) => {
                  setContact(AState);
                  setContactEdited(true);
                  const LMirrors = mirrorValues(def.entity, AState);
                  setValues((V) => {
                    const LNext = { ...V };
                    for (const [LField, LText] of Object.entries(LMirrors)) if (LField in V) LNext[LField] = LText;
                    return LNext;
                  });
                }}
              />
            )}
          </div>
        )}

        {view === 'history' && !isNew && (
          <div className="panel-body">
            <RecordHistory entity={def.entity} recordId={recordId} language={userLanguage} />
          </div>
        )}

        <div className="panel-body" ref={bodyRef} hidden={view !== 'form'}>
          {loading && <p className="muted">Loading…</p>}
          {!loading && fields.length === 0 && !error && <p className="muted">This table cannot be edited on the web.</p>}
          {readOnlyForm && !loading && (
            <div className="alert alert-caution">You can view this record but not {isNew ? 'add records' : 'change it'}.</div>
          )}
          {!loading &&
            groupFields(fields).map((B) => {
              const LInput = (F: FieldSpec) => (
                <FieldInput
                  key={F.name}
                  field={F}
                  value={values[F.name] ?? ''}
                  disabled={F.readOnly || readOnlyForm || busy}
                  listLanguage={catalog.listLanguage}
                  onChange={(V) => setValue(F.name, V)}
                />
              );
              // Art arda gelen evet / hayır alanları tek kartta, satırlar ince çizgiyle ayrılır.
              return B.kind === 'bools' ? (
                <div key={`grp-${B.fields[0].name}`} className="field-group">
                  {B.fields.map(LInput)}
                </div>
              ) : (
                LInput(B.field)
              );
            })}
          {!loading && supportsLanguageTexts(meta) && (
            <LanguageTexts
              formLanguages={formLanguages}
              hasHints={fields.some((F) => F.name === 'HintEN')}
              names={names}
              hints={hints}
              disabled={readOnlyForm || busy}
              onLanguages={setLanguages}
              onChange={changeText}
            />
          )}
        </div>

        {error && view !== 'history' && (
          <div className="alert alert-critical panel-alert" role="alert">
            {error}
          </div>
        )}
        <footer className="panel-foot">
          {canDelete && view !== 'history' && (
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
          {canSave && view !== 'history' && (
            <button type="submit" className="btn btn-accent" disabled={busy || loading || fields.length === 0}>
              <Glyph glyph={C_GLYPH_SAVE} />
              {busy ? 'Saving…' : 'Save'}
            </button>
          )}
        </footer>
      </form>
    </div>
  );
}

interface FieldInputProps {
  field: FieldSpec;
  value: string;
  disabled: boolean;
  listLanguage: string;
  onChange: (AValue: string) => void;
}

function FieldInput({ field, value, disabled, listLanguage, onChange }: FieldInputProps) {
  const LId = `fld-${field.name}`;
  let LControl: ReactNode;
  switch (field.kind) {
    case 'bool':
      return (
        <label className="check form-check">
          <input id={LId} type="checkbox" checked={value === '1'} disabled={disabled} onChange={(E) => onChange(E.target.checked ? '1' : '0')} />
          {field.label}
        </label>
      );
    case 'status':
      LControl = (
        <select id={LId} value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)}>
          <option value="1">Active</option>
          <option value="0">Passive</option>
        </select>
      );
      break;
    case 'lookup':
      LControl = field.lookup ? (
        <LookupSelect id={LId} lookup={field.lookup} value={value} disabled={disabled} listLanguage={listLanguage} onChange={onChange} />
      ) : null;
      break;
    case 'icon':
      LControl = <IconField id={LId} value={value} disabled={disabled} onChange={onChange} />;
      break;
    case 'textarea':
      LControl = <textarea id={LId} rows={4} value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)} />;
      break;
    default:
      LControl = (
        <input
          id={LId}
          type={field.kind === 'date' ? 'date' : field.kind === 'datetime' ? 'datetime-local' : 'text'}
          inputMode={field.kind === 'int' ? 'numeric' : field.kind === 'decimal' ? 'decimal' : undefined}
          value={value}
          disabled={disabled}
          required={field.required}
          onChange={(E) => onChange(E.target.value)}
        />
      );
  }
  return (
    <div className="field">
      <label htmlFor={LId}>
        {field.label}
        {field.required && <span className="req" aria-hidden> *</span>}
      </label>
      {LControl}
    </div>
  );
}

interface LookupSelectProps {
  id: string;
  lookup: ScreenLookup;
  value: string;
  disabled: boolean;
  listLanguage: string;
  onChange: (AValue: string) => void;
}

interface LookupOption {
  id: number;
  name: string;
}

/** Başka bir tanımın numarası: hedef tablonun aktif kayıtlarından seçilir (masaüstü lkp<Alan> / TEntityLookups). */
function LookupSelect({ id, lookup, value, disabled, listLanguage, onChange }: LookupSelectProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [options, setOptions] = useState<LookupOption[]>([]);
  const [failed, setFailed] = useState(false);
  const fromLabelSets = lookup.labelSets !== '';
  const target = fromLabelSets ? undefined : baseDef(catalog.screens, lookup.targetEntity, lookup.targetType);

  // Seçim listesi (labelSets): seçenekler bellekteki setlerden, gönderilen değer öğenin CaptionID'si.
  useEffect(() => {
    if (!fromLabelSets) return;
    let LActive = true;
    catalog
      .loadLabelSets()
      .then((ASets) => LActive && setOptions(labelSetItems(ASets, lookup.labelSets).map((I) => ({ id: I.captionId, name: I.name }))))
      .catch((E) => {
        log.warn('label sets failed', { error: String(E) });
        if (LActive) setFailed(true);
      });
    return () => {
      LActive = false;
    };
  }, [fromLabelSets, lookup.labelSets, catalog]);

  useEffect(() => {
    if (!target) return;
    const LAbort = new AbortController();
    const LBody: ListRequest = { Language: listLanguage };
    if (target.typeFilter && lookup.targetType > 0) LBody[target.typeFilter] = lookup.targetType;
    if (lookup.filterField) LBody[lookup.filterField] = lookup.filterValue;
    api
      .list(lookup.targetEntity, LBody, LAbort.signal)
      .then((AResult) =>
        setOptions(
          AResult.items
            .filter((R) => R.Status === undefined || Number(R.Status) === 1)
            .map((R) => ({ id: Number(R[target.keyField] ?? 0), name: String(R.NameUser || R.NameEN || R.Name || R.Code || '') })),
        ),
      )
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        log.warn('lookup failed', { entity: lookup.targetEntity, error: String(E) });
        setFailed(true);
      });
    return () => LAbort.abort();
  }, [api, lookup, target, listLanguage]);

  // Hedef tanımı yoksa ya da okunamazsa alan düz numara olarak kalır.
  if ((!target && !fromLabelSets) || failed) {
    return <input id={id} type="text" inputMode="numeric" value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)} />;
  }
  const LCurrent = Number(value || 0);
  const LKnown = LCurrent === 0 || options.some((O) => O.id === LCurrent);
  return (
    <select id={id} value={String(LCurrent)} disabled={disabled} onChange={(E) => onChange(E.target.value)}>
      <option value="0">(none)</option>
      {!LKnown && <option value={String(LCurrent)}>#{LCurrent}</option>}
      {options.map((O) => (
        <option key={O.id} value={String(O.id)}>
          {O.name}
        </option>
      ))}
    </select>
  );
}
