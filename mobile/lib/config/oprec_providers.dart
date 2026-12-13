import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/data/repositories/cached_oprec_repository.dart';
import 'package:ukm_hub/data/repositories/remote_oprec_repository.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/oprec_database.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';

/// Repository Modul 3 untuk seluruh aplikasi: server (`/api/v1`) dengan cache
/// offline SQLite ([CachedOprecRepository]). Test menimpanya dengan
/// `FakeOprecRepository` lewat `overrideWithValue`.
final oprecRepositoryProvider = Provider<OprecRepository>(
  (ref) => CachedOprecRepository(
    remote: RemoteOprecRepository(ApiClient()),
    database: OprecDatabase.instance,
    currentUserId: () => StorageService.instance.userJson?['id']?.toString(),
    onSourceChanged: (cachedAt) =>
        ref.read(oprecOfflineProvider.notifier).set(cachedAt),
  ),
);

/// Null bila data Modul 3 terakhir berhasil diambil dari server; berisi waktu
/// data tersimpan bila sedang memakai cache SQLite karena HP offline.
final oprecOfflineProvider = NotifierProvider<OprecOfflineNotifier, DateTime?>(
  OprecOfflineNotifier.new,
);

class OprecOfflineNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void set(DateTime? cachedAt) => state = cachedAt;
}

/// Oprec yang masih dibuka, untuk kartu di Home.
final openOprecPostsProvider = FutureProvider.autoDispose<List<OprecPost>>(
    (ref) => ref
        .watch(oprecRepositoryProvider)
        .fetchOprecPosts(status: OprecListStatus.open));

/// Postingan oprec dummy untuk `FakeOprecRepository` (test dan pratinjau).
final List<OprecPost> kDummyOprecPosts = [
  OprecPost(
    id: 'oprec-aiesec-2026',
    ukmName: 'AIESEC in UNAND',
    logoUKM: 'assets/images/Logo_AIESEC.png',
    posterAsset: 'assets/images/Poster_JA.jpg',
    title: 'Join AIESEC 2026',
    description: 'Ayo Join AIESEC. '
        'Syarat: mahasiswa aktif Unand, melampirkan CV.',
    closeDate: DateTime.now().add(const Duration(days: 7)),
    requirements: [
      'Mahasiswa aktif Universitas Andalas',
      'Minimal semester 2',
      'Mampu berkomunikasi dalam bahasa Inggris',
      'Bersedia mengikuti seluruh tahap seleksi',
    ],
    requiredFiles: [
      RequiredFile(id: 'aiesec-foto', label: 'Pas Foto', accept: FileAccept.image),
      RequiredFile(id: 'aiesec-ktm', label: 'KTM', accept: FileAccept.image),
      RequiredFile(id: 'aiesec-cv', label: 'CV', accept: FileAccept.pdf),
    ],
    terms: [
      'Seluruh anggota wajib hadir tepat waktu dalam setiap agenda.',
      'Data yang dikirim harus benar dan dapat dipertanggungjawabkan.',
      'Keputusan panitia seleksi tidak dapat diganggu gugat.',
      'Anggota wajib mengikuti seluruh rangkaian kaderisasi resmi.',
    ],
  ),
  OprecPost(
    id: 'oprec-neo-telemetri-2026',
    ukmName: 'UKM Neo Telemetri',
    logoUKM: 'assets/images/logoneo.png',
    posterAsset: 'assets/images/ocneotelemetri.jpeg',
    title: 'Open Recruitment Anggota Baru Neo Telemetri',
    description: 'Neo Telemetri membuka pendaftaran anggota baru divisi '
        'Programming, Multimedia, dan Jaringan. Syarat: mahasiswa aktif '
        'Unand, melampirkan CV atau portofolio.',
    closeDate: DateTime.now().add(const Duration(days: 10)),
    requirements: [
      'Mahasiswa aktif Universitas Andalas',
      'Tertarik di bidang Programming, Multimedia, atau Jaringan',
    ],
    requiredFiles: [
      RequiredFile(id: 'neo-ktm', label: 'KTM', accept: FileAccept.image),
      RequiredFile(
        id: 'neo-portofolio',
        label: 'CV atau Portofolio',
        accept: FileAccept.any,
      ),
      RequiredFile(
        id: 'neo-sertifikat',
        label: 'Dokumen Tambahan',
        accept: FileAccept.pdf,
        isRequired: false,
      ),
    ],
    terms: [
      'Anggota wajib mengikuti seluruh rangkaian kaderisasi resmi.',
    ],
  ),
  // Sudah ditutup: contoh untuk filter "Sudah ditutup" di tab Open Recruitment.
  OprecPost(
    id: 'oprec-mapala-2026',
    ukmName: 'MAPALA UNAND',
    logoUKM: 'assets/images/mapalalogo.png',
    posterAsset: 'assets/images/mapala.jpeg',
    title: 'Pendidikan Dasar MAPALA UNAND 2026',
    description: 'MAPALA UNAND membuka pendaftaran anggota baru untuk '
        'Pendidikan Dasar 2026. Wadah mahasiswa pecinta alam yang ingin '
        'belajar mendaki, arung jeram, dan konservasi lingkungan.',
    closeDate: DateTime.now().subtract(const Duration(days: 3)),
    requirements: [
      'Mahasiswa aktif Universitas Andalas',
      'Sehat jasmani dan rohani',
    ],
    requiredFiles: [
      RequiredFile(id: 'mapala-ktm', label: 'KTM', accept: FileAccept.image),
    ],
  ),
];
