# 날씨 현실화 및 에어코리아 미세먼지 연동 작업 정리 (`Phase 1 ~ Phase 3`)

> 작성일: 2026-11-17  
> 관련 문서:
> - 상세 구현 계획서: [`docs/weather-realistic-implementation-plan.md`](./weather-realistic-implementation-plan.md)
> - 날씨 상태 정의 및 QA 시트(6개 시트, 50개 TC): [`docs/weather-states-and-qa.xlsx`](./weather-states-and-qa.xlsx)
> - API 설정 가이드: [`KOREA_WEATHER_API_SETUP.md`](../KOREA_WEATHER_API_SETUP.md)

---

## 1. 작업 개요

기상청 단기예보(`VilageFcstInfoService_2.0`) 파서·시각 계산 결함 수정, 기상청 공식 계절별 체감온도 수식 도입, 한국환경공단 에어코리아(`MsrstnInfoInqireSvc`·`ArpltnInforInqireSvc`) 실시간 미세먼지(`PM10`·`PM2.5`) 연동, 13종 날씨 × 3종 시간대 × 5레이어 배경 렌더링 시스템 고도화, 반응형·접근성·절전 모드 대응 및 UI 임시 날씨/시간대/미세먼지 미리보기 선택기 구현까지 **Phase 1~3 전 과정을 100% 구현 및 검증 완료**하였다.

---

## 2. 단계별 주요 구현 내용

### 2.1 Phase 1A — 기상청 API 결함 수정, 도메인 확장, 에어코리아 미세먼지 연동

1. **도메인 엔티티 및 포트 확장 (`Clean Architecture Lite` 경계 준수)**
   - `ObservationProvenance` (`realtimeObserved`, `forecastDerived`, `heuristicEstimated`, `unavailable`): 가시거리·자외선·기압 데이터의 출처 구분 및 추정치 `"추정"` 배지 표기 근거 제공 (`lib/features/weather/domain/entities/observation_provenance.dart`)
   - `AirQuality` / `AirQualityGrade` (`good`, `moderate`, `bad`, `veryBad`, `unavailable`): 환경부 1시간 등급 기준(`PM10: 0~30/31~80/81~150/151+`, `PM2.5: 0~15/16~35/36~75/76+`) 및 유효 측정값 중 최악 등급(`overallGrade`) 산출 (`lib/features/weather/domain/entities/air_quality.dart`)
   - `WeatherConditionType` (13종 정규 상태 enum) 및 `WeatherWarning` / `WeatherWarningKind` (`heavyRain`, `heavySnow`, `strongWind`, `typhoon` 등) 추가
   - `AirQualityPort`: Application 계층 caller-owned 포트 정의 (`lib/features/weather/application/ports/air_quality_port.dart`) 및 `lib/app/bootstrap/app_provider_overrides.dart` 단일 Composition Root 바인딩

