import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color jade = Color(0xFF0F766E);
  static const Color jadeBright = Color(0xFF14B8A6);
  static const Color jadeMist = Color(0xFFDDF5EF);
  static const Color jadePale = Color(0xFFEFFBF8);
  static const Color ivory = Color(0xFFFFFDF7);
  static const Color ivoryDeep = Color(0xFFF7F1E3);
  static const Color champagne = Color(0xFFB8954A);
  static const Color champagneSoft = Color(0xFFF2E4C4);
  static const Color ink = Color(0xFF102A28);
  static const Color inkSoft = Color(0xFF4B5F5B);
  static const Color outline = Color(0xFFCBC3B2);
  static const Color outlineSoft = Color(0xFFE7E0D2);
  static const Color darkSurface = Color(0xFF0B1F1D);
  static const Color darkCard = Color(0xFF13312E);
  static const Color darkJadeMist = Color(0xFF1D4B46);
  static const Color danger = Color(0xFFB3261E);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final seed = AppColors.jade;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );

    final scheme =
        isDark
            ? baseScheme.copyWith(
              primary: const Color(0xFF7DD3C7),
              onPrimary: AppColors.darkSurface,
              primaryContainer: AppColors.darkJadeMist,
              onPrimaryContainer: const Color(0xFFD7F7F1),
              secondary: const Color(0xFFD8B96B),
              onSecondary: AppColors.darkSurface,
              secondaryContainer: const Color(0xFF453A22),
              onSecondaryContainer: const Color(0xFFF8E7C3),
              surface: AppColors.darkSurface,
              onSurface: const Color(0xFFF2F7F4),
              surfaceContainerHighest: AppColors.darkCard,
              onSurfaceVariant: const Color(0xFFB7C9C5),
              outline: const Color(0xFF54706C),
              outlineVariant: const Color(0xFF2B4A46),
            )
            : baseScheme.copyWith(
              primary: AppColors.jade,
              onPrimary: Colors.white,
              primaryContainer: AppColors.jadeMist,
              onPrimaryContainer: AppColors.ink,
              secondary: AppColors.champagne,
              onSecondary: AppColors.ink,
              secondaryContainer: AppColors.champagneSoft,
              onSecondaryContainer: AppColors.ink,
              surface: AppColors.ivory,
              onSurface: AppColors.ink,
              surfaceContainerHighest: AppColors.ivoryDeep,
              onSurfaceVariant: AppColors.inkSoft,
              outline: AppColors.outline,
              outlineVariant: AppColors.outlineSoft,
              error: AppColors.danger,
              onError: Colors.white,
            );

    final baseText =
        ThemeData(
          brightness: brightness,
          useMaterial3: true,
          colorScheme: scheme,
        ).textTheme;

    final textTheme = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleLarge: baseText.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodyLarge: baseText.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: baseText.bodyMedium?.copyWith(height: 1.4),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkCard : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        indicatorColor: isDark ? AppColors.darkJadeMist : AppColors.jadeMist,
        elevation: 0,
        height: 68,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
      ),
    );
  }
}
