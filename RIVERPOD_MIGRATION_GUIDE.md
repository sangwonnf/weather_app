# 🔄 Riverpod 마이그레이션 가이드

## 📋 개요

이 문서는 Flutter Bloc에서 Riverpod + Annotation으로의 마이그레이션 과정과 새로운 아키텍처에 대한 상세한 가이드입니다.

## 🏗️ 새로운 아키텍처 구조

```
lib/
├── core/
│   ├── providers/              # 🌐 글로벌 Provider들
│   │   ├── global_providers.dart
│   │   └── memory_optimization_providers.dart
│   ├── database/
│   ├── router/
│   └── theme/
├── features/
│   ├── weather/
│   │   ├── presentation/
│   │   │   ├── providers/      # 🌤️ 날씨 관련 Provider들
│   │   │   │   └── weather_providers.dart
│   │   │   ├── pages/
│   │   │   │   └── weather_page_riverpod.dart
│   │   │   └── widgets/
│   │   ├── domain/
│   │   └── data/
│   └── favorites/
│       ├── presentation/
│       │   ├── providers/      # ⭐ 즐겨찾기 관련 Provider들
│       │   │   └── favorites_providers.dart
│       │   ├── pages/
│       │   │   └── favorites_page_riverpod.dart
│       │   └── widgets/
│       ├── domain/
│       └── data/
├── main_riverpod.dart          # 🚀 새로운 메인 앱
└── CODE_REVIEW.md             # 📝 코드 리뷰 보고서
```

## 🎯 주요 변경사항

### 1. State Management

#### Before (Bloc)
```dart
class WeatherBloc extends Bloc<WeatherEvent, WeatherState> {
  WeatherBloc({required this.getCurrentWeather}) : super(WeatherInitial()) {
    on<GetCurrentWeatherEvent>(_onGetCurrentWeather);
    on<RefreshWeatherEvent>(_onRefreshWeather);
  }
  
  Future<void> _onGetCurrentWeather(
    GetCurrentWeatherEvent event,
    Emitter<WeatherState> emit,
  ) async {
    emit(WeatherLoading());
    // 복잡한 로직...
  }
}
```

#### After (Riverpod + Annotation)
```dart
@Riverpod()
class CurrentWeather extends _$CurrentWeather {
  @override
  FutureOr<Weather?> build() async => null;

  /// 📍 위치명으로 현재 날씨 가져오기
  Future<void> loadWeatherByLocation(String location) async {
    state = const AsyncValue.loading();
    
    try {
      final repository = ref.read(weatherRepositoryProvider);
      final result = await repository.getCurrentWeather(location);
      
      result.fold(
        (failure) => state = AsyncValue.error(failure.message, StackTrace.current),
        (weather) => state = AsyncValue.data(weather),
      );
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }
}
```

### 2. UI Layer

#### Before (Bloc)
```dart
BlocProvider(
  create: (context) => sl<WeatherBloc>(),
  child: BlocBuilder<WeatherBloc, WeatherState>(
    builder: (context, state) {
      if (state is WeatherLoading) {
        return const CircularProgressIndicator();
      } else if (state is WeatherLoaded) {
        return WeatherDisplay(weather: state.weather);
      } else if (state is WeatherError) {
        return ErrorWidget(message: state.message);
      }
      return const EmptyState();
    },
  ),
)
```

#### After (Riverpod)
```dart
Consumer(
  builder: (context, ref, child) {
    final weatherState = ref.watch(currentWeatherProvider);
    
    return weatherState.when(
      data: (weather) => weather != null 
        ? WeatherDisplay(weather: weather)
        : const EmptyState(),
      loading: () => const CircularProgressIndicator(),
      error: (error, _) => ErrorWidget(message: error.toString()),
    );
  },
)
```

### 3. Dependency Injection

#### Before (GetIt)
```dart
// DI 컨테이너 설정
final sl = GetIt.instance;

Future<void> init() async {
  sl.registerFactory(() => WeatherBloc(getCurrentWeather: sl()));
  sl.registerLazySingleton(() => GetCurrentWeather(sl()));
  sl.registerLazySingleton<WeatherRepository>(() => WeatherRepositoryImpl(localDataSource: sl()));
}

// 사용
BlocProvider(create: (context) => sl<WeatherBloc>())
```

