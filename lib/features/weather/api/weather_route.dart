/// Typed route arguments for opening weather at a specific coordinate.
class WeatherRouteArgs {
  final double latitude;
  final double longitude;
  final String address;

  const WeatherRouteArgs({
    required this.latitude,
    required this.longitude,
    required this.address,
  });
}
