import 'package:flutter/material.dart';

import 'package:ukm_hub/ui/core/themes/app_colors.dart';

ThemeData buildOprecTheme() {
  final colorScheme = ColorScheme.fromSeed(seedColor: AppColors.brandGreen)
      .copyWith(primary: AppColors.brandGreen, onPrimary: Colors.white);

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.brandBackground,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.brandGreen,
      foregroundColor: Colors.white,
      elevation: 4,
      shadowColor: AppColors.brandShadow,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
        borderSide: BorderSide(color: AppColors.borderInput),
      ),
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    ),
  );
}
