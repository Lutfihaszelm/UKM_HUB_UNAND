import { useState } from 'react';
import { Link, useLocation, useParams } from 'react-router-dom';
import { api } from '../../api.js';
import { AppHint, Card, Empty, LoadError, Loading, PageHeader, Pagination, StatusBadge } from '../../components/ui.jsx';
import { STATUS_LABELS, formatDateTime, whatsappLink } from '../../format.js';
import { useLoad } from '../../hooks.js';
import { MODUL_3 } from '../../modules.js';

const LIMIT = 20;

export default function RegistrationsPage() {
  const { postId } = useParams();
  const location = useLocation();
  const [status, setStatus] = useState('');
  const [page, setPage] = useState(1);

  const post = useLoad(
    () =>
      location.state && location.state.title
        ? Promise.resolve({ title: location.state.title })
        : api.get(`/posts/${postId}`).then((res) => res.data),
    [postId],
  );

  const registrations = useLoad(
    () => api.get(`/admin/oprec/${postId}/registrations`, { status, page, limit: LIMIT }),
    [postId, status, page],
  );

  const items = (registrations.data && registrations.data.data) || [];
  const total = (registrations.data && registrations.data.meta && registrations.data.meta.total) || 0;
  const title = post.data && post.data.title;

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_3}
        title="Pendaftar"
        description={title ? `Oprec: ${title}` : undefined}
        actions={
          <Link className="btn" to="/modul-3/oprec">
            Kembali ke daftar oprec
          </Link>
        }
      />
      <AppHint>
        Pendaftar mengisi form di aplikasi (nama, NIM, prodi, WhatsApp, motivasi, dan berkas). Buka{' '}
        <strong>Detail</strong> untuk melihat berkas dan mengubah status. Pendaftaran berstatus Dibatalkan dibatalkan
        sendiri oleh mahasiswa.
      </AppHint>

      <Card>
        <div className="tabs wrap">
          <button
            type="button"
            className={`tab${status === '' ? ' active' : ''}`}
            onClick={() => {
              setStatus('');
              setPage(1);
            }}
          >
            Semua
          </button>
          {Object.entries(STATUS_LABELS).map(([value, label]) => (
            <button
              type="button"
              key={value}
              className={`tab${status === value ? ' active' : ''}`}
              onClick={() => {
                setStatus(value);
                setPage(1);
              }}
            >
              {label}
            </button>
          ))}
        </div>

        {registrations.loading && <Loading />}
        {registrations.error && <LoadError message={registrations.error} onRetry={registrations.reload} />}
        {!registrations.loading && !registrations.error && items.length === 0 && (
          <Empty>Belum ada pendaftar{status ? ` dengan status ${STATUS_LABELS[status]}` : ''}.</Empty>
        )}

        {items.length > 0 && (
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Nama</th>
                  <th>NIM</th>
                  <th>Prodi</th>
                  <th>WhatsApp</th>
                  <th>Status</th>
                  <th>Dikirim</th>
                  <th />
                </tr>
              </thead>
              <tbody>
                {items.map((registration) => (
                  <tr key={registration.id}>
                    <td>
                      <strong>{registration.full_name}</strong>
                    </td>
                    <td>{registration.nim}</td>
                    <td>{registration.prodi}</td>
                    <td>
                      <a href={whatsappLink(registration.whatsapp)} target="_blank" rel="noreferrer">
                        {registration.whatsapp}
                      </a>
                    </td>
                    <td>
                      <StatusBadge status={registration.status} />
                    </td>
                    <td>{formatDateTime(registration.submitted_at)}</td>
                    <td>
                      <Link className="btn btn-small btn-primary" to={`/modul-3/pendaftar/${registration.id}`}>
                        Detail
                      </Link>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        <Pagination page={page} limit={LIMIT} total={total} onPage={setPage} />
      </Card>
    </div>
  );
}
