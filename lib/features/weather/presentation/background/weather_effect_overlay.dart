import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/entities/air_quality.dart';
import '../../domain/entities/observation_provenance.dart';
import 'weather_scene.dart';

/// Fixed 120-slot particle pool cap (`Sec 8.1`).
const int kMaxEffectParticles = 120;

/// Maximum rain horizontal slant (`CR-07`).
const double kMaxRainSlantDx = 12.0;

/// Maximum snow horizontal sine drift (`CR-07`).
const double kMaxSnowDrift = 0.09;

/// Maximum Layer 4 dust haze opacity (`Sec 3.4`).
const double kMaxDustAlpha = 0.24;

/// Maximum combined Layer 4 opacity (`fog + dust <= 0.45`, `CR-04`).
const double kMaxCombinedAtmosphereOpacity = 0.45;

/// Computes normalized wind factor `[0.0, 1.0]` from wind speed (`m/s`).
double computeWindFactor(double? windSpeed) {
  return ((windSpeed ?? 2.0) / 15.0).clamp(0.0, 1.0).toDouble();
}

/// Computes cloud speed multiplier `[1.0, 2.4]` from [windFactor].
double computeCloudSpeedMultiplier(double windFactor) {
  return 1.0 + windFactor.clamp(0.0, 1.0) * 1.4;
}

/// Clamps rain X slant (`CR-07`, `|dx| <= 12dp`).
double clampRainSlantDx(double rawDx) {
  return rawDx.clamp(-kMaxRainSlantDx, kMaxRainSlantDx).toDouble();
}

/// Computes horizontal-to-vertical rain fall slope (`dx / dy`) from [windFactor].
///
/// Calm to light breeze (`<= 4.5 m/s`, `windFactor <= 0.30`) falls straight down;
/// stronger wind introduces a subtle, physically consistent lean (max ~11°).
double computeRainWindSlope(double windFactor) {
  final excess = ((windFactor.clamp(0.0, 1.0) - 0.30) / 0.70).clamp(0.0, 1.0);
  return -excess * 0.20;
}

/// Clamps snow sine drift amplitude (`CR-07`, `<= 0.09`).
double clampSnowDrift(double rawDrift) {
  return rawDrift.clamp(0.0, kMaxSnowDrift).toDouble();
}

/// Resolved Layer 2 cloud visual configuration.
@immutable
class CloudVisualConfig {
  final int count;
  final int periodMs;
  final double minScale;
  final double maxScale;
  final Color color;
  final double alpha;
  final double maxYFraction;

  const CloudVisualConfig({
    required this.count,
    required this.periodMs,
    required this.minScale,
    required this.maxScale,
    required this.color,
    required this.alpha,
    required this.maxYFraction,
  });
}

CloudVisualConfig resolveCloudVisualConfig(
  WeatherScene scene,
  TimeOfDayBand band,
) {
  final isNight = band == TimeOfDayBand.night;
  final isSunset = band == TimeOfDayBand.sunset;

  switch (scene) {
    case WeatherScene.clear:
      return CloudVisualConfig(
        count: 2,
        periodMs: 45000,
        minScale: 0.5,
        maxScale: 0.9,
        color: Colors.white,
        alpha: isNight ? 0.08 : (isSunset ? 0.12 : 0.14),
        maxYFraction: 0.26,
      );
    case WeatherScene.partlyCloudy:
      return CloudVisualConfig(
        count: 4,
        periodMs: 38000,
        minScale: 0.6,
        maxScale: 1.2,
        color: Colors.white,
        alpha: isNight ? 0.14 : (isSunset ? 0.20 : 0.26),
        maxYFraction: 0.28,
      );
    case WeatherScene.overcast:
    case WeatherScene.unknownFallback:
      return CloudVisualConfig(
        count: 8,
        periodMs: 32000,
        minScale: 0.8,
        maxScale: 1.5,
        color: isNight ? const Color(0xFF5A6780) : const Color(0xFFDCE4EE),
        alpha: isNight ? 0.24 : (isSunset ? 0.28 : 0.36),
        maxYFraction: 0.32,
      );
    case WeatherScene.fog:
      return CloudVisualConfig(
        count: 2,
        periodMs: 42000,
        minScale: 0.7,
        maxScale: 1.1,
        color: isNight ? const Color(0xFF5A6780) : const Color(0xFFE6ECF2),
        alpha: isNight ? 0.12 : 0.18,
        maxYFraction: 0.26,
      );
    case WeatherScene.drizzle:
    case WeatherScene.rain:
    case WeatherScene.rainHeavy:
    case WeatherScene.sleet:
    case WeatherScene.snowLight:
    case WeatherScene.snow:
    case WeatherScene.snowHeavy:
    case WeatherScene.thunderstorm:
      final isHeavy =
          scene == WeatherScene.rainHeavy ||
          scene == WeatherScene.snowHeavy ||
          scene == WeatherScene.thunderstorm;
      return CloudVisualConfig(
        count: isHeavy ? 8 : 6,
        periodMs: 32000,
        minScale: 0.85,
        maxScale: 1.45,
        color: isNight ? const Color(0xFF3A4458) : const Color(0xFF7B879B),
        alpha: isNight ? 0.26 : (isSunset ? 0.28 : 0.34),
        maxYFraction: 0.32,
      );
  }
}

