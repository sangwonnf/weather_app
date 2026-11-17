/// Data provenance for meteorological metrics so UI and scene logic never
/// confuse heuristic estimates or historical observations with live readings.
enum ObservationProvenance {
  realtimeObserved,
  forecastDerived,
  heuristicEstimated,
  unavailable,
}
