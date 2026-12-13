import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/widgets/state_views.dart';
import 'package:ukm_hub/ui/core/widgets/ukm_logo.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_offline_banner.dart';
import 'package:ukm_hub/ui/oprec/view_models/registration_view_models.dart';
import 'package:ukm_hub/ui/oprec/widgets/registration_status_chip.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Pendaftaran Saya: semua pendaftaran oprec milik user, terbaru dulu,
/// termasuk yang dibatalkan. View dari [MyRegistrationsViewModel].
class MyRegistrationsScreen extends ConsumerWidget {
  const MyRegistrationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registrations = ref.watch(myRegistrationsProvider);
    final viewModel = ref.read(myRegistrationsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Pendaftaran Saya')),
      body: registrations.when(
        loading: () => const LoadingView(message: 'Memuat pendaftaran...'),
        error: (error, _) => ErrorView(
          message: oprecErrorMessage(error),
          onRetry: () => ref.invalidate(myRegistrationsProvider),
        ),
        data: (items) => RefreshIndicator(
          onRefresh: viewModel.refresh,
          child: items.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 120),
                    EmptyView(
                      icon: Icons.assignment_outlined,
                      message:
                          'Kamu belum mendaftar open recruitment apa '
                          'pun.\nPilih oprec di tab Open Recruitment lalu '
                          'tekan DAFTAR.',
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final card = RegistrationCard(
                      registration: items[index],
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.registrationDetail,
                        arguments: items[index].id,
                      ),
                    );
                    if (index > 0) return card;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const OprecOfflineBanner(
                          margin: EdgeInsets.only(bottom: 12),
                        ),
                        card,
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// Satu pendaftaran: logo + nama UKM, judul oprec, tanggal kirim, status.
class RegistrationCard extends StatelessWidget {
  final Registration registration;
  final VoidCallback onTap;

  const RegistrationCard({
    super.key,
    required this.registration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final post = registration.post;
    final cancelled = registration.status == RegistrationStatus.dibatalkan;

    return Material(
      color: AppColors.surfaceCard,
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      shadowColor: AppColors.brandShadow,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Opacity(
          opacity: cancelled ? 0.7 : 1,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UkmLogo(assetPath: post?.logoUrl, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post?.ukmName ?? 'Open Recruitment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.brandGreen,
                        ),
                      ),
                      if (post != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          post.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          RegistrationStatusChip(status: registration.status),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Dikirim ${formatPostDate(registration.createdAt.toLocal())}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textFooter,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.iconMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
