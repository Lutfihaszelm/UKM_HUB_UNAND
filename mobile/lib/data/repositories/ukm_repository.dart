import 'package:ukm_hub/config/api_config.dart';
import 'package:ukm_hub/data/model/ukm_dummy_data.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/ukm.dart';

/// Kontrak sumber data UKM.
abstract class UkmRepository {
  Future<List<Ukm>> fetchUkms({
    String? query,
    bool onlyFollowed = false,
    int page = 1,
    int limit = 50,
  });

  Future<Ukm> fetchUkmById(String id);

  /// `PUT /ukm/{id}/follow`.
  Future<FollowResult> follow(String id);

  /// `DELETE /ukm/{id}/follow`.
  Future<FollowResult> unfollow(String id);
}

/// Implementasi remote ke PostgreSQL melalui Express `/api/v1/ukm`.
class RemoteUkmRepository implements UkmRepository {
  const RemoteUkmRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Ukm>> fetchUkms({
    String? query,
    bool onlyFollowed = false,
    int page = 1,
    int limit = 50,
  }) async {
    final trimmed = query?.trim();
    final body = await _client.getJson(
      '/ukm',
      queryParameters: {
        if (trimmed != null && trimmed.isNotEmpty) 'q': trimmed,
        if (onlyFollowed) 'followed': 'true',
        'page': page,
        'limit': limit,
      },
    );
    final rawList = body['data'];
    if (rawList is! List) return const <Ukm>[];
    final items = rawList
        .whereType<Map>()
        .map((m) => _enrichWithMetadata(Ukm.fromJson(Map<String, dynamic>.from(m))))
        .toList();

    // Tambahkan BEM KM UNAND bila server belum menyediakannya di seed database.
    final hasBemKm = items.any((u) => u.name.toLowerCase().contains('bem km'));
    if (!hasBemKm && !onlyFollowed) {
      final bemKm = kDummyUkmList.firstWhere(
        (u) => u.id == 'ukm-21',
        orElse: () => const Ukm(
          id: 'ukm-21',
          name: 'BEM KM UNAND',
          description:
              'Badan Eksekutif Mahasiswa Keluarga Mahasiswa Universitas Andalas.',
          logoUrl: 'assets/images/bemkm.png',
          bannerUrl: 'assets/images/bemkm.jpg',
        ),
      );
      final q = trimmed?.toLowerCase() ?? '';
      final matchesQuery = q.isEmpty ||
          bemKm.name.toLowerCase().contains(q) ||
          bemKm.description.toLowerCase().contains(q);
      if (matchesQuery) {
        final insertIdx = items.length >= 3 ? 3 : items.length;
        items.insert(insertIdx, bemKm);
      }
    }

    return items;
  }

  @override
  Future<Ukm> fetchUkmById(String id) async {
    if (id == 'ukm-21') {
      return kDummyUkmList.firstWhere((u) => u.id == 'ukm-21');
    }
    final body = await _client.getJson('/ukm/$id');
    final raw = body['data'];
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{});
    return _enrichWithMetadata(Ukm.fromJson(map));
  }

  @override
  Future<FollowResult> follow(String id) async {
    if (id == 'ukm-21') {
      final bemKm = kDummyUkmList.firstWhere((u) => u.id == 'ukm-21');
      return FollowResult(
        followed: true,
        followerCount: bemKm.followerCount + 1,
      );
    }
    final body = await _client.putJson('/ukm/$id/follow');
    final raw = body['data'];
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{});
    return FollowResult.fromJson(map);
  }

  @override
  Future<FollowResult> unfollow(String id) async {
    if (id == 'ukm-21') {
      final bemKm = kDummyUkmList.firstWhere((u) => u.id == 'ukm-21');
      return FollowResult(
        followed: false,
        followerCount: bemKm.followerCount,
      );
    }
    final body = await _client.deleteJson('/ukm/$id/follow');
    final raw = body['data'];
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{});
    return FollowResult.fromJson(map);
  }

  /// Melengkapi metadata visual (`category`, `icon`, `color`, `history`, dll.)
  /// yang belum ada pada skema tabel `ukm` di PostgreSQL agar filter kategori
  /// dan tampilan detail Modul 1 tetap utuh.
  Ukm _enrichWithMetadata(Ukm ukm) {
    final targetName = ukm.name.trim().toLowerCase();
    Ukm? match;
    for (final dummy in kDummyUkmList) {
      if (dummy.name.trim().toLowerCase() == targetName) {
        match = dummy;
        break;
      }
    }

    return ukm.copyWith(
      logoUrl: ApiConfig.resolveMediaUrl(ukm.logoUrl) ?? match?.logoUrl,
      bannerUrl: ApiConfig.resolveMediaUrl(ukm.bannerUrl) ?? match?.bannerUrl,
      icon: match?.icon,
      color: match?.color,
      category: match?.category ?? 'Komunitas & Organisasi',
      instagram: match?.instagram,
      email: match?.email,
      website: match?.website,
      history: match?.history,
    );
  }
}

/// Implementasi dummy dengan latensi kecil untuk unit/widget test terisolasi.
class FakeUkmRepository implements UkmRepository {
  const FakeUkmRepository({this.delay = const Duration(milliseconds: 180)});

  final Duration delay;

  @override
  Future<List<Ukm>> fetchUkms({
    String? query,
    bool onlyFollowed = false,
    int page = 1,
    int limit = 50,
  }) async {
    await Future<void>.delayed(delay);
    final normalized = query?.trim().toLowerCase() ?? '';

    if (onlyFollowed) {
      return kDummyUkmList
          .where((ukm) => ukm.followedByMe)
          .where((ukm) => _matches(ukm, normalized))
          .toList(growable: false);
    }

    return kDummyUkmList
        .where((ukm) => _matches(ukm, normalized))
        .toList(growable: false);
  }

  @override
  Future<Ukm> fetchUkmById(String id) async {
    await Future<void>.delayed(delay);
    return kDummyUkmList.firstWhere(
      (ukm) => ukm.id == id,
      orElse: () => throw StateError('UKM dengan id $id tidak ditemukan.'),
    );
  }

  @override
  Future<FollowResult> follow(String id) async {
    await Future<void>.delayed(delay);
    final ukm = await fetchUkmById(id);
    return FollowResult(followed: true, followerCount: ukm.followerCount + 1);
  }

  @override
  Future<FollowResult> unfollow(String id) async {
    await Future<void>.delayed(delay);
    final ukm = await fetchUkmById(id);
    return FollowResult(
      followed: false,
      followerCount: ukm.followerCount > 0 ? ukm.followerCount : 0,
    );
  }

  bool _matches(Ukm ukm, String query) {
    if (query.isEmpty) return true;
    return ukm.name.toLowerCase().contains(query) ||
        ukm.description.toLowerCase().contains(query) ||
        (ukm.category?.toLowerCase().contains(query) ?? false);
  }
}
