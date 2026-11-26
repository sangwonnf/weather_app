import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../core/constants/app_sizes.dart';
import '../background/scene_foreground.dart';
import '../background/weather_effect_overlay.dart';
import '../background/weather_scene.dart';

/// Resolved roof interaction profile for [CardPrecipitationCap].
@immutable
class CardPrecipitationProfile {
  final double maxSnowHeight;
  final double snowBuildRate;
  final double splashRatePerSec;
  final double splashVelocityScale;
  final double wetSheenAlpha;

  const CardPrecipitationProfile({
    this.maxSnowHeight = 0.0,
    this.snowBuildRate = 0.0,
    this.splashRatePerSec = 0.0,
    this.splashVelocityScale = 0.0,
    this.wetSheenAlpha = 0.0,
  });

  bool get hasSnow => maxSnowHeight > 0.0;
  bool get hasRain => splashRatePerSec > 0.0;
  bool get isActive => hasSnow || hasRain;
}

/// Maps [PrecipitationKind] to equilibrium snow cap depth and rain splash dynamics.
///
/// Snow builds smoothly to [CardPrecipitationProfile.maxSnowHeight] and plateaus
/// instead of piling up indefinitely.
CardPrecipitationProfile resolveCardPrecipitationProfile(PrecipitationKind kind) {
  switch (kind) {
    case PrecipitationKind.none:
      return const CardPrecipitationProfile();
    case PrecipitationKind.drizzle:
      return const CardPrecipitationProfile(
        splashRatePerSec: 2.6,
        splashVelocityScale: 0.62,
        wetSheenAlpha: 0.24,
      );
    case PrecipitationKind.rain:
      return const CardPrecipitationProfile(
        splashRatePerSec: 6.2,
        splashVelocityScale: 0.88,
        wetSheenAlpha: 0.36,
      );
    case PrecipitationKind.rainHeavy:
      return const CardPrecipitationProfile(
        splashRatePerSec: 10.5,
        splashVelocityScale: 1.15,
        wetSheenAlpha: 0.46,
      );
    case PrecipitationKind.sleet:
      return const CardPrecipitationProfile(
        maxSnowHeight: 4.8,
        snowBuildRate: 0.20,
        splashRatePerSec: 3.8,
        splashVelocityScale: 0.72,
        wetSheenAlpha: 0.30,
      );
    case PrecipitationKind.snowLight:
      return const CardPrecipitationProfile(
        maxSnowHeight: 4.6,
        snowBuildRate: 0.16,
      );
    case PrecipitationKind.snow:
      return const CardPrecipitationProfile(
        maxSnowHeight: 7.4,
        snowBuildRate: 0.22,
      );
    case PrecipitationKind.snowHeavy:
      return const CardPrecipitationProfile(
        maxSnowHeight: 10.0,
        snowBuildRate: 0.28,
      );
  }
}

/// Wraps a rounded glass card with physical precipitation interactions on its top edge:
/// - Snow (`snowLight`, `snow`, `snowHeavy`, `sleet`): organic snowdrift cap that settles
///   smoothly to a capped equilibrium height with gently landing micro-flakes.
/// - Rain (`drizzle`, `rain`, `rainHeavy`, `sleet`): incoming raindrop strikes, surface
///   impact ripples, parabolic splash micro-droplets, and a subtle wet rim sheen.
class CardPrecipitationCap extends StatefulWidget {
  final Widget child;
  final PrecipitationKind precipitationKind;
  final SceneForeground fg;
  final double? windSpeed;
  final double radius;
  final bool powerSave;

  const CardPrecipitationCap({
    super.key,
    required this.child,
    required this.precipitationKind,
    required this.fg,
    this.windSpeed,
    this.radius = AppSizes.radiusXL,
    this.powerSave = false,
  });

  @override
  State<CardPrecipitationCap> createState() => _CardPrecipitationCapState();
}

