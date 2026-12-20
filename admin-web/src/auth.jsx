import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { api, clearSession, loadUser, saveSession, setUnauthorizedHandler } from './api.js';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(() => loadUser());
  const [notice, setNotice] = useState('');

  const logout = useCallback((message = '') => {
    clearSession();
    setUser(null);
    setNotice(message);
  }, []);

  useEffect(() => {
    setUnauthorizedHandler((message) => logout(message));
    return () => setUnauthorizedHandler(null);
  }, [logout]);

  const login = useCallback(async (identifier, password) => {
    const response = await api.post('/auth/login', { identifier, password });
    const { token, user: loggedIn } = response.data;
    const managed = loggedIn.managed_ukm || [];
    if (!loggedIn.is_superadmin && managed.length === 0) {
      throw new Error('Akun ini bukan pengurus UKM. Masuk dengan akun pengurus atau superadmin.');
    }
    saveSession(token, loggedIn);
    setUser(loggedIn);
    setNotice('');
  }, []);

  const value = useMemo(() => ({ user, login, logout, notice }), [user, login, logout, notice]);
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  return useContext(AuthContext);
}
