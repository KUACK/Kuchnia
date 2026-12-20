import 'package:flutter/material.dart';

/// „Bazylia i masło”. Tertiary is reserved for upcoming expiration dates.
ThemeData kuchniaTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF101B17) : const Color(0xFFF7F6EF);
  final group = dark ? const Color(0xFF1C2A24) : const Color(0xFFFFFFFC);
  final ink = dark ? const Color(0xFFF4F7EF) : const Color(0xFF172A23);
  final muted = dark ? const Color(0xFFB8C9BF) : const Color(0xFF52645B);
  final basil = dark ? const Color(0xFF97E3BA) : const Color(0xFF116047);
  final mint = dark ? const Color(0xFF253E32) : const Color(0xFFE0F0E5);
  final amber = dark ? const Color(0xFFFFD186) : const Color(0xFF814200);
  final red = dark ? const Color(0xFFFFADB1) : const Color(0xFFA12B35);
  final line = dark ? const Color(0xFF91A79B) : const Color(0xFF78867C);

  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF116047),
    brightness: brightness,
    surface: background,
    surfaceContainerLow: group,
    surfaceContainer: group,
    onSurface: ink,
    onSurfaceVariant: muted,
    primary: basil,
    onPrimary: dark ? const Color(0xFF093B2B) : Colors.white,
    primaryContainer: mint,
    onPrimaryContainer: basil,
    secondary: basil,
    secondaryContainer: mint,
    onSecondaryContainer: basil,
    tertiary: amber,
    tertiaryContainer: dark ? const Color(0xFF49341B) : const Color(0xFFFFEBC4),
    onTertiaryContainer: amber,
    error: red,
    onError: dark ? const Color(0xFF512229) : Colors.white,
    errorContainer: dark ? const Color(0xFF512229) : const Color(0xFFFFE6E6),
    onErrorContainer: red,
    outline: line,
    outlineVariant: Color.alphaBlend(line.withValues(alpha: 0.26), group),
  );
  final base = ThemeData(
    colorScheme: colors,
    fontFamily: 'DM Sans',
    useMaterial3: true,
  );
  final type = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  const bold = FontWeight.w700;
  final buttonText = type.labelLarge!.copyWith(
    fontSize: 16,
    fontWeight: bold,
    height: 1.25,
    letterSpacing: 0,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
  return base.copyWith(
    scaffoldBackgroundColor: background,
    textTheme: type.copyWith(
      headlineLarge: type.headlineLarge!.copyWith(
        fontSize: 34,
        height: 1.15,
        fontWeight: bold,
        letterSpacing: -1.2,
      ),
      titleLarge: type.titleLarge!.copyWith(
        fontSize: 22,
        height: 1.2,
        fontWeight: bold,
        letterSpacing: -0.5,
      ),
      titleMedium: type.titleMedium!.copyWith(
        fontSize: 16,
        height: 1.25,
        fontWeight: bold,
        letterSpacing: 0,
      ),
      bodyMedium: type.bodyMedium!.copyWith(
        fontSize: 14,
        height: 1.35,
        letterSpacing: 0,
      ),
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: background,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: type.titleLarge!.copyWith(fontWeight: bold),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 54),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: buttonText.copyWith(fontSize: 17),
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        textStyle: buttonText,
        shape: shape,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: group,
      labelStyle: TextStyle(color: muted),
      errorMaxLines: 5,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: group,
      elevation: 0,
      height: 72,
      indicatorColor: mint,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? basil : muted,
          size: 23,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return type.labelMedium!.copyWith(
          color: selected ? basil : muted,
          fontSize: 13,
          fontWeight: selected ? bold : FontWeight.w400,
          letterSpacing: 0,
        );
      }),
    ),
  );
}
