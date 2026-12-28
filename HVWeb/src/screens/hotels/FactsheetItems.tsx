import { Fragment, useEffect, useMemo, useState } from 'react';
import type { EntityRow } from '../../api/entities';
import { useCatalog } from '../../catalog/CatalogContext';
import { Glyph } from '../../components/NavPane';
import { C_GLYPH_ADD, C_GLYPH_DELETE, C_GLYPH_SAVE } from '../../lib/catalog';
import { uiText } from '../../lib/uiTexts';
import { C_ENTITY_ITEMS, C_FEE_TEXTS, C_ITEM_FIELDS, C_RESERVATION_TEXTS, C_SECTIONS, featuresOf, invalidFields, invalidMessage, itemSummary, toBody, toForm, type Choice, type FormValues } from './factsheets';
import { FormField } from './FormField';
import { useFactsheetRows, type FactsheetTabProps } from './useFactsheetRows';

const C_KEY = 'FactsheetItemID';

interface FactsheetItemsProps extends FactsheetTabProps {
  features: Choice[];
  onDirty: (ADirty: boolean) => void;
}

/**
 * Olanaklar: bölümlere ayrılmış liste ve seçilen satırın formu. Yeni satır kaydedilince form aynı bölümle boşalır;
 * belge arka arkaya girilir. Standart özellik seçilmezse belgedeki ad yeterlidir (eşleşmemiş satır).
 */
