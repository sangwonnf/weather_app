import '../../domain/derived_weather_metrics.dart';
import '../../domain/entities/weather.dart';
import '../../domain/solar_times.dart';
import '../../../../core/utils/logger_utils.dart';
import '../models/korea_weather_data.dart';
import 'korea_weather_service.dart';
import 'location_service.dart';

/// Coordinates location resolution and the KMA data adapter.
class RealWeatherService {
  final LocationService locationService;

  const RealWeatherService({required this.locationService});

  Future<Weather?> getCurrentLocationWeather() async {
    LoggerUtils.info('현재 위치 날씨 파이프라인 시작', tag: 'WEATHER');
    final location = await locationService.getCurrentLocationInfo();
    if (location == null) {
      LoggerUtils.warning(
        '현재 위치 날씨 중단: 위치 정보를 얻지 못했습니다',
        tag: 'WEATHER',
      );
      return null;
    }

    LoggerUtils.info(
      '위치 정보 확인 완료: KMA 날씨 요청 시작',
      tag: 'WEATHER',
      data: {'addressResolved': location.address.isNotEmpty},
    );

    final weather = await getWeatherForCoordinates(
      latitude: location.latitude,
      longitude: location.longitude,
      address: location.address,
    );
    LoggerUtils.info(
      weather == null ? '현재 위치 날씨 실패' : '현재 위치 날씨 성공',
      tag: 'WEATHER',
      data: {'weatherAvailable': weather != null},
    );
    return weather;
  }

