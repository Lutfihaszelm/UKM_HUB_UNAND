import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/data/repositories/cached_oprec_repository.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/data/services/oprec_database.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_list_screen.dart';

final _now = DateTime.utc(2026, 12, 13, 12);

OprecPost _post(String id, DateTime closeAt, {String ukm = 'Neo Telemetri'}) =>
    OprecPost(
      id: id,
      ukmName: ukm,
      title: 'Oprec $ukm',
      description: 'Divisi programming dan multimedia.',
      closeDate: closeAt.toLocal(),
      logoUKM: 'https://server/uploads/logo.png',
      posterAsset: null,
      requirements: const ['Mahasiswa aktif', 'IPK minimal 3.00'],
      requiredFiles: const [
        RequiredFile(id: 'slot-ktm', label: 'KTM', accept: FileAccept.image),
        RequiredFile(
          id: 'slot-cv',
          label: 'CV',
          accept: FileAccept.pdf,
          isRequired: false,
        ),
      ],
      terms: const ['Data benar'],
    );

Registration _reg(
  String id, {
  RegistrationStatus status = RegistrationStatus.menunggu,
  List<StatusChange> history = const [],
  RegistrationPost? post,
  DateTime? submittedAt,
}) => Registration(
  id: id,
  postId: 'p1',
  name: 'Lutfi Hazel Muhammad',
  nim: '2411522010',
  prodi: 'Sistem Informasi',
  whatsapp: '081234567003',
  motivation: 'Ingin belajar',
  files: const [
    RegistrationFile(
      requiredFileId: 'slot-ktm',
      label: 'KTM',
      name: 'ktm.jpg',
      sizeBytes: 1024,
      mime: 'image/jpeg',
    ),
  ],
  status: status,
  canModify: status == RegistrationStatus.menunggu,
  createdAt: submittedAt ?? DateTime.utc(2026, 12, 10, 2, 5),
  updatedAt: DateTime.utc(2026, 12, 11, 3),
  history: history,
  post: post,
);

final _history = [
  StatusChange(
    fromStatus: null,
    toStatus: RegistrationStatus.menunggu,
    changedBy: 'mahasiswa',
    changedAt: DateTime.utc(2026, 12, 10, 2, 5),
  ),
  StatusChange(
    fromStatus: RegistrationStatus.menunggu,
    toStatus: RegistrationStatus.seleksi,
    note: 'Berkas lengkap',
    changedBy: 'admin',
    changedAt: DateTime.utc(2026, 12, 12, 8),
  ),
];

final _summary = RegistrationPost(
  id: 'p1',
  title: 'Oprec Neo Telemetri',
  ukmName: 'Neo Telemetri',
  logoUrl: 'https://server/uploads/logo.png',
  closeAt: DateTime.utc(2030, 2, 28),
);

/// Server palsu yang bisa dibuat offline atau menolak permintaan.
class _Remote implements OprecRepository {
  List<OprecPost> posts = [];
  List<Registration> registrations = [];
  bool offline = false;
  RegistrationException? reject;
  int calls = 0;

  Future<T> _answer<T>(T Function() value) async {
    calls++;
    if (offline) {
      throw const OprecNetworkException(
        'Tidak dapat terhubung ke server. Periksa koneksi internetmu.',
      );
    }
    if (reject != null) throw reject!;
    return value();
  }

