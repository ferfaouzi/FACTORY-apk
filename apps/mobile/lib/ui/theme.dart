import 'package:material_ui/material_ui.dart';

enum AppTheme {
  darkPremium(Color(0xFFF2B84B), Brightness.dark, Color(0xFF101114)),
  lightPremium(Color(0xFF7A5AF8), Brightness.light, null),
  violetAi(Color(0xFF8B5CF6), Brightness.dark, Color(0xFF130C24)),
  midnightBlue(Color(0xFF4C8DFF), Brightness.dark, Color(0xFF08111F)),
  emerald(Color(0xFF1FB980), Brightness.dark, Color(0xFF07170F)),
  tunisianRed(Color(0xFFE70013), Brightness.light, null);

  const AppTheme(this.seed, this.brightness, this.background);
  final Color seed;
  final Brightness brightness;
  final Color? background;

  ThemeData get data {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      surface: background,
    );
    return ThemeData(
      colorScheme: scheme,
      fontFamily: 'Cairo',
      scaffoldBackgroundColor: scheme.surface,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 50)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