  Future<Weather?> getWeatherForCoordinates({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    final stopwatch = Stopwatch()..start();
    LoggerUtils.info(
      '좌표 날씨 파이프라인 시작',
      tag: 'WEATHER',
      data: {'addressProvided': address?.isNotEmpty == true},
    );
    try {
      final resolvedAddress =
          address ??
          await locationService.getAddressFromCoordinates(
            latitude: latitude,
            longitude: longitude,
          ) ??
          '';
      LoggerUtils.info(
        '날씨 주소 확인 완료',
        tag: 'WEATHER',
        data: {'addressResolved': resolvedAddress.isNotEmpty},
      );

      final grid = KoreaWeatherService.convertToGrid(latitude, longitude);
      final baseTime = KoreaWeatherService.getCurrentBaseTime();
      var weatherData = await KoreaWeatherService.getWeatherForecast(
        nx: grid['nx']!,
        ny: grid['ny']!,
        baseDate: baseTime['baseDate']!,
        baseTime: baseTime['baseTime']!,
      );
      LoggerUtils.info(
        'KMA 단기예보 처리 완료',
        tag: 'WEATHER',
        data: {
          'temperatureAvailable': weatherData.temperature != null,
          'hourlyCount': weatherData.hourlyForecast.length,
          'dailyCount': weatherData.dailyForecast.length,
        },
      );

      try {
        final observationBaseTime = KoreaWeatherService.getCurrentObservationBaseTime();
        final observation = await KoreaWeatherService.getCurrentObservation(
          nx: grid['nx']!,
          ny: grid['ny']!,
          baseDate: observationBaseTime['baseDate']!,
          baseTime: observationBaseTime['baseTime']!,
        );
        weatherData = weatherData.mergeObservation(observation);
        LoggerUtils.info(
          'KMA 초단기실황 병합 완료',
          tag: 'WEATHER',
          data: {
            'temperatureAvailable': observation.temperature != null,
            'humidityAvailable': observation.humidity != null,
          },
        );
      } catch (error, stackTrace) {
        // Forecast data remains usable when the optional observation call fails.
        LoggerUtils.warning(
          'KMA 초단기실황 실패: 단기예보 데이터로 계속합니다',
          tag: 'WEATHER',
          data: {'errorType': error.runtimeType.toString()},
          stackTrace: stackTrace,
        );
      }

      try {
        final surface = await KoreaWeatherService.getSurfaceObservation(
          latitude: latitude,
          longitude: longitude,
        );
        weatherData = weatherData.mergeSurface(surface);
        LoggerUtils.info(
          'KMA ASOS 관측 병합 완료',
          tag: 'WEATHER',
          data: {
            'pressureAvailable': surface.pressure != null,
            'visibilityAvailable': surface.visibility != null,
          },
        );
      } catch (error, stackTrace) {
        // Pressure/visibility stay derived or empty when ASOS is unavailable.
        LoggerUtils.warning(
          'KMA ASOS 관측 실패: 보조 데이터 없이 계속합니다',
          tag: 'WEATHER',
          data: {'errorType': error.runtimeType.toString()},
          stackTrace: stackTrace,
        );
      }

      final weather = _createWeatherEntity(
        latitude: latitude,
        longitude: longitude,
        address: resolvedAddress,
        weatherData: weatherData,
      );
      LoggerUtils.info(
        '좌표 날씨 파이프라인 성공',
        tag: 'WEATHER',
        data: {
          'durationMs': stopwatch.elapsedMilliseconds,
          'temperatureAvailable': true,
        },
      );
      return weather;
    } catch (error, stackTrace) {
      LoggerUtils.error(
        '좌표 날씨 파이프라인 실패',
        tag: 'WEATHER',
        data: {
          'durationMs': stopwatch.elapsedMilliseconds,
          'errorType': error.runtimeType.toString(),
        },
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  Weather _createWeatherEntity({
    required double latitude,
    required double longitude,
    required String address,
    required KoreaWeatherData weatherData,
  }) {
    final temperature = weatherData.temperature;
    if (temperature == null) {
      throw StateError('KMA temperature is unavailable');
    }

    final skyCondition = weatherData.skyCondition ?? 'unknown';
    final precipitationType = weatherData.precipitationType ?? 'unknown';
    final condition = _determineWeatherCondition(
      skyCondition,
      precipitationType,
    );
    final now = DateTime.now();
    final solar = SolarTimes.forDate(
      date: now,
      latitude: latitude,
      longitude: longitude,
    );

    return Weather(
      location: address,
      latitude: latitude,
      longitude: longitude,
      temperature: temperature,
      condition: condition.condition,
      description: condition.description,
      maxTemperature: weatherData.maxTemperature,
      minTemperature: weatherData.minTemperature,
      humidity: weatherData.humidity,
      windSpeed: weatherData.windSpeed,
      windDirection: weatherData.windDirection,
      pressure: weatherData.pressure,
      visibility:
          weatherData.visibility ??
          DerivedWeatherMetrics.visibilityKm(
            humidity: weatherData.humidity,
            precipitation: weatherData.precipitation,
            skyCondition: skyCondition,
            precipitationType: precipitationType,
          ),
      uvIndex:
          weatherData.uvIndex ??
          DerivedWeatherMetrics.uvIndex(
            time: now,
            latitude: latitude,
            longitude: longitude,
            skyCondition: skyCondition,
            precipitationType: precipitationType,
          ),
      feelsLike: weatherData.feelsLike,
      precipitation: weatherData.precipitation,
      precipitationProbability: weatherData.precipitationProbability,
      precipitationType: precipitationType,
      skyCondition: skyCondition,
      sunrise: weatherData.sunrise ?? solar?.sunrise,
      sunset: weatherData.sunset ?? solar?.sunset,
      icon: condition.condition,
      lastUpdated: DateTime.now(),
      dataSource: 'korea_weather_api',
      hourlyForecast: weatherData.hourlyForecast,
    );
  }

  ({String condition, String description}) _determineWeatherCondition(
    String skyCondition,
    String precipitationType,
  ) {
    switch (precipitationType) {
      case 'rain':
        return (condition: 'rainy', description: '비');
      case 'snow':
        return (condition: 'snowy', description: '눈');
      case 'rain_snow':
        return (condition: 'sleet', description: '진눈깨비');
      case 'drizzle':
        return (condition: 'drizzle', description: '이슬비');
    }

    switch (skyCondition) {
      case 'clear':
        return (condition: 'sunny', description: '맑음');
      case 'partly_cloudy':
        return (condition: 'partly_cloudy', description: '구름 조금');
      case 'cloudy':
        return (condition: 'cloudy', description: '흐림');
      default:
        return (condition: 'unknown', description: '정보 없음');
    }
  }
}
