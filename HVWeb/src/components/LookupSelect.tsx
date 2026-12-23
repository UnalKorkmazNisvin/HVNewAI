import { useEffect, useMemo, useState } from 'react';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { entitiesApi, type ListRequest } from '../api/entities';
import { baseDef, type ScreenLookup } from '../lib/catalog';
import { labelSetItems } from '../lib/referenceData';
import { log } from '../lib/log';

export interface LookupOption {
  id: number;
  name: string;
  /** Kaydın kodu (adı Code ile biten ilk sütun); yoksa boş. */
  code: string;
}

export type LookupOptions = Readonly<Record<string, LookupOption[]>>;

/**
 * Birden çok seçim listesinin seçenekleri, alan adına göre (liste süzgeçleri ve numaradan ad bulma).
 * Okunamayan liste boş kalır. ALookups çağıran bileşende sabit tutulmalıdır (useMemo).
 */
export function useLookupOptions(ALookups: ScreenLookup[], AListLanguage: string): LookupOptions {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [options, setOptions] = useState<LookupOptions>({});

  useEffect(() => {
    const LAbort = new AbortController();
    for (const LLookup of ALookups) {
      loadLookup(LLookup, api, catalog, AListLanguage)
        .then((O) => !LAbort.signal.aborted && setOptions((S) => ({ ...S, [LLookup.field]: O })))
        .catch((E) => {
          if (!LAbort.signal.aborted) log.warn('lookup failed', { field: LLookup.field, error: String(E) });
        });
    }
    return () => LAbort.abort();
  }, [ALookups, api, catalog, AListLanguage]);

  return options;
}

/** Okunan listeler kısa süre saklanır: kayıttan kayda geçerken (3.000 otellik listeler dahil) baştan okunmaz. */
const C_CACHE_MS = 60_000;
const C_LOOKUP_CACHE = new WeakMap<object, Map<string, { at: number; options: Promise<LookupOption[]> }>>();

/** Seçimin kaynağı: aynı kaynaktan okunan alanlar listeyi paylaşır. */
export const lookupSource = (L: ScreenLookup) => [L.targetEntity, L.targetType, L.filterField, L.filterValue, L.labelSets].join('|');

/** Aynı kaynağın sürmekte olan ya da son bir dakikada okunan listesi; hatalı okuma saklanmaz. */
function loadLookup(
  ALookup: ScreenLookup,
  AApi: ReturnType<typeof entitiesApi>,
  ACatalog: ReturnType<typeof useCatalog>,
  AListLanguage: string,
): Promise<LookupOption[]> {
  // Ekran tanımları oturumla birlikte yenilenir; saklanan listeler de onunla düşer.
  const LOwner = ACatalog.screens ?? ACatalog;
  const LLists = C_LOOKUP_CACHE.get(LOwner) ?? new Map<string, { at: number; options: Promise<LookupOption[]> }>();
  C_LOOKUP_CACHE.set(LOwner, LLists);
  const LKey = `${lookupSource(ALookup)}|${AListLanguage}`;
  const LFound = LLists.get(LKey);
  if (LFound && Date.now() - LFound.at < C_CACHE_MS) return LFound.options;
  const LOptions = readLookup(ALookup, AApi, ACatalog, AListLanguage);
  LLists.set(LKey, { at: Date.now(), options: LOptions });
  LOptions.catch(() => LLists.delete(LKey));
  return LOptions;
}

/** Seçenekler seçim listesinden (labelSets; değer öğenin CaptionID'si) ya da hedef tablonun aktif kayıtlarından. */
async function readLookup(
  ALookup: ScreenLookup,
  AApi: ReturnType<typeof entitiesApi>,
  ACatalog: ReturnType<typeof useCatalog>,
  AListLanguage: string,
): Promise<LookupOption[]> {
  if (ALookup.labelSets !== '') {
    return labelSetItems(await ACatalog.loadLabelSets(), ALookup.labelSets).map((I) => ({ id: I.captionId, name: I.name, code: '' }));
  }
  const LTarget = baseDef(ACatalog.screens, ALookup.targetEntity, ALookup.targetType);
  if (!LTarget) return [];
  const LBody: ListRequest = { Language: AListLanguage };
  if (LTarget.typeFilter && ALookup.targetType > 0) LBody[LTarget.typeFilter] = ALookup.targetType;
  if (ALookup.filterField) LBody[ALookup.filterField] = ALookup.filterValue;
  const LResult = await AApi.list(ALookup.targetEntity, LBody);
  const LCodeField = LTarget.columns.find((C) => C.fieldName.endsWith('Code'))?.fieldName ?? 'Code';
  // Dil detayı olmayan tablolarda (ör. Compania.CompanyName) ad, numaradan sonraki ilk sütundur.
  const LPlainName = LTarget.columns.find((C) => C.fieldName !== LTarget.keyField)?.fieldName ?? 'Code';
  return LResult.items
    .filter((R) => R.Status === undefined || Number(R.Status) === 1)
    .map((R) => ({
      id: Number(R[LTarget.keyField] ?? 0),
      name: String(R.NameUser || R.NameEN || R.Name || R[LPlainName] || R.Code || ''),
      code: String(R[LCodeField] ?? ''),
    }));
}