export function FactsheetItems({ factsheetId, features, listLanguage, canCreate, canUpdate, canDelete, onDirty, onSaved }: FactsheetItemsProps) {
  const catalog = useCatalog();
  const { rows, loading, busy, error, setError, save, remove } = useFactsheetRows(C_ENTITY_ITEMS, C_KEY, factsheetId, listLanguage, onSaved);
  const [section, setSection] = useState(0);
  const [form, setForm] = useState<FormValues | null>(null);
  const [editing, setEditing] = useState<EntityRow | null>(null);
  const [dirty, setDirty] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const invalid = form ? invalidFields(form, C_ITEM_FIELDS) : [];
  const enabled = !busy && (editing ? canUpdate : canCreate);
  const groups = useMemo(() => C_SECTIONS.map((S) => ({ ...S, rows: rows.filter((R) => Number(R.Section) === S.id) })).filter((S) => section === 0 || S.id === section), [rows, section]);

  useEffect(() => onDirty(dirty), [dirty, onDirty]);

  function open(ARow: EntityRow | null, ASection = section || 1) {
    setEditing(ARow);
    setForm(toForm(ARow ?? { Section: ASection }, C_ITEM_FIELDS));
    setDirty(false);
    setConfirmDelete(false);
    setError('');
  }

  function close() {
    setForm(null);
    setEditing(null);
    setDirty(false);
    setConfirmDelete(false);
  }

  function change(AField: string, AValue: string) {
    setForm((F) => (F ? { ...F, [AField]: AValue } : F));
    setDirty(true);
  }

  async function submit() {
    if (!form) return;
    if (form.FeatureID === '0' && form.ItemName.trim() === '') return setError('Select a standard feature or enter the name in the document.');
    if (invalid.length > 0) return setError(invalidMessage(form, invalid, C_ITEM_FIELDS));
    if (await save(editing, toBody(form, C_ITEM_FIELDS))) {
      if (editing) close();
      else open(null, Number(form.Section));
    }
  }

  async function removeItem() {
    if (!confirmDelete) return setConfirmDelete(true);
    if (editing && (await remove(editing))) close();
  }

  const field = (AField: string, ALabel: string, AProps: { numeric?: boolean; type?: 'time' | 'date'; className?: string; maxLength?: number } = {}) =>
    form && <FormField label={ALabel} value={form[AField]} disabled={!enabled} invalid={invalid.includes(AField)} onChange={(V) => change(AField, V)} {...AProps} />;
  const LFeatures = form ? featuresOf(features, Number(form.Section)) : { own: [], other: [] };
  const LUnknown = form && form.FeatureID !== '0' && !features.some((F) => String(F.id) === form.FeatureID);

  return (
    <>
      <div className="cascade-head">
        <label className="inline-field">
          <span>Section</span>
          <select value={section} onChange={(E) => setSection(Number(E.target.value))}>
            <option value={0}>All</option>
            {C_SECTIONS.map((S) => (
              <option key={S.id} value={S.id}>{S.text}</option>
            ))}
          </select>
        </label>
        <span className="muted small nowrap">{loading ? 'Loading…' : rows.length}</span>
        <span className="spacer" />
        {canCreate && (
          <button type="button" className="btn" onClick={() => open(null)} disabled={busy || dirty}>
            <Glyph glyph={C_GLYPH_ADD} />
            New
          </button>
        )}
      </div>
      {error && <div className="alert alert-critical" role="alert">{error}</div>}
      {form && (
        <form className="factsheets-form" aria-label="Feature" onSubmit={(E) => { E.preventDefault(); void submit(); }}>
          <div className="form-grid">
            <FormField label="Section" value={form.Section} disabled={!enabled} onChange={(V) => change('Section', V)}>
              {C_SECTIONS.map((S) => (
                <option key={S.id} value={S.id}>{S.text}</option>
              ))}
            </FormField>
            <FormField label="Standard Feature" value={form.FeatureID} disabled={!enabled} onChange={(V) => change('FeatureID', V)}>
              <option value="0">–</option>
              {LUnknown && <option value={form.FeatureID}>{String(editing?.FeatureText || `#${form.FeatureID}`)}</option>}
              {LFeatures.own.map((F) => (
                <option key={F.id} value={F.id} translate="no">{F.name}</option>
              ))}
              <optgroup label="────">
                {LFeatures.other.map((F) => (
                  <option key={F.id} value={F.id} translate="no">{F.name}</option>
                ))}
              </optgroup>
            </FormField>
            {field('ItemName', 'Name in Document', { className: 'field-wide', maxLength: 200 })}
            <FormField label="Fee" value={form.FeeType} disabled={!enabled} onChange={(V) => change('FeeType', V)}>
              {C_FEE_TEXTS.map((T, I) => (
                <option key={T} value={I}>{T}</option>
              ))}
            </FormField>
            <FormField label="Reservation" value={form.Reservation} disabled={!enabled} onChange={(V) => change('Reservation', V)}>
              {C_RESERVATION_TEXTS.map((T, I) => (
                <option key={T} value={I}>{T}</option>
              ))}
            </FormField>
            {field('TimeFrom', 'Time From', { type: 'time' })}
            {field('TimeTo', 'Time To', { type: 'time' })}
            {field('DateFrom', 'Date From', { type: 'date' })}
            {field('DateTo', 'Date To', { type: 'date' })}
            {field('Quantity', 'Quantity', { numeric: true })}
            {field('Capacity', 'Capacity', { numeric: true })}
            {field('AgeFrom', 'Age From', { numeric: true })}
            {field('AgeTo', 'Age To', { numeric: true })}
            {field('Area', 'Area (m²)', { numeric: true })}
            {field('DepthFrom', 'Min. Depth (m)', { numeric: true })}
            {field('DepthTo', 'Max. Depth (m)', { numeric: true })}
            {field('PageNo', 'Page', { numeric: true })}
            {field('Order', 'Order', { numeric: true })}
            {field('Condition', 'Condition', { className: 'field-wide', maxLength: 500 })}
            {field('Quote', 'Quote from Document', { className: 'factsheets-notes', maxLength: 1000 })}
          </div>
          <div className="factsheets-actions">
            <span className="spacer" />
            {editing && canDelete && (
              <button type="button" className={`btn${confirmDelete ? ' btn-critical' : ''}`} onClick={() => void removeItem()} disabled={busy}>
                <Glyph glyph={C_GLYPH_DELETE} />
                {confirmDelete ? 'Confirm delete' : 'Delete'}
              </button>
            )}
            <button type="button" className="btn btn-subtle" onClick={close} disabled={busy}>{dirty ? 'Cancel' : 'Close'}</button>
            {(editing ? canUpdate : canCreate) && (
              <button type="submit" className="btn btn-accent" disabled={busy || !dirty}>
                <Glyph glyph={C_GLYPH_SAVE} />
                Save
              </button>
            )}
          </div>
        </form>
      )}
      <div className="table-wrap">
        <table className="grid cascade-grid">
          <thead>
            <tr>
              <th>Standard Feature</th>
              <th>Name in Document</th>
              <th>Fee</th>
              <th>Reservation</th>
              <th>Details</th>
              <th className="num">Page</th>
            </tr>
          </thead>
          <tbody>
            {!loading && rows.length === 0 && (
              <tr>
                <td className="empty" colSpan={6}>No records.</td>
              </tr>
            )}
            {groups.filter((S) => S.rows.length > 0).map((S) => (
              <Fragment key={S.id}>
                <tr className="factsheets-group">
                  <td colSpan={6}>{uiText(catalog.uiTexts, S.text)}</td>
                </tr>
                {S.rows.map((R) => (
                  <tr key={String(R[C_KEY])} tabIndex={0} className={`row-link${editing?.[C_KEY] === R[C_KEY] ? ' selected' : ''}`}
                    onClick={() => !dirty && open(R)} onKeyDown={(E) => E.key === 'Enter' && !dirty && open(R)}>
                    <td>{String(R.FeatureText ?? '')}</td>
                    <td>{String(R.ItemName ?? '')}</td>
                    <td>{Number(R.FeeType) > 0 ? uiText(catalog.uiTexts, C_FEE_TEXTS[Number(R.FeeType)] ?? '') : ''}</td>
                    <td>{Number(R.Reservation) > 0 ? uiText(catalog.uiTexts, C_RESERVATION_TEXTS[Number(R.Reservation)] ?? '') : ''}</td>
                    <td>{itemSummary(R)}</td>
                    <td className="num">{String(R.PageNo ?? '')}</td>
                  </tr>
                ))}
              </Fragment>
            ))}
          </tbody>
        </table>
      </div>
    </>
  );
}
