import type { ReactNode } from 'react';
import { BrandMark, BrandName, C_BRAND_TAGLINE } from './Brand';

/** Giriş ve parola değiştirme sayfaları: solda marka alanı (geniş ekranda), sağda form. */
export function AuthLayout({ children }: { children: ReactNode }) {
  return (
    <main className="auth-page">
      <section className="auth-hero" aria-hidden="true">
        <span className="auth-orbit auth-orbit-1" />
        <span className="auth-orbit auth-orbit-2" />
        <span className="auth-dot auth-dot-1" />
        <span className="auth-dot auth-dot-2" />
        <div className="auth-hero-content">
          <BrandMark size={96} />
          <BrandName className="auth-hero-name" />
          <p className="auth-hero-tagline">{C_BRAND_TAGLINE}</p>
        </div>
      </section>
      <section className="auth-panel">
        <div className="auth-panel-brand">
          <BrandMark size={40} />
          <BrandName className="auth-panel-name" />
        </div>
        {children}
        <p className="auth-foot muted small">© {new Date().getFullYear()} Nisvin Software Technology</p>
      </section>
    </main>
  );
}