/// Resolved Layer 3 precipitation visual configuration (`Sec 5.3`).
@immutable
class PrecipitationVisualConfig {
  final int rainCount;
  final int rainPeriodMs;
  final double rainMinLen;
  final double rainMaxLen;
  final double rainStrokeWidth;
  final double rainSlantDx;
  final double rainAlpha;

  final int snowCount;
  final int snowPeriodMs;
  final double snowMinRadius;
  final double snowMaxRadius;
  final double snowDrift;
  final double snowAlpha;

  const PrecipitationVisualConfig({
    this.rainCount = 0,
    this.rainPeriodMs = 860,
    this.rainMinLen = 14.0,
    this.rainMaxLen = 22.0,
    this.rainStrokeWidth = 1.15,
    this.rainSlantDx = 0.0,
    this.rainAlpha = 0.0,
    this.snowCount = 0,
    this.snowPeriodMs = 9000,
    this.snowMinRadius = 1.5,
    this.snowMaxRadius = 3.0,
    this.snowDrift = 0.04,
    this.snowAlpha = 0.0,
  });

  bool get hasRain => rainCount > 0;
  bool get hasSnow => snowCount > 0;
}

PrecipitationVisualConfig resolvePrecipitationVisualConfig(
  PrecipitationKind kind,
  TimeOfDayBand band,
  double windFactor,
) {
  final isNight = band == TimeOfDayBand.night;
  final slope = computeRainWindSlope(windFactor);
  switch (kind) {
    case PrecipitationKind.none:
      return const PrecipitationVisualConfig();
    case PrecipitationKind.drizzle:
      return PrecipitationVisualConfig(
        rainCount: 35,
        rainPeriodMs: 1350,
        rainMinLen: 8.0,
        rainMaxLen: 13.0,
        rainStrokeWidth: 0.9,
        rainSlantDx: clampRainSlantDx(slope * 10.5),
        rainAlpha: isNight ? 0.40 : 0.34,
      );
    case PrecipitationKind.rain:
      return PrecipitationVisualConfig(
        rainCount: 80,
        rainPeriodMs: 860,
        rainMinLen: 14.0,
        rainMaxLen: 22.0,
        rainStrokeWidth: 1.15,
        rainSlantDx: clampRainSlantDx(slope * 18.0),
        rainAlpha: isNight ? 0.55 : 0.50,
      );
    case PrecipitationKind.rainHeavy:
      return PrecipitationVisualConfig(
        rainCount: 120,
        rainPeriodMs: 640,
        rainMinLen: 18.0,
        rainMaxLen: 28.0,
        rainStrokeWidth: 1.35,
        rainSlantDx: clampRainSlantDx(slope * 23.0),
        rainAlpha: isNight ? 0.66 : 0.62,
      );
    case PrecipitationKind.snowLight:
      return PrecipitationVisualConfig(
        snowCount: 28,
        snowPeriodMs: 11000,
        snowMinRadius: 1.2,
        snowMaxRadius: 2.0,
        snowDrift: clampSnowDrift(0.02 + windFactor * 0.02),
        snowAlpha: isNight ? 0.78 : 0.72,
      );
    case PrecipitationKind.snow:
      return PrecipitationVisualConfig(
        snowCount: 65,
        snowPeriodMs: 9000,
        snowMinRadius: 1.5,
        snowMaxRadius: 3.0,
        snowDrift: clampSnowDrift(0.03 + windFactor * 0.03),
        snowAlpha: isNight ? 0.90 : 0.85,
      );
    case PrecipitationKind.snowHeavy:
      return PrecipitationVisualConfig(
        snowCount: 100,
        snowPeriodMs: 7200,
        snowMinRadius: 1.8,
        snowMaxRadius: 3.6,
        snowDrift: clampSnowDrift(0.04 + windFactor * 0.05),
        snowAlpha: isNight ? 0.95 : 0.92,
      );
    case PrecipitationKind.sleet:
      return PrecipitationVisualConfig(
        rainCount: 45,
        rainPeriodMs: 960,
        rainMinLen: 11.0,
        rainMaxLen: 16.0,
        rainStrokeWidth: 1.05,
        rainSlantDx: clampRainSlantDx(slope * 13.5),
        rainAlpha: 0.45,
        snowCount: 35,
        snowPeriodMs: 6500,
        snowMinRadius: 1.4,
        snowMaxRadius: 2.4,
        snowDrift: clampSnowDrift(0.04 + windFactor * 0.02),
        snowAlpha: 0.82,
      );
  }
}

