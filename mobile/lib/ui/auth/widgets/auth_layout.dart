import 'package:flutter/material.dart';

import 'package:ukm_hub/ui/core/themes/app_colors.dart';

/// Kerangka bersama halaman Login dan Aktivasi Akun (desain "Login MyPKM"):
/// lengkung hijau di atas, foto gedung PKM yang memudar ke warna latar, dan
/// konten yang bisa digulir (aman saat keyboard muncul) dengan [footer]
/// menempel di bawah layar bila isinya pendek.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.children,
    this.footer,
    this.leading,
  });

  final List<Widget> children;
  final Widget? footer;

  /// Tombol di kiri atas, mis. kembali ke halaman login.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    // Ukuran layar penuh (bukan tinggi setelah dikurangi keyboard), supaya
    // latar tidak ikut memendek saat keyboard terbuka.
    final screen = MediaQuery.sizeOf(context);
    final photoTop = screen.height * 0.30;
    final photoHeight = screen.height * 0.58;

    return Scaffold(
      backgroundColor: AppColors.brandBackground,
      body: Stack(
        children: [
          Positioned(
            top: photoTop,
            left: 0,
            right: 0,
            height: photoHeight,
            child: Image.asset(
              'assets/images/bgpkm.jpg',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          ),
          // Foto sedikit pudar dan menyatu dengan latar di bagian bawah.
          Positioned(
            top: photoTop,
            left: 0,
            right: 0,
            height: photoHeight + 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.brandBackground.withValues(alpha: 0.1),
                    AppColors.brandBackground.withValues(alpha: 0.3),
                    AppColors.brandBackground,
                  ],
                  stops: const [0, 0.8, 1],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: screen.height * 0.48,
            child: const CustomPaint(painter: _GreenArcPainter()),
          ),
          SafeArea(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        ...children,
                        if (footer != null) ...[
                          const Spacer(),
                          const SizedBox(height: 24),
                          footer!,
                          const SizedBox(height: 16),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (leading != null)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, top: 8),
                child: leading,
              ),
            ),
        ],
      ),
    );
  }
}

/// Logo, judul, dan subjudul putih di atas lengkung hijau.
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.logoSize = 120,
  });

  final String title;
  final String subtitle;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    // Layar pendek (mis. iPhone SE): logo dan jarak atas ikut mengecil supaya
    // kartu form tidak terdorong terlalu ke bawah.
    final screenHeight = MediaQuery.sizeOf(context).height;
    final logo = logoSize.clamp(64.0, screenHeight * 0.14);
    return Column(
      children: [
        SizedBox(height: screenHeight * 0.035),
        // Hanya tinggi yang diatur: berkas logo punya ruang kosong lebar di
        // kiri dan kanan, jadi lebarnya mengikuti rasio gambar.
        Image.asset(
          'assets/images/Logo_PKM_Hub_Unand-removebg-preview.png',
          height: logo,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) =>
              SizedBox(height: logo),
        ),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            title,
            maxLines: 1,
            style: const TextStyle(
              color: AppColors.textOnButton,
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textOnButton,
            fontSize: 15,
            fontWeight: FontWeight.w300,
          ),
        ),
        SizedBox(height: screenHeight * 0.04),
      ],
    );
  }
}

/// Kartu putih berisi form.
class AuthCard extends StatelessWidget {
  const AuthCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        decoration: BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: child,
      ),
    );
  }
}

/// Field berlabel tanpa ikon, sesuai desain: label kecil di atas kotak
/// abu muda bersudut bulat.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.obscureText = false,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onSubmitted,
    this.autofillHints,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final bool obscureText;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          validator: validator,
          onFieldSubmitted: onSubmitted,
          autofillHints: autofillHints,
          cursorColor: AppColors.brandGreen,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(
              fontSize: 13,
              color: AppColors.textPlaceholder,
            ),
            isDense: true,
            filled: true,
            fillColor: AppColors.background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 11,
            ),
            suffixIcon: suffix,
            border: _border(AppColors.borderInput),
            enabledBorder: _border(AppColors.borderInput),
            focusedBorder: _border(AppColors.brandGreen, 1.6),
            errorBorder: _border(AppColors.error, 1.2),
            focusedErrorBorder: _border(AppColors.error, 1.6),
            errorStyle: const TextStyle(color: AppColors.error, fontSize: 11.5),
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }
}

/// Tombol hijau utama dengan bayangan, menampilkan indikator saat memproses.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brandGreen,
          disabledBackgroundColor: AppColors.brandGreen.withValues(alpha: 0.7),
          foregroundColor: AppColors.textOnButton,
          elevation: 4,
          shadowColor: Colors.black.withValues(alpha: 0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.textOnButton,
                ),
              )
            : Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
      ),
    );
  }
}

/// Baris "teks biasa + tautan hijau tebal", mis. "Belum punya akun? Aktivasi Akun".
class AuthSwitchLink extends StatelessWidget {
  const AuthSwitchLink({
    super.key,
    required this.text,
    required this.linkText,
    required this.onTap,
  });

  final String text;
  final String linkText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          text,
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: Text(
              linkText,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.brandGreen,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Teks kecil di dasar layar.
class AuthCredit extends StatelessWidget {
  const AuthCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Made by : dull boys mobile',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
    );
  }
}

/// Bidang hijau di atas dengan tepi bawah melengkung (bagian tengah paling
/// rendah, tertutup kartu form).
class _GreenArcPainter extends CustomPainter {
  const _GreenArcPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final edge = h * 0.80; // tinggi lengkung di tepi kiri dan kanan
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, edge)
      ..arcToPoint(
        Offset(0, edge),
        radius: Radius.elliptical(w * 0.62, h - edge),
        clockwise: true,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.brandGreen);
  }

  @override
  bool shouldRepaint(covariant _GreenArcPainter oldDelegate) => false;
}
