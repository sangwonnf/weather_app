import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'weather_scene.dart';

/// 정적 배경 위에 얹는 은은한 모션 레이어.
///
/// scene에 따라 비/눈/구름 파티클을 그립니다. 파티클은 initState에서
/// 시드 기반으로 1회 생성하고, 단일 [AnimationController]의 진행값으로만
/// 위치를 계산해 프레임마다 새 객체를 만들지 않습니다.
/// [IgnorePointer]로 터치를 가리지 않고, [RepaintBoundary]로 리페인트를 격리합니다.
class WeatherEffectOverlay extends StatefulWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;

  const WeatherEffectOverlay({
    super.key,
    required this.scene,
    required this.band,
  });

  @override
  State<WeatherEffectOverlay> createState() => _WeatherEffectOverlayState();
}

enum _Effect { rain, snow, clouds }

class _WeatherEffectOverlayState extends State<WeatherEffectOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _durationFor(widget.scene))
      ..repeat();
    _particles = _buildParticles(widget.scene);
  }

  @override
  void didUpdateWidget(covariant WeatherEffectOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldEffect = _effectFor(oldWidget.scene);
    final newEffect = _effectFor(widget.scene);
    if (oldEffect != newEffect || oldWidget.scene != widget.scene) {
      _controller.duration = _durationFor(widget.scene);
      _particles = _buildParticles(widget.scene);
      _controller
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Duration _durationFor(WeatherScene scene) {
    switch (_effectFor(scene)) {
      case _Effect.rain:
        return const Duration(milliseconds: 1500);
      case _Effect.snow:
        return const Duration(milliseconds: 9000);
      case _Effect.clouds:
        return const Duration(milliseconds: 40000);
    }
  }

  _Effect _effectFor(WeatherScene scene) {
    switch (scene) {
      case WeatherScene.rain:
        return _Effect.rain;
      case WeatherScene.snow:
        return _Effect.snow;
      case WeatherScene.clear:
      case WeatherScene.partlyCloudy:
      case WeatherScene.cloudy:
        return _Effect.clouds;
    }
  }

  int _countFor(WeatherScene scene) {
    switch (scene) {
      case WeatherScene.rain:
        return 90;
      case WeatherScene.snow:
        return 70;
      case WeatherScene.clear:
        return 2;
      case WeatherScene.partlyCloudy:
        return 4;
      case WeatherScene.cloudy:
        return 6;
    }
  }

  List<_Particle> _buildParticles(WeatherScene scene) {
    final rnd = math.Random(7 + scene.index);
    final effect = _effectFor(scene);
    final count = _countFor(scene);
    return List.generate(count, (i) {
      switch (effect) {
        case _Effect.rain:
          return _Particle(
            x: rnd.nextDouble(),
            phase: rnd.nextDouble(),
            cycles: 2 + rnd.nextInt(2), // 2~3회 낙하/주기
            size: 10 + rnd.nextDouble() * 10, // 빗줄기 길이
            drift: 0,
          );
        case _Effect.snow:
          return _Particle(
            x: rnd.nextDouble(),
            phase: rnd.nextDouble(),
            cycles: 1 + rnd.nextInt(2),
            size: 1.4 + rnd.nextDouble() * 1.8, // 반지름
            drift: 0.02 + rnd.nextDouble() * 0.05, // 좌우 흔들림(폭, 0~1 비율)
          );
        case _Effect.clouds:
          return _Particle(
            x: rnd.nextDouble(),
            phase: rnd.nextDouble(),
            cycles: 1,
            size: 0.5 + rnd.nextDouble() * 0.7, // 구름 스케일
            drift: 0.05 + rnd.nextDouble() * 0.22, // 세로 위치(0~1 비율, 상단)
          );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final effect = _effectFor(widget.scene);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              size: Size.infinite,
              painter: _EffectPainter(
                effect: effect,
                particles: _particles,
                progress: _controller.value,
                color: _particleColor(effect, widget.band),
              ),
            );
          },
        ),
      ),
    );
  }

  Color _particleColor(_Effect effect, TimeOfDayBand band) {
    final isNight = band == TimeOfDayBand.night;
    switch (effect) {
      case _Effect.rain:
        return isNight
            ? const Color(0xFFC2CEE0).withValues(alpha: 0.55)
            : const Color(0xFF9FB2CC).withValues(alpha: 0.50);
      case _Effect.snow:
        return Colors.white.withValues(alpha: isNight ? 0.90 : 0.85);
      case _Effect.clouds:
        return Colors.white.withValues(alpha: isNight ? 0.14 : 0.26);
    }
  }
}

/// 정규화 좌표(0~1) 기반 파티클. 의미는 effect별로 다름.
class _Particle {
  final double x; // 가로 위치 0~1
  final double phase; // 시작 위상 0~1
  final int cycles; // 한 주기당 반복(낙하/드리프트) 횟수 — 정수라 이음매 없음
  final double size; // 빗줄기 길이 / 눈 반지름 / 구름 스케일
  final double drift; // 눈: 흔들림 폭 / 구름: 세로 위치

  const _Particle({
    required this.x,
    required this.phase,
    required this.cycles,
    required this.size,
    required this.drift,
  });
}

class _EffectPainter extends CustomPainter {
  final _Effect effect;
  final List<_Particle> particles;
  final double progress;
  final Color color;

  _EffectPainter({
    required this.effect,
    required this.particles,
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (effect) {
      case _Effect.rain:
        _paintRain(canvas, size);
      case _Effect.snow:
        _paintSnow(canvas, size);
      case _Effect.clouds:
        _paintClouds(canvas, size);
    }
  }

  void _paintRain(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (final p in particles) {
      final len = p.size;
      final t = (p.phase + progress * p.cycles) % 1.0;
      final y = t * (size.height + len) - len;
      final x = p.x * size.width;
      canvas.drawLine(Offset(x, y), Offset(x - 2.5, y + len), paint);
    }
  }

  void _paintSnow(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final p in particles) {
      final t = (p.phase + progress * p.cycles) % 1.0;
      final y = t * (size.height + 12);
      final wobble =
          math.sin((t * p.cycles + p.phase) * math.pi * 2) * p.drift * size.width;
      final x = p.x * size.width + wobble;
      canvas.drawCircle(Offset(x, y), p.size, paint);
    }
  }

  void _paintClouds(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    for (final p in particles) {
      // cycles 정수 + 화면 밖 마진 → 루프 이음매가 화면 밖에서 발생해 보이지 않음
      final f = (p.x + progress * p.cycles) % 1.0;
      final cx = f * (size.width + 240) - 120;
      final cy = p.drift * size.height;
      final w = 120 * p.size;
      final h = 34 * p.size;
      // 몇 개의 둥근 덩어리로 구름 한 점을 구성
      _blob(canvas, paint, cx, cy, w * 0.55, h);
      _blob(canvas, paint, cx + w * 0.28, cy + h * 0.18, w * 0.45, h * 0.85);
      _blob(canvas, paint, cx - w * 0.26, cy + h * 0.22, w * 0.4, h * 0.8);
    }
  }

  void _blob(Canvas canvas, Paint paint, double cx, double cy, double w, double h) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
        Radius.circular(h),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _EffectPainter old) =>
      old.progress != progress ||
      old.effect != effect ||
      old.color != color ||
      !identical(old.particles, particles);
}
