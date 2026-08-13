# Current Architecture

## Capability Decisions

| Capability | Profile | Lifetime | Owner | Boundary |
| --- | --- | --- | --- | --- |
| Current weather and forecast queries | full | screen | weather Application/Notifier | KMA HTTP, VWorld location |
| Favorite locations | full | feature | favorites Application/Notifier | Isar persistence |
| Address search | service-lite | screen | favorites search View | VWorld HTTP |
| Weather scene and cards | ui-only | screen | Presentation widgets | Flutter rendering |

The full profile is used for weather and favorites because the code has stable
Domain values, external error mapping, persistence/transport models, and
independently testable repository boundaries. No UseCase is added for mechanical
one-step delegation.

## Dependency Direction

```text
app composition
  -> feature Application tokens
  -> concrete feature Data adapters

feature Presentation
  -> same-feature Application/Domain + shared values
feature Application
  -> same-feature Domain ports + shared values
feature Data
  -> same-feature Domain + external SDKs + shared infrastructure
feature Domain
  -> feature-neutral shared values only
```

`WeatherRouteArgs` is the typed route contract used by the app router and the
favorites workflow. `LocationSearchResult`, `ResolvedLocation`, and
`LocationCoordinates` are app-owned values; geolocation, HTTP, Isar, and decoded
JSON do not cross their adapter boundaries.

## Runtime Ownership

- `CurrentWeather` and `WeatherForecastNotifier` are screen-owned autoDispose
  query state. Each request has a generation id and ignores stale completion.
- `FavoritesList` is screen-observed autoDispose state. Isar initialization is
  lazy and single-flight inside `FavoritesDatabase`; app composition closes it
  when the root ProviderScope is disposed.
- The shared `LocationService` is app-composed and disposed with the root
  `ProviderScope`.
- Weather background animations own and dispose their controller inside the
  overlay widget.

## Known Tooling Constraint

Generated `.g.dart` files are excluded from app lint because current Riverpod
and Isar generators emit package-owned deprecated/experimental helper APIs. The
source declarations are analyzed, and generated freshness is checked by
build_runner. Generated output remains uneditable.
