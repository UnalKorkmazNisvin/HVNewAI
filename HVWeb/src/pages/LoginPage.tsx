import { useState, type FormEvent } from 'react';
import { Navigate, useLocation, useNavigate } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { tokenStore } from '../auth/tokenStore';
import { ApiError } from '../api/http';
import { AuthLayout } from '../components/AuthLayout';

export function LoginPage() {
  const { status, login } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const from = (location.state as { from?: string } | null)?.from ?? '/';

  const [userName, setUserName] = useState(tokenStore.lastUserName);
  const [password, setPassword] = useState('');
  const [remember, setRemember] = useState(tokenStore.lastUserName !== '');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  if (status === 'signedIn') return <Navigate to={from} replace />;

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy) return;
    setError('');
    setBusy(true);
    try {
      const LUser = await login(userName.trim(), password, remember);
      setPassword('');
      navigate(LUser.mustChangePassword ? '/change-password' : from, { replace: true });
    } catch (E) {
      // Sunucu kilit ve hatalı parola için kendi metnini verir; bilinmeyen kullanıcıda da aynı metin döner.
      setError(E instanceof ApiError ? E.message : 'An unexpected error occurred.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="title">Sign in</h1>
        <p className="muted">Welcome back. Sign in with your HappyVerse account.</p>

        <label className="field">
          <span>User name</span>
          <input
            name="username"
            autoComplete="username"
            autoFocus={userName === ''}
            value={userName}
            onChange={(E) => setUserName(E.target.value)}
            required
          />
        </label>

        <label className="field">
          <span>Password</span>
          <input
            name="password"
            type="password"
            autoComplete="current-password"
            autoFocus={userName !== ''}
            value={password}
            onChange={(E) => setPassword(E.target.value)}
            required
          />
        </label>

        <label className="check">
          <input type="checkbox" checked={remember} onChange={(E) => setRemember(E.target.checked)} />
          <span>Remember me</span>
        </label>

        {error && (
          <div className="alert alert-critical" role="alert">
            {error}
          </div>
        )}

        <button className="btn btn-accent" type="submit" disabled={busy || !userName.trim() || !password}>
          {busy ? 'Signing in…' : 'Sign in'}
        </button>
      </form>
    </AuthLayout>
  );
}
