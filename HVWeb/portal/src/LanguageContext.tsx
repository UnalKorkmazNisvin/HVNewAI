import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { BrandContext } from '../../src/components/Brand';
import { browserLanguage, C_TEXTS, type Language, type Texts } from './texts';

const C_KEY_LANGUAGE = 'hv.portal.language';

interface LanguageContextValue {
  language: Language;
  setLanguage(ALanguage: Language): void;
  T: Texts;
}

const LanguageContext = createContext<LanguageContextValue | null>(null);

function initialLanguage(): Language {
  const LSaved = localStorage.getItem(C_KEY_LANGUAGE);
  return LSaved === 'TR' || LSaved === 'EN' ? LSaved : browserLanguage(navigator.language);
}

export function LanguageProvider({ children }: { children: ReactNode }) {
  const [language, setLanguage] = useState<Language>(initialLanguage);
  const LBrandName = useContext(BrandContext)?.name ?? 'HappyVerse';

  useEffect(() => {
    document.documentElement.lang = language.toLowerCase();
    document.title = `${C_TEXTS[language].title} - ${LBrandName}`;
  }, [language, LBrandName]);

  const value = useMemo(
    () => ({
      language,
      setLanguage: (ALanguage: Language) => {
        localStorage.setItem(C_KEY_LANGUAGE, ALanguage);
        setLanguage(ALanguage);
      },
      T: C_TEXTS[language],
    }),
    [language],
  );
  return <LanguageContext.Provider value={value}>{children}</LanguageContext.Provider>;
}

export function useTexts(): LanguageContextValue {
  const LContext = useContext(LanguageContext);
  if (!LContext) throw new Error('useTexts must be used inside LanguageProvider.');
  return LContext;
}

/** TR / EN seçimi: giriş sayfasında ve üst şeritte. */
export function LanguageSwitch() {
  const { language, setLanguage, T } = useTexts();
  return (
    <div className="portal-languages" role="group" aria-label={T.language}>
      {(['TR', 'EN'] as const).map((L) => (
        <button key={L} type="button" className="btn btn-subtle" aria-pressed={language === L} onClick={() => setLanguage(L)}>
          {L}
        </button>
      ))}
    </div>
  );
}