/// Layer 4 atmosphere specification (dust haze + conditional fog veil).
@immutable
class AtmosphereSpec {
  final Color dustColor;
  final double dustAlpha;
  final Color fogColor;
  final double fogAlpha;

  const AtmosphereSpec({
    required this.dustColor,
    required this.dustAlpha,
    required this.fogColor,
    required this.fogAlpha,
  });

  double get combinedOpacity => dustAlpha + fogAlpha;
}

/// Resolves Layer 4 dust haze & fog veil enforcing `CR-02`, `CR-04`, and `CR-05`.
AtmosphereSpec resolveAtmosphereSpec({
  required WeatherScene scene,
  required TimeOfDayBand band,
  required AirQualityGrade airQualityGrade,
  required PrecipitationKind precipitationKind,
  ObservationProvenance visibilityProvenance = ObservationProvenance.unavailable,
  double? visibilityKm,
}) {
  final isPrecipitating =
      scene.isPrecipitating || precipitationKind != PrecipitationKind.none;

  Color dustColor = Colors.transparent;
  double dustAlpha = 0.0;

  // CR-02: Precipitation strictly disables Layer 4 dust haze (0.0).
  if (!isPrecipitating) {
    final isOvercastAttenuated =
        scene == WeatherScene.overcast ||
        scene == WeatherScene.unknownFallback ||
        scene == WeatherScene.fog ||
        scene == WeatherScene.thunderstorm;

    if (airQualityGrade == AirQualityGrade.bad) {
      switch (band) {
        case TimeOfDayBand.day:
          dustColor = const Color(0xFFC9A86A);
          dustAlpha = isOvercastAttenuated ? 0.08 : 0.12;
        case TimeOfDayBand.sunset:
          dustColor = const Color(0xFFB88B58);
          dustAlpha = isOvercastAttenuated ? 0.07 : 0.10;
        case TimeOfDayBand.night:
          dustColor = const Color(0xFF6B5D4A);
          dustAlpha = isOvercastAttenuated ? 0.06 : 0.08;
      }
    } else if (airQualityGrade == AirQualityGrade.veryBad) {
      switch (band) {
        case TimeOfDayBand.day:
          dustColor = const Color(0xFFB88746);
          dustAlpha = isOvercastAttenuated ? 0.15 : 0.22;
        case TimeOfDayBand.sunset:
          dustColor = const Color(0xFFA06E42);
          dustAlpha = isOvercastAttenuated ? 0.13 : 0.18;
        case TimeOfDayBand.night:
          dustColor = const Color(0xFF5C4A36);
          dustAlpha = isOvercastAttenuated ? 0.10 : 0.14;
      }
    }
  }
  dustAlpha = dustAlpha.clamp(0.0, kMaxDustAlpha).toDouble();

  // CR-05: Fog veil ONLY when realtimeObserved && scene == fog && visibility < 5.0
  Color fogColor = Colors.transparent;
  double fogAlpha = 0.0;
  if (!isPrecipitating &&
      scene == WeatherScene.fog &&
      visibilityProvenance == ObservationProvenance.realtimeObserved &&
      visibilityKm != null &&
      visibilityKm < 5.0) {
    fogColor = band == TimeOfDayBand.night
        ? const Color(0xFF6F7B8F)
        : const Color(0xFFE6ECF2);
    if (visibilityKm <= 1.0) {
      fogAlpha = 0.42;
    } else if (visibilityKm >= 3.0) {
      fogAlpha = 0.20;
    } else {
      final t = (visibilityKm - 1.0) / 2.0;
      fogAlpha = 0.42 - t * (0.42 - 0.20);
    }
  }

  // CR-04: Combined Layer 4 opacity capped at <= 0.45
  final combined = dustAlpha + fogAlpha;
  if (combined > kMaxCombinedAtmosphereOpacity) {
    final scale = kMaxCombinedAtmosphereOpacity / combined;
    dustAlpha *= scale;
    fogAlpha *= scale;
  }

  return AtmosphereSpec(
    dustColor: dustColor,
    dustAlpha: dustAlpha,
    fogColor: fogColor,
    fogAlpha: fogAlpha,
  );
}