2. **기상청 파서·시각·네트워크 버그 13건(`BUG-01~13`) 및 `GAP-01` 해결**
   - `BUG-01`: `KoreaWeatherData.getWeatherCondition()`에서 `'clear' -> 'sunny'` 매핑 누락으로 맑은 날 `'unknown'`이 반환되던 버그 수정
   - `BUG-02`: `POP == null`일 때 `SKY=1(맑음)`도 강수확률 `20%`로 고정되던 문제를 하늘상태/강수형태 기반 합리적 기본값(`SKY=1 -> 0%`, `SKY=3 -> 20%`, `SKY=4 -> 30%`)으로 개선
   - `BUG-03 / BUG-04`: 가시거리·자외선을 기상청 실측인 것처럼 허위 표기하던 문제를 `ObservationProvenance.heuristicEstimated`로 분리하고 UI `"추정"` 배지 부착 (`KoreaSurfaceObservation` 10m 단위 `vs / 100.0 -> km` 변환 버그 동시 수정)
   - `BUG-05 / BUG-06 / BUG-13`:
     - 초단기실황(`getUltraSrtNcst`): 매시 `+10분` 버퍼(`minute < 10` 시 이전 시각, `00:00~00:09` 전일 `2300` 롤오버)
     - 초단기예보(`getUltraSrtFcst`): 매시 `30분` 발표 `+15분` 버퍼(`minute < 45` 시 이전 시각 `HH30`) 전용 헬퍼 분리
     - 단기예보(`getVilageFcst`): 3시간 발표시각(`02, 05, 08, 11, 14, 17, 20, 23시`) `+10분` 버퍼 적용
   - `BUG-07`: `numOfRows=1000` 고정으로 `+4일/+5일` 예보가 절단되던 문제를 `totalCount` 기반 `pageNo` 자동 페이지네이션 루프(최대 3페이지)로 해결
   - `BUG-08`: KMA 강수·적설 문자열(`'1.0mm 미만'`, `'1.0~29.9mm'`, `'30.0~50.0mm'`, `'50.0mm 이상'`, `'0.5cm 미만'`, `'5.0cm 이상'`) 정밀 파싱
   - `BUG-09`: 기상청 결측 센티넬(`<= -900` 또는 `>= 900`) 전수 필터링 (`-998°C` 노출 원천 차단)
   - `BUG-10`: `PTY=4(소나기)`, `5(빗방울)`, `6(빗방울눈날림)`, `7(눈날림)` 세분화 보존 및 시간별 강수량(`precipitation`)·강수형태(`precipitationType`) 전달
   - `BUG-11`: `HourlyWeather` 시각 슬롯 매칭을 `hour` 비교에서 분 단위 최소 차이(`difference.abs()`) 비교로 개선
   - `BUG-12`: 비공식 Steadman 수식을 제거하고 기상청 공식 계절별 체감온도(5~9월 Stull 습구온도 $T_w$ 기반 여름 체감온도, 10~4월 $T \le 10^\circ\text{C}, V \ge 1.3\text{m/s}$ 겨울 풍속체감온도) 적용 및 `mergeObservation` 시 실측 `T1H/REH/WSD`로 즉시 재계산
   - `GAP-01`: `getUltraSrtFcst`를 병렬 호출하여 현재 시각 슬롯의 `SKY`(하늘상태)와 `LGT`(낙뢰)를 실황과 결합하고, `getVilageFcst` HTTP 500 장애 시에도 실황+초단기예보만으로 현재 날씨를 조립하는 **Non-SPOF 부분 조립** 및 3시간 stale 캐시·429 20분 쿨다운 구현

3. **에어코리아(`AirKoreaService`) 실시간 미세먼지 연동**
   - `GeoDatumConverter.wgs84ToTm2097`: 외부 Proj4 의존성 없이 순수 Dart로 WGS84 경위도 → Molodensky ΔX=-115.80, ΔY=+474.99, ΔZ=+674.11 보정 → Bessel 1841 중부원점 TM(`EPSG:2097`) 변환 구현 (서울·부산 시청 기준 오차 `< 100m`)
   - `SidoNameMapper`: VWorld `level1` 17개 광역시·도 및 구 명칭(`강원도`, `전라북도` 등) → 에어코리아 `sidoName` 매핑
   - `AirKoreaService`:
     - `.env`에 `AIRKOREA_API_KEY` 별도 미지정 시 동일 공공데이터포털 키인 `KOREA_WEATHER_API_KEY` 자동 폴백 지원
     - 근접 측정소 목록 7일 캐시, 시도별 실시간 농도(`numOfRows=200`, `ver=1.3`) 60분 캐시
     - 1순위 측정소 점검(`"-"`, `communication_error`) 시 2순위 근접 측정소 자동 보완
     - VWorld 역지오코딩 실패 시 `getMsrstnAcctoRltmMesureDnsty`(측정소명 직접 조회) 우회 폴백
     - In-flight 요청 중복 제거(single-flight), HTTP 429 / `resultCode=22` 20분 쿨다운, 최대 3시간 stale 캐시 폴백

