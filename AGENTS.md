# Weather App Project Rules

This file is the project-specific instruction layer. The canonical architecture,
security, exception, and validation policies remain in the global Codex rules.

## Source Of Truth

- Dart/Flutter versions and dependencies: `pubspec.yaml` and `pubspec.lock`.
- Analyzer severity and generated-file exclusion: `analysis_options.yaml`.
- Generator configuration: `build.yaml`.
- Generated Dart files are under their declaring source file and must be refreshed
  with build_runner, never edited by hand.

## Current Structure

```text
lib/
  app/                         composition root, bootstrap overrides, router
  shared/                      feature-neutral values, errors, navigation
  features/<feature>/
    api/                       typed cross-feature contracts and route values
    application/               provider tokens, Notifiers, feature workflows
    domain/                    entities and caller-owned business ports
    data/                      SDK adapters, persistence, transport mapping
    presentation/              Views and leaf widgets
```

`weather` and `favorites` are the current feature roots. `core` contains the
existing app design system and process utilities; feature-neutral values that
cross a domain boundary belong in `shared`.

## Boundary Rules

- `lib/app` is the only composition root allowed to construct concrete Data
  adapters and provide Application tokens.
- Feature Application code may depend on same-feature Domain contracts and
  shared values. It must not import concrete Data implementations.
- Presentation may use same-feature Application/Domain contracts and shared UI
  utilities. It must not import Data, SDK services, transport models, or another
  feature's internals.
- Cross-feature behavior uses a small typed API or typed route value. Providers
  are wiring, not public APIs.
- Raw `Map<String, dynamic>` values stop at decoding/encoding boundaries. Route,
  search, persisted, and provider values are typed.
- External SDK types stop in Data or a dedicated Presentation adapter. Domain,
  Application state, route arguments, and public contracts use app-owned values.
- Screen-owned async work uses autoDispose and guards stale completion/disposal.

## Verification

Run from the repository root:

```bash
dart format <changed-dart-files>
fvm dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
```

Run build_runner only when generator inputs change. Verify the generated diff
afterward. There is currently no custom architecture verifier configured; import
direction and public-boundary checks are part of review until one is added.
