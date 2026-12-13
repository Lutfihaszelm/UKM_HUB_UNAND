import 'dart:async';
import 'package:flutter/material.dart';

import 'package:ukm_hub/data/services/push_service.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_controller.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/themes/app_spacing.dart';
import 'package:ukm_hub/ui/core/themes/app_text_styles.dart';
import 'package:ukm_hub/ui/auth/widgets/app_logo_badge.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progressController;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();

    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        final token = StorageService.instance.authToken?.trim();
        final hasActiveSession =
            StorageService.instance.isLoggedIn &&
            token != null &&
            token.isNotEmpty;
        if (hasActiveSession) {
          unawaited(AuthController.onSessionStarted?.call() ?? Future.value());
          Navigator.of(context).pushReplacementNamed(AppRoutes.home);
          unawaited(PushService.instance.openInitialMessage());
        } else {
          Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        }
      }
    });
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SizedBox.expand(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Spacer(flex: 3),
                const AppLogoBadge(size: 100, isCircle: false),
                const SizedBox(height: AppSpacing.lg),
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: AppTextStyles.h1.copyWith(
                      fontSize: 26,
                      letterSpacing: 0.5,
                      color: AppColors.primaryGreenDark,
                    ),
                    children: const [
                      TextSpan(
                        text: 'UKMHUB',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text: 'UNAND',
                        style: TextStyle(
                          color: Color(0xFF2E7D32),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Portal Organisasi & Kegiatan Mahasiswa',
                  style: AppTextStyles.bodyRegular.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceBadge,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: const Color(0xFFC8E6C9)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/logounand.png',
                        width: 18,
                        height: 18,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.school_rounded,
                          size: 14,
                          color: AppColors.primaryGreenDark,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('Universitas Andalas', style: AppTextStyles.badge),
                    ],
                  ),
                ),
                const Spacer(flex: 4),
                AnimatedBuilder(
                  animation: _progressController,
                  builder: (context, _) {
                    return SizedBox(
                      width: 140,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _progressController.value,
                          minHeight: 4,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: const AlwaysStoppedAnimation(AppColors.primaryGreenDark),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Made by Dull Boys Mobile Zhangg Zharrowww',
                  style: AppTextStyles.caption.copyWith(color: AppColors.textPlaceholder),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
