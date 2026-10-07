import 'package:flutter/material.dart';

/// 첨부된 디자인 이미지에서 확인한 공통 색상입니다.
/// Figma 원본 스타일 수치가 아니라 이미지 기준으로 복원한 값입니다.
abstract final class AppColors {
  static const cream = Color(0xFFFAF8F2);
  static const sage = Color(0xFF527865);
  static const ink = Color(0xFF24352F);
  static const muted = Color(0xFF77867E);
  static const border = Color(0xFFE7E5DE);
  static const pink = Color(0xFFFBE8E5);
  static const yellow = Color(0xFFFFF2C6);
  static const blue = Color(0xFFE6F0F5);
  static const mint = Color(0xFFE6F0EA);
}

abstract final class AppTheme {
  // 로컬 폰트를 사용하므로 실행 중 폰트 다운로드가 발생하지 않습니다.
  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Noto Sans KR',
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: text(12, color: AppColors.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: AppColors.sage,
      backgroundColor: Colors.white,
      labelStyle: WidgetStateTextStyle.resolveWith(
        (states) => text(
          11,
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.muted,
        ),
      ),
      side: const BorderSide(color: AppColors.border),
      shape: const StadiumBorder(),
    ),

    scaffoldBackgroundColor: AppColors.cream,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.sage),
  );

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.ink,
  }) => TextStyle(
    fontFamily: 'Noto Sans KR',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.4,
  );
}
