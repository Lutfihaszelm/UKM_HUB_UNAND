import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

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

  static String get originUrl {
    final base = baseUrl;
    if (base.endsWith('/api/v1')) {
      return base.substring(0, base.length - '/api/v1'.length);
    }
    return base;
  }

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

  static const Duration notificationPollInterval = Duration(seconds: 30);

  static const Duration notificationSinceOverlap = Duration(minutes: 1);

  static const Duration httpTimeout = Duration(seconds: 15);

  static const Duration uploadTimeout = Duration(minutes: 2);
}
