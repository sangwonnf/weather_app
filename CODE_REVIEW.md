# Architecture Review Status

This document records the current verified state of the repository. It replaces
the old Bloc-to-Riverpod migration notes and unverified performance estimates.

## Current Findings

- App composition is isolated in `lib/app`.
- Weather and favorites Application providers no longer construct Data
  implementations.
- Presentation no longer imports the location SDK or repository implementations.
- Weather route arguments and address-search results are typed app-owned values.
- Isar initialization is feature-owned, lazy, and single-flight.
- Async weather requests ignore stale completion and dispose races.

## Remaining Risk

- API integration tests require injected HTTP clients or contract fixtures; the
  current suite covers provider state and UI rendering but does not call live
  services.
- There is no custom import-graph verifier yet. Review the boundaries in
  `AGENTS.md` until that gate is implemented.

## Verification Evidence

Use the commands in `AGENTS.md`. Do not infer performance, coverage, or live API
availability from a successful analyzer run.
