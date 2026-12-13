import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ukm_hub/config/api_config.dart';

/// Menampilkan modal bottom sheet responsif untuk membagikan postingan
/// dengan 3 pilihan: WhatsApp, Instagram, dan Salin Tautan.
///
/// Pengiriman ke WhatsApp dan Instagram memanggil `share_plus` (`SharePlus.instance.share`).
Future<void> showPostShareSheet(
  BuildContext context, {
  required String postId,
  required String title,
  required String description,
  required String authorName,
}) async {
  final postUrl = '${ApiConfig.originUrl}/posts/$postId';
  final snippet = description.trim().length > 140
      ? '${description.trim().substring(0, 140)}...'
      : description.trim();
  final shareText = '$title\noleh $authorName\n\n$snippet\n\n$postUrl';

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Bagikan Postingan',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ShareOptionButton(
                    label: 'WhatsApp',
                    assetPath: 'assets/images/whatsapp_logo.png',
                    icon: Icons.chat_rounded,
                    gradient: const [Color(0xFF25D366), Color(0xFF128C7E)],
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await _shareViaNative(
                        context,
                        platformLabel: 'WhatsApp',
                        title: title,
                        shareText: shareText,
                      );
                    },
                  ),
                  _ShareOptionButton(
                    label: 'Instagram',
                    icon: Icons.camera_alt_rounded,
                    gradient: const [
                      Color(0xFF833AB4),
                      Color(0xFFE1306C),
                      Color(0xFFF77737),
                    ],
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await Clipboard.setData(ClipboardData(text: shareText));
                      if (!context.mounted) return;
                      await _shareViaNative(
                        context,
                        platformLabel: 'Instagram',
                        title: title,
                        shareText: shareText,
                      );
                    },
                  ),
                  _ShareOptionButton(
                    label: 'Salin Tautan',
                    icon: Icons.link_rounded,
                    gradient: const [Color(0xFF2C6E49), Color(0xFF1B5E3C)],
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await Clipboard.setData(ClipboardData(text: postUrl));
                      if (!context.mounted) return;
                      await _showSuccessDialog(
                        context,
                        title: 'Tautan Disalin',
                        message:
                            'Tautan postingan berhasil disalin ke papan klip:\n$postUrl',
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _shareViaNative(
  BuildContext context, {
  required String platformLabel,
  required String title,
  required String shareText,
}) async {
  try {
    final result = await SharePlus.instance.share(
      ShareParams(
        text: shareText,
        subject: title,
      ),
    );
    if (!context.mounted) return;
    if (result.status == ShareResultStatus.success) {
      await _showSuccessDialog(
        context,
        title: 'Berhasil Dibagikan',
        message: 'Postingan berhasil dibagikan ke $platformLabel.',
      );
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Gagal membagikan ke $platformLabel: $e'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

Future<void> _showSuccessDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        icon: const Icon(
          Icons.check_circle_rounded,
          color: Color(0xFF2C6E49),
          size: 44,
        ),
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13.5,
            color: Color(0xFF475569),
            height: 1.4,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2C6E49),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
            ),
            child: const Text(
              'Oke',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    },
  );
}

class _ShareOptionButton extends StatelessWidget {
  const _ShareOptionButton({
    required this.label,
    required this.icon,
    required this.gradient,
    required this.onTap,
    this.assetPath,
  });

  final String label;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;
  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    final fallbackCircle = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: gradient.first.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 26),
    );

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (assetPath != null)
              SizedBox(
                width: 56,
                height: 56,
                child: Image.asset(
                  assetPath!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => fallbackCircle,
                ),
              )
            else
              fallbackCircle,
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
