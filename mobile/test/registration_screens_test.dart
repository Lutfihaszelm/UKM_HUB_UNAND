import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/fake_oprec_repository.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/core/themes/oprec_theme.dart';
import 'package:ukm_hub/ui/oprec/widgets/my_registrations_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_detail_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_form_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_list_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/registration_detail_screen.dart';

/// Font test (Ahem) jauh lebih lebar dari font asli, jadi peringatan overflow
/// layout diabaikan; yang diuji adalah isi dan perilaku layar.
void _ignoreOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
}

final _post = OprecPost(
  id: 'oprec-aiesec',
  ukmName: 'AIESEC',
  logoUKM: null,
  title: 'Join AIESEC 2030',
  description: 'Organisasi kepemudaan internasional.',
  closeDate: DateTime(2030, 8, 17),
  requiredFiles: const [
    RequiredFile(id: 'ktm', label: 'KTM', accept: FileAccept.image),
  ],
);

FakeOprecRepository _repo() =>
    FakeOprecRepository(latency: Duration.zero, posts: [_post]);

Future<Registration> _register(FakeOprecRepository repo) =>
    repo.submitRegistration(
      post: _post,
      name: 'Nama Mahasiswa',
      nim: '2411520000',
      prodi: 'Sistem Informasi',
      whatsapp: '081234567890',
      motivation: 'Saya ingin belajar dan berkontribusi.',
      files: {'ktm': XFile.fromData(Uint8List(1024), path: 'ktm.jpg')},
    );

/// Scrollable milik ListView form (bukan Scrollable di dalam TextField).
final _formScroll = find
    .descendant(
      of: find.byType(OprecFormScreen),
      matching: find.byType(Scrollable),
    )
    .first;