---

### 2.2 Phase 1B & Phase 2 — 13종 배경 씬, 5레이어 렌더링, 대기질·상세 카드 UI

1. **13종 `WeatherScene` × 3종 `TimeOfDayBand` 결정기 (`weather_scene.dart`)**
   - 13종 씬: `clear`, `partlyCloudy`, `overcast`, `drizzle`, `rain`, `rainHeavy`, `sleet`, `snowLight`, `snow`, `snowHeavy`, `thunderstorm`, `fog`, `unknownFallback`
   - 우선순위: 결측(`unknownFallback`) → 낙뢰(`thunderstorm`, 건조·맑음 노이즈 차단 가드 포함) → 강수 강도(`snowHeavy > snow > sleet > snowLight > rainHeavy > rain > drizzle`) → 실측 안개(`fog`, `PTY==0 && realtimeObserved && visibility < 5.0km`, 히스테리시스 `1.0km` 진입 / `1.2km` 해제) → 하늘상태(`overcast > partlyCloudy > clear`)
   - 반개구간(`[start, end)`) 시간대 판정 및 단일 경계 시각 `Timer`(`nextTimeOfDayBoundary`) 스케줄링
   - 로컬 율리우스일(Julian Date) 기반 5단계 음력 달 위상(`newMoon`, `crescent`, `quarter`, `gibbous`, `fullMoon`) 계산

2. **5레이어 `WeatherSceneStack` 및 성능·가독성 불변식 (`CR-01~09`)**
   - `Layer 1 (SkyLayer)`: 39개(`13 × 3`) 팔레트 2-스톱 그라디언트 + 상단 보호 스크림(`CR-09`) + 태양/5단계 달 위상 렌더링 (`SceneForeground` 텍스트와 전체 39개 조합 WCAG AA 대비비 `>= 4.5:1` 검증 완료)
   - `Layer 2 (CloudLayer & Landscape SVG)`: `PictureRecorder`로 구름 블러 스프라이트 3종을 최초 1회 베이킹해 프레임당 `MaskFilter.blur` 비용 `0` 달성 + `landscape_{base,rain,snow}.svg` 실루엣 연동
   - `Layer 3 (PrecipitationLayer)`: 씬 전환 시 리셋되지 않는 단일 `Ticker` + 고정 120슬롯 파티클 풀(`kMaxEffectParticles = 120`), 강풍 시 빗줄기 기울기 `|dx| <= 12dp`·눈 흔들림 `<= 0.09` 클램핑(`CR-07`), 건조 뇌우 시 강수 파티클 `0개` 분리(`resolvePrecipitationKind`)
   - `Layer 4 (AtmosphereLayer)`: 미세먼지 `나쁨/매우나쁨` 연무(`L4_DUST_HAZE_MILD/HEAVY`, 강수 시 `CR-02`에 의해 자동 `0.0` 억제) + 실측 안개 베일(`CR-04` 합산 불투명도 `<= 0.45`)
   - `Layer 5 (EffectsLayer)`: `W_THUNDERSTORM` 전용 번개 더블 플래시(피크 알파 `<= 0.28`, `disableAnimations` 시 완전 비활성화)

