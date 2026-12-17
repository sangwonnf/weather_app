import '../constants/app_strings.dart';

/// Maps normalized or legacy weather condition codes to localized Korean labels.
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
