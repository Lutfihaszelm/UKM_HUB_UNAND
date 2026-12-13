import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/data/services/oprec_database.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';

/// [OprecRepository] dengan cache offline SQLite di depan server.
///
/// - Baca (daftar oprec, detail oprec, Pendaftaran Saya, detail pendaftaran):
///   selalu coba server dulu. Bila berhasil, hasilnya disimpan ke SQLite.
///   Bila HP tidak bisa terhubung ([OprecNetworkException]), data tersimpan
///   yang dipakai; bila belum ada, error aslinya diteruskan.
/// - Tulis (daftar, ubah, batal): wajib lewat server; hasilnya ikut disimpan.
///
/// [onSourceChanged] dipanggil dengan waktu data tersimpan saat sedang
/// memakai cache, atau null begitu server kembali bisa dihubungi. Layar
/// memakainya untuk menampilkan banner "data tersimpan".
class CachedOprecRepository implements OprecRepository {
  CachedOprecRepository({
    required this._remote,
    required OprecDatabase database,
    required this._currentUserId,
    this._onSourceChanged,
    DateTime Function()? clock,
  }) : _db = database,
       _clock = clock ?? DateTime.now;

  final OprecRepository _remote;
  final OprecDatabase _db;
  final String? Function() _currentUserId;
  final void Function(DateTime? cachedAt)? _onSourceChanged;
  final DateTime Function() _clock;

  @override
  Future<List<OprecPost>> fetchOprecPosts({OprecListStatus? status}) =>
      _read(
        fromServer: () => _remote.fetchOprecPosts(status: status),
        save: (posts) =>
            _db.replacePosts(posts, status: status, now: _clock()),
        fromCache: () => _db.getPosts(status: status, now: _clock()),
      );

  @override
  Future<OprecPost> fetchOprecPost(String postId) => _read(
    fromServer: () => _remote.fetchOprecPost(postId),
    save: (post) => _db.upsertPost(post, now: _clock()),
    fromCache: () => _db.getPost(postId),
  );

  @override
  Future<List<Registration>> fetchMyRegistrations() {
    final owner = _currentUserId();
    return _read(
      fromServer: _remote.fetchMyRegistrations,
      save: (list) => owner == null
          ? Future.value()
          : _db.replaceRegistrations(owner, list, now: _clock()),
      fromCache: () =>
          owner == null ? Future.value() : _db.getRegistrations(owner),
    );
  }

  @override
  Future<Registration> fetchRegistration(String id) {
    final owner = _currentUserId();
    return _read(
      fromServer: () => _remote.fetchRegistration(id),
      save: (registration) => _saveRegistration(owner, registration),
      fromCache: () =>
          owner == null ? Future.value() : _db.getRegistration(owner, id),
    );
  }

  @override
  Future<Registration> submitRegistration({
    required OprecPost post,
    required String name,
    required String nim,
    required String prodi,
    required String whatsapp,
    required String motivation,
    required Map<String, XFile> files,
  }) async {
    final registration = await _remote.submitRegistration(
      post: post,
      name: name,
      nim: nim,
      prodi: prodi,
      whatsapp: whatsapp,
      motivation: motivation,
      files: files,
    );
    await _safely(() => _saveRegistration(_currentUserId(), registration));
    return registration;
  }

  @override
  Future<Registration> updateRegistration(
    String id, {
    String? name,
    String? nim,
    String? prodi,
    String? whatsapp,
    String? motivation,
    Map<String, XFile>? files,
  }) async {
    final registration = await _remote.updateRegistration(
      id,
      name: name,
      nim: nim,
      prodi: prodi,
      whatsapp: whatsapp,
      motivation: motivation,
      files: files,
    );
    await _safely(() => _saveRegistration(_currentUserId(), registration));
    return registration;
  }

  /// Status baru di cache diperbarui saat layar memuat ulang detailnya.
  @override
  Future<void> cancelRegistration(String id) => _remote.cancelRegistration(id);

  Future<void> _saveRegistration(String? owner, Registration registration) =>
      owner == null
      ? Future.value()
      : _db.upsertRegistration(owner, registration, now: _clock());

  /// Pola baca: server dulu, simpan; bila offline, pakai cache.
  Future<T> _read<T>({
    required Future<T> Function() fromServer,
    required Future<void> Function(T data) save,
    required Future<Cached<T>?> Function() fromCache,
  }) async {
    try {
      final data = await fromServer();
      await _safely(() => save(data));
      _onSourceChanged?.call(null);
      return data;
    } on OprecNetworkException {
      final cached = await _safely(fromCache);
      if (cached == null) rethrow;
      _onSourceChanged?.call(cached.cachedAt);
      return cached.data;
    }
  }

  /// Gangguan pada cache tidak boleh menggagalkan data dari server.
  Future<R?> _safely<R>(Future<R?> Function() action) async {
    try {
      return await action();
    } catch (error, stack) {
      debugPrint('[OprecCache] $error\n$stack');
      return null;
    }
  }
}
