# Architecture application — stages 1–4

**Date:** 29 November 2026
**Fallback:** `FareFair-backup-20261129-1452.zip` (project parent folder)

## Applied

### Stage 1 — the assessment session

`lib/services/assessment_session.dart` is the single judgment path:

- `prepare(trip, paid, reference, narrator)` resolves the audience from the
  receipt, computes the verdict, builds the baseline wording and the printed
  rows for the narrator's tools.
- `narrate(trip, draft, narrator, evidence)` asks the narrator, validates the
  answer, and turns failures into a note.
- `AssessmentDraft` / `AssessmentNarration` carry result, explanation, rows,
  provenance footer, tool trace, latency and rejection reason.

The receipt card is a renderer; its layout and states are unchanged.

### Stage 2 — the analysis screen uses the same session

`trip_analysis_screen.dart` no longer calls `checkRecordedTrip`,
`overchargeRowsFor` or the agent directly. It calls `prepare` + `narrate`,
keeps its staged reveal, and reads the narration's `fromModel`, tool trace and
latency. The analysis layout is untouched.

### Stage 3 — instrument catalog

`lib/services/fare_instrument_catalog.dart` owns:

- both instrument ids, titles, short labels, effective dates, status flags;
- printed minimums, discount rates and the per-km tail;
- the regulation text shown on the vehicle profile.

Used by the selector, `checkRecordedTrip`, the narrator's prompt and tool, the
trip state and the receipt copy. A test compares the catalog against the
bundled matrix so they cannot drift.

### Stage 4 — lossless trip evidence

- `TripRecord.isComposed` records whether the quote came from one row or a
  composed path; it survives JSON persistence and the sync wire.
- The wire now carries `fareBasis`, `instrumentId`, `isComposed`, every
  `fareRows` entry, the quoted amount and the paid amount.
- Backend: additive columns `quoted_fare`, `fare_rows`, `fare_basis`,
  `instrument_id`, `is_composed`; the sync insert stores **every** basis row,
  `exact_fare` is the quoted amount (no longer paid-or-minimum), and
  `fare_paid` stays separate. Backend test asserts the round trip.

### Stage 5a — fare policy presentation

`lib/services/fare_policy_view.dart` exposes passenger bounds and the rate
that is actually applied. The passenger stepper uses the policy max (4, not
6); the receipt and the trip analysis show the instrument's discount
(15% for the Commuter matrix, 20% for the 2020 ordinance); the commuter range
estimate now uses the printed 15.38% instead of the statute's 20%.

## Not changed

- No screen was merged, moved or restyled.
- Data pack, AI role and sync cadence are untouched.
- The backend admin console still exposes the historical datasets.

## Verification

- `flutter analyze lib test` — clean.
- `flutter test` — **191 passing** (4 session tests, 2 catalog tests, 1 record
  test, plus the existing suite).
- Backend `npm test` — **105 passing**, including the new evidence assertions.

## Deferred (cleanup, not behaviour)

- `PricedRide` extraction from the recording screen.
- Shared Dart/SQL arithmetic fixture corpus.
- Scheduler with an injected clock; the 500 ms reconciler already starts at the
  composition root.
- Composed amounts still produce a verdict in the assessor; the flag is stored
  and ready for the authority gate (G9) once the UI treatment is approved.
