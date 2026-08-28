import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/features/weather/domain/solar_times.dart';

void main() {
  const seoulLatitude = 37.5665;
  const seoulLongitude = 126.9780;

  test('computes Seoul summer solstice sunrise and sunset in KST', () {
    final solar = SolarTimes.forDate(
      date: DateTime.utc(2025, 6, 21),
      latitude: seoulLatitude,
      longitude: seoulLongitude,
    );

    expect(solar, isNotNull);
    expect(
      _kstClock(solar!.sunrise),
      closeTo(_minutes(5, 11), 3),
    );
    expect(
      _kstClock(solar.sunset),
      closeTo(_minutes(19, 57), 3),
    );
  });

  test('computes Seoul winter solstice sunrise and sunset in KST', () {
    final solar = SolarTimes.forDate(
      date: DateTime.utc(2025, 12, 21),
      latitude: seoulLatitude,
      longitude: seoulLongitude,
    );

    expect(solar, isNotNull);
    expect(
      _kstClock(solar!.sunrise),
      closeTo(_minutes(7, 43), 3),
    );
    expect(
      _kstClock(solar.sunset),
      closeTo(_minutes(17, 17), 3),
    );
  });
}

int _minutes(int hour, int minute) => hour * 60 + minute;

int _kstClock(DateTime value) {
  final kst = value.toUtc().add(const Duration(hours: 9));
  return kst.hour * 60 + kst.minute;
}