  @override
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status}) =>
      _answer(() => posts);

  @override
  Future<OprecPost> fetchOprecPost(String postId) =>
      _answer(() => posts.firstWhere((p) => p.id == postId));

  @override
  Future<List<Registration>> fetchMyRegistrations() =>
      _answer(() => registrations);

  @override
  Future<Registration> fetchRegistration(String id) =>
      _answer(() => registrations.firstWhere((r) => r.id == id));

  @override
  Future<Registration> updateRegistration(
    String id, {
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    Map<String, XFile>? files,
  }) => _answer(
    // Seperti server: hasil PATCH tidak membawa ringkasan postingan.
    () => _reg(id, history: [_history.first]).copyWith(motivation: motivation),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late OprecDatabase db;

  setUpAll(sqfliteFfiInit);
  setUp(() => db = OprecDatabase.forTesting(databaseFactoryFfi));
  tearDown(() => db.close());

  group('toMap/fromMap', () {
    test('OprecPost bolak-balik tanpa kehilangan data', () {
      final post = _post('p1', DateTime.utc(2030, 2, 28, 16, 59));
      final map = post.toMap();
      expect(map['close_at'], DateTime.utc(2030, 2, 28, 16, 59).millisecondsSinceEpoch);
      expect(map['requirements'], isA<String>()); // JSON teks di SQLite

      final back = OprecPost.fromMap(map);
      expect(back.id, post.id);
      expect(back.ukmName, post.ukmName);
      expect(back.closeDate, post.closeDate);
      expect(back.logoUKM, post.logoUKM);
      expect(back.requirements, post.requirements);
      expect(back.terms, post.terms);
      expect(back.requiredFiles.map((f) => (f.id, f.accept, f.isRequired)), [
        ('slot-ktm', FileAccept.image, true),
        ('slot-cv', FileAccept.pdf, false),
      ]);
    });

    test('Registration bolak-balik termasuk berkas, riwayat, dan ringkasan',
        () {
      final reg = _reg(
        'r1',
        status: RegistrationStatus.seleksi,
        history: _history,
        post: _summary,
      );
      final back = Registration.fromMap(reg.toMap());

      expect(back.id, 'r1');
      expect(back.status, RegistrationStatus.seleksi);
      expect(back.canModify, isFalse);
      expect(back.createdAt, reg.createdAt);
      expect(back.cancelledAt, isNull);
      expect(back.files.single.name, 'ktm.jpg');
      expect(back.files.single.sizeBytes, 1024);
      expect(back.history.map((h) => (h.toStatus, h.note)), [
        (RegistrationStatus.menunggu, null),
        (RegistrationStatus.seleksi, 'Berkas lengkap'),
      ]);
      expect(back.post!.ukmName, 'Neo Telemetri');
      expect(back.post!.closeAt, _summary.closeAt);
    });
  });

  group('OprecDatabase', () {
    test('filter status sama dengan server dan data lama terganti', () async {
      final open = _post('open', DateTime.utc(2030));
      final closed = _post('closed', DateTime.utc(2020), ukm: 'MAPALA');
      await db.replacePosts([open, closed], now: _now);

      expect((await db.getPosts(status: OprecListStatus.open, now: _now))!
          .data.map((p) => p.id), ['open']);
      expect((await db.getPosts(status: OprecListStatus.closed, now: _now))!
          .data.map((p) => p.id), ['closed']);

      // Oprec yang dihapus admin hilang juga dari cache saat dimuat ulang.
      await db.replacePosts([], status: OprecListStatus.open, now: _now);
      expect(await db.getPosts(status: OprecListStatus.open, now: _now), isNull);
      expect((await db.getPosts(now: _now))!.data.map((p) => p.id), ['closed']);
    });

    test('pendaftaran dipisah per akun dan riwayat detail dipertahankan',
        () async {
      await db.upsertRegistration(
        'lutfi',
        _reg('r1', history: _history, post: _summary),
        now: _now,
      );
      // Daftar dari server tidak membawa riwayat.
      await db.replaceRegistrations('lutfi', [
        _reg('r1', status: RegistrationStatus.seleksi, post: _summary),
        _reg('r2', submittedAt: DateTime.utc(2026, 12, 12)),
      ], now: _now);

      final mine = (await db.getRegistrations('lutfi'))!;
      expect(mine.data.map((r) => r.id), ['r2', 'r1']); // terbaru dulu
      expect(mine.cachedAt, _now.toLocal());
      final r1 = (await db.getRegistration('lutfi', 'r1'))!.data;
      expect(r1.status, RegistrationStatus.seleksi);
      expect(r1.history, hasLength(2));

      expect(await db.getRegistrations('farrel'), isNull);
      expect(await db.getRegistration('farrel', 'r1'), isNull);
    });
  });

  group('CachedOprecRepository', () {
    late _Remote remote;
    late List<DateTime?> sources;
    late CachedOprecRepository repo;

    setUp(() {
      remote = _Remote();
      sources = [];
      repo = CachedOprecRepository(
        remote: remote,
        database: db,
        currentUserId: () => 'lutfi',
        onSourceChanged: sources.add,
        clock: () => _now,
      );
    });

    test('online: data dari server dan disimpan ke SQLite', () async {
      remote.posts = [_post('p1', DateTime.utc(2030))];

      final posts = await repo.fetchOprecPosts(status: OprecListStatus.open);

      expect(posts.single.id, 'p1');
      expect(sources, [null]);
      expect((await db.getPost('p1'))!.data.ukmName, 'Neo Telemetri');
    });

    test('offline: memakai data tersimpan dan memberi tahu waktunya',
        () async {
      remote.posts = [_post('p1', DateTime.utc(2030))];
      remote.registrations = [_reg('r1', post: _summary)];
      await repo.fetchOprecPosts(status: OprecListStatus.open);
      await repo.fetchMyRegistrations();

      remote.offline = true;
      final posts = await repo.fetchOprecPosts(status: OprecListStatus.open);
      final post = await repo.fetchOprecPost('p1');
      final regs = await repo.fetchMyRegistrations();
      final reg = await repo.fetchRegistration('r1');

      expect(posts.single.id, 'p1');
      expect(post.requiredFiles, hasLength(2));
      expect(regs.single.post!.ukmName, 'Neo Telemetri');
      expect(reg.id, 'r1');
      expect(sources.last, _now.toLocal());

      // Server kembali bisa dihubungi: banner hilang.
      remote.offline = false;
      await repo.fetchOprecPosts(status: OprecListStatus.open);
      expect(sources.last, isNull);
    });

    test('offline tanpa data tersimpan meneruskan error aslinya', () async {
      remote.offline = true;
      await expectLater(
        repo.fetchOprecPosts(),
        throwsA(isA<OprecNetworkException>()),
      );
      await expectLater(
        repo.fetchMyRegistrations(),
        throwsA(isA<OprecNetworkException>()),
      );
    });

    test('ditolak server tidak beralih ke cache', () async {
      remote.registrations = [_reg('r1')];
      await repo.fetchRegistration('r1');

      remote.reject = const RegistrationException('Data tidak ditemukan.');
      await expectLater(
        repo.fetchRegistration('r1'),
        throwsA(
          isA<RegistrationException>()
              .having((e) => e, 'jenis', isNot(isA<OprecNetworkException>()))
              .having((e) => e.message, 'message', 'Data tidak ditemukan.'),
        ),
      );
    });

    test('hasil ubah data tersimpan tanpa menghapus ringkasan postingan',
        () async {
      remote.registrations = [_reg('r1', post: _summary)];
      await repo.fetchMyRegistrations();

      await repo.updateRegistration('r1', motivation: 'Motivasi baru');

      final cached = (await db.getRegistration('lutfi', 'r1'))!.data;
      expect(cached.motivation, 'Motivasi baru');
      expect(cached.post!.ukmName, 'Neo Telemetri');
    });

    test('tanpa user login, pendaftaran tidak disimpan', () async {
      final anon = CachedOprecRepository(
        remote: remote,
        database: db,
        currentUserId: () => null,
        clock: () => _now,
      );
      remote.registrations = [_reg('r1')];
      await anon.fetchMyRegistrations();

      remote.offline = true;
      await expectLater(
        anon.fetchMyRegistrations(),
        throwsA(isA<OprecNetworkException>()),
      );
    });
  });

  // Perilaku SQLite sudah diuji di atas. Di sini hanya sambungan ke layar:
  // repository melapor "sedang memakai cache" -> banner tampil. Repository
  // tiruan dipakai karena koneksi SQLite asli tidak cocok dengan jam palsu
  // widget test.
  group('Tab 3 dengan cache', () {
    setUp(() {
      final view = TestWidgetsFlutterBinding.ensureInitialized()
          .platformDispatcher
          .views
          .first;
      view.physicalSize = const Size(393 * 3, 852 * 3);
      view.devicePixelRatio = 3;
      addTearDown(view.resetPhysicalSize);
      addTearDown(view.resetDevicePixelRatio);
    });

    Widget app({DateTime? cachedAt, bool noCache = false}) => ProviderScope(
          overrides: [
            oprecRepositoryProvider.overrideWith(
              (ref) => _BannerRepo(
                cachedAt: cachedAt,
                noCache: noCache,
                onSourceChanged: (t) =>
                    ref.read(oprecOfflineProvider.notifier).set(t),
              ),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: OprecListScreen())),
        );

    testWidgets('online tidak menampilkan banner', (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('Neo Telemetri'), findsOneWidget);
      expect(find.textContaining('Kamu sedang offline'), findsNothing);
    });

    testWidgets('offline menampilkan data tersimpan dan banner',
        (tester) async {
      await tester.pumpWidget(app(cachedAt: DateTime(2026, 12, 13, 19, 5)));
      await tester.pumpAndSettle();

      expect(find.text('Neo Telemetri'), findsOneWidget);
      expect(
        find.text('Kamu sedang offline. Menampilkan data tersimpan '
            '(diperbarui 13 Des 2026, 19.05).'),
        findsOneWidget,
      );
    });

    testWidgets('offline tanpa data tersimpan menampilkan pesan koneksi',
        (tester) async {
      await tester.pumpWidget(app(noCache: true));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tidak dapat terhubung ke server'),
          findsOneWidget);
      expect(find.textContaining('Kamu sedang offline'), findsNothing);
    });
  });
}

/// Meniru [CachedOprecRepository] untuk test layar: [cachedAt] null berarti
/// data dari server; [noCache] berarti offline tanpa data tersimpan.
class _BannerRepo implements OprecRepository {
  _BannerRepo({this.cachedAt, this.noCache = false, required this.onSourceChanged});

  final DateTime? cachedAt;
  final bool noCache;
  final void Function(DateTime?) onSourceChanged;

  @override
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status}) async {
    // Seperti repository asli: melapor setelah menunggu server, bukan
    // langsung saat provider sedang dibangun.
    await Future<void>.value();
    if (noCache) {
      throw const OprecNetworkException(
        'Tidak dapat terhubung ke server. Periksa koneksi internetmu.',
      );
    }
    onSourceChanged(cachedAt);
    return [_post('p1', DateTime.utc(2030))];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
