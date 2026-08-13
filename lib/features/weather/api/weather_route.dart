/// Typed route arguments for opening weather at a specific coordinate.
class WeatherRouteArgs {
  final double latitude;
  final double longitude;

  const WeatherRouteArgs({
    required this.latitude,
    required this.longitude,
  });
}
