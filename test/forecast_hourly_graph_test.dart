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
  bool disableAnimations = false,
}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 844),
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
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
      await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();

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
    await tester.pumpAndSettle();
    expect(find.byType(ForecastHourlyGraph), findsNothing);
    await tester.tap(dayRow); // re-expand
    await tester.pumpAndSettle();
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
        await tester.pumpAndSettle();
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
        await tester.pumpAndSettle();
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

  testWidgets(
    'applies borderless recessed tint block, zero horizontal shift, divider fade, weekday emphasis, and arrow rotation',
    (tester) async {
      final now = DateTime.now();
      final day1 = DateTime(now.year, now.month, now.day);
      final day2 = day1.add(const Duration(days: 1));
      final day3 = day1.add(const Duration(days: 2));

      List<HourlyWeather> slotsFor(DateTime d) => [
        HourlyWeather(
          time: DateTime(d.year, d.month, d.day, 6),
          temperature: 4,
          condition: 'cloudy',
          precipitationProbability: 10,
        ),
        HourlyWeather(
          time: DateTime(d.year, d.month, d.day, 15),
          temperature: 12,
          condition: 'sunny',
          precipitationProbability: 40,
        ),
      ];

      final forecast = [
        _buildDay(date: day1, hourlyForecast: slotsFor(day1)),
        _buildDay(date: day2, hourlyForecast: slotsFor(day2)),
        _buildDay(date: day3, hourlyForecast: slotsFor(day3)),
      ];

      for (final fg in [lightFg, darkFg]) {
        final expectedTint = fg.isDark
            ? Colors.white.withValues(alpha: 0.065)
            : const Color(0xFF121822).withValues(alpha: 0.055);

        await tester.pumpWidget(
          _wrapHarness(
            child: ForecastCard(
              key: ValueKey('recessed_tint_${fg.isDark}'),
              forecast: forecast,
              fg: fg,
            ),
          ),
        );

        final blocks = find.descendant(
          of: find.byType(ForecastCard),
          matching: find.byType(AnimatedContainer),
        );
        final rows = find.descendant(
          of: find.byType(ForecastCard),
          matching: find.byType(InkWell),
        );
        final dividerOpacities = find.descendant(
          of: find.byType(ForecastCard),
          matching: find.byType(AnimatedOpacity),
        );
        final rotations = find.descendant(
          of: find.byType(ForecastCard),
          matching: find.byType(AnimatedRotation),
        );

        expect(blocks, findsNWidgets(3));
        expect(rows, findsNWidgets(3));
        expect(dividerOpacities, findsNWidgets(2));
        expect(rotations, findsNWidgets(3));
        expect(find.byType(ForecastHourlyGraph), findsNothing);

        // Collapsed baseline: all transparent, borderless, visible dividers, zero rotation.
        for (var i = 0; i < 3; i++) {
          final container = tester.widget<AnimatedContainer>(blocks.at(i));
          final decoration = container.decoration! as BoxDecoration;
          expect(decoration.color, Colors.transparent);
          expect(decoration.border, isNull);
          expect(decoration.borderRadius, BorderRadius.circular(16));
          expect(container.margin, EdgeInsets.zero);
          expect(container.duration, const Duration(milliseconds: 240));

          final rotation = tester.widget<AnimatedRotation>(rotations.at(i));
          expect(rotation.turns, 0.0);
        }
        for (var i = 0; i < 2; i++) {
          expect(
            tester.widget<AnimatedOpacity>(dividerOpacities.at(i)).opacity,
            1.0,
          );
        }

        // Capture horizontal positions of day 2 row before expansion.
        final day2RowRectBefore = tester.getRect(rows.at(1));
        final day2WeekdayBefore = tester.getRect(find.text(AppStrings.tomorrow));
        final day2WeekdayStyleBefore = tester
            .widget<Text>(find.text(AppStrings.tomorrow))
            .style!;
        expect(day2WeekdayStyleBefore.color, fg.textPrimary);
        expect(day2WeekdayStyleBefore.fontWeight, FontWeight.w600);

        // Tap middle day (day 2) to expand.
        await tester.tap(rows.at(1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(ForecastHourlyGraph), findsOneWidget);

        // Expanded middle block has borderless recessed tint + vertical margin.
        final expandedBlock = tester.widget<AnimatedContainer>(blocks.at(1));
        final expandedDecoration = expandedBlock.decoration! as BoxDecoration;
        expect(expandedDecoration.color, expectedTint);
        expect(expandedDecoration.border, isNull);
        expect(expandedDecoration.borderRadius, BorderRadius.circular(16));
        expect(expandedBlock.margin, const EdgeInsets.symmetric(vertical: 4));

        // Collapsed sibling blocks remain transparent and borderless.
        for (final idx in [0, 2]) {
          final collapsedBlock = tester.widget<AnimatedContainer>(
            blocks.at(idx),
          );
          final collapsedDecoration = collapsedBlock.decoration! as BoxDecoration;
          expect(collapsedDecoration.color, Colors.transparent);
          expect(collapsedDecoration.border, isNull);
          expect(collapsedBlock.margin, EdgeInsets.zero);
        }

        // Zero horizontal jump; tint block wraps 8px wider on both sides.
        final day2RowRectAfter = tester.getRect(rows.at(1));
        final day2WeekdayAfter = tester.getRect(find.text(AppStrings.tomorrow));
        final day2BlockRectAfter = tester.getRect(blocks.at(1));
        expect(day2RowRectAfter.left, closeTo(day2RowRectBefore.left, 0.01));
        expect(day2RowRectAfter.right, closeTo(day2RowRectBefore.right, 0.01));
        expect(day2WeekdayAfter.left, closeTo(day2WeekdayBefore.left, 0.01));
        expect(day2BlockRectAfter.left, closeTo(day2RowRectAfter.left - 8, 0.01));
        expect(
          day2BlockRectAfter.right,
          closeTo(day2RowRectAfter.right + 8, 0.01),
        );

        // Dividers directly above and below expanded middle item are hidden.
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(0)).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(1)).opacity,
          0.0,
        );

        // Weekday emphasized with accentButter + w700; arrow rotated 0.5 with accentButter.
        final day2WeekdayStyleAfter = tester
            .widget<Text>(find.text(AppStrings.tomorrow))
            .style!;
        expect(day2WeekdayStyleAfter.color, fg.accentButter);
        expect(day2WeekdayStyleAfter.fontWeight, FontWeight.w700);
        expect(tester.widget<AnimatedRotation>(rotations.at(1)).turns, 0.5);
        final day2Arrow = tester.widget<Icon>(
          find.descendant(
            of: rotations.at(1),
            matching: find.byIcon(Icons.keyboard_arrow_down_rounded),
          ),
        );
        expect(day2Arrow.color, fg.accentButter);

        // Expand first day instead -> divider 0 hidden, divider 1 visible.
        await tester.tap(rows.at(0));
        await tester.pumpAndSettle();
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(0)).opacity,
          0.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(1)).opacity,
          1.0,
        );
        expect(tester.widget<AnimatedRotation>(rotations.at(0)).turns, 0.5);
        expect(tester.widget<AnimatedRotation>(rotations.at(1)).turns, 0.0);

        // Collapse first day -> graph unmounted, all dividers visible, all blocks transparent.
        await tester.tap(rows.at(0));
        await tester.pumpAndSettle();
        expect(find.byType(ForecastHourlyGraph), findsNothing);
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(0)).opacity,
          1.0,
        );
        expect(
          tester.widget<AnimatedOpacity>(dividerOpacities.at(1)).opacity,
          1.0,
        );
        final collapsedFirst = tester.widget<AnimatedContainer>(blocks.at(0));
        expect(
          (collapsedFirst.decoration! as BoxDecoration).color,
          Colors.transparent,
        );
      }
    },
  );

  testWidgets(
    'respects MediaQuery.disableAnimations with Duration.zero and zero overflow at 1.0x/1.5x',
    (tester) async {
      final date = DateTime(2026, 12, 16);
      final slots = [
        HourlyWeather(
          time: DateTime(2026, 12, 16, 6),
          temperature: -6,
          condition: 'snow_heavy',
          precipitationProbability: 90,
        ),
        HourlyWeather(
          time: DateTime(2026, 12, 16, 15),
          temperature: 3,
          condition: 'partly_cloudy',
          precipitationProbability: 20,
        ),
      ];

      for (final fg in [lightFg, darkFg]) {
        for (final scale in [1.0, 1.5]) {
          await tester.pumpWidget(
            _wrapHarness(
              textScale: scale,
              disableAnimations: true,
              child: ForecastCard(
                key: ValueKey('disable_anim_${fg.isDark}_$scale'),
                forecast: [
                  _buildDay(
                    date: date,
                    hourlyForecast: slots,
                    minTemperature: -6,
                    maxTemperature: 3,
                  ),
                ],
                fg: fg,
              ),
            ),
          );

          final block = tester.widget<AnimatedContainer>(
            find.descendant(
              of: find.byType(ForecastCard),
              matching: find.byType(AnimatedContainer),
            ),
          );
          final rotation = tester.widget<AnimatedRotation>(
            find.descendant(
              of: find.byType(ForecastCard),
              matching: find.byType(AnimatedRotation),
            ),
          );
          expect(block.duration, Duration.zero);
          expect(rotation.duration, Duration.zero);
          expect(
            find.descendant(
              of: find.byType(ForecastCard),
              matching: find.byType(AnimatedSize),
            ),
            findsNothing,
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
          expect(find.byType(ForecastHourlyGraph), findsOneWidget);

          // Immediately interactive without waiting for animation frames.
          await tester.tap(find.text('06시'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('06시 · 많은 눈 · -6° · 강수 90%'), findsOneWidget);

          await tester.tap(dayRow);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(ForecastHourlyGraph), findsNothing);
        }
      }
    },
  );
}
