import 'dart:math' as math;

/// KMA ASOS synoptic stations used to fill pressure and visibility.
class AsosStation {
  final String id;
  final double latitude;
  final double longitude;

  const AsosStation({
    required this.id,
    required this.latitude,
    required this.longitude,
  });
}

const asosStations = <AsosStation>[
  AsosStation(id: '108', latitude: 37.5714, longitude: 126.9658), // 서울
  AsosStation(id: '112', latitude: 37.4776, longitude: 126.6244), // 인천
  AsosStation(id: '119', latitude: 37.2723, longitude: 126.9853), // 수원
  AsosStation(id: '98', latitude: 37.9019, longitude: 127.0607), // 동두천
  AsosStation(id: '99', latitude: 37.8859, longitude: 126.7665), // 파주
  AsosStation(id: '202', latitude: 37.4886, longitude: 127.4945), // 양평
  AsosStation(id: '203', latitude: 37.2640, longitude: 127.4842), // 이천
  AsosStation(id: '101', latitude: 37.9026, longitude: 127.7357), // 춘천
  AsosStation(id: '114', latitude: 37.3375, longitude: 127.9466), // 원주
  AsosStation(id: '105', latitude: 37.7515, longitude: 128.8910), // 강릉
  AsosStation(id: '90', latitude: 38.2509, longitude: 128.5647), // 속초
  AsosStation(id: '212', latitude: 37.6836, longitude: 127.8804), // 홍천
  AsosStation(id: '121', latitude: 37.1813, longitude: 128.4573), // 영월
  AsosStation(id: '131', latitude: 36.6392, longitude: 127.4407), // 청주
  AsosStation(id: '133', latitude: 36.3720, longitude: 127.3721), // 대전
  AsosStation(id: '127', latitude: 36.9704, longitude: 127.9525), // 충주
  AsosStation(id: '232', latitude: 36.7623, longitude: 127.2925), // 천안
  AsosStation(id: '143', latitude: 35.8779, longitude: 128.6529), // 대구
  AsosStation(id: '136', latitude: 36.5729, longitude: 128.7073), // 안동
  AsosStation(id: '138', latitude: 36.0320, longitude: 129.3800), // 포항
  AsosStation(id: '272', latitude: 36.8719, longitude: 128.5169), // 영주
  AsosStation(id: '159', latitude: 35.1047, longitude: 129.0320), // 부산
  AsosStation(id: '152', latitude: 35.5824, longitude: 129.3345), // 울산
  AsosStation(id: '155', latitude: 35.1702, longitude: 128.5728), // 창원
  AsosStation(id: '192', latitude: 35.1638, longitude: 128.0400), // 진주
  AsosStation(id: '294', latitude: 34.8882, longitude: 128.6046), // 거제
  AsosStation(id: '156', latitude: 35.1729, longitude: 126.8916), // 광주
  AsosStation(id: '146', latitude: 35.8215, longitude: 127.1550), // 전주
  AsosStation(id: '165', latitude: 34.8169, longitude: 126.3812), // 목포
  AsosStation(id: '168', latitude: 34.7393, longitude: 127.7406), // 여수
  AsosStation(id: '170', latitude: 34.3959, longitude: 126.7018), // 완도
  AsosStation(id: '184', latitude: 33.5141, longitude: 126.5297), // 제주
  AsosStation(id: '189', latitude: 33.2462, longitude: 126.5653), // 서귀포
  AsosStation(id: '115', latitude: 37.4813, longitude: 130.8986), // 울릉도
];

AsosStation nearestAsosStation(double latitude, double longitude) {
  var nearest = asosStations.first;
  var shortest = double.infinity;
  for (final station in asosStations) {
    final distance = _distanceKm(
      latitude,
      longitude,
      station.latitude,
      station.longitude,
    );
    if (distance < shortest) {
      shortest = distance;
      nearest = station;
    }
  }
  return nearest;
}

double _distanceKm(
  double latitude,
  double longitude,
  double otherLatitude,
  double otherLongitude,
) {
  const earthRadiusKm = 6371.00877;
  final dLat = _toRadians(otherLatitude - latitude);
  final dLon = _toRadians(otherLongitude - longitude);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRadians(latitude)) *
          math.cos(_toRadians(otherLatitude)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a));
}

double _toRadians(double degrees) => degrees * math.pi / 180;
