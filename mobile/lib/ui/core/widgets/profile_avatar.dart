// lib/ui/core/widgets/profile_avatar.dart
// ===========================================================================
// ProfileAvatar — Widget Avatar Profil yang dapat dipakai ulang di seluruh app.
// Menampilkan foto profil user yang login (avatar_url dari server), atau
// inisial nama bila belum ada foto. Ikut berganti begitu foto diubah.
// ===========================================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/auth_providers.dart';
import 'package:ukm_hub/data/services/storage_service.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/widgets/app_image.dart';

class ProfileAvatar extends ConsumerWidget {
  final double radius;
  final Color? borderColor;
  final double borderWidth;

  const ProfileAvatar({
    super.key,
    this.radius = 20,
    this.borderColor,
    this.borderWidth = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final name = (user?.nama.trim().isNotEmpty ?? false)
        ? user!.nama.trim()
        : StorageService.instance.displayName;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    final initialView = Center(
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.8,
        ),
      ),
    );

    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.brandGreen,
      child: user?.avatarUrl == null
          ? initialView
          : ClipOval(
              child: SizedBox(
                width: radius * 2,
                height: radius * 2,
                child: AppImage(path: user!.avatarUrl, fallback: initialView),
              ),
            ),
    );

    if (borderColor != null && borderWidth > 0) {
      return Container(
        padding: EdgeInsets.all(borderWidth),
        decoration: BoxDecoration(shape: BoxShape.circle, color: borderColor),
        child: avatar,
      );
    }
    return avatar;
  }
}