Widget _app(FakeOprecRepository repo, Widget home) => ProviderScope(
  overrides: [oprecRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: buildOprecTheme(),
    onGenerateRoute: AppRoutes.onGenerateRoute,
    home: home,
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

  group('Pendaftaran Saya', () {
    testWidgets('kosong menampilkan petunjuk mendaftar', (tester) async {
      _ignoreOverflow();
      await tester.pumpWidget(_app(_repo(), const MyRegistrationsScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Kamu belum mendaftar'), findsOneWidget);
    });

    testWidgets('menampilkan UKM, judul oprec, dan status', (tester) async {
      _ignoreOverflow();
      final repo = _repo();
      await tester.runAsync(() => _register(repo));
      await tester.pumpWidget(_app(repo, const MyRegistrationsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('AIESEC'), findsOneWidget);
      expect(find.text('Join AIESEC 2030'), findsOneWidget);
      expect(find.text('Menunggu'), findsOneWidget);

      await tester.tap(find.byType(RegistrationCard));
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationDetailScreen), findsOneWidget);
    });
  });

  group('Detail pendaftaran', () {
    testWidgets('menampilkan riwayat, data, berkas, dan tombol aksi', (
      tester,
    ) async {
      _ignoreOverflow();
      final repo = _repo();
      final r = (await tester.runAsync(() => _register(repo)))!;
      await tester.pumpWidget(
        _app(repo, RegistrationDetailScreen(registrationId: r.id)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Riwayat Status'), findsOneWidget);
      expect(find.text('Menunggu'), findsNWidgets(2)); // chip + garis waktu
      expect(find.textContaining('oleh kamu'), findsOneWidget);
      expect(find.textContaining('sampai 17 Agustus 2030'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('KTM'), 200);
      expect(find.text('2411520000'), findsOneWidget);
      expect(find.text('Sistem Informasi'), findsOneWidget);
      expect(find.text('ktm.jpg · 1 KB'), findsOneWidget);
      expect(find.text('Batalkan'), findsOneWidget);
      expect(find.text('Ubah Data'), findsOneWidget);
    });

    testWidgets('batal lewat dialog konfirmasi menjadi Dibatalkan', (
      tester,
    ) async {
      _ignoreOverflow();
      final repo = _repo();
      final r = (await tester.runAsync(() => _register(repo)))!;
      await tester.pumpWidget(
        _app(repo, RegistrationDetailScreen(registrationId: r.id)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      expect(find.text('Batalkan pendaftaran?'), findsOneWidget);

      // "Tidak" menutup dialog tanpa mengubah apa pun.
      await tester.tap(find.text('Tidak'));
      await tester.pumpAndSettle();
      expect(
        (await tester.runAsync(() => repo.fetchRegistration(r.id)))!.status,
        RegistrationStatus.menunggu,
      );

      await tester.tap(find.text('Batalkan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Batalkan'));
      await tester.pumpAndSettle();

      expect(find.text('Pendaftaran dibatalkan.'), findsOneWidget);
      expect(find.text('Dibatalkan'), findsNWidgets(2));
      expect(find.text('Batalkan'), findsNothing);
      expect(find.text('Ubah Data'), findsNothing);
      expect(
        (await tester.runAsync(() => repo.fetchRegistration(r.id)))!.status,
        RegistrationStatus.dibatalkan,
      );
    });

    testWidgets('status dari admin tampil dengan catatan dan terkunci', (
      tester,
    ) async {
      _ignoreOverflow();
      final repo = _repo();
      final r = (await tester.runAsync(() => _register(repo)))!;
      repo.simulateAdminStatusChange(
        r.id,
        RegistrationStatus.wawancara,
        note: 'Wawancara Senin pukul 10.00 di sekretariat.',
      );
      await tester.pumpWidget(
        _app(repo, RegistrationDetailScreen(registrationId: r.id)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Wawancara'), findsNWidgets(2));
      expect(
        find.text('Wawancara Senin pukul 10.00 di sekretariat.'),
        findsOneWidget,
      );
      expect(find.textContaining('oleh pengurus UKM'), findsOneWidget);
      expect(
        find.textContaining('sudah diproses tidak bisa diubah'),
        findsOneWidget,
      );
      expect(find.text('Batalkan'), findsNothing);
    });

    testWidgets('ubah data lewat form mode ubah', (tester) async {
      _ignoreOverflow();
      final repo = _repo();
      final r = (await tester.runAsync(() => _register(repo)))!;
      await tester.pumpWidget(
        _app(repo, RegistrationDetailScreen(registrationId: r.id)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ubah Data'));
      await tester.pumpAndSettle();

      expect(find.text('Ubah Pendaftaran'), findsOneWidget);
      expect(find.text('Nama Mahasiswa'), findsOneWidget); // terisi data lama
      final save = find.text('SIMPAN PERUBAHAN');

      // Tanpa perubahan: tidak dikirim.
      await tester.scrollUntilVisible(save, 300, scrollable: _formScroll);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Belum ada data yang diubah.'), findsOneWidget);
      expect(
        find.text('Sudah terunggah. Pilih lagi untuk mengganti.'),
        findsOneWidget,
      );
      // Tunggu SnackBar hilang supaya tidak menutupi tombol simpan.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Sistem Informasi'),
        -300,
        scrollable: _formScroll,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Sistem Informasi'),
        'Informatika',
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(save, 300, scrollable: _formScroll);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.byType(RegistrationDetailScreen), findsOneWidget);
      expect(find.text('Perubahan pendaftaran disimpan.'), findsOneWidget);
      final saved = (await tester.runAsync(
        () => repo.fetchRegistration(r.id),
      ))!;
      expect(saved.prodi, 'Informatika');
      expect(saved.name, 'Nama Mahasiswa');
      expect(saved.files.single.name, 'ktm.jpg'); // berkas lama tetap
    });
  });

  group('Pintu masuk', () {
    testWidgets('tombol di header tab Open Recruitment', (tester) async {
      _ignoreOverflow();
      await tester.pumpWidget(
        _app(_repo(), const Scaffold(body: OprecListScreen())),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pendaftaran Saya'));
      await tester.pumpAndSettle();
      expect(find.byType(MyRegistrationsScreen), findsOneWidget);
    });

    testWidgets('detail oprec mengenali pendaftaran yang sudah ada', (
      tester,
    ) async {
      _ignoreOverflow();
      final repo = _repo();
      await tester.runAsync(() => _register(repo));
      await tester.pumpWidget(
        _app(repo, OprecDetailScreen(post: _post, repository: repo)),
      );
      await tester.pumpAndSettle();

      final button = find.text('SUDAH MENDAFTAR · MENUNGGU');
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationDetailScreen), findsOneWidget);
    });
  });
}
