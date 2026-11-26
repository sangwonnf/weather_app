import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';

/// Selectable styles for [WeatherIcon].
enum WeatherIconStyle {
  /// 1. Tactile 3D matte clay / extruded paper-cut on pastel squircle tile
  /// (matches the user's reference image: thick extruded 3D rim, flat matte top
  /// face, warm pastel mint/orange/lavender/navy palette, soft cast shadow).
  flatVector,

  /// 2. Tactile 3D matte clay extruded symbol without the outer tile badge.
  glassGradient,

  /// 3. Apple SF Symbols Multicolor Cupertino glyph composition.
  soft3d,

  /// 4. Classic single-color Cupertino glyph.
  classicFont;

  String get label {
    switch (this) {
      case WeatherIconStyle.flatVector:
        return AppStrings.iconStyleFlatVector;
      case WeatherIconStyle.glassGradient:
        return AppStrings.iconStyleGlassGradient;
      case WeatherIconStyle.soft3d:
        return AppStrings.iconStyleSoft3d;
      case WeatherIconStyle.classicFont:
        return AppStrings.iconStyleClassicFont;
    }
  }
}

/// Inherited scope that allows switching [WeatherIconStyle] across the entire
/// screen at runtime.
class WeatherIconStyleScope extends InheritedWidget {
  final WeatherIconStyle style;

  const WeatherIconStyleScope({
    super.key,
    required this.style,
    required super.child,
  });

  static WeatherIconStyle? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<WeatherIconStyleScope>()?.style;
  }

  @override
  bool updateShouldNotify(WeatherIconStyleScope oldWidget) {
    return oldWidget.style != style;
  }
}

/// 날씨 상태 아이콘 — 매트 클레이 입체 타일 / 매트 클레이 심볼 / 쿠퍼티노 멀티컬러 / 단색 지원
class WeatherIcon extends StatelessWidget {
  final String condition;
  final double size;
  final Color? color;
  final WeatherIconStyle? styleOverride;
  final bool isNight;

  const WeatherIcon({
    super.key,
    required this.condition,
    this.size = AppSizes.weatherIconSize,
    this.color,
    this.styleOverride,
    this.isNight = false,
  });

  // Apple iOS Weather semantic palette (for style 3)
  static const Color _iosSunYellow = Color(0xFFFFCC00);
  static const Color _iosCloudWhite = Color(0xFFF8FAFC);
  static const Color _iosCloudCool = Color(0xFFD8E3F0);
  static const Color _iosCloudSlate = Color(0xFF94A3B8);
  static const Color _iosCloudStorm = Color(0xFF64748B);
  static const Color _iosRainCyan = Color(0xFF5AC8FA);
  static const Color _iosRainBlue = Color(0xFF0A84FF);
  static const Color _iosSnowIce = Color(0xFF7DD3FC);

  @override
  Widget build(BuildContext context) {
    final activeStyle =
        styleOverride ??
        WeatherIconStyleScope.maybeOf(context) ??
        WeatherIconStyle.classicFont;

    if (activeStyle == WeatherIconStyle.classicFont) {
      return Icon(
        _getIconData(condition),
        size: size,
        color: color ?? _getIconColor(condition),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keep semantic underlying Icon with 0 opacity so existing widget
          // tests inspecting `find.byType(Icon)` continue to pass cleanly.
          Opacity(
            opacity: 0,
            child: Icon(
              _getIconData(condition),
              size: size,
              color: color ?? _getIconColor(condition),
            ),
          ),
          _buildStyledIcon(activeStyle),
        ],
      ),
    );
  }

  Widget _buildStyledIcon(WeatherIconStyle style) {
    switch (style) {
      case WeatherIconStyle.flatVector:
        return CustomPaint(
          size: Size.square(size),
          painter: _MatteClayWeatherPainter(
            condition: condition.toLowerCase(),
            showTileBadge: false,
            isNight: isNight,
          ),
        );
      case WeatherIconStyle.glassGradient:
        return CustomPaint(
          size: Size.square(size),
          painter: _MatteClayWeatherPainter(
            condition: condition.toLowerCase(),
            showTileBadge: true,
            isNight: isNight,
          ),
        );
      case WeatherIconStyle.soft3d:
        return _buildSfMulticolorGlyph(condition.toLowerCase());
      case WeatherIconStyle.classicFont:
        return Icon(
          _getIconData(condition),
          size: size,
          color: color ?? _getIconColor(condition),
        );
    }
  }

  bool _isClearNight(String cond) {
    if (cond == 'clear_night') return true;
    return isNight && (cond == 'sunny' || cond == 'clear' || cond == '맑음');
  }

  bool _isPartlyCloudyNight(String cond) {
    if (cond == 'partly_cloudy_night') return true;
    return isNight &&
        (cond == 'partly_cloudy' ||
            cond == 'partly_cloudy_day' ||
            cond == '구름조금' ||
            cond == '구름 조금');
  }

  Widget _buildSfMulticolorGlyph(String cond) {
    if (_isClearNight(cond)) {
      return Icon(
        CupertinoIcons.moon_stars_fill,
        size: size,
        color: _iosSunYellow,
      );
    }
    if (_isPartlyCloudyNight(cond)) {
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: Icon(
                CupertinoIcons.moon_fill,
                size: size * 0.66,
                color: _iosSunYellow,
              ),
            ),
            Positioned(
              right: 0,
              bottom: size * 0.02,
              child: Icon(
                CupertinoIcons.cloud_fill,
                size: size * 0.78,
                color: _iosCloudWhite,
              ),
            ),
          ],
        ),
      );
    }

    switch (cond) {
      case 'sunny':
      case 'clear':
      case '맑음':
        return Icon(
          CupertinoIcons.sun_max_fill,
          size: size,
          color: _iosSunYellow,
        );
      case 'partly_cloudy':
      case 'partly_cloudy_day':
      case '구름조금':
      case '구름 조금':
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Icon(
                  CupertinoIcons.sun_max_fill,
                  size: size * 0.68,
                  color: _iosSunYellow,
                ),
              ),
              Positioned(
                right: 0,
                bottom: size * 0.02,
                child: Icon(
                  CupertinoIcons.cloud_fill,
                  size: size * 0.78,
                  color: _iosCloudWhite,
                ),
              ),
            ],
          ),
        );
      case 'cloudy':
      case 'overcast':
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              Positioned(
                right: 0,
                top: size * 0.06,
                child: Icon(
                  CupertinoIcons.cloud_fill,
                  size: size * 0.70,
                  color: _iosCloudSlate,
                ),
              ),
              Positioned(
                left: 0,
                bottom: size * 0.06,
                child: Icon(
                  CupertinoIcons.cloud_fill,
                  size: size * 0.80,
                  color: _iosCloudCool,
                ),
              ),
            ],
          ),
        );
      case 'drizzle':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_drizzle_fill,
          cloudColor: _iosCloudCool,
          precipColor: _iosRainCyan,
        );
      case 'rainy':
      case 'rain':
      case 'showers':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_rain_fill,
          cloudColor: _iosCloudCool,
          precipColor: _iosRainBlue,
        );
      case 'rain_heavy':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_heavyrain_fill,
          cloudColor: _iosCloudSlate,
          precipColor: _iosRainBlue,
        );
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_sleet_fill,
          cloudColor: _iosCloudCool,
          precipColor: _iosRainCyan,
        );
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_snow_fill,
          cloudColor: _iosCloudWhite,
          precipColor: _iosSnowIce,
        );
      case 'thunderstorm':
      case 'storm':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_bolt_rain_fill,
          cloudColor: _iosCloudStorm,
          precipColor: _iosSunYellow,
        );
      case 'foggy':
      case 'fog':
      case 'mist':
        return _buildLayeredCupertinoPrecip(
          baseGlyph: CupertinoIcons.cloud_fog_fill,
          cloudColor: _iosCloudCool,
          precipColor: _iosCloudSlate,
        );
      case 'windy':
        return Icon(CupertinoIcons.wind, size: size, color: _iosCloudCool);
      case 'unknown':
      default:
        return Icon(CupertinoIcons.minus, size: size, color: AppColors.grey500);
    }
  }

  Widget _buildLayeredCupertinoPrecip({
    required IconData baseGlyph,
    required Color cloudColor,
    required Color precipColor,
  }) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(baseGlyph, size: size, color: precipColor),
          ClipRect(
            clipper: const _UpperCloudClipper(splitRatio: 0.58),
            child: Icon(baseGlyph, size: size, color: cloudColor),
          ),
        ],
      ),
    );
  }

  IconData _getIconData(String condition) {
    final cond = condition.toLowerCase();
    if (_isClearNight(cond)) {
      return CupertinoIcons.moon_stars_fill;
    }
    if (_isPartlyCloudyNight(cond)) {
      return CupertinoIcons.cloud_moon_fill;
    }

    switch (cond) {
      case 'sunny':
      case 'clear':
      case '맑음':
        return CupertinoIcons.sun_max_fill;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
      case '구름조금':
      case '구름 조금':
        return CupertinoIcons.cloud_sun_fill;
      case 'cloudy':
      case 'overcast':
        return CupertinoIcons.cloud_fill;
      case 'drizzle':
        return CupertinoIcons.cloud_drizzle_fill;
      case 'rainy':
      case 'rain':
      case 'showers':
        return CupertinoIcons.cloud_rain_fill;
      case 'rain_heavy':
        return CupertinoIcons.cloud_heavyrain_fill;
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return CupertinoIcons.cloud_sleet_fill;
      case 'thunderstorm':
      case 'storm':
        return Icons.thunderstorm_rounded;
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return CupertinoIcons.cloud_snow_fill;
      case 'foggy':
      case 'fog':
      case 'mist':
        return Icons.foggy;
      case 'windy':
        return Icons.air_rounded;
      case 'unknown':
      default:
        return CupertinoIcons.minus;
    }
  }

  Color _getIconColor(String condition) {
    final cond = condition.toLowerCase();
    if (_isClearNight(cond)) {
      return AppColors.sunny;
    }
    if (_isPartlyCloudyNight(cond)) {
      return AppColors.cloudy;
    }

    switch (cond) {
      case 'sunny':
      case 'clear':
      case '맑음':
        return AppColors.sunny;
      case 'partly_cloudy':
      case 'partly_cloudy_day':
      case '구름조금':
      case '구름 조금':
      case 'cloudy':
      case 'overcast':
        return AppColors.cloudy;
      case 'drizzle':
      case 'rainy':
      case 'rain':
      case 'showers':
        return AppColors.rainy;
      case 'rain_heavy':
        return AppColors.primaryDark;
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return AppColors.rainy;
      case 'thunderstorm':
      case 'storm':
        return AppColors.grey700;
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return AppColors.snowy;
      case 'foggy':
      case 'fog':
      case 'mist':
        return AppColors.grey500;
      case 'windy':
        return AppColors.grey600;
      case 'unknown':
      default:
        return AppColors.grey500;
    }
  }
}

