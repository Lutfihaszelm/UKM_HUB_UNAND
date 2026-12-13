import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/domain/models/user.dart';

/// Batas ukuran foto profil, sama dengan server (`PUT /me/avatar`).
const int kMaxAvatarBytes = 2 * 1024 * 1024;

/// ViewModel ganti dan hapus foto profil. State-nya hanya "sedang memproses";
/// foto yang tampil dibaca dari [currentUserProvider], yang diperbarui di sini
/// setelah server berhasil menyimpan.
class ProfilePhotoViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  bool get isBusy => state;

  /// Mengunggah [photo]. Mengembalikan null bila berhasil, atau pesan error
  /// yang aman ditampilkan ke user.
  Future<String?> upload(XFile photo) async {
    if (state) return null;
    if (await photo.length() > kMaxAvatarBytes) {
      return 'Ukuran foto maksimal 2 MB.';
    }
    return _run(
      () => ref.read(authRepositoryProvider).uploadAvatar(photo),
      fallback: 'Gagal mengunggah foto profil. Coba lagi.',
    );
  }

  /// Menghapus foto profil; tampilan kembali ke inisial nama.
  Future<String?> remove() {
    if (state) return Future.value();
    return _run(
      () => ref.read(authRepositoryProvider).deleteAvatar(),
      fallback: 'Gagal menghapus foto profil. Coba lagi.',
    );
  }

  Future<String?> _run(
    Future<User> Function() action, {
    required String fallback,
  }) async {
    state = true;
    try {
      final user = await action();
      if (!ref.mounted) return null;
      ref.read(currentUserProvider.notifier).setUser(user);
      return null;
    } on ApiException catch (error) {
      return error.fields.isNotEmpty
          ? error.fields.values.first
          : error.message;
    } catch (error, stack) {
      // Pesan ke user dibuat umum; penyebab aslinya tetap terlihat di terminal.
      debugPrint('[ProfilePhoto] $error\n$stack');
      return fallback;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}

final profilePhotoViewModelProvider =
    NotifierProvider.autoDispose<ProfilePhotoViewModel, bool>(
      ProfilePhotoViewModel.new,
    );
