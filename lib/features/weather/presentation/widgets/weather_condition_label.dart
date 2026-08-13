import '../../../../core/constants/app_strings.dart';

String localizedWeatherCondition(String condition) {
  switch (condition.toLowerCase()) {
    case 'sunny':
    case 'clear':
      return AppStrings.sunny;
    case 'rainy':
      return AppStrings.rainy;
    case 'snowy':
      return AppStrings.snowy;
    case 'sleet':
    case 'rain_snow':
      return AppStrings.sleet;
    case 'drizzle':
      return AppStrings.drizzle;
    case 'partly_cloudy':
      return AppStrings.partlyCloudy;
    case 'cloudy':
      return AppStrings.cloudy;
    case 'thunderstorm':
      return AppStrings.thunderstorm;
    case 'foggy':
      return AppStrings.foggy;
    case 'windy':
      return AppStrings.windy;
    default:
      return AppStrings.unknownWeather;
  }
}
