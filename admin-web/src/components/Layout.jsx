import { useState } from 'react';
import { NavLink, Outlet } from 'react-router-dom';
import { useAuth } from '../auth.jsx';
import { NAV_SECTIONS } from '../modules.js';

function roleText(user) {
  if (user.is_superadmin) return 'Superadmin (semua UKM)';
  const names = (user.managed_ukm || []).map((ukm) => ukm.name);
  return `Pengurus: ${names.join(', ')}`;
}

export default function Layout() {
  const { user, logout } = useAuth();
  const [menuOpen, setMenuOpen] = useState(false);

  return (
    <div className="shell">
      <aside className={`sidebar${menuOpen ? ' open' : ''}`}>
        <div className="brand">
          <span className="brand-mark">U</span>
          <div>
            <strong>UKM Hub Unand</strong>
            <span>Website Admin</span>
          </div>
        </div>
        <nav onClick={() => setMenuOpen(false)}>
          <NavLink to="/" end className="nav-link">
            Beranda
          </NavLink>
          {NAV_SECTIONS.map((section) => (
            <div key={section.module.id} className="nav-section">
              <span className={`nav-title module-${section.module.id}`}>{section.module.label}</span>
              {section.links.map((link) => (
                <NavLink key={link.to} to={link.to} className="nav-link">
                  {link.label}
                </NavLink>
              ))}
            </div>
          ))}
        </nav>
      </aside>

      <div className="main">
        <div className="topbar">
          <button type="button" className="btn btn-small menu-button" onClick={() => setMenuOpen((open) => !open)}>
            Menu
          </button>
          <div className="user-box">
            <div>
              <strong>{user.nama}</strong>
              <span>{roleText(user)}</span>
            </div>
            <button type="button" className="btn btn-small" onClick={() => logout()}>
              Keluar
            </button>
          </div>
        </div>
        <main className="content">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
