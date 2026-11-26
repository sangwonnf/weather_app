import 'package:dartz/dartz.dart';

import '../../../../shared/errors/failures.dart';
import '../entities/weather_radar_frame.dart';

/// Domain port for fetching weather radar forecast frames.
abstract class WeatherRadarPort {
  Future<Either<Failure, List<WeatherRadarFrame>>> getForecastFrames({
    DateTime? now,
  });
}
