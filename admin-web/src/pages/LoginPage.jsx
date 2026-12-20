import { useState } from 'react';
import { Navigate, useLocation, useNavigate } from 'react-router-dom';
import { API_BASE_URL, errorMessage } from '../api.js';
import { useAuth } from '../auth.jsx';
import { Alert, Field } from '../components/ui.jsx';

export default function LoginPage() {
  const { user, login, notice } = useAuth();
  const navigate = useNavigate();
  const location = useLocation();
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  if (user) return <Navigate to="/" replace />;

  async function handleSubmit(event) {
    event.preventDefault();
    setBusy(true);
    setError('');
    try {
      await login(identifier.trim(), password);
      const target = (location.state && location.state.from) || '/';
      navigate(target, { replace: true });
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="login-page">
      <form className="login-card" onSubmit={handleSubmit}>
        <div className="brand brand-center">
          <span className="brand-mark">U</span>
          <div>
            <strong>UKM Hub Unand</strong>
            <span>Website Admin Pengurus UKM</span>
          </div>
        </div>
        <Alert type="info">{notice}</Alert>
        <Alert type="error">{error}</Alert>
        <Field label="NIM atau email" required>
          <input
            value={identifier}
            onChange={(event) => setIdentifier(event.target.value)}
            autoComplete="username"
            required
          />
        </Field>
        <Field label="Kata sandi" required>
          <input
            type="password"
            value={password}
            onChange={(event) => setPassword(event.target.value)}
            autoComplete="current-password"
            required
          />
        </Field>
        <button type="submit" className="btn btn-primary btn-block" disabled={busy}>
          {busy ? 'Masuk...' : 'Masuk'}
        </button>
        <p className="muted small">
          Gunakan akun pengurus UKM atau superadmin. Server: <code>{API_BASE_URL}</code>
        </p>
      </form>
    </div>
  );
}
