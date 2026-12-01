# assets/geo

## admdong.json — 행정동 경계 (단순화)

- 용도: `AdminDongLocator`가 좌표 → 행정동 이름을 오프라인 판정 (`lib/features/weather/data/services/admin_dong_locator.dart`)
- 원자료: 통계청 통계지리정보서비스(SGIS) 행정동 경계, 공공누리 제1유형(출처표시)
- 가공본: [vuski/admdongkor](https://github.com/vuski/admdongkor) `HangJeongDong_ver20261001.geojson` (2026-10-01 기준), CC BY 4.0
- 이 앱의 변경: Douglas-Peucker 약 10m 단순화, 좌표 1e-5° 정수·델타 인코딩, 행정동 코드(10자리)·이름만 보존
- 출처표시: 앱 날씨 화면 하단 `데이터 출처 · 오픈소스 라이선스` → 라이선스 화면 (`lib/app/bootstrap/data_licenses.dart`, LICENSE-DATA §3 문구)

> 본 데이터는 통계청 통계지리정보서비스(SGIS, https://sgis.kostat.go.kr)에서 공공누리 제1유형으로 개방한 행정동 경계를 가공한 것이며(가공: vuski/admdongkor, https://github.com/vuski/admdongkor), CC BY 4.0으로 배포됩니다.

### 갱신 (행정동 개편 시)

1. admdongkor 최신 `HangJeongDong_verYYYYMMDD.geojson` 다운로드
2. `python3 -I tool/admdong/build_admdong_asset.py <geojson> assets/geo/admdong.json`
3. 이 README와 `data_licenses.dart`의 버전 표기 갱신
4. `fvm flutter test` 후 `tool/nationwide_qa` 하네스로 전수 비교