#### After (Riverpod)
```dart
// Provider로 자동 DI
@Riverpod(keepAlive: true)
WeatherRepository weatherRepository(WeatherRepositoryRef ref) {
  return WeatherRepositoryImpl(
    localDataSource: WeatherLocalDataSourceImpl(),
  );
}

// 사용 - 자동으로 의존성 주입
Consumer(
  builder: (context, ref, child) {
    final weatherNotifier = ref.read(currentWeatherProvider.notifier);
    // 사용...
  },
)
```

## 🧠 메모리 최적화 패턴

### 1. 자동 Dispose
```dart
// 기본: 자동 dispose (autoDispose가 기본값)
@Riverpod()
class TemporaryData extends _$TemporaryData {
  @override
  String build() => 'temporary';
}

// 영구 유지: keepAlive 사용
@Riverpod(keepAlive: true)
class PersistentService extends _$PersistentService {
  @override
  DatabaseService build() => DatabaseService();
}
```

### 2. 캐시 관리
```dart
@Riverpod()
class CachedWeatherData extends _$CachedWeatherData {
  static const Duration _cacheExpiration = Duration(minutes: 30);
  DateTime? _lastFetch;

  @override
  FutureOr<Weather?> build(String location) async {
    // 캐시 만료 확인
    if (_lastFetch != null && 
        DateTime.now().difference(_lastFetch!) < _cacheExpiration) {
      return state.valueOrNull;
    }

    // 새 데이터 로드
    _lastFetch = DateTime.now();
    return _fetchWeatherData(location);
  }
}
```

### 3. 선택적 구독
```dart
// 특정 필드만 구독하여 불필요한 리빌드 방지
final temperature = ref.watch(
  currentWeatherProvider.select((weather) => weather.value?.temperature),
);

// 조건부 구독
final isLoading = ref.watch(
  currentWeatherProvider.select((state) => state.isLoading),
);
```

## 🎨 UI 패턴

### 1. AsyncValue 패턴
```dart
// 기본 패턴
weatherState.when(
  data: (weather) => WeatherWidget(weather),
  loading: () => const LoadingWidget(),
  error: (error, stack) => ErrorWidget(error.toString()),
)

// 이전 데이터 유지 패턴
weatherState.maybeWhen(
  data: (weather) => WeatherWidget(weather),
  orElse: () => weatherState.hasValue 
    ? WeatherWidget(weatherState.value!) 
    : const LoadingWidget(),
)
```

### 2. 상태 조합 패턴
```dart
// 여러 Provider 조합
Consumer(
  builder: (context, ref, child) {
    final weather = ref.watch(currentWeatherProvider);
    final favorites = ref.watch(favoritesListProvider);
    final settings = ref.watch(appSettingsProvider);
    
    return CombinedWidget(
      weather: weather,
      favorites: favorites,
      settings: settings,
    );
  },
)
```

### 3. 조건부 Provider 활성화
```dart
@Riverpod()
FutureOr<List<Weather>> weatherForecast(
  WeatherForecastRef ref,
  String location,
) async {
  // 현재 날씨가 로드된 경우에만 예보 로드
  final currentWeather = ref.watch(currentWeatherProvider);
  if (!currentWeather.hasValue) {
    return [];
  }
  
  return _loadForecast(location);
}
```

## 📊 성능 모니터링

### 1. Provider Observer 설정
```dart
void main() {
  runApp(
    ProviderScope(
      observers: [
        if (kDebugMode) ProviderLogger(),
        PerformanceObserver(),
      ],
      child: const MyApp(),
    ),
  );
}

class PerformanceObserver extends ProviderObserver {
  @override
  void didUpdateProvider(
    ProviderBase provider,
    Object? previousValue,
    Object? newValue,
    ProviderContainer container,
  ) {
    // 성능 메트릭 수집
    final updateTime = DateTime.now();
    _recordProviderUpdate(provider.runtimeType.toString(), updateTime);
  }
}
```

### 2. 메모리 사용량 추적
```dart
// 메모리 매니저를 통한 자동 최적화
final memoryManager = ref.read(memoryManagerProvider.notifier);

// 수동 최적화 실행
memoryManager.manualOptimize();

// 메모리 사용량 확인
final memoryInfo = memoryManager.getMemoryUsage();
print('Cache utilization: ${memoryInfo.utilizationPercentage}%');
```

