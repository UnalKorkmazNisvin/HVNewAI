import { useMemo, useState } from 'react';
import { useCatalog } from '../catalog/CatalogContext';
import { C_GLYPH_CLOSE, findLookup, type ScreenLookup } from '../lib/catalog';
import {
  C_DETAIL_ENTITY,
  C_DETAIL_LOOKUP_PREFIX,
  C_DETAIL_SECTIONS,
  splitCodes,
  type DetailField,
  type DetailState,
} from '../lib/operatorDetails';
import { uiText } from '../lib/uiTexts';
import { Glyph } from './NavPane';
import { OptionSelect, useLookupOptions, type LookupOption } from './LookupSelect';

interface OperatorDetailsProps {
  state: DetailState;
  disabled: boolean;
  onChange: (AKey: string, AValue: string) => void;
}

const C_NO_OPTIONS: LookupOption[] = [];

/** Aynı kaynaktan okunan alanlar (ör. üç otel alanı) listeyi bir kez okur. */
const sourceOf = (L: ScreenLookup) => [L.targetEntity, L.targetType, L.filterField, L.filterValue, L.labelSets].join('|');

/** Operatör kartının Operational sekmesi (masaüstü TfrmOperatorDetails): Details JSON'ındaki bilgiler, bölümler hâlinde. */
export function OperatorDetails({ state, disabled, onChange }: OperatorDetailsProps) {
  const catalog = useCatalog();
  const sources = useMemo(() => {
    const LByField = new Map<string, string>();
    const LUnique = new Map<string, ScreenLookup>();
    for (const F of C_DETAIL_SECTIONS.flatMap((S) => S.fields)) {
      const LLookup = findLookup(catalog.screens, C_DETAIL_ENTITY, 0, C_DETAIL_LOOKUP_PREFIX + F.key);
      if (LLookup) {
        const LSource = sourceOf(LLookup);
        LByField.set(F.key, LSource);
        // useLookupOptions sonucu alan adına göre verir; burada anahtar listenin kaynağıdır.
        LUnique.set(LSource, { ...LLookup, field: LSource });
      }
    }
    return { byField: LByField, lookups: [...LUnique.values()] };
  }, [catalog.screens]);
  const options = useLookupOptions(sources.lookups, catalog.listLanguage);

  function control(AField: DetailField, AId: string) {
    const LValue = state[AField.key] ?? '';
    // Liste tanımlı değilse ya da okunamadıysa undefined: numara alanı düz kutu olur, kod elle yazılır.
    const LOptions = options[sources.byField.get(AField.key) ?? ''];
    if (AField.kind === 'codes') {
      return <CodeList id={AId} value={LValue} options={LOptions ?? C_NO_OPTIONS} disabled={disabled} onChange={(V) => onChange(AField.key, V)} />;
    }
    if (AField.kind === 'lookup' && LOptions) {
      return <OptionSelect id={AId} value={LValue} options={LOptions} disabled={disabled} onChange={(V) => onChange(AField.key, V)} />;
    }
    return (
      <input
        id={AId}
        type="text"
        inputMode={AField.kind === 'decimal' ? 'decimal' : 'numeric'}
        maxLength={9}
        value={LValue}
        disabled={disabled}
        onChange={(E) => onChange(AField.key, E.target.value)}
      />
    );
  }

  return C_DETAIL_SECTIONS.map((S) => (
    <section key={S.title} className="form-section">
      <h3 className="form-section-title">{uiText(catalog.uiTexts, S.title)}</h3>
      <div className="form-grid">
        {S.fields.filter((F) => F.kind !== 'bool').map((F) => (
          <div key={F.key} className={F.wide ? 'field field-wide' : 'field'}>
            <label htmlFor={`detail-${F.key}`}>{uiText(catalog.uiTexts, F.label)}</label>
            {control(F, `detail-${F.key}`)}
          </div>
        ))}
      </div>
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
