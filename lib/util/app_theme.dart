import 'package:material_ui/material_ui.dart';

/// App-wide [ThemeData] for the two appearance modes selectable in Settings.
///
/// Both modes share the brand accent ([accent]) and shape language; only the
/// surface/on-surface colors swap. Pages should read colors from
/// `Theme.of(context)` instead of hard-coding black/white so both modes render
/// correctly.
class AppTheme {
  AppTheme._();

  /// Brand accent (orange) shared by light and dark.
  static const Color accent = Color(0xFFF26A1B);

  /// Reddit-style orange used for primary action buttons.
  static const Color redditOrange = Color(0xFFFF4500);

  /// Bundled typeface (Inter variable font, OFL). Falls back to system.
  static const String fontFamily = 'Inter';

  /// Dark scaffold background.
  static const Color darkSurface = Color(0xFF000000);

  /// Slightly raised dark surface (cards, sheets, app bars).
  static const Color darkSurfaceRaised = Color(0xFF141C2B);

  /// Light scaffold background.
  static const Color lightSurface = Color(0xFFF7F8FA);

  /// Slightly raised light surface (cards, sheets, app bars).
  static const Color lightSurfaceRaised = Color(0xFFFFFFFF);

  /// Secondary/gray used for subtitles in both modes.
  static const Color gray = Color(0xFF8E8E93);

  // â”€â”€ Light â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  static ThemeData light() {
    const onSurface = Color(0xFF111418);
    final scheme = ColorScheme.light(
      primary: accent,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      surface: lightSurfaceRaised,
      onSurface: onSurface,
      surfaceContainerHighest: const Color(0xFFEDEFF3),
      outline: const Color(0xFFD5D9E0),
      outlineVariant: const Color(0xFFE3E6EB),
      error: const Color(0xFFB3261E),
    );
    return _build(scheme, scaffoldBackground: lightSurface);
  }

  // â”€â”€ Dark â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  static ThemeData dark() {
    const onSurface = Color(0xFFF2F4F7);
    final scheme = ColorScheme.dark(
      primary: accent,
      onPrimary: Colors.white,
      secondary: accent,
      onSecondary: Colors.white,
      surface: darkSurfaceRaised,
      onSurface: onSurface,
      surfaceContainerHighest: const Color(0xFF1E2530),
      outline: const Color(0xFF3D4654),
      outlineVariant: const Color(0xFF2A3240),
      error: const Color(0xFFFFB4AB),
    );
    return _build(scheme, scaffoldBackground: darkSurface);
  }

  // â”€â”€ Shared â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

  static ThemeData _build(ColorScheme scheme, {required Color scaffoldBackground}) {
    final base = scheme.brightness == Brightness.dark ? ThemeData.dark() : ThemeData.light();
    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
      canvasColor: scaffoldBackground,
      primaryColor: accent,
      textTheme: _textTheme(base.textTheme, scheme.onSurface),
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: scheme.onSurface),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: scheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: gray,
        textColor: scheme.onSurface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accent.withValues(alpha: 0.5) : null,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: scheme.outline,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: scheme.outline,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest,
        // Reddit-style forms: no field outlines — a filled box is enough.
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: scheme.surface,
        contentTextStyle: TextStyle(color: scheme.onSurface),
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
      ),
    );
  }

  /// Readable type scale: clear hierarchy, comfortable sizes, tight tracking.
  static TextTheme _textTheme(TextTheme base, Color onSurface) {
    final muted = onSurface.withValues(alpha: 0.62);
    return base
        .apply(fontFamily: fontFamily, bodyColor: onSurface, displayColor: onSurface)
        .copyWith(
          displayLarge: base.displayLarge?.copyWith(fontSize: 40, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -0.5),
          displayMedium: base.displayMedium?.copyWith(fontSize: 34, fontWeight: FontWeight.w800, height: 1.12, letterSpacing: -0.4),
          displaySmall: base.displaySmall?.copyWith(fontSize: 28, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -0.3),
          headlineLarge: base.headlineLarge?.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2, letterSpacing: -0.3),
          headlineMedium: base.headlineMedium?.copyWith(fontSize: 22, fontWeight: FontWeight.w700, height: 1.22, letterSpacing: -0.2),
          headlineSmall: base.headlineSmall?.copyWith(fontSize: 19, fontWeight: FontWeight.w700, height: 1.25, letterSpacing: -0.1),
          titleLarge: base.titleLarge?.copyWith(fontSize: 19, fontWeight: FontWeight.w700, height: 1.3),
          titleMedium: base.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: 0.1),
          titleSmall: base.titleSmall?.copyWith(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, letterSpacing: 0.1),
          bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
          bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
          bodySmall: base.bodySmall?.copyWith(fontSize: 12, height: 1.4, color: muted),
          labelLarge: base.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
          labelMedium: base.labelMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.2),
          labelSmall: base.labelSmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.3, color: muted),
        );
  }
}


