import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link, Navigate, useNavigate, useParams } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { useShell } from '../components/AppLayout';
import { containsText, Glyph } from '../components/NavPane';
import { ScreenList } from '../components/ScreenList';
import { UnsavedContext, type ReportUnsaved } from '../components/Unsaved';
import { customScreenOf, isScreenReady } from '../screens/registry';
import { entitiesApi } from '../api/entities';
import {
  buildModuleItems,
  C_GLYPH_BACK,
  C_GLYPH_LOCK,
  C_GLYPH_PAGE,
  mainModuleName,
  moduleName,
  startFormOf,
  visibleItemsOf,
  type FormScreen,
  type ModuleItem,
} from '../lib/catalog';
import { ContractSummary } from '../screens/contracts/ContractSummary';
import { C_MODULE_CONTRACTS } from '../screens/contracts/summary';
import { cardCountText, cardGlyphOf, groupCards } from '../lib/formCards';
import { log } from '../lib/log';
import type { IconName } from '../lib/icons';

const C_ENTITY_COUNTS = 'entitycounts';
const C_ENTITY_CONTRACTS = 'contracts';

/**
 * Modülün ana sayfası (masaüstü TfrmModuleMain): Dashboard kartları (/module/<m>/dashboard) ya da seçilen formun
 * ekranı; formun üstünde Dashboard'a dönen geri düğmesi durur. Yan menü yoktur, formlara kartlardan gidilir.
 * Yalnızca modülün adresiyle (/module/<m>; ana menü, Home kartı) gelinince modülün Monitor / Dashboard formu,
 * yoksa Dashboard kartları açılır (startFormOf).
 */
export function ModulePage({ dashboard = false }: { dashboard?: boolean }) {
  const { moduleId: moduleParam, formId: formParam } = useParams();
  const moduleId = Number(moduleParam);
  const formId = Number(formParam ?? 0);
  const catalog = useCatalog();
  const { search, setTitle } = useShell();

  const title = moduleName(catalog.rows, moduleId);
  const mainTitle = mainModuleName(catalog.rows, moduleId);
  const items = useMemo(
    () => buildModuleItems(catalog.rows, catalog.grants, catalog.screens, moduleId),
    [catalog.rows, catalog.grants, catalog.screens, moduleId],
  );
  const visible = useMemo(() => visibleItemsOf(items, isScreenReady), [items]);
  const current = items.find((I) => I.formId === formId);

  useEffect(() => {
    setTitle([mainTitle, title, current?.title].filter(Boolean).join(' > '));
  }, [setTitle, mainTitle, title, current]);

  // Açık ekranda kaydedilmemiş değişikliği olan formlar (useReportUnsaved).
  const unsavedRef = useRef(new Set<string>());
  const reportUnsaved = useCallback<ReportUnsaved>((AKey, AUnsaved) => {
    if (AUnsaved) unsavedRef.current.add(AKey);
    else unsavedRef.current.delete(AKey);
  }, []);

  if (catalog.status === 'loading') return <div className="splash muted">Loading menu…</div>;
  if (catalog.status === 'ready' && !title) {
    return (
      <div className="empty-state">
        <p>This module was not found.</p>
        <Link to="/" className="btn">Go to Home</Link>
      </div>
    );
  }

  if (catalog.status === 'ready' && !dashboard && !formParam) {
    const LStart = startFormOf(items, isScreenReady);
    return <Navigate to={LStart ? `/module/${moduleId}/form/${LStart.formId}` : `/module/${moduleId}/dashboard`} replace />;
  }

  // Kendi ekranı olmayan Dashboard kaydının adresi de kartlı Dashboard'u açar.
  if (catalog.status === 'ready' && current?.isDashboard && current.enabled && !isScreenReady(current.screen)) {
    return <Navigate to={`/module/${moduleId}/dashboard`} replace />;
  }

  return (
    <div className="module">
      {formId > 0 && <BackBar key={formId} to={`/module/${moduleId}/dashboard`} isUnsaved={() => unsavedRef.current.size > 0} />}
      <section className="module-content">
        {formId > 0 ? (
          <UnsavedContext.Provider value={reportUnsaved}>
            <FormView item={current} listLanguage={catalog.listLanguage} />
          </UnsavedContext.Provider>
        ) : (
          <Dashboard title={title} items={visible} moduleId={moduleId} search={search.trim()} listLanguage={catalog.listLanguage} />
        )}
      </section>
    </div>
  );
}

