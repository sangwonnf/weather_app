import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_sizes.dart';

/// 배경 위에 떠 있는 반투명 글래스 카드.
///
/// 뒤의 배경(하늘·실루엣·파티클)을 블러 처리해 프로스티드 글래스 느낌을 줍니다.
/// 채움색/보더는 시간대에 맞춘 [SceneForeground]에서 받아 가독성을 유지합니다.
class GlassCard extends StatelessWidget {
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
    this.radius = AppSizes.radiusL,
    this.blurSigma = 18,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: borderRadius,
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}