class _RainSplashEvent {
  bool active = false;
  double xNorm = 0.5;
  double age = 0.0;
  double impactTime = 0.065;
  double life = 0.42;
  double scale = 1.0;
  double vx1 = -24.0;
  double vy1 = -52.0;
  double vx2 = 22.0;
  double vy2 = -46.0;
  double vx3 = 4.0;
  double vy3 = -60.0;
  bool hasThirdDrop = false;
}

class _LandingFlake {
  double xNorm;
  double yNorm; // 0 (top of approach band) -> 1 (lands on snow crest)
  double speed;
  double radius;
  double driftPhase;
  double settleFlash = 0.0; // brief 0..1 puff on landing

  _LandingFlake({
    required this.xNorm,
    required this.yNorm,
    required this.speed,
    required this.radius,
    required this.driftPhase,
  });
}

class _CardPrecipitationCapState extends State<CardPrecipitationCap>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const int _maxSplashPool = 14;
  static const int _maxFlakePool = 10;
  static const int _bumpBins = 16;

  final math.Random _rnd = math.Random(41);
  late final List<_RainSplashEvent> _splashes;
  late final List<_LandingFlake> _flakes;
  final List<double> _localSnowBumps = List<double>.filled(_bumpBins, 0.0);

  late final Ticker _ticker;
  final ValueNotifier<int> _repaintNotifier = ValueNotifier<int>(0);
  int _frame = 0;

  Duration _lastElapsed = Duration.zero;
  double _snowLevel = 0.0; // normalized [0.0, 1.0] capped at equilibrium
  double _rainWetness = 0.0; // normalized [0.0, 1.0]
  double _cachedSnowHeight = 7.4;
  double _cachedWetSheenAlpha = 0.36;
  double _spawnAccumulator = 0.0;
  double _shimmerPhase = 0.0;

  bool _isAppActive = true;
  bool _isTickerModeEnabled = true;
  bool _disableAnimations = false;

  bool get _isAnimationPaused => _disableAnimations || widget.powerSave;

  CardPrecipitationProfile get _profile =>
      resolveCardPrecipitationProfile(widget.precipitationKind);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _splashes = List<_RainSplashEvent>.generate(
      _maxSplashPool,
      (_) => _RainSplashEvent(),
      growable: false,
    );
    _flakes = List<_LandingFlake>.generate(
      _maxFlakePool,
      (i) => _LandingFlake(
        xNorm: 0.08 + _rnd.nextDouble() * 0.84,
        yNorm: i / _maxFlakePool,
        speed: 0.42 + _rnd.nextDouble() * 0.32,
        radius: 1.2 + _rnd.nextDouble() * 1.4,
        driftPhase: _rnd.nextDouble() * math.pi * 2,
      ),
      growable: false,
    );
    _syncImmediateState(initial: true);
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isTickerModeEnabled = TickerMode.valuesOf(context).enabled;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_isAnimationPaused) {
      _syncImmediateState(initial: false);
    }
    _updateTickerRunning();
  }

  @override
  void didUpdateWidget(covariant CardPrecipitationCap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.precipitationKind != widget.precipitationKind ||
        oldWidget.powerSave != widget.powerSave) {
      final profile = _profile;
      if (profile.hasSnow) {
        _cachedSnowHeight = profile.maxSnowHeight;
      }
      if (profile.hasRain) {
        _cachedWetSheenAlpha = profile.wetSheenAlpha;
      }
      if (_isAnimationPaused) {
        _syncImmediateState(initial: false);
      } else if (oldWidget.precipitationKind != widget.precipitationKind) {
        if (profile.hasSnow && _snowLevel < 0.25) {
          _snowLevel = 0.30;
        }
        if (profile.hasRain && _rainWetness < 0.35) {
          _rainWetness = 0.45;
        }
      }
      _updateTickerRunning();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    _updateTickerRunning();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _repaintNotifier.dispose();
    super.dispose();
  }

  void _syncImmediateState({required bool initial}) {
    final profile = _profile;
    if (profile.hasSnow) {
      _cachedSnowHeight = profile.maxSnowHeight;
    }
    if (profile.hasRain) {
      _cachedWetSheenAlpha = profile.wetSheenAlpha;
    }
    if (_isAnimationPaused) {
      _snowLevel = profile.hasSnow ? 0.88 : 0.0;
      _rainWetness = profile.hasRain ? 0.85 : 0.0;
      for (final s in _splashes) {
        s.active = false;
      }
      return;
    }
    if (initial) {
      _snowLevel = profile.hasSnow ? 0.45 : 0.0;
      _rainWetness = profile.hasRain ? 0.55 : 0.0;
    }
  }

  bool get _hasVisualActivity {
    if (_profile.isActive) return true;
    if (_snowLevel > 0.01 || _rainWetness > 0.01) return true;
    for (final s in _splashes) {
      if (s.active) return true;
    }
    return false;
  }

  void _updateTickerRunning() {
    final shouldRun =
        _isAppActive && _isTickerModeEnabled && !_isAnimationPaused && _hasVisualActivity;
    if (shouldRun && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    final dtRaw = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    final dt = dtRaw.clamp(0.0, 0.05);

    final profile = _profile;
    _shimmerPhase = (_shimmerPhase + dt * 0.9) % (math.pi * 2);

    // 1. Snow accumulation smoothly approaches equilibrium (1.0) and never grows endlessly.
    if (profile.hasSnow) {
      _snowLevel += (1.0 - _snowLevel) * (dt * profile.snowBuildRate).clamp(0.0, 1.0);
      _snowLevel = _snowLevel.clamp(0.0, 1.0);

      for (final flake in _flakes) {
        if (flake.settleFlash > 0.0) {
          flake.settleFlash = math.max(0.0, flake.settleFlash - dt * 2.4);
        }
        flake.yNorm += flake.speed * dt;
        if (flake.yNorm >= 1.0) {
          // Deposit subtle localized swell that quickly relaxes back to equilibrium.
          final bin = ((flake.xNorm * _bumpBins).floor()).clamp(0, _bumpBins - 1);
          _localSnowBumps[bin] = math.min(1.0, _localSnowBumps[bin] + 0.55);
          flake.yNorm = -_rnd.nextDouble() * 0.35;
          flake.xNorm = 0.06 + _rnd.nextDouble() * 0.88;
          flake.speed = 0.38 + _rnd.nextDouble() * 0.34;
          flake.radius = 1.2 + _rnd.nextDouble() * 1.4;
          flake.settleFlash = 1.0;
        }
      }
    } else if (_snowLevel > 0.0) {
      // Melt smoothly when precipitation stops.
      _snowLevel = math.max(0.0, _snowLevel - dt * 1.4);
    }

    // Decay local snow landing swells back to equilibrium.
    for (var i = 0; i < _bumpBins; i++) {
      if (_localSnowBumps[i] > 0.0) {
        _localSnowBumps[i] = math.max(0.0, _localSnowBumps[i] - dt * 0.45);
      }
    }

    // 2. Rain wetness & parabolic droplet splashes.
    if (profile.hasRain) {
      _rainWetness = math.min(1.0, _rainWetness + dt * 1.6);
      _spawnAccumulator += dt * profile.splashRatePerSec;
      while (_spawnAccumulator >= 1.0) {
        _spawnAccumulator -= 1.0;
        _spawnSplash(profile);
      }
    } else if (_rainWetness > 0.0) {
      _rainWetness = math.max(0.0, _rainWetness - dt * 1.5);
      _spawnAccumulator = 0.0;
    }

    for (final splash in _splashes) {
      if (!splash.active) continue;
      splash.age += dt;
      if (splash.age >= splash.impactTime + splash.life) {
        splash.active = false;
      }
    }

    if (!_hasVisualActivity) {
      _updateTickerRunning();
    }

    _repaintNotifier.value = ++_frame;
  }

  void _spawnSplash(CardPrecipitationProfile profile) {
    _RainSplashEvent? slot;
    for (final s in _splashes) {
      if (!s.active) {
        slot = s;
        break;
      }
    }
    if (slot == null) return;

    final vScale = profile.splashVelocityScale;
    final windBias = computeRainWindSlope(computeWindFactor(widget.windSpeed)) * 32.0;
    slot
      ..active = true
      ..xNorm = 0.07 + _rnd.nextDouble() * 0.86
      ..age = 0.0
      ..impactTime = 0.055 + _rnd.nextDouble() * 0.025
      ..life = 0.30 + _rnd.nextDouble() * 0.16
      ..scale = (0.78 + _rnd.nextDouble() * 0.42) * vScale
      ..vx1 = (-16.0 - _rnd.nextDouble() * 20.0 + windBias * 0.4) * vScale
      ..vy1 = (-42.0 - _rnd.nextDouble() * 24.0) * vScale
      ..vx2 = (16.0 + _rnd.nextDouble() * 20.0 + windBias * 0.4) * vScale
      ..vy2 = (-38.0 - _rnd.nextDouble() * 24.0) * vScale
      ..vx3 = (-8.0 + _rnd.nextDouble() * 16.0) * vScale
      ..vy3 = (-52.0 - _rnd.nextDouble() * 24.0) * vScale
      ..hasThirdDrop = vScale >= 0.82 && _rnd.nextBool();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasVisualActivity && !_profile.isActive) {
      return widget.child;
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned(
          top: -26,
          left: 0,
          right: 0,
          height: 44,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: CustomPaint(
                key: const ValueKey('card_precipitation_cap_paint'),
                painter: _CardPrecipitationPainter(
                  repaint: _repaintNotifier,
                  profile: _profile,
                  fg: widget.fg,
                  radius: widget.radius,
                  windFactor: computeWindFactor(widget.windSpeed),
                  disableAnimations: _isAnimationPaused,
                  snowMaxHeight: _cachedSnowHeight,
                  wetSheenAlpha: _cachedWetSheenAlpha,
                  getSnowLevel: () => _snowLevel,
                  getRainWetness: () => _rainWetness,
                  getShimmerPhase: () => _shimmerPhase,
                  splashes: _splashes,
                  flakes: _flakes,
                  localSnowBumps: _localSnowBumps,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CardPrecipitationPainter extends CustomPainter {
  final CardPrecipitationProfile profile;
  final SceneForeground fg;
  final double radius;
  final double windFactor;
  final bool disableAnimations;
  final double snowMaxHeight;
  final double wetSheenAlpha;
  final double Function() getSnowLevel;
  final double Function() getRainWetness;
  final double Function() getShimmerPhase;
  final List<_RainSplashEvent> splashes;
  final List<_LandingFlake> flakes;
  final List<double> localSnowBumps;

  static const double _roofY = 26.0;
  static const double _gravity = 215.0;

  // Reused Path & Paint instances across frames to avoid per-frame allocations.
  final Path _snowPath = Path();
  final Path _crestPath = Path();
  final Paint _shadowPaint = Paint();
  final Paint _snowBodyPaint = Paint();
  final Paint _crestPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0
    ..strokeCap = StrokeCap.round;
  final Paint _flakePaint = Paint();
  final Paint _sheenPaint = Paint();
  final Paint _beadPaint = Paint();
  final Paint _streakPaint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.25;
  final Paint _ripplePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _dropPaint = Paint();

  _CardPrecipitationPainter({
    required super.repaint,
    required this.profile,
    required this.fg,
    required this.radius,
    required this.windFactor,
    required this.disableAnimations,
    required this.snowMaxHeight,
    required this.wetSheenAlpha,
    required this.getSnowLevel,
    required this.getRainWetness,
    required this.getShimmerPhase,
    required this.splashes,
    required this.flakes,
    required this.localSnowBumps,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= radius * 2) return;

    final snowLevel = getSnowLevel();
    final rainWetness = getRainWetness();

    // Paint snow cap first so during sleet, raindrop beads, wet sheen, and
    // impact ripples remain visible on top of the snow rim.
    if (snowLevel > 0.01) {
      _paintSnowCap(canvas, size, snowLevel);
    }
    if (rainWetness > 0.01) {
      _paintRainInteraction(canvas, size, rainWetness);
    }
  }

  void _paintSnowCap(Canvas canvas, Size size, double snowLevel) {
    final maxH = snowMaxHeight * snowLevel;
    final leftX = radius * 0.52;
    final rightX = size.width - radius * 0.52;
    final span = rightX - leftX;
    if (span <= 10) return;

    const samples = 44;
    final topPoints = <Offset>[];
    final bottomPoints = <Offset>[];

    for (var i = 0; i <= samples; i++) {
      final t = i / samples;
      final x = leftX + span * t;

      // Smooth shoulder taper into the rounded card corners.
      final edgeEnvelope = math
          .pow(math.sin(t * math.pi).clamp(0.0, 1.0), 0.58)
          .toDouble();

      // Natural organic snowdrift profile (multi-harmonic undulating mounds).
      final driftWave =
          0.74 +
          0.16 * math.sin(t * math.pi * 3.0 + 0.45) +
          0.11 * math.cos(t * math.pi * 5.0 - 0.8) +
          0.06 * math.sin(t * math.pi * 9.0 + 1.2);

      final binPos = t * (localSnowBumps.length - 1);
      final binIdx = binPos.floor().clamp(0, localSnowBumps.length - 1);
      final bump = localSnowBumps[binIdx] * 1.35 * snowLevel;

      final h = (maxH * driftWave + bump) * edgeEnvelope;
      // Subtle overhang lip curling gently 1.8dp onto the glass top edge.
      final lipDip =
          (1.6 + 1.1 * math.sin(t * math.pi * 4.0 + 0.7)) * edgeEnvelope * snowLevel;
      final cornerDrop = _cornerShoulderDrop(x, size.width);

      topPoints.add(Offset(x, _roofY + cornerDrop - h));
      bottomPoints.add(Offset(x, _roofY + cornerDrop + lipDip));
    }

    _snowPath
      ..reset()
      ..moveTo(topPoints.first.dx, topPoints.first.dy);
    for (var i = 1; i < topPoints.length; i++) {
      final prev = topPoints[i - 1];
      final curr = topPoints[i];
      final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
      _snowPath.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    _snowPath.lineTo(topPoints.last.dx, topPoints.last.dy);

    for (var i = bottomPoints.length - 1; i >= 0; i--) {
      final curr = bottomPoints[i];
      if (i == bottomPoints.length - 1) {
        _snowPath.lineTo(curr.dx, curr.dy);
      } else {
        final next = bottomPoints[i + 1];
        final mid = Offset((next.dx + curr.dx) / 2, (next.dy + curr.dy) / 2);
        _snowPath.quadraticBezierTo(next.dx, next.dy, mid.dx, mid.dy);
      }
    }
    _snowPath.close();

    // 1. Subtle contact shadow beneath the snow lip where it rests on the glass card.
    canvas.save();
    canvas.translate(0, 1.4);
    _shadowPaint.color = Colors.black.withValues(
      alpha: (fg.isDark ? 0.24 : 0.09) * snowLevel,
    );
    canvas.drawPath(_snowPath, _shadowPaint);
    canvas.restore();

    // 2. Soft shaded pillowy snowdrift body.
    final snowRect = Rect.fromLTRB(leftX, _roofY - maxH - 2, rightX, _roofY + 4);
    _snowBodyPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: fg.isDark
          ? [
              const Color(0xFFFFFFFF).withValues(alpha: 0.94 * snowLevel),
              const Color(0xFFE7EFFA).withValues(alpha: 0.90 * snowLevel),
              const Color(0xFFCAD7EC).withValues(alpha: 0.84 * snowLevel),
            ]
          : [
              const Color(0xFFFFFFFF).withValues(alpha: 0.96 * snowLevel),
              const Color(0xFFF1F6FC).withValues(alpha: 0.92 * snowLevel),
              const Color(0xFFD9E5F4).withValues(alpha: 0.86 * snowLevel),
            ],
      stops: const [0.0, 0.58, 1.0],
    ).createShader(snowRect);
    canvas.drawPath(_snowPath, _snowBodyPaint);
    _snowBodyPaint.shader = null;

    // 3. Crisp top crest highlight catching sky light.
    _crestPath
      ..reset()
      ..moveTo(topPoints.first.dx, topPoints.first.dy);
    for (var i = 1; i < topPoints.length; i++) {
      final prev = topPoints[i - 1];
      final curr = topPoints[i];
      _crestPath.quadraticBezierTo(
        prev.dx,
        prev.dy,
        (prev.dx + curr.dx) / 2,
        (prev.dy + curr.dy) / 2,
      );
    }
    _crestPaint.color = Colors.white.withValues(alpha: 0.80 * snowLevel);
    canvas.drawPath(_crestPath, _crestPaint);

    // 4. Gently descending & settling snowflakes right above the snow cap.
    if (!disableAnimations && profile.hasSnow) {
      final phase = getShimmerPhase();
      for (final flake in flakes) {
        if (flake.yNorm < 0.0) continue;
        final x = leftX + span * flake.xNorm + math.sin(phase + flake.driftPhase) * 4.5;
        final y = _roofY - 22.0 + flake.yNorm * (22.0 - maxH * 0.55);
        final fadeIn = (flake.yNorm / 0.20).clamp(0.0, 1.0);
        final fadeOut = ((1.0 - flake.yNorm) / 0.16).clamp(0.0, 1.0);
        final alpha = fadeIn * fadeOut * 0.85 * snowLevel;
        if (alpha > 0.02) {
          _flakePaint.color = Colors.white.withValues(alpha: alpha);
          canvas.drawCircle(Offset(x, y), flake.radius, _flakePaint);
        }
        if (flake.settleFlash > 0.02) {
          final puffX = leftX + span * flake.xNorm;
          final puffY = _roofY - maxH * 0.65;
          _flakePaint.color = Colors.white.withValues(alpha: flake.settleFlash * 0.45);
          canvas.drawCircle(
            Offset(puffX, puffY),
            1.6 + (1.0 - flake.settleFlash) * 2.6,
            _flakePaint,
          );
        }
      }
    }
  }

  void _paintRainInteraction(Canvas canvas, Size size, double wetness) {
    final leftX = radius * 0.85;
    final rightX = size.width - radius * 0.85;
    final span = rightX - leftX;
    if (span <= 10) return;

    final baseColor = fg.isDark ? const Color(0xFFD8EBFF) : const Color(0xFFFFFFFF);
    final sheenAlpha = wetSheenAlpha * wetness;

    // 1. Glossy wet rim sheen along the top edge of the card.
    final sheenRect = Rect.fromLTWH(leftX, _roofY - 0.6, span, 1.8);
    _sheenPaint.shader = LinearGradient(
      colors: [
        baseColor.withValues(alpha: 0.0),
        baseColor.withValues(alpha: sheenAlpha),
        baseColor.withValues(alpha: sheenAlpha * 0.75),
        baseColor.withValues(alpha: sheenAlpha),
        baseColor.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.18, 0.50, 0.82, 1.0],
    ).createShader(sheenRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(sheenRect, const Radius.circular(1)),
      _sheenPaint,
    );
    _sheenPaint.shader = null;

    // Subtle resting water beads on the rim (also shown under disableAnimations).
    _beadPaint.color = baseColor.withValues(alpha: sheenAlpha * 0.95);
    const beadPositions = [0.16, 0.41, 0.67, 0.86];
    for (var i = 0; i < beadPositions.length; i++) {
      final bx = leftX + span * beadPositions[i];
      final br = i.isEven ? 1.5 : 1.15;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(bx, _roofY - 0.4),
          width: br * 2.2,
          height: br * 1.2,
        ),
        _beadPaint,
      );
    }

    if (disableAnimations) return;

    final slope = computeRainWindSlope(windFactor);

    // 2. Active incoming streaks + impact ripples + parabolic bouncing micro-droplets.
    for (final s in splashes) {
      if (!s.active) continue;
      final impactX = leftX + span * s.xNorm;

      if (s.age < s.impactTime) {
        // Incoming raindrop streaking collinearly down to the exact roof impact point.
        final p = (s.age / s.impactTime).clamp(0.0, 1.0);
        final remainingY = (1.0 - p) * 22.0;
        final tipY = _roofY - remainingY;
        final tipX = impactX - remainingY * slope;
        final streakLen = 10.0 * s.scale;
        final tailY = tipY - streakLen;
        final tailX = tipX - streakLen * slope;
        _streakPaint.color = baseColor.withValues(alpha: (0.28 + 0.45 * p) * wetness);
        canvas.drawLine(Offset(tailX, tailY), Offset(tipX, tipY), _streakPaint);
        continue;
      }

      final t = s.age - s.impactTime;
      final progress = (t / s.life).clamp(0.0, 1.0);
      final fade = math.pow(1.0 - progress, 1.35).toDouble() * wetness;

      // Impact surface splash ring right on the card roof.
      if (progress < 0.48) {
        final ringP = progress / 0.48;
        final rx = (1.6 + ringP * 5.8) * s.scale;
        final ry = (0.7 + ringP * 1.4) * s.scale;
        _ripplePaint.color = baseColor.withValues(alpha: (1.0 - ringP) * 0.65 * wetness);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(impactX, _roofY - 0.3),
            width: rx * 2,
            height: ry * 2,
          ),
          _ripplePaint,
        );
      }

      // Parabolic splash micro-droplets arcing upward & outward.
      _paintSplashDrop(
        canvas,
        _dropPaint,
        baseColor,
        impactX,
        s.vx1,
        s.vy1,
        t,
        1.35 * s.scale,
        fade,
      );
      _paintSplashDrop(
        canvas,
        _dropPaint,
        baseColor,
        impactX,
        s.vx2,
        s.vy2,
        t,
        1.15 * s.scale,
        fade,
      );
      if (s.hasThirdDrop) {
        _paintSplashDrop(
          canvas,
          _dropPaint,
          baseColor,
          impactX,
          s.vx3,
          s.vy3,
          t,
          1.0 * s.scale,
          fade * 0.9,
        );
      }
    }
  }

  void _paintSplashDrop(
    Canvas canvas,
    Paint paint,
    Color color,
    double originX,
    double vx,
    double vy,
    double t,
    double baseRadius,
    double alpha,
  ) {
    final dx = originX + vx * t;
    final dy = _roofY - 0.5 + vy * t + 0.5 * _gravity * t * t;
    // Stop rendering once the droplet drops back below the card rim.
    if (dy > _roofY + 0.8 || alpha <= 0.02) return;

    final r = (baseRadius * (0.55 + 0.45 * alpha)).clamp(0.65, 2.2);
    paint.color = color.withValues(alpha: (alpha * 0.85).clamp(0.0, 0.9));
    canvas.drawCircle(Offset(dx, dy), r, paint);
  }

  /// Follows the top circular shoulder of the card's rounded corners so snow hugs the rim.
  double _cornerShoulderDrop(double x, double width) {
    if (x < radius) {
      final dx = radius - x;
      final under = (radius * radius - dx * dx).clamp(0.0, radius * radius);
      return radius - math.sqrt(under);
    }
    if (x > width - radius) {
      final dx = x - (width - radius);
      final under = (radius * radius - dx * dx).clamp(0.0, radius * radius);
      return radius - math.sqrt(under);
    }
    return 0.0;
  }

  @override
  bool shouldRepaint(covariant _CardPrecipitationPainter old) =>
      old.snowMaxHeight != snowMaxHeight ||
      old.wetSheenAlpha != wetSheenAlpha ||
      old.profile.splashRatePerSec != profile.splashRatePerSec ||
      old.fg.isDark != fg.isDark ||
      old.radius != radius ||
      (old.windFactor - windFactor).abs() > 0.02 ||
      old.disableAnimations != disableAnimations;
}
