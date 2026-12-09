import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/user.dart';

/// Hasil autentikasi `POST /auth/login` atau `POST /auth/register`.
class AuthSession {
  const AuthSession({
    required this.token,
    required this.expiresIn,
    required this.user,
  });

  final String token;
  final int expiresIn;
  final User user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final userRaw = json['user'];
    final userMap = userRaw is Map<String, dynamic>
        ? userRaw
        : (userRaw is Map
              ? Map<String, dynamic>.from(userRaw)
              : const <String, dynamic>{});
    return AuthSession(
      token: (json['token'] ?? '').toString(),
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 604800,
      user: User.fromJson(userMap),
    );
  }
}

/// Kontrak autentikasi untuk login (Email/NIM), registrasi, sesi `/me`, & logout.
abstract class AuthRepository {
  Future<AuthSession> login({
    required String identifier,
    required String password,
  });

  Future<AuthSession> register({
    required String nama,
    required String nim,
    required String email,
    required String password,
    required String noHp,
  });

  Future<User> fetchMe();

  Future<void> logout();
}

class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository(this._client);

  final ApiClient _client;

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    final body = await _client.postJson(
      '/auth/login',
      data: {
        'identifier': identifier.trim(),
        'password': password,
      },
    );
    final data = _extractDataMap(body);
    final session = AuthSession.fromJson(data);
    await _persistSession(session);
    return session;
  }

  @override
  Future<AuthSession> register({
    required String nama,
    required String nim,
    required String email,
    required String password,
    required String noHp,
  }) async {
    final body = await _client.postJson(
      '/auth/register',
      data: {
        'nama': nama.trim(),
        'nim': nim.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'no_hp': noHp.trim().replaceAll(RegExp(r'[\s-]'), ''),
      },
    );
    final data = _extractDataMap(body);
    final session = AuthSession.fromJson(data);
    await _persistSession(session);
    return session;
  }

  @override
  Future<User> fetchMe() async {
    final body = await _client.getJson('/me');
    final data = _extractDataMap(body);
    final user = User.fromJson(data);
    final initial = user.nama.trim().isNotEmpty
        ? user.nama.trim()[0].toUpperCase()
        : 'U';
    await StorageService.instance.saveLoginSession(
      username: user.nama,
      email: user.email,
      avatarInitial: initial,
      token: StorageService.instance.authToken,
      userJson: user.toJson(),
    );
    return user;
  }

  @override
  Future<void> logout() async {
    await StorageService.instance.clearLoginSession();
  }

  Future<void> _persistSession(AuthSession session) async {
    final cleanName = session.user.nama.trim();
    final initial = cleanName.isNotEmpty ? cleanName[0].toUpperCase() : 'U';
    await StorageService.instance.saveLoginSession(
      username: cleanName.isNotEmpty ? cleanName : session.user.nim,
      email: session.user.email,
      avatarInitial: initial,
      token: session.token,
      userJson: session.user.toJson(),
    );
  }

  Map<String, dynamic> _extractDataMap(Map<String, dynamic> body) {
    final raw = body['data'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const <String, dynamic>{};
  }
}
