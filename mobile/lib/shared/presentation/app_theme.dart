
import 'package:flutter/material.dart';

/// Approved editorial identity, shared by routes, forms and overlays.
ThemeData appTheme() {
  const ink = Color(0xff202223);
  const paper = Color(0xfffaf9f6);
  const quiet = Color(0xff625f59);
  const line = Color(0xffd9d6ce);
  const selected = Color(0xffe6e3dc);
  final colors = ColorScheme.fromSeed(seedColor: ink).copyWith(
    primary: ink,
    onPrimary: paper,
    primaryContainer: selected,
    onPrimaryContainer: ink,
    secondary: quiet,
    onSecondary: paper,
    secondaryContainer: selected,
    onSecondaryContainer: ink,
    tertiary: quiet,
    onTertiary: paper,
    tertiaryContainer: selected,
    onTertiaryContainer: ink,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: quiet,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xfff1efea),
    surfaceContainer: const Color(0xffeeece6),
    surfaceContainerHigh: selected,
    surfaceContainerHighest: const Color(0xffdfdcd4),
    outline: const Color(0xff817d75),
    outlineVariant: line,
    surfaceTint: Colors.transparent,
    inverseSurface: ink,
    onInverseSurface: paper,
    inversePrimary: selected,
    error: const Color(0xffa42d2d),
    onError: Colors.white,
    errorContainer: const Color(0xfff9e7e3),
    onErrorContainer: const Color(0xff6b1919),
  );
  final base = ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: paper,
    useMaterial3: true,
    fontFamily: 'Manrope',
  );
  TextStyle editorial(double size, {bool italic = false}) => TextStyle(
    fontFamily: 'CormorantGaramond',
    fontSize: size,
    fontWeight: FontWeight.w600,
    fontVariations: const [FontVariation('wght', 600)],
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    height: 1.12,
    color: ink,
  );
  final text = base.textTheme.copyWith(
    displayLarge: editorial(52, italic: true),
    displayMedium: editorial(44, italic: true),
    displaySmall: editorial(38, italic: true),
    headlineLarge: editorial(36),
    headlineMedium: editorial(32),
    headlineSmall: editorial(28),
    titleLarge: editorial(25),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w600,
    ),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.5),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.45),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));
  return base.copyWith(
    textTheme: text,
    badgeTheme: const BadgeThemeData(backgroundColor: ink, textColor: paper),
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 24,
      toolbarHeight: 72,
      titleTextStyle: editorial(32, italic: true),
      shape: const Border(bottom: BorderSide(color: line)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      indicatorColor: selected,
      indicatorShape: shape,
      labelTextStyle: WidgetStatePropertyAll(
        base.textTheme.labelMedium?.copyWith(color: ink),
      ),
      iconTheme: const WidgetStatePropertyAll(
        IconThemeData(color: ink, size: 24),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: paper,
      indicatorColor: selected,
      indicatorShape: shape,
      selectedIconTheme: const IconThemeData(color: ink),
      unselectedIconTheme: const IconThemeData(color: quiet),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: base.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        side: const BorderSide(color: quiet),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: paper,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: quiet),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: ink, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    dividerTheme: const DividerThemeData(color: line, thickness: 1, space: 24),
    cardTheme: CardThemeData(
      elevation: 0,
      color: paper,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: text.headlineSmall,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: paper,
      selectedColor: selected,
      side: const BorderSide(color: line),
      shape: shape,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(color: paper),
      actionTextColor: paper,
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}
