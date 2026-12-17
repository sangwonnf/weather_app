import 'dart:ui';

import 'package:flutter/material.dart';

import '../constants/app_sizes.dart';

/// 배경 위에 떠 있는 반투명 글래스 카드.
///
/// 뒤의 배경(하늘·실루엣·파티클)을 블러 처리해 프로스티드 글래스 느낌을 줍니다.
/// 채움색/보더는 시간대·장면에 맞춘 [SceneForeground]에서 받아 가독성을 유지합니다.
/// 접근성 모션 축소(`disableAnimations`) 시 BackdropFilter를 생략하고
/// 틴트 알파를 보강(`+0.28`)합니다.
class GlassCard extends StatelessWidget {
  /// 접근성 모션 축소(`disableAnimations`) 또는 블러 비활성화 시
  /// 블러 부재를 보완하기 위한 틴트 알파 보강 폭.
  static const double reducedMotionAlphaBoost = 0.28;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blurSigma;
  final Color tint;
  final Color borderColor;

  const GlassCard({
    super.key,
    required this.child,
    required this.tint,
    required this.borderColor,
    this.padding = const EdgeInsets.all(AppSizes.paddingM),
    this.radius = AppSizes.radiusXL,
    this.blurSigma = 16,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final skipBlur = disableAnimations || blurSigma <= 0;
    final effectiveTint = skipBlur
        ? tint.withValues(
            alpha: (tint.a + reducedMotionAlphaBoost).clamp(0.0, 0.92),
          )
        : tint;

    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: effectiveTint,
        borderRadius: borderRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: child,
    );

    final Widget glassContent;
    if (skipBlur) {
      glassContent = surface;
    } else {
      final blurFilter = ImageFilter.blur(
        sigmaX: blurSigma,
        sigmaY: blurSigma,
        tileMode: TileMode.clamp,
      );
      glassContent = BackdropGroup.of(context) != null
          ? BackdropFilter.grouped(
              filter: blurFilter,
              child: surface,
            )
          : BackdropFilter(
              filter: blurFilter,
              child: surface,
            );
    }

    final isLightSurface = tint.computeLuminance() > 0.5;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isLightSurface ? 0.06 : 0.18),
            blurRadius: isLightSurface ? 20 : 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: glassContent,
      ),
    );
  }
}
