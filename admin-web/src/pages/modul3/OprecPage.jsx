import { useState } from 'react';
import { Link } from 'react-router-dom';
import { api, errorMessage } from '../../api.js';
import {
  Alert,
  AppHint,
  Badge,
  Card,
  Empty,
  LoadError,
  Loading,
  PageHeader,
  Pagination,
  UkmSelect,
} from '../../components/ui.jsx';
import { formatDateTime, oprecPhase } from '../../format.js';
import { useFlash, useLoad, useManagedUkms } from '../../hooks.js';
import { MODUL_3 } from '../../modules.js';

const LIMIT = 20;

export default function OprecPage() {
  const ukms = useManagedUkms();
  const [ukmId, setUkmId] = useState('');
  const [page, setPage] = useState(1);
  const [flash, setFlash] = useFlash();
  const [error, setError] = useState('');

  const oprecs = useLoad(
    () => api.get('/admin/posts', { ukm_id: ukmId, category: 'oprec', page, limit: LIMIT }),
    [ukmId, page],
  );

  async function handleDelete(post) {
    if (!window.confirm(`Hapus oprec "${post.title}"?`)) return;
    setError('');
    try {
      await api.del(`/admin/posts/${post.id}`);
      setFlash(`Oprec "${post.title}" dihapus.`);
      oprecs.reload();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  const items = (oprecs.data && oprecs.data.data) || [];
  const total = (oprecs.data && oprecs.data.meta && oprecs.data.meta.total) || 0;

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_3}
        title="Oprec & Pendaftar"
        description="Kelola open recruitment UKM, lalu proses pendaftarnya satu per satu."
        actions={
          <Link className="btn btn-primary" to="/modul-3/oprec/baru">
            Buat Oprec
          </Link>
        }
      />
      <AppHint>
        Oprec yang sedang dibuka tampil di tab <strong>Open Recruitment</strong>. Buka <strong>Pendaftar</strong> untuk
        melihat data dan berkas, lalu ubah statusnya. Setiap perubahan status mengirim notifikasi{' '}
        <strong>"Status pendaftaran berubah"</strong> ke HP pendaftar (notifikasi Modul 3).
      </AppHint>
      <Alert type="success" onClose={() => setFlash('')}>{flash}</Alert>
      <Alert type="error" onClose={() => setError('')}>{error}</Alert>

      <Card>
        <div className="filters">
          <UkmSelect
            ukms={ukms.data || []}
            value={ukmId}
            allowAll
            onChange={(value) => {
              setUkmId(value);
              setPage(1);
            }}
          />
        </div>

        {oprecs.loading && <Loading />}
        {oprecs.error && <LoadError message={oprecs.error} onRetry={oprecs.reload} />}
        {!oprecs.loading && !oprecs.error && items.length === 0 && <Empty>Belum ada oprec.</Empty>}

        {items.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Oprec</th>
                  <th>UKM</th>
                  <th>Dibuka</th>
                  <th>Ditutup</th>
                  <th>Status</th>
                  <th>Aksi</th>
                </tr>
              </thead>
              <tbody>
                {items.map((post) => {
                  const phase = oprecPhase(post.oprec);
                  return (
                    <tr key={post.id}>
                      <td>
                        <strong>{post.title}</strong>
                      </td>
                      <td>{post.ukm && post.ukm.name}</td>
                      <td>{formatDateTime(post.oprec && post.oprec.open_at)}</td>
                      <td>{formatDateTime(post.oprec && post.oprec.close_at)}</td>
                      <td>
                        <Badge tone={phase.tone}>{phase.label}</Badge>
                      </td>
                      <td className="actions">
                        <Link
                          className="btn btn-small btn-primary"
                          to={`/modul-3/oprec/${post.id}/pendaftar`}
                          state={{ title: post.title }}
                        >
                          Pendaftar
                        </Link>
                        <Link className="btn btn-small" to={`/modul-3/oprec/${post.id}/ubah`}>
                          Ubah
                        </Link>
                        <button type="button" className="btn btn-small btn-danger" onClick={() => handleDelete(post)}>
                          Hapus
                        </button>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
        <Pagination page={page} limit={LIMIT} total={total} onPage={setPage} />
      </Card>
    </div>
  );
}
