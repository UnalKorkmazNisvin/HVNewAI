import type { ReactNode } from 'react';
import { BrowserRouter, Navigate, Route, Routes, useLocation } from 'react-router';
import { AuthProvider, useAuth } from './auth/AuthContext';
import { AppLayout } from './components/AppLayout';
import { LoginPage } from './pages/LoginPage';
import { ChangePasswordPage } from './pages/ChangePasswordPage';
import { OperationsPage } from './pages/OperationsPage';
import { HomePage } from './pages/HomePage';
import { ModulePage } from './pages/ModulePage';
import { SessionPage } from './pages/SessionPage';
import { CatalogProvider } from './catalog/CatalogContext';
import { RealtimeProvider } from './realtime/RealtimeContext';

/** Oturum yoksa giriş ekranına; parola değişimi zorunluysa önce oraya yönlendirir. */
function RequireAuth({ children, allowPasswordChange = false }: { children: ReactNode; allowPasswordChange?: boolean }) {
  const { status, user } = useAuth();
  const location = useLocation();
  if (status === 'restoring') return <div className="splash muted">Loading session…</div>;
  if (status !== 'signedIn') return <Navigate to="/login" replace state={{ from: location.pathname }} />;
  if (user?.mustChangePassword && !allowPasswordChange) return <Navigate to="/change-password" replace />;
  return <>{children}</>;
}

export function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/login" element={<LoginPage />} />
          <Route
            path="/change-password"
            element={
              <RequireAuth allowPasswordChange>
                <ChangePasswordPage />
              </RequireAuth>
            }
          />
          <Route
            element={
              <RequireAuth>
                <CatalogProvider>
                  <RealtimeProvider>
                    <AppLayout />
                  </RealtimeProvider>
                </CatalogProvider>
              </RequireAuth>
            }
          >
            <Route path="/" element={<HomePage />} />
            <Route path="/module/:moduleId" element={<ModulePage />} />
            <Route path="/module/:moduleId/dashboard" element={<ModulePage dashboard />} />
            <Route path="/module/:moduleId/form/:formId" element={<ModulePage />} />
            <Route path="/session" element={<SessionPage />} />
            <Route path="/operations" element={<OperationsPage />} />
          </Route>
          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
}
