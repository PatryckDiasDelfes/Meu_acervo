import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/core/theme/app_colors.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.greenPrimary,
      secondary: AppColors.blueSecondary,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      fontFamily: 'Space Grotesk',
      scaffoldBackgroundColor: brightness == Brightness.light
          ? AppColors.creamTertiary
          : colors.surface,
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
