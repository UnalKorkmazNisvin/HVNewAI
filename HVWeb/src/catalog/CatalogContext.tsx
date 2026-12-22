import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react';
import { useAuth } from '../auth/AuthContext';
import { ApiError } from '../api/http';
import { entitiesApi } from '../api/entities';
import {
  C_SYSTEM_PRODUCT_TRAVEL,
  C_SYSTEM_TYPE_FORMS,
  C_SYSTEM_TYPE_MODULES,
  C_SYSTEM_TYPE_REPORTS,
  parseGrants,
  parseScreenDefs,
  parseSystemRows,
  type Grants,
  type ScreenDefs,
  type SystemRow,
} from '../lib/catalog';
import { log } from '../lib/log';
import { parseUiTexts, type UiTexts } from '../lib/uiTexts';
import { startUiTextTranslation } from '../lib/uiTextDom';
import {
  C_TYPE_LANGUAGES,
  parseActiveLanguages,
  parseLabelSets,
  type ActiveLanguage,
  type LabelSets,
} from '../lib/referenceData';

interface CatalogValue {
  status: 'loading' | 'ready' | 'error';
  error: string;
  rows: SystemRow[];
  grants: Grants;
  screens: ScreenDefs | null;
  /** İkinci ad sütununun dili: kullanıcının dili; kullanıcı İngilizce kullanıyorsa Türkçe (masaüstü ListLanguage). */
  listLanguage: string;
  reload(): void;
  /** Seçim listeleri; ilk çağrıda okunur, oturum (ve dil) boyunca saklanır. */
  loadLabelSets(): Promise<LabelSets>;
  /** Sistemde izinli diller (dil detayları); ilk çağrıda okunur. */
  loadLanguages(): Promise<ActiveLanguage[]>;
  /** Arayüz metinlerinin kullanıcı dilindeki karşılıkları (caption seti); İngilizce kullanıcıda boş. */
  uiTexts: UiTexts;
}

const CatalogContext = createContext<CatalogValue | null>(null);

const C_SYSTEM_ENTITY = 'system';
const C_LIST_SECOND_LANGUAGE = 'TR';
const C_LABEL_SETS_ENTITY = 'labelsets';
const C_GEOGRAPHICS_ENTITY = 'geographics';
const C_LANGUAGE_ENGLISH = 'EN';

/**
 * Oturum açılınca menü verisini bir kez yükler (masaüstü TfrmMain.LoadCatalog):
 * modül / form / rapor kayıtları, kullanıcının yetkileri ve ekran tanımları.
 * Ekran tanımları alınamazsa menü yine kurulur; formlar "henüz hazır değil" bilgisiyle açılır.
 */
export function CatalogProvider({ children }: { children: ReactNode }) {
  const { authorizedRequest, user } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const language = user?.languageCode || 'EN';
  const listLanguage = language.toUpperCase() === 'EN' ? C_LIST_SECOND_LANGUAGE : language;

  const [status, setStatus] = useState<CatalogValue['status']>('loading');
  const [error, setError] = useState('');
  const [rows, setRows] = useState<SystemRow[]>([]);
  const [grants, setGrants] = useState<Grants>(new Map());
  const [screens, setScreens] = useState<ScreenDefs | null>(null);
  const [uiTexts, setUiTexts] = useState<UiTexts>(new Map());
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    const LAbort = new AbortController();
    const LSignal = LAbort.signal;
    setStatus('loading');
    setError('');
    const LTypes = [C_SYSTEM_TYPE_MODULES, C_SYSTEM_TYPE_FORMS, C_SYSTEM_TYPE_REPORTS];
    Promise.all([
      Promise.all(
        LTypes.map((T) =>
          api.list(C_SYSTEM_ENTITY, { Language: language, Type: T, Product: C_SYSTEM_PRODUCT_TRAVEL }, LSignal),
        ),
      ),
      authorizedRequest<unknown>('grants', { signal: LSignal }),
      authorizedRequest<unknown>('v1/meta/screens', { signal: LSignal }).catch((E) => {
        if (LSignal.aborted) throw E;
        log.warn('screen definitions failed', { error: String(E) });
        return null;
      }),
      // Caption seti alınamazsa metinler İngilizce kalır; menü yine kurulur.
      language.toUpperCase() === C_LANGUAGE_ENGLISH
        ? Promise.resolve(null)
        : authorizedRequest<unknown>('captions', { query: { Language: language, Version: '' }, signal: LSignal }).catch((E) => {
            if (LSignal.aborted) throw E;
            log.warn('captions failed', { language, error: String(E) });
            return null;
          }),
    ])
      .then(([ALists, AGrants, AScreens, ACaptions]) => {
        setRows(ALists.flatMap((L) => parseSystemRows(L.items)));
        setGrants(parseGrants(AGrants));
        setScreens(AScreens ? parseScreenDefs(AScreens) : null);
        setUiTexts(parseUiTexts(ACaptions));
        setStatus('ready');
      })
      .catch((E) => {
        if (LSignal.aborted) return;
        log.warn('catalog load failed', { error: String(E) });
        setError(E instanceof ApiError ? E.message : 'The menu could not be loaded.');
        setStatus('error');
      });
    return () => LAbort.abort();
  }, [api, authorizedRequest, language, reloadKey]);

  // Butonlar, sekmeler, başlıklar ve mesajlar kullanıcının dilinde (sayfa metinleri caption sözlüğüyle çevrilir).
  useEffect(() => startUiTextTranslation(document.body, uiTexts), [uiTexts]);

  const reload = useCallback(() => setReloadKey((K) => K + 1), []);

  // Başvuru verileri: bir kez istenir, istek sürerken gelen çağrılar aynı sözü paylaşır. Hata olursa
  // saklanmaz; sonraki çağrı yeniden dener. Dil değişince sıfırlanır.
  const labelSetsRef = useRef<Promise<LabelSets> | null>(null);
  const languagesRef = useRef<Promise<ActiveLanguage[]> | null>(null);
  useEffect(() => {
    labelSetsRef.current = null;
    languagesRef.current = null;
  }, [language, reloadKey]);

  const loadLabelSets = useCallback(() => {
    if (!labelSetsRef.current) {
      labelSetsRef.current = api.list(C_LABEL_SETS_ENTITY, { Language: language }).then((R) => parseLabelSets(R.items));
      labelSetsRef.current.catch(() => {
        labelSetsRef.current = null;
      });
    }
    return labelSetsRef.current;
  }, [api, language]);

  const loadLanguages = useCallback(() => {
    if (!languagesRef.current) {
      languagesRef.current = api
        .list(C_GEOGRAPHICS_ENTITY, { GeographicType: C_TYPE_LANGUAGES, Language: language })
        .then((R) => parseActiveLanguages(R.items));
      languagesRef.current.catch(() => {
        languagesRef.current = null;
      });
    }
    return languagesRef.current;
  }, [api, language]);

  const value = useMemo(
    () => ({ status, error, rows, grants, screens, listLanguage, reload, loadLabelSets, loadLanguages, uiTexts }),
    [status, error, rows, grants, screens, listLanguage, reload, loadLabelSets, loadLanguages, uiTexts],
  );
  return <CatalogContext.Provider value={value}>{children}</CatalogContext.Provider>;
}

export function useCatalog(): CatalogValue {
  const LValue = useContext(CatalogContext);
  if (!LValue) throw new Error('useCatalog must be used inside CatalogProvider');
  return LValue;
}
