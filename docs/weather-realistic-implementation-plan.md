# `weather_app` 현실적 날씨·대기질 배경 및 UI 구현 기획서

- 작성일: 2026-11-17 (1~10회차 반복 검토 최종 확정)
- 기준 문서: [docs/architecture.md](file:///Users/swpark/Projects/sw.park/weather_app/docs/architecture.md) (코드베이스·공식 API 전수 감사 `BUG-01~13`, `GAP-01~07`, `UI-01~06` 반영)
- 연계 산출물: [docs/weather-states-and-qa.xlsx](file:///Users/swpark/Projects/sw.park/weather_app/docs/weather-states-and-qa.xlsx)
- 설계 전제:
  - 현행 토스 스타일 글래스 UI(`GlassCard`, `WeatherPageNew`, `SceneForeground`, `ScenePalette`, `landscape_{base,rain,snow}.svg`, Pretendard 타이포그래피, `WeatherDetailsCard` 2×3 및 동일 파일 내 `WeatherSummaryCard` 3열, `HourlyForecastCard`, `ForecastCard`, `WeatherRadarCard`)를 유지·확장한다.
  - 우선순위(`P0` / `P1` / `P2`)는 사용자 기능 기준(필수 / 선택·보완 / 제외·보류)을 따르며, 현행 코드베이스의 치명적 데이터/UI 버그(`BUG-01~13`, `UI-01~06`) 교정을 포함한다.
  - 아키텍처는 Feature-First Clean Architecture Lite(`app` 조합 루트, `features/<feature>/{api,application,domain,data,presentation}`, `shared`) 의존성 방향을 준수한다.

---

## 1. 기상청 및 공식 대기질 데이터 제공 범위 분석

### 1.1 관측(Observation) vs 예보(Forecast) vs 천문/지수 구분

현행 코드는 **전일(D-1) 종관관측(`AsosHourlyInfoService`)**과 **단기예보(`getVilageFcst`)**를 실시간 관측과 혼용하고 있다(`BUG-02`). 이를 해결하기 위해 모든 데이터 소스를 **관측(실황)**, **예보**, **파생/천문**으로 엄격히 분리하고 도메인에 항목별 출처 메타데이터(`ObservationProvenance`: `realtimeObserved` / `forecastDerived` / `heuristicEstimated` / `unavailable`)를 `visibilityProvenance`, `uvProvenance`, `pressureProvenance`로 명시한다.

| 기관 / 서비스 | 오퍼레이션 / 엔드포인트 | 구분 | 제공 요소 (`category` / 필드) | 발표·갱신 주기 | 현행 구현 갭 및 신뢰성 판단 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 기상청 단기예보 (`VilageFcstInfoService_2.0`) | `getUltraSrtNcst` (초단기실황) | **관측 (실황)** | `T1H`, `RN1`(실수 mm), `UUU`, `VVV`, `REH`, `PTY`(`0,1,2,3,5,6,7`), `VEC`, `WSD` | 매시 정시 생성, **매시 +10분 이후 제공** (내부 10분 갱신) | `SKY` 미제공. 현행 `base_time` 계산 오류(`BUG-04`)로 20~59분 호출 시 실패 |
| 기상청 단기예보 (`VilageFcstInfoService_2.0`) | `getUltraSrtFcst` (초단기예보) | **예보 (초단기 6h)** | `T1H`, `RN1`(구간문자), `SKY`(`1,3,4`), `REH`, `PTY`(`0,1,2,3,5,6,7`), **`LGT`(kA)**, `VEC`, `WSD` | 매시 30분 발표, **매시 45분 이후 제공** (1시간 간격 6시간) | **미연동(`GAP-01`)**. 현재 하늘상태(`SKY`) 및 낙뢰(`LGT`, P1) 판정의 1순위 예보 소스 |
| 기상청 단기예보 (`VilageFcstInfoService_2.0`) | `getVilageFcst` (단기예보 +4/+5일) | **예보 (단기 +4/+5일)** | `TMP`, `TMN`, `TMX`, `SKY`(`1,3,4` — `2`는 2019.06.04 폐지), `PTY`(`0,1,2,3,4`), `POP`, `PCP`, `SNO`, `REH`, `VEC`, `WSD`, `WAV` | 1일 8회(`02~14시` +4일 / `17~23시` +5일, `+4/+5일`은 3h 간격 정성코드), **+10분 이후 제공** | `+10분` 버퍼 누락(`BUG-05`), `numOfRows=1000` 절단(`BUG-06` — `17~23시` 발표 `1,040~1,090건` 페이지네이션 필요), `PTY=4`/강수·적설 문자열/연장 `WSD`/결측치(`±900`) 오류(`BUG-07~11`, `PTY=7 -> heavy_snow` 오명명 포함) |
| 기상청 ASOS 시간자료 (`AsosHourlyInfoService`) | `getWthrDataList` | **과거 관측 (D-1)** | 기압(`pa`/`ps`), 시정(`vs`, **단위 10m**) 등 | 전일(D-1) 00~23시 자료 (당일 10시 이후 반영) | **실시간 파이프라인에서 제거(`BUG-02`)**. 실시간 시정·기압 용도 사용 금지. `KoreaSurfaceObservation.fromItem` `vs / 100` 단위 오류(`BUG-03`)는 즉시 교정 후 과거조회 전용/P2로 격하 |
| 기상청 API허브 / 포털 (지상 실시간 관측) | `kma_sfctm2.php` / `SfcInfoService` | **관측 (실황)** | 실시간 `VS`(시정, 10m), `SD_TOT`/`SD_NEW`(적설), 기압 | 10분~1시간 실황 (apihub 고정폭 텍스트 / 포털 심의승인) | **P2 (선택 확장)**. 별도 apihub 텍스트 파서/심의승인 비용으로 P1 제외. 연결 시에만 `visibilityProvenance = realtimeObserved` 부여 |
| 기상청 API허브 / 포털 (낙뢰 실시간 관측) | `lgt_pnt.php` / `LgtInfoService` | **관측 (실황)** | 전국 21개소 낙뢰 위경도, 강도(kA), 대지/운간 타입 | 5분 주기 (apihub 고정폭 텍스트 / 포털 심의승인) | **P2 (선택 확장)**. P1 뇌우는 기존 키로 즉시 호출 가능한 `getUltraSrtFcst` `LGT`만 사용 |
| 기상청 API허브 레이더 (`nph-qpf_ana_img`) | 초단기 강수예측 분포도 | **예보 (영상)** | 전국 단일 고정 PNG (`map=HR`, `ef=0~60/120`, 최대 360) | 10분 주기 (생성 지연 3~5분 존재) | 생성 지연 `-5분` 미보정(`GAP-06`). **전국 단일 이미지이므로 지역별 캐시 키 분리 금지**(10분 TTL 전역 시간 캐시). P1은 `ef=0~60` 또는 `0~120` 유지 |
| 기상청 특보 (`WthrWrnInfoService`) | `getPwnStatus` / `getWthrWrnMsg` | **특보 (실시간)** | 호우·대설·강풍·폭염·한파·황사·태풍 등 발효 현황 | 수시 발표 (미발효 시 `resultCode=03 NO_DATA`) | **미연동(`GAP-04`, P1)**. 호우/대설/강풍 등급 보강 및 1줄 배너 |
| 기상청 생활기상지수 (`LivingWthrIdxServiceV5`) | `getUVIdxV5` (`getAirDiffusionIdxV5`는 P2) | **예보 (지수)** | 자외선지수(0~75h, `areaNo`), 참고: `getSenTaIdxV4`는 **2026.05.11 서비스 종료** | 일 2~4회 | **미연동(`GAP-03`)**. P1에서 `getUVIdxV5` 연동(`uvProvenance = forecastDerived`), 미수신 시 `DerivedWeatherMetrics.uvIndex` 폴백(`heuristicEstimated` 표기). 체감온도는 공식 산출식 직접 계산 필수 |
| 에어코리아 (`MsrstnInfoInqireSvc` + `ArpltnInforInqireSvc`) | `getNearbyMsrstnList`, `getMsrstnAcctoRltmMesureDnsty`, `getCtprvnRltmMesureDnsty` | **관측 (실황)** | `PM10`, `PM2.5`, `pm10Grade1h`, `pm25Grade1h`, `pm10Flag`, `pm25Flag` (`ver=1.3~1.5` 필수) | 매시 15분 내외 (개발 **서비스별 500건/일**, 운영 10,000건/일) | **미연동(`GAP-02`, P0)**. WGS84→Bessel 데이텀 변환 + 중부원점 TM(`EPSG:2097`), `VWorld level1 → 17개 시도명` 매핑 및 60분 캐시 필수 |
| 로컬 천문/산출 (`SolarTimes`, 로컬 월령) | `SolarTimes` (NOAA) + 로컬 월령식 | **천문 (로컬 계산)** | 일출/일몰(`-0.833°`), 월령(`0~29.53일` 순수 Dart 계산) | 오프라인 즉시 | `SolarTimes` 유지. **KASI `LunPhInfoService`/`RiseSetInfoService` 외부 HTTP API는 P2 제외**, P1 달 위상은 ~10줄 로컬 월령 공식만 사용 |

### 1.2 기능 기준 P0 / P1 / P2 분류표

> 본 분류는 사용자 기능 요구사항 및 ROI 기준이며, 코드베이스·공식 API 감사 결과(`BUG-01~13`, `GAP-01~07`, `UI-01~06`)를 실제 구현 복잡도 감사를 거쳐 재정렬한 기준표다.

| 우선순위 | 분류 기준 | 포함 항목 (데이터 · UI · 배경 표현) |
| :--- | :--- | :--- |
| **P0 (필수)** | 핵심 날씨·대기질 정확성 및 기본 씬/가독성 | • 하늘상태 3종: 맑음(`SKY=1`), 구름많음(`SKY=3`), 흐림(`SKY=4`)<br>• 강수 시각 상태 3종 + 눈 3종 + 진눈깨비 1종: 이슬비/약한 비(`W_DRIZZLE`), 보통 비/소나기(`W_RAIN` — `PTY=4` 라벨 `'소나기'` 유지), 강한 비(`W_RAIN_HEAVY`), 진눈깨비(`W_SLEET`), 눈날림/약한 눈(`W_SNOW_LIGHT`), 눈(`W_SNOW`), 많은 눈(`W_SNOW_HEAVY`)<br>• 낮/밤 구분 및 일출·일몰(`SolarTimes` ±45m) 배경 변화<br>• 기온·기상청 신(新)체감온도(하절기 5~9월 Stull 습구식 / 동절기 10~4월 풍속냉각식) 및 실황 병합 후 재계산<br>• 풍속(`WSD`)·풍향(`VEC` 16방위) 표시, 연장구간(`+4/+5일`) 정성코드(`PCP/SNO/WSD`) 정상 매핑<br>• 에어코리아 연계 `PM10`/`PM2.5` 등급(좋음/보통/나쁨/매우나쁨) 및 수치 UI 표시(In-Memory + `SharedPreferences` 경량 캐시로 500건 한도 보호)<br>• `ObservationProvenance` 메타(`visibility`/`uv`/`pressure` 출처 분리로 추정치 오인 차단)<br>• 현행 치명적 데이터·UI 결함 해소 (`BUG-01~13`, `UI-01~06` 및 상단 하늘 휘도 기반 Hero 가독성 교정) |
| **P1 (선택·보완)** | 저비용·고효용 모션·특보·제한적 대기 연출 | • **`getUltraSrtFcst` `LGT` 기반 뇌우**: `LGT > 0` 확인 시 Layer 5 제한적 번개 플래시(`W_THUNDERSTORM`)<br>• **대기질 배경 탁도**: `PM10`/`PM2.5` 나쁨·매우나쁨 & 비강수 시 Layer 4 제한적 탁도 오버레이(`alpha <= 0.24`)<br>• **풍속 반영 모션(`M_WIND_MOTION`)**: `WSD`에 연동된 구름 드리프트 속도 및 빗줄기/눈송이 기울기·속도 보정(상태 갱신 시 즉시 반영)<br>• **강수량별 파티클 밀도/속도**: `W_DRIZZLE`/`W_RAIN`/`W_RAIN_HEAVY` 및 `W_SNOW_*` 단계별 연속 풀링(리셋 제거)<br>• **로컬 월령 달 위상**: ~10줄 로컬 율리우스일 계산 기반 5단계 달 위상 클리핑(외부 KASI API 호출 없음)<br>• **`getUVIdxV5` · `WthrWrnInfoService` · 레이더 지연 보정**: 공식 자외선지수, 특보 1줄 배너, 레이더 `-5분` 보정 및 10분 전역 공유 캐시(`ef=0~60` 또는 `0~120`)<br>• **생명주기·모션 접근성·태블릿 중앙 정렬**: `AppLifecycleState` 정지, `MediaQuery.disableAnimations` 정적 모드, 명시적 `sigma=0` 절전 토글, 태블릿 `maxWidth: 720dp` 중앙 단일 컬럼 |
| **P2 (제외·보류)** | 고비용 물리/3D/천문 & 외부 승인·저효용 항목 | • 3D 구름 형태·고도 모델링, 구름 그림자 물리 계산, 정밀 Rayleigh/Mie 대기 산란, 태양광 볼류메트릭/렌즈 플레어<br>• 개별 빗방울 종단속도·충돌 궤적, 눈 결정 세부 형태·적설 쌓임 물리, 낙뢰 지점·분기 정밀 재현, 달 크레이터·고도/방위각·실시간 별자리<br>• 황사 광학 산란, 레이더 3D 강수 재구성 및 6시간(37장) 대용량 프리로드<br>• **`AsosHourlyInfoService` (D-1 과거자료)**, **`kma_sfctm2.php`/`lgt_pnt.php` (apihub 고정폭 텍스트 파서)**, **`SfcInfoService`/`LgtInfoService` (심의승인)**, **`W_FOG` (실시간 시정 어댑터 연동 전제 조건부 상태)**, **`LunPhInfoService` API**, **`getAirDiffusionIdxV5`**<br>• 저사양 GPU 자동 하드웨어 프로파일링, 태블릿 2열 대시보드 분할, 전체 날씨 Isar 오프라인 영구 DB 스키마 |

---

## 2. 실제 구현 가능한 날씨 상태 목록 (통폐합 25종)

시각적으로 구별되지 않거나 단기예보(`'1.0~29.9mm'`)에서 애초에 분리할 수 없는 상태(`W_RAIN_LIGHT` vs `W_RAIN_MODERATE`, `W_SHOWER` vs `W_RAIN_HEAVY`, `W_FOG` vs `W_MIST`)를 통폐합하고, 상태가 아닌 풍속 모션(`W_WINDY_MOTION`)은 모디파이어로 분리하여 **총 25종(P0 19종, P1 5종, P2 조건부 1종)**으로 단순화한다.

### 2.1 핵심 기상 상태 (`W_*`, 13종)

| 상태 ID | 표시명 (KR) | 판정 조건 (`PTY` / `SKY` / `RN1`·`PCP` / `SNO` / `LGT` / `VS`) | 주 데이터 소스 | 우선순위 |
| :--- | :--- | :--- | :--- | :--- |
| `W_CLEAR` | 맑음 | `PTY == 0` && `SKY == 1` | `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_PARTLY_CLOUDY` | 구름 많음 | `PTY == 0` && `SKY == 3` | `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_OVERCAST` | 흐림 | `PTY == 0` && `SKY == 4` | `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_DRIZZLE` | 이슬비 / 약한 비 | `PTY == 5` OR (`PTY == 1` && (`0.0 <= RN1 < 3.0` / `'1mm 미만'` / 연장 `PCP == 1`)) | `getUltraSrtNcst` → `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_RAIN` | 비 / 소나기 | (`PTY == 1` && (`3.0 <= RN1 < 15.0` / `'1.0~29.9mm'` / 연장 `PCP == 2` / `RN1 == null`)) OR (`PTY == 4` && `< 15.0mm` / `'1.0~29.9mm'` / 연장 `PCP in {1,2}` / `PCP == null`) *(라벨은 `PTY==4` 시 `'소나기'` 유지)* | `getUltraSrtNcst` → `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_RAIN_HEAVY` | 강한 비 / 강한 소나기 | **`PTY in {1, 4}`** && (`RN1 >= 15.0` / `'30.0~50.0mm'` / `'50.0mm 이상'` / 연장 `PCP == 3` / 호우특보) | `getUltraSrtNcst` → `getUltraSrtFcst` → `getVilageFcst` + `WthrWrnInfoService` | **P0** |
| `W_SLEET` | 진눈깨비 | `PTY == 2` (비/눈) OR `PTY == 6` (빗방울눈날림) | `getUltraSrtNcst` → `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_SNOW_LIGHT` | 눈날림 / 약한 눈 | `PTY == 7` OR (`PTY == 3` && (`SNO < 0.5cm` / `'0.5cm 미만'` / `'적설없음'`)) | `getUltraSrtNcst` → `getUltraSrtFcst` → `getVilageFcst` | **P0** |
| `W_SNOW` | 눈 | `PTY == 3` && (`0.5 <= SNO < 5.0cm` / 연장 `SNO == 1` / `SNO == null`) | `getUltraSrtNcst` → `getVilageFcst` | **P0** |
| `W_SNOW_HEAVY` | 많은 눈 | `PTY == 3` && (`SNO >= 5.0cm` / 연장 `SNO == 2` / 대설특보) | `getVilageFcst` + `WthrWrnInfoService` | **P0** |
| `W_UNKNOWN_FALLBACK` | 정보 없음 | `SKY`·`PTY` 모두 결측(`±900`/네트워크 오류 후 캐시 부재) | 폴백 규칙 | **P0** |
| `W_THUNDERSTORM` | 천둥번개 (오버레이 승격) | `getUltraSrtFcst` `LGT > 0` && (`PTY != 0` \|\| `SKY == 4`) *(마른 맑은 하늘 오작동 차단; L3 강수는 실제 `PTY`에 종속)* | `getUltraSrtFcst` | **P1** |
| `W_FOG` | 안개 / 박무 *(조건부)* | **`visibilityProvenance == realtimeObserved`** && `PTY == 0` && `visibilityKm < 5.0` (`< 1.0km` 시 해/달 `0.0`, `1.0~5.0km` 시 해/달 `0.40`, 베일 알파 연속 보간) | 실시간 시정 어댑터 연결 시에만 활성 | **P2 (조건부)** |

> **안개/시정 엄격 원칙 (`CR-05`)**: `DerivedWeatherMetrics.visibilityKm`(습도/강수 휴리스틱) 또는 전일(D-1) `AsosHourlyInfoService` 자료는 `visibilityProvenance != realtimeObserved`이므로 절대 `W_FOG`를 활성화하지 않으며, 상세 카드에서도 `"추정"` 보조 표기 또는 `"-"`로 표기해 실시간 관측으로 오인시키지 않는다.

### 2.2 시간대 · 천문 상태 (`T_*`, 4종)

> 경계 시각 누락(`weather_scene.dart` 엄격 부등호 `<`/`>` 사용)을 방지하기 위해 반열린 구간 `[start, end)`을 적용한다.

| 상태 ID | 명칭 | 판정 조건 (반열린 구간) | 주 데이터 소스 | 우선순위 |
| :--- | :--- | :--- | :--- | :--- |
| `T_DAY` | 낮 | `sunrise + 45m <= now < sunset - 45m` | `SolarTimes.forDate` | **P0** |
| `T_SUNRISE_SUNSET` | 일출·일몰 | `(sunrise - 45m <= now < sunrise + 45m)` \|\| `(sunset - 45m <= now < sunset + 45m)` (`TimeOfDayBand.sunset`) | `SolarTimes.forDate` | **P0** |
| `T_NIGHT` | 밤 | `now < sunrise - 45m` \|\| `now >= sunset + 45m` | `SolarTimes.forDate` | **P0** |
| `T_MOON_PHASE` | 달 위상 (5단계) | `T_NIGHT` & (`SKY in {1,3}` & `PTY == 0`) 시 로컬 월령(`0~29.53`) → 신월/초승/상현/보름/하현 | 로컬 율리우스일 월령 계산 | **P1** |

### 2.3 모션 모디파이어 (`M_*`, 1종)

| 모디파이어 ID | 명칭 | 판정 조건 및 동작 | 주 데이터 소스 | 우선순위 |
| :--- | :--- | :--- | :--- | :--- |
| `M_WIND_MOTION` | 풍속 모션 보정 | 연속 `windFactor = ((WSD ?? 2.0) / 15.0).clamp(0.0, 1.0)`로 L2 구름 속도(최대 2.4배)·L3 빗줄기 기울기/눈 진폭 상시 보정. 연장구간 정성코드 `WSD=1/2/3`은 각각 `2.0/6.5/11.0 m/s`로 환산. `WSD >= 9.0` 또는 강풍특보 시 보조 배지/아이콘 표시 | `getUltraSrtNcst` → `getVilageFcst` + `WthrWrnInfoService` | **P1** |

### 2.4 대기질 상태 및 배경 탁도 모디파이어 (`A_*`, `L4_*`, 7종)

| 상태 ID | 등급 / 명칭 | 환경부 1시간 등급 기준 (`PM10` / `PM2.5`, ㎍/㎥) | 주 데이터 소스 | 우선순위 |
| :--- | :--- | :--- | :--- | :--- |
| `A_GOOD` | 좋음 | `grade=1`: `PM10 0~30`, `PM2.5 0~15` (둘 중 나쁜 쪽 기준) | 에어코리아 `getMsrstnAcctoRltmMesureDnsty` (`ver=1.3~1.5`) | **P0** |
| `A_MODERATE` | 보통 | `grade=2`: `PM10 31~80`, `PM2.5 16~35` | 에어코리아 실황 / 시도 일괄 캐시 | **P0** |
| `A_BAD` | 나쁨 | `grade=3`: `PM10 81~150`, `PM2.5 36~75` (UI 배지·카드 표시) | 에어코리아 실황 | **P0** |
| `A_VERY_BAD` | 매우나쁨 | `grade=4`: `PM10 >= 151`, `PM2.5 >= 76` (UI 배지·카드 표시) | 에어코리아 실황 | **P0** |
| `A_UNAVAILABLE` | 미수신/점검 | 값 `-`/`null`, `pm10Flag`/`pm25Flag` 점검, 한도 초과/캐시 만료 | 폴백/캐시 | **P0** |
| `L4_DUST_HAZE_BAD` | 나쁨 배경 탁도 | `A_BAD` && 비강수(`PTY == 0`) 시 Layer 4 제한적 황사/연무 틴트(`alpha <= 0.12`) | 에어코리아 + `W_*` 상태 | **P1** |
| `L4_DUST_HAZE_VERY_BAD` | 매우나쁨 배경 탁도 | `A_VERY_BAD` && 비강수(`PTY == 0`) 시 Layer 4 제한적 탁도(`alpha <= 0.22`, 상한 `0.24`) | 에어코리아 + `W_*` 상태 | **P1** |

---

## 3. 날씨 상태별 배경 디자인 규칙 (5레이어 명세)

기존 `WeatherBackground` + `WeatherEffectOverlay`의 2단 구성을 **5레이어 합성 스택(`WeatherSceneStack`)**으로 구조화한다. 기존 `ScenePalette`, `SceneForeground`, `landscape_{base,rain,snow}.svg` 3종 에셋은 그대로 재사용하며, 상태 조합을 레이어별 파라미터 조합으로 해결한다.

```text
Stack(fit: StackFit.expand)
 ├─ Layer 1: SkyLayer           (하늘 2-stop 그라데이션 + 해/달·위상·헤일로)
 ├─ Layer 2: CloudLayer         (구름 파티클 + 풍속 연동 드리프트 + SVG 실루엣 틴트)
 ├─ Layer 3: PrecipitationLayer (약한 비/비/강한 비/눈/진눈깨비 강도별 파티클)
 ├─ Layer 4: AtmosphereLayer    (P1: 에어코리아 탁도 / P2-조건부: 실시간 시정 연무)
 └─ Layer 5: EffectsLayer       (P1: LGT 기반 제한적 번개 플래시)
```

### 3.1 Layer 1 — SkyLayer (기존 `ScenePalette` + `_Celestial` 확장)

- **하늘 그라데이션**: 현행 `ScenePalette._skyGradient(scene, band)`의 토스 톤 팔레트 유지, 신규 씬(`thunderstorm`, `fog`[조건부]) 팔레트 확장:
  - `clear` / `partlyCloudy` / `cloudy` / `rain` / `snow`: 현행 [scene_palette.dart](file:///Users/swpark/Projects/sw.park/weather_app/lib/features/weather/presentation/background/scene_palette.dart#L50-L91) 컬러 그대로 계승.
  - `thunderstorm`: 낮 `[0xFF4B5568, 0xFF7B8599]`, 일몰 `[0xFF3E355C, 0xFF6B5D7A]`, 밤 `[0xFF101522, 0xFF22293D]`.
  - `fog` (P2 조건부): 낮 `[0xFFB4C0CE, 0xFFDCE3EB]`, 일몰 `[0xFF8C7E9E, 0xFFD4B59E]`, 밤 `[0xFF283044, 0xFF444E66]`.
- **천체(`_Celestial`) 가시성 규칙 (`UI-03` 결함 교정)**:
  - `W_CLEAR`: `1.0`
  - `W_PARTLY_CLOUDY`: `0.85` (구름 뒤 은은한 헤일로)
  - `W_FOG` (박무 구간 `1.0~5.0km`): `0.40` (부드러운 윤곽)
  - `W_OVERCAST`, `W_DRIZZLE`, `W_RAIN`, `W_RAIN_HEAVY`, `W_SLEET`, `W_SNOW_*`, `W_THUNDERSTORM`, `W_FOG` (`< 1.0km`), `W_UNKNOWN_FALLBACK`: **`0.0` (비노출)**
- **달 기본 위상(P1)**: `T_NIGHT` && `celestialOpacity > 0`일 때 로컬 월령(`0~29.53일`)을 5단계(`신월 0.12 투명 실루엣`, `초승/그믐`, `상현/하현 반달`, `보름달 원형`)로 `CustomPainter` Path 클리핑 처리한다(외부 KASI API·크레이터·고도 계산 P2 제외).

### 3.2 Layer 2 — CloudLayer (구름 + `landscape_*.svg` 실루엣)

- **구름 레이어**: 현행 `WeatherEffectOverlay._paintClouds`의 3-blob RRect 구름 볼륨 형상을 유지하되, **매 프레임 `MaskFilter.blur` 호출을 0회로 제거**한다(초기화 시 오프스크린 `PictureRecorder`→`ui.Image` 스프라이트 3종을 1회 베이크하거나 `RadialGradient` 소프트 블롭으로 대체). 상태별 개수·불투명도:
  - `W_CLEAR`: 2개(매우 옅음, alpha 낮 `0.14`/밤 `0.08`)
  - `W_PARTLY_CLOUDY`: 4~5개(중간 크기, alpha 낮 `0.26`/밤 `0.14`)
  - `W_OVERCAST`: 7~8개(넓은 중첩, 회색빛 틴트 `0xFFDCE4EE` alpha `0.36`, 밤 `0xFF5A6780` alpha `0.24`)
  - `W_DRIZZLE`/`W_RAIN`/`W_RAIN_HEAVY` / `W_SNOW_*` / `W_THUNDERSTORM`: 상단 암운 6~8개 띠 형태(상단 `0~32%` 영역 집중, `MaskFilter.blur` 프레임당 0회)
- **실루엣 SVG 매핑**: 기존 3종 SVG 자산 유지(`landscape_base.svg`, `landscape_rain.svg`, `landscape_snow.svg`):
  - `W_DRIZZLE`, `W_RAIN`, `W_RAIN_HEAVY`, `W_THUNDERSTORM`(비/무강수) → `landscape_rain.svg`
  - `W_SNOW_*`, `W_SLEET` → `landscape_snow.svg`
  - `W_CLEAR`, `W_PARTLY_CLOUDY`, `W_OVERCAST`, `W_FOG`, `W_UNKNOWN_FALLBACK` → `landscape_base.svg`
  - `ColorFilter.mode(palette.silhouetteTint, BlendMode.srcIn)` 방식 유지.

### 3.3 Layer 3 — PrecipitationLayer (강수 강도별 파티클)

- 강수량(`RN1`/`PCP`, `SNO`)에 따른 P0/P1 통합 7단계 파티클:
  - **이슬비/약한 비(`W_DRIZZLE`)**: `35`개, 길이 `6~10dp`, 두께 `1.0`, 투명도 `0.34`, 주기 `2100ms`
  - **보통 비/소나기(`W_RAIN`)**: `80`개, 길이 `12~18dp`, 두께 `1.4`, 투명도 `0.50`, 주기 `1450ms`
  - **강한 비/강한 소나기(`W_RAIN_HEAVY`)**: `120`개(상한), 길이 `16~24dp`, 두께 `1.7`, 투명도 `0.62`, 주기 `1100ms`
  - **눈날림/약한 눈(`W_SNOW_LIGHT`)**: `28`개, 반지름 `1.2~2.0`, 주기 `11000ms`
  - **보통 눈(`W_SNOW`)**: `65`개, 반지름 `1.5~3.0`, 주기 `9000ms`
  - **많은 눈(`W_SNOW_HEAVY`)**: `100`개, 반지름 `1.8~3.6`, 주기 `7200ms`
  - **진눈깨비(`W_SLEET`)**: 비 파티클 `45`개 + 눈 파티클 `35`개 동시 렌더 (총 `80`개, 상한 120 이내)

### 3.4 Layer 4 — AtmosphereLayer (P1 제한적 탁도 & P2-조건부 관측 안개)

- **대기질 탁도(`L4_DUST_HAZE_*`, P1)**:
  - `A_BAD` (`W_CLEAR`/`W_PARTLY_CLOUDY`): 낮 `Color(0xFFC9A86A)` alpha `0.12`, 일몰 `Color(0xFFB88B58)` alpha `0.10`, 밤 `Color(0xFF6B5D4A)` alpha `0.08`의 상·중단 수직 그라데이션. (`W_OVERCAST` 시 `0.08 / 0.07 / 0.06`으로 감쇠)
  - `A_VERY_BAD` (`W_CLEAR`/`W_PARTLY_CLOUDY`): 낮 `Color(0xFFB88746)` alpha `0.22`, 일몰 `Color(0xFFA06E42)` alpha `0.18`, 밤 `Color(0xFF5C4A36)` alpha `0.14`. (`W_OVERCAST` 시 `0.15 / 0.13 / 0.10`으로 감쇠)
  - **가독성 보호**: 탁도 최대 알파를 **`0.24` 이하**로 하드캡하며, 낮/탁도 결합 시 상단 Hero 텍스트 컬러는 3.6절 휘도 규칙을 따른다.
- **안개/박무 연무(`W_FOG`, P2 조건부 — 실시간 시정 어댑터 연결 시)**:
  - 하단(`y = 45~100%`)에서 상단으로 옅어지는 안개 베일 그라데이션. 시정(`0.2~5.0km`)에 따라 하단 알파를 `0.42`(< 1.0km 안개) → `0.20`(3~5km 박무)로 연속 보간한다.
  - 낮/일몰은 밝은 은백색(`0xFFE6ECF2`), 밤은 짙은 남회색(`0xFF6F7B8F`) 사용하여 야간 눈부심 방지.

### 3.5 Layer 5 — EffectsLayer (P1 뇌우 번개 플래시)

- `W_THUNDERSTORM` 활성 시(`getUltraSrtFcst` `LGT > 0` && 강수 또는 흐림 동반 시)에만 동작.
- 화면 전체가 아닌 상단 하늘(`y = 0~55%`)에 방사형 플래시 2연타(60ms + 90ms) 후 **최소 4.5~8.0초 무작위 쿨다운**을 둔다. 최대 밝기 알파 `0.28` 상한으로 광과민/눈부심을 방지하며, `MediaQuery.disableAnimations` 시 완전 비활성화한다.

### 3.6 `SceneForeground` 전경 대비 보호 규칙 (`UI-02` & WCAG 2.1 수학 검증 교정)

- **현행 결함 분석**:
  1. `WeatherDetailsCard`의 `_DetailTile`이 `fg`를 받지 않고 `Colors.white.withValues(alpha: 0.42)`를 하드코딩해, 야간(`TimeOfDayBand.night`) 어두운 글래스 카드 위에 흰색 박스가 뜨는 불일치가 있다(`UI-02`).
  2. `WeatherPageNew`의 `_buildTopBar`·`_buildHero`가 `fg`를 무시하고 `Colors.white`를 하드코딩하고 있다. **실제 WCAG 2.1 상대 휘도 검증 결과**, 낮 흐림(`0xFF9CB0C9`, $L=0.415$), 낮 눈(`0xFFA9C3E0`, $L=0.517$), 낮 안개(`0xFFB4C0CE`, $L=0.506$) 배경 위에서 흰색(`#FFFFFF`) 텍스트의 명도 대비는 **`1.85:1 ~ 2.26:1`**에 불과하며, `alpha <= 0.16` 어두운 스크림만으로는 배경 휘도가 충분히 내려가지 않아 `4.5:1` 달성이 수학적으로 불가능하다(`4.5:1` 달성에는 `alpha >= 0.48` 흑색 스크림이 필요해 밝은 하늘 디자인이 훼손됨).
- **개선 규칙 (`SceneForeground.of(scene, band)` 휘도 분기)**:
  1. **`_DetailTile` 토큰 통일**: `_DetailTile`에 `SceneForeground fg`를 주입받아 `fg.isDark == true`(야간·뇌우)일 때 `tileFill = Colors.white.withValues(alpha: 0.08)`, `tileBorder = Colors.white.withValues(alpha: 0.14)`, 라벨 `fg.textSecondary`, 값 `fg.textPrimary`를 사용한다.
  2. **상단 하늘 휘도 기반 Hero 텍스트 컬러 (`heroPrimary` / `heroSecondary`)**:
     - **어두운 상단 배경 (`skyTopLuminance <= 0.30`)**: `night`, `sunset`(`0xFF7C5CFC`, $L=0.172$, 대비 `4.73:1`), `thunderstorm`(`0xFF4B5568`, $L=0.089$, 대비 `7.55:1`), `rain` 낮(`0xFF7E8CA3`, $L=0.256$ + 상단 보호 스크림 `alpha 0.22` 적용 시 `>= 4.5:1`) → **`heroPrimary = Colors.white`**, **`heroSecondary = Color(0xFFE5E8EB)`** + `fg.heroShadows` 사용.
     - **밝은 상단 배경 (`skyTopLuminance > 0.30`)**: 낮 `clear`(`0xFF6BB6FF`, $L=0.427$), `partlyCloudy`(`0xFF7BA8E8`), `cloudy`(`0xFF9CB0C9`), `snow`(`0xFFA9C3E0`), `fog`(`0xFFB4C0CE`) 및 낮 `L4_DUST_HAZE` → **`heroPrimary = Color(0xFF191F28)`**, **`heroSecondary = Color(0xFF333D4B)`**, 그림자 생략 (대비 **`7.3:1 ~ 8.6:1`** 확보, 하늘 색감 무훼손).
     - `WeatherPageNew`의 `_buildTopBar`, `_buildHero`, `_circleIconButton`은 하드코딩 `Colors.white`를 제거하고 모두 `fg.heroPrimary` / `fg.heroSecondary`를 사용한다(`clear`/`partlyCloudy` 낮에 화이트 히어로를 유지할 경우 해당 2개 팔레트 상단을 `0xFF2B6CB0` 이하로 어둡게 내려야 하며, 본 기획은 현행 토스 하늘 팔레트 보존을 위해 휘도 기반 다크 차콜 전환을 채택한다).

---

## 4. 날씨 + 미세먼지 복합 상태 매트릭스

### 4.1 상태 우선순위 (Precedence Order)

1. **결측/초기 폴백 (`W_UNKNOWN_FALLBACK`)**: 필수 `SKY`/`PTY` 모두 불가능 시 중립 흐림 적용.
2. **뇌우 승격 (`W_THUNDERSTORM`, P1)**: `getUltraSrtFcst` `LGT > 0` && (`PTY != 0` || `SKY == 4`) 시 뇌우 팔레트 + Layer 5 번개 합성. (Layer 3 강수 파티클은 실제 `PTY`에 따르며 `PTY == 0`이면 비 없이 흐린 하늘에 번개만 표현)
3. **강수 현상 (`W_SNOW_HEAVY` > `W_SNOW` > `W_SLEET` > `W_SNOW_LIGHT` > `W_RAIN_HEAVY` > `W_RAIN` > `W_DRIZZLE`)**: 강수(`PTY != 0`)가 존재하면 하늘상태(`SKY`)를 배경/아이콘 주상태에서 마스킹한다. (`PTY == 4` 소나기는 강수량에 따라 `W_RAIN` 또는 `W_RAIN_HEAVY` 씬 사용, 텍스트는 `'소나기'`)
4. **실시간 관측 시정 (`W_FOG`, P2 조건부)**: 비강수(`PTY == 0`) && `visibilityProvenance == realtimeObserved` && `visibilityKm < 5.0`일 때만 활성.
5. **하늘 상태 (`W_OVERCAST` > `W_PARTLY_CLOUDY` > `W_CLEAR`)**: 비강수 기본 씬.
6. **병렬 모디파이어**:
   - **시간대 (`T_DAY` / `T_SUNRISE_SUNSET` / `T_NIGHT` + `T_MOON_PHASE`)**: Layer 1·2·4 색온도 및 전경 `SceneForeground` 결정.
   - **풍속 (`M_WIND_MOTION`)**: Layer 2·3 속도·기울기 연속 가중치.
   - **대기질 (`A_*` UI 표시 / `L4_DUST_HAZE_*` 배경)**: UI 배지/상세 카드는 날씨와 무관하게 항상 표시(P0), Layer 4 탁도는 충돌 방지 규칙에 따름(P1).

### 4.2 충돌 방지 규칙 (Conflict Resolution Rules)

| 규칙 ID | 충돌 상황 | 처리 규칙 (Resolution) | 근거 |
| :--- | :--- | :--- | :--- |
| **`CR-01`** | 강수(`PTY != 0`) + 맑음(`SKY=1`) 또는 구름많음(`SKY=3`) | 강수 씬이 하늘상태를 **완전 마스킹** (`celestialOpacity = 0.0`, 구름은 강수 암운 사용). 소나기(`PTY=4`) 종료 직후 빠른 복귀 | 빗줄기/눈이 내리는데 맑은 해·달이 노출되는 모순(`UI-03`) 차단 |
| **`CR-02`** | 강수(`PTY != 0`) + 미세먼지 나쁨/매우나쁨(`A_BAD`/`A_VERY_BAD`) | UI 대기질 배지·수치는 정상 표시(P0). 배경 **Layer 4 먼지 탁도는 완전 비활성(`0.0`)** | 강우/강설 세정 효과 및 파랑·회색 강수 팔레트가 탁한 황갈색으로 오염되는 현상 방지 |
| **`CR-03`** | 흐림(`W_OVERCAST`) / 강수 / 짙은 안개(`W_FOG < 1km`) + 낮·밤(`T_DAY`/`T_NIGHT`) | `_Celestial`(해/달 및 위상) `opacity = 0.0` 처리 | 두꺼운 구름/폭우 위에 해·달이 떠 있는 현행 버그(`UI-03`) 해결 |
| **`CR-04`** | 안개(`W_FOG`, P2 조건부) + 대기질 나쁨/매우나쁨(`A_BAD`/`A_VERY_BAD`) | 하단 안개 베일과 상단 탁도를 분리 혼합하되, 합산 불투명도 **`<= 0.45`** 제한 | 연무와 탁도 중첩으로 인한 화면 뿌연 과포화 및 대비 저하 방지 |
| **`CR-05`** | 추정/전일 시정(`heuristicEstimated` / D-1 ASOS) < 5km | **Layer 4 안개 완전 비활성** (`W_FOG` 진입 금지). 상세 카드에만 `"추정"` 라벨 또는 `"-"` 표시 | 전일 자료·습도 추정으로 현재 안개 배경을 오표시하는 문제(`BUG-02`, `BUG-03`) 원천 차단 |
| **`CR-06`** | 일출·일몰(`T_SUNRISE_SUNSET`) + 강한 강수/대설/뇌우(`W_RAIN_HEAVY`/`W_SNOW_HEAVY`/`W_THUNDERSTORM`) | 일몰 주황빛 채도를 40% 낮춘 저채도 보라-회색 팔레트 사용 (이슬비/약한 비/보통 눈 제외) | 극단적 기상 시 화사한 석양빛과의 정서적 괴리 완화 |
| **`CR-07`** | 강풍(`WSD >= 15 m/s`) + 빗줄기/눈송이 | 빗줄기 X축 기울기 `maxDx = 12dp`, 눈 흔들림 진폭 `maxDrift = 0.09`로 **상한 클램프** | 태풍급 강풍 시 파티클이 화면을 가로질러 어지럽게 보이는 현상 방지 |
| **`CR-08`** | 야간(`T_NIGHT`) / 뇌우 + `_DetailTile` / 글래스 카드 | 모든 글래스 하위 타일은 `SceneForeground.of(scene, band)`의 `isDark` 분기(야간 카드 `alpha 0.38`, 타일 `alpha 0.08`) 사용 | 야간 다크 카드 위 백색 타일 들뜸(`UI-02`) 제거 및 WCAG 대비 준수 |
| **`CR-09`** | 밝은 낮 하늘(`cloudy`/`snow`/`fog`/`clear`/`partlyCloudy` + `L4_DUST_HAZE`) + Hero 텍스트 | `skyTopLuminance > 0.30` 시 `fg.heroPrimary = 0xFF191F28` (차콜), `<= 0.30` 시 `Colors.white` (+ `rain` 낮 상단 스크림 `0.22`) | 낮 흐림(`1.85~2.26:1`) 및 황사 탁도 위 흰 글씨 대비 붕괴 원천 차단 (`>= 4.5:1` 보장) |

### 4.3 대표 복합 조합 매트릭스 요약 (전체 105종은 Excel `Composite_Matrix` 참조)

| 날씨 그룹 | 대기질: 좋음/보통 (`A_GOOD`/`A_MODERATE`) | 대기질: 나쁨/매우나쁨 (`A_BAD`/`A_VERY_BAD`) | 대기질: 미수신 (`A_UNAVAILABLE`) |
| :--- | :--- | :--- | :--- |
| **맑음 (`W_CLEAR`)** | L1 맑은 하늘+해/달(위상) · L2 구름 2 · L4 없음 | L1 맑음 · L4 상·중단 제한 탁도(`0.08~0.22`) · CR-09 Hero 대비 | L1·L2 맑음 · L4 없음 · 배지 `대기질 -` |
| **구름많음 (`W_PARTLY_CLOUDY`)** | L1 해/달 `0.85` · L2 구름 4~5 · L4 없음 | L1 해/달 `0.70` · L2 구름 · L4 탁도(`0.08~0.22`) · 배지 경고 | L1·L2 구름많음 · L4 없음 · 배지 `대기질 -` |
| **흐림 (`W_OVERCAST`)** | L1 해/달 `0.0` · L2 중첩 구름 7~8 · CR-09 차콜 Hero | L1 해/달 `0.0` · L2 구름 · L4 약한 탁도(`0.06~0.15`) · 차콜 Hero | L1·L2 흐림 · L4 없음 · 배지 `대기질 -` |
| **비·이슬비·소나기 (`W_DRIZZLE`/`W_RAIN`/`W_RAIN_HEAVY`)** | L1 해/달 `0.0` · L2 암운+`rain.svg` · L3 강도별 비 | **CR-02 적용**: L4 탁도 **비활성(`0.0`)** · UI 배지만 나쁨/매우나쁨 표시 | L1~L3 강수 정상 · 배지 `대기질 -` |
| **눈·진눈깨비 (`W_SNOW_*`, `W_SLEET`)** | L1 해/달 `0.0` · L2 암운+`snow.svg` · L3 눈/비+눈 | **CR-02 적용**: L4 탁도 **비활성(`0.0`)** · UI 배지만 나쁨/매우나쁨 표시 | L1~L3 눈 정상 · 배지 `대기질 -` |
| **뇌우 (`W_THUNDERSTORM`, P1)** | L1~L3 뇌우 팔레트+실제 PTY 강수 · L5 제한 번개 플래시 | **CR-02 적용**: L4 탁도 **비활성(`0.0`)** · L5 번개 + 배지 경고 | L1~L3·L5 정상 · 배지 `대기질 -` |
| **안개·박무 (`W_FOG`, P2 조건부)** | L1 해 `0.0/0.4` · L4 하단 연무 베일(`0.20~0.42`) | **CR-04 적용**: L4 연무+탁도 합산 `<=0.45` 제한 · 배지 경고 | L1·L4 연무 정상 · 배지 `대기질 -` |

---

## 5. 상태 전환 및 애니메이션 설계

### 5.1 전환 트리거 · 위치 격리 · 디바운스(Debounce)

- **트리거**:
  1. 사용자 위치 변경 / 즐겨찾기 지역 전환 (`WeatherPageNew.didUpdateWidget`)
  2. Pull-to-refresh 또는 앱 포그라운드 복귀(`AppLifecycleState.resumed` 시 마지막 갱신 후 15분 경과 시 자동 갱신)
  3. 시간대 경계 통과(**반열린 구간 `[start, end)` 기준 다음 경계 시각 `sr-45m`, `sr+45m`, `ss-45m`, `ss+45m`까지 단일 `Timer` 1회 예약** + `resumed` 시 `resolveTimeOfDay` 재평가 — 불필요한 1분 주기 폴링 타이머 제거)
- **위치 변경 격리 (현행 `_lastWeather` 결함 해소)**:
  - 현행 `WeatherPageNew`는 지역 구분 없이 단일 `_lastWeather`를 유지하여 서울→부산 전환 로딩 중 이전 지역 카드가 잔류하고, 부산 조회 실패 시에도 에러 UI 대신 서울 날씨가 그대로 노출되며 `forecast`도 뒤늦게 교체되는 문제가 있음.
  - 개선: `_lastWeatherByKey`를 위치 키(`'${lat.toStringAsFixed(3)}_${lon.toStringAsFixed(3)}'` 또는 `'current_location'`)로 격리해 **위치 전환 시 이전 지역 날씨·예보를 즉시 초기화(혼입/오표시 0건)**하고, 동일 위치 내 새로고침에서만 기존 유효 데이터를 유지한다.
- **디바운스 & 히스테리시스(Hysteresis)**:
  - 동일 위치 내 API 폴백 전환(실황 실패→예보 폴백)과 복구 사이 연속 깜빡임을 막기 위해 씬 상태 변경에 **`300ms` 디바운스**를 둔다(단, 최초 로딩 및 명시적 위치 전환은 `300ms` 디바운스를 우회해 즉시 전환).
  - **일출/일몰 경계**는 반열린 `[sr-45m, sr+45m)`, `[ss-45m, ss+45m)` 구간 진입·이탈 시 `500ms` 크로스페이드하며, **시정(안개 P2 조건부)**은 `1.0km` 진입 후 `1.2km` 이상 해제(`±0.2km` 히스테리시스)를 둔다.
  - **풍속(`WSD`)** 모션 반영은 상태 갱신 시 `windFactor`를 즉시 반영한다(10~60분 갱신 주기에 별도 600ms 보간 컨트롤러는 과설계이므로 제거).

### 5.2 크로스페이드 및 비리셋(Non-resetting) 파티클 풀 전환 전략

- **Layer 1·2 정적 배경 (`WeatherBackground`)**: 현행 `AnimatedSwitcher(duration: disableAnimations ? Duration.zero : 500ms, switchInCurve: Curves.easeOut)` 유지. `ValueKey`는 `'$scene-$band-$moonBucket'`로 제한해 잦은 리빌드 방지.
- **Layer 3 파티클 (`WeatherEffectOverlay`)**:
  - **현행 한계**: `didUpdateWidget`이 `oldWidget.scene != widget.scene`일 때 `_particles`를 재생성하고 `_controller..reset()..repeat()`를 호출하며, `duration` 변경 시 내부 위상(`0.0`)이 초기화되어 강수 강도 변화(`W_DRIZZLE`↔`W_RAIN`↔`W_RAIN_HEAVY` 등)마다 빗줄기·눈송이가 화면에서 순간 끊겼다가 상단에서 재출발하는 튐 현상이 발생함.
  - **개선**:
    1. **고정 틱 위상 적분 + 120-슬롯 풀**: `duration`이 바뀌는 `AnimationController.repeat()` 대신 **`Ticker` 기반 프레임 델타(`dt`) 누적 위상** (또는 고정 `1s` 반복 컨트롤러의 `dt` 적분)을 사용하고, `initState`에서 1회 생성한 `120`개 고정 풀에서 `activeCount`(35/80/120, 28/65/100)·속도·기울기(`windFactor`)만 갱신하여 **동일 강수 계열 내 강도/풍속 변경 시 기존 파티클 위치·위상을 100% 연속 유지**한다.
    2. **이종 계열 전환**: `clouds ↔ rain ↔ snow` 계열 전환 시에는 배경 `500ms` 크로스페이드와 맞춰 부드러운 오패시티 전환을 적용한다.
    3. **수명·접근성**: `WidgetsBindingObserver`(백그라운드 정지) + `TickerMode.valuesOf(context)`(비가시 정지) + `MediaQuery.disableAnimationsOf(context)`(정적 스냅샷 `progress = 0.35`, 번개 비활성) 필수 적용.

### 5.3 파티클 파라미터 설계표

| 상태 / 이펙트 | 활성 파티클 수 | 애니메이션 주기 | 크기 / 길이 (`dp`) | X 기울기 / 흔들림 | 투명도 (낮 / 밤) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 구름 (`W_CLEAR`) | 2 | `45,000ms` (풍속 보정) | 스케일 `0.5~0.9` | 수평 드리프트 | `0.14` / `0.08` |
| 구름 (`W_PARTLY_CLOUDY`) | 4 | `38,000ms` (풍속 보정) | 스케일 `0.6~1.2` | 수평 드리프트 | `0.26` / `0.14` |
| 구름 (`W_OVERCAST`) | 8 | `32,000ms` (풍속 보정) | 스케일 `0.8~1.5` | 수평 드리프트 | `0.36` / `0.24` |
| 이슬비/약한 비 (`W_DRIZZLE`) | 35 | `2,100ms` | 길이 `6~10`, 두께 `1.0` | `dx = -1.5 - windFactor*3.5` | `0.34` / `0.40` |
| 보통 비/소나기 (`W_RAIN`) | 80 | `1,450ms` | 길이 `12~18`, 두께 `1.4` | `dx = -2.5 - windFactor*7` | `0.50` / `0.55` |
| 강한 비/강한 소나기 (`W_RAIN_HEAVY`) | 120 | `1,100ms` | 길이 `16~24`, 두께 `1.7` | `dx = -3.0 - windFactor*9` (max 12) | `0.62` / `0.66` |
| 눈날림/약한 눈 (`W_SNOW_LIGHT`) | 28 | `11,000ms` | 반지름 `1.2~2.0` | 사인파 진폭 `0.02~0.04` | `0.72` / `0.78` |
| 보통 눈 (`W_SNOW`) | 65 | `9,000ms` | 반지름 `1.5~3.0` | 사인파 진폭 `0.03~0.06` | `0.85` / `0.90` |
| 많은 눈 (`W_SNOW_HEAVY`) | 100 | `7,200ms` | 반지름 `1.8~3.6` | 사인파 진폭 `0.04~0.09` | `0.92` / `0.95` |
| 진눈깨비 (`W_SLEET`) | 비 45 + 눈 35 (총 80) | 비 `1,500ms` / 눈 `6,500ms` | 비 `9~13` / 눈 `1.4~2.4` | 비 `dx=-3` / 눈 `0.04` | 비 `0.45` / 눈 `0.82` |

> 풍속 반영 공식(P1): `windFactor = ((windSpeed ?? 2.0) / 15.0).clamp(0.0, 1.0)`. 구름 속도 배율 `1.0 + windFactor * 1.4` (최대 2.4배).

---

## 6. 기존 디자인 유지 및 반응형 구성

### 6.1 현행 토스 글래스 UI 보존 범위

- **보존 요소**:
  - `GlassCard` (`sigma=18`, `radius=AppSizes.radiusL`/`radiusXL`, `1px` 헤어라인 보더)
  - `AppTextStyles` Pretendard 타이포 스케일 (`temperature` 84pt Bold, `weatherCondition` 18pt, `location` 18pt)
  - `WeatherPageNew` 정보 위계: 상단 위치 바(좌표/즐겨찾기/검색) → Hero(상태·현재기온·최고/최저·체감온도 + **대기질 요약 알약 배지** P0 추가) → `HourlyForecastCard` → `ForecastCard` → `WeatherSummaryCard` (`weather_details_card.dart` 내 3열: 강수확률/일출/일몰) → **대기질 상세 카드(`AirQualityCard`, P0)** → `WeatherDetailsCard`(2×3 타일: 습도, 풍속+풍향 16방위, 기압, 가시거리, 자외선, 체감온도) → `WeatherRadarCard`.
  - **출처 구분 표기(P0)**: `WeatherDetailsCard`의 `가시거리`·`자외선` 타일은 `visibilityProvenance` / `uvProvenance == heuristicEstimated`일 때 값 옆/하단에 `"추정"` 보조 라벨을 표기해 실시간 관측(`realtimeObserved` / `forecastDerived`)으로 오인되지 않도록 한다.
  - 기상특보 발효 시(`WthrWrnInfoService`, P1) Hero 하단에 토스 경고 알약 배너 1줄 노출.

### 6.2 현행 UI 결함 교정 포인트

- **`UI-01`**: `WeatherIcon`에 `'drizzle'`, `'sleet'`, `'rain_snow'`, `'snow_flurry'` 케이스 추가 및 `'rainy'`/`'rain'`/`'showers'` 색상을 `AppColors.snowy`에서 **`AppColors.rainy` (`#3182F6`)**로 교정.
- **`UI-02`**: `_DetailTile`에 `SceneForeground fg`를 전달하여 야간(`fg.isDark == true`) 시 다크 글래스 톤(`Colors.white.withValues(alpha: 0.08)`) 및 밝은 텍스트(`fg.textPrimary`/`fg.textSecondary`) 사용. `WeatherPageNew` Hero/상단바는 `CR-09` 휘도 기반 `fg.heroPrimary`/`fg.heroSecondary` 적용.
- **`UI-04`**: `WeatherPageNew._isSeoul` 하드코딩 바운딩 박스(`37.3~37.8, 126.7~127.2`) 제거 → 위치 서비스/역지오코더가 반환한 실제 행정구역명(예: `성남시 분당구`) 우선 표기.
- **`UI-05`**: `HourlyForecastCard` 헤더 간격 표기를 데이터 간격에 맞게 동적 분기(`1시간 간격` / `1~3시간 간격`)하고, `'지금'` 라벨은 현재 시각과 `±30분` 이내 첫 슬롯에만 부여.
- **`UI-06`**: `WeatherDetailsCard`에 `windDirection` 16방위(예: `북서 3.2 m/s`) 표시, 강수 시 `precipitation` 노출, `feelsLike` 게이지 범위를 `(-20°C ~ 45°C)` 정규화 `((feelsLike + 20) / 65).clamp(0.0, 1.0)`로 수정.

### 6.3 반응형 브레이크포인트 및 대비 전략

`AppSizes` 브레이크포인트(`mobileBreakpoint = 600.0`, `tabletBreakpoint = 1024.0`) 기준:

| 폼팩터 | 레이아웃 규칙 | 배경 / 실루엣 / 가독성 처리 |
| :--- | :--- | :--- |
| **모바일 세로 (`width < 600`)** | 현행 단일 컬럼 `CustomScrollView`, 좌우 패딩 `20dp`(`AppSizes.screenPaddingH`) | 풀블리드 배경 + 실루엣 하단 정렬(`BoxFit.cover`). Hero 텍스트는 `CR-09` 휘도 규칙 준수 |
| **모바일 가로 (`height < 500`, `width >= 600`)** | 2단 분할: 좌측 `42%` 고정 Hero + 대기질 요약 배지, 우측 `58%` 카드 스크롤 | 가로 화면에서 `temperature` 84pt를 `displayLarge`(40~56pt)로 축소. **`landscape_*.svg`(`390×844`)는 가로 화면에서 `BoxFit.cover` 적용 시 세로로 2배 이상 과확대되어 화면 전체를 덮으므로 `BoxFit.contain` + `Alignment.bottomRight` + 최대 높이 `48%` 클램프 적용** |
| **태블릿 / 데스크톱 (`width >= 600`, `height >= 500`)** | **P1 단순화**: `Center(child: ConstrainedBox(maxWidth: 720dp))` 중앙 단일 컬럼 유지(토스 앱 패턴). *(2열 대시보드 분할은 P2 보류)* | 천체(`_Celestial`) 크기 `76 → 92dp` 비례 확대, 구름·강수 파티클 상한 `120` 유지, 실루엣은 `maxWidth` 또는 `BoxFit.contain`으로 상단 침범 방지 |
| **대비 & 큰 글씨 (`textScaler >= 1.3`)** | `_DetailTile` 고정 높이 `height: 104`를 **`ConstrainedBox(minHeight: 104)`**로 전환, `WeatherSummaryCard` 3열 줄바꿈 허용 | WCAG AA 기준 일반 텍스트 `4.5:1`, 대형 온도 `3.0:1` 이상 유지 (`CR-09` 휘도 분기 전 조합 검증) |

---

## 7. API 연동 및 데이터 누락·장애 대응

### 7.1 다중 소스 폴백 체인 (Fallback Chain) · 부분 실패 · 캐싱 정책

1. **현재 기온·습도·강수·풍속·풍향·강수형태 (단일 장애점 SPOF 제거)**:
   - 현행 `RealWeatherService`는 `getVilageFcst` 실패 시 전체 파이프라인을 중단(`return null`)하므로 초단기 API가 정상이어도 에러 화면으로 빠진다. 이를 **비차단 부분 조립**으로 전환한다.
   - **1순위**: `getUltraSrtNcst` (매시 정시 `HH00`, `HH:10` 이후 조회; `HH:00~09`는 `(HH-1)00` 조회 — `BUG-04` 해결)
   - **2순위**: `getUltraSrtFcst` (매시 `HH30`, `HH:45` 이후 조회, 가장 가까운 미래 1시간 슬롯 — `GAP-01` 연동)
   - **3순위**: `getVilageFcst` (발표시각 `+10분` 이후 조회, **`numOfRows=1000` + `totalCount > pageNo * 1000` 시 `pageNo++` 순회 페이지네이션** — `BUG-05`, `BUG-06` 해결). `getVilageFcst` 단독 실패 시에도 `getUltraSrtNcst`+`getUltraSrtFcst`로 현재 날씨·6h 예보를 정상 렌더(주간 카드만 캐시/숨김).
   - **4순위**: 마지막 유효 In-Memory 캐시(P0) 또는 로컬 캐시(P1) — Stale 표기 `"마지막 업데이트 HH:mm · 오프라인"`
2. **현재 하늘상태 (`SKY`) 및 낙뢰 (`LGT`)**:
   - **1순위**: `getUltraSrtFcst` (매시 45분 갱신, `SKY` + P1 `LGT`)
   - **2순위**: `getVilageFcst` (`SKY`), `LGT` 미수신 시 뇌우 비활성(강수 씬 폴백)
3. **실시간 시정 (`VS`) 및 기압 (`PA/PS`)**:
   - **`AsosHourlyInfoService` (D-1) 실시간 병합 제거(`BUG-02` 제거)** 및 `KoreaSurfaceObservation.fromItem` `vs / 100` 무조건 변환(`BUG-03` 교정).
   - 실시간 시정 어댑터(P2) 미연동 시 `visibilityProvenance = heuristicEstimated`(`DerivedWeatherMetrics.visibilityKm`), `pressure = null` (`"-"` 표기)로 처리해 `W_FOG`를 절대 활성화하지 않음.
4. **강수 레이더 (`KoreaRadarService`)**:
   - `apihub` `nph-qpf_ana_img`는 전국 단일 이미지(`map=HR`, 좌표 무관)이므로 **전역 시간 기반 공유 캐시(`tm` 키, TTL 10분)**를 사용하고 `_baseTime`에 **생성 지연 `-5분` 보정** 적용(`GAP-06`). P1 프레임 수는 `ef=[0..60]` (7장) 또는 `ef=[0..120]` (13장)으로 제한. 부분 프레임 실패 시 유효 프레임만 반환.
5. **대기질 (`PM10`, `PM2.5` — 에어코리아 P0)**:
   - **측정소 매칭**: WGS84 위경도 → **WGS84→Bessel 데이텀 변환(Molodensky / 7-parameter) + 중부원점 TM 투영(`EPSG:2097`, 보정계수 미적용)** → `MsrstnInfoInqireSvc/getNearbyMsrstnList`로 최근접 1~3순위 측정소 조회. `0.02° × 0.02°` 격자 양자화 + **`7일 TTL` 로컬 `SharedPreferences` JSON 캐싱**.
   - **시도별 일괄 조회 & `sidoName` 매핑 (`getCtprvnRltmMesureDnsty`)**:
     - 파라미터: `ver=1.3` (또는 `1.5`), **`numOfRows=200`** (경기도 등 100개소 이상 시도 절단 방지).
     - `LocationService` VWorld `level1` 문자열을 에어코리아 17개 공식 `sidoName` 약칭으로 변환 필수:
       `서울특별시→서울`, `부산광역시→부산`, `대구광역시→대구`, `인천광역시→인천`, `광주광역시→광주`, `대전광역시→대전`, `울산광역시→울산`, `세종특별자치시→세종`, `경기도→경기`, `강원특별자치도/강원도→강원`, `충청북도→충북`, `충청남도→충남`, `전북특별자치도/전라북도→전북`, `전라남도→전남`, `경상북도→경북`, `경상남도→경남`, `제주특별자치도→제주`.
     - **VWorld 역지오코딩 실패 우회**: `level1` 부재 시 시도 일괄 조회 대신 `getNearbyMsrstnList` + `getMsrstnAcctoRltmMesureDnsty` 좌표 기반 측정소 직접 조회로 자동 우회한다.
   - **측정치 조회 & Rate Limit 대응 (개발 서비스별 500건/일 한도)**:
     - 측정소/시도별 **60분 TTL(또는 다음 매시 `HH:20` 만료) In-Memory + `SharedPreferences` 경량 JSON 캐싱**, 동시 중복 요청 In-flight single-flight 병합. (`getMsrstnAcctoRltmMesureDnsty` 호출 시 `dataTerm=DAILY`, `ver=1.3` 이상 필수).
     - HTTP `429` 또는 `resultCode == 22`(일일 트래픽 초과) 수신 시 즉시 재시도 금지 + **15~30분 백오프 쿨다운** 가동 + 최대 3시간 이내 stale 캐시 허용(초과 시 `A_UNAVAILABLE`).
   - **항목별 부분 결측 & 장애/점검 폴백**:
     - `pm10Value`/`pm25Value`가 `"-"`, `""`, `"null"`, `< 0`이거나 `pm10Flag`/`pm25Flag`에 점검 사유(`점검및교정`, `통신장애`, `자료이상`, `자료없음`)가 있을 때, **항목별(`PM10`, `PM2.5`)로 독립 검증하여 유효 항목은 1순위 유지, 결측 항목만 2·3순위 인접 측정소에서 보완**. `grade1h` 부재 시 농도 기준표로 등급 산출, 둘 다 유효 시 더 나쁜 등급 채택.

#### 소스별 Timeout · Cache TTL · Rate Limit · Stale 표기 정책 통합표

| 외부 소스 | Timeout | Cache TTL (키) | Rate Limit / 429·22 | 부분 실패 시 Graceful Degradation | Stale 상한 및 UI 표기 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **VWorld (`LocationService`)** | `10s` | `24h` (`0.01°` 격자) | 일 40,000건 (여유) | 좌표 문자열(`"${lat}, ${lon}"`) 폴백 + 에어코리아 좌표 측정소 우회 | `7일` (실패 시 좌표 표기) |
| **KMA `getUltraSrtNcst`** | `10s` | `10분` (`nx_ny`) | 공용 한도 초과 시 15분 쿨다운 | `getUltraSrtFcst` → `getVilageFcst` 순 폴백 | `3시간` (`"마지막 업데이트 HH:mm · 지연"`) |
| **KMA `getUltraSrtFcst`** | `10s` | `30분` (`nx_ny`) | 상동 | `getVilageFcst` `SKY`/`RN1` 폴백, `LGT` 비활성 | `3시간` (상동) |
| **KMA `getVilageFcst`** | `15s` | `60분` (발표 주기 최대 `3h`, 다음 발표+10분 무효화) | 상동 | `UltraSrtNcst/Fcst`만으로 현재/6h 렌더(주간 카드 숨김) | `6시간` (초과 시 `W_UNKNOWN_FALLBACK` + 재시도) |
| **KMA 레이더 (`KoreaRadarService`)** | `10s` | `10분` (전역 `tm` 키) | 일 20,000건 / 5GB | 수신 성공 프레임만 유지(전체 실패 시 카드 오류 안내) | `30분` |
| **AirKorea 측정소 (`MsrstnInfo`)** | `10s` | `7일` (`0.02°` 격자 `SharedPreferences`) | `429`/`22` 시 15~30분 백오프 | 캐시 히트 시 호출 0건, 완전 실패 시 `A_UNAVAILABLE` | `30일` (측정소 좌표는 변동 극소) |
| **AirKorea 실황 (`ArpltnInfor`)** | `10s` | `60분` / 매시 `HH:20` (`sido`/측정소) | **500건/일**: `429`/`22` 15~30분 백오프 + Single-flight | `PM10`/`PM2.5` 항목별 2·3순위 측정소 보완 | `3시간` (초과 시 `A_UNAVAILABLE` `'-'`) |
| **선택 P1 (`WthrWrn` / `getUVIdxV5`)** | `8s` | 특보 `15분` / UV `60분` | 실패·429 시 즉시 비활성 | 특보 `NO_DATA(03)`·실패 시 배너 숨김 / UV `DerivedWeatherMetrics` | UV `3시간` (폴백 시 `'추정'` 라벨) |

### 7.2 결측치(`±900`), 해상 마스킹, 문자열 정규화 및 체감온도 공식

- **결측치 필터링 (`BUG-08`)**: 모든 수치 파서(`_parseDouble`, `_parseInt` — 현재/시간별/일별 빌더 모두 포함)에 공통 가드 적용: `if (value == null || value >= 900 || value <= -900) return null;`. (P2 APiHub `kma_sfctm2.php` 확장 시 `-9`/`-99` 가드 추가). 해상 격자(`-999°`, `-998%`) 노출 원천 차단.
- **강수·적설 문자열 정규화 (`BUG-07`, `BUG-11`)**:
  - `'강수없음'` / `'적설없음'` → 표기용 `null`, 수치 판정용 `0.0`
  - `'1mm 미만'` / `'1.0mm 미만'` → 대표 수치 **`0.5`** (`W_DRIZZLE` 구분용, 표기는 `'1mm 미만'`)
  - `'1.0~29.9mm'` → 대표 수치 **`5.0`** (**`< 15.0` 보장 — 중간값 `15.45` 사용 시 `W_RAIN_HEAVY`로 오판되는 모순 차단!**), 표기 `'1.0~29.9mm'`
  - `'30.0~50.0mm'` → 대표 수치 **`30.0`**, `'50.0mm 이상'` → 대표 수치 **`50.0`**
  - 연장구간(`+4/+5일`) 정성코드:
    - `PCP`: `0`→없음, `1`→`'3mm 미만'`(수치 `1.5`), `2`→`'3~15mm'`(수치 `8.0`), `3`→`'15mm 이상'`(수치 `15.0`)
    - `SNO`: `0`→없음, `1`→`'1cm 미만'`(수치 `0.5`), `2`→`'1cm 이상'`(수치 `5.0`)
    - `WSD`: `1`→`'약함(<4m/s)'`, `2`→`'약간 강함(4~9m/s)'`, `3`→`'강함(>=9m/s)'` (`BUG-11` 정성코드 오인 방지)
- **기상청 신(新)체감온도 산출식 (`BUG-12`, `getSenTaIdxV4` 2026.05.11 종료 반영)**:
  - `KoreaWeatherData.mergeObservation` 이후 **항상 재계산**하며 계절(`month`) 분기 적용:
  - **하절기 (`5~9월`, `RH != null`)**:
    1. Stull(2011) 습구온도 $T_w$:
       `Tw = Ta * atan(0.151977 * sqrt(RH + 8.313659)) + atan(Ta + RH) - atan(RH - 1.676331) + 0.00391838 * pow(RH, 1.5) * atan(0.023101 * RH) - 4.686035`
    2. 체감온도: `-0.2442 + 0.55399 * Tw + 0.45535 * Ta - 0.0022 * Tw^2 + 0.00278 * Tw * Ta + 3.0`
  - **동절기 (`10~4월`, `Ta <= 10.0°C` && `WSD >= 1.3 m/s`)**:
    `V_kmh = WSD * 3.6`, `13.12 + 0.6215 * Ta - 11.37 * pow(V_kmh, 0.16) + 0.3965 * pow(V_kmh, 0.16) * Ta`
  - **그 외 구간 또는 `RH`/`WSD` 결측 시**: `Ta` 그대로 반환.

---

## 8. 성능 최적화 전략

### 8.1 렌더링 · GPU · 메모리 예산

| 항목 | 최적화 전략 | 목표 기준 |
| :--- | :--- | :--- |
| **파티클 상한 및 할당 제로** | `WeatherEffectOverlay` 파티클 상한 **`120`개**. `initState` 고정 풀 생성만 허용하며, `paint()` 내 객체/`Paint`/`MaskFilter` 할당 전면 금지(Paint 상태 필드 재사용) | 프레임당 힙 할당 `0`건, Raster 스레드 `< 4ms/frame` |
| **구름 `MaskFilter.blur` 제거** | 현행 `_paintClouds`(8구름 × 3블롭 = 프레임당 `MaskFilter.blur` 24패스) 제거 → **초기화 시 1회 `PictureRecorder`→`ui.Image` 스프라이트 베이크 또는 `RadialGradient` 소프트 블롭**으로 교체(프레임당 블러 패스 `0`회) | 중저가 Android GPU 필레이트 스파이크 0건, 60fps 유지 |
| **레이어 리페인트 격리** | 배경 스택(`WeatherBackground` + `WeatherEffectOverlay`) 전체를 **단일 `RepaintBoundary`**로 감싸 전경 `CustomScrollView` 스크롤과 배경 틱을 상호 격리 | 60fps(16.6ms) / 120Hz ProMotion 안정 유지 |
| **블러(`BackdropFilter`) 최적화** | `GlassCard`의 `ImageFilter.blur(sigma: 18)` 유지. **사용자 절전 토글 또는 `MediaQuery.disableAnimations` 활성 시** `sigma = 0` + 반투명 불투명도 상향(`alpha +0.22`) 폴백 지원 *(자동 하드웨어 GPU 프로파일링은 P2 제외)* | 저사양 기기 옵션 적용 시 스크롤 드랍률 `< 1%` |

### 8.2 생명주기 · 접근성(감소 모션) · 배터리 보호

- **백그라운드 / 비가시 일시정지**: `WidgetsBindingObserver`를 `WeatherEffectOverlay`에 추가하여 `AppLifecycleState.inactive / paused / hidden / detached` 전환 시 틱 정지(`stop()`), `resumed` 시 재개한다(`TickerMode.valuesOf(context)`로 비가시 라우트 틱 차단).
- **모션 줄이기(`MediaQuery.disableAnimations`)**: OS 접근성 감소 모션 활성화 시:
  - 파티클 `Ticker`/`AnimationController`를 정지하고 정적 스냅샷(`progress = 0.35`) 1회만 렌더.
  - Layer 5 뇌우 번개 플래시 완전 비활성(정적 뇌우 배경 팔레트 + 아이콘으로만 표시).
  - `AnimatedSwitcher` 전환 시간 `0ms`.
- **시맨틱 격리**: 배경 스택에 `ExcludeSemantics`를 적용해 TalkBack/VoiceOver 탐색 시 장식 레이어 포커스를 차단한다.

---

## 9. QA 시나리오 요약

전체 50개 상세 QA 테스트 케이스는 [docs/weather-states-and-qa.xlsx](file:///Users/swpark/Projects/sw.park/weather_app/docs/weather-states-and-qa.xlsx)의 `Test_Cases_QA` 시트에 정의되어 있으며, 핵심 검증 영역은 다음 6개 축으로 구성된다:

1. **API/파싱 버그 회귀 (10건, P0)**: `BUG-01~13` 전수 검증 (`clear->sunny`, `base_time` 정시/10분 버퍼, `totalCount > 1000` `pageNo` 페이지네이션, `'1.0~29.9mm' -> 5.0` 오판 방지/`'1mm 미만'`/연장코드 파싱, `±900` 결측치, `PTY=4/5/6/7` & `snow_flurry` 리네임, `PTY=1/RN1=0.0`·`PTY=4` 폭우 경계, 신(新)체감온도 Stull $T_w$ + 월별 분기, `dewPoint` 데드코드 정리).
2. **에어코리아 & 캐시/폴백 (6건, P0)**: WGS84→Bessel 데이텀+`EPSG:2097` TM 변환, `VWorld level1 → 17개 sidoName` 약칭 매핑 + `numOfRows=200`, 환경부 1~4등급(`A_GOOD`/`A_MODERATE`/`A_BAD`/`A_VERY_BAD`/`A_UNAVAILABLE`) 전수 전환, `PM10`/`PM2.5` 항목별 부분 결측 2순위 보완, `SharedPreferences` 60분/7일 TTL & `429`/`resultCode=22` 백오프.
3. **5레이어 복합 상태 & 충돌 방지 (13건, P0/P1/P2)**: `CR-01~09` 전부 (`CR-04` 안개+탁도 `<=0.45`, `CR-06` 일몰 강수 채도 40% 감쇠, `CR-05` 전일 ASOS·추정 시정 안개 차단 및 `vs=50 → 0.5km` 변환 포함), `L4_DUST_HAZE_BAD`/`VERY_BAD`, 강수 시 탁도 `0.0`, 흐림 시 해/달 가림, 뇌우 쿨다운 및 마른 하늘 오작동 차단, 로컬 월령 달 위상 5단계.
4. **기존 디자인 유지 & 가독성·반응형 (7건, P0)**: `UI-01~06` 전부, `CR-09` 상단 하늘 휘도(`> 0.30` 차콜 vs `<= 0.30` 화이트) Hero 대비 4.5:1 검증, 야간 `_DetailTile` 다크 토큰 통일, 모바일 가로 `landscape_*.svg` `BoxFit.contain` 하단 비율 클램프, 큰 글씨(`textScaler 1.5`) 오버플로우 0건.
5. **전환·성능·접근성 (9건, P0/P1)**: 위치 전환 격리(`_lastWeather` 미혼입) 및 디바운스 우회, `resolveTimeOfDay` 반열린 경계 및 단일 경계 `Timer`, 비리셋 `Ticker` 120-슬롯 파티클 풀, 구름 `MaskFilter.blur` 0회 베이크 & 프레임당 힙 할당 0건, 단일 `RepaintBoundary`, `AppLifecycleState.paused` 정지, `disableAnimations` 정적 모드, 절전 `sigma=0` 폴백, TalkBack/VoiceOver 시맨틱.
6. **폴백 체인 & 다중 장애·특보·레이더 (5건, P0/P1)**: `getUltraSrtNcst → getUltraSrtFcst → getVilageFcst → 캐시` 순차 폴백, `getVilageFcst` 단독 실패/VWorld 타임아웃 시 비차단 부분 조립 및 좌표 기반 에어코리아 우회, Stale 배너 표기, `WthrWrnInfoService` `NO_DATA(03)` 처리, `KoreaRadarService` 지연 `-5분` 보정 + 전역 시간 공유 캐시(`ef=0~60/120`).

---

## 10. 구현 우선순위 및 단계별 개발 계획

> Clean Architecture Lite 경계 준수: Concrete API/변환 어댑터는 `features/weather/data/`에 격리하고, `lib/app` 조합 루트에서만 바인딩한다. Domain과 Presentation은 SDK/Raw JSON/외부 API 모델을 직접 참조하지 않는다.

### Phase 1 — P0 데이터 정합성 · 치명적 버그 수정 · 에어코리아 기본 연동
- **대상 범위**: `BUG-01` ~ `BUG-13`, `GAP-01` (`getUltraSrtFcst` `SKY`/`RN1`), `GAP-02` (에어코리아 P0 등급·수치), `UI-01`, `UI-02`, `UI-04`, `UI-05`, `UI-06`, `CR-09` 휘도 대비 교정, `getVilageFcst` 단일 장애점 제거 & 위치 전환 격리
- **주요 수정 포인트**:
  1. `lib/features/weather/data/services/korea_weather_service.dart`: `_conditionFor` `'clear'->'sunny'`, `getCurrentObservationBaseTime` 정시+10분, `getCurrentBaseTime` +10분 버퍼, `getWeatherForecast` `pageNo` 순회 페이지네이션, `_normalizePrecipitationAmount`·`_parseRainfall` 오탈자 및 `'1.0~29.9mm' -> 5.0` 교정, `±900` 결측치 가드 전수 적용, `PTY=4/6/7` (`'heavy_snow' -> 'snow_flurry'`) & `SNO` & 연장 `WSD` 파싱, `AsosHourlyInfoService` 실시간 파이프라인 제거 및 `KoreaSurfaceObservation.fromItem` `vs / 100` 교정, 미사용 `dewPoint` 데드코드 정리(`BUG-13`).
  2. `lib/features/weather/data/models/korea_weather_data.dart` & `real_weather_service.dart`: Stull $T_w$ 기반 신(新)체감온도(5~9월/10~4월) `mergeObservation` 후 재계산, `getUltraSrtFcst` 병합(`SKY`, `RN1`, `LGT`), `getVilageFcst` 실패 시 초단기 기반 부분 조립(SPOF 제거), `ObservationProvenance` 메타(`visibilityProvenance`, `uvProvenance`, `pressureProvenance`) 추가, 소스별 Timeout/TTL/Stale 캐시 적용.
  3. 신규 Domain/Data 어댑터 (에어코리아): `AirQuality` 엔티티, WGS84→Bessel + `EPSG:2097` 변환 유틸, `VWorld level1 → 17개 시도` 매핑 및 VWorld 실패 시 좌표 측정소 우회, `MsrstnInfoInqireSvc` + `ArpltnInforInqireSvc` (`ver=1.3~1.5`, `numOfRows=200`) 어댑터, In-Memory + `SharedPreferences` 60분/7일 TTL 캐싱, 항목별 2·3순위 측정소 폴백, HTTP `429`/`resultCode 22` 15~30분 백오프.
  4. `lib/features/weather/presentation/`: `WeatherIcon` (`drizzle`/`sleet`/`snow_flurry`, `AppColors.rainy`), `SceneForeground.of(scene, band)` 휘도 분기 + `_DetailTile` 야간 다크 톤 적용, `WeatherDetailsCard` 풍향 16방위·추정 라벨·체감온도 게이지 수정, `WeatherPageNew` `_isSeoul` 제거·위치 키별 `_lastWeatherByKey` 격리·`AirQuality` 배지/카드 추가, `HourlyForecastCard` 3시간 간격 대응.

### Phase 2 — P0 배경 씬 완성 & P1 고도화 (5레이어 + 뇌우 + 탁도 + 로컬 달 위상)
- **대상 범위**: 5레이어 배경 스택(`WeatherSceneStack`), `CR-01~09` 충돌 방지, 반열린 `resolveTimeOfDay` 경계, 강수량별 비리셋 `Ticker` 120-슬롯 파티클 풀(P1), 풍속 모션(P1), `getUltraSrtFcst.LGT` 뇌우 번개(P1), 로컬 월령 달 위상(P1), `L4_DUST_HAZE_*`(P1)
- **주요 수정 포인트**:
  1. `lib/features/weather/presentation/background/`: 13종 핵심 `WeatherScene` 확장, 반열린 구간 `[start, end)` `resolveTimeOfDay` 및 단일 경계 `Timer`, `ScenePalette` 뇌우 팔레트, `WeatherBackground` 천체 가시성(`celestialOpacity`) 및 로컬 월령 5단계 달 위상 렌더러.
  2. `WeatherEffectOverlay`: 5레이어 합성 구조 리팩터링, 고정 `Ticker` 위상 적분 + 120-슬롯 풀(강도/풍속 변화 시 리셋 0건), 구름 `MaskFilter.blur` 제거(`PictureRecorder` 스프라이트/그래디언트 베이크), 풍속 연동 드리프트/기울기, Layer 4 에어코리아 탁도 오버레이.

### Phase 3 — 반응형 · 성능 · 특보/지수/레이더 보완 & 전체 검증
- **대상 범위**: 모바일 가로 `landscape_*.svg` `BoxFit.contain` 클램프 & 태블릿 `720dp` 중앙 정렬, 배경 전체 단일 `RepaintBoundary` & `ExcludeSemantics`, `AppLifecycleState`/`TickerMode` 정지 및 `MediaQuery.disableAnimations`, 절전 `sigma=0` 토글, `WthrWrnInfoService` 특보 배너, `LivingWthrIdxServiceV5/getUVIdxV5`, `KoreaRadarService` `-5분` 지연 보정 및 전역 시간 공유 캐시(`GAP-06`), `KOREA_WEATHER_API_SETUP.md` 최신화
- **완료 검증**:
  - 단위 테스트(파서·결측치·신(新)체감온도 Stull 식·`EPSG:2097` Bessel 변환·17개 시도 매핑·25종 상태 판정·반열린 경계·충돌 규칙 `CR-01~09`·다중 API 부분 실패/백오프)
  - 골든/위젯 테스트(낮 흐림/눈/황사 차콜 Hero 대비, 밤 `_DetailTile` 다크 톤, 위치 전환 격리, 모바일 가로 SVG 비율, 큰 글씨 `textScaler 1.5`)
  - `flutter analyze` 에러 0개 및 `flutter test` 전체 통과

---

## 11. 1~10회차 전체 반복 검토 및 수정 이력 (Review & Revision Log)

### Round 1 — 공식 API 명세 및 관측/예보 정합성 검토
- **발견 오류 1 (`'1.0~29.9mm'` 수치 대표값 모순)**: Sec 7.2가 `'1.0~29.9mm'`에 "구간 중간 대표값(`15.45`)"을 허용하면 Sec 2.1 `W_RAIN_HEAVY`(`RN1 >= 15.0`)에 걸려 보통 비 전체가 폭우로 오판되는 모순 발견 → **`'1.0~29.9mm' -> 5.0`**(`< 15.0` 보장)으로 확정 수정.
- **발견 오류 2 (`numOfRows >= 1200` vs 페이지네이션)**: 공공데이터포털 `getVilageFcst`는 `+5일` 개편 후 `17~23시` 발표가 `1,040~1,090건`이며 단일 요청 `numOfRows` 상한 제한 위험이 있음 → **`numOfRows=1000` + `totalCount` 기반 `pageNo` 순회**로 수정.
- **발견 오류 3 (`BUG-09` 현행 `PTY=7` 오명명 & 신(新)체감온도 공식 누락)**: 현행 `korea_weather_service.dart`가 `PTY='7'`(눈날림)을 `'heavy_snow'`로 잘못 매핑하는 점과, Sec 7.2에 Stull(2011) 습구온도 $T_w$ 수식 전문 및 `5~9월` vs `10~4월` 계절 분기(`V >= 1.3 m/s`, 현행 `1.34` 오차)가 빠진 점 보완.
- **발견 오류 4 (`AsosHourlyInfoService` 등급·추정치 출처 범위)**: Excel `API-06`이 전일(D-1) ASOS를 `P1`으로 분류한 오류를 **P2/실시간 제거**로 교정하고, `ObservationProvenance`를 `visibility`뿐 아니라 **`uvProvenance`·`pressureProvenance`**까지 확장해 `DerivedWeatherMetrics.uvIndex` 추정치 오인 차단.

### Round 2 — 에어코리아 연계 및 데이터 누락/트래픽 대응 검토
- **발견 오류 1 (`sidoName` 매핑 누락 & `numOfRows` 절단)**: VWorld 역지오코딩 `level1`(`"경기도"`, `"전북특별자치도"`)을 그대로 `getCtprvnRltmMesureDnsty`에 넘기면 `NO_DATA`가 발생하고, 기본 `numOfRows=100`으로는 경기도(100개소 초과)가 잘리는 문제 발견 → **17개 시도 약칭 매핑 테이블 + `numOfRows=200` + `ver=1.3~1.5` 필수** 명시.
- **발견 오류 2 (Bessel 데이텀 변환 누락)**: `EPSG:2097` 투영만 수행하고 WGS84→Bessel 데이텀 변환(Molodensky / 7-param)을 누락하면 300~400m 오차로 `TC-010 (< 100m)`을 통과할 수 없음 → **데이텀 변환 + `0.02°` 격자 양자화 + 7일 TTL**로 모순("7일 영구 캐시") 정리.
- **발견 오류 3 (부분 결측 & 한도 초과 백오프)**: `PM10`은 정상이고 `PM2.5`만 `"-"` / `pm25Flag='점검및교정'`인 경우 전체 측정소를 버리면 유효 데이터까지 손실됨 → **항목별 독립 검증 + 결측 항목만 2·3순위 보완**, `resultCode=22` 시 15~30분 백오프 쿨다운 추가.

### Round 3 — 5레이어 조합·상태 우선순위·충돌 방지 규칙 검증
- **발견 오류 1 (상태 세분화 과다 및 `getVilageFcst` 불능 구분)**: `getVilageFcst` `PCP`가 `'1.0~29.9mm'`만 제공해 `W_RAIN_LIGHT`(1~3mm)와 `W_RAIN_MODERATE`(3~15mm)를 구분할 수 없고, `W_SHOWER`와 `W_RAIN_HEAVY`·`W_MIST`와 `W_FOG`가 시각적으로 중복되며 `W_WINDY_MOTION`이 기상 상태 표에 섞여 있음 → **28종 → 25종(`W_*` 13종 + `T_*` 4종 + `M_WIND_MOTION` 1종 + `A_*/L4_*` 7종)**으로 통폐합.
- **발견 오류 2 (`PTY=4` 폭우 누락 & `RN1=0.0`/`SNO='적설없음'` 경계 빈틈)**: `W_RAIN_HEAVY`가 `PTY==1`만 허용해 집중소나기(`PTY=4`, `>=30mm`)를 못 잡고, `PTY=1 & RN1=0.0` 및 `PTY=3 & SNO='적설없음'`이 경계에서 빠지는 모순 수정 (`PTY in {1,4}`, `0.0 <= RN1 < 3.0`, `'적설없음' -> W_SNOW_LIGHT`).
- **발견 오류 3 (`W_THUNDERSTORM` 마른 하늘 오작동 & `CR-02`/`CR-06` 모호성)**: `LGT > 0`이 `PTY==0 && SKY==1`일 때 비가 오는 씬으로 오인되지 않도록 `PTY != 0 || SKY == 4` 가드 추가. `CR-02`의 모호한 `"또는 20% 약화"` 문구 제거(`비활성 0.0` 통일), `CR-06`을 강한 강수/뇌우로 범위 명확화, Excel과 기획서 간 파티클 수치 불일치(`W_SHOWER` 110~120 vs 120) 해소.

### Round 4 — 기존 디자인 유지·전경 가독성·반응형 정합성 검토
- **발견 오류 1 (WCAG 대비 수학적 오류 교정)**: Sec 3.6이 낮 흐림(`0xFF9CB0C9`, `2.26:1`), 눈(`0xFFA9C3E0`, `1.85:1`), 안개(`0xFFB4C0CE`, `1.89:1`) 위에서 `"alpha <= 0.16 스크림 + 흰색 텍스트 4.5:1 보장"`이라고 잘못 기술한 점(실제로는 `alpha >= 0.48` 필요)을 적발 → **`CR-09` 상단 하늘 휘도 기반 `SceneForeground.of(scene, band)` (`skyTopLuminance > 0.30` 시 다크 차콜 `0xFF191F28` 전환 → `7.3~8.6:1` 확보)**로 교정.
- **발견 오류 2 (`landscape_*.svg` 가로 화면 왜곡)**: `390×844` SVG에 `BoxFit.cover`를 쓰면 모바일 가로(`800×360`)에서 실루엣이 2배 이상 커져 화면 전체를 덮는 문제 발견 → **`BoxFit.contain` + `Alignment.bottomRight` + 높이 `48%` 클램프** 규칙 추가.
- **발견 오류 3 (파일 위치 & 추정 라벨)**: `WeatherSummaryCard`가 `weather_details_card.dart` 내 정의됨을 명시하고, `WeatherDetailsCard`에 추정치 `"추정"` 보조 표기 규칙 추가.

### Round 5 — P0/P1/P2 재분류 및 불필요한 복잡성 제거
- **정리 1 (저효용·고비용 외부 API P2 격하)**: KASI `LunPhInfoService` API(로컬 10줄 월령식으로 대체), `apihub` `kma_sfctm2.php`/`lgt_pnt.php` 및 심의승인 `SfcInfoService`/`LgtInfoService` + `getAirDiffusionIdxV5` + `AsosHourlyInfoService`를 P2로 격하하고, `W_FOG`는 실시간 시정 어댑터 연결 시에만 동작하는 P2 조건부 상태로 재분류.
- **정리 2 (레이더 오설계 교정)**: `KoreaRadarService`가 전국 단일 이미지임에도 "지역별 캐시 키 분리"로 잘못 설계된 부분을 **전역 시간 공유 캐시(10분 TTL)**로 바로잡고, 6시간(37장) 프리로드는 P2 제외(P1은 1~2시간 `ef=0~60/120` 제한).
- **정리 3 (과잉 런타임/레이아웃 단순화)**: `1분 주기 시간대 타이머` → 단일 경계 `Timer` 1회 예약, `600ms WSD 보간 컨트롤러` 제거, `저사양 GPU 자동 감지` → 명시적 절전 토글/접근성 폴백, P1 `태블릿 2열 대시보드 분할` → `maxWidth: 720dp` 중앙 단일 컬럼, P0 `Isar 오프라인 날씨 캐시` → In-Memory + 에어코리아 `SharedPreferences` 경량 캐시로 축소.

### Round 6 — 상태 전환 · 위치 격리 · 애니메이션 연속성 검토
- **발견 오류 1 (위치 전환 시 `_lastWeather` 잔류 및 혼합)**: 현행 `WeatherPageNew`가 단일 `_lastWeather`를 지역 구분 없이 유지해 서울→부산 전환 로딩·실패 시 서울 날씨/주간 예보가 섞이는 결함 확인 → **위치 키(`_lastWeatherByKey`) 격리 및 위치 전환 시 `300ms` 디바운스 우회 즉시 초기화**로 교정.
- **발견 오류 2 (`resolveTimeOfDay` 경계 빈틈 및 겹침)**: 현행 `weather_scene.dart`의 엄격 부등호(`<`/`>`) 및 Sec 2.2 닫힌 구간(`<=`) 모순 해결 → **반열린 구간 `[start, end)`**(`sunrise±45m`, `sunset±45m`)으로 통일.
- **발견 오류 3 (`WeatherEffectOverlay` `didUpdateWidget` 리셋 튐)**: `duration` 변경·`reset()` 호출로 강수 강도 변화마다 파티클이 상단에서 재출발하는 한계 확인 → **고정 `Ticker` 델타(`dt`) 적분 + 120-슬롯 풀**, `WidgetsBindingObserver`/`TickerMode`/`MediaQuery.disableAnimations` 대응 명시.

### Round 7 — 다중 API 장애 · 부분 실패 · Rate Limit · 캐싱 검증
- **발견 오류 1 (`RealWeatherService` `getVilageFcst` 단일 장애점)**: 현행 코드가 `getVilageFcst` 실패 시 `getUltraSrtNcst`·`Fcst`가 살아있어도 전체 `null` 반환 → **비차단 부분 조립(초단기만으로 현재/6h 렌더)**으로 전환.
- **발견 오류 2 (`VWorld` 실패 시 에어코리아 연계 단절 & TTL/429 표 누락)**: VWorld 역지오코딩 실패 시 `sidoName` 부재로 시도 일괄 조회가 불가하므로 **`getNearbyMsrstnList` 좌표 직접 조회 자동 우회** 추가, **8개 소스별 Timeout·Cache TTL·429/`resultCode=22` 15~30분 백오프·Stale 상한·UI 표기 정책 통합표** 신설.

### Round 8 — 성능 최적화 및 모바일 리소스 예산 검토
- **발견 오류 1 (`_paintClouds` `MaskFilter.blur` 과다 패스)**: 현행 코드가 구름 8개 × 3블롭 = **프레임당 24회의 오프스크린 `MaskFilter.blur` 패스**를 실행하여 중저가 Android GPU에서 `GlassCard` `BackdropFilter`와 함께 프레임 드랍 위험 → **초기화 시 `PictureRecorder`→`ui.Image` 스프라이트 1회 베이크 또는 `RadialGradient` 소프트 블롭(프레임당 블러 패스 0회)**으로 교체.
- **개선 2**: 배경 스택 전체(`WeatherBackground` + `WeatherEffectOverlay`) 단일 `RepaintBoundary` 통합 및 `ExcludeSemantics` 명시, `paint()` 내 힙 할당 0건 확인.

### Round 9 — 기획서 ↔ Excel 1:1 상호 검증 및 QA 완결성 검토
- **발견 오류 1 (Excel 구 명칭 잔존 및 수치 불일치)**: `TC-008`의 `W_SNOW_MODERATE`, `TC-015`의 `W_RAIN_MODERATE`(Round 3 통폐합 이전 명칭), `Composite_Matrix` R3 헤더 `CR-01~08`(실제 9종), 강수 파티클 범위 `28~120`(실제 `35~120`), 흐림 구름 `7~9개`(실제 `7~8개`), 일몰 매우나쁨 탁도 `0.19`(실제 `0.18`), `W_OVERCAST` 탁도 감쇠 수치 누락을 전수 교정.
- **보완 2 (QA 커버리지 100% 완성)**: 미연결 상태(`A_GOOD`, `A_MODERATE`, `A_BAD`, `A_UNAVAILABLE`, `L4_DUST_HAZE_BAD`), 미연결 규칙(`CR-04`, `CR-06`), Round 6~8 시나리오(`TC-046~050`)를 추가해 **총 50건 QA로 25종 상태·9종 충돌 규칙·`BUG-01~13`·`GAP-01~07`·`UI-01~06` 100% 커버리지 달성**.

### Round 10 — 최종 무결성 · 가독성 · 정리 총점검
- **정리 1**: 임시 감사 파일(`docs/_audit_baseline.md`) 제거에 맞춰 본문 내 깨진 파일 링크 제거, Sec 1~10 간 논리적 모순 및 P2 잔존 요소 없음 확인.
- **검증 2**: `openpyxl` 자동 검증 스크립트로 `docs/weather-states-and-qa.xlsx` 6개 시트 행/열·동적 수식(`COUNTIF`/`SUM`/`COUNTA`)·필수 셀·한글/기호 무결성 및 기획서↔Excel ID 1:1 일치(불일치 0건) 최종 확인 완료.

