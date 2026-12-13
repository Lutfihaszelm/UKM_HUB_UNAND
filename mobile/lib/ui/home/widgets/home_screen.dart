import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/config/modul1_providers.dart';
import 'package:ukm_hub/data/repositories/legacy_ukm_repository.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/domain/models/post.dart';
import 'package:ukm_hub/domain/models/ukm.dart' as modul1;
import 'package:ukm_hub/ui/core/widgets/app_image.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/jelajahi_ukm_provider.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/jelajahi_ukm_screen.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/post_card.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_list_screen.dart';
import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/ui/core/widgets/profile_avatar.dart';
import 'package:ukm_hub/ui/core/widgets/state_views.dart';
import 'package:ukm_hub/ui/core/widgets/ukm_logo.dart';
import 'package:ukm_hub/ui/post_detail/widgets/post_share_sheet.dart';
import 'package:ukm_hub/ui/profile/widgets/profile_screen.dart';

enum ViewStatus { loading, success, error }

/// Halaman Beranda "UKM Hub Unand" (gabungan).
///
/// - Tab 0 (Home)   : desain beranda baru (header, banner slider, carousel
///                    postingan, search bar) + section Open Recruitment (Modul 3).
/// - Tab 1 (UKM)    : JelajahiUkmScreen (Modul 1).
/// - Tab 2 (Oprec)  : OprecListScreen (Modul 3).
/// - Tab 3 (Profil) : membuka route AppRoutes.profile.
class HomeScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const HomeScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Warna Utama & Tema
  static const Color primaryGreen = Color(0xFF2C6E49);
  static const Color backgroundColor = Color(0xFFEBF1EC);
  static const Color navPillColor = Color(0xFF427C5C);

  // State loading data (dari modul teman)
  final _repository = UkmRepository();
  ViewStatus _status = ViewStatus.loading;
  String _errorMessage = '';
  final bool _simulateError = false;

  // Indeks aktif Bottom Navigation Bar
  int _selectedNavIndex = 0;
  int _previousNavIndex = 0;

  // Banner Carousel State
  late final PageController _bannerController;
  int _currentBannerIndex = 0;

  // Post Carousel State
  late final PageController _postController;
  int _currentPostIndex = 0;

  // Data Banner Slider
  final List<_BannerItem> _banners = const [
    _BannerItem(
      imageAsset: 'assets/images/bemkm.jpg',
      badgeText: 'BEM KM UNAND',
      logoAsset: 'assets/images/bemkm.png',
      ukmKeyword: 'BEM KM',
    ),
    _BannerItem(
      imageAsset: 'assets/images/fotoaiesec.jpg',
      badgeText: 'AIESEC UNAND',
      logoAsset: 'assets/images/logoaiesec.jpg',
      ukmKeyword: 'AIESEC',
    ),
    _BannerItem(
      imageAsset: 'assets/images/firetech.jpeg',
      badgeText: 'NEO TELEMETRI',
      logoAsset: 'assets/images/logoneo.png',
      ukmKeyword: 'Neo Telemetri',
    ),
    _BannerItem(
      imageAsset: 'assets/images/mapala.jpeg',
      badgeText: 'MAPALA UNAND',
      logoAsset: 'assets/images/mapalalogo.png',
      ukmKeyword: 'MAPALA',
    ),
  ];

  // State pencarian & filter postingan Beranda
  final TextEditingController _postSearchController = TextEditingController();
  String _postSearchQuery = '';
  String? _selectedUkmId;
  String? _selectedUkmName;
  late Stream<List<Post>> _postsStream;

  @override
  void initState() {
    super.initState();
    _selectedNavIndex = widget.initialTabIndex.clamp(0, 3);
    _bannerController = PageController();
    _postController = PageController(viewportFraction: 0.78);
    _postsStream = PostStreamHub.instance.watchPosts(
      ref.read(postRepositoryProvider),
    );
    _loadItems();
  }

  @override
  void dispose() {
    _bannerController.dispose();
    _postController.dispose();
    _postSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    if (_status != ViewStatus.loading) {
      setState(() => _status = ViewStatus.loading);
    }
    try {
      await _repository.fetchUkms(simulateError: _simulateError);
      if (!mounted) return;
      setState(() {
        _status = ViewStatus.success;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _status = ViewStatus.error;
      });
    }
  }

  /// Home dan Open Recruitment berlatar hijau muda; Jelajahi UKM putih; Profil hijau tua.
  Color get _tabBackground => switch (_selectedNavIndex) {
        1 => Colors.white,
        3 => primaryGreen,
        _ => backgroundColor,
      };

  void _openProfile() {
    setState(() {
      if (_selectedNavIndex != 3) {
        _previousNavIndex = _selectedNavIndex;
      }
      _selectedNavIndex = 3;
    });
  }

  void _onNavTap(int index) {
    setState(() {
      if (index == 3 && _selectedNavIndex != 3) {
        _previousNavIndex = _selectedNavIndex;
      }
      _selectedNavIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _tabBackground,
      body: _buildTabBody(),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  /// Isi tiap tab bottom navigation (integrasi modul).
  Widget _buildTabBody() {
    return switch (_selectedNavIndex) {
      0 => _buildHomeTab(), // Home feed
      1 => JelajahiUkmScreen(onProfileTap: _openProfile), // Jelajahi UKM (Modul 1)
      2 => OprecListScreen(onProfileTap: _openProfile), // Daftar Open Recruitment (Modul 3)
      3 => ProfileScreen(
          isCurrentUser: true,
          showBottomNav: false,
          showBackButton: true,
          onBackTap: () => setState(() => _selectedNavIndex = _previousNavIndex),
        ),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _buildHomeTab() {
    return switch (_status) {
      ViewStatus.loading => const LoadingView(),
      ViewStatus.error => ErrorView(message: _errorMessage, onRetry: _loadItems),
      ViewStatus.success => _buildHomeContent(),
    };
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Konten Home: desain baru + section Open Recruitment (Modul 3)
  // ─────────────────────────────────────────────────────────────────────────────
  Future<void> _refreshHome() async {
    await Future.wait([
      PostStreamHub.instance.refreshPosts(ref.read(postRepositoryProvider)),
      ref.refresh(ukmListProvider.future).then((_) {}, onError: (_) {}),
    ]);
    ref.invalidate(openOprecPostsProvider);
  }

  Widget _buildHomeContent() {
    final screenHeight = MediaQuery.of(context).size.height;
    final carouselHeight = (screenHeight * 0.40).clamp(280.0, 340.0).toDouble();

    return Stack(
      children: [
        // 1. Background Image 'bgpkm.jpg' tetap diam saat konten digulir
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: screenHeight * 0.46,
          child: Image.asset(
            'assets/images/bgpkm.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.topRight,
            errorBuilder: (context, error, stackTrace) {
              return Container(color: primaryGreen);
            },
          ),
        ),

        // 2. Lengkungan hijau organik tetap diam saat konten digulir
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: screenHeight * 0.52,
          child: CustomPaint(
            painter: _HeaderGreenCurvePainter(color: primaryGreen),
          ),
        ),

        // 3. Konten utama (hanya konten yang di-scroll)
        SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: primaryGreen,
            onRefresh: _refreshHome,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 10),
                  _buildBannerSlider(screenHeight),
                  const SizedBox(height: 12),

                  // Carousel postingan (tinggi tetap agar bisa di dalam scroll)
                  SizedBox(
                    height: carouselHeight,
                    child: _buildPostinganCarousel(),
                  ),

                  const SizedBox(height: 10),
                  _buildSearchAndFilterBar(),
                  const SizedBox(height: 20),

                  // Section Open Recruitment (Modul 3)
                  _buildOprecSection(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Section Open Recruitment
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildOprecSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Open Recruitment',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              // Membuka tab Open Recruitment (Modul 3).
              GestureDetector(
                onTap: () => setState(() => _selectedNavIndex = 2),
                behavior: HitTestBehavior.opaque,
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Consumer(
            builder: (context, ref, _) => Column(
              children: [
                for (final post
                    in ref.watch(openOprecPostsProvider).value ??
                        const <OprecPost>[])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OprecCard(post: post),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 1. Header: "MyUKM HubUnand" & Kapsul "You [Avatar]"
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Text(
              'MyUKM\nHubUnand',
              style: TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.w900,
                height: 1.15,
                letterSpacing: -0.5,
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _openProfile,
              borderRadius: BorderRadius.circular(22),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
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
                    Text(
                      _currentDisplayTitleName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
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

  // ─────────────────────────────────────────────────────────────────────────────
  // 2. Banner Slider (Swipeable + Dots Indicator interaktif)
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildBannerSlider(double screenHeight) {
    final bannerHeight = (screenHeight * 0.21).clamp(160.0, 195.0).toDouble();

    return Container(
      height: bannerHeight,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            PageView.builder(
              controller: _bannerController,
              onPageChanged: (index) {
                setState(() {
                  _currentBannerIndex = index;
                });
              },
              itemCount: _banners.length,
              itemBuilder: (context, index) {
                final banner = _banners[index];
                return GestureDetector(
                  onTap: () => _openUkmFromBanner(banner),
                  behavior: HitTestBehavior.opaque,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                    Image.asset(
                      banner.imageAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: const Color(0xFF1E293B),
                          child: const Center(
                            child: Icon(Icons.image, color: Colors.white54, size: 48),
                          ),
                        );
                      },
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withValues(alpha: 0.25),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: Image.asset(
                                banner.logoAsset,
                                width: 18,
                                height: 18,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(
                                    Icons.school_rounded,
                                    color: primaryGreen,
                                    size: 16,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              banner.badgeText,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                );
              },
            ),
            Positioned(
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: primaryGreen.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    _banners.length,
                    (index) {
                      final isActive = _currentBannerIndex == index;
                      return GestureDetector(
                        onTap: () {
                          _bannerController.animateToPage(
                            index,
                            duration: const Duration(milliseconds: 320),
                            curve: Curves.easeInOut,
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: isActive ? 14 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: isActive
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 3. Carousel Postingan Horizontal (StreamBuilder dari database)
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildPostinganCarousel() {
    return StreamBuilder<List<Post>>(
      stream: _postsStream,
      initialData: PostStreamHub.instance.latestPosts,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Gagal memuat postingan',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => PostStreamHub.instance.refreshPosts(
                      ref.read(postRepositoryProvider),
                    ),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          );
        }

        final allPosts = snapshot.data;
        if (allPosts == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final query = _postSearchQuery.trim().toLowerCase();
        final filtered = allPosts.where((post) {
          if (_selectedUkmId != null && post.author.id != _selectedUkmId) {
            return false;
          }
          if (query.isEmpty) return true;
          return post.title.toLowerCase().contains(query) ||
              post.description.toLowerCase().contains(query) ||
              post.author.name.toLowerCase().contains(query) ||
              post.tags.any((t) => t.toLowerCase().contains(query));
        }).toList(growable: false);

        if (filtered.isEmpty) {
          return Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.search_off_rounded,
                    size: 34,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedUkmName != null
                        ? 'Belum ada postingan dari $_selectedUkmName'
                        : 'Postingan tidak ditemukan',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  if (_selectedUkmId != null || query.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _selectedUkmId = null;
                          _selectedUkmName = null;
                          _postSearchController.clear();
                          _postSearchQuery = '';
                          _currentPostIndex = 0;
                        });
                      },
                      child: const Text('Reset Filter'),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return PageView.builder(
          controller: _postController,
          onPageChanged: (index) {
            setState(() {
              _currentPostIndex = index;
            });
          },
          physics: const BouncingScrollPhysics(),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final post = filtered[index];
            final isCenter = _currentPostIndex == index;

            return AnimatedScale(
              scale: isCenter ? 1.0 : 0.96,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: _buildPostCard(post),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPostCard(Post post) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () async {
              await Navigator.pushNamed(
                context,
                AppRoutes.ukmPostDetail,
                arguments: post,
              );
              if (!mounted) return;
              PostStreamHub.instance.refreshPosts(
                ref.read(postRepositoryProvider),
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Gambar postingan + logo UKM bundar di kanan atas
                Expanded(
                  flex: 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppImage(
                        path: post.bannerUrl,
                        fit: BoxFit.cover,
                        fallback: _buildThumbnailFallback(post),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.25),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.1),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.22),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: AppImage(
                                path: post.author.logoUrl,
                                fit: BoxFit.contain,
                                fallback: const Icon(
                                  Icons.groups_rounded,
                                  color: Color(0xFF0A4D3C),
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Info postingan: judul, panah, likes, comments, share
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              post.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                                height: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            post.likedByMe
                                ? Icons.favorite
                                : Icons.favorite_border_rounded,
                            color: const Color(0xFFE53935),
                            size: 16,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${post.likeCount}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Color(0xFF64748B),
                            size: 15,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${post.commentCount}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: () => showPostShareSheet(
                              context,
                              postId: post.id,
                              title: post.title,
                              description: post.description,
                              authorName: post.author.name,
                            ),
                            behavior: HitTestBehavior.opaque,
                            child: const Icon(
                              Icons.open_in_new_rounded,
                              color: Color(0xFF64748B),
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 4. Search Bar ("Jelajahi postingan") & Filter UKM Button
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildSearchAndFilterBar() {
    final hasFilter = _selectedUkmId != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF1E293B),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _postSearchController,
                          onChanged: (value) {
                            setState(() {
                              _postSearchQuery = value;
                              _currentPostIndex = 0;
                            });
                            if (_postController.hasClients) {
                              _postController.jumpToPage(0);
                            }
                          },
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF0F172A),
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Jelajahi postingan',
                            hintStyle: TextStyle(
                              color: Color(0xFF9E9E9E),
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      if (_postSearchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _postSearchController.clear();
                            setState(() {
                              _postSearchQuery = '';
                              _currentPostIndex = 0;
                            });
                            if (_postController.hasClients) {
                              _postController.jumpToPage(0);
                            }
                          },
                          child: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: primaryGreen,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: primaryGreen.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _showUkmFilterSheet,
                        borderRadius: BorderRadius.circular(16),
                        child: const Center(
                          child: Icon(
                            Icons.menu_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (hasFilter)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (_selectedUkmName != null) ...[
            const SizedBox(height: 8),
            InputChip(
              label: Text(
                'Filter: $_selectedUkmName',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: primaryGreen,
                ),
              ),
              backgroundColor: Colors.white,
              deleteIconColor: primaryGreen,
              onDeleted: () {
                setState(() {
                  _selectedUkmId = null;
                  _selectedUkmName = null;
                  _currentPostIndex = 0;
                });
                if (_postController.hasClients) {
                  _postController.jumpToPage(0);
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openUkmFromBanner(_BannerItem banner) async {
    try {
      final ukms = ref.read(ukmListProvider).value ??
          await ref.read(ukmRepositoryProvider).fetchUkms();
      final keyword = banner.ukmKeyword.toLowerCase();
      modul1.Ukm? match;
      for (final ukm in ukms) {
        if (ukm.name.toLowerCase().contains(keyword)) {
          match = ukm;
          break;
        }
      }
      if (!mounted) return;
      if (match != null) {
        Navigator.pushNamed(context, AppRoutes.ukmDetail, arguments: match);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Profil ${banner.badgeText} tidak ditemukan.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal membuka profil UKM.')),
      );
    }
  }

  Future<void> _showUkmFilterSheet() async {
    List<modul1.Ukm> ukms = ref.read(ukmListProvider).value ?? const [];
    if (ukms.isEmpty) {
      try {
        ukms = await ref.read(ukmRepositoryProvider).fetchUkms();
      } catch (_) {}
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.65,
            ),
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
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Filter Berdasarkan UKM',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.all_inclusive_rounded,
                          color: primaryGreen,
                        ),
                        title: const Text(
                          'Semua UKM',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: _selectedUkmId == null
                            ? const Icon(Icons.check_rounded, color: primaryGreen)
                            : null,
                        onTap: () {
                          setState(() {
                            _selectedUkmId = null;
                            _selectedUkmName = null;
                            _currentPostIndex = 0;
                          });
                          if (_postController.hasClients) {
                            _postController.jumpToPage(0);
                          }
                          Navigator.pop(sheetContext);
                        },
                      ),
                      for (final ukm in ukms)
                        ListTile(
                          leading: const Icon(
                            Icons.groups_rounded,
                            color: primaryGreen,
                          ),
                          title: Text(ukm.name),
                          trailing: _selectedUkmId == ukm.id
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: primaryGreen,
                                )
                              : null,
                          onTap: () {
                            setState(() {
                              _selectedUkmId = ukm.id;
                              _selectedUkmName = ukm.name;
                              _currentPostIndex = 0;
                            });
                            if (_postController.hasClients) {
                              _postController.jumpToPage(0);
                            }
                            Navigator.pop(sheetContext);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // 5. Bottom Navigation Bar
  // ─────────────────────────────────────────────────────────────────────────────
  Widget _buildBottomNavigationBar() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Container(
      color: _tabBackground,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 12,
            right: 12,
            bottom: bottomPadding,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xFFC7D7CD),
                  width: 1.5,
                ),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: EdgeInsets.only(bottom: bottomPadding > 0 ? bottomPadding * 0.4 : 0),
            height: 64 + (bottomPadding > 0 ? bottomPadding * 0.4 : 0),
            decoration: const BoxDecoration(
              color: primaryGreen,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  index: 0,
                  icon: Icons.home_outlined,
                  isActive: _selectedNavIndex == 0,
                ),
                _buildNavItem(
                  index: 1,
                  icon: Icons.apartment_outlined,
                  isActive: _selectedNavIndex == 1,
                ),
                _buildNavItem(
                  index: 2,
                  icon: Icons.assignment_outlined,
                  isActive: _selectedNavIndex == 2,
                ),
                _buildNavItem(
                  index: 3,
                  icon: Icons.person_outline_rounded,
                  isActive: _selectedNavIndex == 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required bool isActive,
  }) {
    return GestureDetector(
      onTap: () => _onNavTap(index),
      behavior: HitTestBehavior.opaque,
      child: isActive
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: navPillColor,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.35),
                  width: 1.2,
                ),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 24,
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Icon(
                icon,
                color: Colors.white,
                size: 26,
              ),
            ),
    );
  }

  // ── Helper: Nama tampilan untuk tombol kapsul pojok kanan atas ──────────
  String get _currentDisplayTitleName {
    final name = StorageService.instance.displayName;
    if (name.isEmpty) return 'You';
    return name[0].toUpperCase() + name.substring(1);
  }

  // ── Helper: Fallback widget jika thumbnail asset tidak ditemukan ─────────
  Widget _buildThumbnailFallback(Post post) {
    final gradient = postCategoryGradient(post.category);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.article_rounded,
          color: Colors.white70,
          size: 40,
        ),
      ),
    );
  }
}

/// Kartu ringkas postingan oprec di Home. Tap -> Detail Open Recruitment.
class _OprecCard extends StatelessWidget {
  final OprecPost post;
  const _OprecCard({required this.post});

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF2C6E49);
    final close = post.closeDate;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UkmLogo(assetPath: post.logoUKM, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.ukmName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pendaftaran dibuka',
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
              Text(
                'Sampai ${close.day}/${close.month}/${close.year}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFD97706),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 38,
            child: ElevatedButton(
              onPressed: () => Navigator.pushNamed(
                context,
                AppRoutes.oprecDetail,
                arguments: post,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Lihat Detail',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Model Data Item Banner Slider
// ─────────────────────────────────────────────────────────────────────────────
class _BannerItem {
  final String imageAsset;
  final String badgeText;
  final String logoAsset;
  final String ukmKeyword;

  const _BannerItem({
    required this.imageAsset,
    required this.badgeText,
    required this.logoAsset,
    required this.ukmKeyword,
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Painter Lengkungan Hijau Organik (#2C6E49)
// ─────────────────────────────────────────────────────────────────────────────
class _HeaderGreenCurvePainter extends CustomPainter {
  final Color color;

  const _HeaderGreenCurvePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width * 0.64, 0);

    path.cubicTo(
      size.width * 0.66,
      size.height * 0.20,
      size.width * 0.52,
      size.height * 0.36,
      size.width * 0.45,
      size.height * 0.50,
    );

    path.cubicTo(
      size.width * 0.38,
      size.height * 0.66,
      size.width * 0.16,
      size.height * 0.82,
      0,
      size.height * 0.90,
    );

    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _HeaderGreenCurvePainter oldDelegate) =>
      oldDelegate.color != color;
}