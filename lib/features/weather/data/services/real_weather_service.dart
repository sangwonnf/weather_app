import 'dart:async';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../../../core/utils/logger_utils.dart';
import '../../../../shared/errors/exceptions.dart';
import '../../domain/derived_weather_metrics.dart';
import '../../domain/entities/air_quality.dart';
import '../../domain/entities/observation_provenance.dart';
import '../../domain/entities/weather.dart';
import '../../domain/entities/weather_condition_type.dart';
import '../../domain/entities/weather_forecast.dart';
import '../../domain/entities/weather_warning.dart';
import '../../domain/ports/air_quality_port.dart';
import '../../domain/solar_times.dart';
import '../models/korea_weather_data.dart';
import 'kma_uv_index_service.dart';
import 'kma_warning_service.dart';
import 'korea_weather_service.dart';
import 'location_service.dart';

class _EndpointFetchResult<T> {
  final T? data;
  final bool isLiveOrFresh;
  final bool isLiveNetwork;
  final DateTime? fetchedAt;
  final Object? error;

  const _EndpointFetchResult({
    this.data,
    this.isLiveOrFresh = false,
    this.isLiveNetwork = false,
    this.fetchedAt,
    this.error,
  });
}

/// Coordinates location resolution, non-SPOF KMA weather assembly
/// (`getUltraSrtNcst` > `getUltraSrtFcst` > `getVilageFcst`), TTL/stale caching,
/// rate-limit cooldowns, and non-blocking AirKorea air quality lookups.
class RealWeatherService {
  static const int _maxCacheEntries = 24;
  static const Duration _vilageFreshTtl = Duration(minutes: 60);
  static const Duration _vilageStaleTtl = Duration(hours: 6);
  static const Duration _ultraFcstFreshTtl = Duration(minutes: 30);
  static const Duration _ultraFcstStaleTtl = Duration(hours: 3);
  static const Duration _ncstFreshTtl = Duration(minutes: 10);
  static const Duration _ncstStaleTtl = Duration(hours: 3);
  static const Duration _weatherStaleTtl = Duration(hours: 3);
  static const Duration _rateLimitCooldown = Duration(minutes: 20);
  static const Duration _airQualityTimeout = Duration(seconds: 10);
  static const Duration _auxiliaryTimeout = Duration(seconds: 8);

  final LocationService locationService;
  final AirQualityPort? airQualityPort;
  final KmaWarningService? warningService;
  final KmaUvIndexService? uvIndexService;
  final http.Client? httpClient;
  final String? kmaApiKey;
  final DateTime Function() _now;

  final Map<String, ({DateTime fetchedAt, KoreaWeatherData data})> _vilageCache = {};
  final Map<String, ({DateTime fetchedAt, KoreaUltraShortForecastData data})>
  _ultraFcstCache = {};
  final Map<String, ({DateTime fetchedAt, KoreaObservationData data})> _ncstCache = {};
  final Map<String, ({DateTime cachedAt, Weather weather})> _weatherCache = {};

  final Map<String, Future<_EndpointFetchResult<KoreaWeatherData>>> _vilageInFlight = {};
  final Map<String, Future<_EndpointFetchResult<KoreaUltraShortForecastData>>>
  _ultraFcstInFlight = {};
  final Map<String, Future<_EndpointFetchResult<KoreaObservationData>>> _ncstInFlight =
      {};

  DateTime? _vilageCooldownUntil;
  DateTime? _ultraFcstCooldownUntil;
  DateTime? _ncstCooldownUntil;

  RealWeatherService({
    required this.locationService,
    this.airQualityPort,
    this.warningService,
    this.uvIndexService,
    this.httpClient,
    this.kmaApiKey,
    DateTime Function()? nowProvider,
  }) : _now = nowProvider ?? DateTime.now;