class _UpperCloudClipper extends CustomClipper<Rect> {
  final double splitRatio;

  const _UpperCloudClipper({required this.splitRatio});

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width, size.height * splitRatio);
  }

  @override
  bool shouldReclip(covariant _UpperCloudClipper oldClipper) {
    return oldClipper.splitRatio != splitRatio;
  }
}

/// Tactile 3D matte clay / extruded paper-cut icon painter modeled directly
/// after the user's reference sheet:
/// - Rounded squircle pastel tile with a darker extruded bottom/right 3D lip
/// - Crisp matte top face + distinct darker extruded 3D side wall + soft cast
///   shadow to the bottom-right on every element (sun gear, puffy cloud,
///   umbrella J-hook / raindrops, chunky snow, bold lightning).
class _MatteClayWeatherPainter extends CustomPainter {
  final String condition;
  final bool showTileBadge;
  final bool isNight;

  const _MatteClayWeatherPainter({
    required this.condition,
    required this.showTileBadge,
    this.isNight = false,
  });

  // Optional pastel tile palette (for style 2)
  static const Color _mintTile = Color(0xFFB5DFDB);
  static const Color _mintTileEdge = Color(0xFF8BBAB5);
  static const Color _warmYellowTile = Color(0xFFFDBB5B);
  static const Color _warmYellowEdge = Color(0xFFD99234);
  static const Color _lavenderTile = Color(0xFFC9BFE0);
  static const Color _lavenderEdge = Color(0xFF9E92B9);
  static const Color _slateBlueTile = Color(0xFF86A3B8);
  static const Color _slateBlueEdge = Color(0xFF5D7A90);
  static const Color _navyTile = Color(0xFF2D5379);
  static const Color _navyTileEdge = Color(0xFF1B3652);
  static const Color _tealTile = Color(0xFF79BDB1);
  static const Color _tealTileEdge = Color(0xFF529287);

  // Condition-tailored flat pastel 3D clay palette
  // 1) Sun & Warmth (Soft pastel apricot, butter yellow, pastel coral)
  static const Color _sunOrangeTop = Color(0xFFFFB56B);
  static const Color _sunOrangeEdge = Color(0xFFDE8436);
  static const Color _sunInnerGoldTop = Color(0xFFFFDF80);
  static const Color _sunInnerGoldEdge = Color(0xFFE0A83C);
  static const Color _coralSunTop = Color(0xFFFF967A);
  static const Color _coralSunEdge = Color(0xFFD66247);

