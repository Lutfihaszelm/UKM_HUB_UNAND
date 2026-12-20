import { useEffect, useRef, useState } from 'react';
import { STATUS_LABELS, formatSize } from '../format.js';

const MAX_IMAGE_BYTES = 5 * 1024 * 1024;

export function ImageInput({ label, hint, error, currentUrl, file, onChange }) {
  const inputRef = useRef(null);
  const [previewUrl, setPreviewUrl] = useState('');
  const [localError, setLocalError] = useState('');

  useEffect(() => {
    if (!file) {
      setPreviewUrl('');
      return undefined;
    }
    const url = URL.createObjectURL(file);
    setPreviewUrl(url);
    return () => URL.revokeObjectURL(url);
  }, [file]);

  function handleChange(event) {
    const picked = event.target.files[0] || null;
    setLocalError('');
    if (picked && !picked.type.startsWith('image/')) {
      setLocalError('Berkas harus berupa gambar (JPG, PNG, atau WebP).');
      event.target.value = '';
      onChange(null);
      return;
    }
    if (picked && picked.size > MAX_IMAGE_BYTES) {
      setLocalError(`Ukuran gambar ${formatSize(picked.size)}, maksimal 5 MB.`);
      event.target.value = '';
      onChange(null);
      return;
    }
    onChange(picked);
  }

  function cancel() {
    if (inputRef.current) inputRef.current.value = '';
    setLocalError('');
    onChange(null);
  }

  const shownUrl = previewUrl || currentUrl;

  return (
    <div className={`field${error || localError ? ' field-error' : ''}`}>
      <span className="field-label">{label}</span>
      <div className="image-input">
        <div className="image-preview">
          {shownUrl ? <img src={shownUrl} alt="" /> : <span className="muted small">Belum ada gambar</span>}
        </div>
        <div className="image-input-body">
          {file ? (
            <span className="image-status image-status-new">
              Gambar baru dipilih: <strong>{file.name}</strong> ({formatSize(file.size)}). Akan diunggah saat
              disimpan.
            </span>
          ) : (
            <span className="image-status">{currentUrl ? 'Gambar saat ini.' : 'Belum ada gambar terpasang.'}</span>
          )}
          <input ref={inputRef} type="file" accept="image/*" onChange={handleChange} />
          {file && (
            <button type="button" className="btn btn-small" onClick={cancel}>
              Batal ganti
            </button>
          )}
        </div>
      </div>
      {hint && !error && !localError && <span className="field-hint">{hint}</span>}
      {(localError || error) && <span className="field-message">{localError || error}</span>}
    </div>
  );
}

export function PageHeader({ module, title, description, actions }) {
  return (
    <header className="page-header">
      <div>
        {module && <span className={`module-tag module-${module.id}`}>{module.label}</span>}
        <h1>{title}</h1>
        {description && <p className="muted">{description}</p>}
      </div>
      {actions && <div className="page-actions">{actions}</div>}
    </header>
  );
}

export function AppHint({ title = 'Yang terjadi di aplikasi mobile', children }) {
  return (
    <aside className="app-hint">
      <strong>{title}</strong>
      <div>{children}</div>
    </aside>
  );
}

export function Alert({ type = 'info', children, onClose }) {
  if (!children) return null;
  return (
    <div className={`alert alert-${type}`} role={type === 'error' ? 'alert' : 'status'}>
      <span>{children}</span>
      {onClose && (
        <button type="button" className="alert-close" onClick={onClose} aria-label="Tutup">
          ×
        </button>
      )}
    </div>
  );
}

export function Loading({ text = 'Memuat data...' }) {
  return <p className="loading">{text}</p>;
}

export function LoadError({ message, onRetry }) {
  return (
    <div className="alert alert-error">
      <span>{message}</span>
      {onRetry && (
        <button type="button" className="btn btn-small" onClick={onRetry}>
          Coba lagi
        </button>
      )}
    </div>
  );
}

export function Empty({ children }) {
  return <p className="empty">{children}</p>;
}

export function Card({ title, children, actions }) {
  return (
    <section className="card">
      {(title || actions) && (
        <div className="card-head">
          {title && <h2>{title}</h2>}
          {actions}
        </div>
      )}
      {children}
    </section>
  );
}

export function Field({ label, hint, error, required, children }) {
  return (
    <label className={`field${error ? ' field-error' : ''}`}>
      <span className="field-label">
        {label}
        {required && <span className="required"> *</span>}
      </span>
      {children}
      {hint && !error && <span className="field-hint">{hint}</span>}
      {error && <span className="field-message">{error}</span>}
    </label>
  );
}

export function StatusBadge({ status }) {
  return <span className={`badge status-${status}`}>{STATUS_LABELS[status] || status}</span>;
}

export function Badge({ tone = 'muted', children }) {
  return <span className={`badge tone-${tone}`}>{children}</span>;
}

export function UkmSelect({ ukms, value, onChange, allowAll = false, disabled = false }) {
  return (
    <select value={value} onChange={(event) => onChange(event.target.value)} disabled={disabled}>
      {allowAll && <option value="">Semua UKM yang saya kelola</option>}
      {!allowAll && <option value="">Pilih UKM</option>}
      {ukms.map((ukm) => (
        <option key={ukm.id} value={ukm.id}>
          {ukm.name}
        </option>
      ))}
    </select>
  );
}

export function Pagination({ page, limit, total, onPage }) {
  const pages = Math.max(1, Math.ceil((total || 0) / limit));
  if (pages <= 1) return null;
  return (
    <div className="pagination">
      <button type="button" className="btn btn-small" disabled={page <= 1} onClick={() => onPage(page - 1)}>
        Sebelumnya
      </button>
      <span>
        Halaman {page} dari {pages}
      </span>
      <button
        type="button"
        className="btn btn-small"
        disabled={page >= pages}
        onClick={() => onPage(page + 1)}
      >
        Berikutnya
      </button>
    </div>
  );
}
