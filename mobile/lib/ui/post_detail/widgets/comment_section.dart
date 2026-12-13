import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/config/modul1_providers.dart';
import 'package:ukm_hub/data/repositories/comment_repository.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/comment.dart';
import 'package:ukm_hub/domain/models/user.dart';
import 'package:ukm_hub/ui/core/widgets/app_image.dart';
import 'package:ukm_hub/ui/core/widgets/profile_avatar.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Target aksi pada bar input komentar bawah (balas atau ubah komentar).
class CommentInputTarget {
  const CommentInputTarget._({this.replyTo, this.editing});

  const CommentInputTarget.reply(Comment comment) : this._(replyTo: comment);
  const CommentInputTarget.edit(Comment comment) : this._(editing: comment);

  final Comment? replyTo;
  final Comment? editing;
}

/// Bagian daftar komentar di dalam kartu putih Detail Postingan (`StreamBuilder`).
class CommentSection extends ConsumerStatefulWidget {
  const CommentSection({
    super.key,
    required this.postId,
    required this.fallbackCount,
    this.targetNotifier,
    this.inputFocusNode,
  });

  final String postId;
  final int fallbackCount;
  final ValueNotifier<CommentInputTarget?>? targetNotifier;
  final FocusNode? inputFocusNode;

  @override
  ConsumerState<CommentSection> createState() => _CommentSectionState();
}

class _CommentSectionState extends ConsumerState<CommentSection> {
  static const Color _primaryGreen = Color(0xFF2C6E49);

  bool _busy = false;
  late Stream<List<Comment>> _commentsStream;

  @override
  void initState() {
    super.initState();
    _commentsStream = CommentStreamHub.instance.watch(
      ref.read(commentRepositoryProvider),
      widget.postId,
    );
  }

