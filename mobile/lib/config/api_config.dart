import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Konfigurasi Base URL REST API (`/api/v1`).
///
/// Secara bawaan otomatis memilih:
/// - server bersama di Railway pada Android (emulator maupun HP)
/// - `http://localhost:3000/api/v1` pada desktop / pengujian lokal
/// Untuk server lokal, timpa saat menjalankan, mis. dari emulator:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api/v1`
class ApiConfig {
  ApiConfig._();

  static const String _definedBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_definedBaseUrl.isNotEmpty) return _definedBaseUrl;
    if (!kIsWeb && Platform.isAndroid) {
      return 'https://ukmhubunand-production.up.railway.app/api/v1';
    }
    return 'http://localhost:3000/api/v1';
  }

  /// Origin server tanpa suffix `/api/v1`, mis. `http://10.0.2.2:3000`.
  static String get originUrl {
    final base = baseUrl;
    if (base.endsWith('/api/v1')) {
      return base.substring(0, base.length - '/api/v1'.length);
    }
    return base;
  }

  /// Menormalkan path media dari backend (`/uploads/...` atau `localhost:3000`)
  /// agar dapat dimuat di Emulator Android (`10.0.2.2:3000`) maupun HP fisik,
  /// tanpa mengganggu path aset lokal (`assets/...`).
  static String? resolveMediaUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.startsWith('assets/')) return trimmed;
    if (trimmed.startsWith('/')) return '$originUrl$trimmed';
    if (trimmed.startsWith('http://localhost:3000/')) {
      return '$originUrl${trimmed.substring('http://localhost:3000'.length)}';
    }
    if (trimmed.startsWith('http://127.0.0.1:3000/')) {
      return '$originUrl${trimmed.substring('http://127.0.0.1:3000'.length)}';
    }
    return trimmed;
  }

  /// Interval polling notifikasi sesuai kontrak API (30 detik, NFR-06 <= 1 menit).
  static const Duration notificationPollInterval = Duration(seconds: 30);

  /// Mundurkan `since` sebanyak ini pada setiap polling. Notifikasi yang dibuat
  /// dalam transaksi yang belum commit saat polling sebelumnya punya
  /// `created_at` sedikit lebih awal dari `server_time`; tanpa jendela tumpang
  /// tindih ini notifikasi itu terlewat selamanya. Duplikat yang muncul akibat
  /// tumpang tindih disaring berdasarkan id di NotificationPollingService.
  static const Duration notificationSinceOverlap = Duration(minutes: 1);

  /// Timeout HTTP klien sesuai kontrak API (15 detik).
  static const Duration httpTimeout = Duration(seconds: 15);

  /// Batas waktu kirim dan terima untuk request yang membawa berkas
  /// (`FormData`): pendaftaran oprec bisa berisi beberapa berkas 2 MB, dan
  /// lewat data seluler mengunggahnya sering butuh lebih dari 15 detik.
  static const Duration uploadTimeout = Duration(minutes: 2);
}
