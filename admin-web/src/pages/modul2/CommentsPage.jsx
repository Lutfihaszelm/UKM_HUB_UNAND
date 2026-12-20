import { useEffect, useState } from 'react';
import { api, errorMessage } from '../../api.js';
import { Alert, AppHint, Badge, Card, Empty, Field, LoadError, Loading, PageHeader, UkmSelect } from '../../components/ui.jsx';
import { CATEGORY_LABELS, formatDateTime } from '../../format.js';
import { useLoad, useManagedUkms } from '../../hooks.js';
import { MODUL_2 } from '../../modules.js';

function CommentItem({ comment, postId, onChanged, onError, isReply = false }) {
  const [replyOpen, setReplyOpen] = useState(false);
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const author = comment.author || {};

  async function sendReply(event) {
    event.preventDefault();
    if (!text.trim()) return;
    setBusy(true);
    try {
      await api.post(`/posts/${postId}/comments`, { content: text.trim(), reply_to_id: comment.id });
      setText('');
      setReplyOpen(false);
      onChanged(`Balasan terkirim. ${author.display_name} akan menerima notifikasi "membalas komentarmu".`);
    } catch (err) {
      onError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  async function remove() {
    if (!window.confirm('Hapus komentar ini? Balasannya ikut terhapus.')) return;
    try {
      await api.del(`/admin/comments/${comment.id}`);
      onChanged('Komentar dihapus.');
    } catch (err) {
      onError(errorMessage(err));
    }
  }

  return (
    <div className={`comment${isReply ? ' comment-reply' : ''}`}>
      <div className="comment-head">
        <strong>{author.display_name}</strong>
        {author.is_organizer && <Badge tone="info">Pengurus</Badge>}
        <span className="muted small">{formatDateTime(comment.created_at)}</span>
      </div>
      {comment.reply_to && <div className="muted small">Membalas {comment.reply_to.display_name}</div>}
      <p className="comment-body">{comment.content}</p>
      <div className="comment-actions">
        <span className="muted small">{comment.like_count || 0} suka</span>
        {!author.is_organizer && (
          <button type="button" className="btn btn-small" onClick={() => setReplyOpen((open) => !open)}>
            Balas sebagai UKM
          </button>
        )}
        <button type="button" className="btn btn-small btn-danger" onClick={remove}>
          Hapus
        </button>
      </div>
      {replyOpen && (
        <form className="reply-form" onSubmit={sendReply}>
          <Field label={`Balasan untuk ${author.display_name}`}>
            <textarea rows={2} value={text} onChange={(event) => setText(event.target.value)} required />
          </Field>
          <button type="submit" className="btn btn-primary btn-small" disabled={busy}>
            {busy ? 'Mengirim...' : 'Kirim Balasan'}
          </button>
        </form>
      )}
      {(comment.replies || []).map((reply) => (
        <CommentItem
          key={reply.id}
          comment={reply}
          postId={postId}
          onChanged={onChanged}
          onError={onError}
          isReply
        />
      ))}
    </div>
  );
}

export default function CommentsPage() {
  const ukms = useManagedUkms();
  const [ukmId, setUkmId] = useState('');
  const [postId, setPostId] = useState('');
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    if (!ukmId && ukms.data && ukms.data.length > 0) setUkmId(ukms.data[0].id);
  }, [ukms.data, ukmId]);

  const posts = useLoad(
    () => (ukmId ? api.get('/admin/posts', { ukm_id: ukmId, limit: 50 }).then((res) => res.data || []) : Promise.resolve([])),
    [ukmId],
  );

  const comments = useLoad(
    () =>
      postId
        ? api.get(`/posts/${postId}/comments`, { sort: 'terbaru', limit: 50 }).then((res) => res.data || [])
        : Promise.resolve([]),
    [postId],
  );

  const postList = posts.data || [];
  const commentList = comments.data || [];

  return (
    <div className="stack">
      <PageHeader
        module={MODUL_2}
        title="Komentar"
        description="Lihat komentar mahasiswa per postingan, balas atas nama UKM, atau hapus komentar yang tidak pantas."
      />
      <AppHint>
        Balasan dari website tampil di detail postingan atas nama <strong>UKM</strong> dengan tanda pengurus.
        Penulis komentar yang dibalas menerima notifikasi <strong>"{'{UKM}'} membalas komentarmu"</strong> (notifikasi
        Modul 2). Komentar yang dihapus langsung hilang dari aplikasi.
      </AppHint>
      <Alert type="success" onClose={() => setMessage('')}>{message}</Alert>
      <Alert type="error" onClose={() => setError('')}>{error}</Alert>

      <Card>
        <div className="filters">
          <UkmSelect
            ukms={ukms.data || []}
            value={ukmId}
            onChange={(value) => {
              setUkmId(value);
              setPostId('');
            }}
          />
          <select value={postId} onChange={(event) => setPostId(event.target.value)} disabled={posts.loading}>
            <option value="">Pilih postingan</option>
            {postList.map((post) => (
              <option key={post.id} value={post.id}>
                [{CATEGORY_LABELS[post.category] || post.category}] {post.title} ({post.comment_count} komentar)
              </option>
            ))}
          </select>
        </div>
        {posts.error && <LoadError message={posts.error} onRetry={posts.reload} />}
      </Card>

      {postId && (
        <Card
          title="Komentar terbaru"
          actions={
            <button type="button" className="btn btn-small" onClick={comments.reload}>
              Muat ulang
            </button>
          }
        >
          {comments.loading && <Loading />}
          {comments.error && <LoadError message={comments.error} onRetry={comments.reload} />}
          {!comments.loading && !comments.error && commentList.length === 0 && (
            <Empty>Belum ada komentar. Tulis komentar dari aplikasi dengan akun mahasiswa untuk mencoba.</Empty>
          )}
          {commentList.map((comment) => (
            <CommentItem
              key={comment.id}
              comment={comment}
              postId={postId}
              onChanged={(text) => {
                setMessage(text);
                comments.reload();
              }}
              onError={setError}
            />
          ))}
        </Card>
      )}
    </div>
  );
}
