import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color success;
  final Color successSoft;
  final Color danger;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color shadow;
  final Color chipBg;
  final Color chipText;
  final Color navBarBg;
  final Color inputFill;

  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.success,
    required this.successSoft,
    required this.danger,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.shadow,
    required this.chipBg,
    required this.chipText,
    required this.navBarBg,
    required this.inputFill,
  });

  static const AppColors light = AppColors(
    background: Color(0xFFF8F9FE),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF64748B),
    textHint: Color(0xFF94A3B8),
    primary: Color(0xFF4F46E5),
    primarySoft: Color(0xFFEEF2FF),
    onPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF16A34A),
    successSoft: Color(0xFFDCFCE7),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFFFEE2E2),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    shadow: Color(0x0D000000),
    chipBg: Color(0xFFEEF2FF),
    chipText: Color(0xFF4F46E5),
    navBarBg: Color(0xFFFFFFFF),
    inputFill: Color(0xFFF8FAFC),
  );

  static const AppColors dark = AppColors(
    background: Color(0xFF0F1220),
    surface: Color(0xFF1A1D2E),
    surfaceAlt: Color(0xFF232740),
    border: Color(0xFF2E3350),
    textPrimary: Color(0xFFF1F3FF),
    textSecondary: Color(0xFFA6ABC9),
    textHint: Color(0xFF7C82A6),
    primary: Color(0xFF8B84FF),
    primarySoft: Color(0x335F56E8),
    onPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF86EFAC),
    successSoft: Color(0x3322C55E),
    danger: Color(0xFFFCA5A5),
    dangerSoft: Color(0x33EF4444),
    warning: Color(0xFFFCD34D),
    warningSoft: Color(0x33F59E0B),
    shadow: Color(0x1F000000),
    chipBg: Color(0x335F56E8),
    chipText: Color(0xFFC7C3FF),
    navBarBg: Color(0xFF151829),
    inputFill: Color(0xFF1A1D2E),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textHint,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? success,
    Color? successSoft,
    Color? danger,
    Color? dangerSoft,
    Color? warning,
    Color? warningSoft,
    Color? shadow,
    Color? chipBg,
    Color? chipText,
    Color? navBarBg,
    Color? inputFill,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textHint: textHint ?? this.textHint,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      shadow: shadow ?? this.shadow,
      chipBg: chipBg ?? this.chipBg,
      chipText: chipText ?? this.chipText,
      navBarBg: navBarBg ?? this.navBarBg,
      inputFill: inputFill ?? this.inputFill,
    );
  }

  @override
  ThemeExtension<AppColors> lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t) ?? surfaceAlt,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textHint: Color.lerp(textHint, other.textHint, t) ?? textHint,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t) ?? primarySoft,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      success: Color.lerp(success, other.success, t) ?? success,
      successSoft: Color.lerp(successSoft, other.successSoft, t) ?? successSoft,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t) ?? dangerSoft,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t) ?? warningSoft,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      chipBg: Color.lerp(chipBg, other.chipBg, t) ?? chipBg,
      chipText: Color.lerp(chipText, other.chipText, t) ?? chipText,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t) ?? navBarBg,
      inputFill: Color.lerp(inputFill, other.inputFill, t) ?? inputFill,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ??
      (Theme.of(this).brightness == Brightness.dark ? AppColors.dark : AppColors.light);

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static ThemeData get light {
    const tokens = AppColors.light;
    final colorScheme = ColorScheme.light(
      primary: const Color(0xFF6C63FF),
      onPrimary: tokens.onPrimary,
      secondary: tokens.primary,
      onSecondary: tokens.onPrimary,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      error: tokens.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: tokens.background,
      colorScheme: colorScheme,
      extensions: const [tokens],
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: Color(0xFFFFFFFF),
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 18,
          fontWeight: FontWeight.bold,
          fontFamily: 'Roboto',
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFF64748B),
          fontSize: 14,
          fontFamily: 'Roboto',
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: tokens.surface,
        headerBackgroundColor: const Color(0xFF6C63FF),
        headerForegroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: tokens.surface,
        hourMinuteColor: tokens.surfaceAlt,
        hourMinuteTextColor: tokens.textPrimary,
        dialHandColor: const Color(0xFF6C63FF),
        dialBackgroundColor: tokens.surfaceAlt,
        dialTextColor: tokens.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2E8F0),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.inputFill,
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
        labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF6C63FF), width: 1.5),
        ),
      ),
    );
  }

  static ThemeData get dark {
    const tokens = AppColors.dark;
    final colorScheme = ColorScheme.dark(
      primary: tokens.primary,
      onPrimary: tokens.onPrimary,
      secondary: tokens.primary,
      onSecondary: tokens.onPrimary,
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      error: tokens.danger,
      onError: const Color(0xFF1A1D2E),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: tokens.background,
      colorScheme: colorScheme,
      extensions: const [tokens],
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Color(0xFF151829),
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF2E3350)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: const TextStyle(
          color: Color(0xFFF1F3FF),
          fontSize: 18,
          fontWeight: FontWeight.bold,
          fontFamily: 'Roboto',
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFA6ABC9),
          fontSize: 14,
          fontFamily: 'Roboto',
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF1A1D2E),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: tokens.surface,
        headerBackgroundColor: tokens.surfaceAlt,
        headerForegroundColor: tokens.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: tokens.surface,
        hourMinuteColor: tokens.surfaceAlt,
        hourMinuteTextColor: tokens.textPrimary,
        dialHandColor: tokens.primary,
        dialBackgroundColor: tokens.surfaceAlt,
        dialTextColor: tokens.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF2E3350),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.inputFill,
        hintStyle: const TextStyle(color: Color(0xFF7C82A6), fontSize: 14),
        labelStyle: const TextStyle(color: Color(0xFFA6ABC9), fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF2E3350)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF2E3350)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF8B84FF), width: 1.5),
        ),
      ),
    );
  }
}
