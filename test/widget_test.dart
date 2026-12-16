import 'dart:async';

// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:dartz/dartz.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:weather_app/app/bootstrap/app_provider_overrides.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/core/theme/app_text_styles.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/widgets/forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/hourly_forecast_card.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/main.dart';
import 'package:weather_app/shared/errors/failures.dart';

void main() {
  testWidgets('Weather app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides,
        child: const WeatherApp(),
      ),
    );

    // Verify that the app loads
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('앱은 한국어 Material 문구를 쓰고 접근성 글자 배율을 1.5배로 제한한다', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      ProviderScope(
        overrides: appProviderOverrides,
        child: const WeatherApp(),
      ),
    );

    final context = tester.element(find.byType(Navigator).first);
    expect(MaterialLocalizations.of(context).backButtonTooltip, '뒤로');
    expect(MediaQuery.textScalerOf(context).scale(10), 15);
  });

  testWidgets('selected search address reloads weather on the existing home page', (
    WidgetTester tester,
  ) async {
    final repository = _RecordingWeatherRepository();
    const first = WeatherRouteArgs(
      latitude: 35.1859,
      longitude: 129.0797,
      address: '부산광역시 연제구 연산제5동',
    );
    const second = WeatherRouteArgs(
      latitude: 37.5509,
      longitude: 127.1478,
      address: '서울특별시 강동구 암사제1동',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: WeatherPageNew(routeArgs: first)),
      ),
    );
    await tester.pump();
    expect(find.text('연제구 연산제5동'), findsOneWidget);
    expect(find.text('부산광역시 · ${AppStrings.selectedLocationSubtitle}'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: WeatherPageNew(routeArgs: second)),
      ),
    );
    await tester.pump();

    expect(find.text('강동구 암사제1동'), findsOneWidget);
    expect(repository.addresses, [first.address, second.address]);
  });

  testWidgets('hero shows high/low above feels-like temperature', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRepositoryProvider.overrideWithValue(
            _RecordingWeatherRepository(),
          ),
        ],
        child: const MaterialApp(
          home: WeatherPageNew(
            routeArgs: WeatherRouteArgs(
              latitude: 37.5665,
              longitude: 126.9780,
              address: '서울특별시',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final highLowFinder = find.text('오늘 최고 28° / 최저 21°');
    final feelsLikeFinder = find.text('체감온도 25°');
    final highLow = tester.getTopLeft(highLowFinder);
    final feelsLike = tester.getTopLeft(feelsLikeFinder);
    expect(feelsLike.dy, greaterThan(highLow.dy));

    final highLowText = tester.widget<Text>(highLowFinder);
    final feelsLikeText = tester.widget<Text>(feelsLikeFinder);
    final conditionText = tester.widget<Text>(find.text('맑음'));
    final tempText = tester.widget<Text>(find.text('23°'));

    for (final text in [highLowText, feelsLikeText]) {
      expect(text.style?.fontSize, AppTextStyles.bodyMedium.fontSize);
      expect(text.style?.fontSize, 15.0);
      expect(text.style?.fontWeight, FontWeight.w500);
      expect(text.style?.height, 1.4);
      expect(
        text.style!.fontSize!,
        lessThan(conditionText.style!.fontSize!),
      );
      expect(
        text.style!.fontSize!,
        lessThan(tempText.style!.fontSize!),
      );
    }
  });

  testWidgets('shows daily forecast after the separate request completes', (
    tester,
  ) async {
    final repository = _DelayedForecastWeatherRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: WeatherPageNew(
            routeArgs: WeatherRouteArgs(
              latitude: 37.5665,
              longitude: 126.9780,
              address: '서울특별시',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    repository.completeForecast();
    await tester.pump();

    expect(find.text('주간 예보'), findsOneWidget);
  });

  testWidgets('uses the cloud rain icon for rainy daily forecasts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ForecastCard(
          forecast: [
            WeatherForecast(
              date: DateTime(2026, 8, 31),
              maxTemperature: 30,
              minTemperature: 22,
              condition: 'rainy',
              description: '비',
              humidity: 80,
              windSpeed: 1.2,
              precipitationAmount: '5.0~9.9mm',
              icon: 'rainy',
              hourlyForecast: [
                HourlyWeather(
                  time: DateTime(2026, 8, 31, 12),
                  temperature: 27,
                  condition: 'rainy',
                  precipitationProbability: 60,
                  precipitationAmount: '5.0~9.9mm',
                ),
              ],
            ),
          ],
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byType(Icon).first);
    expect(icon.icon, CupertinoIcons.cloud_rain_fill);
    expect(icon.color, AppColors.rainy);
    expect(find.text('강수 확률 60%'), findsOneWidget);
    expect(find.textContaining('5.0~9.9mm'), findsNothing);
  });

  testWidgets('shows precipitation amount in hourly forecasts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HourlyForecastCard(
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 8, 31, 12),
              temperature: 27,
              condition: 'rainy',
              precipitationProbability: 80,
              precipitationAmount: '5.0mm',
            ),
            HourlyWeather(
              time: DateTime(2026, 8, 31, 13),
              temperature: 26,
              condition: 'cloudy',
              precipitationProbability: 40,
            ),
          ],
          fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
        ),
      ),
    );

    final probability = tester.getTopLeft(find.text('80%'));
    final temperature = tester.getTopLeft(find.text('27°'));
    final amount = tester.getTopLeft(find.text('5.0mm'));
    final probabilityWithoutAmount = tester.getTopLeft(find.text('40%'));

    expect(probability.dy, greaterThan(temperature.dy));
    expect(amount.dy, greaterThan(probability.dy));
    expect(probabilityWithoutAmount.dy, closeTo(probability.dy, 0.1));
  });

  testWidgets('uses the neighboring text color for the current hourly label', (
    tester,
  ) async {
    final fg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day);
    await tester.pumpWidget(
      MaterialApp(
        home: HourlyForecastCard(
          forecast: [
            HourlyWeather(
              time: DateTime.now(),
              temperature: 27,
              condition: 'sunny',
              precipitationProbability: 0,
            ),
            HourlyWeather(
              time: DateTime.now().add(const Duration(hours: 1)),
              temperature: 28,
              condition: 'sunny',
              precipitationProbability: 0,
            ),
          ],
          fg: fg,
        ),
      ),
    );

    final currentLabel = tester.widget<Text>(find.text(AppStrings.currentTime));
    expect(currentLabel.style?.color, fg.textSecondary);
  });

  testWidgets('expands a daily forecast into its hourly forecast', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day);
    await tester.pumpWidget(
      MaterialApp(
        home: ForecastCard(
          forecast: [
            WeatherForecast(
              date: today,
              maxTemperature: 30,
              minTemperature: 22,
              condition: 'sunny',
              description: '맑음',
              humidity: 50,
              windSpeed: 1.2,
              icon: 'sunny',
              hourlyForecast: [
                HourlyWeather(
                  time: today.add(const Duration(hours: 13)),
                  temperature: 28,
                  condition: 'sunny',
                  precipitationProbability: 10,
                ),
              ],
            ),
          ],
          fg: fg,
        ),
      ),
    );

    expect(find.text('13시'), findsNothing);
    final initialRotation = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(initialRotation.turns, 0.0);

    await tester.tap(find.text(AppStrings.today));
    await tester.pumpAndSettle();

    expect(find.text('13시'), findsOneWidget);
    final expandedRotation = tester.widget<AnimatedRotation>(
      find.byType(AnimatedRotation),
    );
    expect(expandedRotation.turns, 0.5);
    final arrowIcon = tester.widget<Icon>(
      find.byIcon(Icons.keyboard_arrow_down_rounded),
    );
    expect(arrowIcon.color, fg.accentButter);
  });

  testWidgets('opens the temporary weather icon preview', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRepositoryProvider.overrideWithValue(
            _RecordingWeatherRepository(),
          ),
        ],
        child: const MaterialApp(
          home: WeatherPageNew(
            routeArgs: WeatherRouteArgs(
              latitude: 37.5665,
              longitude: 126.9780,
              address: '서울특별시',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();

    expect(find.text(AppStrings.weatherIconPreview), findsOneWidget);
    expect(find.text(AppStrings.rainy), findsOneWidget);
    expect(find.text(AppStrings.snowy), findsOneWidget);
  });

  test('header address keeps 시군구·읍면동 and moves 시도 to the subtitle', () {
    expect(splitHeaderAddress('서울특별시 종로구 수송동'), (
      primary: '종로구 수송동',
      region: '서울특별시',
    ));
    expect(splitHeaderAddress('전남광주통합특별시 목포시 용당1동'), (
      primary: '목포시 용당1동',
      region: '전남광주통합특별시',
    ));
    expect(splitHeaderAddress('세종특별자치시 보람동'), (
      primary: '보람동',
      region: '세종특별자치시',
    ));
    expect(splitHeaderAddress('경기도 수원시 장안구 정자1동').primary, '수원시 장안구 정자1동');
    expect(splitHeaderAddress('서울특별시'), (primary: '서울특별시', region: null));
    expect(splitHeaderAddress('역삼동'), (primary: '역삼동', region: null));
  });

  for (final (failure, title, showsSearch, showsSettings) in [
    (const PermissionFailure(), AppStrings.errorPermission, true, true),
    (const LocationFailure(), AppStrings.errorLocation, true, false),
    (const NetworkFailure(), AppStrings.weatherLoadFailed, false, false),
  ]) {
    testWidgets('current location error shows guidance for ${failure.code.name}', (
      tester,
    ) async {
      var settingsOpened = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            weatherRepositoryProvider.overrideWithValue(
              _RecordingWeatherRepository(currentLocationFailure: failure),
            ),
            openAppSettingsProvider.overrideWithValue(() async {
              settingsOpened++;
              return true;
            }),
          ],
          child: const MaterialApp(home: WeatherPageNew()),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text(title), findsOneWidget);
      expect(find.text(AppStrings.retry), findsOneWidget);
      expect(
        find.byKey(const ValueKey('weather_error_search_button')),
        showsSearch ? findsOneWidget : findsNothing,
      );
      final settingsButton = find.byKey(const ValueKey('weather_error_settings_button'));
      expect(settingsButton, showsSettings ? findsOneWidget : findsNothing);
      if (showsSettings) {
        await tester.tap(settingsButton);
        expect(settingsOpened, 1);
      }
    });
  }
}