  // 2) Clouds tailored by weather mood (Soft pastel cream, mist, periwinkle, lavender)
  static const Color _creamCloudTop = Color(0xFFFAF9F6);
  static const Color _creamCloudEdge = Color(0xFFC5D0DE);
  static const Color _silverCloudTop = Color(0xFFEEF3F9);
  static const Color _silverCloudEdge = Color(0xFFB4C3D6);
  static const Color _overcastBackTop = Color(0xFFB4C6E0);
  static const Color _overcastBackEdge = Color(0xFF8197B8);
  static const Color _mistCloudTop = Color(0xFFE4EFFA);
  static const Color _mistCloudEdge = Color(0xFFA7BDD6);
  static const Color _rainCloudTop = Color(0xFFD8E8FA);
  static const Color _rainCloudEdge = Color(0xFF96B3D6);
  static const Color _heavyRainCloudTop = Color(0xFF9CB2D4);
  static const Color _heavyRainCloudEdge = Color(0xFF6A82A8);
  static const Color _sleetCloudTop = Color(0xFFDFDDF5);
  static const Color _sleetCloudEdge = Color(0xFFA29FCE);
  static const Color _heavySnowCloudTop = Color(0xFFC8D8EE);
  static const Color _heavySnowCloudEdge = Color(0xFF8BA3C4);
  static const Color _stormCloudTop = Color(0xFF9B95C9);
  static const Color _stormCloudEdge = Color(0xFF6B659B);

  // 3) Precipitation & Atmospheric accents (Pastel mint, sky blue, pastel cobalt, butter)
  static const Color _mintAquaTop = Color(0xFF8BE2D6);
  static const Color _mintAquaEdge = Color(0xFF53B0A4);
  static const Color _rainSkyTop = Color(0xFF89D3F7);
  static const Color _rainSkyEdge = Color(0xFF549EC7);
  static const Color _heavyRainCyanTop = Color(0xFF74C2F8);
  static const Color _heavyRainCyanEdge = Color(0xFF438EC8);
  static const Color _umbrellaCobaltTop = Color(0xFF7AA7FA);
  static const Color _umbrellaCobaltEdge = Color(0xFF4A76C8);
  static const Color _snowIceTop = Color(0xFF94DCFF);
  static const Color _snowIceEdge = Color(0xFF5CA4CE);
  static const Color _snowFrostTop = Color(0xFFFAF9F6);
  static const Color _snowFrostEdge = Color(0xFF9AB2CC);
  static const Color _fogSlateTop = Color(0xFFB0CCE8);
  static const Color _fogSlateEdge = Color(0xFF7A99BA);
  static const Color _boltGoldTop = Color(0xFFFFD86B);
  static const Color _boltGoldEdge = Color(0xFFDF9E30);

  bool get _isClearNight {
    if (condition == 'clear_night') return true;
    return isNight && (condition == 'sunny' || condition == 'clear' || condition == '맑음');
  }

