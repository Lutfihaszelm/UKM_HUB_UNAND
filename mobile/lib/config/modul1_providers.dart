import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/data/repositories/ukm_repository.dart';

/// Provider repository Modul 1.
///
/// Ketika pengguna sudah login (token JWT tersedia di [authTokenProvider]),
/// seluruh fitur Modul 1 otomatis berkomunikasi langsung ke REST API PostgreSQL
/// (`/api/v1`). Saat dijalankan pada lingkungan widget test tanpa sesi login,
/// otomatis menggunakan Fake Repository agar test tetap deterministik.
final ukmRepositoryProvider = Provider<UkmRepository>((ref) {
  final token = ref.watch(authTokenProvider);
  if (token != null && token.isNotEmpty) {
    return RemoteUkmRepository(ref.watch(apiClientProvider));
  }
  return const FakeUkmRepository();
});

final postRepositoryProvider = Provider<PostRepository>((ref) {
  final token = ref.watch(authTokenProvider);
  if (token != null && token.isNotEmpty) {
    return RemotePostRepository(ref.watch(apiClientProvider));
  }
  return const FakePostRepository();
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  final token = ref.watch(authTokenProvider);
  if (token != null && token.isNotEmpty) {
    return RemoteNotificationRepository(ref.watch(apiClientProvider));
  }
  return FakeNotificationRepository();
});
