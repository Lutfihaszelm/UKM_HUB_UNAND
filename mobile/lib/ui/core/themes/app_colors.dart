import 'package:flutter/material.dart';

/// Color tokens extracted from the UKM Hub Unand Figma design
/// (Light theme - Clean Campus White & Emerald Green).
class AppColors {
  AppColors._();

  // Backgrounds (Clean White / Off-white)
  static const Color background = Color(0xFFF8FAFC); // Canvas background
  static const Color backgroundWhite = Color(0xFFFFFFFF);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceInput = Color(0xFFF1F5F9);
  static const Color surfaceFooter = Color(0xFFF8FAFC);
  static const Color surfaceBadge = Color(0xFFE8F5E9);

  // Borders
  static const Color borderSubtle = Color(0xFFE2E8F0);
  static const Color borderInput = Color(0xFFCBD5E1);

  // Brand Green (Emerald Unand)
  static const Color primaryGreenLight = Color(0xFF2E7D32);
  static const Color primaryGreenDark = Color(0xFF2C6E49);
  static const Color accentGreen = Color(0xFF2C6E49);
  static const Color primary = Color(0xFF2C6E49);

  // Brand utama yang disepakati tim (hijau #2C6E49 + putih)
  static const Color brandGreen = Color(0xFF2C6E49);
  static const Color brandBackground = Color(0xFFE8F0EB);
  static const Color brandShadow = Color.fromRGBO(44, 110, 73, 0.5);

  // Modul 3 (desain Open Recruitment)
  static const Color actionBlue = Color(0xFF3B5BDB); // KONFIRMASI, DAFTAR SEKARANG
  static const Color oprecFileCard = Color(0xFFF7F6F2); // kartu slot berkas
  static const Color oprecCameraButton = Color(0xFFC5D5CA);
  static const Color oprecConfirmButton = Color(0xFF000000); // KONFIRMASI form
  static const Color oprecErrorOnGreen = Color(0xFFFFD4D4); // pesan error di latar hijau

  /// Latar form pendaftaran oprec: hijau tua di kiri atas, lebih terang di kanan bawah.
  static const LinearGradient oprecFormGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2C6E49), Color(0xFF2E8556), Color(0xFF34A665)],
  );

  // Warna status pendaftaran (chip dan garis waktu Pendaftaran Saya)
  static const Color statusMenunggu = Color(0xFFD97706);
  static const Color statusSeleksi = Color(0xFF3B5BDB);
  static const Color statusWawancara = Color(0xFF7C3AED);
  static const Color statusDiterima = Color(0xFF2C6E49);
  static const Color statusDitolak = Color(0xFFDC2626);
  static const Color statusDibatalkan = Color(0xFF64748B);

  // Text
  static const Color textPrimary = Color(0xFF0F172A); // Deep slate / charcoal
  static const Color textSecondary = Color(0xFF475569); // Slate grey
  static const Color textLabel = Color(0xFF334155);
  static const Color textPlaceholder = Color(0xFF94A3B8);
  static const Color textOnButton = Color(0xFFFFFFFF);
  static const Color textFooter = Color(0xFF64748B);

  // Misc
  static const Color iconMuted = Color(0xFF64748B);
  static const Color accentGold = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);

  // Gradients (Subtle white gradient / solid white feel)
  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF2E7D32), Color(0xFF2C6E49)],
  );
}
