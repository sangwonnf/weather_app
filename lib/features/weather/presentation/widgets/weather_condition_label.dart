import '../../../../core/constants/app_strings.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_condition_type.dart';

String localizedWeatherCondition(String condition) {
  switch (condition.toLowerCase()) {
    case 'sunny':
    case 'clear':
      return AppStrings.sunny;
    case 'drizzle':
      return AppStrings.drizzle;
    case 'rainy':
    case 'rain':
      return AppStrings.rainy;
    case 'showers':
      return AppStrings.showers;
    case 'rain_heavy':
      return AppStrings.rainHeavy;
    case 'snowy':
    case 'snow':
      return AppStrings.snowy;
    case 'snow_light':
      return AppStrings.snowLight;
    case 'snow_flurry':
      return AppStrings.snowFlurry;
    case 'snow_heavy':
    case 'heavy_snow':
      return AppStrings.snowHeavy;
    case 'sleet':
    case 'rain_snow':
    case 'drizzle_snow':
      return AppStrings.sleet;
    case 'partly_cloudy':
    case 'partly_cloudy_day':
      return AppStrings.partlyCloudy;
    case 'cloudy':
    case 'overcast':
      return AppStrings.cloudy;
    case 'thunderstorm':
    case 'storm':
      return AppStrings.thunderstorm;
    case 'fog':
    case 'foggy':
    case 'mist':
      return AppStrings.foggy;
    case 'windy':
      return AppStrings.windy;
    case 'unknown':
    default:
      return AppStrings.unknownWeather;
  }
}

/// Resolves localized label from a full [Weather] entity while preserving
/// `'소나기'` for `PTY == 4` / `showers` even when heavy rain scene is active.
String localizedWeatherConditionFor(Weather weather) {
  final isShowers =
      weather.precipitationTypeCode == 4 ||
      weather.precipitationType.toLowerCase() == 'showers' ||
      weather.condition.toLowerCase() == 'showers';
  if (isShowers && weather.resolvedCondition != WeatherConditionType.thunderstorm) {
    return AppStrings.showers;
  }

  switch (weather.resolvedCondition) {
    case WeatherConditionType.clear:
      return AppStrings.sunny;
    case WeatherConditionType.partlyCloudy:
      return AppStrings.partlyCloudy;
    case WeatherConditionType.cloudy:
      return AppStrings.cloudy;
    case WeatherConditionType.drizzle:
      return AppStrings.drizzle;
    case WeatherConditionType.rain:
      return AppStrings.rainy;
    case WeatherConditionType.showers:
      return AppStrings.showers;
    case WeatherConditionType.rainHeavy:
      return isShowers ? AppStrings.showers : AppStrings.rainHeavy;
    case WeatherConditionType.sleet:
      return AppStrings.sleet;
    case WeatherConditionType.snowLight:
      return weather.precipitationTypeCode == 7 ||
              weather.precipitationType.toLowerCase() == 'snow_flurry' ||
              weather.condition.toLowerCase() == 'snow_flurry'
          ? AppStrings.snowFlurry
          : AppStrings.snowLight;
    case WeatherConditionType.snow:
      return AppStrings.snowy;
    case WeatherConditionType.snowHeavy:
      return AppStrings.snowHeavy;
    case WeatherConditionType.thunderstorm:
      return AppStrings.thunderstorm;
    case WeatherConditionType.fog:
      return AppStrings.foggy;
    case WeatherConditionType.unknown:
      return localizedWeatherCondition(weather.condition);
  }
}
