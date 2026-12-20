import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { api, errorMessage } from '../../api.js';
import { Alert, AppHint, Card, Field, LoadError, Loading, PageHeader, StatusBadge } from '../../components/ui.jsx';
import { NEXT_STATUSES, STATUS_LABELS, formatDateTime, formatSize, whatsappLink } from '../../format.js';
import { useLoad } from '../../hooks.js';
import { MODUL_3 } from '../../modules.js';

function StatusForm({ registration, onChanged }) {
  const options = NEXT_STATUSES[registration.status] || [];
  const [status, setStatus] = useState(options[0] || '');
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    setStatus((NEXT_STATUSES[registration.status] || [])[0] || '');
    setNote('');
  }, [registration.status]);

  if (options.length === 0) {
    return (
      <p className="muted">
        Status <strong>{STATUS_LABELS[registration.status]}</strong> adalah status akhir, jadi tidak bisa diubah lagi.
      </p>
    );
  }

  async function handleSubmit(event) {
    event.preventDefault();
    setBusy(true);
    setError('');
    try {
      await api.patch(`/admin/registrations/${registration.id}/status`, {
        status,
        note: note.trim() || undefined,
      });
      onChanged(
        `Status diubah menjadi ${STATUS_LABELS[status]}. Notifikasi "Status pendaftaran berubah" dikirim ke HP ${registration.full_name} (biasanya 5 sampai 10 detik).`,
      );
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <form className="form" onSubmit={handleSubmit}>
      <Alert type="error">{error}</Alert>
      <Field label="Status baru" required hint="Hanya perpindahan yang diizinkan aturan oprec yang ditampilkan.">
        <select value={status} onChange={(event) => setStatus(event.target.value)}>
          {options.map((value) => (
            <option key={value} value={value}>
              {STATUS_LABELS[value]}
            </option>
          ))}
        </select>
      </Field>
      <Field label="Catatan untuk pendaftar" hint="Opsional. Tampil di aplikasi dan ikut di isi notifikasi, mis. jadwal wawancara.">
        <textarea rows={3} value={note} onChange={(event) => setNote(event.target.value)} />
      </Field>
      <div className="form-actions">
        <button type="submit" className="btn btn-primary" disabled={busy}>
          {busy ? 'Menyimpan...' : 'Ubah Status & Kirim Notifikasi'}
        </button>
      </div>
    </form>
  );
}

export default function RegistrationDetailPage() {
  const { id } = useParams();
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');
  const detail = useLoad(() => api.get(`/admin/registrations/${id}`).then((res) => res.data), [id]);

  async function download(file) {
    setError('');
    try {
      const blob = await api.blob(`/admin/registrations/${id}/files/${file.id}`);
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = file.name || 'berkas';
      document.body.appendChild(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(url), 10000);
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  const registration = detail.data;
  const user = (registration && registration.user) || {};
  const post = (registration && registration.post) || null;

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_3}
        title="Detail Pendaftar"
        description={post ? `${post.ukm_name} · ${post.title}` : undefined}
        actions={
          registration && (
            <Link className="btn" to={`/modul-3/oprec/${registration.post_id}/pendaftar`}>
              Kembali ke daftar pendaftar
            </Link>
          )
        }
      />
      <AppHint>
        Status baru dan catatannya langsung tampil di <strong>Pendaftaran Saya</strong> dan garis waktu Detail
        Pendaftaran di HP pendaftar. Notifikasinya bila ditekan membuka Detail Pendaftaran.
      </AppHint>
      <Alert type="success" onClose={() => setMessage('')}>{message}</Alert>
      <Alert type="error" onClose={() => setError('')}>{error}</Alert>

      {detail.loading && <Loading />}
      {detail.error && <LoadError message={detail.error} onRetry={detail.reload} />}

      {registration && (
        <div className="detail-grid">
          <div className="stack">
            <Card title="Data pendaftar" actions={<StatusBadge status={registration.status} />}>
              <dl className="data-list">
                <dt>Nama</dt>
                <dd>{registration.full_name}</dd>
                <dt>NIM</dt>
                <dd>{registration.nim}</dd>
                <dt>Program studi</dt>
                <dd>{registration.prodi}</dd>
                <dt>WhatsApp</dt>
                <dd>
                  <a href={whatsappLink(registration.whatsapp)} target="_blank" rel="noreferrer">
                    {registration.whatsapp}
                  </a>
                </dd>
                <dt>Akun</dt>
                <dd>
                  {user.nama} · {user.email}
                </dd>
                <dt>Dikirim</dt>
                <dd>{formatDateTime(registration.submitted_at)}</dd>
              </dl>
              <h3>Motivasi</h3>
              <p className="pre-line">{registration.motivation}</p>
            </Card>

            <Card title="Berkas">
              {(registration.files || []).length === 0 && <p className="muted">Tidak ada berkas.</p>}
              <ul className="file-list">
                {(registration.files || []).map((file) => (
                  <li key={file.id}>
                    <div>
                      <strong>{file.label}</strong>
                      <span className="muted small">
                        {file.name} · {formatSize(file.size_bytes)}
                      </span>
                    </div>
                    <button type="button" className="btn btn-small" onClick={() => download(file)}>
                      Unduh
                    </button>
                  </li>
                ))}
              </ul>
            </Card>
          </div>

          <div className="stack">
            <Card title="Ubah status">
              <StatusForm
                registration={registration}
                onChanged={(text) => {
                  setMessage(text);
                  detail.reload();
                }}
              />
            </Card>

            <Card title="Riwayat status">
              <ol className="timeline">
                {(registration.history || []).map((item, index) => (
                  <li key={`${item.changed_at}-${index}`}>
                    <div>
                      {item.from_status ? (
                        <>
                          {STATUS_LABELS[item.from_status]} → <strong>{STATUS_LABELS[item.to_status]}</strong>
                        </>
                      ) : (
                        <strong>{STATUS_LABELS[item.to_status]}</strong>
                      )}
                    </div>
                    <span className="muted small">{formatDateTime(item.changed_at)}</span>
                    {item.note && <p className="note">{item.note}</p>}
                  </li>
                ))}
              </ol>
            </Card>
          </div>
        </div>
      )}
    </div>
  );
}
