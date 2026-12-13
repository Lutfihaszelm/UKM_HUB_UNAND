import 'package:flutter/material.dart';
import 'package:ukm_hub/ui/core/widgets/app_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/widgets/profile_avatar.dart';
import 'package:ukm_hub/ui/core/widgets/state_views.dart';
import 'package:ukm_hub/ui/core/widgets/ukm_logo.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_offline_banner.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Tab ke-3 Home: daftar Open Recruitment (Modul 3). View dari
/// [OprecListViewModel]; layar ini hanya menampilkan state dan meneruskan aksi.
///
/// Bawaan menampilkan oprec yang sedang dibuka. Tombol filter memilih
/// "Sedang dibuka" atau "Sudah ditutup" (query `status` di GET /oprec);
/// pencarian menyaring hasil di sisi klien. DAFTAR membuka detail oprec,
/// dan tombol "Pendaftaran Saya" di header membuka daftar pendaftaran user.
class OprecListScreen extends ConsumerStatefulWidget {
  const OprecListScreen({super.key, this.onProfileTap});

  final VoidCallback? onProfileTap;

  @override
  ConsumerState<OprecListScreen> createState() => _OprecListScreenState();
}

class _OprecListScreenState extends ConsumerState<OprecListScreen> {
  // Teks di kolom cari adalah urusan tampilan; kata kuncinya disimpan ViewModel.
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  OprecListViewModel get _viewModel =>
      ref.read(oprecListViewModelProvider.notifier);

