import { useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router';
import { useAuth } from '../../src/auth/AuthContext';
import { AuthLayout } from '../../src/components/AuthLayout';
import { LanguageSwitch, useTexts } from './LanguageContext';
import { errorText } from './texts';

export function PasswordPage() {
  const { user, changePassword } = useAuth();
  const { T } = useTexts();
  const navigate = useNavigate();
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [repeat, setRepeat] = useState('');
  const [error, setError] = useState<unknown>(null);
  const [busy, setBusy] = useState(false);
  const mismatch = repeat !== '' && next !== repeat;

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy || next !== repeat) return;
    setError(null);
    setBusy(true);
    try {
      await changePassword(current, next);
      navigate('/login', { replace: true });
    } catch (E) {
      setError(E);
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="subtitle">{T.changePassword}</h1>
        {user?.mustChangePassword && <div className="alert alert-caution">{T.mustChangePassword}</div>}
        <label className="field">
          <span>{T.currentPassword}</span>
          <input type="password" autoComplete="current-password" value={current} onChange={(E) => setCurrent(E.target.value)} />
        </label>
        <label className="field">
          <span>{T.newPassword}</span>
          <input type="password" autoComplete="new-password" value={next} onChange={(E) => setNext(E.target.value)} />
        </label>
        <label className="field">
          <span>{T.repeatPassword}</span>
          <input type="password" autoComplete="new-password" value={repeat} onChange={(E) => setRepeat(E.target.value)} />
        </label>
        {mismatch && <div className="alert alert-caution">{T.passwordMismatch}</div>}
        {error !== null && (
          <div className="alert alert-critical" role="alert">
            {errorText(error, T, 'password')}
          </div>
        )}
        <p className="muted small">{T.passwordSignsOut}</p>
        <button className="btn btn-accent" type="submit" disabled={busy || !current || !next || next !== repeat}>
          {busy ? T.saving : T.changePassword}
        </button>
        {!user?.mustChangePassword && (
          <button className="btn btn-subtle" type="button" onClick={() => navigate('/')}>
            {T.cancel}
          </button>
        )}
      </form>
      <LanguageSwitch />
    </AuthLayout>
  );
}
