import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/modul1_providers.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/domain/models/post.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/core/widgets/app_image.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/jelajahi_ukm_provider.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/post_card.dart';
import 'package:ukm_hub/ui/post_detail/widgets/comment_section.dart';
import 'package:ukm_hub/ui/post_detail/widgets/post_share_sheet.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Detail postingan dari server: isi, lampiran, statistik like/komentar,
/// dan diskusi komentar dengan layout template kartu bawah putih.
class UkmPostDetailScreen extends ConsumerStatefulWidget {
  const UkmPostDetailScreen({super.key, required this.post});

  final Post post;

  @override
  ConsumerState<UkmPostDetailScreen> createState() =>
      _UkmPostDetailScreenState();
}

class _UkmPostDetailScreenState extends ConsumerState<UkmPostDetailScreen> {
  static const Color _topSageBg = Color(0xFFEBF1EC);
  static const Color _primaryGreen = Color(0xFF2C6E49);

  late Stream<Post> _postStream;
  final _targetNotifier = ValueNotifier<CommentInputTarget?>(null);
  final _commentFocusNode = FocusNode();
  final _scrollController = ScrollController();
  final _commentsAnchorKey = GlobalKey();
  bool _liking = false;

  @override
  void initState() {
    super.initState();
    _postStream = PostStreamHub.instance.watchPostById(
      ref.read(postRepositoryProvider),
      widget.post.id,
    );
  }