/// Computes Layer 5 lightning double-flash opacity (`<= 0.28`) for a flash cycle.
/// Double flash: `0..60ms` pulse 1 -> `60..120ms` gap -> `120..210ms` pulse 2.
double lightningFlashOpacityAt(double elapsedInBurstSec) {
  if (elapsedInBurstSec < 0) return 0.0;
  if (elapsedInBurstSec < 0.060) {
    final t = 1.0 - (elapsedInBurstSec / 0.060);
    return (0.28 * (0.5 + 0.5 * t)).clamp(0.0, 0.28);
  }
  if (elapsedInBurstSec < 0.120) {
    return 0.0;
  }
  if (elapsedInBurstSec < 0.210) {
    final t = 1.0 - ((elapsedInBurstSec - 0.120) / 0.090);
    return (0.22 * t).clamp(0.0, 0.28);
  }
  return 0.0;
}

/// Animated weather effect overlay covering Layers 2–5:
/// - Layer 2: Soft pre-baked cloud sprites (`0` `MaskFilter.blur` per frame)
/// - Layer 3: Non-resetting `Ticker` 120-slot particle pool
/// - Layer 4: Dust haze + conditional fog veil
/// - Layer 5: Thunderstorm lightning double-flash (`4.5..8.0s` cooldown)
class WeatherEffectOverlay extends StatefulWidget {
  final WeatherScene scene;
  final TimeOfDayBand band;
  final PrecipitationKind? precipitationKind;
  final double? windSpeed;
  final AirQualityGrade airQualityGrade;
  final ObservationProvenance visibilityProvenance;
  final double? visibilityKm;
  final bool powerSave;

  const WeatherEffectOverlay({
    super.key,
    required this.scene,
    required this.band,
    this.precipitationKind,
    this.windSpeed,
    this.airQualityGrade = AirQualityGrade.unavailable,
    this.visibilityProvenance = ObservationProvenance.unavailable,
    this.visibilityKm,
    this.powerSave = false,
  });

  @override
  State<WeatherEffectOverlay> createState() => _WeatherEffectOverlayState();
}

class _PoolParticle {
  final double x;
  final double phase;
  final double speedScale;
  final double sizeFactor;
  final double yLane;
  final int variant;
  final double wobbleSeed;

  const _PoolParticle({
    required this.x,
    required this.phase,
    required this.speedScale,
    required this.sizeFactor,
    required this.yLane,
    required this.variant,
    required this.wobbleSeed,
  });
}

