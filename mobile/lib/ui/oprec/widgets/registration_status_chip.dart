import 'package:flutter/material.dart';

import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';

/// Warna khas tiap status pendaftaran (chip dan titik garis waktu).
Color registrationStatusColor(RegistrationStatus status) => switch (status) {
  RegistrationStatus.menunggu => AppColors.statusMenunggu,
  RegistrationStatus.seleksi => AppColors.statusSeleksi,
  RegistrationStatus.wawancara => AppColors.statusWawancara,
  RegistrationStatus.diterima => AppColors.statusDiterima,
  RegistrationStatus.ditolak => AppColors.statusDitolak,
  RegistrationStatus.dibatalkan => AppColors.statusDibatalkan,
};

/// Kapsul kecil berisi label status, berwarna sesuai status.
class RegistrationStatusChip extends StatelessWidget {
  final RegistrationStatus status;
  final bool large;

  const RegistrationStatusChip({
    super.key,
    required this.status,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = registrationStatusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 14 : 10,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: large ? 13 : 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
