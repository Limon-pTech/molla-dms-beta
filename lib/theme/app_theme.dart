//app_theme.dart
import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  static const bool useCustomFont = true;
  static const String exoFontFamily = 'Exo2';

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: useCustomFont ? exoFontFamily : null,
      brightness: Brightness.light,
      colorScheme: ColorScheme.light(
        surface: AppColors.white,
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        tertiary: const Color(0xFF8B5CF6),
        onSurface: AppColors.text,
        onPrimary: AppColors.white,
        outline: const Color(0xFFE5E7EB),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        elevation: 0,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: AppColors.white,
        ).copyWith(fontFamily: useCustomFont ? exoFontFamily : null),
        toolbarTextStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.white,
        ).copyWith(fontFamily: useCustomFont ? exoFontFamily : null),
      ),
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
          textStyle: TextStyle(
            fontFamily: useCustomFont ? exoFontFamily : null,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
      textTheme: TextTheme(
        displayLarge: const TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E293B),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        displayMedium: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E293B),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        titleLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF2F2F2F),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        titleMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF2F2F2F),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        titleSmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: const Color(0xFF2F2F2F),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        bodyLarge: const TextStyle(
          fontSize: 16,
          color: Color(0xFF475569),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        bodyMedium: const TextStyle(
          fontSize: 14,
          color: Color(0xFF64748B),
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
        bodySmall: TextStyle(
          color: AppColors.text,
          fontFamily: useCustomFont ? exoFontFamily : null,
        ),
      ),
      scaffoldBackgroundColor: AppColors.white,
    );
  }
}
