import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// 토스 디자인 시스템 타이포그래피
///
/// - 글꼴: Pretendard
/// - 제목: Bold(700) + 음수 자간으로 또렷하게
/// - 본문: 15~17px, 넉넉한 행간
/// - 숫자/금액: 굵고 큼직하게
class AppTextStyles {
  AppTextStyles._();

  /// 앱 전체 기본 글꼴
  static const String fontFamily = 'Pretendard';

  static const TextStyle _base = TextStyle(
    fontFamily: fontFamily,
    color: AppColors.textPrimary,
    leadingDistribution: TextLeadingDistribution.even,
  );

  // ───────────────────────── Display ─────────────────────────
  static final TextStyle displayLarge = _base.copyWith(
    fontSize: 40.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.0,
    height: 1.2,
  );

  static final TextStyle displayMedium = _base.copyWith(
    fontSize: 32.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    height: 1.25,
  );

  static final TextStyle displaySmall = _base.copyWith(
    fontSize: 28.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.3,
  );

  // ───────────────────────── Headline ─────────────────────────
  static final TextStyle headlineLarge = _base.copyWith(
    fontSize: 26.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.35,
  );

  static final TextStyle headlineMedium = _base.copyWith(
    fontSize: 22.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.4,
  );

  static final TextStyle headlineSmall = _base.copyWith(
    fontSize: 20.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.4,
  );

  // ───────────────────────── Title ─────────────────────────
  static final TextStyle titleLarge = _base.copyWith(
    fontSize: 19.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.4,
  );

  static final TextStyle titleMedium = _base.copyWith(
    fontSize: 17.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.45,
  );

  static final TextStyle titleSmall = _base.copyWith(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.45,
  );

  // ───────────────────────── Body ─────────────────────────
  static final TextStyle bodyLarge = _base.copyWith(
    fontSize: 17.0,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.3,
    height: 1.5,
  );

  static final TextStyle bodyMedium = _base.copyWith(
    fontSize: 15.0,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.2,
    height: 1.5,
    color: AppColors.textSecondary,
  );

  static final TextStyle bodySmall = _base.copyWith(
    fontSize: 13.0,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    height: 1.45,
    color: AppColors.textTertiary,
  );

  // ───────────────────────── Label ─────────────────────────
  static final TextStyle labelLarge = _base.copyWith(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.4,
  );

  static final TextStyle labelMedium = _base.copyWith(
    fontSize: 13.0,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
    height: 1.4,
    color: AppColors.textSecondary,
  );

  static final TextStyle labelSmall = _base.copyWith(
    fontSize: 12.0,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.0,
    height: 1.4,
    color: AppColors.textTertiary,
  );

  // ───────────────────────── Weather Specific ─────────────────────────
  /// 메인 온도 — 큼직하고 또렷하게
  static final TextStyle temperature = _base.copyWith(
    fontSize: 84.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -3.0,
    height: 1.0,
  );

  static final TextStyle temperatureSmall = _base.copyWith(
    fontSize: 24.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.1,
  );

  static final TextStyle weatherCondition = _base.copyWith(
    fontSize: 18.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.4,
    color: AppColors.textSecondary,
  );

  static final TextStyle weatherDetail = _base.copyWith(
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.2,
    height: 1.4,
    color: AppColors.textSecondary,
  );

  static final TextStyle location = _base.copyWith(
    fontSize: 18.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.4,
  );

  // ───────────────────────── Misc ─────────────────────────
  static final TextStyle error = _base.copyWith(
    fontSize: 14.0,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.2,
    height: 1.4,
    color: AppColors.error,
  );

  static final TextStyle button = _base.copyWith(
    fontSize: 17.0,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.4,
    color: AppColors.onPrimary,
  );

  static final TextStyle caption = _base.copyWith(
    fontSize: 13.0,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    height: 1.4,
    color: AppColors.textTertiary,
  );

  static final TextStyle overline = _base.copyWith(
    fontSize: 11.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
    height: 1.4,
    color: AppColors.textTertiary,
  );
}
