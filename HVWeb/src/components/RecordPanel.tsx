import { useEffect, useMemo, useRef, useState, type FormEvent, type ReactNode } from 'react';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { ApiError } from '../api/http';
import { entitiesApi, type EntityMetadata, type EntityRow } from '../api/entities';
import { can, C_GLYPH_CHEVRON_DOWN, C_GLYPH_CHEVRON_UP, C_GLYPH_CLOSE, C_GLYPH_DELETE, C_GLYPH_SAVE, findLookup, type ScreenDef, type ScreenFilterOption } from '../lib/catalog';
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
import { parseTexts, textsToJson, type ActiveLanguage } from '../lib/referenceData';
import { LanguageTexts } from './LanguageTexts';
import { RecordHistory } from './RecordHistory';
import { ContactDetails } from './ContactDetails';
import { RecordDetails } from './RecordDetails';
import { IconField } from './IconField';
import { LookupSelect } from './LookupSelect';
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
import {
  C_DETAILS_TOO_LONG,
  C_FIELD_DETAILS,
  detailConfigOf,
  detailJson,
  detailState,
  detailsTooLong,
  validateDetails,
  type DetailState,
} from '../lib/recordDetails';
import { useReportUnsaved } from './Unsaved';
import { Glyph } from './NavPane';
import { log } from '../lib/log';
import { uiText } from '../lib/uiTexts';
import { fieldOptions, sectionFields, type RecordLayout } from '../lib/recordLayouts';
import { DateInput, DateTimeInput } from './DateInput';

export type RecordView = 'form' | 'details' | 'contact' | 'history';

/** Kaydın listenin yanında açık kaldığı düzen (src/lib/recordLayouts.ts). Verilmezse sağdan açılan panel. */
export interface RecordDock {
  layout: RecordLayout;
  /** Kayıt az önce kaydedildi: altta kısa bilgi görünür. */
  saved: boolean;
  initialView: RecordView;
  onView: (AView: RecordView) => void;
  hasPrevious: boolean;
  hasNext: boolean;
  onStep: (ADelta: -1 | 1) => void;
  /** Kapat düğmesi ve Esc: kaydedilmemiş değişiklik varsa önce sorulur. */
  onLeave: () => void;
  onDirty: (ADirty: boolean) => void;
  onSaved: (ARecordId: number) => void;
  /** Kaydedilmemiş değişiklik varken başka kayda geçilmek istendi: soru gösterilir. */
  asking: boolean;
  onDiscard: () => void;
  onStay: () => void;
}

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
  dock?: RecordDock;
}

const C_HTTP_CONFLICT = 409;

/**
 * Genel kayıt formu (masaüstü TfrmEntityEdit karşılığı): sağdan açılan panel ya da (dock) listenin yanı.
 * Alanlar tablonun Crud parametrelerinden gelir (src/lib/recordForm.ts). Düğmeler yetkiye göre açılır;
 * son denetim sunucudadır, sunucunun hata metni olduğu gibi gösterilir.
 */