3. **UI 결함(`UI-01~06`) 수정 및 신규 위젯**
   - `UI-01`: `WeatherIcon` 비/소나기/이슬비/강한비/진눈깨비/뇌우/안개/눈날림/결측 아이콘 및 `AppColors.rainy` 적용, `PTY=4` 소나기가 강한 비 씬으로 승격되어도 텍스트 라벨은 `'소나기'` 보존(`localizedWeatherConditionFor`)
   - `UI-02 / CR-08`: 야간·어두운 배경에서 상세 카드(`WeatherDetailsCard`) 내부 타일이 밝은 흰색으로 떠 보이던 문제를 `fg.tileFill`/`fg.tileBorder` 다크 글래스 토큰으로 통일
   - `UI-03 / UI-04 / UI-06`: 시간별 예보 강수량 배지(`0.5mm`), 일별 예보 비/눈 확률·강수량 병기, 풍향 16방위(`북북동 3.2m/s`)·강풍(`>=9m/s` / `>=14m/s`) 배지·가시거리/자외선 `"추정"` 배지 표기
   - `UI-05`: 시간별 예보 1시간/1~3시간/3시간 동적 간격 라벨 및 `±30분` 이내 슬롯만 `'지금'` 표시
   - `AirQualityBadge` & `AirQualityCard`: 히어로 요약 배지(`대기질 좋음`) 및 하단 미세먼지(`PM10`)/초미세먼지(`PM2.5`) 농도·등급·측정소 카드 구현
   - 위치 전환 격리(`_lastWeatherByKey`, `_lastForecastByKey`) 및 `unknownFallback`/stale 전환 시 `300ms` 디바운스 적용

---

### 2.3 Phase 3 — 보조 기상 API, 반응형·접근성·절전 모드, UI 임시 날씨 선택기

1. **기상청 기상특보·자외선 V5·레이더 개선**
   - `KmaWarningService` (`WthrWrnInfoService/getPwnStatus`): `resultCode == '03'(NO_DATA)` 정상 빈 배열 처리, 특보 발효 시 히어로 `_WarningPill` 노출 및 호우·대설 특보 시 `rainHeavy`/`snowHeavy` 자동 승격
   - `KmaUvIndexService` (`LivingWthrIdxServiceV5/getUVIdxV5`): 종료된 V4 대신 V5 엔드포인트 호출(60분 캐시), 실패/미신청 시 시간·월·하늘상태 기반 `heuristicEstimated` 안전 폴백
   - `KoreaRadarService`: 레이더 영상 생성 지연을 고려한 `-5분` 오프셋(`now - 5m`) 및 `tm` 키 기반 10분 공유 메모리 캐시 적용

2. **반응형 레이아웃·접근성·절전 모드**
   - 모바일 가로(`height < 500 && width >= 600`): 좌측 42%(상단바+히어로) / 우측 58%(카드 슬리버 리스트) 2단 분할 및 하단 실루엣 SVG `BoxFit.contain` + 화면 높이 `48%` 클램프
   - 태블릿(`width >= 600 && height >= 500`): 본문 카드 최대 폭 `720dp` 중앙 정렬
   - 접근성: `textScaler 1.5x` 오버플로우 방지(`Wrap` 기반 헤더/타일), 배경 전체 `ExcludeSemantics` + 단일 `RepaintBoundary`, `MediaQuery.disableAnimations` 및 `AppLifecycleState.paused/hidden` 시 `Ticker` 즉시 정지
   - 절전 모드(`powerSaveGlassProvider`): 상단바 토글 버튼(`power_save_toggle`)으로 `GlassCard`의 `BackdropFilter` 블러(`sigma=18`)를 `sigma=0` 고불투명도 폴백으로 즉시 전환

3. **UI 임시 날씨·시간대·미세먼지 미리보기 선택기 (`WeatherScenePreviewSheet`)**
   - 상단바 우측 눈 모양 버튼(`weather_scene_preview_button`) 탭 시 바텀시트 오픈
   - **날씨 상태 13종**(`맑음`, `구름 조금`, `흐림`, `안개`, `이슬비`, `비`, `강한 비`, `진눈깨비`, `눈날림`, `눈`, `많은 눈`, `천둥번개`, `정보 없음`), **시간대 3종**(`낮`, `석양`, `밤`), **미세먼지 등급 4종**(`좋음`, `보통`, `나쁨`, `매우나쁨`)을 조합 선택하여 메인 화면에서 실시간 확인 가능
   - 히어로 상단 `'화면 미리보기 중 · 탭하여 실시간 복귀'` 배지 또는 시트 내 `'실시간 복귀'` 버튼으로 즉시 원래 실시간 날씨로 복귀

---

## 3. 생성 및 수정된 파일 목록

