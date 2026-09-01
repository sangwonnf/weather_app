import 'package:dartz/dartz.dart';

import '../../../../shared/errors/failures.dart';
import '../../domain/entities/weather_radar_frame.dart';

abstract class WeatherRadarPort {
  Future<Either<Failure, List<WeatherRadarFrame>>> getForecastFrames({
    DateTime? now,
  });
}
