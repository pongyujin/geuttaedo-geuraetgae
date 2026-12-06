import 'package:flutter/material.dart';

/// 디자인 토큰 — Shifty 커뮤니티 키트 참고 (CLAUDE.md "디자인 시스템", design/prototype/DesignSystem.dc.html)
///
/// 새 화면은 위쪽의 새 이름(primary, dark, textSecondary …)을 쓴다.
/// 아래쪽의 옛 이름(sage, cream, muted …)은 아직 안 옮긴 화면이 깨지지 않도록
/// 새 값에 연결해 둔 것이고, 화면을 옮기면서 하나씩 지운다.
abstract final class AppColors {
  // 주요색 주황 — 주요 버튼, 선택 칩, 달력 선택, 스위치, 강조 링크
  static const primary = Color(0xFFFD6B22);
  static const primaryPressed = Color(0xFFE85A14);
  static const primary400 = Color(0xFFFD894E);
  static const primary300 = Color(0xFFFEA67A);
  static const primary200 = Color(0xFFFEC4A7);
  static const primary100 = Color(0xFFFFE1D3);
  static const primary50 = Color(0xFFFFF1E9);

  // 어두운색 — 상단 영역, 하단바, 글자 기본색
  static const dark = Color(0xFF1B1D21);

  // 글자
  static const textPrimary = dark;
  static const textSecondary = Color(0xFF76777A);

  // 면과 선
  static const white = Colors.white;
  static const fill = Color(0xFFF4F4F4); // 회색 칸 (고르기 바, 칩 바탕)
  static const fillSoft = Color(0xFFF7F7F8); // 더 옅은 회색 칸
  static const line = Color(0xFFE8E8E9); // 테두리
  static const disabled = Color(0xFFD9D9D9);
  static const hint = Color(0xFF8A8C91); // 입력칸 예시 글씨

  // 상태 — 초록은 성공 표시에만
  static const success = Color(0xFF4EBF67);
  static const error = Color(0xFFFF3D00); // 실패·삭제
  static const warning = Color(0xFFFF6629); // 주의

  // ── 옛 이름 (새 값으로 연결) ──
  static const cream = fillSoft; // 화면 배경
  static const surface = white;
  static const surfaceSoft = fill;
  static const border = line;
  static const sage = primary; // 주요 버튼
  static const sagePressed = primaryPressed;
  static const accent = primary; // 수정 링크·선택 글자
  static const primaryPale = primary50; // 선택 배경
  static const butter = primary50;
  static const butterPale = fillSoft;
  static const paw = primary300; // 장식 아이콘 (글자색 금지)
  static const ink = textPrimary;
  static const body = textPrimary;
  static const muted = textSecondary;
  static const peach = primary50;
  static const yellow = primary100;
  static const pink = Color(0xFFFFEDED);
  static const mint = Color(0xFFE9F7EC);
  static const blue = Color(0xFFEAF2FF);
  static const gray = fill;
  static const danger = error;
}

/// 기록 종류 5개 — 아이콘 색 + 연한 바탕
enum RecordKind {
  health('건강 이상', Color(0xFFFF4D4D), Color(0xFFFFEDED)),
  hospital('병원·약', Color(0xFF3E8CFF), Color(0xFFEAF2FF)),
  food('먹는 것', Color(0xFFBA58FE), Color(0xFFF6EAFF)),
  daily('일상', Color(0xFF4EBF67), Color(0xFFE9F7EC)),
  memo('메모', Color(0xFF9A9DA3), Color(0xFFF4F4F4));

  const RecordKind(this.label, this.color, this.tint);
  final String label;
  final Color color; // 아이콘
  final Color tint; // 연한 바탕
}

abstract final class AppRadius {
  static const xs = 4.0;
  static const sm = 10.0;
  static const input = 12.0; // 입력칸
  static const md = 14.0; // 주요 버튼, 작은 카드
  static const card = 16.0;
  static const lg = 18.0; // 큰 카드
  static const button = 14.0;
  static const sheet = 32.0; // 어두운 상단 위 흰 시트의 위 모서리
  static const full = 999.0; // 알약 칩
}

abstract final class AppShadow {
  static const card = [
    BoxShadow(color: Color(0x0F1B1D21), blurRadius: 10, offset: Offset(0, 4)),
  ];
  static const raised = [
    BoxShadow(color: Color(0x1A1B1D21), blurRadius: 8, offset: Offset(0, 2)),
  ];
  static const bar = [
    BoxShadow(color: Color(0x1F1B1D21), blurRadius: 24, offset: Offset(0, -8)),
  ];
  static const button = [
    BoxShadow(color: Color(0x2E000000), blurRadius: 12, offset: Offset(0, 4)),
  ];
}

abstract final class AppMotion {
  static const press = Duration(milliseconds: 150);
  static const page = Duration(milliseconds: 240);
  static const sheet = Duration(milliseconds: 300);
  static const curve = Curves.easeOutCubic;

  /// 시스템 '동작 줄이기'를 켜면 애니메이션을 끈다.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) == true ? Duration.zero : d;
}

/// 글자 크기 표. 제목은 Bold, 본문은 Regular.
/// 영문·숫자는 DM Sans, 한글은 DM Sans에 없으므로 Noto Sans KR로 넘어간다.
abstract final class AppType {
  static const family = 'DM Sans';
  static const fallback = ['Noto Sans KR'];