/**
 * Formun üstündeki şerit: modülün kartlı Dashboard'una dönen geri düğmesi. Formda kaydedilmemiş değişiklik varsa
 * (isUnsaved) önce sorulur.
 */
function BackBar({ to, isUnsaved }: { to: string; isUnsaved: () => boolean }) {
  const navigate = useNavigate();
  const [asking, setAsking] = useState(false);
  const back = () => navigate(to);
  return (
    <div className="module-bar">
      <button type="button" className="btn" onClick={() => (isUnsaved() ? setAsking(true) : back())}>
        <Glyph glyph={C_GLYPH_BACK} />
        <span>Back</span>
      </button>
      {asking && (
        <div className="alert alert-caution module-ask" role="alertdialog" aria-label="Discard the unsaved changes?">
          <span>Discard the unsaved changes?</span>
          <button type="button" className="btn btn-critical" onClick={back}>Yes</button>
          <button type="button" className="btn btn-subtle" onClick={() => setAsking(false)} autoFocus>Cancel</button>
        </div>
      )}
    </div>
  );
}

function FormView({ item, listLanguage }: { item: ModuleItem | undefined; listLanguage: string }) {
  if (!item) return <EmptyState glyph={C_GLYPH_PAGE} text="This form is not part of the module." />;
  if (!item.enabled) return <EmptyState glyph={C_GLYPH_LOCK} text="You do not have permission to open this form." />;
  return (
    <>
      <h1 className="title">{item.title}</h1>
      {item.screen.kind === 'list' && (
        <ScreenList key={item.formId} def={item.screen.def} formId={item.formId} title={item.title} listLanguage={listLanguage} />
      )}
      {item.screen.kind === 'custom' && <CustomScreen key={item.formId} item={item} screen={item.screen} listLanguage={listLanguage} />}
      {item.screen.kind === 'none' && <EmptyState glyph={C_GLYPH_PAGE} text="This screen is not available on the web yet. Use HappyVerse Desktop for now." />}
    </>
  );
}

/** Kendi ekranı olan form: web'e taşındıysa o ekran, taşınmadıysa bilgi. */
function CustomScreen({ item, screen, listLanguage }: { item: ModuleItem; screen: Extract<FormScreen, { kind: 'custom' }>; listLanguage: string }) {
  const LScreen = customScreenOf(screen.page.entity);
  if (!LScreen) return <EmptyState glyph={C_GLYPH_PAGE} text="This screen is not available on the web yet. Use HappyVerse Desktop for now." />;
  return <LScreen page={screen.page} formId={item.formId} title={item.title} listLanguage={listLanguage} />;
}

function EmptyState({ glyph, text }: { glyph: IconName; text: string }) {
  return (
    <div className="empty-state">
      <span className="empty-glyph"><Glyph glyph={glyph} /></span>
      <p className="muted">{text}</p>
    </div>
  );
}

interface DashboardProps {
  title: string;
  items: ModuleItem[];
  moduleId: number;
  search: string;
  listLanguage: string;
}

/**
 * Dashboard: formların kartları (hangileri, simge ve gruplar formCards.ts); genel listesi olan formlarda sıfırdan büyükse aktif
 * kayıt sayısı (entitycounts). Arama kartları süzer, kartı kalmayan grubun başlığı görünmez. Kontratlar > Otel modülünde
 * kontratları okuyabilen kullanıcıya kartların altında özet gösterilir (ContractSummary); arama sırasında gizlenir.
 */