## 🧪 테스트 패턴

### 1. Provider 테스트
```dart
void main() {
  group('WeatherProvider Tests', () {
    late ProviderContainer container;
    late MockWeatherRepository mockRepository;

    setUp(() {
      mockRepository = MockWeatherRepository();
      container = ProviderContainer(
        overrides: [
          weatherRepositoryProvider.overrideWithValue(mockRepository),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('should load weather data successfully', () async {
      // Arrange
      when(() => mockRepository.getCurrentWeather('Seoul'))
          .thenAnswer((_) async => Right(mockWeather));

      // Act
      final notifier = container.read(currentWeatherProvider.notifier);
      await notifier.loadWeatherByLocation('Seoul');

      // Assert
      final state = container.read(currentWeatherProvider);
      expect(state.hasValue, true);
      expect(state.value, equals(mockWeather));
    });
  });
}
```

### 2. Widget 테스트
```dart
testWidgets('WeatherPage displays weather data', (tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentWeatherProvider.overrideWith(() => AsyncValue.data(mockWeather)),
      ],
      child: const MaterialApp(home: WeatherPageRiverpod()),
    ),
  );

  expect(find.text('Seoul'), findsOneWidget);
  expect(find.text('25°C'), findsOneWidget);
});
```

## 🚀 마이그레이션 체크리스트

### Phase 1: 기본 설정
- [x] pubspec.yaml에 Riverpod 패키지 추가
- [x] build_runner 및 riverpod_generator 설정
- [x] 기존 Bloc 의존성 제거

### Phase 2: Core 구조 변경
- [x] main.dart를 ProviderScope로 래핑
- [x] DI 컨테이너를 Provider로 전환
- [x] 글로벌 상태 Provider 생성

### Phase 3: Feature 마이그레이션
- [x] Weather feature Riverpod 전환
- [x] Favorites feature Riverpod 전환
- [x] UI 컴포넌트 Consumer/ConsumerWidget 전환

### Phase 4: 최적화 및 개선
- [x] 메모리 최적화 Provider 구현
- [x] 성능 모니터링 시스템 구축
- [x] 에러 처리 표준화

### Phase 5: 품질 보증
- [x] 코드 리뷰 수행
- [ ] 단위 테스트 작성
- [ ] 통합 테스트 작성
- [ ] 성능 테스트 수행

## 📚 추가 학습 자료

### 공식 문서
- [Riverpod 공식 문서](https://riverpod.dev/)
- [Riverpod Generator](https://riverpod.dev/docs/concepts/about_code_generation)

### 베스트 프랙티스
- [Flutter 상태 관리 가이드](https://docs.flutter.dev/development/data-and-backend/state-mgmt)
- [Clean Architecture with Riverpod](https://codewithandrea.com/articles/flutter-app-architecture-riverpod-introduction/)

### 커뮤니티 리소스
- [Riverpod GitHub](https://github.com/rrousselGit/riverpod)
- [Flutter Community Slack](https://fluttercommunity.slack.com)

## ❓ FAQ

### Q: 기존 Bloc 코드와 Riverpod을 함께 사용할 수 있나요?
A: 네, 점진적 마이그레이션이 가능합니다. 하지만 일관성을 위해 전체 전환을 권장합니다.

### Q: 성능상 이점이 있나요?
A: 네, 다음과 같은 이점이 있습니다:
- 자동 dispose로 메모리 누수 방지
- 선택적 구독으로 불필요한 리빌드 감소
- 코드 생성으로 런타임 오버헤드 감소

### Q: 테스트는 어떻게 작성하나요?
A: ProviderContainer와 overrides를 사용하여 의존성을 쉽게 모킹할 수 있습니다.

### Q: 디버깅은 어떻게 하나요?
A: ProviderObserver를 사용하여 상태 변화를 추적하고, 개발자 도구에서 Provider 상태를 확인할 수 있습니다.

---

📝 **문서 버전:** 1.0  
📅 **최종 업데이트:** 2024년 현재  
✍️ **작성자:** Claude AI