  Future<Weather?> getCurrentLocationWeather({bool forceRefresh = false}) async {
    LoggerUtils.info(
      '현재 위치 날씨 파이프라인 시작',
      tag: 'WEATHER',
      data: {'forceRefresh': forceRefresh},
    );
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
      forceRefresh: forceRefresh,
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
    bool forceRefresh = false,
  }) async {
    final stopwatch = Stopwatch()..start();
    final currentNow = _now();
    LoggerUtils.info(
      '좌표 날씨 파이프라인 시작',
      tag: 'WEATHER',
      data: {
        'addressProvided': address?.isNotEmpty == true,
        'forceRefresh': forceRefresh,
      },
    );

    try {
      final resolvedAddress = await _resolveAddress(
        latitude: latitude,
        longitude: longitude,
        address: address,
      );
      final grid = KoreaWeatherService.convertToGrid(latitude, longitude);
      final nx = grid['nx']!;
      final ny = grid['ny']!;
      final gridKey = '${nx}_$ny';

      // Run all KMA endpoints + AirKorea + P1 auxiliary services concurrently so
      // a failure in any secondary service never blocks or SPOFs current weather.
      final vilageFuture = _fetchVilageForecast(
        nx: nx,
        ny: ny,
        gridKey: gridKey,
        now: currentNow,
        forceRefresh: forceRefresh,
      );
      final ultraFuture = _fetchUltraShortForecast(
        nx: nx,
        ny: ny,
        gridKey: gridKey,
        now: currentNow,
        forceRefresh: forceRefresh,
      );
      final ncstFuture = _fetchObservation(
        nx: nx,
        ny: ny,
        gridKey: gridKey,
        now: currentNow,
        forceRefresh: forceRefresh,
      );
      final airQualityFuture = _fetchAirQualitySafely(
        latitude: latitude,
        longitude: longitude,
        address: resolvedAddress,
      );
      final warningsFuture = _fetchWarningsSafely(address: resolvedAddress);
      final uvIndexFuture = _fetchUvIndexSafely(
        latitude: latitude,
        longitude: longitude,
        address: resolvedAddress,
      );

      final vilageRes = await vilageFuture;
      final ultraRes = await ultraFuture;
      final ncstRes = await ncstFuture;
      final airQuality = await airQualityFuture;
      final warnings = await warningsFuture;
      final remoteUvIndex = await uvIndexFuture;

      final hasAnyLiveOrFresh =
          (vilageRes.isLiveOrFresh && vilageRes.data != null) ||
          (ultraRes.isLiveOrFresh && ultraRes.data != null) ||
          (ncstRes.isLiveOrFresh && ncstRes.data != null);
      final hasAnyLiveNetwork =
          (vilageRes.isLiveNetwork && vilageRes.data != null) ||
          (ultraRes.isLiveNetwork && ultraRes.data != null) ||
          (ncstRes.isLiveNetwork && ncstRes.data != null);

      KoreaWeatherData merged = vilageRes.data ?? const KoreaWeatherData();
      if (ultraRes.data != null) {
        merged = merged.mergeUltraShortForecast(
          ultraRes.data!,
          now: currentNow,
        );
      }
      if (ncstRes.data != null) {
        merged = merged.mergeObservation(ncstRes.data!, now: currentNow);
      }

      final sameDayCached = forceRefresh ? null : _weatherCache[gridKey];
      if (sameDayCached != null &&
          sameDayCached.cachedAt.year == currentNow.year &&
          sameDayCached.cachedAt.month == currentNow.month &&
          sameDayCached.cachedAt.day == currentNow.day) {
        final cachedMax = sameDayCached.weather.maxTemperature;
        final cachedMin = sameDayCached.weather.minTemperature;
        merged = merged.copyWith(
          maxTemperature: cachedMax == null
              ? merged.maxTemperature
              : (merged.maxTemperature == null
                    ? cachedMax
                    : math.max(merged.maxTemperature!, cachedMax)),
          minTemperature: cachedMin == null
              ? merged.minTemperature
              : (merged.minTemperature == null
                    ? cachedMin
                    : math.min(merged.minTemperature!, cachedMin)),
        );
      }

      if (merged.temperature == null) {
        return _fallbackCachedWeather(
          gridKey: gridKey,
          now: currentNow,
          address: resolvedAddress,
          airQuality: airQuality,
          warnings: warnings,
          reason: _deriveFailureReason([
            vilageRes.error,
            ultraRes.error,
            ncstRes.error,
          ]),
        );
      }

      final isStale = !hasAnyLiveOrFresh;
      final staleReason = isStale
          ? _deriveFailureReason([
              vilageRes.error,
              ultraRes.error,
              ncstRes.error,
            ])
          : null;

      final fetchedTimestamps = <DateTime>[
        if (vilageRes.data != null && vilageRes.fetchedAt != null) vilageRes.fetchedAt!,
        if (ultraRes.data != null && ultraRes.fetchedAt != null) ultraRes.fetchedAt!,
        if (ncstRes.data != null && ncstRes.fetchedAt != null) ncstRes.fetchedAt!,
      ];
      final effectiveLastUpdated = fetchedTimestamps.isEmpty
          ? currentNow
          : fetchedTimestamps.reduce((a, b) => a.isAfter(b) ? a : b);

      final weather = _createWeatherEntity(
        latitude: latitude,
        longitude: longitude,
        address: resolvedAddress,
        weatherData: merged,
        airQuality: airQuality,
        warnings: warnings,
        remoteUvIndex: remoteUvIndex,
        now: currentNow,
        lastUpdated: effectiveLastUpdated,
        isStale: isStale,
        staleReason: staleReason,
      );

      if (!isStale) {
        final existingWeatherCache = _weatherCache[gridKey];
        final cachedAt = hasAnyLiveNetwork
            ? effectiveLastUpdated
            : (existingWeatherCache?.cachedAt ?? effectiveLastUpdated);
        _putWeatherCache(
          gridKey,
          (cachedAt: cachedAt, weather: weather),
          now: currentNow,
        );
      }

      LoggerUtils.info(
        '좌표 날씨 파이프라인 성공',
        tag: 'WEATHER',
        data: {
          'durationMs': stopwatch.elapsedMilliseconds,
          'isStale': isStale,
          'airQualityAvailable': airQuality.isAvailable,
          'warningCount': warnings.length,
          'uvForecastDerived': remoteUvIndex != null,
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

  /// Returns 5-day daily forecast from `getVilageFcst` (sharing fresh cache
  /// and rate-limit cooldown state with [getWeatherForCoordinates]).
  Future<List<WeatherForecast>> getDailyForecastForCoordinates({
    required double latitude,
    required double longitude,
    bool forceRefresh = false,
  }) async {
    final currentNow = _now();
    final grid = KoreaWeatherService.convertToGrid(latitude, longitude);
    final nx = grid['nx']!;
    final ny = grid['ny']!;
    final gridKey = '${nx}_$ny';

    final res = await _fetchVilageForecast(
      nx: nx,
      ny: ny,
      gridKey: gridKey,
      now: currentNow,
      forceRefresh: forceRefresh,
    );
    if (res.data != null) {
      return res.data!.dailyForecast;
    }
    if (res.error != null) {
      throw res.error!;
    }
    return const [];
  }

  void _evictCache<V>(
    Map<String, V> cache,
    DateTime Function(V) timestampOf,
    Duration maxAge,
    DateTime now,
  ) {
    cache.removeWhere((_, entry) => now.difference(timestampOf(entry)) > maxAge);
    while (cache.length >= _maxCacheEntries) {
      String? oldestKey;
      DateTime? oldestTime;
      for (final entry in cache.entries) {
        final ts = timestampOf(entry.value);
        if (oldestTime == null || ts.isBefore(oldestTime)) {
          oldestTime = ts;
          oldestKey = entry.key;
        }
      }
      if (oldestKey == null) break;
      cache.remove(oldestKey);
    }
  }

  void _putVilageCache(
    String key,
    ({DateTime fetchedAt, KoreaWeatherData data}) value, {
    required DateTime now,
  }) {
    if (!_vilageCache.containsKey(key)) {
      _evictCache(_vilageCache, (e) => e.fetchedAt, _vilageStaleTtl, now);
    }
    _vilageCache[key] = value;
  }

  void _putUltraFcstCache(
    String key,
    ({DateTime fetchedAt, KoreaUltraShortForecastData data}) value, {
    required DateTime now,
  }) {
    if (!_ultraFcstCache.containsKey(key)) {
      _evictCache(_ultraFcstCache, (e) => e.fetchedAt, _ultraFcstStaleTtl, now);
    }
    _ultraFcstCache[key] = value;
  }

  void _putNcstCache(
    String key,
    ({DateTime fetchedAt, KoreaObservationData data}) value, {
    required DateTime now,
  }) {
    if (!_ncstCache.containsKey(key)) {
      _evictCache(_ncstCache, (e) => e.fetchedAt, _ncstStaleTtl, now);
    }
    _ncstCache[key] = value;
  }

  void _putWeatherCache(
    String key,
    ({DateTime cachedAt, Weather weather}) value, {
    required DateTime now,
  }) {
    if (!_weatherCache.containsKey(key)) {
      _evictCache(_weatherCache, (e) => e.cachedAt, _weatherStaleTtl, now);
    }
    _weatherCache[key] = value;
  }

  Future<String> _resolveAddress({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    if (address != null) return address;
    try {
      return await locationService.getAddressFromCoordinates(
            latitude: latitude,
            longitude: longitude,
          ) ??
          '';
    } catch (_) {
      return '';
    }
  }

  Future<_EndpointFetchResult<KoreaWeatherData>> _fetchVilageForecast({
    required int nx,
    required int ny,
    required String gridKey,
    required DateTime now,
    bool forceRefresh = false,
  }) async {
    final cached = _vilageCache[gridKey];
    if (!forceRefresh &&
        cached != null &&
        now.difference(cached.fetchedAt) < _vilageFreshTtl) {
      return _EndpointFetchResult(
        data: cached.data,
        isLiveOrFresh: true,
        isLiveNetwork: false,
        fetchedAt: cached.fetchedAt,
      );
    }

    if (_vilageCooldownUntil != null && now.isBefore(_vilageCooldownUntil!)) {
      if (cached != null && now.difference(cached.fetchedAt) <= _vilageStaleTtl) {
        return _EndpointFetchResult(
          data: cached.data,
          isLiveOrFresh: false,
          isLiveNetwork: false,
          fetchedAt: cached.fetchedAt,
          error: const ServerException(
            message: 'KMA forecast rate limit cooldown active.',
            statusCode: 429,
          ),
        );
      }
      return const _EndpointFetchResult(
        error: ServerException(
          message: 'KMA forecast rate limit cooldown active.',
          statusCode: 429,
        ),
      );
    }

    final existing = _vilageInFlight[gridKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final data = await _withPreviousBaseOnNoData(
          now,
          const Duration(hours: 3),
          (at) {
            final baseTime = KoreaWeatherService.getCurrentBaseTime(now: at);
            return KoreaWeatherService.getWeatherForecast(
              nx: nx,
              ny: ny,
              baseDate: baseTime['baseDate']!,
              baseTime: baseTime['baseTime']!,
              client: httpClient,
              apiKey: kmaApiKey,
              now: now,
            );
          },
        );
        _putVilageCache(gridKey, (fetchedAt: now, data: data), now: now);
        return _EndpointFetchResult<KoreaWeatherData>(
          data: data,
          isLiveOrFresh: true,
          isLiveNetwork: true,
          fetchedAt: now,
        );
      } catch (error) {
        if (_isRateLimitError(error)) {
          _vilageCooldownUntil = now.add(_rateLimitCooldown);
        }
        LoggerUtils.warning(
          'KMA 단기예보 실패: 부분 조합 또는 캐시 폴백으로 계속합니다',
          tag: 'WEATHER',
          data: {'errorType': error.runtimeType.toString()},
        );
        if (cached != null && now.difference(cached.fetchedAt) <= _vilageStaleTtl) {
          return _EndpointFetchResult<KoreaWeatherData>(
            data: cached.data,
            isLiveOrFresh: false,
            isLiveNetwork: false,
            fetchedAt: cached.fetchedAt,
            error: error,
          );
        }
        return _EndpointFetchResult<KoreaWeatherData>(error: error);
      } finally {
        unawaited(_vilageInFlight.remove(gridKey));
      }
    }();

    _vilageInFlight[gridKey] = future;
    return future;
  }

  Future<_EndpointFetchResult<KoreaUltraShortForecastData>> _fetchUltraShortForecast({
    required int nx,
    required int ny,
    required String gridKey,
    required DateTime now,
    bool forceRefresh = false,
  }) async {
    final cached = _ultraFcstCache[gridKey];
    if (!forceRefresh &&
        cached != null &&
        now.difference(cached.fetchedAt) < _ultraFcstFreshTtl) {
      return _EndpointFetchResult(
        data: cached.data,
        isLiveOrFresh: true,
        isLiveNetwork: false,
        fetchedAt: cached.fetchedAt,
      );
    }

    if (_ultraFcstCooldownUntil != null && now.isBefore(_ultraFcstCooldownUntil!)) {
      if (cached != null && now.difference(cached.fetchedAt) <= _ultraFcstStaleTtl) {
        return _EndpointFetchResult(
          data: cached.data,
          isLiveOrFresh: false,
          isLiveNetwork: false,
          fetchedAt: cached.fetchedAt,
          error: 'rate_limit_cooldown',
        );
      }
      return const _EndpointFetchResult(error: 'rate_limit_cooldown');
    }

    final existing = _ultraFcstInFlight[gridKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final data = await _withPreviousBaseOnNoData(
          now,
          const Duration(hours: 1),
          (at) {
            final baseTime = KoreaWeatherService.getCurrentUltraShortForecastBaseTime(
              now: at,
            );
            return KoreaWeatherService.getUltraShortForecast(
              nx: nx,
              ny: ny,
              baseDate: baseTime['baseDate']!,
              baseTime: baseTime['baseTime']!,
              client: httpClient,
              apiKey: kmaApiKey,
              now: now,
            );
          },
        );
        _putUltraFcstCache(gridKey, (fetchedAt: now, data: data), now: now);
        return _EndpointFetchResult<KoreaUltraShortForecastData>(
          data: data,
          isLiveOrFresh: true,
          isLiveNetwork: true,
          fetchedAt: now,
        );
      } catch (error) {
        if (_isRateLimitError(error)) {
          _ultraFcstCooldownUntil = now.add(_rateLimitCooldown);
        }
        LoggerUtils.warning(
          'KMA 초단기예보 실패: 단기예보/초단기실황으로 계속합니다',
          tag: 'WEATHER',
          data: {'errorType': error.runtimeType.toString()},
        );
        if (cached != null && now.difference(cached.fetchedAt) <= _ultraFcstStaleTtl) {
          return _EndpointFetchResult<KoreaUltraShortForecastData>(
            data: cached.data,
            isLiveOrFresh: false,
            isLiveNetwork: false,
            fetchedAt: cached.fetchedAt,
            error: error,
          );
        }
        return _EndpointFetchResult<KoreaUltraShortForecastData>(error: error);
      } finally {
        unawaited(_ultraFcstInFlight.remove(gridKey));
      }
    }();

    _ultraFcstInFlight[gridKey] = future;
    return future;
  }

  Future<_EndpointFetchResult<KoreaObservationData>> _fetchObservation({
    required int nx,
    required int ny,
    required String gridKey,
    required DateTime now,
    bool forceRefresh = false,
  }) async {
    final cached = _ncstCache[gridKey];
    if (!forceRefresh &&
        cached != null &&
        now.difference(cached.fetchedAt) < _ncstFreshTtl) {
      return _EndpointFetchResult(
        data: cached.data,
        isLiveOrFresh: true,
        isLiveNetwork: false,
        fetchedAt: cached.fetchedAt,
      );
    }

    if (_ncstCooldownUntil != null && now.isBefore(_ncstCooldownUntil!)) {
      if (cached != null && now.difference(cached.fetchedAt) <= _ncstStaleTtl) {
        return _EndpointFetchResult(
          data: cached.data,
          isLiveOrFresh: false,
          isLiveNetwork: false,
          fetchedAt: cached.fetchedAt,
          error: 'rate_limit_cooldown',
        );
      }
      return const _EndpointFetchResult(error: 'rate_limit_cooldown');
    }

    final existing = _ncstInFlight[gridKey];
    if (existing != null) return existing;

    final future = () async {
      try {
        final data = await _withPreviousBaseOnNoData(
          now,
          const Duration(hours: 1),
          (at) {
            final baseTime = KoreaWeatherService.getCurrentObservationBaseTime(
              now: at,
            );
            return KoreaWeatherService.getCurrentObservation(
              nx: nx,
              ny: ny,
              baseDate: baseTime['baseDate']!,
              baseTime: baseTime['baseTime']!,
              client: httpClient,
              apiKey: kmaApiKey,
            );
          },
        );
        _putNcstCache(gridKey, (fetchedAt: now, data: data), now: now);
        return _EndpointFetchResult<KoreaObservationData>(
          data: data,
          isLiveOrFresh: true,
          isLiveNetwork: true,
          fetchedAt: now,
        );
      } catch (error) {
        if (_isRateLimitError(error)) {
          _ncstCooldownUntil = now.add(_rateLimitCooldown);
        }
        LoggerUtils.warning(
          'KMA 초단기실황 실패: 예보 데이터로 계속합니다',
          tag: 'WEATHER',
          data: {'errorType': error.runtimeType.toString()},
        );
        if (cached != null && now.difference(cached.fetchedAt) <= _ncstStaleTtl) {
          return _EndpointFetchResult<KoreaObservationData>(
            data: cached.data,
            isLiveOrFresh: false,
            isLiveNetwork: false,
            fetchedAt: cached.fetchedAt,
            error: error,
          );
        }
        return _EndpointFetchResult<KoreaObservationData>(error: error);
      } finally {
        unawaited(_ncstInFlight.remove(gridKey));
      }
    }();

    _ncstInFlight[gridKey] = future;
    return future;
  }

  Future<AirQuality> _fetchAirQualitySafely({
    required double latitude,
    required double longitude,
    required String address,
  }) async {
    final port = airQualityPort;
    if (port == null) return const AirQuality.unavailable();

    try {
      return await port
          .getAirQuality(
            latitude: latitude,
            longitude: longitude,
            address: address.isEmpty ? null : address,
          )
          .timeout(_airQualityTimeout);
    } catch (error) {
      LoggerUtils.warning(
        '대기질 조회 비차단 폴백 (unavailable)',
        tag: 'WEATHER',
        data: {'errorType': error.runtimeType.toString()},
      );
      return const AirQuality.unavailable();
    }
  }

  Future<List<WeatherWarning>> _fetchWarningsSafely({
    required String address,
  }) async {
    final service = warningService;
    if (service == null) return const [];

    try {
      return await service
          .getActiveWarnings(address: address.isEmpty ? null : address)
          .timeout(_auxiliaryTimeout);
    } catch (error) {
      LoggerUtils.warning(
        '기상특보 조회 비차단 폴백 (empty)',
        tag: 'WEATHER',
        data: {'errorType': error.runtimeType.toString()},
      );
      return const [];
    }
  }

  Future<int?> _fetchUvIndexSafely({
    required double latitude,
    required double longitude,
    required String address,
  }) async {
    final service = uvIndexService;
    if (service == null) return null;

    try {
      return await service
          .getUvIndex(
            latitude: latitude,
            longitude: longitude,
            address: address.isEmpty ? null : address,
          )
          .timeout(_auxiliaryTimeout);
    } catch (error) {
      LoggerUtils.warning(
        '자외선지수(V5) 조회 비차단 폴백 (heuristic)',
        tag: 'WEATHER',
        data: {'errorType': error.runtimeType.toString()},
      );
      return null;
    }
  }

  Weather? _fallbackCachedWeather({
    required String gridKey,
    required DateTime now,
    required String address,
    required AirQuality airQuality,
    required List<WeatherWarning> warnings,
    required String reason,
  }) {
    final cached = _weatherCache[gridKey];
    if (cached == null) return null;
    if (now.difference(cached.cachedAt) > _weatherStaleTtl) {
      return null;
    }
    return cached.weather.copyWith(
      location: address.isNotEmpty ? address : cached.weather.location,
      isStale: true,
      staleReason: reason,
      airQuality: airQuality.isAvailable ? airQuality : cached.weather.airQuality,
      weatherWarnings: warnings.isNotEmpty ? warnings : cached.weather.weatherWarnings,
    );
  }

  Weather _createWeatherEntity({
    required double latitude,
    required double longitude,
    required String address,
    required KoreaWeatherData weatherData,
    required AirQuality airQuality,
    required List<WeatherWarning> warnings,
    required int? remoteUvIndex,
    required DateTime now,
    DateTime? lastUpdated,
    required bool isStale,
    String? staleReason,
  }) {
    final temperature = weatherData.temperature;
    if (temperature == null) {
      throw StateError('KMA temperature is unavailable');
    }

    final skyCondition = weatherData.skyCondition ?? 'unknown';
    final precipitationType = weatherData.precipitationType ?? 'unknown';

    // BUG-02: D-1 ASOS is excluded from realtime path. Without a realtime
    // visibility/pressure adapter, pressure stays unavailable and visibility comes
    // from heuristic derivation with explicit provenance. UV prefers LivingWthrIdxServiceV5
    // (`forecastDerived`) and falls back to `DerivedWeatherMetrics.uvIndex` (`heuristicEstimated`).
    const visibilityProvenance = ObservationProvenance.heuristicEstimated;
    final uvProvenance = remoteUvIndex != null
        ? ObservationProvenance.forecastDerived
        : ObservationProvenance.heuristicEstimated;
    const pressureProvenance = ObservationProvenance.unavailable;

    final visibility = DerivedWeatherMetrics.visibilityKm(
      humidity: weatherData.humidity,
      precipitation: weatherData.precipitation,
      skyCondition: skyCondition,
      precipitationType: precipitationType,
    );
    final uvIndex =
        remoteUvIndex ??
        DerivedWeatherMetrics.uvIndex(
          time: now,
          latitude: latitude,
          longitude: longitude,
          skyCondition: skyCondition,
          precipitationType: precipitationType,
        );

    final isHeavyRainWarning = warnings.any(
      (w) => w.kind == WeatherWarningKind.heavyRain,
    );
    final isHeavySnowWarning = warnings.any(
      (w) => w.kind == WeatherWarningKind.heavySnow,
    );

    final condition = KoreaWeatherService.conditionFor(
      skyCondition,
      precipitationType,
      precipitationMm: weatherData.precipitation,
      snowDepthCm: weatherData.snowDepthCm,
      lightningStrength: weatherData.lightningStrength,
      visibilityProvenance: visibilityProvenance,
      visibilityKm: visibility,
      isHeavyRainWarning: isHeavyRainWarning,
      isHeavySnowWarning: isHeavySnowWarning,
    );
    final description = KoreaWeatherService.descriptionFor(condition);
    final normalizedCondition = WeatherConditionType.resolve(
      condition: condition,
      skyCondition: skyCondition,
      precipitationType: precipitationType,
      precipitationTypeCode: weatherData.precipitationTypeCode,
      precipitationMm: weatherData.precipitation,
      snowDepthCm: weatherData.snowDepthCm,
      lightningStrength: weatherData.lightningStrength,
      visibilityProvenance: visibilityProvenance,
      visibilityKm: visibility,
      isHeavyRainWarning: isHeavyRainWarning,
      isHeavySnowWarning: isHeavySnowWarning,
    );

    final solar = SolarTimes.forDate(
      date: now,
      latitude: latitude,
      longitude: longitude,
    );

    final feelsLike =
        weatherData.feelsLike ??
        DerivedWeatherMetrics.feelsLike(
          temperatureC: temperature,
          month: now.month,
          humidity: weatherData.humidity,
          windSpeedMs: weatherData.windSpeed,
        );

    return Weather(
      location: address,
      latitude: latitude,
      longitude: longitude,
      temperature: temperature,
      condition: condition,
      description: description,
      maxTemperature: weatherData.maxTemperature,
      minTemperature: weatherData.minTemperature,
      humidity: weatherData.humidity,
      windSpeed: weatherData.windSpeed,
      windDirection: weatherData.windDirection,
      windSpeedLabel: weatherData.windSpeedLabel,
      pressure: null,
      visibility: visibility,
      uvIndex: uvIndex,
      feelsLike: feelsLike,
      precipitation: weatherData.precipitation,
      precipitationProbability:
          weatherData.precipitationProbability ??
          DerivedWeatherMetrics.precipitationProbability(
            precipitation: weatherData.precipitation,
            precipitationType: precipitationType,
            skyCondition: skyCondition,
          ),
      precipitationType: precipitationType,
      precipitationTypeCode: weatherData.precipitationTypeCode,
      skyCondition: skyCondition,
      skyCode: weatherData.skyCode,
      snowDepthCm: weatherData.snowDepthCm,
      lightningStrength: weatherData.lightningStrength,
      sunrise: weatherData.sunrise ?? solar?.sunrise,
      sunset: weatherData.sunset ?? solar?.sunset,
      icon: condition,
      lastUpdated: lastUpdated ?? now,
      dataSource: 'korea_weather_api',
      hourlyForecast: weatherData.hourlyForecast,
      visibilityProvenance: visibilityProvenance,
      uvProvenance: uvProvenance,
      pressureProvenance: pressureProvenance,
      airQuality: airQuality,
      weatherWarnings: warnings,
      normalizedCondition: normalizedCondition,
      isStale: isStale,
      staleReason: staleReason,
    );
  }

  /// KMA answers `NO_DATA (03)` when a base time is due but not yet published
  /// (late release). Retry once with the previous base time instead of failing.
  static Future<T> _withPreviousBaseOnNoData<T>(
    DateTime now,
    Duration previousBaseOffset,
    Future<T> Function(DateTime at) fetch,
  ) async {
    try {
      return await fetch(now);
    } on ServerException catch (error) {
      if (!error.message.contains('(03)')) rethrow;
      LoggerUtils.warning(
        'KMA 발표 지연(NO_DATA): 이전 발표 시각으로 재시도',
        tag: 'WEATHER',
      );
      return fetch(now.subtract(previousBaseOffset));
    }
  }

  static bool _isRateLimitError(Object error) {
    return error is ServerException && error.statusCode == 429;
  }

  static String _deriveFailureReason(List<Object?> errors) {
    for (final error in errors) {
      if (_isRateLimitError(error ?? Object())) {
        return 'rate_limit_429';
      }
    }
    return 'live_api_unavailable';
  }
}
