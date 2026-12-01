import 'package:flutter/material.dart';

/// 토스 디자인 시스템(TDS) 컬러 팔레트
///
/// 토스의 화이트 기반 미니멀 디자인을 그대로 반영합니다.
/// - 포인트 컬러: 토스 블루(#3182F6)
/// - 본문/배경: 토스 그레이스케일
/// - 상태 표현: 시맨틱 컬러(레드/그린/옐로)
class AppColors {
  AppColors._();

  // ───────────────────────── Toss Blue (Primary) ─────────────────────────
  /// 토스 시그니처 블루 — 주요 액션/포인트
  static const Color primary = Color(0xFF3182F6);

  /// 눌렸을 때(pressed) 진한 블루
  static const Color primaryDark = Color(0xFF1B64DA);

  /// 연한 블루 배경(선택/하이라이트 영역)
  static const Color primaryLight = Color(0xFFE8F3FF);

  /// 블루 위에 올라가는 텍스트/아이콘
  static const Color onPrimary = Color(0xFFFFFFFF);

  // ───────────────────────── Secondary / Accent ─────────────────────────
  /// 보조 포인트(따뜻한 톤) — 일출, 강조 등
  static const Color secondary = Color(0xFFFF9500);
  static const Color secondaryDark = Color(0xFFF57C00);
  static const Color secondaryLight = Color(0xFFFFF3E0);
  static const Color onSecondary = Color(0xFFFFFFFF);

  // ───────────────────────── Toss Greyscale ─────────────────────────
  static const Color white = Color(0xFFFFFFFF);
  static const Color grey50 = Color(0xFFF9FAFB);
  static const Color grey100 = Color(0xFFF2F4F6);
  static const Color grey200 = Color(0xFFE5E8EB);
  static const Color grey300 = Color(0xFFD1D6DB);
  static const Color grey400 = Color(0xFFB0B8C1);
  static const Color grey500 = Color(0xFF8B95A1);
  static const Color grey600 = Color(0xFF6B7684);
  static const Color grey700 = Color(0xFF4E5968);
  static const Color grey800 = Color(0xFF333D4B);
  static const Color grey900 = Color(0xFF191F28);
  static const Color black = Color(0xFF000000);

  // ───────────────────────── Background / Surface ─────────────────────────
  /// 페이지 기본 배경(화이트)
  static const Color background = Color(0xFFFFFFFF);

  /// 카드/시트 표면
  static const Color surface = Color(0xFFFFFFFF);

  /// 채워진 박스/그룹 영역 배경(연한 그레이)
  static const Color surfaceVariant = Color(0xFFF2F4F6);

  /// 더 연한 채움 배경
  static const Color surfaceSubtle = Color(0xFFF9FAFB);

  /// 구분선/테두리
  static const Color border = Color(0xFFE5E8EB);
  static const Color divider = Color(0xFFF2F4F6);

  // ───────────────────────── Text ─────────────────────────
  /// 주요 본문/제목 (가장 진함)
  static const Color textPrimary = Color(0xFF191F28);

  /// 보조 텍스트
  static const Color textSecondary = Color(0xFF4E5968);

  /// 흐린 텍스트(설명/캡션)
  static const Color textTertiary = Color(0xFF8B95A1);

  /// 비활성 텍스트
  static const Color textDisabled = Color(0xFFB0B8C1);

  // Material 호환 별칭(테마/위젯에서 참조)
  static const Color onBackground = textPrimary;
  static const Color onSurface = textPrimary;
  static const Color onSurfaceVariant = textSecondary;

  // ───────────────────────── Semantic ─────────────────────────
  /// 부정/삭제/경고(토스 레드)
  static const Color error = Color(0xFFF04452);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorLight = Color(0xFFFFEAEC);

  /// 긍정/성공(토스 그린)
  static const Color success = Color(0xFF1DBF73);
  static const Color successLight = Color(0xFFE7F9F0);

  /// 주의(옐로/오렌지)
  static const Color warning = Color(0xFFFFB020);
  static const Color warningLight = Color(0xFFFFF6E0);