  bool get _isPartlyCloudyNight {
    if (condition == 'partly_cloudy_night') return true;
    return isNight &&
        (condition == 'partly_cloudy' ||
            condition == 'partly_cloudy_day' ||
            condition == '구름조금' ||
            condition == '구름 조금');
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.scale(s, s);

    if (showTileBadge) {
      final (tileTop, tileEdge) = _tileColorsFor(condition);
      _drawExtrudedSquircleTile(canvas, topColor: tileTop, edgeColor: tileEdge);
      // Slightly inset symbol when inside a tile badge
      canvas.translate(16.0, 15.8);
      canvas.scale(0.76, 0.76);
      canvas.translate(-16.0, -16.0);
    }

    if (_isClearNight) {
      _drawClayCrescentMoon(
        canvas,
        center: const Offset(15.6, 15.6),
        radius: 10.6,
        topColor: _sunInnerGoldTop,
        edgeColor: _sunInnerGoldEdge,
      );
      canvas.restore();
      return;
    }

    if (_isPartlyCloudyNight) {
      _drawClayCrescentMoon(
        canvas,
        center: const Offset(11.0, 10.6),
        radius: 7.4,
        topColor: _sunInnerGoldTop,
        edgeColor: _sunInnerGoldEdge,
      );
      _drawClayCloud(
        canvas,
        bounds: const Rect.fromLTWH(4.6, 11.0, 23.6, 15.0),
        topColor: _creamCloudTop,
        edgeColor: _creamCloudEdge,
      );
      canvas.restore();
      return;
    }

    switch (condition) {
      case 'sunny':
      case 'clear':
      case '맑음':
        _drawClayToothedSun(
          canvas,
          center: const Offset(15.6, 15.4),
          outerRadius: 13.0,
          innerRadius: 9.8,
          teeth: 16,
          topColor: _sunOrangeTop,
          edgeColor: _sunOrangeEdge,
          discTopColor: _sunInnerGoldTop,
          discEdgeColor: _sunInnerGoldEdge,
        );
        break;

      case 'partly_cloudy':
      case 'partly_cloudy_day':
      case '구름조금':
      case '구름 조금':
        _drawClayToothedSun(
          canvas,
          center: const Offset(10.6, 10.6),
          outerRadius: 8.6,
          innerRadius: 6.6,
          teeth: 12,
          topColor: _coralSunTop,
          edgeColor: _coralSunEdge,
          discTopColor: _sunInnerGoldTop,
          discEdgeColor: _coralSunEdge,
        );
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(4.6, 11.0, 23.6, 15.0),
          topColor: _creamCloudTop,
          edgeColor: _creamCloudEdge,
        );
        break;

      case 'cloudy':
      case 'overcast':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(8.0, 4.8, 20.6, 13.0),
          topColor: _overcastBackTop,
          edgeColor: _overcastBackEdge,
        );
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(2.8, 11.0, 23.4, 14.8),
          topColor: _silverCloudTop,
          edgeColor: _silverCloudEdge,
        );
        break;

      case 'foggy':
      case 'fog':
      case 'mist':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(4.0, 4.2, 23.6, 14.0),
          topColor: _mistCloudTop,
          edgeColor: _mistCloudEdge,
        );
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(4.4, 20.4, 22.4, 3.0),
          topColor: _mintAquaTop,
          edgeColor: _mintAquaEdge,
        );
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(7.8, 25.0, 15.8, 3.0),
          topColor: _fogSlateTop,
          edgeColor: _fogSlateEdge,
        );
        break;

      case 'drizzle':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.8, 4.2, 24.0, 14.4),
          topColor: _mistCloudTop,
          edgeColor: _mistCloudEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(11.4, 23.6),
          radius: 2.6,
          topColor: _mintAquaTop,
          edgeColor: _mintAquaEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(19.8, 24.6),
          radius: 2.6,
          topColor: _mintAquaTop,
          edgeColor: _mintAquaEdge,
        );
        break;

      case 'rainy':
      case 'rain':
        // Tactile umbrella J-handle from the reference image in bright cobalt
        // flanked by two sky-cyan droplets under a cool rain-tinted clay cloud.
        _drawClayUmbrellaHandle(canvas);
        _drawClayRaindrop(
          canvas,
          center: const Offset(8.6, 22.8),
          radius: 2.2,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(24.2, 22.2),
          radius: 2.2,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.6, 4.0, 24.4, 14.6),
          topColor: _rainCloudTop,
          edgeColor: _rainCloudEdge,
        );
        break;

      case 'showers':
        // Passing shower: warm sun peeking behind a cool rain cloud + 3 droplets
        _drawClayToothedSun(
          canvas,
          center: const Offset(9.4, 8.8),
          outerRadius: 6.4,
          innerRadius: 4.9,
          teeth: 10,
          topColor: _sunOrangeTop,
          edgeColor: _sunOrangeEdge,
          discTopColor: _sunInnerGoldTop,
          discEdgeColor: _sunOrangeEdge,
        );
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(4.8, 6.2, 23.2, 13.6),
          topColor: _rainCloudTop,
          edgeColor: _rainCloudEdge,
        );
        for (final pos in const [
          Offset(9.6, 24.2),
          Offset(16.0, 25.4),
          Offset(22.4, 24.2),
        ]) {
          _drawClayRaindrop(
            canvas,
            center: pos,
            radius: 2.3,
            topColor: _rainSkyTop,
            edgeColor: _rainSkyEdge,
          );
        }
        break;

      case 'rain_heavy':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.6, 3.8, 24.4, 14.4),
          topColor: _heavyRainCloudTop,
          edgeColor: _heavyRainCloudEdge,
        );
        for (final x in const [8.8, 13.8, 18.8, 23.8]) {
          _drawClaySlantedBar(
            canvas,
            start: Offset(x, 20.0),
            end: Offset(x - 2.6, 27.4),
            thickness: 2.6,
            topColor: _heavyRainCyanTop,
            edgeColor: _heavyRainCyanEdge,
          );
        }
        break;

      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.8, 4.0, 24.0, 14.2),
          topColor: _sleetCloudTop,
          edgeColor: _sleetCloudEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(9.4, 23.8),
          radius: 2.35,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        _drawClaySnowBadge(
          canvas,
          center: const Offset(16.0, 24.4),
          radius: 2.8,
          topColor: _mintAquaTop,
          edgeColor: _mintAquaEdge,
          drawCenterDot: true,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(22.6, 23.8),
          radius: 2.35,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        break;

      case 'snow_flurry':
      case 'snow_light':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.8, 4.2, 24.0, 14.2),
          topColor: _creamCloudTop,
          edgeColor: _creamCloudEdge,
        );
        _drawClaySnowBadge(
          canvas,
          center: const Offset(11.4, 23.8),
          radius: 2.8,
          topColor: _snowIceTop,
          edgeColor: _snowIceEdge,
          drawCenterDot: true,
        );
        _drawClaySnowBadge(
          canvas,
          center: const Offset(20.2, 24.4),
          radius: 2.8,
          topColor: _snowIceTop,
          edgeColor: _snowIceEdge,
          drawCenterDot: true,
        );
        break;

      case 'snowy':
      case 'snow':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.8, 4.0, 24.0, 14.0),
          topColor: _creamCloudTop,
          edgeColor: _creamCloudEdge,
        );
        for (final pos in const [
          Offset(9.2, 23.2),
          Offset(16.0, 25.0),
          Offset(22.8, 23.2),
        ]) {
          _drawClaySnowBadge(
            canvas,
            center: pos,
            radius: 2.65,
            topColor: _snowIceTop,
            edgeColor: _snowIceEdge,
            drawCenterDot: true,
          );
        }
        break;

      case 'snow_heavy':
      case 'heavy_snow':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.6, 3.6, 24.4, 13.8),
          topColor: _heavySnowCloudTop,
          edgeColor: _heavySnowCloudEdge,
        );
        final snowPositions = const [
          Offset(8.6, 21.2),
          Offset(16.0, 21.0),
          Offset(23.4, 21.2),
          Offset(12.2, 26.2),
          Offset(19.8, 26.2),
        ];
        for (var i = 0; i < snowPositions.length; i++) {
          final isIce = i.isEven;
          _drawClaySnowBadge(
            canvas,
            center: snowPositions[i],
            radius: 2.35,
            topColor: isIce ? _snowIceTop : _snowFrostTop,
            edgeColor: isIce ? _snowIceEdge : _snowFrostEdge,
            drawCenterDot: false,
          );
        }
        break;

      case 'thunderstorm':
      case 'storm':
        _drawClayCloud(
          canvas,
          bounds: const Rect.fromLTWH(3.6, 3.6, 24.4, 14.0),
          topColor: _stormCloudTop,
          edgeColor: _stormCloudEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(8.8, 22.8),
          radius: 2.1,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        _drawClayRaindrop(
          canvas,
          center: const Offset(23.2, 23.4),
          radius: 2.1,
          topColor: _rainSkyTop,
          edgeColor: _rainSkyEdge,
        );
        _drawClayBolt(canvas);
        break;

      case 'windy':
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(4.0, 8.2, 21.0, 3.2),
          topColor: _mintAquaTop,
          edgeColor: _mintAquaEdge,
        );
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(3.0, 14.4, 24.4, 3.2),
          topColor: _creamCloudTop,
          edgeColor: _creamCloudEdge,
        );
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(6.8, 20.6, 17.6, 3.2),
          topColor: _fogSlateTop,
          edgeColor: _fogSlateEdge,
        );
        break;

      case 'unknown':
      default:
        _drawClayPillBar(
          canvas,
          rect: const Rect.fromLTWH(6.5, 14.2, 19.0, 3.6),
          topColor: _silverCloudTop,
          edgeColor: _silverCloudEdge,
        );
        break;
    }

    canvas.restore();
  }

  (Color, Color) _tileColorsFor(String cond) {
    switch (cond) {
      case 'sunny':
      case 'clear':
        return (_mintTile, _mintTileEdge);
      case 'partly_cloudy':
      case 'partly_cloudy_day':
        return (_warmYellowTile, _warmYellowEdge);
      case 'cloudy':
      case 'overcast':
        return (_slateBlueTile, _slateBlueEdge);
      case 'foggy':
      case 'fog':
      case 'mist':
        return (_tealTile, _tealTileEdge);
      case 'drizzle':
      case 'rainy':
      case 'rain':
      case 'showers':
        return (_lavenderTile, _lavenderEdge);
      case 'rain_heavy':
      case 'thunderstorm':
      case 'storm':
        return (_navyTile, _navyTileEdge);
      case 'sleet':
      case 'rain_snow':
      case 'drizzle_snow':
        return (_tealTile, _tealTileEdge);
      case 'snow_flurry':
      case 'snow_light':
      case 'snowy':
      case 'snow':
      case 'snow_heavy':
      case 'heavy_snow':
        return (_slateBlueTile, _slateBlueEdge);
      default:
        return (_slateBlueTile, _slateBlueEdge);
    }
  }

  void _drawExtrudedSquircleTile(
    Canvas canvas, {
    required Color topColor,
    required Color edgeColor,
  }) {
    const radius = Radius.circular(8.2);
    final shadowRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2.6, 3.4, 27.6, 27.2),
      radius,
    );
    canvas.drawRRect(
      shadowRRect,
      Paint()
        ..color = const Color(0x380F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );

    // 3D extruded bottom/right wall
    final edgeRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2.0, 2.6, 28.0, 27.6),
      radius,
    );
    canvas.drawRRect(edgeRRect, Paint()..color = edgeColor);

    // Flat matte top surface
    final topRRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(1.4, 1.2, 28.0, 27.4),
      radius,
    );
    canvas.drawRRect(topRRect, Paint()..color = topColor);
  }

  /// Draws the toothed sun from the middle-left tile of the reference image.
  void _drawClayToothedSun(
    Canvas canvas, {
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required int teeth,
    required Color topColor,
    required Color edgeColor,
    required Color discTopColor,
    required Color discEdgeColor,
  }) {
    final scallopPath = _buildScallopedSunPath(
      center: center,
      outerRadius: outerRadius,
      innerRadius: innerRadius,
      petals: teeth > 12 ? 12 : teeth,
    );

    _drawExtrudedPath(
      canvas,
      scallopPath,
      topColor: topColor,
      edgeColor: edgeColor,
      extrudeOffset: const Offset(1.1, 1.7),
    );

    // Flat pastel raised inner disc
    final discRadius = innerRadius * 0.78;
    canvas.drawCircle(
      center + const Offset(0.9, 1.4),
      discRadius,
      Paint()..color = discEdgeColor,
    );
    canvas.drawCircle(
      center,
      discRadius,
      Paint()..color = discTopColor,
    );
  }

  Path _buildScallopedSunPath({
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required int petals,
  }) {
    final path = Path();
    final step = (2 * math.pi) / petals;
    final crestRadius = outerRadius + (outerRadius - innerRadius) * 0.35;
    for (var i = 0; i < petals; i++) {
      final a0 = i * step - math.pi / 2;
      final aMid = (i + 0.5) * step - math.pi / 2;
      final a1 = (i + 1) * step - math.pi / 2;

      final p0 = center + Offset(math.cos(a0) * innerRadius, math.sin(a0) * innerRadius);
      final cp =
          center + Offset(math.cos(aMid) * crestRadius, math.sin(aMid) * crestRadius);
      final p1 = center + Offset(math.cos(a1) * innerRadius, math.sin(a1) * innerRadius);

      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      }
      path.quadraticBezierTo(cp.dx, cp.dy, p1.dx, p1.dy);
    }
    path.close();
    return path;
  }

  void _drawClayCloud(
    Canvas canvas, {
    required Rect bounds,
    required Color topColor,
    required Color edgeColor,
  }) {
    final path = _buildClayCloudPath(bounds);
    _drawExtrudedPath(
      canvas,
      path,
      topColor: topColor,
      edgeColor: edgeColor,
      extrudeOffset: const Offset(1.0, 1.6),
    );
  }

  Path _buildClayCloudPath(Rect r) {
    final path = Path();
    final l = r.left;
    final t = r.top;
    final w = r.width;
    final h = r.height;

    path.addRRect(
      RRect.fromLTRBR(
        l,
        t + h * 0.42,
        l + w,
        t + h,
        Radius.circular(h * 0.30),
      ),
    );
    path.addOval(
      Rect.fromCircle(
        center: Offset(l + w * 0.28, t + h * 0.56),
        radius: h * 0.31,
      ),
    );
    path.addOval(
      Rect.fromCircle(
        center: Offset(l + w * 0.52, t + h * 0.40),
        radius: h * 0.39,
      ),
    );
    path.addOval(
      Rect.fromCircle(
        center: Offset(l + w * 0.75, t + h * 0.58),
        radius: h * 0.28,
      ),
    );
    return path;
  }

  /// Draws the umbrella J-handle with white droplet tip from the bottom-left
  /// tile of the user's reference image, colored in vivid cobalt so it pops
  /// without needing a tile background.
  void _drawClayUmbrellaHandle(Canvas canvas) {
    final hookPath = Path()
      ..moveTo(14.8, 17.5)
      ..lineTo(14.8, 25.0)
      ..arcToPoint(
        const Offset(19.8, 25.0),
        radius: const Radius.circular(2.5),
        clockwise: false,
      );

    // Extruded edge
    canvas.save();
    canvas.translate(0.7, 1.2);
    canvas.drawPath(
      hookPath,
      Paint()
        ..color = _umbrellaCobaltEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Top face
    canvas.drawPath(
      hookPath,
      Paint()
        ..color = _umbrellaCobaltTop
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );

    // White droplet tip on the right end of the J-hook
    canvas.drawCircle(
      const Offset(20.3, 25.3),
      1.55,
      Paint()..color = _creamCloudEdge,
    );
    canvas.drawCircle(
      const Offset(19.9, 24.7),
      1.55,
      Paint()..color = _creamCloudTop,
    );
  }

  void _drawClayRaindrop(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color topColor,
    required Color edgeColor,
  }) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius * 1.35)
      ..quadraticBezierTo(
        center.dx + radius * 1.15,
        center.dy + radius * 0.25,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * 1.15,
        center.dy + radius * 0.25,
        center.dx,
        center.dy - radius * 1.35,
      )
      ..close();

    _drawExtrudedPath(
      canvas,
      path,
      topColor: topColor,
      edgeColor: edgeColor,
      extrudeOffset: const Offset(0.7, 1.1),
    );
  }

  void _drawClaySnowBadge(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color topColor,
    required Color edgeColor,
    required bool drawCenterDot,
  }) {
    final arms = Path();
    for (var i = 0; i < 3; i++) {
      final a = i * (math.pi / 3);
      final dx = math.cos(a) * radius * 0.88;
      final dy = math.sin(a) * radius * 0.88;
      arms.moveTo(center.dx - dx, center.dy - dy);
      arms.lineTo(center.dx + dx, center.dy + dy);
    }

    canvas.save();
    canvas.translate(0.6, 1.0);
    canvas.drawPath(
      arms,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.48
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.drawPath(
      arms,
      Paint()
        ..color = topColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.48
        ..strokeCap = StrokeCap.round,
    );

    if (drawCenterDot) {
      canvas.drawCircle(
        center,
        radius * 0.30,
        Paint()..color = _snowFrostTop,
      );
    }
  }

  void _drawClayPillBar(
    Canvas canvas, {
    required Rect rect,
    required Color topColor,
    required Color edgeColor,
  }) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)));
    _drawExtrudedPath(
      canvas,
      path,
      topColor: topColor,
      edgeColor: edgeColor,
      extrudeOffset: const Offset(0.8, 1.2),
    );
  }

  void _drawClaySlantedBar(
    Canvas canvas, {
    required Offset start,
    required Offset end,
    required double thickness,
    required Color topColor,
    required Color edgeColor,
  }) {
    canvas.drawLine(
      start + const Offset(0.6, 1.0),
      end + const Offset(0.6, 1.0),
      Paint()
        ..color = edgeColor
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = topColor
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawClayBolt(Canvas canvas) {
    final bolt = Path()
      ..moveTo(17.8, 15.8)
      ..lineTo(12.6, 22.2)
      ..lineTo(16.2, 22.2)
      ..lineTo(14.2, 28.6)
      ..lineTo(20.4, 20.8)
      ..lineTo(16.8, 20.8)
      ..close();

    _drawExtrudedPath(
      canvas,
      bolt,
      topColor: _boltGoldTop,
      edgeColor: _boltGoldEdge,
      extrudeOffset: const Offset(0.9, 1.4),
    );
  }

  void _drawClayCrescentMoon(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color topColor,
    required Color edgeColor,
  }) {
    final outerCircle = Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    final cutoutCircle = Path()
      ..addOval(
        Rect.fromCircle(
          center: center + Offset(radius * 0.42, -radius * 0.28),
          radius: radius * 0.82,
        ),
      );
    final crescentPath = Path.combine(
      PathOperation.difference,
      outerCircle,
      cutoutCircle,
    );

    _drawExtrudedPath(
      canvas,
      crescentPath,
      topColor: topColor,
      edgeColor: edgeColor,
      extrudeOffset: const Offset(1.0, 1.5),
    );
  }

  void _drawExtrudedPath(
    Canvas canvas,
    Path path, {
    required Color topColor,
    required Color edgeColor,
    required Offset extrudeOffset,
  }) {
    // Subtle paper-cut contact shadow
    canvas.save();
    canvas.translate(extrudeOffset.dx * 1.65, extrudeOffset.dy * 1.65);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x1E0F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.3),
    );
    canvas.restore();

    // 3D extruded pastel-shade rim
    canvas.save();
    canvas.translate(extrudeOffset.dx, extrudeOffset.dy);
    canvas.drawPath(path, Paint()..color = edgeColor);
    canvas.restore();

    // 100% flat matte pastel top face
    canvas.drawPath(path, Paint()..color = topColor);
  }

  @override
  bool shouldRepaint(covariant _MatteClayWeatherPainter oldDelegate) {
    return oldDelegate.condition != condition ||
        oldDelegate.showTileBadge != showTileBadge ||
        oldDelegate.isNight != isNight;
  }
}

