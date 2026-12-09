import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/follow_store.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_state.dart';

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  /// Callback opsional yang didaftarkan oleh [NotificationPollingService]
  /// agar polling dimulai saat login/register dan dihentikan saat logout.
  static Future<void> Function()? onSessionStarted;
  static Future<void> Function()? onSessionEnded;

  @override
  AuthState build() => const AuthState();

  void toggleObscurePassword() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  void toggleRememberMe() {
    state = state.copyWith(rememberMe: !state.rememberMe);
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(errorMessage: null);
    }
  }

  /// Login ke `POST /api/v1/auth/login` menggunakan Email atau NIM 10 digit.
  Future<bool> submitLogin({
    required String emailOrNim,
    required String password,
  }) async {
    if (emailOrNim.trim().isEmpty || password.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Email/NIM dan kata sandi wajib diisi.',
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, errorMessage: null);

    try {
      final session = await ref.read(authRepositoryProvider).login(
            identifier: emailOrNim,
            password: password,
          );
      ref.read(authTokenProvider.notifier).setToken(session.token);
      ref.read(currentUserProvider.notifier).setUser(session.user);
      state = state.copyWith(isSubmitting: false, errorMessage: null);
      await onSessionStarted?.call();
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Gagal masuk ke akun. Silakan coba lagi.',
      );
      return false;
    }
  }

  /// Registrasi mahasiswa baru ke `POST /api/v1/auth/register`.
  Future<bool> submitRegister({
    required String nama,
    required String nim,
    required String email,
    required String password,
    required String noHp,
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null);

    try {
      final session = await ref.read(authRepositoryProvider).register(
            nama: nama,
            nim: nim,
            email: email,
            password: password,
            noHp: noHp,
          );
      ref.read(authTokenProvider.notifier).setToken(session.token);
      ref.read(currentUserProvider.notifier).setUser(session.user);
      state = state.copyWith(isSubmitting: false, errorMessage: null);
      await onSessionStarted?.call();
      return true;
    } on ApiException catch (error) {
      final detail = error.fields.values.isNotEmpty
          ? error.fields.values.first
          : error.message;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: detail,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Gagal mendaftarkan akun. Silakan coba lagi.',
      );
      return false;
    }
  }

  /// Menghapus sesi JWT lokal dan menghentikan polling notifikasi.
  Future<void> logout() async {
    await onSessionEnded?.call();
    await ref.read(authRepositoryProvider).logout();
    await const FollowStore().save(const <String>{});
    ref.read(authTokenProvider.notifier).setToken(null);
    ref.read(currentUserProvider.notifier).setUser(null);
    state = const AuthState();
  }
}
