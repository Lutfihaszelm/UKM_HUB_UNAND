import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_controller.dart';
import 'package:ukm_hub/ui/auth/widgets/auth_layout.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/utils/validators.dart';

/// Halaman Login MyPKM (desain: lengkung hijau, foto gedung PKM, kartu form).
/// View dari [AuthController]; masuk lewat `POST /auth/login` dengan email
/// atau NIM.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailOrNimController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailOrNimController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final success = await ref.read(authControllerProvider.notifier).submitLogin(
          emailOrNim: _emailOrNimController.text,
          password: _passwordController.text,
        );
    if (success && mounted) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    }
  }

  void _openRegister() {
    ref.read(authControllerProvider.notifier).clearError();
    Navigator.of(context).pushNamed(AppRoutes.register);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);

    return AuthLayout(
      footer: const AuthCredit(),
      children: [
        const AuthHeader(
          title: 'Login UKMHUBUNAND',
          subtitle: 'Ayo kenali PKM yang ada di UNAND',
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
                    label: 'Email/NIM',
                    hintText: 'Masukkan email atau NIM',
                    controller: _emailOrNimController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    validator: Validators.emailOrNim,
                  ),
                  const SizedBox(height: 16),
                  AuthField(
                    label: 'Kata Sandi',
                    hintText: 'Masukkan kata sandi',
                    controller: _passwordController,
                    obscureText: authState.obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    validator: Validators.password,
                    onSubmitted: (_) => _handleSubmit(),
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
                  const SizedBox(height: 14),
                  InkWell(
                    onTap: controller.toggleRememberMe,
                    borderRadius: BorderRadius.circular(6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: authState.rememberMe,
                            onChanged: (_) => controller.toggleRememberMe(),
                            activeColor: AppColors.brandGreen,
                            side: const BorderSide(
                              color: AppColors.borderInput,
                              width: 1.5,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Ingat saya',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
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
                  const SizedBox(height: 22),
                  AuthPrimaryButton(
                    label: 'Masuk Sekarang',
                    isLoading: authState.isSubmitting,
                    onPressed: _handleSubmit,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        AuthSwitchLink(
          text: 'Belum punya akun? ',
          linkText: 'Aktivasi Akun',
          onTap: _openRegister,
        ),
      ],
    );
  }
}
