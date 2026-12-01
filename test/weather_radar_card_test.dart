import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:weather_app/core/constants/app_sizes.dart';
import 'package:weather_app/core/constants/app_strings.dart';
import 'package:weather_app/features/weather/application/providers/weather_providers.dart';
import 'package:weather_app/features/weather/domain/entities/weather_radar_frame.dart';
import 'package:weather_app/features/weather/presentation/background/scene_foreground.dart';
import 'package:weather_app/features/weather/presentation/background/weather_scene.dart';
import 'package:weather_app/features/weather/presentation/pages/weather_radar_page.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_radar_card.dart';

void main() {
  testWidgets('renders and plays the radar timeline', (tester) async {
    final frames = [
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 10),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 20),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 30),
        imageBytes: _pngBytes,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRadarFramesProvider.overrideWith((_) async => frames),
        ],
        child: MaterialApp(
          home: WeatherRadarCard(
            fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(AppStrings.radar), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.radarPlay));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('12:10'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('opens the expanded radar page from the thumbnail', (tester) async {
    final frames = [
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 10),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 20),
        imageBytes: _pngBytes,
      ),
      WeatherRadarFrame(
        time: DateTime(2026, 9, 1, 12, 30),
        imageBytes: _pngBytes,
      ),
    ];

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => SingleChildScrollView(
            child: WeatherRadarCard(
              fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
              isThumbnail: true,
              onOpenDetails: () => context.push('/radar'),
            ),
          ),
        ),
        GoRoute(
          path: '/radar',
          builder: (context, state) => const WeatherRadarPage(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRadarFramesProvider.overrideWith((_) async => frames),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    expect(find.text(AppStrings.radarDetails), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    final thumbnailSize = tester.getSize(find.byType(Image));
    expect(thumbnailSize.height, closeTo(thumbnailSize.width, 0.1));
    expect(
      tester.getSize(find.byType(TextButton)).height,
      AppSizes.listItemDenseHeight,
    );

    await tester.tap(find.text(AppStrings.radarDetails));
    await tester.pumpAndSettle();

    expect(find.byType(WeatherRadarPage), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text(AppStrings.radarCurrent), findsNWidgets(2));
    expect(find.text(AppStrings.radarInterval), findsOneWidget);
    expect(find.text('30${AppStrings.radarMinutesLaterSuffix}'), findsOneWidget);
    expect(
      tester.getSize(find.byType(InteractiveViewer)).height,
      greaterThan(250),
    );

    await tester.tap(find.byTooltip(AppStrings.radarPlay));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('10${AppStrings.radarMinutesLaterSuffix}'), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.radarPause));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    expect(find.byType(WeatherRadarPage), findsNothing);
    expect(find.text(AppStrings.radarDetails), findsOneWidget);
  });

  testWidgets('thumbnail hides itself when radar fails to load', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          weatherRadarFramesProvider.overrideWith(
            (_) async => throw Exception('403'),
          ),
        ],
        child: MaterialApp(
          home: WeatherRadarCard(
            fg: SceneForeground.of(WeatherScene.clear, TimeOfDayBand.day),
            isThumbnail: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text(AppStrings.radar), findsNothing);
    expect(find.text(AppStrings.radarLoadFailed), findsNothing);
  });
}

final _pngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
