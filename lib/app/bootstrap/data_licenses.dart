import 'package:flutter/foundation.dart';

/// Attribution for bundled third-party data, shown on the Flutter license page.
///
/// assets/geo/admdong.json: CC BY 4.0 requires attribution and noting changes;
/// the SGIS source (KOGL Type 1) requires attribution. Wording follows
/// admdongkor LICENSE-DATA §3.
void registerDataLicenses() {
  LicenseRegistry.addLicense(
    () => Stream.value(
      const LicenseEntryWithLineBreaks(
        ['admdongkor (CC BY 4.0) / 통계청 SGIS 행정동 경계 (공공누리 제1유형)'],
        '본 데이터는 통계청 통계지리정보서비스(SGIS, https://sgis.kostat.go.kr)에서 '
        '공공누리 제1유형으로 개방한 행정동 경계를 가공한 것이며(가공: vuski/admdongkor, '
        'https://github.com/vuski/admdongkor), CC BY 4.0으로 배포됩니다.\n\n'
        'This data is derived from administrative-dong boundaries released by '
        'Statistics Korea SGIS (https://sgis.kostat.go.kr) under KOGL Type 1, '
        'modified by vuski/admdongkor (https://github.com/vuski/admdongkor), '
        'distributed under CC BY 4.0.\n\n'
        '버전: HangJeongDong_ver20261001 (2026-10-01 기준). 이 앱은 경계를 약 10m '
        '오차로 단순화해 행정동 이름 표시에만 사용합니다. '
        'Simplified (~10m tolerance) by this app for 행정동 name lookup only.\n\n'
        'CC BY 4.0: https://creativecommons.org/licenses/by/4.0/\n'
        '공공누리 제1유형: https://www.kogl.or.kr/info/licenseType1.do\n\n'
        '본 데이터는 "있는 그대로(as is)" 제공되며 정확성·완전성을 보증하지 않습니다.',
      ),
    ),
  );
}
