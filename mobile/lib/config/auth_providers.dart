import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/data/repositories/auth_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/user.dart';

/// Klien HTTP tunggal untuk seluruh repository remote.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Menyimpan token JWT aktif secara reaktif agar seluruh provider Modul 1
/// otomatis beralih antara data sesi autentikasi nyata dan fallback pengujian.
final authTokenProvider = NotifierProvider<AuthTokenNotifier, String?>(
  AuthTokenNotifier.new,
);

class AuthTokenNotifier extends Notifier<String?> {
  @override
  String? build() {
    final saved = StorageService.instance.authToken?.trim();
    if (saved == null || saved.isEmpty) return null;
    return saved;
  }

  void setToken(String? token) {
    final cleaned = token?.trim();
    state = (cleaned == null || cleaned.isEmpty) ? null : cleaned;
  }
}

/// Profil mahasiswa yang sedang login (`/me` atau hasil login/register).
final currentUserProvider = NotifierProvider<CurrentUserNotifier, User?>(
  CurrentUserNotifier.new,
);

class CurrentUserNotifier extends Notifier<User?> {
  @override
  User? build() {
    final json = StorageService.instance.userJson;
    if (json == null) return null;
    return User.fromJson(json);
  }

  void setUser(User? user) {
    state = user;
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return RemoteAuthRepository(ref.watch(apiClientProvider));
});