  // ───────────────────────── Weather Accents ─────────────────────────
  static const Color sunny = Color(0xFFFFB020);
  static const Color cloudy = Color(0xFF8B95A1);
  static const Color rainy = Color(0xFF3182F6);
  static const Color snowy = Color(0xFF6BB6FF);

  // Air Quality Grades (좋음 / 보통 / 나쁨 / 매우나쁨 / 미수신) — 에어코리아 관례
  // 파랑/초록/주황/빨강 텍스트용, 라이트·다크 글래스 위 WCAG AA(4.5:1) 기준.
  static const Color airQualityGood = Color(0xFF005FA3);
  static const Color airQualityGoodOnDark = Color(0xFF67D5FF);
  static const Color airQualityModerate = Color(0xFF137333);
  static const Color airQualityModerateOnDark = Color(0xFF4ADE80);
  static const Color airQualityBad = Color(0xFFA8390A);
  static const Color airQualityBadOnDark = Color(0xFFFB923C);
  static const Color airQualityVeryBad = Color(0xFFB01818);
  static const Color airQualityVeryBadOnDark = Color(0xFFFF9A9A);
  static const Color airQualityUnavailable = Color(0xFF36506E);
  static const Color airQualityUnavailableOnDark = Color(0xFFB7C9DF);

  // 일출/일몰 포인트
  static const Color sunrise = Color(0xFFFF9500);
  static const Color sunset = Color(0xFF7C5CFC);

  // ───────────────────────── Smoked Glass & Blue Key Accents ─────────────────────────
  static const Color smokedBackground = Color(0xFF0D1117);
  static const Color smokedGlass = Color(0x94121822);
  static const Color smokedSurface = Color(0xFF161D27);
  static const Color smokedSurfaceElevated = Color(0xFF1E2734);
  static const Color smokedBorder = Color(0x2EFFFFFF);
  static const Color smokedTrack = Color(0x1EFFFFFF);
  static const Color smokedTextPrimary = Color(0xFFF4F7FB);
  static const Color smokedTextSecondary = Color(0xFFC0CAD6);
  static const Color smokedTextTertiary = Color(0xFF8B98A8);

  static const Color accentButter = Color(0xFF60A5FA);
  static const Color accentButterDeep = Color(0xFF3182F6);
  static const Color accentSage = Color(0xFF38BDF8);
  static const Color accentIvory = Color(0xFFDCE8F8);
  static const Color accentCoral = Color(0xFFF28B72);

  // ───────────────────────── Light Glass & Blue Key Accents ─────────────────────────
  static const Color lightGlassBackground = Color(0xFFF1F5FA);
  static const Color lightGlassSurface = Color(0xFFF9FBFE);
  static const Color lightGlassSurfaceElevated = Color(0xFFEAF0F7);
  static const Color lightGlassTint = Color(0x78FAFCFF);
  static const Color lightGlassBorder = Color(0xBDFFFFFF);
  static const Color lightGlassTileFill = Color(0x47FFFFFF);
  static const Color lightGlassTileBorder = Color(0x75FFFFFF);
  static const Color lightTrack = Color(0x16121822);
  static const Color lightTextPrimary = Color(0xFF131B26);
  static const Color lightTextSecondary = Color(0xFF334152);
  static const Color lightTextTertiary = Color(0xFF526275);

  static const Color lightAccentButter = Color(0xFF2563EB);
  static const Color lightAccentButterDeep = Color(0xFF1D4ED8);
  static const Color lightAccentSage = Color(0xFF0284C7);
  static const Color lightAccentCoral = Color(0xFFD04A2E);
  static const Color lightCapsuleMuted = Color(0xFFB8CEEB);
  static const Color lightCapsuleMutedBottom = Color(0xFF8FB2DF);

  // ───────────────────────── Gradients (legacy 호환) ─────────────────────────
  static const List<Color> skyGradient = [
    Color(0xFF3182F6),
    Color(0xFF6BB6FF),
  ];

  static const List<Color> sunsetGradient = [
    Color(0xFFFF9500),
    Color(0xFFFFB020),
  ];
}
