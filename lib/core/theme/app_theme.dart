import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Bảng màu trung tính, điểm nhấn xanh lá trầm.
  static const Color jade = Color(0xFF176B5B);
  static const Color jadeBright = Color(0xFF2B8A76);
  static const Color jadeMist = Color(0xFFE5F2ED);
  static const Color jadePale = Color(0xFFF2F8F5);
  static const Color ivory = Color(0xFFF7F9F8);
  static const Color ivoryDeep = Color(0xFFEEF2F0);
  static const Color champagne = Color(0xFF9B8050);
  static const Color champagneSoft = Color(0xFFF2EBDD);
  static const Color ink = Color(0xFF192B27);
  static const Color inkSoft = Color(0xFF667772);
  static const Color outline = Color(0xFFD8E1DD);
  static const Color outlineSoft = Color(0xFFE8EEEB);
  static const Color darkSurface = Color(0xFF111B19);
  static const Color darkCard = Color(0xFF1A2925);
  static const Color darkJadeMist = Color(0xFF244A40);
  static const Color danger = Color(0xFFB5473C);
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: AppColors.jade,
      brightness: brightness,
    );

    final scheme = isDark
        ? baseScheme.copyWith(
            primary: const Color(0xFF8BD0BC),
            onPrimary: AppColors.darkSurface,
            primaryContainer: AppColors.darkJadeMist,
            onPrimaryContainer: const Color(0xFFE0F4EC),
            secondary: const Color(0xFFD4BD8D),
            onSecondary: AppColors.darkSurface,
            secondaryContainer: const Color(0xFF3A3529),
            onSecondaryContainer: const Color(0xFFF0E5CF),
            surface: AppColors.darkSurface,
            onSurface: const Color(0xFFEAF1ED),
            surfaceContainerHighest: AppColors.darkCard,
            onSurfaceVariant: const Color(0xFFAABBB4),
            outline: const Color(0xFF455B53),
            outlineVariant: const Color(0xFF2B3D37),
          )
        : baseScheme.copyWith(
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

    final baseText = ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: scheme,
    ).textTheme;

    final textTheme = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      headlineMedium: baseText.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleLarge: baseText.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: baseText.bodyLarge?.copyWith(height: 1.42),
      bodyMedium: baseText.bodyMedium?.copyWith(height: 1.38),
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
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: isDark ? AppColors.darkCard : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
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
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        indicatorColor: isDark ? AppColors.darkJadeMist : AppColors.jadeMist,
        elevation: 0,
        height: 66,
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
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        showDragHandle: true,
      ),
    );
  }
}
