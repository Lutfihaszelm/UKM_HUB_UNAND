import 'package:dio/dio.dart';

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
      final response = await _dio.put<dynamic>(path, data: data);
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
      final response = await _dio.patch<dynamic>(path, data: data);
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
        return ApiException(
          code: code,
          message: message,
          statusCode: statusCode,
          fields: fields,
        );
      }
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
}
