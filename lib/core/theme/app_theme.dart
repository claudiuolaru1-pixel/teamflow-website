import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();
  static const _primary    = Color(0xFF1B3A5C);
  static const _secondary  = Color(0xFFF5831F);
  static const _surface    = Color(0xFFFFFFFF);
  static const _background = Color(0xFFF4F6F8);
  static const _error      = Color(0xFFD32F2F);
  static const _success    = Color(0xFF388E3C);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: const ColorScheme.light(
      primary: _primary,
      secondary: _secondary,
      surface: _surface,
      error: _error,
    ),
    scaffoldBackgroundColor: _background,
    appBarTheme: const AppBarTheme(
      backgroundColor: _primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Inter', fontSize: 18,
        fontWeight: FontWeight.w600, color: Colors.white,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: _primary, foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _primary, side: const BorderSide(color: _primary),
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDDE2E8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDDE2E8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primary, width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0, color: _surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE8ECF0)),
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: _surface,
      selectedItemColor: _primary,
      unselectedItemColor: Color(0xFF9DAAB8),
      type: BottomNavigationBarType.fixed,
      elevation: 8,
    ),
    extensions: const [TeamFlowColors(success: _success, secondary: _secondary)],
  );

  static ThemeData get dark => ThemeData(
    useMaterial3: true, fontFamily: 'Inter',
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF4A90D9), secondary: _secondary,
      surface: Color(0xFF1E2530), error: Color(0xFFEF5350),
    ),
    scaffoldBackgroundColor: const Color(0xFF141920),
  );
}

@immutable
class TeamFlowColors extends ThemeExtension<TeamFlowColors> {
  const TeamFlowColors({required this.success, required this.secondary});
  final Color success;
  final Color secondary;
  @override TeamFlowColors copyWith({Color? success, Color? secondary}) =>
      TeamFlowColors(success: success ?? this.success, secondary: secondary ?? this.secondary);
  @override TeamFlowColors lerp(TeamFlowColors? other, double t) => this;
}
