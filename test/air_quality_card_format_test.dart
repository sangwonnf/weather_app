import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/features/weather/presentation/widgets/air_quality_card.dart';

void main() {
  test('station subtitle shows distance only for far stations', () {
    final at = DateTime(2026, 12, 1, 7);
    expect(formatAirStationSubtitle('중구', at, distanceKm: 1.0), '중구 측정소 · 07:00');
    expect(formatAirStationSubtitle('울릉', at, distanceKm: 90.1), '울릉 측정소 · 90km · 07:00');
    expect(formatAirStationSubtitle('추자도', null, distanceKm: 52.9), '추자도 측정소 · 53km');
    expect(formatAirStationSubtitle('종로구', null), '종로구 측정소');
  });
}
