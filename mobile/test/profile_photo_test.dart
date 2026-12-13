import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/data/repositories/auth_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/user.dart';
import 'package:ukm_hub/ui/core/widgets/app_image.dart';
import 'package:ukm_hub/ui/core/widgets/profile_avatar.dart';
import 'package:ukm_hub/ui/profile/view_models/profile_photo_view_model.dart';
import 'package:ukm_hub/ui/profile/widgets/profile_screen.dart';

const _avatarUrl = 'http://localhost:3000/uploads/public/avatars/1-ab-foto.png';

Map<String, dynamic> _userJson({String? avatarUrl}) => {
  'id': 'u3',
  'nama': 'Lutfi Hazel Muhammad',
  'nim': '2411522010',
  'email': 'lutfi@student.unand.ac.id',
  'no_hp': '081234567003',
  'avatar_url': avatarUrl,
  'is_superadmin': false,
  'managed_ukm': <Object>[],
};

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    await requestStream?.drain<void>();
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object payload, {int status = 200}) =>
    ResponseBody.fromString(
      jsonEncode(payload),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

(RemoteAuthRepository, _FakeAdapter) _repo(
  ResponseBody Function(RequestOptions options) handler,
) {
  final adapter = _FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:3000/api/v1'))
    ..httpClientAdapter = adapter;
  return (
    RemoteAuthRepository(ApiClient(dio: dio, tokenReader: () => 'tok')),
    adapter,
  );
}

/// Repository palsu untuk ViewModel: mencatat panggilan, hasil bisa diatur.
class _FakeAuthRepository implements AuthRepository {
  int uploads = 0;
  int deletes = 0;
  Object? error;

  @override
  Future<User> uploadAvatar(XFile photo) async {
    uploads++;
    if (error != null) throw error!;
    return User.fromJson(_userJson(avatarUrl: _avatarUrl));
  }

  @override
  Future<User> deleteAvatar() async {
    deletes++;
    if (error != null) throw error!;
    return User.fromJson(_userJson());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tmp;
  late XFile smallPhoto;
  late XFile bigPhoto;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('avatar_test');
    final sep = Platform.pathSeparator;
    smallPhoto = XFile(
      (File(
        '${tmp.path}${sep}foto.png',
      )..writeAsBytesSync(Uint8List(1024))).path,
    );
    bigPhoto = XFile(
      (File(
        '${tmp.path}${sep}besar.png',
      )..writeAsBytesSync(Uint8List(kMaxAvatarBytes + 1))).path,
    );
  });
  tearDownAll(() => tmp.deleteSync(recursive: true));

  setUp(() async {
    SharedPreferences.setMockInitialValues({'auth_jwt_token': 'tok'});
    await StorageService.instance.init();
  });

  group('User.avatarUrl', () {
    test('membaca avatar_url, kosong dianggap null', () {
      expect(
        User.fromJson(_userJson(avatarUrl: _avatarUrl)).avatarUrl,
        _avatarUrl,
      );
      expect(User.fromJson(_userJson()).avatarUrl, isNull);
      expect(User.fromJson(_userJson(avatarUrl: '  ')).avatarUrl, isNull);
      expect(
        User.fromJson({..._userJson()}..remove('avatar_url')).avatarUrl,
        isNull,
      );
    });

    test('toJson menyimpan avatar_url untuk sesi lokal', () {
      final user = User.fromJson(_userJson(avatarUrl: _avatarUrl));
      expect(User.fromJson(user.toJson()).avatarUrl, _avatarUrl);
    });
  });

  group('RemoteAuthRepository foto profil', () {
    test(
      'uploadAvatar mengirim multipart field avatar dan menyimpan sesi',
      () async {
        final (repo, adapter) = _repo(
          (_) => _json({'data': _userJson(avatarUrl: _avatarUrl)}),
        );

        final user = await repo.uploadAvatar(smallPhoto);

        final req = adapter.last!;
        expect(req.method, 'PUT');
        expect(req.path, '/me/avatar');
        expect(req.headers['Authorization'], 'Bearer tok');
        expect(
          req.headers[Headers.contentTypeHeader],
          startsWith('multipart/form-data; boundary='),
        );
        final form = req.data as FormData;
        expect(form.files.single.key, 'avatar');
        expect(form.files.single.value.filename, 'foto.png');
        expect(user.avatarUrl, _avatarUrl);
        // Sesi lokal ikut diperbarui, token tidak hilang.
        expect(StorageService.instance.userJson!['avatar_url'], _avatarUrl);
        expect(StorageService.instance.authToken, 'tok');
      },
    );

    test('deleteAvatar memanggil DELETE dan avatar menjadi null', () async {
      final (repo, adapter) = _repo((_) => _json({'data': _userJson()}));

      final user = await repo.deleteAvatar();

      expect(adapter.last!.method, 'DELETE');
      expect(adapter.last!.path, '/me/avatar');
      expect(user.avatarUrl, isNull);
      expect(StorageService.instance.userJson!['avatar_url'], isNull);
    });

    test('error server diteruskan sebagai ApiException', () async {
      final (repo, _) = _repo(
        (_) => _json({
          'error': {
            'code': 'UNSUPPORTED_FILE_TYPE',
            'message': 'Foto profil harus JPG, PNG, atau WebP.',
          },
        }, status: 415),
      );

      await expectLater(
        repo.uploadAvatar(smallPhoto),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Foto profil harus JPG, PNG, atau WebP.',
          ),
        ),
      );
    });
  });

  group('ProfilePhotoViewModel', () {
    ProviderContainer container(_FakeAuthRepository repo) {
      final c = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(c.dispose);
      // Jaga provider autoDispose tetap hidup selama test.
      c.listen(profilePhotoViewModelProvider, (_, _) {});
      return c;
    }

    test('unggah berhasil memperbarui user yang login', () async {
      final repo = _FakeAuthRepository();
      final c = container(repo);

      final error = await c
          .read(profilePhotoViewModelProvider.notifier)
          .upload(smallPhoto);

      expect(error, isNull);
      expect(repo.uploads, 1);
      expect(c.read(currentUserProvider)!.avatarUrl, _avatarUrl);
      expect(c.read(profilePhotoViewModelProvider), isFalse);
    });

    // Regresi: saat galeri/kamera terbuka, aplikasi di latar belakang dan
    // tidak ada layar yang memakai ViewModel. Dulu provider autoDispose
    // dibuang di tengah unggahan ("Cannot use the Ref ... after it has been
    // disposed") dan user melihat "Gagal membuka foto".
    test('unggah tetap selesai walau tidak ada layar yang memakai ViewModel',
        () async {
      final repo = _FakeAuthRepository();
      final c = ProviderContainer(overrides: [
        authRepositoryProvider.overrideWithValue(repo),
      ]);
      addTearDown(c.dispose);

      final error =
          await c.read(profilePhotoViewModelProvider.notifier).upload(smallPhoto);

      expect(error, isNull);
      expect(repo.uploads, 1);
      expect(c.read(currentUserProvider)!.avatarUrl, _avatarUrl);
    });

    test('foto lebih dari 2 MB ditolak tanpa memanggil server', () async {
      final repo = _FakeAuthRepository();
      final c = container(repo);

      final error = await c
          .read(profilePhotoViewModelProvider.notifier)
          .upload(bigPhoto);

      expect(error, 'Ukuran foto maksimal 2 MB.');
      expect(repo.uploads, 0);
    });

    test('error server menjadi pesan untuk user', () async {
      final repo = _FakeAuthRepository()
        ..error = const ApiException(
          code: 'FILE_TOO_LARGE',
          message: 'Ukuran berkas maksimal 2 MB.',
          statusCode: 413,
        );
      final c = container(repo);

      final error = await c
          .read(profilePhotoViewModelProvider.notifier)
          .upload(smallPhoto);

      expect(error, 'Ukuran berkas maksimal 2 MB.');
      expect(c.read(currentUserProvider)?.avatarUrl, isNull);
      expect(c.read(profilePhotoViewModelProvider), isFalse);
    });

    test('hapus foto mengembalikan avatar ke null', () async {
      final repo = _FakeAuthRepository();
      final c = container(repo);
      c
          .read(currentUserProvider.notifier)
          .setUser(User.fromJson(_userJson(avatarUrl: _avatarUrl)));

      final error = await c
          .read(profilePhotoViewModelProvider.notifier)
          .remove();

      expect(error, isNull);
      expect(repo.deletes, 1);
      expect(c.read(currentUserProvider)!.avatarUrl, isNull);
    });
  });

  group('ProfileAvatar', () {
    Widget app(ProviderContainer c) => UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(
        home: Scaffold(body: Center(child: ProfileAvatar(radius: 20))),
      ),
    );

    testWidgets('tanpa foto menampilkan inisial nama', (tester) async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(currentUserProvider.notifier).setUser(User.fromJson(_userJson()));

      await tester.pumpWidget(app(c));

      expect(find.text('L'), findsOneWidget);
      expect(find.byType(AppImage), findsNothing);
    });

    testWidgets('dengan foto memakai URL server dan ikut berganti', (
      tester,
    ) async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(currentUserProvider.notifier).setUser(User.fromJson(_userJson()));
      await tester.pumpWidget(app(c));
      expect(find.byType(AppImage), findsNothing);

      c
          .read(currentUserProvider.notifier)
          .setUser(User.fromJson(_userJson(avatarUrl: _avatarUrl)));
      await tester.pump();

      final image = tester.widget<AppImage>(find.byType(AppImage));
      expect(image.path, _avatarUrl);
    });
  });

  group('ProfileScreen', () {
    testWidgets('menampilkan foto server dan bisa menghapusnya', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repo = _FakeAuthRepository();
      final c = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(c.dispose);
      c
          .read(currentUserProvider.notifier)
          .setUser(User.fromJson(_userJson(avatarUrl: _avatarUrl)));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.pump();
      expect(tester.widget<AppImage>(find.byType(AppImage)).path, _avatarUrl);

      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Galeri'), findsOneWidget);
      expect(find.text('Kamera'), findsOneWidget);
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(repo.deletes, 1);
      expect(find.text('Foto profil dihapus.'), findsOneWidget);
      expect(find.byType(AppImage), findsNothing);
      expect(c.read(currentUserProvider)!.avatarUrl, isNull);
    });

    testWidgets('tanpa foto, pilihan Hapus tidak muncul', (tester) async {
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
        ],
      );
      addTearDown(c.dispose);
      c.read(currentUserProvider.notifier).setUser(User.fromJson(_userJson()));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(home: ProfileScreen()),
        ),
      );
      await tester.tap(find.byIcon(Icons.camera_alt_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Galeri'), findsOneWidget);
      expect(find.text('Hapus'), findsNothing);
    });
  });
}
