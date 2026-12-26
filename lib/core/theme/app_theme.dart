import 'package:flutter/material.dart';

/// Ink on paper, like the mark of the app, with violet as the one accent.
/// The covers bring all other colors.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.paper,
    required this.card,
    required this.ink,
    required this.inkSoft,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.danger,
  });

  static const light = AppColors(
    paper: Color(0xFFF6F6F8),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF15141A),
    inkSoft: Color(0xFF5C5A66),
    line: Color(0xFFDEDCE4),
    accent: Color(0xFF4F43D8),
    accentSoft: Color(0xFFE9E7FB),
    danger: Color(0xFFB3261E),
  );

  static const dark = AppColors(
    paper: Color(0xFF121117),
    card: Color(0xFF1D1C24),
    ink: Color(0xFFF1F0F5),
    inkSoft: Color(0xFFB0ADBB),
    line: Color(0xFF383642),
    accent: Color(0xFFB0A9FF),
    accentSoft: Color(0xFF2E2B4C),
    danger: Color(0xFFFFB4AB),
  );

  final Color paper;
  final Color card;
  final Color ink;
  final Color inkSoft;
  final Color line;
  final Color accent;
  final Color accentSoft;
  final Color danger;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => other == null
      ? this
      : AppColors(
          paper: Color.lerp(paper, other.paper, t)!,
          card: Color.lerp(card, other.card, t)!,
          ink: Color.lerp(ink, other.ink, t)!,
          inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
          line: Color.lerp(line, other.line, t)!,
          accent: Color.lerp(accent, other.accent, t)!,
          accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
          danger: Color.lerp(danger, other.danger, t)!,
        );
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  TextTheme get texts => Theme.of(this).textTheme;
}

abstract final class AppTheme {
  static const _titles = 'Literata';
  static const _body = 'Inter';

  static final light = _build(Brightness.light, AppColors.light);
  static final dark = _build(Brightness.dark, AppColors.dark);

  static ThemeData _build(Brightness brightness, AppColors c) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.light.accent,
          brightness: brightness,
        ).copyWith(
          primary: c.accent,
          onPrimary: c.paper,
          secondaryContainer: c.accentSoft,
          onSecondaryContainer: c.ink,
          surface: c.paper,
          onSurface: c.ink,
          onSurfaceVariant: c.inkSoft,
          outline: c.inkSoft,
          outlineVariant: c.line,
          error: c.danger,
          surfaceContainerLowest: c.card,
          surfaceContainerLow: c.card,
          surfaceContainer: c.card,
          surfaceContainerHigh: c.card,
          surfaceContainerHighest: c.card,
          surfaceTint: Colors.transparent,
          inverseSurface: c.ink,
          onInverseSurface: c.paper,
          inversePrimary: brightness == Brightness.light
              ? AppColors.dark.accent
              : AppColors.light.accent,
        );
    final texts = _texts(c);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const buttonSize = Size(64, 52);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);
    return ThemeData(
      colorScheme: scheme,
      fontFamily: _body,
      textTheme: texts,
      scaffoldBackgroundColor: c.paper,
      extensions: [c],
      appBarTheme: AppBarTheme(
        backgroundColor: c.paper,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: texts.titleLarge,
      ),
      dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
      cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.ink,
          foregroundColor: c.paper,
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: shape,
          textStyle: texts.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: buttonSize,
          padding: buttonPadding,
          side: BorderSide(color: c.inkSoft),
          shape: shape,
          textStyle: texts.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          minimumSize: const Size(48, 48),
          textStyle: texts.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: const Size.square(48),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.card,
        selectedColor: c.ink,
        checkmarkColor: c.paper,
        side: BorderSide(color: c.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: texts.labelLarge!.copyWith(
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.paper : c.ink,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.card,
        hintStyle: texts.bodyLarge!.copyWith(color: c.inkSoft),
        labelStyle: texts.bodyLarge!.copyWith(color: c.inkSoft),
        errorMaxLines: 3,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.inkSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.inkSoft),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        indicatorColor: c.accentSoft,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => texts.labelMedium!.copyWith(
            color: states.contains(WidgetState.selected) ? c.ink : c.inkSoft,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? c.accent : c.inkSoft,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.card,
        indicatorColor: c.accentSoft,
        selectedIconTheme: IconThemeData(color: c.accent),
        unselectedIconTheme: IconThemeData(color: c.inkSoft),
        selectedLabelTextStyle: texts.labelMedium!.copyWith(color: c.ink),
        unselectedLabelTextStyle: texts.labelMedium!.copyWith(color: c.inkSoft),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.paper,
        modalBackgroundColor: c.paper,
        showDragHandle: true,
        constraints: const BoxConstraints(maxWidth: 560),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        titleTextStyle: texts.titleLarge,
        contentTextStyle: texts.bodyLarge,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.ink,
        contentTextStyle: texts.bodyMedium!.copyWith(color: c.paper),
        actionTextColor: brightness == Brightness.light
            ? AppColors.dark.accent
            : AppColors.light.accent,
        shape: shape,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.line,
        linearMinHeight: 6,
        borderRadius: BorderRadius.circular(3),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.inkSoft,
        titleTextStyle: texts.titleSmall,
        subtitleTextStyle: texts.bodyMedium,
      ),
    );
  }

  static TextTheme _texts(AppColors c) {
    TextStyle title(double size, [FontWeight weight = FontWeight.w700]) =>
        TextStyle(
          fontFamily: _titles,
          fontSize: size,
          fontWeight: weight,
          height: 1.25,
          letterSpacing: 0,
          color: c.ink,
        );
    TextStyle body(double size, FontWeight weight, [Color? color]) => TextStyle(
      fontFamily: _body,
      fontSize: size,
      fontWeight: weight,
      height: 1.4,
      letterSpacing: 0,
      color: color ?? c.ink,
    );
    return TextTheme(
      displaySmall: title(34),
      headlineMedium: title(28),
      headlineSmall: title(24),
      titleLarge: title(20),
      // Titles of books.
      titleMedium: title(16),
      titleSmall: body(16, FontWeight.w600),
      bodyLarge: body(16, FontWeight.w400),
      bodyMedium: body(14, FontWeight.w400, c.inkSoft),
      bodySmall: body(13, FontWeight.w400, c.inkSoft),
      labelLarge: body(15, FontWeight.w600),
      labelMedium: body(13, FontWeight.w600),
      labelSmall: body(12, FontWeight.w500, c.inkSoft),
    );
  }
}
