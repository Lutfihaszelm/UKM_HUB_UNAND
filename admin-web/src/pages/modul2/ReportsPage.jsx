import { useState } from 'react';
import { api, errorMessage } from '../../api.js';
import { Alert, AppHint, Card, Empty, LoadError, Loading, PageHeader, Pagination, UkmSelect } from '../../components/ui.jsx';
import { REPORT_REASON_LABELS, formatDateTime } from '../../format.js';
import { useLoad, useManagedUkms } from '../../hooks.js';
import { MODUL_2 } from '../../modules.js';

const LIMIT = 20;

export default function ReportsPage() {
  const ukms = useManagedUkms();
  const [ukmId, setUkmId] = useState('');
  const [resolved, setResolved] = useState(false);
  const [page, setPage] = useState(1);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const reports = useLoad(
    () => api.get('/admin/comment-reports', { ukm_id: ukmId, resolved: String(resolved), page, limit: LIMIT }),
    [ukmId, resolved, page],
  );

  async function resolve(report) {
    try {
      await api.patch(`/admin/comment-reports/${report.id}`, { resolved: true });
      setMessage('Laporan ditandai selesai.');
      reports.reload();
    } catch (err) {
      setError(errorMessage(err));
    }
  }

  async function deleteComment(report) {
    if (!window.confirm('Hapus komentar yang dilaporkan ini dari aplikasi?')) return;
    try {
      await api.del(`/admin/comments/${report.comment.id}`);
      setMessage('Komentar dihapus. Tandai laporannya selesai bila sudah ditindaklanjuti.');
      reports.reload();
    } catch (err) {
      setError(err.status === 404 ? 'Komentar sudah tidak ada (mungkin sudah dihapus).' : errorMessage(err));
    }
  }

  const items = (reports.data && reports.data.data) || [];
  const total = (reports.data && reports.data.meta && reports.data.meta.total) || 0;

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_2}
        title="Laporan Komentar"
        description="Komentar yang dilaporkan mahasiswa lewat tombol Laporkan di aplikasi."
      />
      <AppHint>
        Mahasiswa melaporkan komentar dari detail postingan lewat ikon bendera di samping tombol Balas. Laporannya
        muncul di sini. Menghapus komentar membuatnya hilang dari aplikasi; menandai selesai hanya memindahkan laporan ke tab
        Selesai.
      </AppHint>
      <Alert type="success" onClose={() => setMessage('')}>{message}</Alert>
      <Alert type="error" onClose={() => setError('')}>{error}</Alert>

      <Card>
        <div className="filters">
          <div className="tabs">
            <button
              type="button"
              className={`tab${!resolved ? ' active' : ''}`}
              onClick={() => {
                setResolved(false);
                setPage(1);
              }}
            >
              Belum ditindaklanjuti
            </button>
            <button
              type="button"
              className={`tab${resolved ? ' active' : ''}`}
              onClick={() => {
                setResolved(true);
                setPage(1);
              }}
            >
              Selesai
            </button>
          </div>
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

        {reports.loading && <Loading />}
        {reports.error && <LoadError message={reports.error} onRetry={reports.reload} />}
        {!reports.loading && !reports.error && items.length === 0 && (
          <Empty>{resolved ? 'Belum ada laporan yang selesai.' : 'Tidak ada laporan baru.'}</Empty>
        )}

        {items.map((report) => (
          <article key={report.id} className="report">
            <div className="report-head">
              <strong>{report.post.title}</strong>
              <span className="muted small">
                {report.post.ukm_name} · dilaporkan {formatDateTime(report.created_at)}
              </span>
            </div>
            <blockquote>
              <span className="muted small">{report.comment.author_name} menulis:</span>
              <p>{report.comment.content}</p>
            </blockquote>
            <p>
              <strong>Alasan:</strong> {REPORT_REASON_LABELS[report.reason] || report.reason || '-'}{' '}
              <span className="muted small">(pelapor: {report.reporter.nama})</span>
            </p>
            {!report.resolved ? (
              <div className="comment-actions">
                <button type="button" className="btn btn-small btn-danger" onClick={() => deleteComment(report)}>
                  Hapus komentar
                </button>
                <button type="button" className="btn btn-small btn-primary" onClick={() => resolve(report)}>
                  Tandai selesai
                </button>
              </div>
            ) : (
              <p className="muted small">Selesai {formatDateTime(report.resolved_at)}</p>
            )}
          </article>
        ))}
        <Pagination page={page} limit={LIMIT} total={total} onPage={setPage} />
      </Card>
    </div>
  );
}
