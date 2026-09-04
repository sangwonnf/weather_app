import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/constants/app_colors.dart';
import 'package:weather_app/features/weather/presentation/widgets/weather_icon.dart';

void main() {
  testWidgets('unknown weather uses a dash instead of a sun', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherIcon(condition: 'unknown'),
      ),
    );

    expect(find.byIcon(CupertinoIcons.minus), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.sun_max_fill), findsNothing);
    expect(find.byIcon(Icons.wb_sunny_rounded), findsNothing);

    final icon = tester.widget<Icon>(find.byIcon(CupertinoIcons.minus));
    expect(icon.color, AppColors.grey500);
  });

  testWidgets('sunny weather still uses the sun icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WeatherIcon(condition: 'sunny'),
      ),
    );

    expect(find.byIcon(CupertinoIcons.sun_max_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.minus), findsNothing);
  });
}
