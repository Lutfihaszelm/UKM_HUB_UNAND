import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/fake_oprec_repository.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/home/widgets/home_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_list_screen.dart';

void _ignoreOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
}

OprecPost _post(String id, String ukm, String description, DateTime close) =>
    OprecPost(
      id: id,
      ukmName: ukm,
      logoUKM: null,
      title: 'Oprec $ukm',
      description: description,
      closeDate: close,
      requiredFiles: const [
        RequiredFile(id: 'ktm', label: 'KTM', accept: FileAccept.image),
      ],
    );

final _posts = [
  _post('neo', 'Neo Telemetri', 'Divisi programming dan multimedia.',
      DateTime(2030, 2, 28)),
  _post('aiesec', 'AIESEC', 'Organisasi kepemudaan internasional.',
      DateTime(2030, 8, 17)),
  _post('mapala', 'MAPALA', 'Pecinta alam Universitas Andalas.',
      DateTime(2020, 1, 5)),
];

Widget _app(FakeOprecRepository repo, {Widget? home}) => ProviderScope(
      overrides: [oprecRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        onGenerateRoute: AppRoutes.onGenerateRoute,
        home: home ?? const Scaffold(body: OprecListScreen()),
      ),
    );

FakeOprecRepository _repo({bool error = false}) => FakeOprecRepository(
      latency: Duration.zero,
      simulateNetworkError: error,
      posts: _posts,
    );

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(1080, 2400);
    binding.platformDispatcher.views.first.devicePixelRatio = 3.0;
  });

  testWidgets('Bawaan hanya menampilkan oprec yang sedang dibuka',
      (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo()));
    await tester.pumpAndSettle();

    expect(find.text('Open\nRecruitment'), findsOneWidget);
    expect(find.text('Jangan sampai ketinggalan loh ya'), findsOneWidget);
    expect(find.text('AIESEC'), findsOneWidget);
    expect(find.text('Neo Telemetri'), findsOneWidget);
    expect(find.text('MAPALA'), findsNothing);
    expect(find.text('Ditutup : 17 Agustus 2030'), findsOneWidget);
    expect(find.text('DAFTAR'), findsNWidgets(2));

    final neoY = tester.getTopLeft(find.text('Neo Telemetri')).dy;
    final aiesecY = tester.getTopLeft(find.text('AIESEC')).dy;
    expect(neoY, lessThan(aiesecY));
  });

  testWidgets('Pencarian menyaring nama UKM dan deskripsi', (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'kepemudaan');
    await tester.pump();
    expect(find.text('AIESEC'), findsOneWidget);
    expect(find.text('Neo Telemetri'), findsNothing);

    await tester.enterText(find.byType(TextField), 'tidak ada');
    await tester.pump();
    expect(
      find.text('Tidak ada open recruitment yang cocok dengan "tidak ada".'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pump();
    expect(find.text('DAFTAR'), findsNWidgets(2));
  });

  testWidgets('Filter "Sudah ditutup" memuat oprec yang sudah lewat',
      (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sudah ditutup'));
    await tester.pumpAndSettle();

    expect(find.text('MAPALA'), findsOneWidget);
    expect(find.text('AIESEC'), findsNothing);
    expect(find.text('Ditutup : 5 Januari 2020'), findsOneWidget);
    expect(find.text('LIHAT DETAIL'), findsOneWidget);
    expect(find.text('DAFTAR'), findsNothing);
  });

  testWidgets('DAFTAR membuka detail oprec', (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('DAFTAR').first);
    await tester.pumpAndSettle();

    expect(find.byType(OprecListScreen), findsNothing);
    expect(find.text('Ditutup : 28 Februari 2030'), findsOneWidget);
    expect(find.text('DAFTAR SEKARANG'), findsOneWidget);
  });

  testWidgets('Gagal memuat menampilkan pesan dan tombol Coba Lagi',
      (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo(error: true)));
    await tester.pumpAndSettle();

    expect(
      find.text('Tidak dapat terhubung ke server. Periksa koneksi internetmu.'),
      findsOneWidget,
    );
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('Tab ke-3 Home membuka daftar Open Recruitment', (tester) async {
    _ignoreOverflow();
    await tester.pumpWidget(_app(_repo(), home: const HomeScreen()));
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(find.byIcon(Icons.assignment_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(OprecListScreen), findsOneWidget);
    expect(find.text('Cari open recruitment'), findsOneWidget);
  });

  testWidgets('Header tidak overflow di layar 393 dengan nama panjang',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'auth_username': 'Lutfi Hazel Muhammad Nama Yang Sangat Panjang'});
    await StorageService.instance.init();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(FakeOprecRepository(
      latency: Duration.zero,
      posts: const [],
    )));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Pendaftaran Saya'), findsOneWidget);
    final capsule = tester.getSize(find.ancestor(
      of: find.textContaining('Lutfi Hazel'),
      matching: find.byType(Container),
    ).first);
    expect(capsule.width, lessThanOrEqualTo(393 * 0.4));
  });

  testWidgets('Kartu oprec milik UKM yang dikelola menampilkan LIHAT DETAIL',
      (tester) async {
    _ignoreOverflow();
    final organizerPost = OprecPost(
      id: 'aiesec',
      ukmName: 'AIESEC',
      logoUKM: null,
      title: 'Oprec AIESEC',
      description: 'Organisasi kepemudaan internasional.',
      closeDate: DateTime(2030, 8, 17),
      isOrganizer: true,
    );
    await tester.pumpWidget(_app(FakeOprecRepository(
      latency: Duration.zero,
      posts: [organizerPost],
    )));
    await tester.pumpAndSettle();

    expect(find.text('AIESEC'), findsOneWidget);
    expect(find.text('DAFTAR'), findsNothing);
    expect(find.text('LIHAT DETAIL'), findsOneWidget);
  });
}
