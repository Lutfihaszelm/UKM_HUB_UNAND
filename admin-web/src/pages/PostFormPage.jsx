import { useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { api, errorMessage } from '../api.js';
import {
  Alert,
  AppHint,
  Card,
  Field,
  ImageInput,
  LoadError,
  Loading,
  PageHeader,
  UkmSelect,
} from '../components/ui.jsx';
import { ACCEPT_LABELS, CATEGORY_LABELS, fromLocalInput, linesToList, toLocalInput } from '../format.js';
import { useManagedUkms } from '../hooks.js';
import { MODUL_1, MODUL_3 } from '../modules.js';

const POST_CATEGORIES = ['event', 'lomba', 'prestasi', 'pengumuman'];

const EMPTY_FORM = {
  ukm_id: '',
  category: 'event',
  badge: '',
  title: '',
  description: '',
  content: '',
  location: '',
  tags: '',
  published_at: '',
  open_at: '',
  close_at: '',
  requirements: '',
  terms: '',
};

const DEFAULT_SLOTS = [{ label: 'KTM', accept: 'image', is_required: true }];

function formFromPost(post) {
  const oprec = post.oprec || {};
  return {
    ukm_id: (post.ukm && post.ukm.id) || '',
    category: post.category,
    badge: post.badge || '',
    title: post.title || '',
    description: post.description || '',
    content: post.content || '',
    location: post.location || '',
    tags: (post.tags || []).join(', '),
    published_at: toLocalInput(post.published_at),
    open_at: toLocalInput(oprec.open_at),
    close_at: toLocalInput(oprec.close_at),
    requirements: (oprec.requirements || []).join('\n'),
    terms: (oprec.terms || []).join('\n'),
  };
}

function SlotEditor({ slots, onChange }) {
  function update(index, key, value) {
    onChange(slots.map((slot, i) => (i === index ? { ...slot, [key]: value } : slot)));
  }
  return (
    <div className="slot-list">
      {slots.map((slot, index) => (
        <div className="slot-row" key={index}>
          <input
            placeholder="Nama berkas, mis. Pas Foto"
            value={slot.label}
            onChange={(event) => update(index, 'label', event.target.value)}
          />
          <select value={slot.accept} onChange={(event) => update(index, 'accept', event.target.value)}>
            {Object.entries(ACCEPT_LABELS).map(([value, label]) => (
              <option key={value} value={value}>
                {label}
              </option>
            ))}
          </select>
          <label className="checkbox">
            <input
              type="checkbox"
              checked={slot.is_required}
              onChange={(event) => update(index, 'is_required', event.target.checked)}
            />
            Wajib
          </label>
          <button
            type="button"
            className="btn btn-small btn-danger"
            onClick={() => onChange(slots.filter((_, i) => i !== index))}
          >
            Hapus
          </button>
        </div>
      ))}
      <button
        type="button"
        className="btn btn-small"
        onClick={() => onChange([...slots, { label: '', accept: 'pdf', is_required: true }])}
      >
        Tambah slot berkas
      </button>
    </div>
  );
}

export default function PostFormPage({ kind }) {
  const { id } = useParams();
  const navigate = useNavigate();
  const isOprec = kind === 'oprec';
  const isEdit = Boolean(id);
  const module = isOprec ? MODUL_3 : MODUL_1;
  const listPath = isOprec ? '/modul-3/oprec' : '/modul-1/postingan';

  const ukms = useManagedUkms();
  const [form, setForm] = useState({ ...EMPTY_FORM, category: isOprec ? 'oprec' : 'event' });
  const [slots, setSlots] = useState(DEFAULT_SLOTS);
  const [existingSlots, setExistingSlots] = useState([]);
  const [currentImages, setCurrentImages] = useState({ banner: '', poster: '' });
  const [banner, setBanner] = useState(null);
  const [poster, setPoster] = useState(null);
  const [attachments, setAttachments] = useState([]);
  const [loading, setLoading] = useState(isEdit);
  const [loadError, setLoadError] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [fields, setFields] = useState({});

  useEffect(() => {
    if (!isEdit) return;
    let active = true;
    setLoading(true);
    api
      .get(`/posts/${id}`)
      .then((res) => {
        if (!active) return;
        setForm(formFromPost(res.data));
        setExistingSlots((res.data.oprec && res.data.oprec.required_files) || []);
        setCurrentImages({
          banner: res.data.banner_url || '',
          poster: (res.data.oprec && res.data.oprec.poster_url) || '',
        });
        setLoadError('');
      })
      .catch((err) => {
        if (!active) return;
        setLoadError(
          err.status === 404
            ? 'Postingan ini belum tayang (terjadwal), jadi belum bisa dibuka untuk diubah. Tunggu sampai waktu tayangnya, atau hapus lalu buat ulang.'
            : errorMessage(err),
        );
      })
      .finally(() => active && setLoading(false));
    return () => {
      active = false;
    };
  }, [id, isEdit]);

  useEffect(() => {
    if (!isEdit && !form.ukm_id && ukms.data && ukms.data.length === 1) {
      setForm((previous) => ({ ...previous, ukm_id: ukms.data[0].id }));
    }
  }, [ukms.data, isEdit, form.ukm_id]);

  function update(key, value) {
    setForm((previous) => ({ ...previous, [key]: value }));
  }

  function buildFormData() {
    const data = new FormData();
    if (!isEdit) {
      data.append('ukm_id', form.ukm_id);
      data.append('category', isOprec ? 'oprec' : form.category);
    }
    data.append('title', form.title.trim());
    data.append('description', form.description.trim());
    data.append('content', form.content.trim());
    data.append('badge', form.badge.trim());
    data.append('location', form.location.trim());
    data.append(
      'tags',
      JSON.stringify(
        form.tags
          .split(',')
          .map((tag) => tag.trim())
          .filter(Boolean),
      ),
    );
    const publishedAt = fromLocalInput(form.published_at);
    if (publishedAt) data.append('published_at', publishedAt);
    if (banner) data.append('banner', banner);
    if (!isEdit) attachments.forEach((file) => data.append('attachments', file));

    if (isOprec) {
      data.append('open_at', fromLocalInput(form.open_at));
      data.append('close_at', fromLocalInput(form.close_at));
      data.append('requirements', JSON.stringify(linesToList(form.requirements)));
      data.append('terms', JSON.stringify(linesToList(form.terms)));
      if (poster) data.append('poster', poster);
      if (!isEdit) {
        const cleanSlots = slots
          .map((slot) => ({ ...slot, label: slot.label.trim() }))
          .filter((slot) => slot.label);
        data.append('required_files', JSON.stringify(cleanSlots));
      }
    }
    return data;
  }

  async function handleSubmit(event) {
    event.preventDefault();
    setError('');
    setFields({});
    if (!isEdit && !form.ukm_id) {
      setFields({ ukm_id: 'Pilih UKM terlebih dahulu' });
      return;
    }
    setBusy(true);
    try {
      if (isEdit) {
        await api.patch(`/admin/posts/${id}`, buildFormData());
      } else {
        await api.post('/admin/posts', buildFormData());
      }
      const what = isOprec ? 'Oprec' : 'Postingan';
      const uploaded = [banner && 'banner', isOprec && poster && 'poster'].filter(Boolean);
      const uploadText = uploaded.length > 0 ? ` Gambar ${uploaded.join(' dan ')} berhasil diunggah.` : '';
      navigate(listPath, {
        state: {
          flash: `${what} "${form.title.trim()}" ${isEdit ? 'diperbarui' : 'disimpan'}.${uploadText}`,
        },
      });
    } catch (err) {
      setError(errorMessage(err));
      setFields(err.fields || {});
    } finally {
      setBusy(false);
    }
  }

  const title = isOprec
    ? isEdit
      ? 'Ubah Oprec'
      : 'Buat Oprec Baru'
    : isEdit
      ? 'Ubah Postingan'
      : 'Buat Postingan Baru';

  if (loading) return <Loading />;
  if (loadError) {
    return (
      <div className="stack">
        <PageHeader module={module} title={title} />
        <LoadError message={loadError} />
        <Link className="btn" to={listPath}>
          Kembali
        </Link>
      </div>
    );
  }

  return (
    <div className="stack">
      <PageHeader
        module={module}
        title={title}
        actions={
          <Link className="btn" to={listPath}>
            Kembali
          </Link>
        }
      />
      <AppHint>
        {isOprec ? (
          <>
            Oprec tampil di tab <strong>Open Recruitment</strong> mulai waktu buka. Syarat, S&K, dan slot berkas
            muncul di halaman detail oprec dan form pendaftaran. {!isEdit && 'Follower UKM juga menerima notifikasi postingan baru.'}
          </>
        ) : (
          <>
            Postingan tampil di feed <strong>Home</strong> dan detail UKM.{' '}
            {!isEdit && 'Saat disimpan, follower UKM menerima notifikasi "memposting kabar baru" (Modul 1).'}
          </>
        )}
      </AppHint>
      <Alert type="error">{error}</Alert>

      <form className="form" onSubmit={handleSubmit}>
        <Card title="Informasi postingan">
          <div className="form-row">
            <Field label="UKM" required error={fields.ukm_id}>
              <UkmSelect
                ukms={ukms.data || []}
                value={form.ukm_id}
                onChange={(value) => update('ukm_id', value)}
                disabled={isEdit}
              />
            </Field>
            {!isOprec && (
              <Field label="Kategori" required error={fields.category}>
                <select
                  value={form.category}
                  onChange={(event) => update('category', event.target.value)}
                  disabled={isEdit}
                >
                  {POST_CATEGORIES.map((value) => (
                    <option key={value} value={value}>
                      {CATEGORY_LABELS[value]}
                    </option>
                  ))}
                </select>
              </Field>
            )}
          </div>
          <Field label="Judul" required error={fields.title} hint="Maksimal 200 karakter.">
            <input value={form.title} maxLength={200} onChange={(event) => update('title', event.target.value)} required />
          </Field>
          <Field label="Ringkasan" required error={fields.description} hint="Tampil di kartu feed. Maksimal 500 karakter.">
            <textarea
              rows={2}
              maxLength={500}
              value={form.description}
              onChange={(event) => update('description', event.target.value)}
              required
            />
          </Field>
          <Field label="Isi lengkap" required error={fields.content}>
            <textarea rows={6} value={form.content} onChange={(event) => update('content', event.target.value)} required />
          </Field>
          <div className="form-row">
            <Field label="Badge" hint='Label kecil, mis. "Event Nasional". Maks 50 karakter.' error={fields.badge}>
              <input value={form.badge} maxLength={50} onChange={(event) => update('badge', event.target.value)} />
            </Field>
            <Field label="Lokasi" error={fields.location}>
              <input value={form.location} maxLength={150} onChange={(event) => update('location', event.target.value)} />
            </Field>
          </div>
          <div className="form-row">
            <Field label="Tag" hint="Pisahkan dengan koma, mis. #Lomba, #Teknologi" error={fields.tags}>
              <input value={form.tags} onChange={(event) => update('tags', event.target.value)} />
            </Field>
            <Field
              label="Waktu tayang"
              hint="Kosongkan untuk tayang sekarang. Isi waktu nanti untuk postingan terjadwal."
              error={fields.published_at}
            >
              <input
                type="datetime-local"
                value={form.published_at}
                onChange={(event) => update('published_at', event.target.value)}
              />
            </Field>
          </div>
          <div className="form-row">
            <ImageInput
              label={isEdit ? 'Banner (pilih untuk mengganti)' : 'Banner'}
              hint="Gambar maks 5 MB, tampil di kartu feed dan detail postingan."
              error={fields.banner}
              currentUrl={currentImages.banner}
              file={banner}
              onChange={setBanner}
            />
            {!isEdit && (
              <Field label="Lampiran" hint="Boleh lebih dari satu, maks 10 MB per berkas." error={fields.attachments}>
                <input type="file" multiple onChange={(event) => setAttachments(Array.from(event.target.files))} />
              </Field>
            )}
          </div>
        </Card>

        {isOprec && (
          <Card title="Detail open recruitment">
            <div className="form-row">
              <Field label="Dibuka" required error={fields.open_at}>
                <input
                  type="datetime-local"
                  value={form.open_at}
                  onChange={(event) => update('open_at', event.target.value)}
                  required
                />
              </Field>
              <Field label="Ditutup" required error={fields.close_at} hint="Harus setelah waktu dibuka.">
                <input
                  type="datetime-local"
                  value={form.close_at}
                  onChange={(event) => update('close_at', event.target.value)}
                  required
                />
              </Field>
            </div>
            <ImageInput
              label={isEdit ? 'Poster (pilih untuk mengganti)' : 'Poster'}
              hint="Gambar maks 5 MB, tampil di atas halaman detail oprec."
              error={fields.poster}
              currentUrl={currentImages.poster}
              file={poster}
              onChange={setPoster}
            />
            <Field label="Syarat pendaftaran" hint="Satu syarat per baris." error={fields.requirements}>
              <textarea rows={4} value={form.requirements} onChange={(event) => update('requirements', event.target.value)} />
            </Field>
            <Field label="Syarat dan ketentuan" hint="Satu poin per baris." error={fields.terms}>
              <textarea rows={4} value={form.terms} onChange={(event) => update('terms', event.target.value)} />
            </Field>
            <div className="field">
              <span className="field-label">Slot berkas pendaftaran</span>
              {isEdit ? (
                <>
                  <ul className="plain-list">
                    {existingSlots.map((slot) => (
                      <li key={slot.id}>
                        {slot.label} · {ACCEPT_LABELS[slot.accept] || slot.accept} ·{' '}
                        {slot.is_required ? 'wajib' : 'opsional'}
                      </li>
                    ))}
                  </ul>
                  <span className="field-hint">
                    Slot berkas tidak diubah dari halaman ini, supaya berkas pendaftar yang sudah masuk tetap aman.
                  </span>
                </>
              ) : (
                <>
                  <SlotEditor slots={slots} onChange={setSlots} />
                  <span className="field-hint">
                    Satu slot = satu berkas yang diunggah pendaftar (maks 2 MB per berkas).
                  </span>
                  {fields.required_files && <span className="field-message">{fields.required_files}</span>}
                </>
              )}
            </div>
          </Card>
        )}

        <div className="form-actions">
          <Link className="btn" to={listPath}>
            Batal
          </Link>
          <button type="submit" className="btn btn-primary" disabled={busy}>
            {busy ? 'Menyimpan...' : isEdit ? 'Simpan Perubahan' : 'Simpan'}
          </button>
        </div>
      </form>
    </div>
  );
}