class _WeatherEffectOverlayState extends State<WeatherEffectOverlay>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Fixed 120-slot pool allocated once in initState
  late final List<_PoolParticle> _pool;

  // Pre-allocated Paint objects reused across frames (0 allocations in paint())
  final Paint _cloudPaint = Paint();
  final Paint _rainPaint = Paint()..strokeCap = StrokeCap.round;
  final Paint _snowPaint = Paint();
  final Paint _atmospherePaint = Paint();
  final Paint _flashPaint = Paint();

  // Pre-baked cloud sprites (3 variants, 0 MaskFilter.blur per frame)
  final List<ui.Image?> _cloudSprites = List<ui.Image?>.filled(3, null);

  late final Ticker _ticker;
  final _repaintNotifier = ValueNotifier<int>(0);
  int _frameCounter = 0;

  Duration _lastElapsed = Duration.zero;
  double _cloudPhase = 0.0;
  double _rainPhase = 0.0;
  double _snowPhase = 0.0;

  // Cross-family crossfade weights (500ms)
  double _rainWeight = 0.0;
  double _snowWeight = 0.0;
  PrecipitationVisualConfig _activeRainConfig = const PrecipitationVisualConfig();
  PrecipitationVisualConfig _activeSnowConfig = const PrecipitationVisualConfig();

  // Layer 5 lightning state machine (4.5..8.0s random cooldown)
  final math.Random _lightningRnd = math.Random(19);
  double _lightningTimer = 0.0;
  double _lightningCooldown = 5.2;
  double _lightningAlpha = 0.0;
  double _lightningX = 0.55;

  bool _isAppActive = true;
  bool _isTickerModeEnabled = true;
  bool _disableAnimations = false;

  PrecipitationKind get _effectivePrecipitationKind {
    if (widget.precipitationKind != null) return widget.precipitationKind!;
    switch (widget.scene) {
      case WeatherScene.drizzle:
        return PrecipitationKind.drizzle;
      case WeatherScene.rain:
        return PrecipitationKind.rain;
      case WeatherScene.rainHeavy:
        return PrecipitationKind.rainHeavy;
      case WeatherScene.sleet:
        return PrecipitationKind.sleet;
      case WeatherScene.snowLight:
        return PrecipitationKind.snowLight;
      case WeatherScene.snow:
        return PrecipitationKind.snow;
      case WeatherScene.snowHeavy:
        return PrecipitationKind.snowHeavy;
      case WeatherScene.thunderstorm:
        return PrecipitationKind.rain;
      case WeatherScene.clear:
      case WeatherScene.partlyCloudy:
      case WeatherScene.overcast:
      case WeatherScene.fog:
      case WeatherScene.unknownFallback:
        return PrecipitationKind.none;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pool = _allocateFixedPool();
    _syncActivePrecipitationConfigs(immediate: true);
    _ticker = createTicker(_onTick);
    unawaited(_bakeCloudSprites());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isTickerModeEnabled = TickerMode.valuesOf(context).enabled;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations || widget.powerSave) {
      _cloudPhase = 0.35;
      _rainPhase = 0.35;
      _snowPhase = 0.35;
      _lightningAlpha = 0.0;
      _syncActivePrecipitationConfigs(immediate: true);
    }
    _updateTickerRunning();
  }

  @override
  void didUpdateWidget(covariant WeatherEffectOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncActivePrecipitationConfigs(immediate: _disableAnimations || widget.powerSave);
    if (widget.scene != WeatherScene.thunderstorm || widget.powerSave) {
      _lightningAlpha = 0.0;
      _lightningTimer = 0.0;
    }
    if (oldWidget.powerSave != widget.powerSave) {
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
    for (final sprite in _cloudSprites) {
      sprite?.dispose();
    }
    super.dispose();
  }

  List<_PoolParticle> _allocateFixedPool() {
    final rnd = math.Random(7);
    return List<_PoolParticle>.generate(kMaxEffectParticles, (i) {
      return _PoolParticle(
        x: rnd.nextDouble(),
        phase: rnd.nextDouble(),
        speedScale: 0.85 + rnd.nextDouble() * 0.30,
        sizeFactor: rnd.nextDouble(),
        yLane: 0.04 + rnd.nextDouble() * 0.24,
        variant: i % 3,
        wobbleSeed: rnd.nextDouble() * math.pi * 2,
      );
    }, growable: false);
  }

  Future<void> _bakeCloudSprites() async {
    const width = 160;
    const height = 72;
    for (var v = 0; v < 3; v++) {
      try {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final paint = Paint();
        final cx = width / 2.0;
        final cy = height / 2.0;

        // Soft layered RRect cloud volume (0 MaskFilter.blur calls)
        for (var layer = 0; layer < 4; layer++) {
          final expand = (3 - layer) * 5.0;
          final alpha = switch (layer) {
            0 => 0.14,
            1 => 0.24,
            2 => 0.42,
            _ => 0.72,
          };
          paint.color = Colors.white.withValues(alpha: alpha);
          _drawCloudBlobs(
            canvas,
            paint,
            cx,
            cy,
            width * 0.72 + expand,
            height * 0.48 + expand * 0.6,
            v,
          );
        }

        final picture = recorder.endRecording();
        final image = await picture.toImage(width, height);
        picture.dispose();
        if (!mounted) {
          image.dispose();
          return;
        }
        _cloudSprites[v] = image;
        _repaintNotifier.value = ++_frameCounter;
      } catch (_) {
        // Fallback path in _paintClouds handles null sprites gracefully
      }
    }
  }

  void _syncActivePrecipitationConfigs({bool immediate = false}) {
    final windFactor = computeWindFactor(widget.windSpeed);
    final config = resolvePrecipitationVisualConfig(
      _effectivePrecipitationKind,
      widget.band,
      windFactor,
    );
    if (config.hasRain) {
      _activeRainConfig = config;
    }
    if (config.hasSnow) {
      _activeSnowConfig = config;
    }
    if (immediate) {
      _rainWeight = config.hasRain ? 1.0 : 0.0;
      _snowWeight = config.hasSnow ? 1.0 : 0.0;
    }
  }

  void _updateTickerRunning() {
    final shouldRun =
        _isAppActive && _isTickerModeEnabled && !_disableAnimations && !widget.powerSave;
    if (shouldRun && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    final dtSeconds = _lastElapsed == Duration.zero
        ? (1.0 / 60.0)
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(
            0.0,
            0.05,
          );
    _lastElapsed = elapsed;

    final windFactor = computeWindFactor(widget.windSpeed);
    final cloudConfig = resolveCloudVisualConfig(widget.scene, widget.band);
    final cloudMult = computeCloudSpeedMultiplier(windFactor);
    _cloudPhase =
        (_cloudPhase + dtSeconds * cloudMult * 1000.0 / cloudConfig.periodMs) % 10000.0;

    final targetConfig = resolvePrecipitationVisualConfig(
      _effectivePrecipitationKind,
      widget.band,
      windFactor,
    );
    if (targetConfig.hasRain) {
      _activeRainConfig = targetConfig;
    }
    if (targetConfig.hasSnow) {
      _activeSnowConfig = targetConfig;
    }

    // 500ms cross-family crossfade
    final step = dtSeconds / 0.5;
    _rainWeight = targetConfig.hasRain
        ? math.min(1.0, _rainWeight + step)
        : math.max(0.0, _rainWeight - step);
    _snowWeight = targetConfig.hasSnow
        ? math.min(1.0, _snowWeight + step)
        : math.max(0.0, _snowWeight - step);

    if (_rainWeight > 0 && _activeRainConfig.hasRain) {
      _rainPhase =
          (_rainPhase + dtSeconds * 1000.0 / _activeRainConfig.rainPeriodMs) % 10000.0;
    }
    if (_snowWeight > 0 && _activeSnowConfig.hasSnow) {
      _snowPhase =
          (_snowPhase + dtSeconds * 1000.0 / _activeSnowConfig.snowPeriodMs) % 10000.0;
    }

    // Layer 5 lightning double-flash state machine
    if (widget.scene == WeatherScene.thunderstorm) {
      _lightningTimer += dtSeconds;
      if (_lightningTimer >= _lightningCooldown) {
        final burstElapsed = _lightningTimer - _lightningCooldown;
        _lightningAlpha = lightningFlashOpacityAt(burstElapsed);
        if (burstElapsed >= 0.22) {
          _lightningTimer = 0.0;
          _lightningCooldown = 4.5 + _lightningRnd.nextDouble() * 3.5;
          _lightningX = 0.25 + _lightningRnd.nextDouble() * 0.50;
          _lightningAlpha = 0.0;
        }
      } else {
        _lightningAlpha = 0.0;
      }
    } else {
      _lightningAlpha = 0.0;
    }

    _repaintNotifier.value = ++_frameCounter;
  }

  @override
  Widget build(BuildContext context) {
    final cloudConfig = resolveCloudVisualConfig(widget.scene, widget.band);
    final atmosphere = resolveAtmosphereSpec(
      scene: widget.scene,
      band: widget.band,
      airQualityGrade: widget.airQualityGrade,
      precipitationKind: _effectivePrecipitationKind,
      visibilityProvenance: widget.visibilityProvenance,
      visibilityKm: widget.visibilityKm,
    );

    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _WeatherEffectPainter(
          repaint: _repaintNotifier,
          pool: _pool,
          cloudSprites: _cloudSprites,
          cloudPaint: _cloudPaint,
          rainPaint: _rainPaint,
          snowPaint: _snowPaint,
          atmospherePaint: _atmospherePaint,
          flashPaint: _flashPaint,
          cloudConfig: cloudConfig,
          rainConfig: _activeRainConfig,
          snowConfig: _activeSnowConfig,
          atmosphere: atmosphere,
          cloudPhaseReader: () => _cloudPhase,
          rainPhaseReader: () => _rainPhase,
          snowPhaseReader: () => _snowPhase,
          rainWeightReader: () => _rainWeight,
          snowWeightReader: () => _snowWeight,
          lightningAlphaReader: () => _lightningAlpha,
          lightningXReader: () => _lightningX,
          isSleet: _effectivePrecipitationKind == PrecipitationKind.sleet,
        ),
      ),
    );
  }
}

