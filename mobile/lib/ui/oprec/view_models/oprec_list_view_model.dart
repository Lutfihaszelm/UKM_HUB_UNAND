import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';

/// Pesan error yang aman ditampilkan ke user dari error apa pun.
String oprecErrorMessage(Object error) => error is RegistrationException
    ? error.message
    : 'Terjadi kesalahan. Coba lagi.';

/// Error ditampilkan bersama tombol "Coba Lagi", jadi tidak dicoba ulang
/// otomatis oleh Riverpod.
Duration? oprecNoRetry(int retryCount, Object error) => null;

/// Pilihan user di layar daftar oprec.
class OprecListUiState {
  final OprecListStatus filter;
  final String query;

  const OprecListUiState({this.filter = OprecListStatus.open, this.query = ''});

  OprecListUiState copyWith({OprecListStatus? filter, String? query}) =>
      OprecListUiState(
        filter: filter ?? this.filter,
        query: query ?? this.query,
      );
}

/// ViewModel tab Open Recruitment: menyimpan filter dan kata kunci, dan
/// memuat ulang data. Layar hanya membaca state dan memanggil method ini.
class OprecListViewModel extends Notifier<OprecListUiState> {
  @override
  OprecListUiState build() => const OprecListUiState();

  void setFilter(OprecListStatus filter) =>
      state = state.copyWith(filter: filter);

  void setQuery(String query) => state = state.copyWith(query: query);

  /// Tarik untuk muat ulang. Error tetap tampil lewat [oprecPostsProvider].
  Future<void> refresh() async {
    final provider = oprecPostsProvider(state.filter);
    ref.invalidate(provider);
    try {
      await ref.read(provider.future);
    } catch (_) {}
  }

  /// Coba Lagi setelah error.
  void retry() => ref.invalidate(oprecPostsProvider(state.filter));
}

final oprecListViewModelProvider =
    NotifierProvider.autoDispose<OprecListViewModel, OprecListUiState>(
      OprecListViewModel.new,
    );

/// Data oprec per filter (GET /oprec?status=...). Yang dibuka: tenggat
/// terdekat di atas; yang ditutup: yang paling baru ditutup di atas.
final oprecPostsProvider = FutureProvider.autoDispose
    .family<List<OprecPost>, OprecListStatus>((ref, status) async {
      final posts = [
        ...await ref
            .watch(oprecRepositoryProvider)
            .fetchOprecPosts(status: status),
      ];
      posts.sort(
        (a, b) => status == OprecListStatus.open
            ? a.closeDate.compareTo(b.closeDate)
            : b.closeDate.compareTo(a.closeDate),
      );
      return posts;
    }, retry: oprecNoRetry);

/// Hasil akhir untuk layar: data filter aktif yang disaring kata kunci
/// (pencarian di sisi klien).
final visibleOprecPostsProvider =
    Provider.autoDispose<AsyncValue<List<OprecPost>>>((ref) {
      final ui = ref.watch(oprecListViewModelProvider);
      final q = ui.query.trim().toLowerCase();
      return ref.watch(oprecPostsProvider(ui.filter)).whenData((posts) {
        if (q.isEmpty) return posts;
        return posts
            .where(
              (p) =>
                  p.ukmName.toLowerCase().contains(q) ||
                  p.title.toLowerCase().contains(q) ||
                  p.description.toLowerCase().contains(q),
            )
            .toList();
      });
    });
