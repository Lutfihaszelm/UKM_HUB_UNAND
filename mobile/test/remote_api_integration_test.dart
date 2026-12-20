import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ukm_hub/data/repositories/auth_repository.dart';
import 'package:ukm_hub/data/repositories/notification_repository.dart';
import 'package:ukm_hub/data/repositories/post_repository.dart';
import 'package:ukm_hub/data/repositories/ukm_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/notification_service.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/notification_item.dart';
import 'package:ukm_hub/utils/validators.dart';

typedef _MockHandler = ResponseBody Function(RequestOptions options);

class _MockHttpClientAdapter implements HttpClientAdapter {
  _MockHttpClientAdapter(this._handler);

  final _MockHandler _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, dynamic> payload, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ApiClient _buildMockClient(
  _MockHandler handler, {
  String? Function()? tokenReader,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'));
  dio.httpClientAdapter = _MockHttpClientAdapter(handler);
  return ApiClient(dio: dio, tokenReader: tokenReader);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
    NotificationService.instance.endSession();
  });

  group('Validators Login & Registrasi', () {
    test('emailOrNim menerima NIM 10 digit maupun email valid', () {
      expect(Validators.emailOrNim('2411522013'), isNull);
      expect(Validators.emailOrNim('aldo@student.unand.ac.id'), isNull);
      expect(Validators.emailOrNim('241152201'), 'NIM harus 10 digit angka');
      expect(
        Validators.emailOrNim('bukan-email'),
        'Masukkan email valid atau NIM 10 digit',
      );
    });

    test('phoneNumber memvalidasi panjang digit sesuai backend', () {
      expect(Validators.phoneNumber('081234567890'), isNull);
      expect(Validators.phoneNumber('+62 812-3456-7890'), isNull);
      expect(Validators.phoneNumber('12345'), isNotNull);
    });
  });