void _drawCloudBlobs(
  Canvas canvas,
  Paint paint,
  double cx,
  double cy,
  double w,
  double h,
  int variant,
) {
  final centerOffset = (variant - 1) * w * 0.05;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: w * 0.55, height: h),
      Radius.circular(h),
    ),
    paint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx + w * 0.28 + centerOffset, cy + h * 0.18),
        width: w * 0.45,
        height: h * 0.85,
      ),
      Radius.circular(h * 0.85),
    ),
    paint,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx - w * 0.26 - centerOffset, cy + h * 0.22),
        width: w * 0.40,
        height: h * 0.80,
      ),
      Radius.circular(h * 0.80),
    ),
    paint,
  );
}

class _WeatherEffectPainter extends CustomPainter {
  final List<_PoolParticle> pool;
  final List<ui.Image?> cloudSprites;
  final Paint cloudPaint;
  final Paint rainPaint;
  final Paint snowPaint;
  final Paint atmospherePaint;
  final Paint flashPaint;

  final CloudVisualConfig cloudConfig;
  final PrecipitationVisualConfig rainConfig;
  final PrecipitationVisualConfig snowConfig;
  final AtmosphereSpec atmosphere;

  final double Function() cloudPhaseReader;
  final double Function() rainPhaseReader;
  final double Function() snowPhaseReader;
  final double Function() rainWeightReader;
  final double Function() snowWeightReader;
  final double Function() lightningAlphaReader;
  final double Function() lightningXReader;
  final bool isSleet;

