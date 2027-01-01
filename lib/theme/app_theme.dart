import 'package:material_ui/material_ui.dart';

/// Central palette. Every colour in the app comes from here so the brand can
/// be re-skinned in one place.
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF0F172A);
  static const Color surface = Color(0xFF1E293B);
  static const Color brand = Color(0xFFF97316);
  static const Color whatsapp = Color(0xFF25D366);
  static const Color textPrimary = Colors.white;
  static const Color textMuted = Color(0xB3FFFFFF); // white70
  static const Color textFaint = Color(0x61FFFFFF); // white38
}

class AppTheme {
  const AppTheme._();

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.textPrimary,
        centerTitle: true,
        elevation: 0,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.surface,
      ),
    );
  }
}
