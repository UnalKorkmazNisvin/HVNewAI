import { useEffect, useMemo, useState } from 'react';
import { Outlet, useLocation, useMatch, useNavigate, useOutletContext } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { NavPane, Glyph, type NavPaneItem } from './NavPane';
import { BrandMark, BrandName } from './Brand';
import {
  buildModuleNav,
  C_GLYPH_ALL_APPS,
  C_GLYPH_CONTACT,
  C_GLYPH_HOME,
  C_GLYPH_MENU,
  C_GLYPH_SEARCH,
  C_GLYPH_SIGN_OUT,
} from '../lib/catalog';

/** Sayfaların kabuktan aldıkları: üst şeritteki arama metni ve yol metnini bildirme. */
export interface ShellContext {
  search: string;
  setTitle(ATitle: string): void;
}

export function useShell(): ShellContext {
  return useOutletContext<ShellContext>();
}

const C_COMPACT_KEY = 'hv.nav.compact';
const C_KEY_MODULE = 'module:';
const C_KEY_OTHER = 'other';

/**
 * Masaüstü TfrmMain düzeni: solda yan menü (modüller, Other operations, altta Sign out), sağda üst şerit
 * (menü düğmesi, yol metni, arama, kullanıcı) ve içerik. Modül açılınca ana menü daralır; arama yazılınca
 * genişler ve süzülür, açık modülün kartlarını da süzer (ModulePage). Dar ekranda menü üstte açılan çekmecedir.
 */
export function AppLayout() {
  const { user, logout } = useAuth();
  const catalog = useCatalog();
  const navigate = useNavigate();
  const location = useLocation();
  const moduleMatch = useMatch('/module/:moduleId/*');
  const inModule = moduleMatch != null;

  const [userCompact, setUserCompact] = useState(() => localStorage.getItem(C_COMPACT_KEY) === '1');
  // Modül sayfasında ana menü daraltılmış başlar; menü düğmesi geçici olarak açar.
  const [moduleExpanded, setModuleExpanded] = useState(false);
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [search, setSearch] = useState('');
  const [title, setTitle] = useState('');

  const compact = inModule ? !moduleExpanded && search.trim() === '' : userCompact;

  // Sayfa değişince çekmece kapanır, modül içinde menü yeniden daralır, arama temizlenir.
  useEffect(() => {
    setDrawerOpen(false);
    setModuleExpanded(false);
  }, [location.pathname]);
  useEffect(() => {
    setSearch('');
  }, [inModule ? location.pathname : '']);

  function toggleMenu() {
    if (window.matchMedia('(max-width: 768px)').matches) {
      setDrawerOpen((O) => !O);
      return;
    }
    if (inModule) {
      setModuleExpanded((E) => !E);
      return;
    }
    setUserCompact((C) => {
      localStorage.setItem(C_COMPACT_KEY, C ? '0' : '1');
      return !C;
    });
  }

  async function handleLogout() {
    await logout();
    navigate('/login', { replace: true });
  }

  const items = useMemo<NavPaneItem[]>(() => {
    const LModules: NavPaneItem[] = buildModuleNav(catalog.rows, catalog.grants).map((M) => ({
      key: `${C_KEY_MODULE}${M.id}`,
      label: M.name,
      glyph: M.glyph,
      enabled: M.enabled,
      to: M.children.length === 0 ? `/module/${M.id}` : undefined,
      children:
        M.children.length > 0
          ? M.children.map((C) => ({ key: `${C_KEY_MODULE}${C.id}`, label: C.name, glyph: C.glyph, enabled: C.enabled, to: `/module/${C.id}` }))
          : undefined,
    }));
    return [
      ...LModules,
      {
        key: C_KEY_OTHER,
        label: 'Other operations',
        glyph: C_GLYPH_ALL_APPS,
        children: [
          { key: 'home', label: 'Home', glyph: C_GLYPH_HOME, to: '/', end: true },
          { key: 'session', label: 'Session', glyph: C_GLYPH_CONTACT, to: '/session' },
        ],
      },
    ];
  }, [catalog.rows, catalog.grants]);

  // Seçili modülün ana grubu açık gelsin.
  const activeGroups = useMemo(() => {
    const LId = moduleMatch?.params.moduleId;
    if (!LId) return location.pathname === '/' || location.pathname === '/session' ? [C_KEY_OTHER] : [];
    const LParent = items.find((I) => I.children?.some((C) => C.key === `${C_KEY_MODULE}${LId}`));
    return LParent ? [LParent.key] : [];
  }, [items, moduleMatch?.params.moduleId, location.pathname]);

  const footer: NavPaneItem[] = [{ key: 'signout', label: 'Sign out', glyph: C_GLYPH_SIGN_OUT, onSelect: handleLogout }];
  const shell = useMemo<ShellContext>(() => ({ search, setTitle }), [search]);

  return (
    <div className={`app${drawerOpen ? ' drawer-open' : ''}`}>
      <NavPane
        label="Main menu"
        items={items}
        footer={footer}
        compact={compact && !drawerOpen}
        filter={search}
        activeGroups={activeGroups}
        className="nav-pane-main"
        header={
          <div className="nav-brand">
            <button type="button" className="icon-btn" onClick={toggleMenu} aria-label="Toggle menu" title="Menu">
              <Glyph glyph={C_GLYPH_MENU} />
            </button>
            <BrandMark size={24} />
            <BrandName className="nav-label brand" />
          </div>
        }
      />
      {drawerOpen && <button type="button" className="drawer-scrim" aria-label="Close menu" onClick={() => setDrawerOpen(false)} />}

      <div className="main">
        <header className="nav-header">
          <button type="button" className="icon-btn header-menu" onClick={toggleMenu} aria-label="Toggle menu" title="Menu">
            <Glyph glyph={C_GLYPH_MENU} />
          </button>
          <span className="header-title" title={title}>
            {title}
          </span>
          <label className="header-search">
            <Glyph glyph={C_GLYPH_SEARCH} />
            <input type="search" placeholder="Search" aria-label="Search menu" value={search} onChange={(E) => setSearch(E.target.value)} />
          </label>
          <span className="header-user muted" title={user?.loginName}>
            {user?.fullName || user?.loginName}
          </span>
        </header>

        {catalog.status === 'error' && (
          <div className="alert alert-critical header-alert" role="alert">
            {catalog.error}{' '}
            <button type="button" className="btn btn-subtle" onClick={catalog.reload}>
              Retry
            </button>
          </div>
        )}
        <main className="content">
          <Outlet context={shell} />
        </main>
      </div>
    </div>
  );
}
