import { useEffect } from 'react';
import { Link } from 'react-router';
import { useAuth } from '../auth/AuthContext';
import { useShell } from '../components/AppLayout';

/** Oturum bilgisi (masaüstü Other operations > Session). */
export function SessionPage() {
  const { user } = useAuth();
  const { setTitle } = useShell();
  useEffect(() => setTitle('Session'), [setTitle]);

  return (
    <>
      <h1 className="title">Session</h1>
      <section className="card session-card">
        <dl className="props">
          <dt>Name</dt>
          <dd>{user?.fullName || '—'}</dd>
          <dt>User name</dt>
          <dd>{user?.loginName}</dd>
          <dt>Language</dt>
          <dd>{user?.languageCode}</dd>
        </dl>
        <Link to="/change-password" className="btn">
          Change password
        </Link>
      </section>
    </>
  );
}