### 3.1 신규 생성 파일
- **문서**
  - `docs/weather-realistic-implementation-plan.md`
  - `docs/weather-states-and-qa.xlsx`
  - `docs/weather-implementation-summary.md`
- **Domain / Application**
  - `lib/features/weather/domain/entities/air_quality.dart`
  - `lib/features/weather/domain/entities/observation_provenance.dart`
  - `lib/features/weather/domain/entities/weather_condition_type.dart`
  - `lib/features/weather/domain/entities/weather_warning.dart`
  - `lib/features/weather/application/ports/air_quality_port.dart`
- **Data Services**
  - `lib/features/weather/data/services/air_korea_service.dart`
  - `lib/features/weather/data/services/geo_datum_converter.dart`
  - `lib/features/weather/data/services/sido_name_mapper.dart`
  - `lib/features/weather/data/services/kma_warning_service.dart`
  - `lib/features/weather/data/services/kma_uv_index_service.dart`
- **Presentation Widgets**
  - `lib/features/weather/presentation/widgets/air_quality_card.dart`
  - `lib/features/weather/presentation/widgets/weather_scene_preview_sheet.dart`
- **Tests**
  - `test/korea_weather_service_test.dart`
  - `test/air_korea_service_test.dart`
  - `test/weather_scene_test.dart`
  - `test/weather_ui_phase2_test.dart`
  - `test/weather_ui_phase3_test.dart`
  - `test/kma_auxiliary_services_test.dart`
  - `test/weather_scene_preview_test.dart`

### 3.2 주요 수정 파일
- `lib/app/bootstrap/app_provider_overrides.dart`
- `lib/core/constants/app_colors.dart`
- `lib/core/constants/app_strings.dart`
- `lib/features/weather/application/providers/weather_providers.dart` (+ `.g.dart`)
- `lib/features/weather/domain/derived_weather_metrics.dart`
- `lib/features/weather/domain/entities/weather.dart`
- `lib/features/weather/domain/entities/hourly_weather.dart`
- `lib/features/weather/domain/entities/weather_forecast.dart`
- `lib/features/weather/data/models/korea_weather_data.dart`
- `lib/features/weather/data/services/korea_weather_service.dart`
- `lib/features/weather/data/services/real_weather_service.dart`
- `lib/features/weather/data/services/korea_radar_service.dart`
- `lib/features/weather/data/repositories/weather_repository_impl.dart`
- `lib/features/weather/presentation/background/weather_scene.dart`
- `lib/features/weather/presentation/background/scene_palette.dart`
- `lib/features/weather/presentation/background/scene_foreground.dart`
- `lib/features/weather/presentation/background/weather_background.dart`
- `lib/features/weather/presentation/background/weather_effect_overlay.dart`
- `lib/features/weather/presentation/pages/weather_page_new.dart`
- `lib/features/weather/presentation/pages/weather_radar_page.dart`
- `lib/features/weather/presentation/widgets/glass_card.dart`
- `lib/features/weather/presentation/widgets/weather_icon.dart`
- `lib/features/weather/presentation/widgets/weather_condition_label.dart`
- `lib/features/weather/presentation/widgets/hourly_forecast_card.dart`
- `lib/features/weather/presentation/widgets/forecast_card.dart`
- `lib/features/weather/presentation/widgets/weather_details_card.dart`
- `lib/features/weather/presentation/widgets/weather_radar_card.dart`
- `lib/features/favorites/application/providers/favorites_providers.dart`
- `lib/features/favorites/presentation/pages/favorites_page_riverpod.dart`
- `lib/features/favorites/presentation/pages/favorites_list_page.dart`
- `KOREA_WEATHER_API_SETUP.md`

---

## 4. 추가 엣지 케이스·데이터 누락·UX 보강 내역

