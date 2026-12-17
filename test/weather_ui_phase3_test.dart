import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/core/theme/app_text_styles.dart';
import 'package:weather_app/features/weather/api/weather_route.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/air_quality.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/observation_provenance.dart';
import 'package:weather_app/features/weather/domain/entities/weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/domain/entities/weather_warning.dart';
import 'package:weather_app/features/weather/domain/repositories/weather_repository.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_background.dart';
import 'package:weather_app/features/weather/presentation/background/weather_effect_overlay.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_page_new.dart';
import 'package:weather_app/features/weather/presentation/widgets/air_quality_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/card_precipitation_cap.dart';
import 'package:weather_app/features/weather/presentation/widgets/forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/glass_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/hourly_forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_details_card.dart';
import 'package:weather_app/shared/errors/failures.dart';

class _FakeWeatherRepository implements WeatherRepository {
  final Weather weather;

  _FakeWeatherRepository({required this.weather});

  @override
  Future<Either<Failure, Weather>> getCurrentWeather(
    String location, {
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, Weather>> getCurrentLocationWeather({
    bool forceRefresh = false,
  }) async => Right(weather);

  @override
  Future<Either<Failure, Weather>> getCurrentWeatherByCoordinates(
    double lat,
    double lon, {
    String? address,
    bool forceRefresh = false,
  }) async => Right(weather);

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

Weather _sampleWeather({
  double temperature = 26,
  double? maxTemperature = 29,
  double? minTemperature = 20,
  double? feelsLike = 27,
  String condition = 'sunny',
  String skyCondition = 'clear',
  String precipitationType = 'none',
  int? skyCode = 1,
  int? precipitationTypeCode = 0,
  double? precipitation = 0,
  double? windSpeed = 3.2,
  int? windDirection = 315,
  int? uvIndex = 5,
  ObservationProvenance uvProvenance = ObservationProvenance.forecastDerived,
  List<WeatherWarning> warnings = const [],
}) {
  final now = DateTime.now();
  return Weather(
    location: '서울특별시 종로구',
    latitude: 37.5665,
    longitude: 126.9780,
    temperature: temperature,
    condition: condition,
    description: '맑음',
    maxTemperature: maxTemperature,
    minTemperature: minTemperature,
    feelsLike: feelsLike,
    humidity: 60,
    windSpeed: windSpeed,
    windDirection: windDirection,
    pressure: 1012,
    visibility: 12.0,
    uvIndex: uvIndex,
    precipitation: precipitation,
    precipitationProbability: 30,
    precipitationType: precipitationType,
    precipitationTypeCode: precipitationTypeCode,
    skyCondition: skyCondition,
    skyCode: skyCode,
    sunrise: now.subtract(const Duration(hours: 6)),
    sunset: now.add(const Duration(hours: 6)),
    icon: condition,
    lastUpdated: now,
    dataSource: 'korea_weather_api',
    visibilityProvenance: ObservationProvenance.heuristicEstimated,
    uvProvenance: uvProvenance,
    airQuality: AirQuality.fromMeasurements(
      pm10: 25,
      pm25: 12,
      stationName: '종로구',
    ),
    weatherWarnings: warnings,
    hourlyForecast: [
      HourlyWeather(
        time: DateTime(2026, 7, 15, 13, 0),
        temperature: 26,
        condition: condition,
        precipitationProbability: 20,
      ),
      HourlyWeather(
        time: DateTime(2026, 7, 15, 14, 0),
        temperature: 27,
        condition: condition,
        precipitationProbability: 30,
      ),
    ],
  );
}

void main() {
  testWidgets('날씨 화면 하단에서 데이터 출처·라이선스 화면으로 이동할 수 있다', (tester) async {
    final repo = _FakeWeatherRepository(weather: _sampleWeather());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: WeatherPageNew(
            routeArgs: WeatherRouteArgs(
              latitude: 37.5665,
              longitude: 126.9780,
              address: '서울특별시 종로구',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final button = find.byKey(const ValueKey('data_licenses_button'));
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(AppStrings.dataSourcesAndLicenses), findsOneWidget);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets(
    'Responsive mobile landscape (800x360): 2-pane 42/58 split, scaled temp, BoxFit.contain & 48% SVG clamp',
    (tester) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _FakeWeatherRepository(weather: weather);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.5665,
                longitude: 126.9780,
                address: '서울특별시 종로구',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // 42% left pane (336) + 58% right pane (464)
      final expandedList = tester
          .widgetList<Expanded>(find.byType(Expanded))
          .where((w) => w.flex == 42 || w.flex == 58)
          .toList();
      expect(expandedList.map((w) => w.flex), containsAll([42, 58]));

      // Hero temperature scaled down from 84pt to displayLarge range (40~56pt)
      final tempText = tester.widget<Text>(find.text('26°').first);
      expect(tempText.style?.fontSize, inInclusiveRange(40, 56));
      expect(tempText.style?.fontFamily, AppTextStyles.displayLarge.fontFamily);

      // Silhouette SVG uses BoxFit.contain + bottomRight + height <= 48% of 360 (172.8)
      final svgFinder = find.byType(SvgPicture);
      expect(svgFinder, findsOneWidget);
      final svg = tester.widget<SvgPicture>(svgFinder);
      expect(svg.fit, BoxFit.contain);
      expect(svg.alignment, Alignment.bottomRight);
      expect(tester.getSize(svgFinder).height, lessThanOrEqualTo(360 * 0.48 + 0.1));
    },
  );

  testWidgets(
    'Responsive tablet (1024x768): Center ConstrainedBox(maxWidth: 720), 92dp celestial, silhouette non-intruding',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final weather = _sampleWeather();
      final repo = _FakeWeatherRepository(weather: weather);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.5665,
                longitude: 126.9780,
                address: '서울특별시 종로구',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Centered single column constrained to maxWidth 720
      final customScrollSize = tester.getSize(find.byType(CustomScrollView));
      expect(customScrollSize.width, 720);

      // Celestial size is 92dp on tablet
      final sunBodySize = tester.getSize(find.byKey(const ValueKey('sun_body')));
      expect(sunBodySize.width, 92.0);
      expect(sunBodySize.height, 92.0);

      // Silhouette stays bottom-aligned and <= 55% height, never intruding on top Hero
      final svgFinder = find.byType(SvgPicture);
      final svg = tester.widget<SvgPicture>(svgFinder);
      expect(svg.fit, BoxFit.contain);
      final svgRect = tester.getRect(svgFinder);
      expect(svgRect.height, lessThanOrEqualTo(768 * 0.55 + 0.1));
      expect(svgRect.top, greaterThanOrEqualTo(768 * 0.45 - 0.1));
    },
  );

  testWidgets(
    'Large font accessibility (textScaler: 1.5x): zero overflow across details, summary, hourly & daily cards',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fg = SceneForeground.of(WeatherScene.rain, TimeOfDayBand.day);
      final weather = _sampleWeather(
        condition: 'rain',
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        skyCode: 4,
        precipitationTypeCode: 1,
        precipitation: 12.0,
        windSpeed: 10.2,
        warnings: const [
          WeatherWarning(
            title: '강풍주의보',
            kind: WeatherWarningKind.strongWind,
          ),
        ],
      );
      final forecast = [
        WeatherForecast(
          date: DateTime(2026, 7, 15),
          minTemperature: 20,
          maxTemperature: 29,
          condition: 'rain',
          description: '비',
          icon: 'rain',
          humidity: 70,
          windSpeed: 5,
          hourlyForecast: weather.hourlyForecast,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    HourlyForecastCard(
                      forecast: weather.hourlyForecast,
                      fg: fg,
                      now: DateTime(2026, 7, 15, 13, 0),
                    ),
                    ForecastCard(forecast: forecast, fg: fg),
                    WeatherSummaryCard(weather: weather, fg: fg),
                    AirQualityCard(airQuality: weather.airQuality, fg: fg),
                    WeatherDetailsCard(weather: weather, fg: fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Expand ForecastCard hourly row at 1.5x text scale
      final inkWell = find.descendant(
        of: find.byType(ForecastCard),
        matching: find.byType(InkWell),
      );
      await tester.tap(inkWell.first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Verify _DetailTile uses ConstrainedBox(minHeight: 104)
      final tileConstrainedBoxes = tester
          .widgetList<ConstrainedBox>(
            find.descendant(
              of: find.byType(WeatherDetailsCard),
              matching: find.byType(ConstrainedBox),
            ),
          )
          .where((box) => box.constraints.minHeight == 104);
      expect(tileConstrainedBoxes.length, greaterThanOrEqualTo(6));

      // Verify WeatherSummaryCard uses Wrap for label + icon
      expect(
        find.descendant(
          of: find.byType(WeatherSummaryCard),
          matching: find.byType(Wrap),
        ),
        findsNWidgets(3),
      );
    },
  );

  testWidgets(
    'Scene stack uses ExcludeSemantics + RepaintBoundary; disableAnimations freezes overlay & disables blur',
    (tester) async {
      final weather = _sampleWeather(
        condition: 'thunderstorm',
        skyCondition: 'cloudy',
        precipitationType: 'rain',
        skyCode: 4,
        precipitationTypeCode: 1,
      );
      final fg = SceneForeground.of(WeatherScene.thunderstorm, TimeOfDayBand.day);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Stack(
              children: [
                WeatherSceneStack.fromWeather(
                  weather: weather,
                  scene: WeatherScene.thunderstorm,
                  band: TimeOfDayBand.day,
                ),
                Center(
                  child: GlassCard(
                    tint: fg.glassTint,
                    borderColor: fg.glassBorder,
                    child: const Text('Card'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // ExcludeSemantics & single RepaintBoundary inside WeatherSceneStack
      expect(
        find.descendant(
          of: find.byType(WeatherSceneStack),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(WeatherSceneStack),
          matching: find.byType(RepaintBoundary),
        ),
        findsOneWidget,
      );

      // AnimatedSwitcher duration is Duration.zero when disableAnimations is true
      final switcher = tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
      expect(switcher.duration, Duration.zero);

      // No BackdropFilter in GlassCard when disableAnimations is true
      expect(
        find.descendant(
          of: find.byType(GlassCard),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // Pumping 8s under disableAnimations does not advance ticker or crash
      await tester.pump(const Duration(seconds: 8));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppLifecycleState.paused stops WeatherEffectOverlay Ticker and resumed restarts it',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WeatherEffectOverlay(
            scene: WeatherScene.rain,
            band: TimeOfDayBand.day,
          ),
        ),
      );
      await tester.pump();

      // Active ticker during resumed state -> advancing frame advances animation without error
      await tester.pump(const Duration(milliseconds: 32));

      // Pause app lifecycle -> ticker stops and does not schedule frames
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);

      // Resume -> cleanly restarts
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 32));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WeatherPageNew top bar omits manual power-save toggle while keeping favorites/search, warning banner, and blurred GlassCards',
    (tester) async {
      final weather = _sampleWeather(
        uvIndex: 8,
        uvProvenance: ObservationProvenance.forecastDerived,
        windSpeed: 4.0,
        warnings: const [
          WeatherWarning(
            title: '강풍주의보',
            kind: WeatherWarningKind.strongWind,
          ),
        ],
      );
      final repo = _FakeWeatherRepository(weather: weather);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: WeatherPageNew(
              routeArgs: WeatherRouteArgs(
                latitude: 37.5665,
                longitude: 126.9780,
                address: '서울특별시 종로구',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Top bar omits power_save_toggle and keeps favorites & search buttons
      expect(find.byKey(const ValueKey('power_save_toggle')), findsNothing);
      expect(find.byIcon(Icons.star_border_rounded), findsOneWidget);
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);

      // Warning banner & GlassCards are blurred by default
      expect(find.byType(BackdropFilter), findsWidgets);
      expect(find.text('강풍주의보'), findsOneWidget);

      // Scroll to WeatherDetailsCard -> strongWindBadge active & no 추정 badge
      await tester.scrollUntilVisible(
        find.byType(WeatherDetailsCard),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text(AppStrings.strongWindBadge), findsOneWidget);
      expect(find.text('추정'), findsNothing);
    },
  );

  testWidgets(
    'GlassCard skips BackdropFilter and boosts tint alpha when disableAnimations is true',
    (tester) async {
      for (final baseTint in const [
        AppColors.lightGlassTint,
        AppColors.smokedGlass,
      ]) {
        const borderColor = Colors.white24;

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: GlassCard(
                key: ValueKey(baseTint.toARGB32()),
                tint: baseTint,
                borderColor: borderColor,
                child: const Text('Reduced motion card'),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(BackdropFilter), findsNothing);
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(GlassCard),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        expect(
          decoration.color!.a,
          closeTo(
            (baseTint.a + GlassCard.reducedMotionAlphaBoost).clamp(0.0, 0.92),
            0.01,
          ),
        );
      }
    },
  );

  test(
    'WeatherSceneStack.fromWeather strengthens windSpeed on strongWind/typhoon warnings',
    () {
      final calmWeatherWithWarning = _sampleWeather(
        windSpeed: 2.0,
        warnings: const [
          WeatherWarning(title: '강풍경보', kind: WeatherWarningKind.strongWind),
        ],
      );
      final stack = WeatherSceneStack.fromWeather(
        weather: calmWeatherWithWarning,
        scene: WeatherScene.clear,
        band: TimeOfDayBand.day,
      );
      expect(stack.windSpeed, greaterThanOrEqualTo(10.5));
    },
  );

  test('resolveCardPrecipitationProfile caps snow heights and enables rain splashes', () {
    final none = resolveCardPrecipitationProfile(PrecipitationKind.none);
    expect(none.isActive, isFalse);

    final snow = resolveCardPrecipitationProfile(PrecipitationKind.snow);
    final snowHeavy = resolveCardPrecipitationProfile(PrecipitationKind.snowHeavy);
    expect(snow.hasSnow, isTrue);
    expect(snow.hasRain, isFalse);
    expect(snow.maxSnowHeight, inInclusiveRange(4.0, 12.0));
    expect(snowHeavy.maxSnowHeight, greaterThan(snow.maxSnowHeight));
    expect(snowHeavy.maxSnowHeight, lessThanOrEqualTo(12.0));

    final rain = resolveCardPrecipitationProfile(PrecipitationKind.rain);
    final rainHeavy = resolveCardPrecipitationProfile(PrecipitationKind.rainHeavy);
    expect(rain.hasRain, isTrue);
    expect(rain.hasSnow, isFalse);
    expect(rainHeavy.splashRatePerSec, greaterThan(rain.splashRatePerSec));

    final sleet = resolveCardPrecipitationProfile(PrecipitationKind.sleet);
    expect(sleet.hasSnow, isTrue);
    expect(sleet.hasRain, isTrue);
  });

  testWidgets(
    'HourlyForecastCard CardPrecipitationCap skips paint on none, animates snow/rain, and pauses on lifecycle',
    (tester) async {
      final fg = SceneForeground.of(WeatherScene.snow, TimeOfDayBand.night);
      final forecast = [
        HourlyWeather(
          time: DateTime(2026, 7, 15, 23, 0),
          temperature: -2,
          condition: 'snow',
          precipitationProbability: 80,
        ),
      ];

      // 1) PrecipitationKind.none renders no cap CustomPaint
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HourlyForecastCard(
              forecast: forecast,
              fg: fg,
              precipitationKind: PrecipitationKind.none,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('card_precipitation_cap_paint')), findsNothing);

      // 2) Snow renders cap paint and advances frames cleanly without exceptions
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HourlyForecastCard(
              forecast: forecast,
              fg: fg,
              precipitationKind: PrecipitationKind.snow,
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('card_precipitation_cap_paint')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);

      // 3) Rain renders splash paint and stops scheduling frames when paused
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HourlyForecastCard(
              forecast: forecast,
              fg: fg,
              precipitationKind: PrecipitationKind.rainHeavy,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );

  testWidgets(
    'Hero high/low & feels-like text stay single-line and overflow-free on 360dp portrait and landscape compact at 1.3x~1.5x textScaler',
    (tester) async {
      final weather = _sampleWeather(
        temperature: -15,
        maxTemperature: -12,
        minTemperature: -21,
        feelsLike: -26,
      );
      final repo = _FakeWeatherRepository(weather: weather);

      final scenarios = <({Size size, double scale, bool landscapeCompact})>[
        (size: const Size(360, 800), scale: 1.3, landscapeCompact: false),
        (size: const Size(360, 800), scale: 1.5, landscapeCompact: false),
        (size: const Size(800, 360), scale: 1.3, landscapeCompact: true),
        (size: const Size(800, 360), scale: 1.5, landscapeCompact: true),
        (size: const Size(600, 360), scale: 1.5, landscapeCompact: true),
      ];

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final scenario in scenarios) {
        tester.view.physicalSize = scenario.size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [weatherRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: scenario.size,
                  textScaler: TextScaler.linear(scenario.scale),
                  disableAnimations: true,
                ),
                child: const WeatherPageNew(
                  routeArgs: WeatherRouteArgs(
                    latitude: 37.5665,
                    longitude: 126.9780,
                    address: '서울특별시 종로구',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          tester.takeException(),
          isNull,
          reason: '${scenario.size} @ ${scenario.scale}x',
        );

        final highLowFinder = find.text('오늘 최고 -12° / 최저 -21°');
        final feelsLikeFinder = find.text('체감온도 -26°');
        expect(highLowFinder, findsOneWidget);
        expect(feelsLikeFinder, findsOneWidget);

        final highLowText = tester.widget<Text>(highLowFinder);
        final feelsLikeText = tester.widget<Text>(feelsLikeFinder);
        final conditionText = tester.widget<Text>(find.text('맑음'));
        final tempText = tester.widget<Text>(find.text('-15°'));

        for (final text in [highLowText, feelsLikeText]) {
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

        final highLowRect = tester.getRect(highLowFinder);
        final feelsLikeRect = tester.getRect(feelsLikeFinder);
        final maxRight = scenario.landscapeCompact
            ? scenario.size.width * 0.42 + 0.1
            : scenario.size.width + 0.1;

        expect(highLowRect.left, greaterThanOrEqualTo(0));
        expect(highLowRect.right, lessThanOrEqualTo(maxRight));
        expect(feelsLikeRect.left, greaterThanOrEqualTo(0));
        expect(feelsLikeRect.right, lessThanOrEqualTo(maxRight));
        expect(feelsLikeRect.top, greaterThanOrEqualTo(highLowRect.bottom - 0.1));

        // Single-line guard: rendered height stays close to one scaled line
        // rather than wrapping onto two lines.
        final maxSingleLineHeight = 15.0 * 1.4 * scenario.scale * 1.35;
        expect(
          highLowRect.height,
          lessThanOrEqualTo(maxSingleLineHeight),
          reason: '${scenario.size} @ ${scenario.scale}x high/low wrapped',
        );
        expect(
          feelsLikeRect.height,
          lessThanOrEqualTo(maxSingleLineHeight),
          reason: '${scenario.size} @ ${scenario.scale}x feels-like wrapped',
        );
      }
    },
  );
}
