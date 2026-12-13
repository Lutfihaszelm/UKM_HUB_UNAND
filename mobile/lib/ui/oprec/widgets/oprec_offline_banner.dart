import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Pemberitahuan bahwa layar sedang menampilkan data tersimpan (cache
/// SQLite) karena HP tidak bisa terhubung ke server. Tidak tampil apa pun
/// saat data berasal dari server.
class OprecOfflineBanner extends ConsumerWidget {
  const OprecOfflineBanner({super.key, this.margin = EdgeInsets.zero});

  /// Hanya dipakai saat banner tampil, supaya tidak ada celah kosong.
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cachedAt = ref.watch(oprecOfflineProvider);
    if (cachedAt == null) return const SizedBox.shrink();

    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.statusMenunggu.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 20,
            color: AppColors.statusMenunggu,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Kamu sedang offline. Menampilkan data tersimpan '
              '(diperbarui ${formatDateTime(cachedAt)}).',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
