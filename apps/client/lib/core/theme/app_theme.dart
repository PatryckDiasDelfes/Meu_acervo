import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas = dark ? AppColors.darkCanvas : AppColors.ivory;
    final panel = dark ? AppColors.darkPanel : AppColors.creamPanel;
    final control = dark ? AppColors.darkControl : AppColors.creamControl;
    final ink = dark ? AppColors.darkInk : AppColors.navyInk;
    final colors =
        ColorScheme.fromSeed(
          seedColor: AppColors.greenPrimary,
          brightness: brightness,
        ).copyWith(
          primary: dark ? AppColors.greenPrimary : AppColors.oliveInk,
          onPrimary: dark ? AppColors.darkCanvas : Colors.white,
          primaryContainer: AppColors.greenPrimary,
          onPrimaryContainer: AppColors.darkCanvas,
          secondary: dark ? AppColors.darkBlue : AppColors.blueSecondary,
          onSecondary: dark ? AppColors.darkCanvas : Colors.white,
          surface: canvas,
          onSurface: ink,
          surfaceContainerLow: panel,
          surfaceContainer: panel,
          surfaceContainerHigh: control,
        );
    final base = ThemeData(colorScheme: colors, fontFamily: 'Inter');
    TextStyle? heading(TextStyle? style) => style?.copyWith(
      fontFamily: 'Space Grotesk',
      fontWeight: FontWeight.w700,
      color: ink,
    );
    final text = base.textTheme;
    return base.copyWith(
      textTheme: text.copyWith(
        displaySmall: heading(text.displaySmall),
        headlineLarge: heading(text.headlineLarge),
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
        titleMedium: heading(text.titleMedium),
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: heading(text.headlineSmall),
      ),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: panel,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: control,
        selectedColor: colors.primaryContainer,
        labelStyle: TextStyle(color: ink),
        secondaryLabelStyle: TextStyle(color: colors.onPrimaryContainer),
        side: BorderSide.none,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: canvas,
        indicatorColor: colors.primaryContainer,
        height: 72,
      ),
    );
  }
}
