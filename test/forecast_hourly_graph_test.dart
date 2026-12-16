import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/features/weather/domain/entities/hourly_weather.dart';
import 'package:weather_app/features/weather/domain/entities/weather_forecast.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/widgets/forecast_card.dart';
import 'package:weather_app/features/weather/presentation/widgets/forecast_hourly_graph.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_icon.dart';

WeatherForecast _buildDay({
  required DateTime date,
  required List<HourlyWeather> hourlyForecast,
  double minTemperature = 3,
  double maxTemperature = 10,
  String condition = 'rainy',
}) {
  return WeatherForecast(
    date: date,
    maxTemperature: maxTemperature,
    minTemperature: minTemperature,
    condition: condition,
    description: '비',
    humidity: 70,
    windSpeed: 2.5,
    icon: condition,
    hourlyForecast: hourlyForecast,
  );
}

Widget _wrapHarness({
  required Widget child,
  double textScale = 1.0,
  double width = 390,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: SizedBox(
          width: width,
          child: SingleChildScrollView(child: child),
        ),
      ),
    ),
  );
}

void main() {
  final lightFg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day);
  final darkFg = SceneForeground.of(WeatherScene.clear, TimeOfDayBand.night);

  testWidgets(
    'renders all 4 hourly data fields (time, icon with isNight, temp, pop/dash) on expand',
    (tester) async {
      final today = DateTime(2026, 12, 16);
      final slots = [
        HourlyWeather(
          time: DateTime(2026, 12, 16, 5),
          temperature: 3.2,
          condition: 'cloudy',
          precipitationProbability: 10,
        ),
        HourlyWeather(
          time: DateTime(2026, 12, 16, 9),
          temperature: 5.4,
          condition: 'rainy',
          precipitationProbability: 70,
        ),
        HourlyWeather(
          time: DateTime(2026, 12, 16, 15),
          temperature: 10.1,
          condition: 'sunny',
          precipitationProbability: null,
        ),
        HourlyWeather(
          time: DateTime(2026, 12, 16, 19),
          temperature: 6.0,
          condition: 'clear',
          precipitationProbability: 30,
        ),
      ];

      await tester.pumpWidget(
        _wrapHarness(
          child: ForecastCard(
            forecast: [_buildDay(date: today, hourlyForecast: slots)],
            fg: lightFg,
          ),
        ),
      );

      expect(find.byType(ForecastHourlyGraph), findsNothing);

      final dayRow = find.descendant(
        of: find.byType(ForecastCard),
        matching: find.byType(InkWell),
      );
      await tester.tap(dayRow.first);
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.byType(ForecastHourlyGraph), findsOneWidget);
      expect(find.text('3° ~ 10°'), findsOneWidget);
      expect(find.text('05시 ~ 19시'), findsOneWidget);

      // 1) Time labels
      expect(find.text('05${AppStrings.hourSuffix}'), findsOneWidget);
      expect(find.text('09${AppStrings.hourSuffix}'), findsOneWidget);
      expect(find.text('15${AppStrings.hourSuffix}'), findsOneWidget);
      expect(find.text('19${AppStrings.hourSuffix}'), findsOneWidget);

      // 2) WeatherIcons inside graph with exact isNight rule (<6 or >=19)
      final graphIcons = tester
          .widgetList<WeatherIcon>(
            find.descendant(
              of: find.byType(ForecastHourlyGraph),
              matching: find.byType(WeatherIcon),
            ),
          )
          .toList();
      expect(graphIcons.length, 4);
      expect(graphIcons[0].isNight, isTrue); // 05시
      expect(graphIcons[1].isNight, isFalse); // 09시
      expect(graphIcons[2].isNight, isFalse); // 15시
      expect(graphIcons[3].isNight, isTrue); // 19시
      for (final icon in graphIcons) {
        expect(icon.size, 20);
      }

      // 3) Temperatures inside graph, ordered vertically by value
      final temp3Finder = find.descendant(
        of: find.byType(ForecastHourlyGraph),
        matching: find.text('3°'),
      );
      final temp10Finder = find.descendant(
        of: find.byType(ForecastHourlyGraph),
        matching: find.text('10°'),
      );
      expect(temp3Finder, findsOneWidget);
      expect(temp10Finder, findsOneWidget);
      expect(find.text('5°'), findsOneWidget);
      expect(find.text('6°'), findsOneWidget);

      final dyCold = tester.getTopLeft(temp3Finder).dy;
      final dyWarm = tester.getTopLeft(temp10Finder).dy;
      expect(dyWarm, lessThan(dyCold));

      // 4) Precipitation probabilities & null '-' + >= 30% emphasis
      final pop10 = tester.widget<Text>(find.text('10%'));
      final pop70 = tester.widget<Text>(find.text('70%'));
      final pop30 = tester.widget<Text>(find.text('30%'));
      final popNull = tester.widget<Text>(find.text('-'));
      expect(pop10.style?.color, lightFg.textTertiary);
      expect(pop10.style?.fontWeight, FontWeight.w500);
      expect(pop70.style?.color, lightFg.accentSage);
      expect(pop70.style?.fontWeight, FontWeight.w700);
      expect(pop30.style?.color, lightFg.accentSage);
      expect(pop30.style?.fontWeight, FontWeight.w700);
      expect(popNull.style?.color, lightFg.textTertiary);
    },
  );

  testWidgets('tapping a slot shows selection summary and tapping again clears it', (
    tester,
  ) async {
    final today = DateTime(2026, 12, 16);
    final slots = [
      HourlyWeather(
        time: DateTime(2026, 12, 16, 6),
        temperature: 3,
        condition: 'cloudy',
        precipitationProbability: 20,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 9),
        temperature: 5,
        condition: 'rainy',
        precipitationProbability: 70,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 12),
        temperature: 10,
        condition: 'sunny',
        precipitationProbability: null,
      ),
    ];

    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastCard(
          forecast: [_buildDay(date: today, hourlyForecast: slots)],
          fg: darkFg,
        ),
      ),
    );

    await tester.tap(
      find
          .descendant(
            of: find.byType(ForecastCard),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pump();

    expect(find.text('06시 ~ 12시'), findsOneWidget);
    expect(find.text('09시 · 비 · 5° · 강수 70%'), findsNothing);

    // Select 09시 slot
    await tester.tap(find.text('09시'));
    await tester.pump();
    expect(find.text('09시 · 비 · 5° · 강수 70%'), findsOneWidget);
    final selectedHourText = tester.widget<Text>(find.text('09시'));
    expect(selectedHourText.style?.color, darkFg.textPrimary);
    expect(selectedHourText.style?.fontWeight, FontWeight.w700);

    // Select 12시 slot with null precipitation
    await tester.tap(find.text('12시'));
    await tester.pump();
    expect(find.text('12시 · 맑음 · 10° · 강수 -'), findsOneWidget);

    // Re-tap 12시 slot to clear selection
    await tester.tap(find.text('12시'));
    await tester.pump();
    expect(find.text('12시 · 맑음 · 10° · 강수 -'), findsNothing);
    expect(find.text('06시 ~ 12시'), findsOneWidget);

    // Select again, then collapse and re-expand -> selection resets
    await tester.tap(find.text('09시'));
    await tester.pump();
    expect(find.text('09시 · 비 · 5° · 강수 70%'), findsOneWidget);

    final dayRow = find
        .descendant(
          of: find.byType(ForecastCard),
          matching: find.byType(InkWell),
        )
        .first;
    await tester.tap(dayRow); // collapse
    await tester.pump();
    await tester.tap(dayRow); // re-expand
    await tester.pump();
    expect(find.text('09시 · 비 · 5° · 강수 70%'), findsNothing);
    expect(find.text('06시 ~ 12시'), findsOneWidget);
  });

  testWidgets('handles 1-slot, 2-slot, flat-temp, and 24-slot horizontal scroll safely', (
    tester,
  ) async {
    final date = DateTime(2026, 12, 16);

    // 1) 1-slot centered with no error
    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(
          date: date,
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 12, 16, 13),
              temperature: 15,
              condition: 'sunny',
              precipitationProbability: null,
            ),
          ],
          fg: lightFg,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('13시'), findsOneWidget);
    expect(find.text('15°'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);

    final graphRect = tester.getRect(find.byType(ForecastHourlyGraph));
    final singleSlotCenterX = tester.getCenter(find.text('13시')).dx;
    expect(singleSlotCenterX, closeTo(graphRect.center.dx, 2.0));

    // 2) 2-slot spread across viewport with no error
    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(
          date: date,
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 12, 16, 9),
              temperature: 4,
              condition: 'cloudy',
              precipitationProbability: 20,
            ),
            HourlyWeather(
              time: DateTime(2026, 12, 16, 18),
              temperature: 11,
              condition: 'rainy',
              precipitationProbability: 80,
            ),
          ],
          fg: darkFg,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final slot0X = tester.getCenter(find.text('09시')).dx;
    final slot1X = tester.getCenter(find.text('18시')).dx;
    expect(slot1X - slot0X, greaterThan(120));

    // 3) Flat temperature (max == min) aligns horizontally in band center
    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(
          date: date,
          forecast: [
            HourlyWeather(
              time: DateTime(2026, 12, 16, 6),
              temperature: 8,
              condition: 'cloudy',
              precipitationProbability: 0,
            ),
            HourlyWeather(
              time: DateTime(2026, 12, 16, 12),
              temperature: 8,
              condition: 'cloudy',
              precipitationProbability: null,
            ),
            HourlyWeather(
              time: DateTime(2026, 12, 16, 18),
              temperature: 8,
              condition: 'cloudy',
              precipitationProbability: 40,
            ),
          ],
          fg: lightFg,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final flatTemps = find.text('8°');
    expect(flatTemps, findsNWidgets(3));
    final y0 = tester.getTopLeft(flatTemps.at(0)).dy;
    final y1 = tester.getTopLeft(flatTemps.at(1)).dy;
    final y2 = tester.getTopLeft(flatTemps.at(2)).dy;
    expect(y0, closeTo(y1, 0.01));
    expect(y1, closeTo(y2, 0.01));

    // 4) 24-slot horizontal scroll with extreme labels (-12°, 23시, 100%)
    final fullDay = List.generate(
      24,
      (hour) => HourlyWeather(
        time: DateTime(2026, 12, 16, hour),
        temperature: -12.0 + (hour % 13) * 2.0,
        condition: hour.isEven ? 'rainy' : 'sunny',
        precipitationProbability: hour == 23 ? 100 : (hour == 0 ? null : hour * 4),
      ),
    );

    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(
          date: date,
          forecast: fullDay,
          fg: darkFg,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    final scrollView = find.descendant(
      of: find.byType(ForecastHourlyGraph),
      matching: find.byType(SingleChildScrollView),
    );
    expect(scrollView, findsOneWidget);

    // Drag horizontally to reveal 23시 / 100%
    await tester.drag(scrollView, const Offset(-1200, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('23시'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('no overflow at 1.0x and 1.5x textScaler in both light and dark glass', (
    tester,
  ) async {
    final date = DateTime(2026, 12, 16);
    final slots = [
      HourlyWeather(
        time: DateTime(2026, 12, 16, 0),
        temperature: -12,
        condition: 'snow_heavy',
        precipitationProbability: 100,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 6),
        temperature: -5,
        condition: 'thunderstorm',
        precipitationProbability: 90,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 12),
        temperature: 4,
        condition: 'partly_cloudy',
        precipitationProbability: null,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 23),
        temperature: -8,
        condition: 'rain_heavy',
        precipitationProbability: 60,
      ),
    ];

    for (final fg in [lightFg, darkFg]) {
      for (final scale in [1.0, 1.5]) {
        // 1) Full ForecastCard at mobile width (390px)
        await tester.pumpWidget(
          _wrapHarness(
            textScale: scale,
            width: 390,
            child: ForecastCard(
              forecast: [
                _buildDay(
                  date: date,
                  hourlyForecast: slots,
                  minTemperature: -12,
                  maxTemperature: 4,
                ),
              ],
              fg: fg,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(
          find
              .descendant(
                of: find.byType(ForecastCard),
                matching: find.byType(InkWell),
              )
              .first,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('00시'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('00시 · 많은 눈 · -12° · 강수 100%'), findsOneWidget);

        // 2) ForecastHourlyGraph directly at compact width (244px well inner width)
        await tester.pumpWidget(
          _wrapHarness(
            textScale: scale,
            width: 244,
            child: ForecastHourlyGraph(date: date, forecast: slots, fg: fg),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('00시'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('00시 · 많은 눈 · -12° · 강수 100%'), findsOneWidget);
      }
    }
  });

  testWidgets('resets selection when date changes via didUpdateWidget', (
    tester,
  ) async {
    final day1 = DateTime(2026, 12, 16);
    final day2 = DateTime(2026, 12, 17);
    final slots1 = [
      HourlyWeather(
        time: DateTime(2026, 12, 16, 9),
        temperature: 5,
        condition: 'rainy',
        precipitationProbability: 70,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 16, 12),
        temperature: 9,
        condition: 'sunny',
        precipitationProbability: 10,
      ),
    ];
    final slots2 = [
      HourlyWeather(
        time: DateTime(2026, 12, 17, 9),
        temperature: 2,
        condition: 'cloudy',
        precipitationProbability: 30,
      ),
      HourlyWeather(
        time: DateTime(2026, 12, 17, 12),
        temperature: 7,
        condition: 'sunny',
        precipitationProbability: 0,
      ),
    ];

    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(date: day1, forecast: slots1, fg: lightFg),
      ),
    );
    await tester.tap(find.text('09시'));
    await tester.pump();
    expect(find.text('09시 · 비 · 5° · 강수 70%'), findsOneWidget);

    await tester.pumpWidget(
      _wrapHarness(
        child: ForecastHourlyGraph(date: day2, forecast: slots2, fg: lightFg),
      ),
    );
    await tester.pump();
    expect(find.text('09시 · 흐림 · 2° · 강수 30%'), findsNothing);
    expect(find.text('09시 ~ 12시'), findsOneWidget);
  });

  testWidgets(
    'renders without outer box fill/border and aligns flush with ForecastCard rows',
    (tester) async {
      final date = DateTime(2026, 12, 16);
      final slots = [
        HourlyWeather(
          time: DateTime(2026, 12, 16, 6),
          temperature: 3,
          condition: 'cloudy',
          precipitationProbability: 10,
        ),
        HourlyWeather(
          time: DateTime(2026, 12, 16, 15),
          temperature: 11,
          condition: 'sunny',
          precipitationProbability: 40,
        ),
      ];

      for (final fg in [lightFg, darkFg]) {
        await tester.pumpWidget(
          _wrapHarness(
            child: ForecastCard(
              key: ValueKey(fg.isDark),
              forecast: [_buildDay(date: date, hourlyForecast: slots)],
              fg: fg,
            ),
          ),
        );

        final dayRow = find
            .descendant(
              of: find.byType(ForecastCard),
              matching: find.byType(InkWell),
            )
            .first;
        await tester.tap(dayRow);
        await tester.pump();
        expect(tester.takeException(), isNull);

        final graphFinder = find.byType(ForecastHourlyGraph);
        expect(graphFinder, findsOneWidget);

        // No rounded outer clip/box wrapping the expanded graph.
        expect(
          find.descendant(of: graphFinder, matching: find.byType(ClipRRect)),
          findsNothing,
        );

        final decoratedBoxes = tester.widgetList<DecoratedBox>(
          find.descendant(of: graphFinder, matching: find.byType(DecoratedBox)),
        );
        for (final box in decoratedBoxes) {
          final decoration = box.decoration;
          if (decoration is BoxDecoration) {
            expect(decoration.color, isNull);
            expect(decoration.borderRadius, isNull);
            expect(decoration.border, isNot(Border.all(color: fg.tileBorder)));
          }
        }

        // Summary header aligns flush with the ForecastCard day row edges.
        final rowRect = tester.getRect(dayRow);
        final rangeRect = tester.getRect(find.text('3° ~ 11°'));
        final spanRect = tester.getRect(find.text('06시 ~ 15시'));
        expect(rangeRect.left, closeTo(rowRect.left, 0.5));
        expect(spanRect.right, closeTo(rowRect.right, 0.5));
      }
    },
  );
}
