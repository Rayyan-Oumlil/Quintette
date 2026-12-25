import 'package:material_ui/material_ui.dart';

/// Every colour, text style and size of the design system. Screens use these
/// names only, so a new look changes this file and widgets.dart, not the screens.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.selected,
    required this.text,
    required this.textSecondary,
    required this.action,
    required this.onAction,
    required this.accentText,
    required this.icon,
    required this.notice,
    required this.onNotice,
    required this.divider,
    required this.border,
    required this.error,
    required this.chosenPaper,
  });

  static const dark = AppColors(
    background: Color(0xFF0B1517),
    surface: Color(0xFF152427),
    selected: Color(0xFF2A3F43),
    text: Color(0xFFF2F5F1),
    textSecondary: Color(0xFFA9BCBE),
    action: Color(0xFFFFB067),
    onAction: Color(0xFF1C1410),
    accentText: Color(0xFFFFB067),
    icon: Color(0xFF86D3D0),
    notice: Color(0xFF0B4F55),
    onNotice: Color(0xFFFFFFFF),
    divider: Color(0xFF26393D),
    border: Color(0xFF7D9296),
    error: Color(0xFFFFB4AB),
    chosenPaper: Color(0xFFFBF2E2),
  );

  static const light = AppColors(
    background: Color(0xFFFBFAF6),
    surface: Color(0xFFFFFFFF),
    selected: Color(0xFFE4F1EE),
    text: Color(0xFF14262B),
    textSecondary: Color(0xFF51646A),
    action: Color(0xFF0B4F55),
    onAction: Color(0xFFFFFFFF),
    accentText: Color(0xFF8A4300),
    icon: Color(0xFF0B4F55),
    notice: Color(0xFFD9EFEA),
    onNotice: Color(0xFF14262B),
    divider: Color(0xFFDDE3DF),
    border: Color(0xFF6F8186),
    error: Color(0xFFB3261E),
    chosenPaper: Color(0xFFE4F1EE),
  );

  /// Paper cards and what is drawn on the table look the same in both modes.
  static const paper = Color(0xFFFBF2E2);
  static const ink = Color(0xFF1D2A2C);
  static const inkSoft = Color(0xFF4B4A40);
  static const paperCaption = Color(0xFF7A4A1C);
  static const night = Color(0xFF0B1517);

  /// Orange is always your own seat, teal is everyone else.
  static const mine = Color(0xFFFFB067);
  static const others = Color(0xFF86D3D0);

  /// Tell people apart in the chat. The name is always beside the colour.
  static const people = [Color(0xFF86D3D0), Color(0xFFFFB067), Color(0xFFC5E3A1), Color(0xFFF2C6B6)];

  final Color background, surface, selected, text, textSecondary, action, onAction, accentText;
  final Color icon, notice, onNotice, divider, border, error;

  /// Behind a person who has been picked.
  final Color chosenPaper;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => t < 0.5 || other == null ? this : other;
}

abstract final class AppText {
  static const display = TextStyle(
    fontFamily: 'Bricolage Grotesque', fontWeight: FontWeight.w700, fontSize: 40, height: 1.03, letterSpacing: -1.4);
  static final title = display.copyWith(fontSize: 26, height: 1.1, letterSpacing: -0.9);
  static final heading = display.copyWith(fontSize: 21, height: 1.15, letterSpacing: -0.7);
  static const body = TextStyle(fontSize: 17, height: 1.45);
  static const bodyStrong = TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w600);
  static const button = TextStyle(fontSize: 18, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -0.2);
  static const support = TextStyle(fontSize: 15, height: 1.4);
  static const supportStrong = TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w600);
  static const caption = TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w600);
}

abstract final class AppRadius {
  static const field = BorderRadius.all(Radius.circular(18));
  static const row = BorderRadius.all(Radius.circular(20));
  static const card = BorderRadius.all(Radius.circular(26));
  static const picture = BorderRadius.all(Radius.circular(28));
  static const round = BorderRadius.all(Radius.circular(29));
  static const sheet = Radius.circular(34);
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

ThemeData appTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final fieldBorder = OutlineInputBorder(
    borderRadius: AppRadius.field, borderSide: BorderSide(color: c.border, width: 1.5));
  return ThemeData(
    brightness: brightness,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: c.background,
    extensions: [c],
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.action,
      brightness: brightness,
      primary: c.action,
      onPrimary: c.onAction,
      surface: c.background,
      onSurface: c.text,
      error: c.error,
      outline: c.border,
    ),
    textTheme: TextTheme(bodyLarge: AppText.body, bodyMedium: AppText.body, labelLarge: AppText.bodyStrong)
        .apply(bodyColor: c.text, displayColor: c.text, fontFamily: 'Inter'),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: AppText.body.copyWith(color: c.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(borderSide: BorderSide(color: c.accentText, width: 2.5)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: AppRadius.sheet)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.notice,
      contentTextStyle: AppText.support.copyWith(color: c.onNotice, fontFamily: 'Inter'),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.row),
    ),
  );
}
