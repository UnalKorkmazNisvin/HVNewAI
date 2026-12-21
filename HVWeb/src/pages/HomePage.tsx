import bannerUrl from '@brand/Banners/hv-banner-en@2x.png';
import { useEffect, useMemo } from 'react';
import { Link } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { useCatalog } from '../catalog/CatalogContext';
import { useShell } from '../components/AppLayout';
import { Glyph } from '../components/NavPane';
import { buildModuleNav, C_GLYPH_LOCK } from '../lib/catalog';

/** Giriş sonrası açılış sayfası: kullanıcının açabildiği modüller kart olarak. */
export function HomePage() {
  const { user } = useAuth();
  const catalog = useCatalog();
  const { setTitle } = useShell();
  useEffect(() => setTitle('Home'), [setTitle]);

  // Alt modüller doğrudan kart olur; alt modülü olmayan ana modül kendi kartıdır.
  const sections = useMemo(
    () =>
      buildModuleNav(catalog.rows, catalog.grants).map((M) => ({
        id: M.id,
        name: M.name,
        modules: M.children.length > 0 ? M.children : [M],
      })),
    [catalog.rows, catalog.grants],
  );

  return (
    <>
      <div className="home-hero">
        <img src={bannerUrl} alt="HappyVerse – The entire universe of tourism, on one platform" />
      </div>
      <h1 className="title">Welcome, {user?.fullName || user?.loginName}</h1>
      <p className="muted">Select a module to start. Modules you cannot open are shown with a lock.</p>
      {catalog.status === 'loading' && <p className="muted">Loading menu…</p>}
      {sections.map((S) => (
        <section key={S.id} className="home-section">
          <h2 className="subtitle">{S.name}</h2>
          <div className="cards">
            {S.modules.map((M) =>
              M.enabled ? (
                <Link key={M.id} to={`/module/${M.id}`} className="dash-card">
                  <Glyph glyph={M.glyph} />
                  <span className="dash-card-title">{M.name}</span>
                </Link>
              ) : (
                <span key={M.id} className="dash-card dash-card-disabled" title="You do not have permission to open this">
                  <Glyph glyph={C_GLYPH_LOCK} />
                  <span className="dash-card-title">{M.name}</span>
                </span>
              ),
            )}
          </div>
        </section>
      ))}
    </>
  );
}
