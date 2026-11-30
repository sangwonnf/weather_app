/// Maps VWorld `level1` administrative names (and legacy province names) to
/// AirKorea's official `sidoName` short names.
abstract final class SidoNameMapper {
  static const Map<String, String> _level1ToSido = {
    '서울특별시': '서울',
    '서울': '서울',
    '부산광역시': '부산',
    '부산': '부산',
    '대구광역시': '대구',
    '대구': '대구',
    '인천광역시': '인천',
    '인천': '인천',
    '광주광역시': '광주',
    '광주': '광주',
    '대전광역시': '대전',
    '대전': '대전',
    '울산광역시': '울산',
    '울산': '울산',
    '세종특별자치시': '세종',
    '세종': '세종',
    '경기도': '경기',
    '경기': '경기',
    '강원특별자치도': '강원',
    '강원도': '강원',
    '강원': '강원',
    '충청북도': '충북',
    '충북': '충북',
    '충청남도': '충남',
    '충남': '충남',
    '전북특별자치도': '전북',
    '전라북도': '전북',
    '전북': '전북',
    '전라남도': '전남',
    '전남': '전남',
    '경상북도': '경북',
    '경북': '경북',
    '경상남도': '경남',
    '경남': '경남',
    // 2026-07 광주·전남 통합: VWorld level1과 AirKorea sidoName 모두 신규 명칭 사용.
    '전남광주통합특별시': '전남광주',
    '전남광주': '전남광주',
    '제주특별자치도': '제주',
    '제주도': '제주',
    '제주': '제주',
  };

  /// Maps an exact VWorld `level1` string to the official AirKorea `sidoName`.
  static String? mapLevel1(String? level1) {
    final trimmed = level1?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return _level1ToSido[trimmed];
  }

  /// Extracts the AirKorea `sidoName` from a resolved Korean address string
  /// (e.g. `'경기도 성남시 분당구' -> '경기'`). Returns `null` when unavailable.
  static String? fromAddress(String? address) {
    final trimmed = address?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    final exact = _level1ToSido[trimmed];
    if (exact != null) return exact;

    final firstToken = trimmed.split(RegExp(r'\s+')).first;
    final byToken = _level1ToSido[firstToken];
    if (byToken != null) return byToken;

    for (final entry in _level1ToSido.entries) {
      if (trimmed.startsWith(entry.key)) return entry.value;
    }
    return null;
  }
}