1. **심야(`23:00` 발표) 및 오후 발표분 오늘 최고/최저 기온 누락 방지**
   - `KoreaWeatherService.parseWeatherData`, `KoreaWeatherData.mergeUltraShortForecast`, `KoreaWeatherData.mergeObservation`에서 당일 시간별 기온과 현재 기온(`mergedTemp`)을 오늘 최고/최저 후보에 포함하고, `RealWeatherService`에서 동일 날짜 캐시의 최저/최고 기온을 보존하도록 보강.
2. **초단기실황 강수 없음(`PTY=0`) 시 잔존 예보 강수량/적설량 제거**
   - `KoreaWeatherData.mergeObservation` 및 `WeatherDetailsCard` / `WeatherSummaryCard`에서 실시간 관측 `PTY=0`(`none`)일 때 예보 강수량/적설이 남아 `'강수량 X.X mm'`로 오표시되는 현상을 차단.
3. **시간별 예보 강수확률(`POP`) 누락(`'-'`) 및 `'unknown'` 상태 덮어쓰기 방지**
   - `parseUltraShortForecast`, `_hourlyWeatherFor`, `_mergeHourlySlots`에서 `POP` 부재 시 `DerivedWeatherMetrics.precipitationProbability`로 폴백하고, 초단기예보 슬롯이 `'unknown'`일 때 단기예보의 유효 날씨 상태를 보존.
4. **새로고침 시 선택 지역명 유실 방지 및 지역 전환 시 미리보기 초기화**
   - `CurrentWeather.refreshWeather()`가 기존 `weather.location` 주소를 유지하도록 수정하고, `WeatherPageNew.didUpdateWidget`에서 다른 지역으로 이동 시 임시 미리보기(`_previewConfig`)를 자동 해제.
5. **즐겨찾기 상태 훼손 방지 및 검색 화면 즐겨찾기 토글·재시도 개선**
   - `FavoritesList`에서 추가/삭제 실패 시 기존 로드된 목록 상태가 `AsyncValue.error`로 덮어써지지 않도록 보존하고, 검색 결과 별표 버튼에서 즐겨찾기 추가/삭제 토글 및 목록 에러 화면 `'다시 시도'` 버튼을 지원.
6. **주간 예보 일별 최대 강수확률 표시·다크 씬 가독성 및 대기질 측정 시각 표시**
   - `ForecastCard`에서 다크 씬 `'오늘'` 라벨 대비 색상을 보정하고 일별 최대 강수확률(`강수 XX%`)을 함께 표시하며, `AirQualityCard`에서 측정소명 옆에 측정 시각(`HH:mm`)을 표시.
7. **강수 레이더 백그라운드 타이머 정지 및 에러 재시도 버튼 추가**
   - `WeatherRadarCard`에 `WidgetsBindingObserver`를 적용해 앱 비활성화 시 재생 타이머를 자동 정지하고, 네트워크 실패 시 `'다시 시도'` 버튼을 제공.

---

## 5. 검증 및 테스트 결과 요약

| 검증 항목 | 실행 명령 / 방법 | 결과 |
| --- | --- | --- |
| 코드 포맷팅 | `dart format --output=none --set-exit-if-changed` | 변경 필요 0건 (통과) |
| 정적 분석 | `flutter analyze --no-pub` | `No issues found!` (에러·경고 0건) |
| 아키텍처 경계 감사 | `domain` / `application` / `presentation` import 방향 검사 | 위반 0건 (`lib/app` 단독 조립) |
| 전체 단위·위젯 테스트 | `flutter test` (총 14개 테스트 파일, **111개 테스트 케이스**) | **111 / 111 전체 통과** |
| 실 API 연동 (`.env`) | 기상청 단기예보 3종 + VWorld + 에어코리아 2종 실호출 | 실시간 `200 OK` (서울 중구 `PM10=22 좋음`, `PM2.5=9 좋음`) |
| iOS 시뮬레이터 검증 | `iPhone 17` 빌드·설치·실행 (`--dart-define-from-file=.env`) | 실시간 날씨·대기질 렌더링 및 13종 날씨 미리보기 시트 동작 확인 |
