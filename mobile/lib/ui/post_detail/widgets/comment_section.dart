import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/data/repositories/comment_repository.dart';
import 'package:ukm_hub/domain/models/comment.dart';

/// Komentar postingan dari server: tulis, balas, suka, ubah, dan hapus.
class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({super.key, required this.postId});

  final String postId;

  @override
  ConsumerState<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends ConsumerState<CommentSection> {
  final _input = TextEditingController();
  Comment? _replyTo;
  Comment? _editing;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<bool> _run(Future<void> Function(CommentRepository) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(commentRepositoryProvider));
      ref.invalidate(commentsProvider(widget.postId));
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.length < 3) return;
    final editing = _editing;
    final sent = await _run(
      (repo) => editing != null
          ? repo.edit(editing.id, text)
          : repo.add(widget.postId, text, replyToId: _replyTo?.id),
    );
    if (sent && mounted) _reset();
  }

  void _reset() => setState(() {
    _input.clear();
    _replyTo = null;
    _editing = null;
  });

  Widget _tile(Comment c, {bool isReply = false}) => Padding(
    padding: EdgeInsets.only(left: isReply ? 28 : 0, bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(c.authorName, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(
          c.replyToName == null ? c.content : '@${c.replyToName} ${c.content}',
        ),
        Wrap(
          children: [
            TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run((repo) => repo.setLike(c.id, !c.likedByMe)),
              icon: Icon(
                c.likedByMe ? Icons.favorite : Icons.favorite_border,
                size: 16,
              ),
              label: Text('${c.likeCount}'),
            ),
            TextButton(
              onPressed: () => setState(() {
                _editing = null;
                _replyTo = c;
              }),
              child: const Text('Balas'),
            ),
            if (c.isMine) ...[
              TextButton(
                onPressed: () => setState(() {
                  _replyTo = null;
                  _editing = c;
                  _input.text = c.content;
                }),
                child: const Text('Ubah'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run((repo) => repo.delete(c.id)),
                child: const Text('Hapus'),
              ),
            ],
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(commentsProvider(widget.postId));
    final target = _editing != null
        ? 'Mengubah komentar'
        : _replyTo != null
        ? 'Membalas ${_replyTo!.authorName}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Komentar',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        comments.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(commentsProvider(widget.postId)),
            child: const Text('Gagal memuat komentar. Coba lagi'),
          ),
          data: (list) => list.isEmpty
              ? const Text('Belum ada komentar.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in list) ...[
                      _tile(c),
                      for (final reply in c.replies)
                        _tile(reply, isReply: true),
                    ],
                  ],
                ),
        ),
        if (target != null)
          Row(
            children: [
              Expanded(child: Text(target)),
              IconButton(onPressed: _reset, icon: const Icon(Icons.close)),
            ],
          ),
        TextField(
          controller: _input,
          maxLength: 1000,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: 'Tulis komentar (minimal 3 karakter)',
            suffixIcon: IconButton(
              onPressed: _busy ? null : _send,
              icon: const Icon(Icons.send),
            ),
          ),
        ),
      ],
    );
  }
}
