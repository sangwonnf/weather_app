class AppStrings {
  AppStrings._();

  // App
  static const String appName = '날씨';
  static const String appVersion = '1.0.0';

  // Navigation
  static const String home = '홈';
  static const String weather = '날씨';
  static const String settings = '설정';

  // Weather
  static const String currentWeather = '현재 날씨';
  static const String weatherForecast = '주간 예보';
  static const String weatherIconPreview = '날씨 아이콘 미리보기';
  static const String hourlyForecast = '시간별 예보';
  static const String oneHourInterval = '1시간 간격';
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
  static const String weatherLoadFailed = '날씨를 불러오지 못했어요';
  static const String todayHigh = '오늘 최고';
  static const String todayLow = '최저';
  static const String temperature = '온도';
  static const String humidity = '습도';
  static const String windSpeed = '풍속';
  static const String pressure = '기압';
  static const String visibility = '가시거리';
  static const String uvIndex = '자외선';
  static const String feelsLike = '체감온도';
  static const String sunrise = '일출';
  static const String sunset = '일몰';

  // Weather Conditions
  static const String sunny = '맑음';
  static const String cloudy = '흐림';
  static const String partlyCloudy = '구름 조금';
  static const String rainy = '비';
  static const String snowy = '눈';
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
  static const String seoul = '서울';
  static const String seoulKorea = 'Seoul, Korea';
  static const String currentLocationSubtitle = 'Current location';
  static const String countryKorea = '대한민국';
  static const String searchLocation = '위치 검색';
  static const String favoriteLocations = '즐겨찾기';
  static const String locationSearch = '지역 검색';
  static const String locationSearchHint = '읍·면·동 또는 지역명 검색';
  static const String searchPrompt = '어디의 날씨가 궁금하세요?';
  static const String searchPromptDetail = '주소나 지역명을 입력하면\n연관된 읍·면·동을 찾아드려요';
  static const String searchAgain = '지역명이나 읍·면·동으로 다시 검색해 보세요';
  static const String searchMinimumLength = '두 글자 이상 입력해 주세요';
  static const String noSearchResults = '검색 결과가 없어요';
  static const String favoriteSaved = '즐겨찾기 저장됨';
  static const String saveFavorite = '즐겨찾기 저장';
  static const String deleteFavorite = '즐겨찾기 삭제';
  static const String openFavorites = '즐겨찾기 열기';
  static const String openLocationSearch = '지역 검색 열기';
  static const String clearSearch = '검색어 지우기';
  static const String favoriteSavedSuffix = '을(를) 즐겨찾기에 저장했어요';
  static const String saveFailed = '저장하지 못했어요';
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
  static const String ok = '확인';
  static const String cancel = '취소';
  static const String save = '저장';
  static const String delete = '삭제';
  static const String edit = '편집';
  static const String add = '추가';
  static const String search = '검색';

  // Time
  static const String today = '오늘';
  static const String tomorrow = '내일';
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