interface LookupSelectProps {
  id: string;
  lookup: ScreenLookup;
  value: string;
  disabled: boolean;
  listLanguage: string;
  onChange: (AValue: string) => void;
}

/** Başka bir tanımın numarası: hedef tablonun aktif kayıtlarından seçilir (masaüstü lkp<Alan> / TEntityLookups). */
export function LookupSelect({ id, lookup, value, disabled, listLanguage, onChange }: LookupSelectProps) {
  const { authorizedRequest } = useAuth();
  const catalog = useCatalog();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [options, setOptions] = useState<LookupOption[]>([]);
  const [outside, setOutside] = useState<LookupOption | null>(null);
  const [failed, setFailed] = useState(false);
  const fromLabelSets = lookup.labelSets !== '';
  const target = fromLabelSets ? undefined : baseDef(catalog.screens, lookup.targetEntity, lookup.targetType);

  useEffect(() => {
    if (!target && !fromLabelSets) return;
    const LAbort = new AbortController();
    loadLookup(lookup, api, catalog, listLanguage)
      .then((O) => !LAbort.signal.aborted && setOptions(O))
      .catch((E) => {
        if (LAbort.signal.aborted) return;
        log.warn('lookup failed', { field: lookup.field, error: String(E) });
        setFailed(true);
      });
    return () => LAbort.abort();
  }, [api, catalog, lookup, target, fromLabelSets, listLanguage]);

  // Kayıtlı değer süzgecin dışındaysa (ör. zinciri kendisi olan otel) adı süzgeçsiz listeden bulunur; liste süzgeçli kalır.
  const current = Number(value || 0);
  const isOutside = lookup.filterField !== '' && current > 0 && options.length > 0 && !options.some((O) => O.id === current);
  useEffect(() => {
    if (!isOutside) return;
    let LActive = true;
    loadLookup({ ...lookup, filterField: '', filterValue: 0 }, api, catalog, listLanguage)
      .then((O) => LActive && setOutside(O.find((X) => X.id === current) ?? null))
      .catch((E) => log.warn('lookup name failed', { field: lookup.field, error: String(E) }));
    return () => {
      LActive = false;
    };
  }, [isOutside, current, lookup, api, catalog, listLanguage]);

  // Hedef tanımı yoksa ya da okunamazsa alan düz numara olarak kalır.
  if ((!target && !fromLabelSets) || failed) {
    return <input id={id} type="text" inputMode="numeric" value={value} disabled={disabled} onChange={(E) => onChange(E.target.value)} />;
  }
  const LCurrentName = outside?.id === current ? outside.name : '';
  return <OptionSelect id={id} value={value} options={options} currentName={LCurrentName} disabled={disabled} onChange={onChange} />;
}

interface OptionSelectProps {
  id: string;
  value: string;
  options: LookupOption[];
  /** Değer seçeneklerde yoksa gösterilecek ad; boşsa numarası görünür. */
  currentName?: string;
  disabled: boolean;
  onChange: (AValue: string) => void;
}

/** Okunmuş seçeneklerden seçim; listede olmayan (ör. pasif) kayıt numarasıyla görünür. */
export function OptionSelect({ id, value, options, currentName = '', disabled, onChange }: OptionSelectProps) {
  const LCurrent = Number(value || 0);
  const LKnown = LCurrent === 0 || options.some((O) => O.id === LCurrent);
  return (
    <select id={id} value={String(LCurrent)} disabled={disabled} onChange={(E) => onChange(E.target.value)}>
      <option value="0">(none)</option>
      {!LKnown && <option value={String(LCurrent)}>{currentName || `#${LCurrent}`}</option>}
      {options.map((O) => (
        <option key={O.id} value={String(O.id)}>
          {O.name}
        </option>
      ))}
    </select>
  );
}