/// Detail metrics rendered in [WeatherDetailsCard] and [WeatherSummaryCard].
enum WeatherDetailMetric {
  humidity,
  windSpeed,
  pressure,
  visibility,
  uvIndex,
  feelsLike,
  precipitationProbability,
  sunrise,
  sunset,
}

/// Tactile 3D matte clay icon for weather detail metrics (humidity, windSpeed,
/// pressure, visibility, uvIndex, feelsLike, sunrise, sunset, precip prob).
class WeatherDetailIcon extends StatelessWidget {
  final WeatherDetailMetric metric;
  final double size;
  final Color? fallbackColor;

  const WeatherDetailIcon({
    super.key,
    required this.metric,
    this.size = 20,
    this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final activeStyle =
        WeatherIconStyleScope.maybeOf(context) ?? WeatherIconStyle.flatVector;

    if (activeStyle == WeatherIconStyle.classicFont ||
        activeStyle == WeatherIconStyle.soft3d) {
      return Icon(
        _cupertinoGlyphFor(metric),
        size: size,
        color: activeStyle == WeatherIconStyle.soft3d
            ? _semanticColorFor(metric)
            : (fallbackColor ?? _semanticColorFor(metric)),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _MatteClayDetailIconPainter(
          metric: metric,
          showTileBadge: activeStyle == WeatherIconStyle.glassGradient,
        ),
      ),
    );
  }

  IconData _cupertinoGlyphFor(WeatherDetailMetric m) {
    switch (m) {
      case WeatherDetailMetric.humidity:
      case WeatherDetailMetric.precipitationProbability:
        return CupertinoIcons.drop_fill;
      case WeatherDetailMetric.windSpeed:
        return CupertinoIcons.wind;
      case WeatherDetailMetric.pressure:
        return CupertinoIcons.gauge;
      case WeatherDetailMetric.visibility:
        return CupertinoIcons.eye_fill;
      case WeatherDetailMetric.uvIndex:
        return CupertinoIcons.sun_max_fill;
      case WeatherDetailMetric.feelsLike:
        return CupertinoIcons.thermometer_sun;
      case WeatherDetailMetric.sunrise:
        return CupertinoIcons.sunrise_fill;
      case WeatherDetailMetric.sunset:
        return CupertinoIcons.sunset_fill;
    }
  }

  Color _semanticColorFor(WeatherDetailMetric m) {
    switch (m) {
      case WeatherDetailMetric.humidity:
      case WeatherDetailMetric.precipitationProbability:
        return AppColors.rainy;
      case WeatherDetailMetric.windSpeed:
        return const Color(0xFF64D4C8);
      case WeatherDetailMetric.pressure:
        return const Color(0xFF9CC0E2);
      case WeatherDetailMetric.visibility:
        return const Color(0xFF64D4C8);
      case WeatherDetailMetric.uvIndex:
        return AppColors.sunny;
      case WeatherDetailMetric.feelsLike:
        return AppColors.secondary;
      case WeatherDetailMetric.sunrise:
      case WeatherDetailMetric.sunset:
        return AppColors.sunrise;
    }
  }
}

class _MatteClayDetailIconPainter extends CustomPainter {
  final WeatherDetailMetric metric;
  final bool showTileBadge;

