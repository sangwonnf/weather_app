class AppStrings {
  AppStrings._();

  // App
  static const String appName = '동네하늘';
  static const String appVersion = '1.0.0';
  static const String dataSourcesAndLicenses = '데이터 출처 · 오픈소스 라이선스';

  // Navigation
  static const String home = '홈';
  static const String weather = '날씨';
  static const String settings = '설정';

  // Weather
  static const String currentWeather = '현재 날씨';
  static const String weatherForecast = '주간 예보';
  static const String weatherIconPreview = '날씨 화면 미리보기';
  static const String weatherPreviewSubtitle = '날씨·시간대·미세먼지 상태를 임시 선택해 화면을 확인합니다';
  static const String weatherPreviewSectionIconStyle = '아이콘 스타일 (4종)';
  static const String iconStyleFlatVector = '1. 매트 클레이 입체 (추천)';
  static const String iconStyleGlassGradient = '2. 매트 클레이 타일';
  static const String iconStyleSoft3d = '3. 쿠퍼티노 멀티컬러';
  static const String iconStyleClassicFont = '4. 쿠퍼티노 단색';
  static const String weatherPreviewSectionScene = '날씨 상태 (13종)';
  static const String weatherPreviewSectionTimeBand = '시간대 (3종)';
  static const String weatherPreviewSectionMoonPhase = '달 위상 (8종)';
  static const String weatherPreviewSectionAirQuality = '미세먼지 등급';
  static const String weatherPreviewLiveDefault = '실시간';
  static const String weatherPreviewReset = '실시간 복귀';
  static const String weatherPreviewActiveBanner = '화면 미리보기 중 · 탭하여 실시간 복귀';
  static const String timeBandDay = '낮';
  static const String timeBandSunset = '석양';
  static const String timeBandNight = '밤';
  static const String moonPhaseNew = '삭';
  static const String moonPhaseWaxingCrescent = '초승달';
  static const String moonPhaseFirstQuarter = '상현달';
  static const String moonPhaseWaxingGibbous = '상현망간';
  static const String moonPhaseFull = '보름달';
  static const String moonPhaseWaningGibbous = '망하현간';
  static const String moonPhaseLastQuarter = '하현달';
  static const String moonPhaseWaningCrescent = '그믐달';
  static const String hourlyForecast = '시간별 예보';
  static const String oneHourInterval = '1시간 간격';
  static const String oneToThreeHourInterval = '1~3시간 간격';
  static const String threeHourInterval = '3시간 간격';
  static const String radar = '강수 레이더';
  static const String radarDetails = '자세히 보기';
  static const String radarInterval = '10분 간격';
  static const String radarLoading = '레이더를 불러오는 중이에요';
  static const String radarLoadFailed = '레이더를 불러오지 못했어요';
  static const String radarApiKeyRequired = '레이더 API 키를 설정하면 사용할 수 있어요';
  static const String radarImageUnavailable = '레이더 이미지를 표시할 수 없어요';
  static const String radarPlay = '레이더 재생';
  static const String radarPause = '레이더 일시정지';
  static const String radarCurrent = '현재';
  static const String radarMinutesLaterSuffix = '분 뒤';
  static const String radarMinuteIntervalSuffix = '분 간격';
  static const String weatherDetails = '상세 정보';
  static const String precipitationProbability = '강수 확률';
  static const String precipitationShort = '강수';
  static const String precipitationAmount = '강수량';
  static const String weatherLoadFailed = '날씨를 불러오지 못했어요';
  static const String todayHigh = '오늘 최고';
  static const String todayLow = '최저';
  static const String temperature = '온도';
  static const String humidity = '습도';
  static const String windSpeed = '풍속';
  static const String strongWindBadge = '강풍';
  static const String pressure = '기압';
  static const String visibility = '가시거리';
  static const String uvIndex = '자외선';
  static const String feelsLike = '체감온도';
  static const String sunrise = '일출';
  static const String sunset = '일몰';
  static const String staleLastUpdatedPrefix = '마지막 업데이트 ';
  static const String staleOfflineSuffix = ' · 지연/오프라인';

  // Air Quality
  static const String airQuality = '대기질';
  static const String airQualityIndexShort = '통합대기';
  static const String pm10Label = '미세먼지 (PM10)';
  static const String pm25Label = '초미세먼지 (PM2.5)';
  static const String airQualityGood = '좋음';
  static const String airQualityModerate = '보통';
  static const String airQualityBad = '나쁨';
  static const String airQualityVeryBad = '매우나쁨';
  static const String airQualityUnavailable = '미수신';
  static const String airQualitySummaryUnavailable = '대기질 -';
  static const String airQualityUnit = 'µg/m³';
  static const String airQualityStationSuffix = ' 측정소';

  // Weather Conditions
  static const String sunny = '맑음';
  static const String cloudy = '흐림';
  static const String partlyCloudy = '구름 조금';
  static const String rainy = '비';
  static const String showers = '소나기';
  static const String rainHeavy = '강한 비';
  static const String snowy = '눈';
  static const String snowLight = '약한 눈';
  static const String snowFlurry = '눈날림';
  static const String snowHeavy = '많은 눈';
  static const String sleet = '진눈깨비';
  static const String drizzle = '이슬비';
  static const String unknownWeather = '정보 없음';
  static const String thunderstorm = '천둥번개';
  static const String foggy = '안개';
  static const String windy = '바람';

  // Units
  static const String celsius = '°';
  static const String fahrenheit = '°F';
  static const String kmh = 'km/h';
  static const String mph = 'mph';
  static const String hpa = 'hPa';
  static const String km = 'km';
  static const String percent = '%';

  // Location
  static const String currentLocation = '현재 위치';
  static const String currentLocationGpsBadge = 'GPS';
  static const String currentLocationWeatherHint = '현재 위치의 실시간 날씨 보기';
  static const String seoul = '서울';
  static const String seoulKorea = 'Seoul, Korea';
  static const String currentLocationSubtitle = '현재 위치';
  static const String selectedLocationSubtitle = '선택한 지역';
  static const String countryKorea = '대한민국';
  static const String searchLocation = '위치 검색';
  static const String searchLocationAction = '지역 검색하기';
  static const String favoriteLocations = '즐겨찾기';
  static const String savedLocationsSection = '저장한 지역';
  static const String savedLocationCountSuffix = '곳 저장됨';
  static const String locationSearch = '지역 검색';
  static const String locationSearchHint = '읍·면·동 또는 지역명 검색';
  static const String recentSearches = '최근 검색';
  static const String removeRecentSearch = '최근 검색 삭제';
  static const String searchResultsSection = '검색 결과';
  static const String searchResultCountSuffix = '건';
  static const String searchPrompt = '어디의 날씨가 궁금하세요?';
  static const String searchPromptDetail = '주소나 지역명을 입력하면\n연관된 읍·면·동을 찾아드려요';
  static const String searchAgain = '지역명이나 읍·면·동으로 다시 검색해 보세요';
  static const String searchMinimumLength = '두 글자 이상 입력해 주세요';
  static const String noSearchResults = '검색 결과가 없어요';
  static const String favoriteSaved = '즐겨찾기 저장됨';
  static const String saveFavorite = '즐겨찾기 저장';
  static const String deleteFavorite = '즐겨찾기 삭제';
  static const String clearAll = '전체 삭제';
  static const String clearAllFavoritesTitle = '즐겨찾기를 모두 삭제할까요?';
  static const String clearAllFavoritesMessage = '저장한 모든 지역이 목록에서 삭제돼요.';
  static const String favoritesCleared = '저장한 지역을 모두 삭제했어요';
  static const String openFavorites = '즐겨찾기 열기';
  static const String openLocationSearch = '지역 검색 열기';
  static const String clearSearch = '검색어 지우기';
  static const String favoriteSavedSuffix = ' 즐겨찾기에 저장했어요';
  static const String favoriteRemovedSuffix = ' 즐겨찾기에서 삭제했어요';
  static const String saveFailed = '저장하지 못했어요';
  static const String deleteFailed = '삭제하지 못했어요';
  static const String favoritesLoadFailed = '즐겨찾기를 불러오지 못했어요';
  static const String tryAgainLater = '잠시 후 다시 시도해 주세요';
  static const String noSavedLocations = '저장한 지역이 없어요';
  static const String saveLocationHint = '검색 결과에서 별표를 눌러\n자주 보는 지역을 저장해 보세요';
  static const String favoriteWeatherLoading = '날씨 정보를 불러오는 중이에요';
  static const String pageNotFound = '페이지를 찾을 수 없어요';
  static const String goHome = '홈으로 이동';

  // Error Messages
  static const String errorGeneral = '문제가 발생했어요';
  static const String errorNetwork = '네트워크 연결을 확인해 주세요';
  static const String errorLocation = '위치 정보를 가져올 수 없어요';
  static const String errorPermission = '위치 권한이 필요해요';
  static const String errorData = '데이터를 불러올 수 없어요';
  static const String errorPermissionDetail = '설정에서 위치 권한을 허용하거나\n지역을 검색해 날씨를 확인해 주세요';
  static const String errorLocationDetail = '기기의 위치 서비스(GPS)가 켜져 있는지\n확인하거나 지역을 검색해 주세요';
  static const String errorWeatherServiceDetail = '네트워크 연결을 확인하거나\n잠시 후 다시 시도해 주세요';

  // Loading Messages
  static const String loading = '불러오는 중...';
  static const String loadingWeather = '날씨 정보를 불러오는 중...';
  static const String refreshing = '새로고침 중...';
  static const String currentTime = '지금';
  static const String hourSuffix = '시';
  static const List<String> weekdayShortNames = ['월', '화', '수', '목', '금', '토', '일'];

  // Actions
  static const String refresh = '새로고침';
  static const String retry = '다시 시도';
  static const String openSettings = '설정 열기';
  static const String ok = '확인';
  static const String cancel = '취소';
  static const String save = '저장';
  static const String delete = '삭제';
  static const String edit = '편집';
  static const String done = '완료';
  static const String add = '추가';
  static const String search = '검색';

  // Time
  static const String today = '오늘';
  static const String tomorrow = '내일';
  static const String dayAfterTomorrow = '모레';
  static const String yesterday = '어제';
  static const String thisWeek = '이번 주';
  static const String nextWeek = '다음 주';
  static const String hourly = '시간별';
  static const String daily = '일별';

  // Settings
  static const String temperatureUnit = '온도 단위';
  static const String windSpeedUnit = '풍속 단위';
  static const String notifications = '알림';
  static const String about = '앱 정보';
  static const String privacy = '개인정보 처리방침';
  static const String terms = '이용약관';
}
