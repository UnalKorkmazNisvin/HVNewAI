import { useState, type FormEvent } from 'react';
import { Link, useLocation } from 'react-router';
import { tokenStore } from '../../src/auth/tokenStore';
import { AuthLayout } from '../../src/components/AuthLayout';
import { LanguageSwitch, useTexts } from './LanguageContext';
import { requestLink } from './passwordLinks';
import { errorText } from './texts';

/** İlk giriş ve "parolamı unuttum": e-posta adresine parola bağlantısı ister. */
export function LinkPage() {
  const { language, T } = useTexts();
  // Giriş sayfasında yazılmış adres yeniden yazdırılmaz.
  const LTyped = (useLocation().state as { email?: string } | null)?.email;
  const [email, setEmail] = useState(LTyped || tokenStore.lastUserName);
  const [sent, setSent] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy) return;
    setError(null);
    setBusy(true);
    try {
      await requestLink(email.trim(), language);
      setSent(true);
    } catch (E) {
      setError(E);
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="subtitle">{T.linkTitle}</h1>
        {sent ? (
          <p role="status">{T.linkSent}</p>
        ) : (
          <>
            <p className="muted">{T.linkHint}</p>
            <label className="field">
              <span>{T.email}</span>
              <input
                name="username"
                type="email"
                autoComplete="username"
                autoFocus
                value={email}
                onChange={(E) => setEmail(E.target.value)}
                required
              />
            </label>
            {error !== null && (
              <div className="alert alert-critical" role="alert">
                {errorText(error, T, 'link')}
              </div>
            )}
            <button className="btn btn-accent" type="submit" disabled={busy || !email.trim()}>
              {busy ? T.sending : T.sendLink}
            </button>
          </>
        )}
        <Link className="portal-back" to="/login">
          {T.backToSignIn}
        </Link>
      </form>
      <LanguageSwitch />
    </AuthLayout>
  );
}
