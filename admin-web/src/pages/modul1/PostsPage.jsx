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
import { CATEGORY_LABELS, formatDateTime } from '../../format.js';
import { useFlash, useLoad, useManagedUkms } from '../../hooks.js';
import { MODUL_1 } from '../../modules.js';

const LIMIT = 20;

export default function PostsPage() {
  const ukms = useManagedUkms();
  const [ukmId, setUkmId] = useState('');
  const [category, setCategory] = useState('');
  const [page, setPage] = useState(1);
  const [flash, setFlash] = useFlash();
  const [error, setError] = useState('');

  const posts = useLoad(
    () => api.get('/admin/posts', { ukm_id: ukmId, category, page, limit: LIMIT }),
    [ukmId, category, page],
  );

  async function handleDelete(post) {
    if (!window.confirm(`Hapus postingan "${post.title}"?`)) return;
    setError('');
    try {
      await api.del(`/admin/posts/${post.id}`);
      setFlash(`Postingan "${post.title}" dihapus.`);
      posts.reload();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  const items = (posts.data && posts.data.data) || [];
  const total = (posts.data && posts.data.meta && posts.data.meta.total) || 0;
  const now = Date.now();

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_1}
        title="Postingan"
        description="Postingan UKM yang tampil di feed Home dan halaman detail UKM."
        actions={
          <Link className="btn btn-primary" to="/modul-1/postingan/baru">
            Buat Postingan
          </Link>
        }
      />
      <AppHint>
        Postingan baru muncul di feed <strong>Home</strong> dan detail UKM. Saat disimpan, server membuat
        notifikasi <strong>"{'{UKM}'} memposting kabar baru"</strong> untuk semua follower UKM itu. Postingan
        terjadwal baru tampil (dan notifikasinya baru terkirim) saat waktu tayangnya tiba.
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
          <select
            value={category}
            onChange={(event) => {
              setCategory(event.target.value);
              setPage(1);
            }}
          >
            <option value="">Semua kategori</option>
            {Object.entries(CATEGORY_LABELS).map(([value, label]) => (
              <option key={value} value={value}>
                {label}
              </option>
            ))}
          </select>
        </div>

        {posts.loading && <Loading />}
        {posts.error && <LoadError message={posts.error} onRetry={posts.reload} />}
        {!posts.loading && !posts.error && items.length === 0 && <Empty>Belum ada postingan.</Empty>}

        {items.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Judul</th>
                  <th>Kategori</th>
                  <th>UKM</th>
                  <th>Tayang</th>
                  <th>Suka</th>
                  <th>Komentar</th>
                  <th>Aksi</th>
                </tr>
              </thead>
              <tbody>
                {items.map((post) => {
                  const scheduled = post.published_at && new Date(post.published_at).getTime() > now;
                  return (
                    <tr key={post.id}>
                      <td>
                        <strong>{post.title}</strong>
                        {post.badge && <div className="muted small">{post.badge}</div>}
                      </td>
                      <td>{CATEGORY_LABELS[post.category] || post.category}</td>
                      <td>{post.ukm && post.ukm.name}</td>
                      <td>
                        {formatDateTime(post.published_at)}
                        {scheduled && (
                          <div>
                            <Badge tone="info">Terjadwal</Badge>
                          </div>
                        )}
                      </td>
                      <td>{post.like_count}</td>
                      <td>{post.comment_count}</td>
                      <td className="actions">
                        {post.category === 'oprec' ? (
                          <Link className="btn btn-small" to="/modul-3/oprec">
                            Kelola di Modul 3
                          </Link>
                        ) : (
                          <>
                            <Link className="btn btn-small" to={`/modul-1/postingan/${post.id}/ubah`}>
                              Ubah
                            </Link>
                            <button type="button" className="btn btn-small btn-danger" onClick={() => handleDelete(post)}>
                              Hapus
                            </button>
                          </>
                        )}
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
