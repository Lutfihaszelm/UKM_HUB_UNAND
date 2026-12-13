import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';

/// ViewModel layar Pendaftaran Saya (GET /registrations, terbaru dulu).
class MyRegistrationsViewModel extends AsyncNotifier<List<Registration>> {
  @override
  Future<List<Registration>> build() =>
      ref.watch(oprecRepositoryProvider).fetchMyRegistrations();

  /// Tarik untuk muat ulang. Error tetap tampil lewat state.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }
}

final myRegistrationsProvider =
    AsyncNotifierProvider.autoDispose<
      MyRegistrationsViewModel,
      List<Registration>
    >(MyRegistrationsViewModel.new, retry: oprecNoRetry);

/// ViewModel detail satu pendaftaran (GET /registrations/{id}): riwayat
/// status, batal, dan menyiapkan edit.
///
/// Dibuka dengan id saja, supaya notifikasi (FCM) cukup membawa
/// `registration_id` untuk membuka layar ini.
class RegistrationDetailViewModel extends AsyncNotifier<Registration> {
  RegistrationDetailViewModel(this.id);

  final String id;

  @override
  Future<Registration> build() =>
      ref.watch(oprecRepositoryProvider).fetchRegistration(id);

  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {}
  }

  /// DELETE /registrations/{id}. Melempar [RegistrationException] bila
  /// ditolak server (mis. sudah diproses), supaya layar menampilkan pesannya.
  Future<void> cancel() async {
    final repository = ref.read(oprecRepositoryProvider);
    await repository.cancelRegistration(id);
    _afterChange(await repository.fetchRegistration(id));
  }

  /// Postingan oprec untuk form edit (slot berkas yang diminta).
  Future<OprecPost> loadPostForEdit() async {
    final registration = await future;
    return ref
        .read(oprecRepositoryProvider)
        .fetchOprecPost(registration.postId);
  }

  /// Dipanggil setelah form edit berhasil menyimpan.
  Future<void> applyUpdate() async {
    final updated = await ref
        .read(oprecRepositoryProvider)
        .fetchRegistration(id);
    _afterChange(updated);
  }

  void _afterChange(Registration updated) {
    if (!ref.mounted) return;
    state = AsyncData(updated);
    // Daftar Pendaftaran Saya ikut diperbarui saat kembali.
    ref.invalidate(myRegistrationsProvider);
  }
}

final registrationDetailProvider = AsyncNotifierProvider.autoDispose
    .family<RegistrationDetailViewModel, Registration, String>(
      RegistrationDetailViewModel.new,
      retry: oprecNoRetry,
    );