  static TextStyle _s(double size, double lineHeight, FontWeight weight) =>
      TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
        color: AppColors.textPrimary,
        letterSpacing: size >= 22 ? -0.5 : 0,
      );

  static final h1 = _s(32, 42, FontWeight.w700);
  static final h2 = _s(26, 34, FontWeight.w700);
  static final h3 = _s(22, 30, FontWeight.w700);
  static final h4 = _s(18, 26, FontWeight.w700);
  static final h5 = _s(16, 24, FontWeight.w700);
  static final h6 = _s(14, 22, FontWeight.w700);
  static final body1 = _s(18, 28, FontWeight.w400);
  static final body2 = _s(15, 24, FontWeight.w400);
  static final body3 = _s(13, 20, FontWeight.w400);
}

abstract final class AppTheme {
  static OutlineInputBorder _input(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: color, width: width),
      );

  static final _textTheme = TextTheme(
    displayLarge: AppType.h1,
    displayMedium: AppType.h2,
    displaySmall: AppType.h3,
    headlineLarge: AppType.h2,
    headlineMedium: AppType.h3,
    headlineSmall: AppType.h4,
    titleLarge: AppType.h4,
    titleMedium: AppType.h5,
    titleSmall: AppType.h6,
    // 입력칸 글자가 이 크기를 쓴다 (프로토타입 15px)
    bodyLarge: AppType.body2,
    bodyMedium: AppType.body2,
    bodySmall: AppType.body3,
    labelLarge: AppType.h5,
    labelMedium: AppType.h6,
    labelSmall: AppType.body3,
  );

  // 로컬 폰트를 사용하므로 실행 중 폰트 다운로드가 발생하지 않습니다.
  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: AppType.family,
    fontFamilyFallback: AppType.fallback,
    textTheme: _textTheme,
    scaffoldBackgroundColor: AppColors.white,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.white,
      secondary: AppColors.dark,
      onSecondary: AppColors.white,
      error: AppColors.error,
      surface: AppColors.white,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.line,
      outlineVariant: AppColors.line,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.dark,
      foregroundColor: AppColors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: AppType.h5.copyWith(color: AppColors.white),
    ),
    // 이름표가 테두리 위에 걸친 입력칸, 입력 중 주황 테두리
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.white,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: AppType.body2.copyWith(color: AppColors.hint),
      // 테두리에 걸친 이름표는 0.75배로 줄어 보이므로 16 → 12px
      labelStyle: AppType.h5.copyWith(
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => AppType.h5.copyWith(
          fontWeight: FontWeight.w500,
          color: states.contains(WidgetState.focused)
              ? AppColors.primary
              : AppColors.textSecondary,
        ),
      ),
      border: _input(AppColors.line),
      enabledBorder: _input(AppColors.line),
      focusedBorder: _input(AppColors.primary, 1.5),
      errorBorder: _input(AppColors.error),
      focusedErrorBorder: _input(AppColors.error, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.disabled,
        disabledForegroundColor: AppColors.white,
        minimumSize: const Size.fromHeight(54),
        textStyle: AppType.h5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.disabled,
        elevation: 0,
        minimumSize: const Size.fromHeight(54),
        textStyle: AppType.h5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        side: const BorderSide(color: AppColors.line),
        minimumSize: const Size.fromHeight(54),
        textStyle: AppType.h5,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: AppType.h6,
        minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    // 선택 칩: 주황 바탕 + 흰 글씨, 기본: 회색 칸
    chipTheme: ChipThemeData(
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.fill,
      checkmarkColor: AppColors.white,
      showCheckmark: false,
      labelStyle: WidgetStateTextStyle.resolveWith(
        (states) => AppType.h6.copyWith(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppColors.white
              : AppColors.textPrimary,
        ),
      ),
      side: BorderSide.none,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(AppColors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primary
            : AppColors.disabled,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primary
            : Colors.transparent,
      ),
      side: const BorderSide(color: AppColors.disabled, width: 1.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.white,
      headerBackgroundColor: AppColors.dark,
      headerForegroundColor: AppColors.white,
      todayForegroundColor: const WidgetStatePropertyAll(AppColors.primary),
      todayBorder: const BorderSide(color: AppColors.primary),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : null,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.white,
      showDragHandle: true,
      dragHandleColor: AppColors.disabled,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      titleTextStyle: AppType.h4,
      contentTextStyle: AppType.body2,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.dark,
      contentTextStyle: AppType.body2.copyWith(color: AppColors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
      linearTrackColor: AppColors.primary50,
      circularTrackColor: AppColors.primary50,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
  );

  /// 기존 화면의 작은 글자를 한 단계씩 키운다 (새 화면은 AppType을 쓴다).
  /// 9→11, 10→11.5, 11→12, 12→13, 13→14, 14→15, 15 이상은 그대로.
  static double readable(double size) {
    if (size < 11) return size + 1.5 + (size < 10 ? 0.5 : 0);
    if (size < 15) return size + 1;
    return size;
  }

  /// 옛 화면용. 새 화면은 AppType.h1~body3 를 쓴다.
  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.ink,
    double height = 1.45,
  }) => TextStyle(
    fontFamily: AppType.family,
    fontFamilyFallback: AppType.fallback,
    fontSize: readable(size),
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: size >= 22 ? -0.5 : 0,
  );
}
