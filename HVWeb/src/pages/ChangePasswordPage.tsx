import { useState, type FormEvent } from 'react';
import { useNavigate } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { ApiError } from '../api/http';
import { AuthLayout } from '../components/AuthLayout';

export function ChangePasswordPage() {
  const { user, changePassword } = useAuth();
  const navigate = useNavigate();
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [repeat, setRepeat] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const mismatch = repeat !== '' && next !== repeat;

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy || mismatch) return;
    setError('');
    setBusy(true);
    try {
      // Parola kuralı (uzunluk, karmaşıklık) sunucudadır; ihlalde sunucunun metni gösterilir.
      await changePassword(current, next);
      navigate('/login', { replace: true });
    } catch (E) {
      setError(E instanceof ApiError ? E.message : 'An unexpected error occurred.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="subtitle">Change password</h1>
        {user?.mustChangePassword && (
          <div className="alert alert-caution">You must change your password to continue.</div>
        )}

        <label className="field">
          <span>Current password</span>
          <input type="password" autoComplete="current-password" value={current} onChange={(E) => setCurrent(E.target.value)} />
        </label>
        <label className="field">
          <span>New password</span>
          <input type="password" autoComplete="new-password" value={next} onChange={(E) => setNext(E.target.value)} />
        </label>
        <label className="field">
          <span>Confirm new password</span>
          <input type="password" autoComplete="new-password" value={repeat} onChange={(E) => setRepeat(E.target.value)} />
        </label>

        {mismatch && <div className="alert alert-caution">The new passwords do not match.</div>}
        {error && (
          <div className="alert alert-critical" role="alert">
            {error}
          </div>
        )}
        <p className="muted small">Changing your password signs you out on all devices; you will sign in again.</p>

        <button className="btn btn-accent" type="submit" disabled={busy || !current || !next || next !== repeat}>
          {busy ? 'Saving…' : 'Change password'}
        </button>
      </form>
    </AuthLayout>
  );
}
