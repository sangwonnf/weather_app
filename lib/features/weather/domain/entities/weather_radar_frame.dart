import 'dart:typed_data';

class WeatherRadarFrame {
  final DateTime time;
  final Uint8List imageBytes;

  const WeatherRadarFrame({required this.time, required this.imageBytes});
}
