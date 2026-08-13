# Weather App

Flutter weather application for Korean locations. The app uses Riverpod for
screen state, KMA weather data, VWorld geocoding/search, and Isar favorites.

## Run

Requirements are defined by the `environment` section of `pubspec.yaml`.

```bash
flutter pub get
fvm dart run build_runner build --delete-conflicting-outputs
flutter run --dart-define-from-file=.env
```

The supported environment keys are documented in
`KOREA_WEATHER_API_SETUP.md` and `VWORLD_API_SETUP.md`. Keep `.env` out of Git.

## Architecture

The code follows feature-first Clean Architecture Lite:

```text
lib/
  app/                         composition root and router
  shared/                      feature-neutral values and contracts
  features/weather/
    api/ application/ domain/ data/ presentation/
  features/favorites/
    application/ domain/ data/ presentation/
```

Concrete Data implementations are wired only in
`lib/app/bootstrap/app_provider_overrides.dart`. Application provider tokens
are consumed by Views without exposing Data implementations. Route arguments
and location search results are typed values rather than dynamic maps.

See `AGENTS.md` for project conventions and `docs/architecture.md` for the
verified capability decisions and lifecycle ownership.

## Verification

```bash
dart format <changed-dart-files>
fvm dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

Generated files are never edited manually. Run build_runner only when generator
inputs change and inspect its generated diff.
