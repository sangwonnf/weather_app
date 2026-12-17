final _sidoTokenPattern = RegExp(r'(특별시|광역시|특별자치시|특별자치도|도)$');

/// Splits `서울특별시 종로구 수송동` into primary `종로구 수송동` and region
/// `서울특별시`, so one-line headers and cards keep the 시군구·읍면동 visible
/// instead of ellipsizing it behind a long 시도 name.
({String primary, String? region}) splitHeaderAddress(String address) {
  final trimmed = address.trim();
  final tokens = trimmed.split(RegExp(r'\s+'));
  if (tokens.length < 2 || !_sidoTokenPattern.hasMatch(tokens.first)) {
    return (primary: trimmed, region: null);
  }
  return (primary: tokens.skip(1).join(' '), region: tokens.first);
}