class _RecordingWeatherRepository implements WeatherRepository {
  final addresses = <String>[];
  final Failure currentLocationFailure;

  _RecordingWeatherRepository({
    this.currentLocationFailure = const NetworkFailure(),
  });

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async => Left(currentLocationFailure);

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async => const Left(NetworkFailure());

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async {
    final resolvedAddress = address ?? '';
    addresses.add(resolvedAddress);
    return Right(
      Weather(
        location: resolvedAddress,
        latitude: lat,
        longitude: lon,
        temperature: 23,
        condition: 'sunny',
        description: '맑음',
        maxTemperature: 28,
        minTemperature: 21,
        feelsLike: 25,
        humidity: 50,
        windSpeed: 1.2,
        windDirection: 180,
        pressure: 1012,
        visibility: 10,
        uvIndex: 4,
        precipitation: 0,
        precipitationType: 'none',
        skyCondition: 'clear',
        sunrise: null,
        sunset: null,
        icon: 'sunny',
        lastUpdated: DateTime(2026, 8, 14),
        dataSource: 'test',
      ),
    );
  }

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecast(
    String location, {
    bool forceRefresh = false,
  }) async => const Right([]);

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) async => const Right([]);
}

class _DelayedForecastWeatherRepository extends _RecordingWeatherRepository {
  final _forecastCompleter = Completer<Either<Failure, List<WeatherForecast>>>();

  @override
  Future<Either<Failure, List<WeatherForecast>>> getWeatherForecastByCoordinates(
    double lat,
    double lon, {
    bool forceRefresh = false,
  }) => _forecastCompleter.future;

  void completeForecast() {
    _forecastCompleter.complete(
      Right([
        WeatherForecast(
          date: DateTime(2026, 8, 31),
          maxTemperature: 30,
          minTemperature: 22,
          condition: 'sunny',
          description: '맑음',
          humidity: 50,
          windSpeed: 1.2,
          icon: 'sunny',
        ),
      ]),
    );
  }
}