  Future<void> _pickFilter(OprecListStatus current) async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<OprecListStatus>(
      context: context,
      showDragHandle: true,
      builder: (context) => _FilterSheet(selected: current),
    );
    if (picked == null || !mounted) return;
    _viewModel.setFilter(picked);
  }

  void _openDetail(OprecPost post) {
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, AppRoutes.oprecDetail, arguments: post);
  }

  void _openMyRegistrations() {
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, AppRoutes.myRegistrations);
  }

  void _openProfile() {
    if (widget.onProfileTap != null) {
      widget.onProfileTap!();
      return;
    }
    Navigator.pushNamed(context, AppRoutes.profile, arguments: true).then((_) {
      // Nama di kapsul bisa berubah setelah profil diedit.
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(oprecListViewModelProvider);
    final posts = ref.watch(visibleOprecPostsProvider);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Stack(
        children: [
          // Foto kampus di kanan atas, ditimpa lengkungan hijau seperti Home.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight * 0.42,
            child: Image.asset(
              'assets/images/bgpkm.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.topRight,
              errorBuilder: (context, error, stackTrace) =>
                  const ColoredBox(color: AppColors.brandGreen),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screenHeight * 0.48,
            child: const CustomPaint(
              painter: _HeaderCurvePainter(color: AppColors.brandGreen),
            ),
          ),
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppColors.brandGreen,
              onRefresh: _viewModel.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _Header(
                    name: _displayName,
                    onProfileTap: _openProfile,
                    onMyRegistrationsTap: _openMyRegistrations,
                  ),
                  const SizedBox(height: 24),
                  _SearchBar(
                    controller: _searchController,
                    filter: ui.filter,
                    onChanged: _viewModel.setQuery,
                    onFilterTap: () => _pickFilter(ui.filter),
                  ),
                  const SizedBox(height: 24),
                  const OprecOfflineBanner(
                    margin: EdgeInsets.fromLTRB(20, 0, 20, 16),
                  ),
                  ..._buildBody(ui, posts),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildBody(
    OprecListUiState ui,
    AsyncValue<List<OprecPost>> posts,
  ) {
    return posts.when(
      loading: () => const [
        SizedBox(
          height: 260,
          child: LoadingView(message: 'Memuat open recruitment...'),
        ),
      ],
      error: (error, _) => [
        _Panel(
          child: ErrorView(
            message: oprecErrorMessage(error),
            onRetry: _viewModel.retry,
          ),
        ),
      ],
      data: (items) {
        if (items.isEmpty) {
          final query = ui.query.trim();
          final message = query.isNotEmpty
              ? 'Tidak ada open recruitment yang cocok dengan "$query".'
              : ui.filter == OprecListStatus.open
              ? 'Belum ada open recruitment yang sedang dibuka.'
              : 'Belum ada open recruitment yang sudah ditutup.';
          return [
            _Panel(
              child: EmptyView(message: message, icon: Icons.campaign_outlined),
            ),
          ];
        }
        return [
          for (final post in items)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: OprecListCard(post: post, onTap: () => _openDetail(post)),
            ),
        ];
      },
    );
  }

  String get _displayName {
    final name = StorageService.instance.displayName;
    if (name.isEmpty) return 'You';
    return name[0].toUpperCase() + name.substring(1);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header: judul, subjudul, dan kapsul nama + avatar
// ─────────────────────────────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final String name;
  final VoidCallback onProfileTap;
  final VoidCallback onMyRegistrationsTap;
  const _Header({
    required this.name,
    required this.onProfileTap,
    required this.onMyRegistrationsTap,
  });

  @override
  Widget build(BuildContext context) {
    // Kapsul nama paling lebar 40% layar; nama panjang dipotong "...",
    // supaya judul dan tombol di kiri tetap muat di ponsel sempit.
    final maxCapsuleWidth = MediaQuery.sizeOf(context).width * 0.4;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2, right: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Mengecil bila sempit, bukan memotong "Recruitment".
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Open\nRecruitment',
                      maxLines: 2,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        height: 1.15,
                        letterSpacing: -0.5,
                        shadows: [
                          Shadow(
                            color: Color(0x33000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Jangan sampai ketinggalan loh ya',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFFE2F1E8),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Pintu masuk Pendaftaran Saya (Modul 3).
                  Material(
                    color: AppColors.surfaceCard,
                    shape: const StadiumBorder(),
                    elevation: 2,
                    child: InkWell(
                      onTap: onMyRegistrationsTap,
                      customBorder: const StadiumBorder(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.assignment_turned_in_outlined,
                              size: 18,
                              color: AppColors.brandGreen,
                            ),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Pendaftaran Saya',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brandGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onProfileTap,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                constraints: BoxConstraints(maxWidth: maxCapsuleWidth),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const ProfileAvatar(radius: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Kolom pencarian + tombol filter
// ─────────────────────────────────────────────────────────────────────────────
class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final OprecListStatus filter;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilterTap;

  const _SearchBar({
    required this.controller,
    required this.filter,
    required this.onChanged,
    required this.onFilterTap,
  });

  static final _shadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.10),
      blurRadius: 14,
      offset: const Offset(0, 4),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final filterActive = filter != OprecListStatus.open;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(18),
                boxShadow: _shadow,
              ),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => TextField(
                  controller: controller,
                  onChanged: onChanged,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Cari open recruitment',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPlaceholder,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.textPrimary,
                    ),
                    suffixIcon: value.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            icon: const Icon(Icons.close_rounded),
                            color: AppColors.iconMuted,
                            onPressed: () {
                              controller.clear();
                              onChanged('');
                            },
                          ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Badge(
            isLabelVisible: filterActive,
            smallSize: 10,
            backgroundColor: AppColors.accentGold,
            child: Material(
              color: AppColors.brandGreen,
              borderRadius: BorderRadius.circular(18),
              elevation: 3,
              shadowColor: AppColors.brandShadow,
              child: InkWell(
                onTap: onFilterTap,
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: Icon(
                    Icons.filter_list_rounded,
                    color: Colors.white,
                    semanticLabel: filterActive
                        ? 'Filter: sudah ditutup'
                        : 'Filter: sedang dibuka',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pilihan filter: Sedang dibuka / Sudah ditutup.
class _FilterSheet extends StatelessWidget {
  final OprecListStatus selected;
  const _FilterSheet({required this.selected});

  static const _labels = {
    OprecListStatus.open: ('Sedang dibuka', 'Pendaftaran masih bisa diikuti'),
    OprecListStatus.closed: ('Sudah ditutup', 'Lihat oprec yang sudah lewat'),
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: RadioGroup<OprecListStatus>(
          groupValue: selected,
          onChanged: (value) => Navigator.pop(context, value),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Tampilkan open recruitment',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              for (final status in OprecListStatus.values)
                RadioListTile<OprecListStatus>(
                  value: status,
                  activeColor: AppColors.brandGreen,
                  title: Text(_labels[status]!.$1),
                  subtitle: Text(_labels[status]!.$2),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kotak putih untuk pesan kosong / error di bawah kolom pencarian.
class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Kartu oprec: poster, nama UKM, deskripsi, tanggal tutup, tombol DAFTAR
// ─────────────────────────────────────────────────────────────────────────────
class OprecListCard extends StatelessWidget {
  final OprecPost post;
  final VoidCallback onTap;

  const OprecListCard({super.key, required this.post, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final closed = post.isClosed;

    return Material(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(24),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(12),
          // Tinggi kartu mengikuti teks (minimal 150); poster mengisi
          // tinggi itu tanpa ikut menentukan.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Poster(post: post),
                const SizedBox(width: 14),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 150),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          post.ukmName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.brandGreen,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          post.description,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textPrimary,
                            height: 1.3,
                          ),
                        ),
                        const Spacer(),
                        const SizedBox(height: 8),
                        Text(
                          'Ditutup : '
                          '${formatLongDate(post.closeDate.toLocal())}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: closed
                                ? AppColors.error
                                : AppColors.textPlaceholder,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 32,
                          child: FilledButton(
                            onPressed: onTap,
                            style: FilledButton.styleFrom(
                              backgroundColor: closed
                                  ? AppColors.iconMuted
                                  : AppColors.brandGreen,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              closed ? 'LIHAT DETAIL' : 'DAFTAR',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Poster kotak bersudut bulat; tanpa poster tampil logo UKM.
class _Poster extends StatelessWidget {
  final OprecPost post;
  const _Poster({required this.post});

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.brandBackground,
      child: Center(child: UkmLogo(assetPath: post.logoUKM, size: 56)),
    );

    // Positioned.fill: Stack tidak memakai ukuran asli gambar sebagai tinggi
    // intrinsik, jadi poster tinggi tidak memanjangkan kartu.
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 128,
        child: Stack(
          children: [
            Positioned.fill(
              child: post.posterAsset == null
                  ? placeholder
                  : AppImage(path: post.posterAsset, fallback: placeholder),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lengkungan hijau di kiri atas, menutupi sebagian foto kampus.
class _HeaderCurvePainter extends CustomPainter {
  final Color color;
  const _HeaderCurvePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.70, 0)
      ..cubicTo(w * 0.74, h * 0.24, w * 0.64, h * 0.44, w * 0.50, h * 0.58)
      ..cubicTo(w * 0.38, h * 0.72, w * 0.18, h * 0.85, 0, h * 0.93)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _HeaderCurvePainter oldDelegate) =>
      oldDelegate.color != color;
}
