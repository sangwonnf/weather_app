import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../application/providers/weather_providers.dart';

/// 배경 위에 떠 있는 반투명 글래스 카드.
///
/// 뒤의 배경(하늘·실루엣·파티클)을 블러 처리해 프로스티드 글래스 느낌을 줍니다.
/// 채움색/보더는 시간대·장면에 맞춘 [SceneForeground]에서 받아 가독성을 유지합니다.
/// 접근성 모션 축소(`disableAnimations`) 또는 절전 모드(`powerSaveGlassProvider`) 시
/// BackdropFilter를 생략하고 틴트 알파를 보강(`+0.22`)합니다.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double blurSigma;
  final Color tint;
  final Color borderColor;
  final bool? powerSave;

  const GlassCard({
    super.key,
    required this.child,
    required this.tint,
    required this.borderColor,
    this.padding = const EdgeInsets.all(AppSizes.paddingM),
    this.radius = AppSizes.radiusXL,
    this.blurSigma = 16,
    this.powerSave,
  });

  @override
  Widget build(BuildContext context) {
    if (powerSave != null) {
      return _buildGlass(context, powerSave!);
    }

    final hasProviderScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() != null ||
        context.findAncestorWidgetOfExactType<ProviderScope>() != null;
    if (!hasProviderScope) {
      return _buildGlass(context, false);
    }

    return Consumer(
      builder: (context, ref, _) {
        final powerSaveEnabled = ref.watch(powerSaveGlassProvider);
        return _buildGlass(context, powerSaveEnabled);
      },
    );
  }

  Widget _buildGlass(BuildContext context, bool powerSaveEnabled) {
    final borderRadius = BorderRadius.circular(radius);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final skipBlur = disableAnimations || powerSaveEnabled || blurSigma <= 0;
    final effectiveTint = skipBlur
        ? tint.withValues(alpha: (tint.a + 0.18).clamp(0.0, 0.92))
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
        child: skipBlur
            ? surface
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: surface,
              ),
      ),
    );
  }
}