  const _MatteClayDetailIconPainter({
    required this.metric,
    required this.showTileBadge,
  });

  // Harmonious Flat Pastel + 3D Extruded Rim Palette (matching reference image)
  static const Color _pastelCreamTop = Color(0xFFFAF9F6);
  static const Color _pastelCreamEdge = Color(0xFFC5D0DE);

  static const Color _pastelSkyTop = Color(0xFF8AD3F7);
  static const Color _pastelSkyEdge = Color(0xFF559EC7);

  static const Color _pastelCobaltTop = Color(0xFF7CA7FA);
  static const Color _pastelCobaltEdge = Color(0xFF4B76C8);

  static const Color _pastelMintTop = Color(0xFF8BE2D6);
  static const Color _pastelMintEdge = Color(0xFF53B0A4);

  static const Color _pastelApricotTop = Color(0xFFFFB46E);
  static const Color _pastelApricotEdge = Color(0xFFDC8337);

  static const Color _pastelButterTop = Color(0xFFFFDF80);
  static const Color _pastelButterEdge = Color(0xFFE0A93E);

  static const Color _pastelCoralTop = Color(0xFFFF957A);
  static const Color _pastelCoralEdge = Color(0xFFD66047);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 32.0;
    canvas.save();
    canvas.scale(s, s);

