import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_controller.dart';
import 'package:ukm_hub/ui/auth/widgets/auth_layout.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/utils/validators.dart';

/// Halaman Aktivasi Akun: daftar akun mahasiswa baru lewat
/// `POST /auth/register` (langsung aktif, tanpa persetujuan admin), lalu
/// masuk ke Home. Gaya sama dengan halaman login.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _nimController = TextEditingController();
  final _emailController = TextEditingController();
  final _noHpController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _namaController.dispose();
    _nimController.dispose();
    _emailController.dispose();
    _noHpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final success =
        await ref.read(authControllerProvider.notifier).submitRegister(
              nama: _namaController.text,
              nim: _nimController.text,
              email: _emailController.text,
              password: _passwordController.text,
              noHp: _noHpController.text,
            );
    if (success && mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    }
  }

  void _backToLogin() {
    ref.read(authControllerProvider.notifier).clearError();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) controller.clearError();
      },
      child: AuthLayout(
        leading: Material(
          color: AppColors.surfaceCard.withValues(alpha: 0.9),
          shape: const CircleBorder(),
          elevation: 2,
          child: IconButton(
            tooltip: 'Kembali ke login',
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
            ),
            onPressed: _backToLogin,
          ),
        ),
        footer: const AuthCredit(),
        children: [
          const AuthHeader(
            title: 'Aktivasi Akun',
            subtitle: 'Daftar pakai NIM dan email aktifmu',
            logoSize: 96,
          ),
          AuthCard(
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthField(
                      label: 'Nama Lengkap',
                      hintText: 'Masukkan nama lengkap',
                      controller: _namaController,
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      validator: Validators.name,
                    ),
                    const SizedBox(height: 16),
                    AuthField(
                      label: 'NIM',
                      hintText: '10 digit, mis. 2411522013',
                      controller: _nimController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      validator: Validators.nim,
                    ),
                    const SizedBox(height: 16),
                    AuthField(
                      label: 'Email',
                      hintText: 'nama@student.unand.ac.id',
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 16),
                    AuthField(
                      label: 'Nomor HP/WhatsApp',
                      hintText: '081234567890',
                      controller: _noHpController,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      validator: Validators.phoneNumber,
                    ),
                    const SizedBox(height: 16),
                    AuthField(
                      label: 'Kata Sandi',
                      hintText: 'Minimal 8 karakter',
                      controller: _passwordController,
                      obscureText: authState.obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      validator: Validators.password,
                      onSubmitted: (_) => _handleRegister(),
                      suffix: IconButton(
                        tooltip: authState.obscurePassword
                            ? 'Tampilkan kata sandi'
                            : 'Sembunyikan kata sandi',
                        icon: Icon(
                          authState.obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppColors.iconMuted,
                        ),
                        onPressed: controller.toggleObscurePassword,
                      ),
                    ),
                    if (authState.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        authState.errorMessage!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    AuthPrimaryButton(
                      label: 'Daftar & Masuk',
                      isLoading: authState.isSubmitting,
                      onPressed: _handleRegister,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          AuthSwitchLink(
            text: 'Sudah punya akun? ',
            linkText: 'Masuk di sini',
            onTap: _backToLogin,
          ),
        ],
      ),
    );
  }
}