  group('ApiClient & RemoteAuthRepository', () {
    test('menyisipkan header Bearer JWT dan menyimpan sesi login NIM', () async {
      RequestOptions? capturedMeOptions;
      final client = _buildMockClient((options) {
        if (options.path == '/auth/login' && options.method == 'POST') {
          return _jsonResponse({
            'data': {
              'token': 'jwt-aldo-123',
              'expires_in': 604800,
              'user': {
                'id': 'u-aldo',
                'nama': 'Aldo Septia Elvawan',
                'nim': '2411522013',
                'email': 'aldo@student.unand.ac.id',
                'no_hp': '081234567890',
                'is_superadmin': false,
                'managed_ukm': [
                  {'id': 'ukm-neo', 'name': 'Neo Telemetri'},
                ],
              },
            },
          });
        }
        if (options.path == '/me') {
          capturedMeOptions = options;
          return _jsonResponse({
            'data': {
              'id': 'u-aldo',
              'nama': 'Aldo Septia Elvawan',
              'nim': '2411522013',
              'email': 'aldo@student.unand.ac.id',
              'no_hp': '081234567890',
            },
          });
        }
        return _jsonResponse({}, statusCode: 404);
      });

      final repo = RemoteAuthRepository(client);
      final session = await repo.login(
        identifier: '2411522013',
        password: 'password123',
      );

      expect(session.token, 'jwt-aldo-123');
      expect(session.user.nim, '2411522013');
      expect(session.user.managedUkm.first.name, 'Neo Telemetri');
      expect(StorageService.instance.authToken, 'jwt-aldo-123');
      expect(StorageService.instance.isLoggedIn, isTrue);

      await repo.fetchMe();
      expect(
        capturedMeOptions?.headers['Authorization'],
        'Bearer jwt-aldo-123',
      );

      await repo.logout();
      expect(StorageService.instance.authToken, isNull);
      expect(StorageService.instance.isLoggedIn, isFalse);
    });

    test('memetakan kode error bahasa Indonesia sesuai kontrak API', () async {
      final client = _buildMockClient((_) {
        return _jsonResponse(
          {
            'error': {
              'code': 'INVALID_CREDENTIALS',
              'message': 'Email/NIM atau kata sandi salah.',
            },
          },
          statusCode: 401,
        );
      });

      final repo = RemoteAuthRepository(client);
      await expectLater(
        repo.login(identifier: '2411522013', password: 'wrongpass'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'INVALID_CREDENTIALS')
              .having(
                (e) => e.message,
                'message',
                'Email/NIM atau kata sandi salah.',
              )
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });
  });

  group('RemoteUkmRepository & RemotePostRepository (Modul 1)', () {
    test('memperkaya metadata kategori UKM & follow/unfollow idempoten', () async {
      final client = _buildMockClient((options) {
        if (options.path == '/ukm' && options.method == 'GET') {
          return _jsonResponse({
            'data': [
              {
                'id': 'uuid-neo',
                'name': 'Neo Telemetri',
                'description': 'UKM IT Universitas Andalas',
                'logo_url': '/uploads/public/images/neo_logo.png',
                'follower_count': 42,
                'followed_by_me': false,
                'has_open_oprec': true,
              },
            ],
          });
        }
        if (options.path == '/ukm/uuid-neo/follow' && options.method == 'PUT') {
          return _jsonResponse({
            'data': {'followed': true, 'follower_count': 43},
          });
        }
        return _jsonResponse({}, statusCode: 404);
      }, tokenReader: () => 'jwt-token');

      final repo = RemoteUkmRepository(client);
      final ukms = await repo.fetchUkms();
      expect(ukms, hasLength(2));
      expect(ukms.first.name, 'Neo Telemetri');
      expect(ukms.last.name, 'BEM KM UNAND');
      expect(ukms.first.category, isNotNull);
      expect(ukms.first.logoUrl, contains('/uploads/public/images/neo_logo.png'));

      final followRes = await repo.follow('uuid-neo');
      expect(followRes.followed, isTrue);
      expect(followRes.followerCount, 43);
    });

    test('mengambil feed scope=following & konversi detail Oprec ke Modul 3', () async {
      Map<String, dynamic>? capturedQuery;
      final client = _buildMockClient((options) {
        if (options.path == '/posts' && options.method == 'GET') {
          capturedQuery = options.queryParameters;
          return _jsonResponse({
            'data': [
              {
                'id': 'post-oprec-1',
                'category': 'oprec',
                'badge': 'Open Recruitment',
                'ukm': {
                  'id': 'uuid-aiesec',
                  'name': 'AIESEC',
                  'is_verified': true,
                },
                'title': 'Join AIESEC 2026',
                'description': 'Pendaftaran pengurus baru AIESEC.',
                'tags': ['oprec', 'leadership'],
                'published_at': '2026-04-01T08:00:00Z',
              },
            ],
          });
        }
        if (options.path == '/posts/post-oprec-1') {
          return _jsonResponse({
            'data': {
              'id': 'post-oprec-1',
              'category': 'oprec',
              'ukm': {'id': 'uuid-aiesec', 'name': 'AIESEC'},
              'title': 'Join AIESEC 2026',
              'description': 'Deskripsi singkat',
              'content': 'Deskripsi lengkap pendaftaran AIESEC.',
              'published_at': '2026-04-01T08:00:00Z',
              'oprec': {
                'open_at': '2026-04-01T00:00:00Z',
                'close_at': '2026-12-31T23:59:59Z',
                'poster_url': '/uploads/public/images/aiesec_poster.png',
                'is_closed': false,
                'requirements': ['Mahasiswa aktif Unand'],
                'terms': ['Bersedia mengikuti seleksi'],
                'required_files': [
                  {
                    'id': 'slot-cv',
                    'label': 'CV Terbaru',
                    'accept': 'pdf',
                    'is_required': true,
                  },
                ],
              },
            },
          });
        }
        return _jsonResponse({}, statusCode: 404);
      }, tokenReader: () => 'jwt-token');

      final repo = RemotePostRepository(client);
      final list = await repo.fetchPosts(scope: 'following', category: 'oprec');
      expect(capturedQuery?['scope'], 'following');
      expect(capturedQuery?['category'], 'oprec');
      expect(list, hasLength(1));

      final detail = await repo.fetchPostById('post-oprec-1');
      final oprecPost = detail.toOprecPost();
      expect(oprecPost, isNotNull);
      expect(oprecPost!.ukmName, 'AIESEC');
      expect(oprecPost.requiredFiles, hasLength(1));
      expect(oprecPost.requiredFiles.first.label, 'CV Terbaru');
    });
  });

  group('NotificationService (pesan FCM saat aplikasi terbuka)', () {
    test('panggilan pertama menyimpan server_time tanpa popup, panggilan kedua menampilkan notifikasi baru', () async {
      var callNumber = 0;
      String? secondCallSinceParam;

      final client = _buildMockClient((options) {
        callNumber++;
        if (callNumber == 1) {
          return _jsonResponse({
            'data': [
              {
                'id': 'notif-old',
                'type': 'new_post',
                'title': 'Postingan Lama',
                'body': 'Tidak boleh muncul sebagai popup saat baru login',
                'post_id': 'p-old',
                'is_read': false,
                'created_at': '2026-04-01T09:00:00Z',
              },
            ],
            'meta': {
              'unread_count': 1,
              'server_time': '2026-04-01T10:00:00.000Z',
            },
          });
        }

        secondCallSinceParam = options.queryParameters['since']?.toString();
        return _jsonResponse({
          'data': [
            {
              'id': 'notif-new-1',
              'type': 'new_post',
              'title': 'Neo Telemetri memposting pengumuman baru',
              'body': 'Workshop Flutter & Express 2026',
              'post_id': 'p-new-1',
              'is_read': false,
              'created_at': '2026-04-01T10:00:15Z',
            },
          ],
          'meta': {
            'unread_count': 2,
            'server_time': '2026-04-01T10:00:30.000Z',
          },
        });
      }, tokenReader: () => 'jwt-token');

      final repo = RemoteNotificationRepository(client);
      final presented = <NotificationItem>[];

      final firstCount = await NotificationService.instance.showNew(
        repository: repo,
        localPresenter: (item) async => presented.add(item),
      );
      expect(firstCount, 0);
      expect(presented, isEmpty);
      expect(
        StorageService.instance.lastNotificationServerTime,
        '2026-04-01T10:00:00.000Z',
      );

      final secondCount = await NotificationService.instance.showNew(
        repository: repo,
        localPresenter: (item) async => presented.add(item),
      );
      expect(secondCallSinceParam, '2026-04-01T09:59:00.000Z');
      expect(secondCount, 1);
      expect(presented, hasLength(1));
      expect(presented.first.id, 'notif-new-1');
      expect(
        StorageService.instance.lastNotificationServerTime,
        '2026-04-01T10:00:30.000Z',
      );

      final thirdCount = await NotificationService.instance.showNew(
        repository: repo,
        localPresenter: (item) async => presented.add(item),
      );
      expect(thirdCount, 0);
      expect(presented, hasLength(1));
      expect(
        StorageService.instance.shownNotificationIds,
        contains('notif-new-1'),
      );
    });

    test('saat login, notifikasi yang sudah dikirim FCM tidak ditampilkan lagi', () async {
      await StorageService.instance.setLastNotificationServerTime(
        '2026-04-01T08:00:00.000Z',
      );
      final sinceParams = <String?>[];
      var callNumber = 0;

      final client = _buildMockClient((options) {
        callNumber++;
        sinceParams.add(options.queryParameters['since']?.toString());
        final items = [
          {
            'id': 'notif-fcm',
            'type': 'registration_status',
            'title': 'Status pendaftaran berubah',
            'body': 'Sudah tampil lewat FCM saat aplikasi ditutup',
            'ref_id': 'reg-1',
            'is_read': false,
            'created_at': '2026-04-01T09:30:00Z',
          },
          if (callNumber > 1)
            {
              'id': 'notif-baru',
              'type': 'comment_reply',
              'title': 'Balasan komentar',
              'body': 'Datang saat aplikasi terbuka',
              'post_id': 'p-1',
              'is_read': false,
              'created_at': '2026-04-01T10:00:10Z',
            },
        ];
        return _jsonResponse({
          'data': items,
          'meta': {
            'unread_count': items.length,
            'server_time': callNumber == 1
                ? '2026-04-01T10:00:00.000Z'
                : '2026-04-01T10:00:20.000Z',
          },
        });
      }, tokenReader: () => 'jwt-token');

      final repo = RemoteNotificationRepository(client);
      final presented = <NotificationItem>[];

      await NotificationService.instance.markExistingAsShown(repo);
      expect(sinceParams.first, isNull);
      expect(
        StorageService.instance.lastNotificationServerTime,
        '2026-04-01T10:00:00.000Z',
      );

      final count = await NotificationService.instance.showNew(
        repository: repo,
        localPresenter: (item) async => presented.add(item),
      );
      expect(count, 1);
      expect(presented.map((item) => item.id), ['notif-baru']);
    });
  });

  group('ApiClient sesi kedaluwarsa (401 UNAUTHENTICATED)', () {
    tearDown(() => ApiClient.onSessionExpired = null);

    ResponseBody errorResponse(String code, String message) => _jsonResponse(
      {
        'error': {'code': code, 'message': message},
      },
      statusCode: 401,
    );

    test('memanggil onSessionExpired sekali walau beberapa request gagal bersamaan', () async {
      final messages = <String>[];
      final release = Completer<void>();
      ApiClient.onSessionExpired = (message) async {
        messages.add(message);
        await release.future;
      };
      final client = _buildMockClient(
        (_) => errorResponse('UNAUTHENTICATED', 'Sesi berakhir, silakan login lagi.'),
        tokenReader: () => 'jwt-kedaluwarsa',
      );

      Future<Object?> capture(Future<Object?> call) =>
          call.then<Object?>((_) => null, onError: (Object e) => e);
      final results = await Future.wait([
        capture(client.getJson('/ukm')),
        capture(client.getJson('/posts')),
      ]);

      expect(results, everyElement(isA<ApiException>()));
      expect(messages, ['Sesi berakhir, silakan login lagi.']);
      release.complete();
    });

    test('salah kata sandi saat login tidak dianggap sesi kedaluwarsa', () async {
      var called = false;
      ApiClient.onSessionExpired = (_) async {
        called = true;
      };
      final client = _buildMockClient(
        (_) => errorResponse('INVALID_CREDENTIALS', 'Email/NIM atau kata sandi salah.'),
        tokenReader: () => null,
      );

      await expectLater(
        client.postJson('/auth/login', data: {'identifier': 'x', 'password': 'y'}),
        throwsA(isA<ApiException>()),
      );
      expect(called, isFalse);
    });
  });
}
