import 'package:flutter/material.dart';

import '../../domain/media_entry.dart';

abstract final class ShelfColors {
  // Premium Dark Glassmorphism Palette
  static const darkBackground = Color(0xFF0B1020);
  static const darkSurface = Color(0xFF121A2E);
  static const darkRaised = Color(0xFF1A2440);
  static const primaryBlue = Color(0xFF4F8CFF);
  static const secondaryViolet = Color(0xFF9B6DFF);
  static const accentCyan = Color(0xFF38D9FF);
  static const primaryText = Color(0xFFFFFFFF);
  static const secondaryText = Color(0xFFAAB4CC);

  // Legacy alias kept for compatibility
  static const sage = accentCyan;

  // Light Mode Palette
  static const lightBackground = Color(0xFFF3F6FC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF121A2E);
  static const muted = Color(0xFF5D6A85);

  // Media Type Accents
  static const book = Color(0xFFF2C272);
  static const movie = secondaryViolet;
  static const series = accentCyan;
  static const bookLight = Color(0xFF8C621B);
  static const movieLight = Color(0xFF5B47A3);
  static const seriesLight = Color(0xFF0E6E85);
  static const danger = Color(0xFFFF6B81);

  /// Contrast-safe media accent color for the active [brightness].
  static Color mediaAccent(MediaType type, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (type) {
      MediaType.book => isDark ? book : bookLight,
      MediaType.movie => isDark ? movie : movieLight,
      MediaType.series => isDark ? series : seriesLight,
    };
  }

  /// Contrast-safe rating star color for the active [brightness].
  static Color star(Brightness brightness) =>
      brightness == Brightness.dark ? book : bookLight;
}

abstract final class ShelfSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

abstract final class ShelfRadius {
  static const card = 22.0;
  static const control = 16.0;
  static const pill = 100.0;
}

ThemeData shelfTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final surface = isDark ? ShelfColors.darkSurface : ShelfColors.lightSurface;
  final background = isDark
      ? ShelfColors.darkBackground
      : ShelfColors.lightBackground;
  final onSurface = isDark ? ShelfColors.primaryText : ShelfColors.ink;
  final muted = isDark ? ShelfColors.secondaryText : ShelfColors.muted;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: ShelfColors.primaryBlue,
        brightness: brightness,
        surface: surface,
      ).copyWith(
        primary: isDark ? ShelfColors.primaryBlue : const Color(0xFF2F6CE5),
        onPrimary: Colors.white,
        secondary: isDark
            ? ShelfColors.secondaryViolet
            : const Color(0xFF6B46C1),
        onSecondary: Colors.white,
        tertiary: isDark ? ShelfColors.accentCyan : const Color(0xFF0E7490),
        surface: surface,
        surfaceContainerLowest: background,
        surfaceContainerLow: isDark
            ? const Color(0xFF10172B)
            : const Color(0xFFEEF2FA),
        surfaceContainer: isDark
            ? ShelfColors.darkRaised
            : const Color(0xFFE6ECF7),
        surfaceContainerHigh: isDark
            ? const Color(0xFF233054)
            : const Color(0xFFDCE4F4),
        onSurface: onSurface,
        onSurfaceVariant: muted,
        outline: isDark
            ? Colors.white.withValues(alpha: .18)
            : const Color(0xFFD0DAEC),
        error: isDark ? ShelfColors.danger : const Color(0xFFC81E3A),
      );
  final baseText = ThemeData(brightness: brightness).textTheme.apply(
    fontFamily: 'PlusJakartaSans',
    bodyColor: onSurface,
    displayColor: onSurface,
  );
  final text = baseText.copyWith(
    displayLarge: baseText.displayLarge?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    displayMedium: baseText.displayMedium?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    displaySmall: baseText.displaySmall?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    headlineLarge: baseText.headlineLarge?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: baseText.headlineMedium?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    headlineSmall: baseText.headlineSmall?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
    titleLarge: baseText.titleLarge?.copyWith(
      fontFamily: 'Sentient',
      fontWeight: FontWeight.w700,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    textTheme: text,
    dividerColor: isDark
        ? Colors.white.withValues(alpha: .10)
        : scheme.outline.withValues(alpha: .55),
    cardTheme: CardThemeData(
      color: isDark ? Colors.white.withValues(alpha: .08) : surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.card),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: .16)
              : scheme.outline.withValues(alpha: .65),
        ),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: onSurface,
      elevation: 0,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: isDark
          ? const Color(0xFF141D35)
          : ShelfColors.lightSurface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: .18)
              : scheme.outline.withValues(alpha: .6),
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: isDark
          ? const Color(0xFF131B32)
          : ShelfColors.lightSurface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: isDark
          ? Colors.white.withValues(alpha: .28)
          : scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark
          ? Colors.white.withValues(alpha: .07)
          : const Color(0xFFEEF2FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.control),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.control),
        borderSide: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: .16)
              : scheme.outline.withValues(alpha: .7),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.control),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.control),
        borderSide: BorderSide(color: scheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.control),
        borderSide: BorderSide(color: scheme.error, width: 1.6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: isDark
          ? Colors.white.withValues(alpha: .07)
          : const Color(0xFFEEF2FA),
      selectedColor: scheme.primary.withValues(alpha: isDark ? .26 : .16),
      side: BorderSide(
        color: isDark
            ? Colors.white.withValues(alpha: .16)
            : scheme.outline.withValues(alpha: .65),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ShelfRadius.pill),
      ),
      labelStyle: text.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.primary.withValues(alpha: isDark ? .28 : .16);
          }
          return isDark
              ? Colors.white.withValues(alpha: .06)
              : const Color(0xFFEEF2FA);
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return isDark ? Colors.white : scheme.primary;
          }
          return muted;
        }),
        side: WidgetStateProperty.all(
          BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: .16)
                : scheme.outline.withValues(alpha: .7),
          ),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary.withValues(alpha: isDark ? .22 : .14),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          color: states.contains(WidgetState.selected)
              ? (isDark ? Colors.white : scheme.primary)
              : muted,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: scheme.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShelfRadius.control),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(
          color: isDark
              ? Colors.white.withValues(alpha: .20)
              : scheme.outline,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ShelfRadius.control),
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: isDark
          ? const Color(0xFF1A2542)
          : const Color(0xFF18223A),
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: .16)),
      ),
    ),
  );
}
