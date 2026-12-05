import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand colours: the same in light and dark mode.
class AppColors {
  static const primary = Color(0xFF0B7A63);
  static const primaryDark = Color(0xFF065A49);
  static const amber = Color(0xFFB26B00);
  static const danger = Color(0xFFD64545);
}

/// Neutral colours that change with light / dark mode.
/// Read them with `context.colors.ink`, `context.colors.surface`...
/// (going through the Theme means widgets rebuild when the mode changes).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.surface,
    required this.background,
    required this.ink,
    required this.body,
    required this.muted,
    required this.border,
    required this.primarySoft,
    required this.onPrimarySoft,
    required this.amberSoft,
    required this.dangerSoft,
    required this.snackAccent,
  });

  final Color surface; // cards, inputs, bars
  final Color background; // page background
  final Color ink; // titles
  final Color body; // long paragraphs
  final Color muted; // secondary text, icons
  final Color border;
  final Color primarySoft;
  final Color onPrimarySoft; // text on primarySoft
  final Color amberSoft;
  final Color dangerSoft;
  final Color snackAccent; // check icon / action in snack bars

  static const light = AppPalette(
    surface: Colors.white,
    background: Color(0xFFF5F8F7),
    ink: Color(0xFF14302A),
    body: Color(0xFF3E5650),
    muted: Color(0xFF6C807A),
    border: Color(0xFFE3EBE8),
    primarySoft: Color(0xFFE4F3EE),
    onPrimarySoft: Color(0xFF065A49),
    amberSoft: Color(0xFFFFF3D9),
    dangerSoft: Color(0xFFFCE9E9),
    snackAccent: Color(0xFF7FE0C3),
  );

  static const dark = AppPalette(
    surface: Color(0xFF18221F),
    background: Color(0xFF0F1614),
    ink: Color(0xFFE6EFEC),
    body: Color(0xFFC3D1CC),
    muted: Color(0xFF93A6A0),
    border: Color(0xFF2A3833),
    primarySoft: Color(0xFF173A31),
    onPrimarySoft: Color(0xFF8FDCC4),
    amberSoft: Color(0xFF3A2C12),
    dangerSoft: Color(0xFF3D1E1E),
    snackAccent: Color(0xFF0B7A63),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(AppPalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      surface: l(surface, other.surface),
      background: l(background, other.background),
      ink: l(ink, other.ink),
      body: l(body, other.body),
      muted: l(muted, other.muted),
      border: l(border, other.border),
      primarySoft: l(primarySoft, other.primarySoft),
      onPrimarySoft: l(onPrimarySoft, other.onPrimarySoft),
      amberSoft: l(amberSoft, other.amberSoft),
      dangerSoft: l(dangerSoft, other.dangerSoft),
      snackAccent: l(snackAccent, other.snackAccent),
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get colors => Theme.of(this).extension<AppPalette>()!;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppShadows {
  static const soft = [
    BoxShadow(color: Color(0x0F14302A), blurRadius: 18, offset: Offset(0, 6)),
  ];
  static const bar = [
    BoxShadow(color: Color(0x1214302A), blurRadius: 24, offset: Offset(0, -6)),
  ];
}

ThemeData buildLightTheme() => _buildTheme(Brightness.light, AppPalette.light);
ThemeData buildDarkTheme() => _buildTheme(Brightness.dark, AppPalette.dark);

ThemeData _buildTheme(Brightness brightness, AppPalette p) {
  final base = ThemeData(brightness: brightness, useMaterial3: true);
  final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
    bodyColor: p.ink,
    displayColor: p.ink,
  );
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    error: AppColors.danger,
    surface: p.surface,
    onSurface: p.ink,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    textTheme: textTheme,
    extensions: [p],
    dividerColor: p.border,
    appBarTheme: AppBarTheme(foregroundColor: p.ink),
    dialogTheme: DialogThemeData(backgroundColor: p.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: p.primarySoft,
      elevation: 8,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
