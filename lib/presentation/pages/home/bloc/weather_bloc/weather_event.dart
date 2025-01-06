part of 'weather_bloc.dart';

abstract class WeatherEvent{}

class FetchWeather implements WeatherEvent {
  final String lat;
  final String long;
  FetchWeather(this.lat, this.long);
}