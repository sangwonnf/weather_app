import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/app/bootstrap/data_licenses.dart';

void main() {
  test('행정동 경계 데이터 출처표시가 라이선스 화면에 등록된다', () async {
    registerDataLicenses();

    final entries = await LicenseRegistry.licenses.toList();
    final entry = entries.singleWhere(
      (e) => e.packages.contains('admdongkor (CC BY 4.0) / 통계청 SGIS 행정동 경계 (공공누리 제1유형)'),
    );
    final text = entry.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('통계청 통계지리정보서비스(SGIS, https://sgis.kostat.go.kr)'));
    expect(text, contains('가공: vuski/admdongkor'));
    expect(text, contains('CC BY 4.0으로 배포됩니다'));
  });
}
