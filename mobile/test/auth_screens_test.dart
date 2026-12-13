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
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/widgets/login_screen.dart';
import 'package:ukm_hub/ui/auth/widgets/register_screen.dart';

/// Repository palsu: mencatat data registrasi, hasil bisa diatur.
class _FakeAuthRepository implements AuthRepository {
  Map<String, String>? registered;
  ApiException? registerError;

  @override
  Future<AuthSession> register({
    required String nama,
    required String nim,
    required String email,
    required String password,
    required String noHp,
  }) async {
    if (registerError != null) throw registerError!;
    registered = {
      'nama': nama,
      'nim': nim,
      'email': email,
      'password': password,
      'no_hp': noHp,
    };
    return AuthSession(
      token: 'tok',
      expiresIn: 604800,
      user: User(id: 'u1', nama: nama, nim: nim, email: email, noHp: noHp),
    );
  }

  @override
  Future<User> uploadAvatar(XFile photo) => throw UnimplementedError();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(_FakeAuthRepository repo, {Widget home = const LoginScreen()}) =>
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: home,
        routes: {
          AppRoutes.register: (_) => const RegisterScreen(),
          AppRoutes.home: (_) => const Scaffold(body: Text('BERANDA')),
        },
      ),
    );

void _phone(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _fill(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.instance.init();
  });

  testWidgets('Login menampilkan isi sesuai desain', (tester) async {
    _phone(tester, const Size(400, 844));
    await tester.pumpWidget(_app(_FakeAuthRepository()));

    expect(find.text('Login UKMHUBUNAND'), findsOneWidget);
    expect(find.text('Ayo kenali PKM yang ada di UNAND'), findsOneWidget);
    expect(find.text('Email/NIM'), findsOneWidget);
    expect(find.text('Kata Sandi'), findsOneWidget);
    expect(find.text('Masukkan email atau NIM'), findsOneWidget);
    expect(find.text('Masukkan kata sandi'), findsOneWidget);
    expect(find.text('Ingat saya'), findsOneWidget);
    expect(find.text('Masuk Sekarang'), findsOneWidget);
    expect(find.text('Aktivasi Akun'), findsOneWidget);
    expect(find.text('Made by : dull boys mobile'), findsOneWidget);
  });

  testWidgets('Login kosong menampilkan pesan validasi', (tester) async {
    _phone(tester, const Size(400, 844));
    await tester.pumpWidget(_app(_FakeAuthRepository()));

    await tester.tap(find.text('Masuk Sekarang'));
    await tester.pump();

    expect(find.text('Email atau NIM wajib diisi'), findsOneWidget);
  });

  testWidgets('Aktivasi Akun membuka registrasi dan bisa kembali',
      (tester) async {
    _phone(tester, const Size(400, 844));
    await tester.pumpWidget(_app(_FakeAuthRepository()));

    await tester.tap(find.text('Aktivasi Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar & Masuk'), findsOneWidget);
    expect(find.text('Nomor HP/WhatsApp'), findsOneWidget);

    await tester.tap(find.byTooltip('Kembali ke login'));
    await tester.pumpAndSettle();
    expect(find.text('Login UKMHUBUNAND'), findsOneWidget);
  });

  testWidgets('Registrasi mengirim data lalu masuk ke beranda',
      (tester) async {
    _phone(tester, const Size(400, 844));
    final repo = _FakeAuthRepository();
    await tester.pumpWidget(_app(repo, home: const RegisterScreen()));

    await _fill(tester, 'Nama Lengkap', 'Lutfi Hazel Muhammad');
    await _fill(tester, 'NIM', '2411522010');
    await _fill(tester, 'Email', 'lutfi@student.unand.ac.id');
    await _fill(tester, 'Nomor HP/WhatsApp', '081234567003');
    await _fill(tester, 'Kata Sandi', 'rahasia123');
    await tester.ensureVisible(find.text('Daftar & Masuk'));
    await tester.tap(find.text('Daftar & Masuk'));
    await tester.pumpAndSettle();

    expect(repo.registered, {
      'nama': 'Lutfi Hazel Muhammad',
      'nim': '2411522010',
      'email': 'lutfi@student.unand.ac.id',
      'password': 'rahasia123',
      'no_hp': '081234567003',
    });
    expect(find.text('BERANDA'), findsOneWidget);
  });

  testWidgets('Registrasi gagal menampilkan pesan dari server',
      (tester) async {
    _phone(tester, const Size(400, 844));
    final repo = _FakeAuthRepository()
      ..registerError = const ApiException(
        code: 'NIM_TAKEN',
        message: 'NIM sudah terdaftar.',
        statusCode: 409,
      );
    await tester.pumpWidget(_app(repo, home: const RegisterScreen()));

    await _fill(tester, 'Nama Lengkap', 'Lutfi Hazel Muhammad');
    await _fill(tester, 'NIM', '2411522010');
    await _fill(tester, 'Email', 'lutfi@student.unand.ac.id');
    await _fill(tester, 'Nomor HP/WhatsApp', '081234567003');
    await _fill(tester, 'Kata Sandi', 'rahasia123');
    await tester.ensureVisible(find.text('Daftar & Masuk'));
    await tester.tap(find.text('Daftar & Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('NIM sudah terdaftar.'), findsOneWidget);
    expect(find.text('BERANDA'), findsNothing);
  });

  // Aturan proyek: layar muat di ponsel sempit dan teks diperbesar 130%.
  for (final (name, size) in [
    ('iPhone SE', const Size(375, 667)),
    ('Android kecil', const Size(360, 740)),
  ]) {
    for (final screen in [const LoginScreen(), const RegisterScreen()]) {
      testWidgets(
          '${screen.runtimeType} tidak overflow di $name, teks 130%',
          (tester) async {
        _phone(tester, size, textScale: 1.3);
        await tester.pumpWidget(_app(_FakeAuthRepository(), home: screen));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
