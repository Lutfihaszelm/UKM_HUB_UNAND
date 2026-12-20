import { useEffect, useState } from 'react';
import { api, errorMessage } from '../../api.js';
import { useAuth } from '../../auth.jsx';
import {
  Alert,
  AppHint,
  Badge,
  Card,
  Empty,
  Field,
  ImageInput,
  LoadError,
  Loading,
  PageHeader,
} from '../../components/ui.jsx';
import { useManagedUkms } from '../../hooks.js';
import { MODUL_1 } from '../../modules.js';

function UkmForm({ ukm, isSuperadmin, onSaved }) {
  const [form, setForm] = useState({ name: '', description: '', contact: '', is_verified: false });
  const [logo, setLogo] = useState(null);
  const [banner, setBanner] = useState(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [fields, setFields] = useState({});

  useEffect(() => {
    setForm({
      name: ukm.name || '',
      description: ukm.description || '',
      contact: ukm.contact || '',
      is_verified: Boolean(ukm.is_verified),
    });
    setLogo(null);
    setBanner(null);
    setError('');
    setFields({});
  }, [ukm]);

  function update(key, value) {
    setForm((previous) => ({ ...previous, [key]: value }));
  }

  async function handleSubmit(event) {
    event.preventDefault();
    setBusy(true);
    setError('');
    setFields({});
    const data = new FormData();
    data.append('name', form.name.trim());
    data.append('description', form.description.trim());
    data.append('contact', form.contact.trim());
    if (isSuperadmin) data.append('is_verified', String(form.is_verified));
    if (logo) data.append('logo', logo);
    if (banner) data.append('banner', banner);
    try {
      await api.patch(`/admin/ukm/${ukm.id}`, data);
      const uploaded = [logo && 'logo', banner && 'banner'].filter(Boolean);
      const uploadText = uploaded.length > 0 ? ` Gambar ${uploaded.join(' dan ')} berhasil diunggah.` : '';
      onSaved(`Profil ${form.name.trim()} disimpan.${uploadText}`);
    } catch (err) {
      setError(errorMessage(err));
      setFields(err.fields || {});
    } finally {
      setBusy(false);
    }
  }

  return (
    <form className="form" onSubmit={handleSubmit}>
      <Alert type="error">{error}</Alert>
      <Field label="Nama UKM" required error={fields.name}>
        <input value={form.name} onChange={(event) => update('name', event.target.value)} required />
      </Field>
      <Field label="Deskripsi" error={fields.description}>
        <textarea rows={4} value={form.description} onChange={(event) => update('description', event.target.value)} />
      </Field>
      <Field label="Kontak" hint="Email, Instagram, atau nomor yang bisa dihubungi." error={fields.contact}>
        <input value={form.contact} onChange={(event) => update('contact', event.target.value)} />
      </Field>
      <div className="form-row">
        <ImageInput
          label="Logo (pilih untuk mengganti)"
          hint="Gambar maks 5 MB, tampil di kartu UKM dan postingan."
          error={fields.logo}
          currentUrl={ukm.logo_url || ''}
          file={logo}
          onChange={setLogo}
        />
        <ImageInput
          label="Banner (pilih untuk mengganti)"
          hint="Gambar maks 5 MB, tampil di atas halaman detail UKM."
          error={fields.banner}
          currentUrl={ukm.banner_url || ''}
          file={banner}
          onChange={setBanner}
        />
      </div>
      {isSuperadmin && (
        <label className="checkbox">
          <input
            type="checkbox"
            checked={form.is_verified}
            onChange={(event) => update('is_verified', event.target.checked)}
          />
          UKM terverifikasi (centang biru di aplikasi)
        </label>
      )}
      <div className="form-actions">
        <button type="submit" className="btn btn-primary" disabled={busy}>
          {busy ? 'Menyimpan...' : 'Simpan Profil'}
        </button>
      </div>
    </form>
  );
}

export default function UkmPage() {
  const { user } = useAuth();
  const ukms = useManagedUkms();
  const [selectedId, setSelectedId] = useState('');
  const [message, setMessage] = useState('');

  const list = ukms.data || [];
  const selected = list.find((ukm) => ukm.id === selectedId) || null;

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_1}
        title="Profil UKM"
        description="Ubah data UKM yang tampil di direktori Jelajahi UKM dan halaman detail UKM."
      />
      <AppHint>
        Nama, deskripsi, kontak, logo, dan banner langsung berubah di tab <strong>Jelajahi UKM</strong> dan
        halaman detail UKM. Tarik layar ke bawah di aplikasi untuk memuat ulang.
      </AppHint>
      <Alert type="success" onClose={() => setMessage('')}>{message}</Alert>

      {ukms.loading && <Loading />}
      {ukms.error && <LoadError message={ukms.error} onRetry={ukms.reload} />}
      {!ukms.loading && !ukms.error && list.length === 0 && <Empty>Belum ada UKM yang kamu kelola.</Empty>}

      <div className="ukm-grid">
        {list.map((ukm) => (
          <button
            type="button"
            key={ukm.id}
            className={`ukm-card${ukm.id === selectedId ? ' selected' : ''}`}
            onClick={() => setSelectedId(ukm.id)}
          >
            {ukm.logo_url ? <img src={ukm.logo_url} alt="" /> : <span className="logo-placeholder">{ukm.name[0]}</span>}
            <span className="ukm-card-body">
              <strong>{ukm.name}</strong>
              <span className="muted small">{ukm.follower_count ?? 0} pengikut</span>
              <span className="badge-row">
                {ukm.is_verified && <Badge tone="info">Terverifikasi</Badge>}
                {ukm.has_open_oprec && <Badge tone="success">Oprec dibuka</Badge>}
              </span>
            </span>
          </button>
        ))}
      </div>

      {selected && (
        <Card title={`Ubah profil: ${selected.name}`}>
          <UkmForm
            ukm={selected}
            isSuperadmin={user.is_superadmin}
            onSaved={(text) => {
              setMessage(text);
              ukms.reload();
            }}
          />
        </Card>
      )}
    </div>
  );
}
