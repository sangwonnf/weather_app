import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/weather_condition_formatter.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_condition_type.dart';

export '../../../../core/utils/weather_condition_formatter.dart'
    show localizedWeatherCondition;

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
