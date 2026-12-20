import { Navigate, Route, Routes, useLocation } from 'react-router-dom';
import { useAuth } from './auth.jsx';
import Layout from './components/Layout.jsx';
import LoginPage from './pages/LoginPage.jsx';
import HomePage from './pages/HomePage.jsx';
import UkmPage from './pages/modul1/UkmPage.jsx';
import PostsPage from './pages/modul1/PostsPage.jsx';
import PostFormPage from './pages/PostFormPage.jsx';
import CommentsPage from './pages/modul2/CommentsPage.jsx';
import ReportsPage from './pages/modul2/ReportsPage.jsx';
import OprecPage from './pages/modul3/OprecPage.jsx';
import RegistrationsPage from './pages/modul3/RegistrationsPage.jsx';
import RegistrationDetailPage from './pages/modul3/RegistrationDetailPage.jsx';
import NotificationsPage from './pages/NotificationsPage.jsx';

function RequireAuth({ children }) {
  const { user } = useAuth();
  const location = useLocation();
  if (!user) return <Navigate to="/login" replace state={{ from: location.pathname }} />;
  return children;
}

export default function App() {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />
      <Route
        element={
          <RequireAuth>
            <Layout />
          </RequireAuth>
        }
      >
        <Route index element={<HomePage />} />
        <Route path="modul-1/ukm" element={<UkmPage />} />
        <Route path="modul-1/postingan" element={<PostsPage />} />
        <Route path="modul-1/postingan/baru" element={<PostFormPage kind="post" />} />
        <Route path="modul-1/postingan/:id/ubah" element={<PostFormPage kind="post" />} />
        <Route path="modul-2/komentar" element={<CommentsPage />} />
        <Route path="modul-2/laporan" element={<ReportsPage />} />
        <Route path="modul-3/oprec" element={<OprecPage />} />
        <Route path="modul-3/oprec/baru" element={<PostFormPage kind="oprec" />} />
        <Route path="modul-3/oprec/:id/ubah" element={<PostFormPage kind="oprec" />} />
        <Route path="modul-3/oprec/:postId/pendaftar" element={<RegistrationsPage />} />
        <Route path="modul-3/pendaftar/:id" element={<RegistrationDetailPage />} />
        <Route path="notifikasi" element={<NotificationsPage />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
