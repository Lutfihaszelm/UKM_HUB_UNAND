import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/modul1_providers.dart';
import 'package:ukm_hub/data/repositories/ukm_repository.dart';
import 'package:ukm_hub/data/services/follow_store.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/feed_provider.dart';

/// Menyimpan UKM yang diikuti pengguna.
///
/// Saat terhubung ke REST API ([RemoteUkmRepository]), daftar awal disinkronkan
/// dari `GET /ukm?followed=true` lalu disimpan ke [FollowStore] sebagai cache
/// lokal. Method [toggleFollow] memakai pendekatan optimistic UI dan memanggil
/// `PUT/DELETE /ukm/{id}/follow`.
final followedUkmIdsProvider =
    AsyncNotifierProvider<FollowedUkmIdsNotifier, Set<String>>(
      FollowedUkmIdsNotifier.new,
    );

class FollowedUkmIdsNotifier extends AsyncNotifier<Set<String>> {
  FollowStore get _store => const FollowStore();

  @override
  Future<Set<String>> build() async {
    final repository = ref.watch(ukmRepositoryProvider);
    if (repository is RemoteUkmRepository) {
      try {
        final followedUkms = await repository.fetchUkms(
          onlyFollowed: true,
          limit: 100,
        );
        final ids = {for (final ukm in followedUkms) ukm.id};
        await _store.save(ids);
        return ids;
      } catch (_) {
        return _store.load();
      }
    }
    return _store.load();
  }

  bool isFollowing(String ukmId) {
    return state.value?.contains(ukmId) ?? false;
  }

  Future<void> toggleFollow(String ukmId) async {
    final current = state.value ?? <String>{};
    final wasFollowing = current.contains(ukmId);

    final updated = Set<String>.from(current);
    if (wasFollowing) {
      updated.remove(ukmId);
    } else {
      updated.add(ukmId);
    }

    // Optimistic: badge dan tombol langsung berubah.
    state = AsyncData(updated);

    try {
      final repository = ref.read(ukmRepositoryProvider);
      if (wasFollowing) {
        await repository.unfollow(ukmId);
      } else {
        await repository.follow(ukmId);
      }
      await _store.save(updated);
      if (repository is RemoteUkmRepository) {
        ref.invalidate(feedPostsProvider);
      }
    } catch (_) {
      // Kembalikan state bila repository gagal.
      state = AsyncData(current);
      rethrow;
    }
  }
}

/// Versi boolean untuk widget yang hanya butuh status satu UKM.
final isFollowingUkmProvider = Provider.family<bool, String>((ref, ukmId) {
  return ref.watch(followedUkmIdsProvider).value?.contains(ukmId) ?? false;
});

/// Jumlah pengikut yang ditampilkan setelah status follow lokal diterapkan.
int followerCountForDisplay({
  required int baseCount,
  required bool followedByMe,
  required bool following,
}) {
  if (followedByMe == following) return baseCount;
  final adjusted = following ? baseCount + 1 : baseCount - 1;
  return adjusted < 0 ? 0 : adjusted;
}
