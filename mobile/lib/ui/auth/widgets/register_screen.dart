import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_controller.dart';
import 'package:ukm_hub/ui/auth/widgets/app_logo_badge.dart';
import 'package:ukm_hub/ui/auth/widgets/auth_text_field.dart';
import 'package:ukm_hub/ui/auth/widgets/gradient_button.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/themes/app_spacing.dart';
import 'package:ukm_hub/ui/core/themes/app_text_styles.dart';
import 'package:ukm_hub/utils/validators.dart';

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

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Aktivasi Akun Mahasiswa',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const AppLogoBadge(size: 60),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Daftar Akun UKM Hub',
                    style: AppTextStyles.h1.copyWith(
                      color: const Color(0xFF0F172A),
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gunakan NIM 10 digit dan email aktif Universitas Andalas',
                    style: AppTextStyles.bodyRegular.copyWith(
                      color: const Color(0xFF64748B),
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        children: [
                          AuthTextField(
                            label: 'Nama Lengkap',
                            hintText: 'Masukkan nama lengkap sesuai KTM',
                            leadingIcon: Icons.person_outline_rounded,
                            controller: _namaController,
                            textInputAction: TextInputAction.next,
                            validator: Validators.name,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AuthTextField(
                            label: 'NIM Mahasiswa',
                            hintText: 'Contoh: 2411522013',
                            leadingIcon: Icons.badge_outlined,
                            controller: _nimController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.next,
                            validator: Validators.nim,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AuthTextField(
                            label: 'Email Mahasiswa',
                            hintText: 'nama@student.unand.ac.id',
                            leadingIcon: Icons.mail_outline_rounded,
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            validator: Validators.email,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AuthTextField(
                            label: 'Nomor HP / WhatsApp',
                            hintText: '081234567890',
                            leadingIcon: Icons.phone_outlined,
                            controller: _noHpController,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            validator: Validators.phoneNumber,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AuthTextField(
                            label: 'Kata Sandi Portal',
                            hintText: 'Minimal 8 karakter',
                            leadingIcon: Icons.lock_outline_rounded,
                            controller: _passwordController,
                            obscureText: authState.obscurePassword,
                            textInputAction: TextInputAction.done,
                            trailing: IconButton(
                              icon: Icon(
                                authState.obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 20,
                                color: const Color(0xFF64748B),
                              ),
                              onPressed: () => ref
                                  .read(authControllerProvider.notifier)
                                  .toggleObscurePassword(),
                            ),
                            validator: Validators.password,
                          ),
                          if (authState.errorMessage != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              authState.errorMessage!,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyRegular.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          GradientButton(
                            label: 'Daftar & Masuk Sekarang',
                            trailingIcon: Icons.arrow_forward_rounded,
                            isLoading: authState.isSubmitting,
                            onPressed: _handleRegister,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      Text(
                        'Sudah punya akun? ',
                        style: AppTextStyles.bodyRegular.copyWith(
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          ref
                              .read(authControllerProvider.notifier)
                              .clearError();
                          Navigator.of(context).maybePop();
                        },
                        child: Text(
                          'Masuk di sini',
                          style: AppTextStyles.link.copyWith(
                            color: const Color(0xFF2C6E49),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