export function RecordPanel({ def, formId, title, recordId, defaults, onClose, onChanged, dock }: RecordPanelProps) {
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
  const [view, setView] = useState<RecordView>(() => (isNew && dock?.initialView === 'history' ? 'form' : (dock?.initialView ?? 'form')));
  const [contact, setContact] = useState<ContactState | null>(null);
  const [contactEdited, setContactEdited] = useState(false);
  const [details, setDetails] = useState<DetailState>({});
  const [detailsEdited, setDetailsEdited] = useState(false);
  // Dil detayları: kayıttaki metinler; textsEdited olmadıkça sunucuya gönderilmez.
  const [names, setNames] = useState<Map<string, string>>(new Map());
  const [hints, setHints] = useState<Map<string, string>>(new Map());
  const [textsEdited, setTextsEdited] = useState(false);
  const [languages, setLanguages] = useState<ActiveLanguage[]>([]);
  const bodyRef = useRef<HTMLDivElement | null>(null);

  // Şirket, işyeri, operatör ve otel kartlarında [Commons] JSON'ı ayrı sekmede düzenlenir (masaüstü TContactDetails).
  const hasContact = C_CONTACT_ENTITIES.has(def.entity.toLowerCase()) && saveParams(meta).some((P) => P.name === C_FIELD_COMMONS);

  // Operatör ve otel kartında [Details] JSON'ı ayrı sekmede düzenlenir (masaüstü TfrmJsonDetails).
  const detailConfig = detailConfigOf(def.entity);
  const hasDetails = detailConfig !== undefined && saveParams(meta).some((P) => P.name === C_FIELD_DETAILS);

  const labels = dock?.layout.labels;
  const hiddenFields = dock?.layout.hiddenFields;
  const fields = useMemo<FieldSpec[]>(
    () =>
      formFields(meta, {
        def,
        userLanguage,
        findLookup: (AField) => findLookup(catalog.screens, def.entity, def.typeValue, AField),
      })
        .filter((F) => !(hasContact && F.name === C_FIELD_COMMONS) && !hiddenFields?.includes(F.name))
        // İletişim detaylarından yazılan alanlar burada değiştirilmez.
        .map((F) => (hasContact && F.name in (C_CONTACT_MIRRORS[def.entity.toLowerCase()] ?? {}) ? { ...F, readOnly: true } : F))
        // Başlık kullanıcının dilinde (caption setinde İngilizce metniyle eşleşen label kaydı).
        .map((F) => ({ ...F, label: uiText(catalog.uiTexts, labels?.[F.name] ?? F.label) })),
    [meta, def, userLanguage, catalog.screens, catalog.uiTexts, hasContact, labels, hiddenFields],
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
        setDetails(detailConfig ? detailState(detailConfig, AItem?.[C_FIELD_DETAILS]) : {});
        setDetailsEdited(false);
      })
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        setError(E instanceof ApiError ? E.message : 'The record could not be loaded.');
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
  }, [api, def.entity, detailConfig, recordId, isNew, userLanguage]);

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
    // Listenin yanında kayıtlar arasında gezilirken odak listede / gezinme düğmesinde kalır.
    if (loading || (dock && !isNew)) return;
    bodyRef.current?.querySelector<HTMLElement>('input:not([disabled]), select:not([disabled]), textarea:not([disabled])')?.focus();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [loading, fields]);

  // Kaydedilmemiş değişiklik: form değerleri okunan kayıttan farklı, dil metni, iletişim detayı ya da operasyonel bilgi değişmiş.
  const dirty = useMemo(() => {
    if (loading || Object.keys(values).length === 0) return false;
    if (textsEdited || contactEdited || detailsEdited) return true;
    const LInitial = initialValues(fields, item, defaults);
    return fields.some((F) => F.name in values && values[F.name] !== LInitial[F.name]);
  }, [loading, values, textsEdited, contactEdited, detailsEdited, fields, item, defaults]);
  const reportDirty = dock?.onDirty;
  useEffect(() => reportDirty?.(dirty), [reportDirty, dirty]);
  useReportUnsaved(dirty);

  const leave = dock?.onLeave ?? onClose;

  useEffect(() => {
    const LHandler = (E: KeyboardEvent) => {
      if (E.key === 'Escape' && !busy) leave();
    };
    window.addEventListener('keydown', LHandler);
    return () => window.removeEventListener('keydown', LHandler);
  }, [busy, leave]);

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

  function changeView(AView: RecordView) {
    setView(AView);
    dock?.onView(AView);
  }

  async function handleSave(AEvent?: FormEvent) {
    AEvent?.preventDefault();
    if (!canSave || busy || loading) return;
    const LMessage = validate(fields, values);
    if (LMessage) {
      setError(LMessage);
      dock?.onStay();
      return;
    }
    const LDetailsMessage = detailConfig && hasDetails && detailsEdited ? validateDetails(detailConfig, details, (T) => uiText(catalog.uiTexts, T)) : '';
    if (LDetailsMessage) {
      setError(LDetailsMessage);
      changeView('details');
      dock?.onStay();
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
          changeView('contact');
          dock?.onStay();
          return;
        }
        LBody[C_FIELD_COMMONS] = LJson;
        for (const [LField, LText] of Object.entries(mirrorValues(def.entity, contact))) if (LField in LBody) LBody[LField] = LText;
      }
      if (detailConfig && hasDetails && detailsEdited) {
        const LJson = detailJson(detailConfig, item?.[C_FIELD_DETAILS], details);
        if (detailsTooLong(LJson)) {
          setError(C_DETAILS_TOO_LONG);
          changeView('details');
          dock?.onStay();
          return;
        }
        LBody[C_FIELD_DETAILS] = LJson;
      }
      const LId = await api.save(def.entity, isNew ? 0 : recordId, LBody);
      log.info('record saved', { entity: def.entity, id: LId, isNew });
      onChanged();
      if (dock) dock.onSaved(LId > 0 ? LId : recordId);
      else onClose();
    } catch (E) {
      dock?.onStay();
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

  const LCode = dock && !isNew ? String(item?.[dock.layout.codeField] ?? '') : '';

  const LForm = (
      <form className={`record-panel${dock ? ' docked' : hasContact ? ' wide' : ''}`} onSubmit={handleSave} aria-label={title} noValidate>
        <header className="panel-head">
          <div>
            {!dock && <div className="small muted">{title}</div>}
            <h2 className="panel-title">{isNew ? 'New record' : String(item?.NameUser || item?.NameEN || item?.Code || `#${recordId}`)}</h2>
            {dock && !isNew && <div className="small muted" translate="no">{[LCode, `#${recordId}`].filter(Boolean).join(' · ')}</div>}
          </div>
          {dock && <span className="spacer" />}
          {dock && (
            <button type="button" className="icon-btn" onClick={() => dock.onStep(-1)} disabled={busy || !dock.hasPrevious} aria-label="Previous" title="Previous">
              <Glyph glyph={C_GLYPH_CHEVRON_UP} />
            </button>
          )}
          {dock && (
            <button type="button" className="icon-btn" onClick={() => dock.onStep(1)} disabled={busy || !dock.hasNext} aria-label="Next" title="Next">
              <Glyph glyph={C_GLYPH_CHEVRON_DOWN} />
            </button>
          )}
          <button type="button" className="icon-btn" onClick={leave} disabled={busy} aria-label="Close" title="Close (Esc)">
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </header>

        {(!isNew || hasContact || hasDetails) && (
          <div className="panel-tabs" role="tablist">
            <button type="button" role="tab" aria-selected={view === 'form'} className={`panel-tab${view === 'form' ? ' active' : ''}`} onClick={() => changeView('form')}>
              Details
            </button>
            {hasDetails && (
              <button type="button" role="tab" aria-selected={view === 'details'} className={`panel-tab${view === 'details' ? ' active' : ''}`} onClick={() => changeView('details')}>
                Operational
              </button>
            )}
            {hasContact && (
              <button type="button" role="tab" aria-selected={view === 'contact'} className={`panel-tab${view === 'contact' ? ' active' : ''}`} onClick={() => changeView('contact')}>
                Contact details
              </button>
            )}
            {!isNew && (
              <button type="button" role="tab" aria-selected={view === 'history'} className={`panel-tab${view === 'history' ? ' active' : ''}`} onClick={() => changeView('history')}>
                History
              </button>
            )}
          </div>
        )}

        {view === 'details' && detailConfig && hasDetails && (
          <div className="panel-body">
            {loading && <p className="muted">Loading…</p>}
            {!loading && (
              <RecordDetails
                config={detailConfig}
                state={details}
                disabled={readOnlyForm || busy}
                onChange={(AKey, AValue) => {
                  setDetails((S) => ({ ...S, [AKey]: AValue }));
                  setDetailsEdited(true);
                }}
              />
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
            dock &&
            sectionFields(dock.layout, fields).map((S) => {
              const LInput = (F: FieldSpec) => (
                <FieldInput
                  key={F.name}
                  field={F}
                  wide={dock.layout.wideFields.includes(F.name) || F.kind === 'textarea'}
                  options={fieldOptions(dock.layout, def, F.name)}
                  value={values[F.name] ?? ''}
                  disabled={F.readOnly || readOnlyForm || busy}
                  listLanguage={catalog.listLanguage}
                  onChange={(V) => setValue(F.name, V)}
                />
              );
              const LChecks = S.fields.filter((F) => F.kind === 'bool');
              const LInputs = S.fields.filter((F) => F.kind !== 'bool');
              return (
                <section key={S.title} className="form-section">
                  <h3 className="form-section-title">{S.title}</h3>
                  {LInputs.length > 0 && <div className="form-grid">{LInputs.map(LInput)}</div>}
                  {LChecks.length > 0 && <div className="form-checks">{LChecks.map(LInput)}</div>}
                </section>
              );
            })}
          {!loading &&
            !dock &&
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
        {dock?.asking && (
          <div className="alert alert-caution panel-alert panel-ask" role="alertdialog" aria-label="Do you want to save changes?">
            <span>Do you want to save changes?</span>
            <span className="spacer" />
            <button type="button" className="btn btn-accent" onClick={() => void handleSave()} disabled={busy} autoFocus>
              Yes
            </button>
            <button type="button" className="btn" onClick={dock.onDiscard} disabled={busy}>
              No
            </button>
            <button type="button" className="btn btn-subtle" onClick={dock.onStay} disabled={busy}>
              Cancel
            </button>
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
          {dock?.saved && !dirty && !busy && (
            <span className="small muted" role="status">
              Saved.
            </span>
          )}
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
  );
  if (dock) return LForm;
  return (
    <div className="panel-layer">
      <button type="button" className="panel-scrim" aria-label="Close" onClick={() => !busy && onClose()} />
      {LForm}
    </div>
  );
}

interface FieldInputProps {
  field: FieldSpec;
  /** Bölüm düzeninde iki sütun kaplar. */
  wide?: boolean;
  /** Verilirse alan sabit seçeneklerden seçilir. */
  options?: ScreenFilterOption[];
  value: string;
  disabled: boolean;
  listLanguage: string;
  onChange: (AValue: string) => void;
}

function FieldInput({ field, wide = false, options, value, disabled, listLanguage, onChange }: FieldInputProps) {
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
    case 'date':
      LControl = <DateInput id={LId} value={value} disabled={disabled} required={field.required} onChange={onChange} />;
      break;
    case 'datetime':
      LControl = <DateTimeInput id={LId} value={value} disabled={disabled} required={field.required} onChange={onChange} />;
      break;
    default:
      LControl = (
        <input
          id={LId}
          type="text"
          inputMode={field.kind === 'int' ? 'numeric' : field.kind === 'decimal' ? 'decimal' : undefined}
          value={value}
          disabled={disabled}
          required={field.required}
          onChange={(E) => onChange(E.target.value)}
        />
      );
  }
  if (options) {
    // Seçeneklerde olmayan değer kaybolmasın diye numarasıyla gösterilir.
    const LKnown = options.some((O) => String(O.value) === value);
    LControl = (
      <select id={LId} value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)}>
        {!LKnown && <option value={value}>{value && `#${value}`}</option>}
        {options.map((O) => (
          <option key={O.value} value={String(O.value)}>
            {O.text}
          </option>
        ))}
      </select>
    );
  }
  return (
    <div className={wide ? 'field field-wide' : 'field'}>
      <label htmlFor={LId}>
        {field.label}
        {field.required && <span className="req" aria-hidden> *</span>}
      </label>
      {LControl}
    </div>
  );
}
