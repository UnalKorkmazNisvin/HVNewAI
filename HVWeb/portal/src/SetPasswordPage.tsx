import { useEffect, useState, type FormEvent } from 'react';
import { Link, useNavigate, useParams } from 'react-router';
import { ApiError } from '../../src/api/http';
import { AuthLayout } from '../../src/components/AuthLayout';
import { LanguageSwitch, useTexts } from './LanguageContext';
import { setPassword } from './passwordLinks';
import { errorText } from './texts';

/** Maildeki bağlantının açtığı sayfa. Anahtar adres çubuğunda ve tarayıcı geçmişinde bırakılmaz. */
export function SetPasswordPage() {
  const { T } = useTexts();
  const navigate = useNavigate();
  const { token: LParam = '' } = useParams();
  const [token, setToken] = useState(LParam);
  const [next, setNext] = useState('');
  const [repeat, setRepeat] = useState('');
  const [done, setDone] = useState(false);
  const [error, setError] = useState<unknown>(null);
  const [busy, setBusy] = useState(false);
  const mismatch = repeat !== '' && next !== repeat;
  const expired = !token || (error instanceof ApiError && error.status === 410);

  useEffect(() => {
    if (!LParam) return;
    // Sayfa açıkken yeni bir bağlantıya tıklanırsa onun anahtarı kullanılır.
    setToken(LParam);
    setError(null);
    setDone(false);
    navigate('/password', { replace: true });
  }, [LParam, navigate]);

  async function handleSubmit(AEvent: FormEvent) {
    AEvent.preventDefault();
    if (busy || !next || next !== repeat) return;
    setError(null);
    setBusy(true);
    try {
      await setPassword(token, next);
      setDone(true);
    } catch (E) {
      setError(E);
    } finally {
      setNext('');
      setRepeat('');
      setBusy(false);
    }
  }

  return (
    <AuthLayout>
      <form className="card auth-card" onSubmit={handleSubmit} noValidate>
        <h1 className="subtitle">{T.setPasswordTitle}</h1>
        {done && <p role="status">{T.passwordSet}</p>}
        {!done && expired && (
          <>
            <div className="alert alert-critical" role="alert">
              {T.errorLinkExpired}
            </div>
            <Link className="portal-back" to="/password-link">
              {T.askNewLink}
            </Link>
          </>
        )}
        {!done && !expired && (
          <>
            <p className="muted">{T.passwordRules}</p>
            <label className="field">
              <span>{T.newPassword}</span>
              <input name="new" type="password" autoComplete="new-password" autoFocus value={next} onChange={(E) => setNext(E.target.value)} />
            </label>
            <label className="field">
              <span>{T.repeatPassword}</span>
              <input name="repeat" type="password" autoComplete="new-password" value={repeat} onChange={(E) => setRepeat(E.target.value)} />
            </label>
            {mismatch && <div className="alert alert-caution">{T.passwordMismatch}</div>}
            {error !== null && (
              <div className="alert alert-critical" role="alert">
                {errorText(error, T, 'setPassword')}
              </div>
            )}
            <button className="btn btn-accent" type="submit" disabled={busy || !next || next !== repeat}>
              {busy ? T.saving : T.setPassword}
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