function Dashboard({ title, items, moduleId, search, listLanguage }: DashboardProps) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [counts, setCounts] = useState<Map<string, string>>(new Map());

  const entities = useMemo(
    () => [...new Set(items.flatMap((I) => (I.screen.kind === 'list' && I.enabled ? [I.screen.def.entity.toLowerCase()] : [])))],
    [items],
  );
  const entitiesKey = entities.join(',');

  useEffect(() => {
    if (entities.length === 0) return;
    const LAbort = new AbortController();
    Promise.allSettled(entities.map((E) => api.list(C_ENTITY_COUNTS, { Entity: E }, LAbort.signal)))
      .then((AResults) => {
        if (LAbort.signal.aborted) return;
        const LCounts = new Map<string, string>();
        AResults.forEach((R, LIndex) => {
          if (R.status !== 'fulfilled') {
            log.warn('entity counts failed', { entity: entities[LIndex] });
            return;
          }
          for (const LRow of R.value.items) LCounts.set(`${entities[LIndex]}:${String(LRow.Type ?? 0)}`, String(LRow.RecordCount ?? ''));
        });
        setCounts(LCounts);
      });
    return () => LAbort.abort();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, entitiesKey]);

  // Önce gruplanır, sonra süzülür: arama tek grubun kartlarını bırakınca da grubun başlığı görünür.
  const sections = groupCards(moduleId, items, search !== '')
    .map((S) => ({ ...S, items: search ? S.items.filter((I) => containsText(I.title, search)) : S.items }))
    .filter((S) => S.items.length > 0);

  const hasSummary =
    moduleId === C_MODULE_CONTRACTS &&
    items.some((I) => I.enabled && I.screen.kind === 'custom' && I.screen.page.entity.toLowerCase() === C_ENTITY_CONTRACTS);

  function countOf(AItem: ModuleItem): string {
    if (AItem.screen.kind !== 'list') return '';
    return cardCountText(counts.get(`${AItem.screen.def.entity.toLowerCase()}:${AItem.screen.def.typeValue}`));
  }

  return (
    <>
      <h1 className="title">{title}</h1>
      <p className="muted">{items.length > 0 ? 'Select a card to open it.' : 'This module has no forms yet.'}</p>
      {sections.map((S) => (
        <section key={S.title} className="card-section">
          {S.title && <h2 className="card-section-title">{S.title}</h2>}
          <div className="cards">
            {S.items.map((I) => (
              <FormCard key={I.formId} item={I} to={`/module/${moduleId}/form/${I.formId}`} count={countOf(I)} />
            ))}
          </div>
        </section>
      ))}
      {items.length > 0 && sections.length === 0 && <p className="muted">No matching items</p>}
      {hasSummary && search === '' && <ContractSummary listLanguage={listLanguage} />}
    </>
  );
}

/** Form kartı: simge, başlık ve (varsa) sayı. Açma yetkisi yoksa soluktur, sağında kilit durur ve tıklanamaz. */
function FormCard({ item, to, count }: { item: ModuleItem; to: string; count: string }) {
  const LGlyph = cardGlyphOf(item.formId, item.nameEN, item.screen.kind === 'none' ? '' : item.screen.page.entity, C_GLYPH_PAGE);
  if (!item.enabled) {
    return (
      <span className="dash-card dash-card-disabled" title="You do not have permission to open this">
        <Glyph glyph={LGlyph} />
        <span className="dash-card-title">{item.title}</span>
        <span className="dash-card-lock"><Glyph glyph={C_GLYPH_LOCK} /></span>
      </span>
    );
  }
  return (
    <Link to={to} className="dash-card" title={item.title}>
      <Glyph glyph={LGlyph} />
      <span className="dash-card-title">{item.title}</span>
      {count && <span className="dash-card-value">{count}</span>}
    </Link>
  );
}