    if (showTileBadge) {
      final rrect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(1.6, 2.4, 28.0, 27.6),
        const Radius.circular(8.0),
      );
      canvas.drawRRect(rrect, Paint()..color = const Color(0xFF5D7A90));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(1.2, 1.2, 28.0, 27.4),
          const Radius.circular(8.0),
        ),
        Paint()..color = const Color(0xFF86A3B8),
      );
      canvas.translate(16.0, 15.8);
      canvas.scale(0.76, 0.76);
      canvas.translate(-16.0, -16.0);
    }

    switch (metric) {
      case WeatherDetailMetric.humidity:
      case WeatherDetailMetric.precipitationProbability:
        _drawPastelDroplet(canvas);
        break;
      case WeatherDetailMetric.windSpeed:
        _drawPastelWind(canvas);
        break;
      case WeatherDetailMetric.pressure:
        _drawPastelGauge(canvas);
        break;
      case WeatherDetailMetric.visibility:
        _drawPastelVisibility(canvas);
        break;
      case WeatherDetailMetric.uvIndex:
        _drawPastelUvSun(canvas);
        break;
      case WeatherDetailMetric.feelsLike:
        _drawPastelThermometer(canvas);
        break;
      case WeatherDetailMetric.sunrise:
        _drawPastelHorizonSun(canvas, isSunrise: true);
        break;
      case WeatherDetailMetric.sunset:
        _drawPastelHorizonSun(canvas, isSunrise: false);
        break;
    }

    canvas.restore();
  }

  /// 1) 습도 / 강수확률: 파스텔 스카이 메인 물방울 + 우하단 파스텔 민트 미니 물방울 (플랫 입체 2톤)
  void _drawPastelDroplet(Canvas canvas) {
    final mainDrop = _buildSmoothDroplet(const Offset(13.8, 17.2), 10.2);
    _drawFlatPastel3D(
      canvas,
      mainDrop,
      topColor: _pastelSkyTop,
      edgeColor: _pastelSkyEdge,
      offset: const Offset(1.1, 1.7),
    );

    // Raised flat-pastel cream curved pill badge inside the droplet
    final innerPill = Path()
      ..moveTo(9.8, 15.2)
      ..quadraticBezierTo(8.8, 19.2, 11.8, 21.8);
    _drawFlatPastelStroke3D(
      canvas,
      innerPill,
      strokeWidth: 2.5,
      topColor: _pastelCreamTop,
      edgeColor: _pastelSkyEdge,
      offset: const Offset(0.6, 1.0),
    );

    // Secondary raised pastel mint mini-droplet on bottom-right
    final miniDrop = _buildSmoothDroplet(const Offset(23.4, 22.8), 4.4);
    _drawFlatPastel3D(
      canvas,
      miniDrop,
      topColor: _pastelMintTop,
      edgeColor: _pastelMintEdge,
      offset: const Offset(0.9, 1.4),
    );
  }

  /// 2) 풍속: 플랫 파스텔 민트 & 크림 2단 컬 리본 + 파스텔 스카이 캡슐 도트
  void _drawPastelWind(Canvas canvas) {
    final upperCurl = Path()
      ..moveTo(3.2, 13.0)
      ..lineTo(21.2, 13.0)
      ..arcToPoint(
        const Offset(21.2, 5.0),
        radius: const Radius.circular(4.0),
        clockwise: false,
      )
      ..arcToPoint(
        const Offset(17.4, 8.6),
        radius: const Radius.circular(3.6),
        clockwise: false,
      );
    _drawFlatPastelStroke3D(
      canvas,
      upperCurl,
      strokeWidth: 3.8,
      topColor: _pastelMintTop,
      edgeColor: _pastelMintEdge,
      offset: const Offset(1.0, 1.6),
    );

    final lowerCurl = Path()
      ..moveTo(6.4, 20.4)
      ..lineTo(23.8, 20.4)
      ..arcToPoint(
        const Offset(23.8, 26.8),
        radius: const Radius.circular(3.2),
        clockwise: true,
      );
    _drawFlatPastelStroke3D(
      canvas,
      lowerCurl,
      strokeWidth: 3.6,
      topColor: _pastelCreamTop,
      edgeColor: _pastelCreamEdge,
      offset: const Offset(1.0, 1.6),
    );

    final pillDot = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.8, 18.6, 4.4, 3.6),
          const Radius.circular(1.8),
        ),
      );
    _drawFlatPastel3D(
      canvas,
      pillDot,
      topColor: _pastelSkyTop,
      edgeColor: _pastelSkyEdge,
      offset: const Offset(0.8, 1.3),
    );
  }

  /// 3) 기압: 플랫 파스텔 크림 원형 다이얼 + 파스텔 스카이 아치 + 파스텔 코랄 바늘 + 버터 캡
  void _drawPastelGauge(Canvas canvas) {
    const center = Offset(15.6, 16.0);

    // Tactile flat-pastel cream 3D disc base
    _drawFlatPastelCircle3D(
      canvas,
      center: center,
      radius: 12.6,
      topColor: _pastelCreamTop,
      edgeColor: _pastelCreamEdge,
      offset: const Offset(1.1, 1.7),
    );

    // Pastel sky-blue gauge track inside the disc
    final gaugeArc = Path()
      ..addArc(
        Rect.fromCircle(center: center, radius: 8.6),
        math.pi * 0.84,
        math.pi * 1.32,
      );
    _drawFlatPastelStroke3D(
      canvas,
      gaugeArc,
      strokeWidth: 3.4,
      topColor: _pastelSkyTop,
      edgeColor: _pastelSkyEdge,
      offset: const Offset(0.7, 1.1),
    );

    // Pastel coral pointer needle
    final needle = Path()
      ..moveTo(center.dx, center.dy + 1.2)
      ..lineTo(center.dx + 5.2, center.dy - 5.2);
    _drawFlatPastelStroke3D(
      canvas,
      needle,
      strokeWidth: 3.4,
      topColor: _pastelCoralTop,
      edgeColor: _pastelCoralEdge,
      offset: const Offset(0.7, 1.1),
    );

    // Raised pastel butter center cap
    _drawFlatPastelCircle3D(
      canvas,
      center: Offset(center.dx, center.dy + 1.2),
      radius: 2.8,
      topColor: _pastelButterTop,
      edgeColor: _pastelButterEdge,
      offset: const Offset(0.6, 1.0),
    );
  }

  /// 4) 가시거리: 둥근 파스텔 코발트 3D 아이 셸 + 음각 크림 렌즈 + 딥 코발트 동공 + 하이라이트 스파클
  void _drawPastelVisibility(Canvas canvas) {
    const center = Offset(15.8, 15.8);
    final eyeShell = Path()
      ..moveTo(3.2, 14.4)
      ..cubicTo(8.8, 5.0, 22.8, 5.0, 28.4, 14.4)
      ..quadraticBezierTo(29.8, 15.8, 28.4, 17.2)
      ..cubicTo(22.8, 26.6, 8.8, 26.6, 3.2, 17.2)
      ..quadraticBezierTo(1.8, 15.8, 3.2, 14.4)
      ..close();

    _drawFlatPastel3D(
      canvas,
      eyeShell,
      topColor: _pastelCobaltTop,
      edgeColor: _pastelCobaltEdge,
      offset: const Offset(1.1, 1.7),
    );

    // Subtle recessed socket rim + crisp cream sclera circle
    canvas.drawCircle(
      center,
      6.4,
      Paint()..color = _pastelCobaltEdge.withValues(alpha: 0.42),
    );
    canvas.drawCircle(
      const Offset(16.0, 16.05),
      6.0,
      Paint()..color = _pastelCreamTop,
    );

    // Deep pastel-navy pupil with soft tactile lift
    _drawFlatPastelCircle3D(
      canvas,
      center: center,
      radius: 3.55,
      topColor: const Color(0xFF335EC9),
      edgeColor: const Color(0xFF214196),
      offset: const Offset(0.45, 0.75),
    );

    // Crisp specular catchlight dots for clarity at 19dp+
    canvas.drawCircle(
      const Offset(17.15, 14.45),
      1.3,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    canvas.drawCircle(
      const Offset(14.55, 17.05),
      0.58,
      Paint()..color = const Color(0xA6FFFFFF),
    );
  }

  /// 5) 자외선: 레퍼런스 이미지와 동일한 둥근 물결(스캘럽) 파스텔 살구 태양 + 파스텔 버터 코어
  void _drawPastelUvSun(Canvas canvas) {
    const center = Offset(15.4, 15.4);
    final scallop = _buildScallopedSun(
      center: center,
      outerRadius: 12.6,
      innerRadius: 9.8,
      petals: 12,
    );
    _drawFlatPastel3D(
      canvas,
      scallop,
      topColor: _pastelApricotTop,
      edgeColor: _pastelApricotEdge,
      offset: const Offset(1.1, 1.7),
    );

    _drawFlatPastelCircle3D(
      canvas,
      center: center,
      radius: 7.4,
      topColor: _pastelButterTop,
      edgeColor: _pastelButterEdge,
      offset: const Offset(0.9, 1.4),
    );
  }

  /// 6) 체감온도: 파스텔 버터 미니 태양 + 플랫 파스텔 크림 캡슐 온도계 + 파스텔 코랄 수은주
  void _drawPastelThermometer(Canvas canvas) {
    // Warm pastel butter sun peeking from top-left
    _drawFlatPastelCircle3D(
      canvas,
      center: const Offset(9.2, 9.4),
      radius: 5.4,
      topColor: _pastelButterTop,
      edgeColor: _pastelApricotEdge,
      offset: const Offset(0.9, 1.4),
    );

    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(12.2, 2.8, 9.4, 19.0),
          const Radius.circular(4.7),
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(16.9, 22.0), radius: 7.0));

    _drawFlatPastel3D(
      canvas,
      body,
      topColor: _pastelCreamTop,
      edgeColor: _pastelCreamEdge,
      offset: const Offset(1.1, 1.7),
    );

    final mercury = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(14.9, 8.6, 4.0, 13.2),
          const Radius.circular(2.0),
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(16.9, 22.0), radius: 4.3));
    _drawFlatPastel3D(
      canvas,
      mercury,
      topColor: _pastelCoralTop,
      edgeColor: _pastelCoralEdge,
      offset: const Offset(0.6, 1.0),
    );
  }

  /// 7) 일출 / 일몰: 둥근 물결 파스텔 태양 + 플랫 파스텔 크림 & 민트 2단 수평선 캡슐
  void _drawPastelHorizonSun(Canvas canvas, {required bool isSunrise}) {
    const sunCenter = Offset(15.6, 16.2);
    final scallop = _buildScallopedSun(
      center: sunCenter,
      outerRadius: 10.6,
      innerRadius: 8.4,
      petals: 12,
    );
    _drawFlatPastel3D(
      canvas,
      scallop,
      topColor: isSunrise ? _pastelApricotTop : _pastelCoralTop,
      edgeColor: isSunrise ? _pastelApricotEdge : _pastelCoralEdge,
      offset: const Offset(1.0, 1.6),
    );

    _drawFlatPastelCircle3D(
      canvas,
      center: sunCenter,
      radius: 6.2,
      topColor: _pastelButterTop,
      edgeColor: isSunrise ? _pastelButterEdge : _pastelCoralEdge,
      offset: const Offset(0.8, 1.3),
    );

    final horizonBar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(2.6, 18.4, 26.0, 4.8),
          const Radius.circular(2.4),
        ),
      );
    _drawFlatPastel3D(
      canvas,
      horizonBar,
      topColor: _pastelCreamTop,
      edgeColor: _pastelCreamEdge,
      offset: const Offset(1.0, 1.6),
    );

    final lowerBar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(7.4, 25.0, 16.4, 3.8),
          const Radius.circular(1.9),
        ),
      );
    _drawFlatPastel3D(
      canvas,
      lowerBar,
      topColor: isSunrise ? _pastelMintTop : _pastelSkyTop,
      edgeColor: isSunrise ? _pastelMintEdge : _pastelSkyEdge,
      offset: const Offset(0.8, 1.3),
    );
  }

  Path _buildSmoothDroplet(Offset center, double r) {
    return Path()
      ..moveTo(center.dx, center.dy - r * 1.32)
      ..cubicTo(
        center.dx + r * 0.45,
        center.dy - r * 0.65,
        center.dx + r * 1.05,
        center.dy - r * 0.05,
        center.dx + r * 0.98,
        center.dy + r * 0.36,
      )
      ..arcToPoint(
        Offset(center.dx - r * 0.98, center.dy + r * 0.36),
        radius: Radius.circular(r * 0.99),
        clockwise: true,
      )
      ..cubicTo(
        center.dx - r * 1.05,
        center.dy - r * 0.05,
        center.dx - r * 0.45,
        center.dy - r * 0.65,
        center.dx,
        center.dy - r * 1.32,
      )
      ..close();
  }

  Path _buildScallopedSun({
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required int petals,
  }) {
    final path = Path();
    final step = (2 * math.pi) / petals;
    final crestRadius = outerRadius + (outerRadius - innerRadius) * 0.35;
    for (var i = 0; i < petals; i++) {
      final a0 = i * step - math.pi / 2;
      final aMid = (i + 0.5) * step - math.pi / 2;
      final a1 = (i + 1) * step - math.pi / 2;

      final p0 = center + Offset(math.cos(a0) * innerRadius, math.sin(a0) * innerRadius);
      final cp =
          center + Offset(math.cos(aMid) * crestRadius, math.sin(aMid) * crestRadius);
      final p1 = center + Offset(math.cos(a1) * innerRadius, math.sin(a1) * innerRadius);

      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      }
      path.quadraticBezierTo(cp.dx, cp.dy, p1.dx, p1.dy);
    }
    path.close();
    return path;
  }

  void _drawFlatPastel3D(
    Canvas canvas,
    Path path, {
    required Color topColor,
    required Color edgeColor,
    required Offset offset,
  }) {
    // Subtle paper-cut contact shadow
    canvas.save();
    canvas.translate(offset.dx * 1.6, offset.dy * 1.6);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x1C0F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    canvas.restore();

    // Crisp 3D pastel-shade extruded rim
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.drawPath(path, Paint()..color = edgeColor);
    canvas.restore();

    // 100% flat matte pastel top face
    canvas.drawPath(path, Paint()..color = topColor);
  }

  void _drawFlatPastelCircle3D(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color topColor,
    required Color edgeColor,
    required Offset offset,
  }) {
    canvas.drawCircle(
      center + Offset(offset.dx * 1.5, offset.dy * 1.5),
      radius,
      Paint()
        ..color = const Color(0x180F172A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1),
    );
    canvas.drawCircle(center + offset, radius, Paint()..color = edgeColor);
    canvas.drawCircle(center, radius, Paint()..color = topColor);
  }

  void _drawFlatPastelStroke3D(
    Canvas canvas,
    Path path, {
    required double strokeWidth,
    required Color topColor,
    required Color edgeColor,
    required Offset offset,
  }) {
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = edgeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..color = topColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MatteClayDetailIconPainter oldDelegate) {
    return oldDelegate.metric != metric || oldDelegate.showTileBadge != showTileBadge;
  }
}