  @override
  void dispose() {
    _targetNotifier.dispose();
    _commentFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggleLike(Post detail) async {
    if (_liking) return;
    setState(() => _liking = true);
    final nextLiked = !detail.likedByMe;
    final optimisticCount = nextLiked
        ? detail.likeCount + 1
        : (detail.likeCount > 0 ? detail.likeCount - 1 : 0);
    PostStreamHub.instance.emitUpdatedPost(
      detail.copyWith(likedByMe: nextLiked, likeCount: optimisticCount),
    );
    try {
      final result = await ref
          .read(postRepositoryProvider)
          .setPostLike(detail.id, nextLiked);
      PostStreamHub.instance.emitUpdatedPost(
        detail.copyWith(likedByMe: result.liked, likeCount: result.likeCount),
      );
    } catch (e) {
      PostStreamHub.instance.emitUpdatedPost(detail);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  void _scrollToComments() {
    final ctx = _commentsAnchorKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    _commentFocusNode.requestFocus();
  }

  Future<void> _sharePost(Post detail) async {
    await showPostShareSheet(
      context,
      postId: detail.id,
      title: detail.title,
      description: detail.description,
      authorName: detail.author.name,
    );
  }

  void _openBannerPreview(Post detail) {
    final banner = detail.bannerUrl?.trim();
    if (banner == null || banner.isEmpty) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogCtx) {
        return Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Center(
                  child: AppImage(path: banner, fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(dialogCtx).top + 12,
              left: 16,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial =
        PostStreamHub.instance.latestPost(widget.post.id) ?? widget.post;

    return StreamBuilder<Post>(
      stream: _postStream,
      initialData: initial,
      builder: (context, snapshot) {
        final detail = snapshot.data ?? initial;

        return Scaffold(
          backgroundColor: Colors.white,
          resizeToAvoidBottomInset: true,
          body: Column(
            children: [
              // ── Top Bar pada area latar hijau pucat (#EBF1EC) ──
              Container(
                color: _topSageBg,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      children: [
                        Material(
                          color: const Color(0xFF263238),
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: () => Navigator.maybePop(context),
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            'Detail Postingan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(width: 34),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Konten Scrollable: Foto Banner + Lembar Putih Melengkung ──
              Expanded(
                child: Container(
                  color: _topSageBg,
                  child: ListView(
                    controller: _scrollController,
                    padding: EdgeInsets.zero,
                    children: [
                      // Foto banner bersudut melengkung di atas latar #EBF1EC
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                        child: GestureDetector(
                          onTap: () => _openBannerPreview(detail),
                          child: PostBanner(
                            post: detail,
                            height: 196,
                            borderRadius: 18,
                          ),
                        ),
                      ),

                      // Lembar Putih Melengkung (isi postingan, statistik, & komentar)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Garis handle kecil di tengah atas lembar putih
                            Center(
                              child: Container(
                                width: 42,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD1D5DB),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Baris Logo Petak Berbingkai Hitam + Nama UKM (klik -> Profil UKM)
                            InkWell(
                              onTap: () => _openUkmProfile(context, ref, detail),
                              borderRadius: BorderRadius.circular(14),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(13),
                                      border: Border.all(
                                        color: Colors.black,
                                        width: 3,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(7),
                                      child: AppImage(
                                        path: detail.author.logoUrl,
                                        fit: BoxFit.contain,
                                        fallback: const Icon(
                                          Icons.groups_rounded,
                                          size: 20,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            detail.author.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                        if (detail.author.isVerified) ...[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.verified_rounded,
                                            size: 16,
                                            color: _primaryGreen,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),

                            // Judul Postingan
                            Text(
                              detail.title,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.28,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Isi / Deskripsi Postingan dari Database
                            Text(
                              detail.readableContent,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF1E293B),
                              ),
                            ),

                            if (detail.tags.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  for (final tag in detail.tags)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF3F6F3),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        tag,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF5B6B61),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],

                            // Lampiran (bila ada di database)
                            if (detail.attachments.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              const Text(
                                'Lampiran',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final attachment in detail.attachments) ...[
                                _AttachmentRow(attachment: attachment),
                                const SizedBox(height: 8),
                              ],
                            ],

                            // Tombol Oprec bila postingan berkategori oprec
                            if (detail.category == 'oprec' &&
                                detail.toOprecPost() != null) ...[
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                height: 44,
                                child: FilledButton.icon(
                                  onPressed: () => Navigator.pushNamed(
                                    context,
                                    AppRoutes.oprecDetail,
                                    arguments: detail.toOprecPost(),
                                  ),
                                  icon: const Icon(
                                    Icons.assignment_turned_in_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Lihat Detail Open Recruitment',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _primaryGreen,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _openUkmProfile(context, ref, detail),
                                style: TextButton.styleFrom(
                                  foregroundColor: _primaryGreen,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: const Icon(
                                  Icons.groups_rounded,
                                  size: 17,
                                ),
                                label: const Text(
                                  'Lihat Profil UKM',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // ── Kartu Statistik Abu-abu (❤️ like | 💬 komentar    ⎋) ──
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onTap: _liking
                                        ? null
                                        : () => _toggleLike(detail),
                                    behavior: HitTestBehavior.opaque,
                                    child: Row(
                                      children: [
                                        Icon(
                                          detail.likedByMe
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: const Color(0xFFEF4444),
                                          size: 28,
                                        ),
                                        const SizedBox(width: 9),
                                        Text(
                                          '${detail.likeCount}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Container(
                                    width: 1.2,
                                    height: 22,
                                    color: const Color(0xFFCBD5E1),
                                  ),
                                  const SizedBox(width: 16),
                                  GestureDetector(
                                    onTap: _scrollToComments,
                                    behavior: HitTestBehavior.opaque,
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.chat_outlined,
                                          color: Color(0xFF64748B),
                                          size: 25,
                                        ),
                                        const SizedBox(width: 9),
                                        Text(
                                          '${detail.commentCount}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  GestureDetector(
                                    onTap: () => _sharePost(detail),
                                    behavior: HitTestBehavior.opaque,
                                    child: const Icon(
                                      Icons.open_in_new_rounded,
                                      color: Color(0xFF64748B),
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // ── Bagian Daftar Komentar ──
                            KeyedSubtree(
                              key: _commentsAnchorKey,
                              child: CommentSection(
                                postId: detail.id,
                                fallbackCount: detail.commentCount,
                                targetNotifier: _targetNotifier,
                                inputFocusNode: _commentFocusNode,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Bar Input Komentar Bawah (Menempel di Bawah Layar) ──
              CommentBottomInputBar(
                postId: detail.id,
                targetNotifier: _targetNotifier,
                focusNode: _commentFocusNode,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openUkmProfile(
    BuildContext context,
    WidgetRef ref,
    Post detail,
  ) async {
    try {
      final ukmList = ref.read(ukmListProvider).value;
      final existing = ukmList?.where((item) => item.id == detail.author.id);
      final ukm = existing != null && existing.isNotEmpty
          ? existing.first
          : await ref
                .read(ukmRepositoryProvider)
                .fetchUkmById(detail.author.id);
      if (!context.mounted) return;
      await Navigator.pushNamed(context, AppRoutes.ukmDetail, arguments: ukm);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil UKM tidak ditemukan.')),
      );
    }
  }
}

class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({required this.attachment});

  final PostAttachment attachment;

  Future<void> _openAttachment(BuildContext context) async {
    final url = attachment.url?.trim();
    if (url != null && url.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tautan "${attachment.name}" disalin.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Lampiran "${attachment.name}".'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPdf = attachment.name.toLowerCase().endsWith('.pdf') ||
        attachment.type == 'document';

    return InkWell(
      onTap: () => _openAttachment(context),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9F7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5ECE7)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isPdf
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isPdf
                    ? Icons.picture_as_pdf_rounded
                    : Icons.attach_file_rounded,
                size: 18,
                color: isPdf
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF0284C7),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF122019),
                    ),
                  ),
                  Text(
                    formatFileSize(attachment.sizeBytes),
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF7A8A80),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.download_outlined,
              size: 18,
              color: Color(0xFF8A978F),
            ),
          ],
        ),
      ),
    );
  }
}
