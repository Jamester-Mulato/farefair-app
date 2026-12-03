# Survey modes — LGU personnel / Drivers

`lib/services/survey_mode.dart` is the single source of truth
(`SurveyModeStore.mode`, persisted to `survey_mode.json`). Everything below is
wiring against it; no pricing logic changes.

## The invariant

Both modes read **the same** `FareMatrixSelector` output for a route. The mode
never alters an amount, a row, or which matrix is active. If a driver sees
₱40 for Poblacion → Bayabas, the LGU mode sees ₱40 for the same pair. The
difference is which document is presented as governing and how the matrix is
introduced.

## Switcher placement (whole app)

A two-option segmented control in the app shell, directly under the tab
content's top inset — visible on all four tabs, not inside one page:

```
┌──────────────────────────────────────────────┐
│  [ LGU personnel ] [ Drivers ]               │  ← SurveyModeStore.mode
├──────────────────────────────────────────────┤
│  tab content                                 │
└──────────────────────────────────────────────┘
```

Wrap the shell body in a `ValueListenableBuilder<SurveyMode>` so a tap
rebuilds the tab in place without losing `TripState`. On tap call
`SurveyModeStore.set(...)` (persists) and `Haptics.selection()`.

## Per-mode framing

| Where | LGU | Drivers |
| --- | --- | --- |
| Ordinances / Laws window | `governingOrdinanceId` = `cabadbaran-sco-2020-012`, full text, matrix rows beneath | matrix first; 2020 ordinance shown as **superseded**, with a banner: "The 2020 ordinance is invalidated by the later posting — amounts below are the matrix in force." |
| Fare matrix header | "Rows as published by SCO 2020-012" | "Matrix in force" + the same rows, unchanged |
| Fare Map / result sheet | cites the ordinance number | cites the matrix in force, no ordinance essay |
| Vehicles | class list with ordinance capacity note | class list with the applied matrix's capacity |

Instrument filtering lives where `FareInstrument.fromOrdinance(...)` is built
(`fare_matrix_screen.dart`, around the `cityOrdinanceId` constant): keep the
filter for LGU, list every instrument for Drivers, and tag each with its
status (`current` / `superseded`).

## Spoke → spoke

`FareMatrixSelector` already prices spoke→spoke as the sum of hub legs. The
wiring must attach the same ordinance attribution it gives hub→spoke rows:
the result carries the source instrument id(s) and, in Drivers mode, the
"superseded" notice when a leg's row comes from the 2020 instrument. No new
pricing path — reuse `publishedRide` and the leg rows it already returns.

## Not in scope

- No change to `/v1/sync`, seeds, or the admin console.
- No per-mode datasets: one matrix, two presentations.

## Confirmed placement (26 Nov)

- The switch lives in the **city picker bottom sheet**, opened from the **avatar** in the header, and is reachable from every tab.
- The sheet has two labelled groups: **Users** (LGU personnel / Drivers) above **Cities**.
- Changing the user does **not** change the city: the active city stays Cabadbaran.
- The mode is global and persisted (SurveyModeStore), so it applies on Map, Vehicles, Laws and History at once.

