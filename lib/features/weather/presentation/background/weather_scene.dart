import '../../domain/entities/weather.dart';

/// 배경 풍경의 시각적 원형(아키타입).
///
/// 앱이 만들어내는 7개 condition 문자열을 5개 장면으로 압축합니다.
/// 실루엣 SVG는 base(clear/partlyCloudy/cloudy 공용) / rain / snow 3종을 공유합니다.
enum WeatherScene { clear, partlyCloudy, cloudy, rain, snow }

/// 시간대 밴드 — sunrise/sunset 기준으로 산출.
enum TimeOfDayBand { day, sunset, night }

extension WeatherSceneAsset on WeatherScene {
  /// 이 장면이 사용하는 실루엣 SVG 에셋 경로.
  String get silhouetteAsset {
    switch (this) {
      case WeatherScene.rain:
        return 'assets/images/weather/landscape_rain.svg';
      case WeatherScene.snow:
        return 'assets/images/weather/landscape_snow.svg';
      case WeatherScene.clear:
      case WeatherScene.partlyCloudy:
      case WeatherScene.cloudy:
        return 'assets/images/weather/landscape_base.svg';
    }
  }
}

/// condition(+ 보조로 precipitationType/skyCondition) → 장면 원형.
WeatherScene resolveScene(Weather weather) {
  switch (weather.condition.toLowerCase()) {
    case 'sunny':
    case 'clear':
      return WeatherScene.clear;
    case 'partly_cloudy':
    case 'partly_cloudy_day':
      return WeatherScene.partlyCloudy;
    case 'cloudy':
    case 'overcast':
      return WeatherScene.cloudy;
    case 'rainy':
    case 'rain':
    case 'drizzle':
    case 'showers':
      return WeatherScene.rain;
    case 'snowy':
    case 'snow':
    case 'sleet':
      return WeatherScene.snow;
  }

  // 폴백: 강수 → 하늘 상태 순으로 추론
  switch (weather.precipitationType) {
    case 'snow':
    case 'rain_snow':
    case 'drizzle_snow':
    case 'heavy_snow':
      return WeatherScene.snow;
    case 'rain':
    case 'drizzle':
      return WeatherScene.rain;
  }
  switch (weather.skyCondition) {
    case 'cloudy':
      return WeatherScene.cloudy;
    case 'partly_cloudy':
      return WeatherScene.partlyCloudy;
    default:
      return WeatherScene.clear;
  }
}

/// 현재 시각과 일출/일몰로 시간대 밴드를 산출.
///
/// - 밤: 일출 -margin 이전 또는 일몰 +margin 이후
/// - 저녁(golden): 일출·일몰 ±margin 구간
/// - 그 외: 낮
///
/// [now]를 주입하면 디버그/테스트로 임의 시각을 평가할 수 있습니다.
TimeOfDayBand resolveTimeOfDay(
  Weather weather, {
  DateTime? now,
  Duration margin = const Duration(minutes: 45),
}) {
  final t = now ?? DateTime.now();
  final sr = weather.sunrise;
  final ss = weather.sunset;

  if (sr == null || ss == null) return TimeOfDayBand.day;

  // 이상 데이터 방어: 일몰이 일출보다 빠르면 낮으로 폴백
  if (!ss.isAfter(sr)) return TimeOfDayBand.day;

  if (t.isBefore(sr.subtract(margin)) || t.isAfter(ss.add(margin))) {
    return TimeOfDayBand.night;
  }

  final nearSunrise = t.isAfter(sr.subtract(margin)) && t.isBefore(sr.add(margin));
  final nearSunset = t.isAfter(ss.subtract(margin)) && t.isBefore(ss.add(margin));
  if (nearSunrise || nearSunset) return TimeOfDayBand.sunset;

  return TimeOfDayBand.day;
}
