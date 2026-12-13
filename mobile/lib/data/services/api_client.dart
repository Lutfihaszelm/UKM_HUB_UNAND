import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'package:ukm_hub/config/api_config.dart';
import 'package:ukm_hub/data/services/storage_service.dart';

/// Representasi error standar dari backend `/api/v1` sesuai `docs/api-contract.md`.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.fields = const {},
  });

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, String> fields;

  @override
  String toString() => message;
}

/// Klien HTTP terpusat berbasis Dio untuk seluruh komunikasi ke `/api/v1`.
///
/// Menambahkan header `Authorization: Bearer <token>` secara otomatis bila sesi
/// login tersedia dan memetakan error JSON backend ke [ApiException] berbahasa
/// Indonesia.
class ApiClient {
  ApiClient({
    Dio? dio,
    String? Function()? tokenReader,
  })  : _tokenReader = tokenReader ?? (() => StorageService.instance.authToken),
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.baseUrl,
                connectTimeout: ApiConfig.httpTimeout,
                receiveTimeout: ApiConfig.httpTimeout,
                sendTimeout: ApiConfig.httpTimeout,
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _tokenReader()?.trim();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  final Dio _dio;
  final String? Function() _tokenReader;

  /// Dipanggil saat server menolak token sesi yang sedang aktif (401
  /// `UNAUTHENTICATED`), misalnya JWT sudah lewat 7 hari. Didaftarkan di
  /// `app.dart`: logout lalu kembali ke layar Login.
  static Future<void> Function(String message)? onSessionExpired;
  static bool _handlingExpiredSession = false;

  Dio get rawDio => _dio;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
      );
      return _normalizeBody(response.data);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: _optionsFor(data),
      );
      return _normalizeBody(response.data);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Object? data,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: data,
        options: _optionsFor(data),
      );
      return _normalizeBody(response.data);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Object? data,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: data,
        options: _optionsFor(data),
      );
      return _normalizeBody(response.data);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<Map<String, dynamic>> deleteJson(
    String path, {
    Object? data,
  }) async {
    try {
      final response = await _dio.delete<dynamic>(path, data: data);
      return _normalizeBody(response.data);
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  /// Request berisi berkas mendapat batas waktu lebih longgar
  /// ([ApiConfig.uploadTimeout]); request biasa tetap 15 detik.
  static Options? _optionsFor(Object? data) => data is FormData
      ? Options(
          sendTimeout: ApiConfig.uploadTimeout,
          receiveTimeout: ApiConfig.uploadTimeout,
        )
      : null;

  Map<String, dynamic> _normalizeBody(dynamic raw) {
    if (raw == null) return const <String, dynamic>{};
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{'data': raw};
  }

  ApiException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;

    if (data is Map) {
      final rawError = data['error'];
      if (rawError is Map) {
        final code = (rawError['code'] ?? 'SERVER_ERROR').toString();
        final message = (rawError['message'] ??
                'Terjadi kesalahan pada server. Silakan coba lagi.')
            .toString();
        final rawFields = rawError['fields'];
        final fields = <String, String>{};
        if (rawFields is Map) {
          for (final entry in rawFields.entries) {
            fields[entry.key.toString()] = entry.value.toString();
          }
        }
        final apiError = ApiException(
          code: code,
          message: message,
          statusCode: statusCode,
          fields: fields,
        );
        _reportExpiredSession(error.requestOptions, apiError);
        return apiError;
      }
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      // Pesan ke user dibuat umum; jenis aslinya tetap terlihat di terminal.
      debugPrint(
        '[ApiClient] ${error.type.name} pada '
        '${error.requestOptions.method} ${error.requestOptions.path}: '
        '${error.message ?? error.error}',
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.connectionError) {
      return ApiException(
        code: 'NETWORK_ERROR',
        message: 'Tidak dapat terhubung ke server. Periksa koneksi internetmu.',
        statusCode: statusCode,
      );
    }

    return ApiException(
      code: 'SERVER_ERROR',
      message: 'Terjadi kesalahan saat memproses permintaan.',
      statusCode: statusCode,
    );
  }

  /// Salah kata sandi saat login (`INVALID_CREDENTIALS`) tidak memicu ini.
  /// Request lama yang membawa token sebelum logout juga diabaikan, dan
  /// beberapa request yang gagal bersamaan hanya memicu satu kali logout.
  void _reportExpiredSession(RequestOptions request, ApiException error) {
    if (error.statusCode != 401 || error.code != 'UNAUTHENTICATED') return;

    final currentToken = _tokenReader()?.trim();
    if (currentToken == null || currentToken.isEmpty) return;
    if (request.headers['Authorization'] != 'Bearer $currentToken') return;

    final callback = onSessionExpired;
    if (callback == null || _handlingExpiredSession) return;
    _handlingExpiredSession = true;
    unawaited(
      Future<void>.sync(() => callback(error.message))
          .catchError((Object _) {})
          .whenComplete(() => _handlingExpiredSession = false),
    );
  }
}
