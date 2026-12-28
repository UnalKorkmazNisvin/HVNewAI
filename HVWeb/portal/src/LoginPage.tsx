import { useState, type FormEvent } from 'react';
import { Link, Navigate, useNavigate } from 'react-router';
import { useAuth } from '../../src/auth/AuthContext';
import { tokenStore } from '../../src/auth/tokenStore';
import { AuthLayout } from '../../src/components/AuthLayout';
import { LanguageSwitch, useTexts } from './LanguageContext';
import { errorText } from './texts';

export function LoginPage() {
  const { status, login } = useAuth();
  const { T } = useTexts();
  const navigate = useNavigate();
  const [email, setEmail] = useState(tokenStore.lastUserName);
  const [password, setPassword] = useState('');
  const [remember, setRemember] = useState(tokenStore.lastUserName !== '');
  const [error, setError] = useState<unknown>(null);
  const [busy, setBusy] = useState(false);

  if (status === 'signedIn' && !busy) return <Navigate to="/" replace />;

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy) return;
    setError(null);
    setBusy(true);
    try {
      const LUser = await login(email.trim(), password, remember);
      navigate(LUser.mustChangePassword ? '/change-password' : '/', { replace: true });
    } catch (E) {
      setError(E);
      setPassword('');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="title">{T.title}</h1>
        <p className="muted">{T.signInHint}</p>
        <label className="field">
          <span>{T.email}</span>
          <input
            name="username"
            type="email"
            autoComplete="username"
            autoFocus={email === ''}
            value={email}
            onChange={(E) => setEmail(E.target.value)}
            required
          />
        </label>
        <label className="field">
          <span>{T.password}</span>
          <input
            name="password"
            type="password"
            autoComplete="current-password"
            autoFocus={email !== ''}
            value={password}
            onChange={(E) => setPassword(E.target.value)}
            required
          />
        </label>
        <label className="check">
          <input type="checkbox" checked={remember} onChange={(E) => setRemember(E.target.checked)} />
          <span>{T.remember}</span>
        </label>
        {error !== null && (
          <div className="alert alert-critical" role="alert">
            {errorText(error, T, 'login')}
          </div>
        )}
        <button className="btn btn-accent" type="submit" disabled={busy || !email.trim() || !password}>
          {busy ? T.signingIn : T.signIn}
        </button>
        <Link className="portal-back" to="/password-link" state={{ email: email.trim() }}>
          {T.firstSignIn}
        </Link>
      </form>
      <LanguageSwitch />
    </AuthLayout>
  );
}