  const _WeatherEffectPainter({
    required Listenable repaint,
    required this.pool,
    required this.cloudSprites,
    required this.cloudPaint,
    required this.rainPaint,
    required this.snowPaint,
    required this.atmospherePaint,
    required this.flashPaint,
    required this.cloudConfig,
    required this.rainConfig,
    required this.snowConfig,
    required this.atmosphere,
    required this.cloudPhaseReader,
    required this.rainPhaseReader,
    required this.snowPhaseReader,
    required this.rainWeightReader,
    required this.snowWeightReader,
    required this.lightningAlphaReader,
    required this.lightningXReader,
    required this.isSleet,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    // Layer 2: Soft clouds (0 MaskFilter.blur per frame, 0 Paint allocations)
    _paintClouds(canvas, size);

    // Layer 3: Non-resetting 120-slot precipitation pool
    final rainWeight = rainWeightReader();
    if (rainWeight > 0.001 && rainConfig.hasRain) {
      _paintRain(canvas, size, rainWeight);
    }
    final snowWeight = snowWeightReader();
    if (snowWeight > 0.001 && snowConfig.hasSnow) {
      _paintSnow(canvas, size, snowWeight);
    }

    // Layer 4: Dust haze & conditional fog veil
    _paintAtmosphere(canvas, size);

    // Layer 5: Thunderstorm lightning double-flash
    _paintLightning(canvas, size);
  }

  void _paintClouds(Canvas canvas, Size size) {
    final phase = cloudPhaseReader();
    final count = math.min(cloudConfig.count, pool.length);
    final cloudColor = cloudConfig.color.withValues(alpha: cloudConfig.alpha);

    for (var i = 0; i < count; i++) {
      final p = pool[i];
      final scale =
          cloudConfig.minScale +
          p.sizeFactor * (cloudConfig.maxScale - cloudConfig.minScale);
      final f = (p.x + phase * p.speedScale) % 1.0;
      final cx = f * (size.width + 260) - 130;
      final cy =
          (p.yLane / 0.28).clamp(0.0, 1.0) * cloudConfig.maxYFraction * size.height;
      final w = 136.0 * scale;
      final h = 42.0 * scale;

      final sprite = cloudSprites[p.variant];
      if (sprite != null) {
        cloudPaint.colorFilter = ColorFilter.mode(cloudColor, BlendMode.srcIn);
        cloudPaint.color = const Color(0xFFFFFFFF);
        canvas.drawImageRect(
          sprite,
          Rect.fromLTWH(
            0,
            0,
            sprite.width.toDouble(),
            sprite.height.toDouble(),
          ),
          Rect.fromCenter(center: Offset(cx, cy), width: w, height: h * 1.4),
          cloudPaint,
        );
      } else {
        cloudPaint.colorFilter = null;
        cloudPaint.color = cloudColor;
        _drawCloudBlobs(canvas, cloudPaint, cx, cy, w, h, p.variant);
      }
    }
  }

  void _paintRain(Canvas canvas, Size size, double weight) {
    final phase = rainPhaseReader();
    final count = math.min(rainConfig.rainCount, pool.length);
    final baseAlpha = (rainConfig.rainAlpha * weight).clamp(0.0, 1.0);
    final minLen = rainConfig.rainMinLen;
    final lenSpan = rainConfig.rainMaxLen - minLen;
    final avgLen = minLen + lenSpan * 0.5;
    final slope = avgLen > 0 ? rainConfig.rainSlantDx / avgLen : 0.0;
    final wrapWidth = size.width + 32.0;

    for (var i = 0; i < count; i++) {
      final p = pool[i];
      // Depth parallax: near drops (depth -> 1) are longer, faster, and crisper.
      final depth = p.sizeFactor;
      final len = minLen + depth * lenSpan;
      final dropDx = len * slope;
      final speed = p.speedScale * (0.76 + depth * 0.48);
      final t = (p.phase + phase * speed) % 1.0;
      final y = t * (size.height + len) - len;
      final rawX = p.x * size.width + (y + len) * slope;
      final x = slope == 0.0
          ? p.x * size.width
          : (((rawX + 16.0) % wrapWidth + wrapWidth) % wrapWidth) - 16.0;

      rainPaint
        ..color = const Color(0xFFC2CEE0).withValues(
          alpha: (baseAlpha * (0.50 + depth * 0.50)).clamp(0.0, 1.0),
        )
        ..strokeWidth = rainConfig.rainStrokeWidth * (0.75 + depth * 0.35);
      canvas.drawLine(Offset(x, y), Offset(x + dropDx, y + len), rainPaint);
    }
  }

  void _paintSnow(Canvas canvas, Size size, double weight) {
    final phase = snowPhaseReader();
    final count = math.min(snowConfig.snowCount, pool.length);
    final startIdx = isSleet ? kMaxEffectParticles - count : 0;

    snowPaint.color = Colors.white.withValues(
      alpha: (snowConfig.snowAlpha * weight).clamp(0.0, 1.0),
    );
    final minR = snowConfig.snowMinRadius;
    final rSpan = snowConfig.snowMaxRadius - minR;
    final drift = snowConfig.snowDrift;

    for (var i = 0; i < count; i++) {
      final p = pool[startIdx + i];
      final radius = minR + p.sizeFactor * rSpan;
      final t = (p.phase + phase * p.speedScale) % 1.0;
      final y = t * (size.height + 16) - 8;
      final wobble = math.sin((t * math.pi * 2) + p.wobbleSeed) * drift * size.width;
      final x = p.x * size.width + wobble;
      canvas.drawCircle(Offset(x, y), radius, snowPaint);
    }
  }

  void _paintAtmosphere(Canvas canvas, Size size) {
    if (atmosphere.dustAlpha > 0) {
      atmospherePaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          atmosphere.dustColor.withValues(alpha: atmosphere.dustAlpha),
          atmosphere.dustColor.withValues(alpha: atmosphere.dustAlpha * 0.55),
          atmosphere.dustColor.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 0.85],
      ).createShader(Offset.zero & size);
      canvas.drawRect(Offset.zero & size, atmospherePaint);
      atmospherePaint.shader = null;
    }

