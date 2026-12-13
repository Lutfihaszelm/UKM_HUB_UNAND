import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/fake_oprec_repository.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/home/widgets/home_screen.dart';
import 'package:ukm_hub/utils/validators.dart';

void _ignoreOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
}

Widget _app() => ProviderScope(
  overrides: [
    oprecRepositoryProvider.overrideWithValue(
      FakeOprecRepository(posts: kDummyOprecPosts),
    ),
  ],
  child: MaterialApp(
    home: const HomeScreen(),
    onGenerateRoute: AppRoutes.onGenerateRoute,
  ),
);

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(
      1080,
      2400,
    );
    binding.platformDispatcher.views.first.devicePixelRatio = 3.0;
  });

  testWidgets('Tab UKM menampilkan Jelajahi UKM milik Modul 1', (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byIcon(Icons.apartment_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Jelajahi UKM'), findsOneWidget);
    expect(find.text('Cari Passion Anda Disini'), findsOneWidget);
    expect(find.text('AIESEC'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Kartu oprec di Home membuka Detail Oprec lalu Form (Modul 3)', (
    tester,
  ) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app());
    await tester.pump(const Duration(seconds: 3));

    final oprecTitle = find.text('Join AIESEC 2026');
    await tester.scrollUntilVisible(
      oprecTitle,
      300,
      scrollable: find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lihat Detail').first);
    await tester.tap(find.text('Lihat Detail').first);
    await tester.pumpAndSettle();

    expect(find.text('Syarat Pendaftaran'), findsOneWidget);
    expect(find.text('DAFTAR SEKARANG'), findsOneWidget);

    await tester.tap(find.text('DAFTAR SEKARANG'));
    await tester.pumpAndSettle();
    expect(find.text('Formulir Pendaftaran'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });

  group('Validators form oprec', () {
    test('nama, NIM, motivasi', () {
      expect(Validators.name('ab'), 'Minimal 3 karakter (sekarang 2)');
      expect(Validators.nim('12345'), 'NIM harus 10 digit angka');
      expect(Validators.nim('2411522010'), isNull);
      expect(
        Validators.motivation('pendek'),
        'Minimal 20 karakter (sekarang 6)',
      );
    });

    test('prodi dan batas atas sesuai API contract', () {
      expect(Validators.prodi(''), 'Program studi wajib diisi');
      expect(Validators.prodi('S'), 'Minimal 2 karakter (sekarang 1)');
      expect(Validators.prodi('Sistem Informasi'), isNull);
      expect(
        Validators.name('a' * 101),
        'Maksimal 100 karakter (sekarang 101)',
      );
      expect(Validators.motivation('a' * 1000), isNull);
    });

    test('No. WhatsApp', () {
      expect(Validators.whatsapp(''), 'No. WhatsApp wajib diisi');
      expect(Validators.whatsapp('081234567890'), isNull);
      expect(Validators.whatsapp('+62 812-3456-7890'), isNull);
      expect(Validators.whatsapp('0812345678'), isNull);
      expect(Validators.whatsapp('0812345678901'), isNull);
      expect(Validators.whatsapp('081234567'), isNotNull);
      expect(Validators.whatsapp('08123456789012'), isNotNull);
      expect(
        Validators.whatsapp('0212345678'),
        'Nomor WhatsApp tidak valid (contoh: 081234567890)',
      );
    });
  });
}