  @override
  void didUpdateWidget(covariant CommentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.postId != widget.postId) {
      _commentsStream = CommentStreamHub.instance.watch(
        ref.read(commentRepositoryProvider),
        widget.postId,
      );
    }
  }

  Future<void> _run(Future<void> Function(CommentRepository) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(commentRepositoryProvider);
      await action(repo);
      await CommentStreamHub.instance.refresh(repo, widget.postId);
      await PostStreamHub.instance.refreshPostById(
        ref.read(postRepositoryProvider),
        widget.postId,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndReport(Comment comment) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        const options = <(String, String)>[
          ('spam', 'Spam atau iklan'),
          ('kasar', 'Kata-kata kasar / menyinggung'),
          ('tidak_relevan', 'Tidak relevan dengan topik'),
          ('lainnya', 'Alasan lainnya'),
        ];
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Laporkan Komentar',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ),
              for (final (code, label) in options)
                ListTile(
                  leading: const Icon(
                    Icons.outlined_flag_rounded,
                    color: Color(0xFF64748B),
                  ),
                  title: Text(label),
                  onTap: () => Navigator.pop(ctx, code),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (reason == null || !mounted) return;
    await _run((repo) => repo.report(comment.id, reason: reason));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Laporan komentar terkirim.'),
          backgroundColor: _primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmAndDelete(Comment comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Hapus Komentar?',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          content: const Text(
            'Apakah kamu yakin ingin menghapus komentar ini? Tindakan ini tidak dapat dibatalkan.',
            style: TextStyle(
              fontSize: 13.5,
              color: Color(0xFF475569),
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(
                'Batal',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Hapus',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    if (widget.targetNotifier?.value?.editing?.id == comment.id ||
        widget.targetNotifier?.value?.replyTo?.id == comment.id) {
      widget.targetNotifier?.value = null;
    }
    await _run((repo) => repo.delete(comment.id));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Komentar berhasil dihapus.'),
          backgroundColor: _primaryGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  int _countAll(List<Comment> list) {
    var total = 0;
    for (final c in list) {
      total += 1 + c.replies.length;
    }
    return total;
  }

  Widget _buildCommentTile(
    Comment c, {
    required User? currentUser,
    bool isReply = false,
  }) {
    final timeLabel = c.createdAt != null
        ? formatRelativeTime(c.createdAt!)
        : 'Baru saja';
    final displayText = c.replyToName != null && c.replyToName!.isNotEmpty
        ? '@${c.replyToName} ${c.content}'
        : c.content;
    final effectiveName =
        c.isMine && currentUser != null && currentUser.nama.trim().isNotEmpty
            ? currentUser.nama.trim()
            : c.authorName;
    final effectiveAvatar = c.isMine
        ? (currentUser?.avatarUrl ?? c.authorAvatarUrl)
        : c.authorAvatarUrl;
    final avatarSize = isReply ? 34.0 : 38.0;
    final initialsCircle = Container(
      width: avatarSize,
      height: avatarSize,
      decoration: const BoxDecoration(
        color: _primaryGreen,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        Comment.initialsForName(effectiveName),
        style: TextStyle(
          color: Colors.white,
          fontSize: isReply ? 11 : 12.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(left: isReply ? 28 : 0, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Foto profil penulis komentar (atau inisial hijau bila belum ada foto)
              if (effectiveAvatar != null && effectiveAvatar.isNotEmpty)
                ClipOval(
                  child: SizedBox(
                    width: avatarSize,
                    height: avatarSize,
                    child: AppImage(
                      path: effectiveAvatar,
                      fit: BoxFit.cover,
                      fallback: initialsCircle,
                    ),
                  ),
                )
              else
                initialsCircle,
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        effectiveName,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        displayText,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF334155),
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Tombol Like Komentar di sisi kanan kartu
              GestureDetector(
                onTap: _busy
                    ? null
                    : () => _run((repo) => repo.setLike(c.id, !c.likedByMe)),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10, left: 2, right: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        c.likedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 19,
                        color: c.likedByMe
                            ? const Color(0xFFE11D48)
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${c.likeCount}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: c.likedByMe
                              ? const Color(0xFFE11D48)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Baris aksi bawah: waktu · Balas · Lapor (· Ubah · Hapus bila milik sendiri)
          Padding(
            padding: EdgeInsets.only(left: isReply ? 44 : 48, top: 6),
            child: Row(
              children: [
                Text(
                  timeLabel,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(width: 14),
                GestureDetector(
                  onTap: () {
                    widget.targetNotifier?.value = CommentInputTarget.reply(c);
                    widget.inputFocusNode?.requestFocus();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: const Text(
                    'Balas',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _primaryGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => _confirmAndReport(c),
                  behavior: HitTestBehavior.opaque,
                  child: const Icon(
                    Icons.outlined_flag_rounded,
                    size: 15,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                if (c.isMine) ...[
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () {
                      widget.targetNotifier?.value = CommentInputTarget.edit(c);
                      widget.inputFocusNode?.requestFocus();
                    },
                    behavior: HitTestBehavior.opaque,
                    child: const Icon(
                      Icons.edit_outlined,
                      size: 15,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: _busy ? null : () => _confirmAndDelete(c),
                    behavior: HitTestBehavior.opaque,
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 15,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);

    return StreamBuilder<List<Comment>>(
      stream: _commentsStream,
      initialData: CommentStreamHub.instance.latest(widget.postId),
      builder: (context, snapshot) {
        final list = snapshot.data;
        final badgeCount =
            list != null ? _countAll(list) : widget.fallbackCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Komentar',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD1D5DB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF374151),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (snapshot.hasError && !snapshot.hasData)
              TextButton(
                onPressed: () => CommentStreamHub.instance.refresh(
                  ref.read(commentRepositoryProvider),
                  widget.postId,
                ),
                child: const Text('Gagal memuat komentar. Coba lagi'),
              )
            else if (list == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada komentar. Jadilah yang pertama menanggapi!',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final c in list) ...[
                    _buildCommentTile(c, currentUser: currentUser),
                    for (final reply in c.replies)
                      _buildCommentTile(
                        reply,
                        currentUser: currentUser,
                        isReply: true,
                      ),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Bar input komentar yang menempel di bagian bawah layar Detail Postingan.
class CommentBottomInputBar extends ConsumerStatefulWidget {
  const CommentBottomInputBar({
    super.key,
    required this.postId,
    required this.targetNotifier,
    required this.focusNode,
  });

  final String postId;
  final ValueNotifier<CommentInputTarget?> targetNotifier;
  final FocusNode focusNode;

  @override
  ConsumerState<CommentBottomInputBar> createState() =>
      _CommentBottomInputBarState();
}

class _CommentBottomInputBarState extends ConsumerState<CommentBottomInputBar> {
  static const Color _primaryGreen = Color(0xFF2C6E49);

  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    widget.targetNotifier.addListener(_onTargetChanged);
  }

  @override
  void didUpdateWidget(covariant CommentBottomInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetNotifier != widget.targetNotifier) {
      oldWidget.targetNotifier.removeListener(_onTargetChanged);
      widget.targetNotifier.addListener(_onTargetChanged);
    }
  }

  void _onTargetChanged() {
    final target = widget.targetNotifier.value;
    if (target?.editing != null) {
      _controller.text = target!.editing!.content;
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.targetNotifier.removeListener(_onTargetChanged);
    _controller.dispose();
    super.dispose();
  }

  void _clearTarget() {
    if (widget.targetNotifier.value?.editing != null) {
      _controller.clear();
    }
    widget.targetNotifier.value = null;
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.length < 3 || _sending) {
      if (text.isNotEmpty && text.length < 3 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Komentar minimal 3 karakter.')),
        );
      }
      return;
    }
    setState(() => _sending = true);
    try {
      final repo = ref.read(commentRepositoryProvider);
      final target = widget.targetNotifier.value;
      if (target?.editing != null) {
        await repo.edit(target!.editing!.id, text);
      } else {
        await repo.add(
          widget.postId,
          text,
          replyToId: target?.replyTo?.id,
        );
      }
      _controller.clear();
      widget.targetNotifier.value = null;
      widget.focusNode.unfocus();
      await CommentStreamHub.instance.refresh(repo, widget.postId);
      await PostStreamHub.instance.refreshPostById(
        ref.read(postRepositoryProvider),
        widget.postId,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _buildUserAvatar() {
    try {
      // Foto profil dari server (avatar_url); tanpa foto tampil inisial.
      if (ref.watch(currentUserProvider)?.avatarUrl != null) {
        return const ProfileAvatar(radius: 20);
      }
      final name = StorageService.instance.displayName.trim();
      if (name.isNotEmpty) {
        final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
        final initials = parts
            .take(3)
            .map((p) => p[0].toUpperCase())
            .join();
        return Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: _primaryGreen,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            initials.isEmpty ? 'U' : initials,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      }
    } catch (_) {}
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: _primaryGreen,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Text(
        'U',
        style: TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.targetNotifier.value;
    final bannerLabel = target?.editing != null
        ? 'Mengubah komentar'
        : target?.replyTo != null
        ? 'Membalas ${target!.replyTo!.authorName}'
        : null;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (bannerLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                    border: const Border(
                      left: BorderSide(color: _primaryGreen, width: 3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.reply_rounded,
                        size: 16,
                        color: _primaryGreen,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          bannerLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _clearTarget,
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  _buildUserAvatar(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _controller,
                        focusNode: widget.focusNode,
                        minLines: 1,
                        maxLines: 4,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: target?.replyTo != null
                              ? 'Tulis balasan untuk ${target!.replyTo!.authorName}...'
                              : 'Tulis tanggapan atau pertanyaan...',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF94A3B8),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: _primaryGreen,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: _sending ? null : _send,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: Center(
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
