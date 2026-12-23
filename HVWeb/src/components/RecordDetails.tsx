import { useMemo, useState } from 'react';
import { useCatalog } from '../catalog/CatalogContext';
import { C_GLYPH_CLOSE, findLookup, type ScreenLookup } from '../lib/catalog';
import {
  C_DETAIL_LOOKUP_PREFIX,
  detailFields,
  splitCodes,
  type DetailConfig,
  type DetailField,
  type DetailSection,
  type DetailState,
} from '../lib/recordDetails';
import { uiText } from '../lib/uiTexts';
import { Glyph } from './NavPane';
import { lookupSource, OptionSelect, useLookupOptions, type LookupOption } from './LookupSelect';

interface RecordDetailsProps {
  config: DetailConfig;
  state: DetailState;
  disabled: boolean;
  onChange: (AKey: string, AValue: string) => void;
}

const C_NO_OPTIONS: LookupOption[] = [];

/** Operatör ve otel kartının Operational sekmesi (masaüstü TfrmJsonDetails): Details JSON'ındaki bilgiler, bölümler hâlinde. */
export function RecordDetails({ config, state, disabled, onChange }: RecordDetailsProps) {
  const catalog = useCatalog();
  const sources = useMemo(() => {
    const LByField = new Map<string, string>();
    const LUnique = new Map<string, ScreenLookup>();
    for (const F of detailFields(config)) {
      const LLookup = findLookup(catalog.screens, config.entity, 0, C_DETAIL_LOOKUP_PREFIX + F.key);
      if (LLookup) {
        const LSource = lookupSource(LLookup);
        LByField.set(F.key, LSource);
        // useLookupOptions sonucu alan adına göre verir; burada anahtar listenin kaynağıdır.
        LUnique.set(LSource, { ...LLookup, field: LSource });
      }
    }
    return { byField: LByField, lookups: [...LUnique.values()] };
  }, [catalog.screens, config]);
  const options = useLookupOptions(sources.lookups, catalog.listLanguage);

  function control(AField: DetailField, AId: string, ALabel?: string) {
    const LValue = state[AField.key] ?? '';
    // Liste tanımlı değilse ya da okunamadıysa undefined: numara alanı düz kutu olur, kod elle yazılır.
    const LOptions = options[sources.byField.get(AField.key) ?? ''];
    if (AField.kind === 'codes') {
      return <CodeList id={AId} value={LValue} options={LOptions ?? C_NO_OPTIONS} disabled={disabled} onChange={(V) => onChange(AField.key, V)} />;
    }
    if (AField.kind === 'lookup' && LOptions) {
      return <OptionSelect id={AId} value={LValue} options={LOptions} disabled={disabled} onChange={(V) => onChange(AField.key, V)} />;
    }
    if (AField.kind === 'text') {
      return <textarea id={AId} rows={3} maxLength={1000} value={LValue} disabled={disabled} aria-label={ALabel} onChange={(E) => onChange(AField.key, E.target.value)} />;
    }
    if (AField.kind === 'day') {
      return <input id={AId} type="text" maxLength={5} placeholder="01-04" value={LValue} disabled={disabled} onChange={(E) => onChange(AField.key, E.target.value)} />;
    }
    return (
      <input
        id={AId}
        type="text"
        aria-label={ALabel}
        inputMode={AField.kind === 'decimal' ? 'decimal' : 'numeric'}
        maxLength={9}
        value={LValue}
        disabled={disabled}
        onChange={(E) => onChange(AField.key, E.target.value)}
      />
    );
  }

  /** İptal kuralları gibi satırlı bölümler: her satırda ATitles sayısı kadar alan. */
  function fieldTable(ASection: DetailSection, ATitles: string[]) {
    const LTitles = ATitles.map((T) => uiText(catalog.uiTexts, T));
    const LRows = Array.from({ length: Math.ceil(ASection.fields.length / LTitles.length) }, (_, I) =>
      ASection.fields.slice(I * LTitles.length, (I + 1) * LTitles.length),
    );
    return (
      <table className="detail-table">
        <thead>
          <tr>
            {LTitles.map((T) => <th key={T} scope="col">{T}</th>)}
          </tr>
        </thead>
        <tbody>
          {LRows.map((R, I) => (
            <tr key={R[0].key}>
              {R.map((F, C) => <td key={F.key}>{control(F, `detail-${F.key}`, `${LTitles[C]} ${I + 1}`)}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    );
  }

  return config.sections.map((S) => (
    <section key={S.title} className="form-section">
      <h3 className="form-section-title">{uiText(catalog.uiTexts, S.title)}</h3>
      {S.table ? (
        fieldTable(S, S.table)
      ) : (
        <div className="form-grid">
          {S.fields.filter((F) => F.kind !== 'bool').map((F) => {
            // Tek alanlı bölümde (Notes) başlık bölümün adıdır.
            const LLabel = uiText(catalog.uiTexts, F.label);
            const LTitled = F.label === S.title;
            return (
              <div key={F.key} className={F.wide ? 'field field-wide' : 'field'}>
                {!LTitled && <label htmlFor={`detail-${F.key}`}>{LLabel}</label>}
                {control(F, `detail-${F.key}`, LTitled ? LLabel : undefined)}
              </div>
            );
          })}
        </div>
      )}
      {S.fields.some((F) => F.kind === 'bool') && (
        <div className="form-checks">
          {S.fields.filter((F) => F.kind === 'bool').map((F) => (
            <label key={F.key} className="check form-check">
              <input
                id={`detail-${F.key}`}
                type="checkbox"
                checked={state[F.key] === '1'}
                disabled={disabled}
                onChange={(E) => onChange(F.key, E.target.checked ? '1' : '0')}
              />
              {uiText(catalog.uiTexts, F.label)}
            </label>
          ))}
        </div>
      )}
    </section>
  ));
}

interface CodeListProps {
  id: string;
  value: string;
  options: LookupOption[];
  disabled: boolean;
  onChange: (AValue: string) => void;
}

/** Kod dizisi: kodlar etiket olarak durur; yazılan ya da listeden seçilen kod Enter, virgül veya kutudan çıkınca eklenir. */
function CodeList({ id, value, options, disabled, onChange }: CodeListProps) {
  const [text, setText] = useState('');
  const codes = splitCodes(value);

  function add(AText: string) {
    setText('');
    if (AText.trim() !== '') onChange(splitCodes(`${value},${AText}`).join(', '));
  }

  return (
    <div className="code-list">
      {codes.map((C) => (
        <span key={C} className="code-chip" translate="no" title={options.find((O) => O.code === C)?.name}>
          {C}
          <button type="button" aria-label={`Remove ${C}`} disabled={disabled} onClick={() => onChange(codes.filter((X) => X !== C).join(', '))}>
            <Glyph glyph={C_GLYPH_CLOSE} />
          </button>
        </span>
      ))}
      <input
        id={id}
        type="text"
        list={`${id}-codes`}
        value={text}
        disabled={disabled}
        onChange={(E) => {
          const LText = E.target.value;
          // Listeden seçimde inputType "insertReplacementText" (Chrome, Firefox) ya da boştur (Safari).
          const LType = (E.nativeEvent as InputEvent).inputType;
          if (/[,;]$/.test(LText) || ((!LType || LType === 'insertReplacementText') && options.some((O) => O.code === LText))) add(LText);
          else setText(LText);
        }}
        onKeyDown={(E) => {
          if (E.key === 'Enter' && text.trim() !== '') {
            E.preventDefault();
            add(text);
          } else if (E.key === 'Backspace' && text === '' && codes.length > 0) {
            onChange(codes.slice(0, -1).join(', '));
          }
        }}
        onBlur={() => add(text)}
      />
      <datalist id={`${id}-codes`}>
        {options.filter((O) => O.code !== '' && !codes.includes(O.code)).map((O) => (
          <option key={O.id} value={O.code}>
            {O.name}
          </option>
        ))}
      </datalist>
    </div>
  );
}
