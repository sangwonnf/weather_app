# 🌤️ 기상청 · 에어코리아 API 설정 가이드

## 📋 공공데이터포털 API 발급 방법

### 1️⃣ 공공데이터포털 가입
1. [공공데이터포털](https://www.data.go.kr/) 접속
2. 회원가입 또는 로그인
3. **무료 서비스** (기상청·한국환경공단 API는 무료)

### 2️⃣ API 서비스 활용신청
1. **데이터찾기**에서 아래 서비스를 각각 검색 후 **활용신청** (인증키 타입: **일반인증키(Decoding)**):
   - **기상청_단기예보 ((구)_동네예보) 조회서비스** (`VilageFcstInfoService_2.0`)
   - **기상청_생활기상지수 조회서비스(V5)** (`LivingWthrIdxServiceV5`) — ※ 기존 `getSenTaIdxV4`(V4)는 `2026-05-11`부로 서비스 종료되어 사용하지 않습니다.
   - **기상청_기상특보 조회서비스** (`WthrWrnInfoService`)
   - **한국환경공단_에어코리아_측정소정보** (`MsrstnInfoInqireSvc`) 및 **대기오염정보** (`ArpltnInforInqireSvc`)
   - **VWorld** 주소 지오코딩 키 ([vworld.kr](https://www.vworld.kr/))
   - **(선택) 기상청 API허브** 3.4 초단기 강수예측 분포도 (`nph-qpf_ana_img`)
2. 상세 정보 입력 예시:
   - **서비스명**: 날씨앱
   - **서비스 URL**: `http://localhost` (앱의 경우)
   - **서비스 설명**: Flutter 날씨 앱

### 3️⃣ API 키 확인 및 적용
1. **마이페이지** → **개발계정** → **인증키 관리**에서 **일반인증키(Decoding)** 복사 (키 값은 절대 저장소에 커밋하지 마세요).
2. 프로젝트 루트의 `.env` 파일(Git 추적 제외)에 플레이스홀더를 실제 키로 채워 입력:

```env
KOREA_WEATHER_API_KEY=<YOUR_KOREA_WEATHER_API_KEY>
VWORLD_API_KEY=<YOUR_VWORLD_API_KEY>
AIRKOREA_API_KEY=<YOUR_AIRKOREA_API_KEY>
KMA_RADAR_API_KEY=<YOUR_KMA_RADAR_API_KEY>
```

3. 앱 실행 시 `.env` 파일을 전달:

```bash
flutter run --dart-define-from-file=.env
```

## 📊 연동 API 서비스 상세

### 🎯 **기상청 단기예보 조회서비스 (`VilageFcstInfoService_2.0`)** (필수 · `KOREA_WEATHER_API_KEY`)
앱은 단일 장애점(SPOF) 없이 3개 오퍼레이션을 병렬 호출해 최신 실황·예보를 조합합니다 (`ncst > ultraFcst > vilageFcst`):
- **`getUltraSrtNcst` (초단기실황)**: 매시 10분 갱신 (`10m` fresh / `3h` stale 캐시). 현재 기온(`T1H`), 습도(`REH`), 풍속(`WSD`), 풍향(`VEC`), 1시간 강수량(`RN1`), 강수형태(`PTY`).
- **`getUltraSrtFcst` (초단기예보)**: 매시 45분 갱신 (`30m` fresh / `3h` stale 캐시). 향후 6시간 하늘상태(`SKY`), 낙뢰(`LGT`), 강수형태(`PTY`), 기온(`T1H`).
- **`getVilageFcst` (단기예보)**: 3시간마다 갱신 (`60m` fresh / `6h` stale 캐시). `TMP`, `TMN`, `TMX`, `POP`, `PCP`, `SNO` 및 5일 일별/시간별 예보 (`pageNo` 페이지네이션 지원).
- 실시간 ASOS 종관관측(`D-1` 일자료)은 실시간 경로에서 제외되며, 기압/가시거리 등 미관측 항목은 출처(`ObservationProvenance`)를 명시합니다.

### ☀️ **기상청 생활기상지수 조회서비스 (`LivingWthrIdxServiceV5`)** (선택 · `KOREA_WEATHER_API_KEY`)
- **오퍼레이션**: `getUVIdxV5` (자외선지수, 06시·18시 발표, `areaNo` 10자리 행정구역 코드 기준).
- **주의**: 구 `V4`(`getSenTaIdxV4` 등)는 `2026-05-11` 서비스 종료로 **절대 호출하지 않습니다**.
- **폴백**: 타임아웃(`8s`)·`60m` TTL 캐시 적용. 조회 성공 시 `ObservationProvenance.forecastDerived`로 표시하고, 실패/`NO_DATA(03)` 시 로컬 태양 고도·하늘상태 기반 추정치(`ObservationProvenance.heuristicEstimated`, UI `"추정"` 배지)를 사용합니다.

### ⚠️ **기상청 기상특보 조회서비스 (`WthrWrnInfoService`)** (선택 · `KOREA_WEATHER_API_KEY`)
- **오퍼레이션**: `getPwnStatus` (특보현황 통보문) / `getWthrWrnMsg` 파싱 호환.
- **정책**: `8s` 타임아웃, `15m` TTL 글로벌 캐시. 특보가 없는 정상 응답(`resultCode=03`, `NO_DATA`)은 오류 없이 빈 목록으로 처리합니다.
- **UI 연동**: 현재 위치 행정구역과 일치하는 특보(`호우`, `대설`, `강풍`, `폭염`, `한파`, `황사`, `태풍` 등)가 있으면 히어로 하단에 1줄 특보 배지를 표시하고, 호우/대설/강풍 배경 시각 신호를 강화합니다.

### 💨 **에어코리아 대기질 서비스 (`AIRKOREA_API_KEY`)** (선택)
- **`MsrstnInfoInqireSvc/getNearbyMsrstnList`**: WGS84 좌표를 Bessel TM(EPSG:2097)으로 변환해 `0.02°` 격자 기준 인접 측정소 목록 조회 (7일 캐시).
- **`ArpltnInforInqireSvc`**: 시도별 일괄 조회(`getCtprvnRltmMesureDnsty`, `numOfRows=200`, `ver=1.3`) 우선 사용 후, 미매칭 시 측정소 직접 조회(`getMsrstnAcctoRltmMesureDnsty`)로 폴백 (`60m` fresh / `3h` stale 캐시).
- 키가 없거나 장애 시에도 날씨 조회를 차단하지 않고 `대기질 -` 상태로 안전 폴백합니다.

### 🌧️ **레이더 강수예측 분포도 (`nph-qpf_ana_img`)** (선택 · `KMA_RADAR_API_KEY`)
- **엔드포인트**: `https://apihub.kma.go.kr/api/typ03/cgi/rdr/nph-qpf_ana_img`
- **생성 지연 보정**: 최신 정시 10분 간격 파일 404를 방지하기 위해 요청 기준 시각 `_baseTime`에 **`-5분` 오프셋**을 적용한 뒤 10분 단위로 내림합니다.
- **프레임 및 캐시**: `map=HR` 전국 단일 이미지를 `ef=0..60`(10분 간격 7프레임)으로 조회하며, 좌표가 아닌 **`tm` 시각 키 기준 글로벌 공유 캐시(`10m` TTL)**를 사용합니다. 일부 프레임이 실패해도 유효한 프레임만 반환합니다.

## 🔧 좌표계 변환
- **기상청 격자**: WGS84(위·경도) → Lambert Conformal Conic 격자(`nx/ny`) 변환
- **에어코리아 측정소**: WGS84(EPSG:4326) → 한국 중부원점 Bessel TM(EPSG:2097) 변환

## ✅ 확인 방법
1. `.env`에 발급받은 키 입력 후 앱 실행 (`flutter run --dart-define-from-file=.env`)
2. 위치 권한 허용 또는 지역 검색으로 테스트
3. 현재 기온·하늘상태·체감온도·자외선(실측 예측/추정 배지)·대기질·기상특보 배지 및 레이더 60분 예보 프레임 정상 동작 확인
