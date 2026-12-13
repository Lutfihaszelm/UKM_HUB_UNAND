import 'package:flutter/material.dart';

import 'package:ukm_hub/config/api_config.dart';

/// Menampilkan gambar dari URL jaringan atau aset lokal.
///
/// Saat backend aktif, `logo_url`/`banner_url` berisi URL penuh atau path
/// `/uploads/...` yang dinormalkan oleh [ApiConfig.resolveMediaUrl]. Untuk data
/// dummy, path aset Flutter juga didukung agar UI bisa dipakai langsung.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallback,
  });

  final String? path;
  final BoxFit fit;
  final Alignment alignment;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final source = ApiConfig.resolveMediaUrl(path);
    if (source == null || source.isEmpty) {
      return fallback ?? const SizedBox.shrink();
    }

    if (source.startsWith('http://') || source.startsWith('https://')) {
      return Image.network(
        source,
        fit: fit,
        alignment: alignment,
        errorBuilder: (context, error, stackTrace) =>
            fallback ?? const SizedBox.shrink(),
      );
    }

    return Image.asset(
      source,
      fit: fit,
      alignment: alignment,
      errorBuilder: (context, error, stackTrace) =>
          fallback ?? const SizedBox.shrink(),
    );
  }
}
