import { lazy, Suspense } from 'react';
import { Navigate, Route, Routes } from 'react-router-dom';

import { LandingPage } from '../features/onboarding/pages/LandingPage.jsx';
import { useI18n } from './providers/I18nProvider.jsx';
import { useSession } from './providers/SessionProvider.jsx';

function lazyPage(load, exportName) {
  return lazy(() => load().then((module) => ({ default: module[exportName] })));
}

const DownloadPage = lazyPage(() => import('../features/onboarding/pages/DownloadPage.jsx'), 'DownloadPage');
const PublicProfilePage = lazyPage(() => import('../features/onboarding/pages/PublicProfilePage.jsx'), 'PublicProfilePage');
const NewsPage = lazyPage(() => import('../features/onboarding/pages/NewsPage.jsx'), 'NewsPage');
const NewsArticlePage = lazyPage(() => import('../features/onboarding/pages/NewsArticlePage.jsx'), 'NewsArticlePage');
const PrivacyPolicyPage = lazyPage(() => import('../features/legal/pages/PrivacyPolicyPage.jsx'), 'PrivacyPolicyPage');
const TermsPage = lazyPage(() => import('../features/legal/pages/TermsPage.jsx'), 'TermsPage');
const SubscriptionPreviewPage = lazyPage(() => import('../features/subscription/pages/SubscriptionPreviewPage.jsx'), 'SubscriptionPreviewPage');
const AdminPage = lazyPage(() => import('../features/admin/pages/AdminPage.jsx'), 'AdminPage');
const AdminLoginPage = lazyPage(() => import('../features/admin/pages/AdminLoginPage.jsx'), 'AdminLoginPage');

function RouteLoader() {
  const { t } = useI18n();

  return (
    <main className="public-page ara-page ara-route-loading" aria-busy="true">
      <p role="status" aria-live="polite">{t('common.loading')}</p>
    </main>
  );
}

function AdminRoute() {
  const { session, isSessionLoading } = useSession();

  if (isSessionLoading) return <RouteLoader />;
  return session.user?.is_official ? <AdminPage /> : <Navigate to="/admin/login" replace />;
}


export function App() {
  return (
    <Suspense fallback={<RouteLoader />}>
      <Routes>
        <Route path="/" element={<LandingPage />} />
        <Route path="/download" element={<DownloadPage />} />
        <Route path="/u/:username" element={<PublicProfilePage />} />
        <Route path="/news" element={<NewsPage />} />
        <Route path="/news/:slug" element={<NewsArticlePage />} />
        <Route path="/subscription" element={<SubscriptionPreviewPage />} />
        <Route path="/privacy" element={<PrivacyPolicyPage />} />
        <Route path="/terms" element={<TermsPage />} />
        <Route path="/admin/login" element={<AdminLoginPage />} />
        <Route path="/admin" element={<AdminRoute />} />
        <Route path="/app/*" element={<Navigate to="/" replace />} />
        <Route path="/login/*" element={<Navigate to="/" replace />} />
        <Route path="/register/*" element={<Navigate to="/" replace />} />
        <Route path="/password-recovery/*" element={<Navigate to="/" replace />} />
        <Route path="/onboarding/*" element={<Navigate to="/" replace />} />
        <Route path="/region/*" element={<Navigate to="/" replace />} />
        <Route path="/legal/acceptance" element={<Navigate to="/" replace />} />
        <Route path="/presentation" element={<Navigate to="/" replace />} />
        <Route path="/messenger" element={<Navigate to="/" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Suspense>
  );
}
