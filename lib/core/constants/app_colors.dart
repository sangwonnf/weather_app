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

  // Air Quality Grades (좋음 / 보통 / 나쁨 / 매우나쁨 / 미수신)
  static const Color airQualityGood = success;
  static const Color airQualityModerate = primary;
  static const Color airQualityBad = warning;
  static const Color airQualityVeryBad = error;
  static const Color airQualityUnavailable = grey500;

  // 일출/일몰 포인트
  static const Color sunrise = Color(0xFFFF9500);
  static const Color sunset = Color(0xFF7C5CFC);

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
