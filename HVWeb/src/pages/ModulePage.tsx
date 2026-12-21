import { useEffect, useMemo, useState } from 'react';
import { Link, useParams } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { useShell } from '../components/AppLayout';
import { Glyph, NavPane, type NavPaneItem } from '../components/NavPane';
import { ScreenList } from '../components/ScreenList';
import { customScreenOf } from '../screens/registry';
import { entitiesApi } from '../api/entities';
import {
  buildModuleItems,
  C_GLYPH_HOME,
  C_GLYPH_LIST,
  C_GLYPH_LOCK,
  C_GLYPH_PAGE,
  glyphOf,
  moduleName,
  type FormScreen,
  type ModuleItem,
} from '../lib/catalog';
import { log } from '../lib/log';
import type { IconName } from '../lib/icons';

const C_ENTITY_COUNTS = 'entitycounts';
const C_KEY_GROUP = 'group:';

/**
 * Modülün ana sayfası (masaüstü TfrmModuleMain): solda modülün menüsü (Dashboard ve formlar, başlık formların
 * altında gruplu), sağda Dashboard kartları ya da seçilen formun ekranı.
 */
export function ModulePage() {
  const { moduleId: moduleParam, formId: formParam } = useParams();
  const moduleId = Number(moduleParam);
  const formId = Number(formParam ?? 0);
  const catalog = useCatalog();
  const { search, setTitle } = useShell();

  const title = moduleName(catalog.rows, moduleId);
  const items = useMemo(
    () => buildModuleItems(catalog.rows, catalog.grants, catalog.screens, moduleId),
    [catalog.rows, catalog.grants, catalog.screens, moduleId],
  );
  const current = items.find((I) => I.formId === formId);

  useEffect(() => {
    setTitle(current ? `${title} / ${current.title}` : title);
  }, [setTitle, title, current]);

  const navItems = useMemo<NavPaneItem[]>(() => {
    const LResult: NavPaneItem[] = [{ key: 'dashboard', label: 'Dashboard', glyph: C_GLYPH_HOME, to: `/module/${moduleId}`, end: true }];
    const LGroups = new Map<string, NavPaneItem>();
    for (const LItem of items) {
      const LLeaf: NavPaneItem = {
        key: `form:${LItem.formId}`,
        label: LItem.title,
        glyph: glyphOf(LItem.formId, C_GLYPH_PAGE),
        enabled: LItem.enabled,
        to: `/module/${moduleId}/form/${LItem.formId}`,
      };
      if (!LItem.group) {
        LResult.push(LLeaf);
        continue;
      }
      let LGroup = LGroups.get(LItem.group.toLowerCase());
      if (!LGroup) {
        LGroup = { key: `${C_KEY_GROUP}${LItem.group.toLowerCase()}`, label: LItem.group, glyph: C_GLYPH_LIST, children: [] };
        LGroups.set(LItem.group.toLowerCase(), LGroup);
        LResult.push(LGroup);
      }
      LGroup.children!.push(LLeaf);
    }
    return LResult;
  }, [items, moduleId]);

  const activeGroups = current?.group ? [`${C_KEY_GROUP}${current.group.toLowerCase()}`] : [];

  if (catalog.status === 'loading') return <div className="splash muted">Loading menu…</div>;
  if (catalog.status === 'ready' && !title) {
    return (
      <div className="empty-state">
        <p>This module was not found.</p>
        <Link to="/" className="btn">Go to Home</Link>
      </div>
    );
  }

  return (
    <div className="module">
      <NavPane label={`${title} menu`} items={navItems} compact={false} filter={search} activeGroups={activeGroups} expandAll className="nav-pane-module"
        header={<div className="module-title" title={title}>{title}</div>} />
      <section className="module-content">
        {formId > 0 ? <FormView item={current} listLanguage={catalog.listLanguage} /> : <Dashboard title={title} items={items} moduleId={moduleId} />}
      </section>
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

/** Dashboard: her form için kart; genel listesi olan formlarda aktif kayıt sayısı (entitycounts). */
function Dashboard({ title, items, moduleId }: { title: string; items: ModuleItem[]; moduleId: number }) {
  const { authorizedRequest } = useAuth();
  const api = useMemo(() => entitiesApi(authorizedRequest), [authorizedRequest]);
  const [counts, setCounts] = useState<Map<string, string>>(new Map());
  const [loading, setLoading] = useState(false);

  const entities = useMemo(
    () => [...new Set(items.flatMap((I) => (I.screen.kind === 'list' && I.enabled ? [I.screen.def.entity.toLowerCase()] : [])))],
    [items],
  );
  const entitiesKey = entities.join(',');

  useEffect(() => {
    if (entities.length === 0) return;
    const LAbort = new AbortController();
    setLoading(true);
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
      })
      .finally(() => {
        if (!LAbort.signal.aborted) setLoading(false);
      });
    return () => LAbort.abort();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [api, entitiesKey]);

  function countOf(AItem: ModuleItem): string {
    if (AItem.screen.kind !== 'list' || !AItem.enabled) return '—';
    if (loading) return '…';
    return counts.get(`${AItem.screen.def.entity.toLowerCase()}:${AItem.screen.def.typeValue}`) ?? '0';
  }

  return (
    <>
      <h1 className="title">{title}</h1>
      <p className="muted">{items.length > 0 ? 'Record counts by definition. Select a card to open it.' : 'This module has no forms yet.'}</p>
      <div className="cards">
        {items.map((I) =>
          I.enabled ? (
            <Link key={I.formId} to={`/module/${moduleId}/form/${I.formId}`} className="dash-card">
              <Glyph glyph={glyphOf(I.formId, C_GLYPH_PAGE)} />
              <span className="dash-card-title">{I.title}</span>
              <span className="dash-card-value">{countOf(I)}</span>
            </Link>
          ) : (
            <span key={I.formId} className="dash-card dash-card-disabled" title="You do not have permission to open this">
              <Glyph glyph={C_GLYPH_LOCK} />
              <span className="dash-card-title">{I.title}</span>
              <span className="dash-card-value">—</span>
            </span>
          ),
        )}
      </div>
    </>
  );
}
