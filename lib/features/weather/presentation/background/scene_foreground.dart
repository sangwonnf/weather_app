import 'package:flutter/material.dart';

import 'weather_scene.dart';

/// 시간대에 맞춰 콘텐츠(텍스트·아이콘·글래스 카드)가 배경 위에서
/// 읽히도록 전경 색 묶음을 제공합니다.
///
/// - 낮/저녁: 밝은 하늘 → 어두운 글자(기존 토스 그레이 계열)
/// - 밤: 어두운 하늘 → 밝은 글자
@immutable
class SceneForeground {
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// 위치 아이콘 등 중립 아이콘 기본색.
  final Color iconColor;

  /// 글래스 카드 채움색(반투명).
  final Color glassTint;

  /// 글래스 카드 헤어라인 보더.
  final Color glassBorder;

  /// 상단 원형 아이콘 버튼 배경.
  final Color circleButtonTint;

  /// 밤 등 어두운 배경 여부 — 히어로 텍스트 그림자 보강에 사용.
  final bool isDark;

  const SceneForeground({
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.iconColor,
    required this.glassTint,
    required this.glassBorder,
    required this.circleButtonTint,
    required this.isDark,
  });

  /// 하늘(그라데이션) 위에 직접 놓이는 히어로 텍스트의 가독성 보강 그림자.
  List<Shadow> get heroShadows => [
        Shadow(
          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
          blurRadius: 10,
          offset: const Offset(0, 1),
        ),
      ];

  static SceneForeground of(TimeOfDayBand band) {
    switch (band) {
      case TimeOfDayBand.day:
      case TimeOfDayBand.sunset:
        // 밝은 하늘 → 어두운 글자 (토스 그레이)
        return SceneForeground(
          textPrimary: const Color(0xFF191F28),
          textSecondary: const Color(0xFF4E5968),
          textTertiary: const Color(0xFF6B7684),
          iconColor: const Color(0xFF191F28),
          glassTint: Colors.white.withValues(alpha: 0.55),
          glassBorder: Colors.white.withValues(alpha: 0.60),
          circleButtonTint: Colors.white.withValues(alpha: 0.60),
          isDark: false,
        );
      case TimeOfDayBand.night:
        // 어두운 하늘 → 밝은 글자
        return SceneForeground(
          textPrimary: Colors.white,
          textSecondary: const Color(0xFFE5E8EB),
          textTertiary: const Color(0xFFB0B8C1),
          iconColor: Colors.white,
          glassTint: const Color(0xFF191F28).withValues(alpha: 0.38),
          glassBorder: Colors.white.withValues(alpha: 0.16),
          circleButtonTint: Colors.white.withValues(alpha: 0.18),
          isDark: true,
        );
    }
  }
}
