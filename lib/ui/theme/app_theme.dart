import 'package:material_ui/material_ui.dart';

class AppTheme {
  AppTheme._();

  static bool isDark = true;

  static const String monoFontFamily = 'monospace';

  static const Color _darkScaffoldBg = Color(0xFF0D1117);
  static const Color _lightScaffoldBg = Color(0xFFF6F8FA);

  static const Color _darkSurface = Color(0xFF161B22);
  static const Color _lightSurface = Color(0xFFFFFFFF);

  static const Color _darkSurfaceHigh = Color(0xFF1F2630);
  static const Color _lightSurfaceHigh = Color(0xFFF0F3F6);

  static const Color _darkSurfaceElevated = Color(0xFF262E3A);
  static const Color _lightSurfaceElevated = Color(0xFFEAEFF4);

  static const Color _darkBorder = Color(0xFF30363D);
  static const Color _lightBorder = Color(0xFFD0D7DE);

  static const Color _darkTextPrimary = Color(0xFFE6EDF3);
  static const Color _lightTextPrimary = Color(0xFF1F2328);

  static const Color _darkTextSecondary = Color(0xFF9EAAB6);
  static const Color _lightTextSecondary = Color(0xFF57606A);

  static const Color _darkTextMuted = Color(0xFF6E7681);
  static const Color _lightTextMuted = Color(0xFF8C959F);

  static const Color _darkAccent = Color(0xFF38BDF8);
  static const Color _lightAccent = Color(0xFF0284C7);

  static const Color _darkSuccess = Color(0xFF22C55E);
  static const Color _lightSuccess = Color(0xFF16A34A);

  static const Color _darkWarning = Color(0xFFF59E0B);
  static const Color _lightWarning = Color(0xFFD97706);

  static const Color _darkError = Color(0xFFEF4444);
  static const Color _lightError = Color(0xFFDC2626);

  static Color get scaffoldBg => isDark ? _darkScaffoldBg : _lightScaffoldBg;
  static Color get surface => isDark ? _darkSurface : _lightSurface;
  static Color get surfaceHigh => isDark ? _darkSurfaceHigh : _lightSurfaceHigh;
  static Color get surfaceElevated =>
      isDark ? _darkSurfaceElevated : _lightSurfaceElevated;
  static Color get border => isDark ? _darkBorder : _lightBorder;
  static Color get textPrimary => isDark ? _darkTextPrimary : _lightTextPrimary;
  static Color get textSecondary =>
      isDark ? _darkTextSecondary : _lightTextSecondary;
  static Color get textMuted => isDark ? _darkTextMuted : _lightTextMuted;
  static Color get accent => isDark ? _darkAccent : _lightAccent;
  static Color get success => isDark ? _darkSuccess : _lightSuccess;
  static Color get warning => isDark ? _darkWarning : _lightWarning;
  static Color get error => isDark ? _darkError : _lightError;

  static ThemeData darkTheme() => _buildTheme(dark: true);

  static ThemeData lightTheme() => _buildTheme(dark: false);

  static ThemeData _buildTheme({required bool dark}) {
    final bg = dark ? _darkScaffoldBg : _lightScaffoldBg;
    final surf = dark ? _darkSurface : _lightSurface;
    final surfHigh = dark ? _darkSurfaceHigh : _lightSurfaceHigh;
    final surfElev = dark ? _darkSurfaceElevated : _lightSurfaceElevated;
    final brd = dark ? _darkBorder : _lightBorder;
    final txtPrimary = dark ? _darkTextPrimary : _lightTextPrimary;
    final txtSecondary = dark ? _darkTextSecondary : _lightTextSecondary;
    final txtMuted = dark ? _darkTextMuted : _lightTextMuted;
    final acc = dark ? _darkAccent : _lightAccent;
    final err = dark ? _darkError : _lightError;

    final colorScheme = dark
        ? ColorScheme.dark(
            primary: acc,
            secondary: acc,
            surface: surf,
            error: err,
            onSurface: txtPrimary,
          )
        : ColorScheme.light(
            primary: acc,
            secondary: acc,
            surface: surf,
            error: err,
            onSurface: txtPrimary,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      visualDensity: VisualDensity.compact,
      scaffoldBackgroundColor: bg,
      colorScheme: colorScheme,
      cardTheme: CardThemeData(
        color: surf,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: brd),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: brd,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfHigh,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 8,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: brd),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: brd),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: BorderSide(color: acc, width: 1.5),
        ),
        hintStyle: TextStyle(color: txtMuted, fontSize: 12),
        labelStyle: TextStyle(color: txtSecondary, fontSize: 12),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surf,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: brd),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfElev,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: brd),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: surfElev,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: brd),
        ),
        textStyle: TextStyle(color: txtPrimary, fontSize: 11),
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: txtPrimary),
        bodyMedium: TextStyle(color: txtPrimary),
        bodySmall: TextStyle(color: txtSecondary),
        titleMedium: TextStyle(color: txtPrimary, fontWeight: FontWeight.w600),
      ),
    );
  }
}
