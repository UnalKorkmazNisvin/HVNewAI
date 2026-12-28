import type { ReactNode } from 'react';
import { HashRouter, Navigate, Route, Routes } from 'react-router';
import { AuthProvider, useAuth } from '../../src/auth/AuthContext';
import { LinkPage } from './LinkPage';
import { LoginPage } from './LoginPage';
import { PasswordPage } from './PasswordPage';
import { RequestsPage } from './RequestsPage';
import { SetPasswordPage } from './SetPasswordPage';
import { LanguageProvider, useTexts } from './LanguageContext';

function RequireAuth({ children, allowPasswordChange = false }: { children: ReactNode; allowPasswordChange?: boolean }) {
  const { status, user } = useAuth();
  const { T } = useTexts();
  if (status === 'restoring') return <div className="splash muted">{T.loading}</div>;
  if (status !== 'signedIn') return <Navigate to="/login" replace />;
  if (user?.mustChangePassword && !allowPasswordChange) return <Navigate to="/change-password" replace />;
  return <>{children}</>;
}

export function PortalApp() {
  return (
    <LanguageProvider>
      <AuthProvider>
        <HashRouter>
          <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route path="/password-link" element={<LinkPage />} />
            <Route path="/password/:token?" element={<SetPasswordPage />} />
            <Route
              path="/change-password"
              element={
                <RequireAuth allowPasswordChange>
                  <PasswordPage />
                </RequireAuth>
              }
            />
            <Route
              path="/"
              element={
                <RequireAuth>
                  <RequestsPage />
                </RequireAuth>
              }
            />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </HashRouter>
      </AuthProvider>
    </LanguageProvider>
  );
}
