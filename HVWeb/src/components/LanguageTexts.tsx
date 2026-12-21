import { useEffect, useState } from 'react';
import { useCatalog } from '../catalog/CatalogContext';
import type { ActiveLanguage } from '../lib/referenceData';

interface LanguageTextsProps {
  /** Formda kendi alanı olan diller (EN, TR, kullanıcının dili): burada tekrar gösterilmez. */
  formLanguages: string[];
  hasHints: boolean;
  names: Map<string, string>;
  hints: Map<string, string>;
  disabled: boolean;
  onLanguages: (ALanguages: ActiveLanguage[]) => void;
  onChange: (ACode: string, AKind: 'name' | 'hint', AText: string) => void;
}

/**
 * Dil detayları (masaüstü fLanguageTexts): sistemde izinli diğer dillerdeki ad ve açıklama. Açılınca diller okunur.
 * Bir metin değiştiyse kayıtta bütün dillerin metinleri gider (NamesJson / HintsJson); boş metin o dili siler.
 */
export function LanguageTexts({ formLanguages, hasHints, names, hints, disabled, onLanguages, onChange }: LanguageTextsProps) {
  const catalog = useCatalog();
  const [open, setOpen] = useState(false);
  const [languages, setLanguages] = useState<ActiveLanguage[] | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    if (!open || languages) return;
    let LActive = true;
    catalog
      .loadLanguages()
      .then((L) => {
        if (!LActive) return;
        setLanguages(L);
        onLanguages(L);
      })
      .catch(() => LActive && setError('The language list could not be loaded.'));
    return () => {
      LActive = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, languages, catalog.loadLanguages]);

  const LOthers = (languages ?? []).filter((L) => !formLanguages.includes(L.code));

  return (
    <section className="lang-texts">
      <button type="button" className="btn btn-subtle lang-toggle" aria-expanded={open} onClick={() => setOpen((O) => !O)}>
        {open ? '▾' : '▸'} Other languages
      </button>
      {open && (
        <div className="lang-rows">
          {error && <div className="alert alert-critical">{error}</div>}
          {!languages && !error && <p className="muted small">Loading languages…</p>}
          {languages && LOthers.length === 0 && <p className="muted small">No other languages are enabled.</p>}
          {LOthers.map((L) => (
            <div key={L.code} className="lang-row">
              <div className="lang-code" title={L.name}>
                {L.code}
                <span className="small muted">{L.name}</span>
              </div>
              <input
                aria-label={`Name (${L.code})`}
                placeholder="Name"
                value={names.get(L.code) ?? ''}
                disabled={disabled}
                onChange={(E) => onChange(L.code, 'name', E.target.value)}
              />
              {hasHints && (
                <input
                  aria-label={`Hint (${L.code})`}
                  placeholder="Hint"
                  value={hints.get(L.code) ?? ''}
                  disabled={disabled}
                  onChange={(E) => onChange(L.code, 'hint', E.target.value)}
                />
              )}
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
