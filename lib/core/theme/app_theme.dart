import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  static const Color jade = Color(0xFF214D43);
  static const Color jadeBright = Color(0xFF397466);
  static const Color jadeMist = Color(0xFFE7F0EB);
  static const Color jadePale = Color(0xFFF4F7F3);
  static const Color ivory = Color(0xFFF7F6F1);
  static const Color ivoryDeep = Color(0xFFEDEBE2);
  static const Color champagne = Color(0xFF8A5A35);
  static const Color champagneSoft = Color(0xFFF3E9DE);
  static const Color ink = Color(0xFF202923);
  static const Color inkSoft = Color(0xFF68736C);
  static const Color outline = Color(0xFFDDE3DC);
  static const Color outlineSoft = Color(0xFFEAEEE8);
  static const Color darkSurface = Color(0xFF111B18);
  static const Color darkCard = Color(0xFF1D2B26);
  static const Color darkJadeMist = Color(0xFF29483E);
  static const Color danger = Color(0xFFB5473C);
}

class AppTheme {
  AppTheme._();
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.jade,
      brightness: brightness,
    );
    final scheme =
        isDark
            ? base.copyWith(
              primary: const Color(0xFF9BCDB8),
              onPrimary: AppColors.darkSurface,
              primaryContainer: AppColors.darkJadeMist,
              onPrimaryContainer: const Color(0xFFE4F3E9),
              secondary: const Color(0xFFE0C39B),
              onSecondary: AppColors.darkSurface,
              secondaryContainer: const Color(0xFF453729),
              onSecondaryContainer: const Color(0xFFF4E8D6),
              surface: AppColors.darkSurface,
              onSurface: const Color(0xFFEDF2EC),
              surfaceContainerHighest: AppColors.darkCard,
              onSurfaceVariant: const Color(0xFFB4C1B8),
              outline: const Color(0xFF485A50),
              outlineVariant: const Color(0xFF304139),
            )
            : base.copyWith(
              primary: AppColors.jade,
              onPrimary: Colors.white,
              primaryContainer: AppColors.jadeMist,
              onPrimaryContainer: AppColors.ink,
              secondary: AppColors.champagne,
              onSecondary: Colors.white,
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
    final text = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.8,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.6,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -.4,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.25,
      ),
      titleMedium: baseText.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: baseText.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: baseText.bodyMedium?.copyWith(height: 1.4),
      labelLarge: baseText.labelLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: text,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkCard : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkCard : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        indicatorColor: isDark ? AppColors.darkJadeMist : AppColors.jadeMist,
        elevation: 0,
        height: 70,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            height: 1.1,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
    );
  }
}