    if (atmosphere.fogAlpha > 0) {
      final veilTop = size.height * 0.45;
      final veilRect = Rect.fromLTRB(0, veilTop, size.width, size.height);
      atmospherePaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          atmosphere.fogColor.withValues(alpha: 0.0),
          atmosphere.fogColor.withValues(alpha: atmosphere.fogAlpha * 0.72),
          atmosphere.fogColor.withValues(alpha: atmosphere.fogAlpha),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(veilRect);
      canvas.drawRect(veilRect, atmospherePaint);
      atmospherePaint.shader = null;
    }
  }

  void _paintLightning(Canvas canvas, Size size) {
    final alpha = lightningAlphaReader();
    if (alpha <= 0.001) return;

    final skyRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.55);
    final origin = Offset(size.width * lightningXReader(), size.height * 0.14);
    flashPaint.shader = RadialGradient(
      center: Alignment(
        (origin.dx / size.width) * 2 - 1,
        (origin.dy / (size.height * 0.55)) * 2 - 1,
      ),
      radius: 1.15,
      colors: [
        const Color(0xFFE8F0FF).withValues(alpha: alpha),
        const Color(0xFFB7CCFF).withValues(alpha: alpha * 0.45),
        const Color(0xFFB7CCFF).withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.45, 1.0],
    ).createShader(skyRect);
    canvas.drawRect(skyRect, flashPaint);
    flashPaint.shader = null;
  }

  @override
  bool shouldRepaint(covariant _WeatherEffectPainter old) =>
      old.cloudConfig != cloudConfig ||
      old.rainConfig != rainConfig ||
      old.snowConfig != snowConfig ||
      old.atmosphere != atmosphere ||
      old.isSleet != isSleet;
}
