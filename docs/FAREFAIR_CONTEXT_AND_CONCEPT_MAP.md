# FareFair — Full Context and Concept Map

> **What this document is.** A complete orientation to the FareFair project: the problem it
> answers, the legal and geographic boundaries it respects, the data it ships, the fare logic it
> runs, the recording pipeline behind it, and the system that ties those parts together.
>
> **Status:** working release, 3 November 2026 · Flutter 3.47.5 · release APK 77.8 MB ·
> 197 Flutter tests pass (2 pre-existing admin golden diffs) · 94 backend tests pass.
>
> **The AI feature has its own document:** [`THE_ULTIMATE_FEATURE.md`](THE_ULTIMATE_FEATURE.md).
> This file gives the context it depends on and maps the whole system around it.

---

## 1. What FareFair is

### 1.1 One sentence

FareFair records a public-transport ride on a phone, identifies the **printed legal fare row** that
governs that origin and destination, compares the row with what the passenger actually paid, and
then explains the difference using the recorded route, the time of day and the pickup place —
without ever letting a language model invent or change an amount.

### 1.2 The problem

Informal transit in the Philippines is priced by a patchwork of city ordinances, municipal
ordinances, LTFRB national guides and local practice. A rider often has no receipt, no visible
tariff, and no practical way to answer three basic questions:

1. What does the published instrument say this ride should cost?
2. Did the ride actually go where the fare says it went?
3. If the amount was wrong, what kind of mistake produced it?

FareFair is built around those questions, not around a generic "fare estimator". The estimator is
the least interesting part. The defensible part is the **chain of evidence** from a printed row to
a recorded trail to a payment.

### 1.3 The claim the project makes

> Every peso FareFair displays must be rebuildable from printed text: a transcription, a sum of
> printed rows, a formula published by the instrument that applies to that vehicle class, or a
> contract. There is no fifth basis.

That rule is the spine of the whole system. It decides what the app may quote, what it may compose,
what it must refuse, and what the model is allowed to say.

### 1.4 What FareFair deliberately refuses to do

- It does not invent a fare for a pair the matrix does not print.
- It does not apply a per-kilometre rate that belongs to another instrument.
- It does not apply the Cabadbaran tricycle geometry to a jeepney, or an LTFRB formula to a
  tricycle.
- It does not treat an unlisted pair or a pakyaw (direct-hire) trip as an overcharge.
- It does not let the model set, adjust or remove a verdict.
- It does not judge a receipt that has no recorded ride behind it.
- It does not present a composed two- or three-ride total as a single enacted fare.

---

## 2. Scope

### 2.1 Territory

The build covers **Agusan del Norte (Region XIII, Caraga)** and nothing else. That is 12
city/municipality polygons: Butuan City, Cabadbaran City, Buenavista, Carmen, Jabonga, Kitcharao,
Las Nieves, Magallanes, Nasipit, Remedios T. Romualdez, Santiago and Tubay.

| Level | Extent | Used for |
| --- | --- | --- |
| Province | 1 reference pack | Catalog, intercity corridors, place search |
| City / municipality | 12 polygons | Jurisdiction for road classes and intercity trips |
| Barangay | 31 Cabadbaran polygons | Tricycle pickup/drop-off and fare rows |

**Cabadbaran City is the active focus.** It is the only LGU in the build with a complete,
numeric tricycle table (66 printed rows). Butuan is catalogued with six fuel-indexed tricycle
bands, but the current build does not activate Butuan tricycle pricing because the succeeding
per-kilometre rate and the current pump-price band are not publicly determined.

### 2.2 Priced vehicle classes

Six classes are selectable and priced:

| Class | Instrument | Pricing geometry | Geography |
| --- | --- | --- | --- |
| Tricycle | Cabadbaran S.C.O. 2020-012 / 17 Jul 2026 posting | Closed flat table, 66 rows | Barangay |
| Jeepney (traditional PUJ) | LTFRB guide, effective 28 Sep 2026 | ₱14 first 4 km + ₱2.00/km | City / municipality |
| Multicab | LTFRB-style road-class formula in the bundle | ₱14 first 4 km + ₱2.00/km | City / municipality |
| Modern PUJ | LTFRB guide | ₱17 first 4 km + ₱2.40/km | City / municipality |
| UV Express | LTFRB guide | ₱2.60/km, no base | City / municipality |
| Provincial bus | LTFRB guide | ₱12 first 5 km + ₱2.20/km | City / municipality |

Excluded from the reference: habal-habal, extended habal-habal/skylab, motorela, trisikad and
bao-bao. They remain in the UI catalog for other contexts but are not priced by this build.

### 2.3 Geographic resolution rules

- **Tricycle:** the pickup and drop-off resolve to a **barangay**, because Cabadbaran licenses and
  prices tricycles per barangay. A point outside Cabadbaran blocks the quote.
- **The other five classes:** the ends resolve to a **city or municipality**. A point outside the
  province blocks the quote.
- A trip crossing an LGU boundary can use an intercity corridor fare for a road class. It can
  never be a tricycle fare.
- The label's **own coordinate wins** over the containing barangay polygon. This is why a pickup at
  the Land Transport Terminal stays `Land Transport Terminal` even though the polygon says
  `Mabini`.

---

## 3. Legal and evidentiary foundation

### 3.1 The five Cabadbaran instruments

The dataset carries five instruments, and only one of them is displayed as the tariff.

| Instrument | Date | Status | Role in the build |
| --- | --- | --- | --- |
| **S.C.O. 2020-012** | 22 Jul 2020 | Valid (SP Res. 2020-res-402) | Legal basis; ₱9 minimum, closed per-route table, `succeedingKmRate: 0` |
| **CSTMTF posting, 17 Jul 2026** | 17 Jul 2026 | Posted | Reproduces the ordinance row for row; the operative display schedule |
| C.O. 2009-17 | 2009 | Suspended | Pre-pandemic matrix; amounts never published; not quotable |
| C.O. 2026-011 | 2026 | **Void** (SP Res. 432-2026, 6 Oct 2026) | Ultra vires; its ₱13/₱11 matrix has no legal basis |
| CTFRB board matrix, 24 Sep 2026 | 24 Sep 2026 | **Never posted** | Research exhibit only; ₱13 minimum + ₱2/km, not a tariff |

### 3.2 Why this distinction matters

The never-posted board matrix is the tempting trap. It has the convenient per-kilometre mechanism
that would let an app price any distance. But it was issued by a board whose creating ordinance the
province voided, and it was never posted. Using its geometry would make every number look
computable and every number indefensible.

So the app uses the 17 July 2026 posting, which reproduces S.C.O. 2020-012 row for row. The
ordinance prints **flat fares by route**, not a distance formula. Its `succeedingKmRate` is `0`.
No per-kilometre interpolation may be attributed to it.

### 3.3 Discounts

The posting has no discount column. The 20 % student / senior / PWD discount is applied from
statute — RA 9442, RA 9994, RA 10754, RA 11314 — not from the table. On the ₱9 minimum that is
₱7.20. The receipt shows the discounted amount and says the discount is statutory.

### 3.4 What counts as an amount

Four bases, in order of strength:

1. **Transcription** — one printed row.
2. **Composition** — a sum of printed rows (two rides, or three rides through the hub link).
3. **Formula** — only where the instrument itself publishes a rate for that class (the LTFRB
   classes). Never for the tricycle.
4. **Contract** — a pakyaw/direct hire, priced by agreement, with no amount claimed by the app.

Anything else is `not_covered`. The app says so plainly rather than manufacturing a number.

---

## 4. Data architecture

Everything location-specific ships as JSON, so the app works offline and a new LGU is a data
change, not a code change.

```
assets/data/
  app_config.json                    activeCityId + city catalog
  agusan_del_norte_fares.json        province pack: 66 rows, 5 instruments, 12 LGUs,
                                     249 places, 11 intercity corridors, 6 national guides
  cabadbaran_places.json             55 place identities for the printed labels
  cabadbaran_distance_model.json     research exhibit only (never used for pricing)
  cities/cabadbaran.json             identity, policy, vehicle fares, ordinances
  cities/butuan.json                 catalogued dataset, not active
  geo/agusan_del_norte_lgus.geojson  12 LGU polygons
  geo/cabadbaran_barangays.geojson   31 barangay polygons
```

The distance model is a calibration exhibit: it records what the fares imply about distance, but
it never prices a tricycle ride. A tricycle amount is always a printed row, a sum of rows, or a
contract.

### 4.1 Provenance chain

```
PSA / NAMRIA COD-AB  ──►  ml/scripts/26_export_map_overlays.py  ──►  geo/*.geojson
Cabadbaran posting    ──►  ml/scripts/16_fix_cabadbaran_posting.py
                      ──►  ml/scripts/25_sync_mobile_fare_reference.py
                      ──►  assets/data/agusan_del_norte_fares.json
Printed labels        ──►  ml/scripts/28_export_place_gazetteer.py
                      ──►  assets/data/cabadbaran_places.json
```

The asset generator is the auditable step: the same 66 rows appear in the Flutter bundle, the
backend fixture and the PostgreSQL seed.

### 4.2 Place identities

Of the 55 gazetteer records:

| Precision | Count | Meaning |
| --- | --- | --- |
| `exact` | 4 | Terminal, District Hospital, Catholic Cemetery, Pandanon (Mabini) — GPS-resolvable |
| `barangay` | 50 | The label is known, but its coordinate is not; it resolves through its barangay |
| `cluster` | 1 | The 12 Poblacion barangays collapse into the single printed origin `Poblacion` |

The important asymmetry: a sitio with its own printed row but only barangay-level precision still
beats its barangay's row when the rider declares it. `Bugho` is ₱40, not the ₱20 printed for the
whole of Bay-ang. The app therefore offers a **Choose** sheet whenever a barangay contains more
than one printed amount, and marks the receipt `(chosen)` so a declared place is never presented as
GPS-derived.

No pin is invented. A label is exact only when a survey or map source places it; otherwise it is
honestly recorded as barangay-level, and the rider's declaration supplies the missing identity.

---

## 5. Fare engine

### 5.1 Two geometries that must never mix

```
Tricycle  ──►  closed point-to-point table  ──►  one row, or a sum of rows, or contract
Road class ──►  published per-kilometre rate ──►  base + rate × (distance − included km)
```

A tricycle fare is never computed from distance. A jeepney fare is never looked up as a barangay
row. The receipt records which basis produced the amount.

### 5.2 The matrix is hub-and-spoke

The 66 rows price each barangay from **Poblacion**, the **Land Transport Terminal**, or the label
**Poblacion or Terminal**. Only row 14 (`CALAMBA → Crossing National Highway`) has a barangay
origin. There is no row for `Bugho → Malico`, `Mahaba → Puting Bato`, or any other spoke-to-spoke
pair.

That silence is the reason the composition rules exist.

### 5.3 Resolution order

```
GPS fix
  │
  ├─ 1. nearest exact label within its radius?  ──►  that printed place
  │       (terminal, hospital, cemetery, bridge)
  │
  ├─ 2. which COD-AB barangay contains it?      ──►  jurisdiction
  │
  └─ 3. does that barangay contain several printed labels?
          ├─ yes ──►  ask the rider to declare one (or the bare barangay)
          └─ no  ──►  use the barangay row, if the barangay prints one
```

Key point: **place first, polygon second.** The polygon supplies jurisdiction and a fallback, not
the final identity. The terminal's coordinate lies inside Mabini, but a pickup there remains the
terminal, so terminal-only rows and `Poblacion or Terminal` rows stay reachable.

### 5.4 Selection decision table

`FareMatrixSelector.choose` applies this order:

| Situation | Result | Basis rows |
| --- | --- | --- |
| A printed row covers the pair | that row | 1 |
| Both ends in the same rural barangay | no amount (the table prints no intra-barangay fare) | 0 |
| Both ends are spokes, each hub leg prints one amount, same hub | **2 rides** = leg A + leg B | 2 |
| Both ends are spokes, only meet through Poblacion ↔ Terminal | **3 rides** = leg A + ₱9 link + leg B | 3 |
| Either hub leg is ambiguous | no amount until the rider declares the sitio | 0 |
| Pakyaw / direct hire | contract — no amount claimed | 0 |
| Anything else | no amount; the note names why | 0 |

The composed total is always labeled `2 RIDES` or `3 RIDES` and stored as
`2 rides · S.C.O. 2020-012`. It is presented as the rider's published alternative, not as one
enacted fare, and the note says a single direct hire would be a contract trip.

### 5.5 Barangay fallback

A barangay may stand in for its own row **only if it prints a bare row for itself**. Seven do:
Bay-ang ₱20, Calibunan ₱10, Soriano ₱20, Antonio Luna ₱35, Bayabas ₱35, Caasinan ₱15,
Cabinet ₱15.

Mahaba, Sanghan and Tolosa print only Centro or sitio rows. They must never become barangay-wide
fallbacks, because doing so would silently price a sitio at a rate the ordinance never printed for
it.

### 5.6 Worked examples

| Pair | Result | Why |
| --- | --- | --- |
| Poblacion → Bugho, Bay-Ang | ₱40 | Row 6 prints it directly |
| Bay-ang → Bugho | No amount | Both are in Bay-ang; no intra-barangay row |
| Bay-ang → Malico, Calamba | 2 rides = ₱20 + ₱50 | Both spokes share Poblacion as hub |
| Bay-ang → Mahaba Centro | 3 rides = ₱20 + ₱9 + ₱70 | Different hubs: Poblacion and Terminal |
| Terminal → Puting Bato Centro | ₱50 | Row 56 is terminal-only |
| Poblacion → Puting Bato Centro | No amount | The row names the terminal, not Poblacion |
| Bugho → Malico (pakyaw) | Contract | The matrix prints no row; direct hire is by agreement |

Note the last two rows: "Terminal" and "Poblacion" are distinct origins even though the rows look
similar. Substring matching would break both.

---

## 6. Recording and rendering

### 6.1 Recording pipeline

```
Geolocator fix
  → MadLocationFilter (4-state Kalman: x, y, vx, vy in local ENU metres)
  → smoothed LocationPoint (lat, lng, heading, speed, accuracy)
  → breadcrumb trail + live distance + elapsed time
  → Mapbox canvas (native annotations) or vector fallback painter
```

The Kalman filter is a port of `gps_acc_fusion_filter`: it fuses GPS position and speed with the
accelerometer control input, which removes the jitter that makes a raw trail look like a scribble.
The trail is compacted to a bounded number of points when saved, so history replay stays cheap.
Trip History shows the recorded route as a distance line only; it never draws barangay or LGU
polygons over a saved ride.

### 6.2 The puck/trail problem and its fix

Two different clocks were fighting each other:

- GPS fixes arrive about once a second.
- The puck was tweened over a fixed 850 ms with an ease-out curve.

The result was a sprint at the start of every second, then a freeze until the next fix — the
"choppy" beat riders notice. Worse, the breadcrumb line was drawn to the newest raw fix while the
dot was still gliding toward it, so the line ran ahead of the puck.

The current design:

- The glide is **linear**, not eased.
- Its duration is the **measured interval between fixes** (EWMA, clamped 450–1600 ms).
- The breadcrumb polyline stops at the **previous** fix.
- A separate two-vertex **glide segment** runs from that fix to the interpolated puck and is
  redrawn on the same ~30 Hz push.
- The camera eases over the same interval with a 3 m dead band, so map and dot travel together.
- The fallback painter draws the cached trail with its last vertex moved onto the interpolated
  puck.

Result: the line always ends under the dot, and the dot moves at a constant speed between fixes.

### 6.3 Evidence gate

A receipt is not a ride. Pressing start and stop can produce a fare for any pair of labels, so the
check is refused unless the saved trail has:

- at least **4 breadcrumbs**;
- moved more than **20 m**;
- covered at least **40 %** of the priced route, when the priced route is at least 1 km.

This is enforced by `overchargeEvidenceFor`, which gates the receipt's paid field. The card
explains why when the gate fails, instead of showing a verdict. The analysis window's own paid
field does not re-run the gate; closing that gap is a known hardening item (see §11.2).

---

## 7. The analysis and AI layer (overview)

The full treatment is in [`THE_ULTIMATE_FEATURE.md`](THE_ULTIMATE_FEATURE.md). In one paragraph:

After the ride, the receipt offers **Analyze this ride**. The app fetches the shortest Mapbox
driving route between the first and last breadcrumb, compares it with the recorded trail, rebuilds
the expected fare from the printed rows on the device, computes the verdict, packages the route,
time and place facts into an evidence packet, and asks NVIDIA NIM to explain the gap. The rider
types only the amount; there is no separate analyze action. The model receives seven read-only tools
and may only re-word the computed result. Every number it writes is checked against the packet; a
contradiction or an invented figure discards the narrative, and the reading card then shows the
reason with a retry instead of app-written prose. The verdict is always on-device and always before
the provider is contacted.

---

## 8. System map

### 8.1 Repository layers

```
┌──────────────────────────────────────────────────────────────────────┐
│ UI / Flutter                                                         │
│  screens/  map_home · choose_vehicle · passenger_details ·           │
│            live_recording · fare_result · trip_analysis · history    │
│  widgets/  map_canvas · overcharge_check_card · route_comparison_map │
├──────────────────────────────────────────────────────────────────────┤
│ Domain services                                                      │
│  fare_matrix_selector     printed-row selection + composition        │
│  place_gazetteer          label identities + exact radii             │
│  service_area_locator     point-in-polygon jurisdiction              │
│  fare_overcharge          pure verdict + hypotheses + guard          │
│  overcharge_check         receipt → expected amount + evidence gate  │
│  trip_analysis            deterministic trail findings               │
│  trip_route_reference     shortest road route + deviation stats      │
│  trip_evidence            evidence packet + deterministic prose      │
│  overcharge_agent         NVIDIA tool loop + narrative validation    │
│  fare_reference_repository bundled asset loader                      │
├──────────────────────────────────────────────────────────────────────┤
│ Data                                                                 │
│  assets/data/*.json · geo/*.geojson · app_config.json                │
├──────────────────────────────────────────────────────────────────────┤
│ Optional backend (parallel implementation, not required by the app)  │
│  Express API · PostgreSQL seed · admin console · batch endpoints     │
└──────────────────────────────────────────────────────────────────────┘
```

### 8.2 Dependency direction

```
screens ──► services ──► models
   │            │
   │            ├──► assets (offline)
   │            └──► Mapbox Directions (diagnostic only)
   │            └──► NVIDIA NIM (narrative only)
   └──► widgets (paint + animate; never price)
```

Pricing never depends on the network. The road route never changes a fare. The model never changes
a verdict. Those are architectural rules, not conventions.

### 8.3 Backend

The backend mirrors the study layer for batch work:

- PostgreSQL schema with cities, instruments, matrix versions, routes, trips, trip points,
  quotes, anomalies and audit events.
- `GET /v1/trips/:tripId/analysis` — deterministic trip findings, optionally re-worded.
- `GET|POST /v1/trips/:tripId/overcharge?paid=50` — the same statuses, severity ladder, hypotheses
  and narrative guard as the app.
- Admin console for matrix edits, route lookup, audit trail.
- 94 tests, including 23 on overcharge rules and 11 on the analysis contract.

The mobile app does not depend on the backend. It reads the bundled pack and runs the whole
analysis on-device, which is what makes the study usable offline.

### 8.4 Concept map: how the ideas relate

```
                        ┌─────────────────────────┐
                        │     PUBLISHED LAW       │
                        │ ordinance · posting ·   │
                        │ LTFRB guide · contract  │
                        └───────────┬─────────────┘
                                    │ authorises
                                    ▼
                        ┌─────────────────────────┐
                        │      FARE MATRIX        │
                        │ 66 rows · 2/3-ride sum  │
                        │ per-km guides · ceilings│
                        └───────────┬─────────────┘
                                    │ prices
                                    ▼
┌──────────────┐        ┌─────────────────────────┐        ┌──────────────────┐
│   PLACE      │◄───────│        TRIP             │───────►│    PAYMENT       │
│ label·barangay│ identity│ origin · destination   │ amount │ what was handed  │
│ ·coordinate  │        │ trail · time · heads    │        │ over (optional)  │
└──────┬───────┘        └───────────┬─────────────┘        └────────┬─────────┘
       │                            │                               │
       │ resolves                   │ recorded                      │ reported
       ▼                            ▼                               ▼
┌──────────────┐        ┌─────────────────────────┐        ┌──────────────────┐
│ JURISDICTION │        │     EVIDENCE GATE       │        │   COMPARISON     │
│ barangay/LGU │        │ 4 pts · 20 m · 40 %     │        │ paid vs expected │
└──────┬───────┘        └───────────┬─────────────┘        └────────┬─────────┘
       │                            │                               │
       └────────────────────────────┼───────────────────────────────┘
                                    ▼
                        ┌─────────────────────────┐
                        │        VERDICT          │
                        │ status · severity ·     │
                        │ ranked hypotheses       │
                        └───────────┬─────────────┘
                                    │ explained by
                                    ▼
                        ┌─────────────────────────┐
                        │    NARRATIVE LAYER      │
                        │ route · time · place    │
                        │ tools · guard · prose   │
                        └─────────────────────────┘
```

Read it as three chains that meet at the verdict:

1. **Law → matrix → expected amount.** What the instrument prints.
2. **Place → trip → trail → evidence.** What actually happened.
3. **Payment → comparison → hypotheses.** What the gap looks like in table terms.

The model sits after all three. It can describe the meeting point; it cannot move any of the
inputs.

---

## 9. End-to-end flows

### 9.1 Quote

```
open app
  → MapHomeScreen (demo corridor or live location)
  → ChooseVehicleScreen
  → PassengerDetailsScreen (heads, discount, pakyaw)
  → LiveTripRecordingScreen
       ├─ GPS + Kalman
       ├─ boundary resolution per vehicle class
       ├─ FareMatrixSelector.choose
       ├─ printed row (or 2/3-ride composition, or no amount)
       └─ puck + trail rendering
```

### 9.2 Record

```
Finalize Receipt
  → _buildTripRecord()
       ├─ origin/destination = resolved place labels
       ├─ distance, duration, passengers, pakyaw, discount
       ├─ fareBasis = row/guide/composition label
       ├─ fareRows = printed row numbers (empty when no row)
       └─ routePoints = compacted trail
  → FareResultScreen
       ├─ receipt: amount × passengers, basis, provenance
       ├─ optional "How much did you pay?"
       └─ "Read this ride back" / "Analyze this ride"
  → Save to trip history (explicit)
```

### 9.3 Analyze

```
FareResultScreen
  → TripAnalysisScreen
       ├─ fetch shortest Mapbox route between first/last breadcrumb
       ├─ compareRoute (length, deviation, on-road share, gaps, time)
       ├─ checkRecordedTrip (rebuild expected from fareRows)
       ├─ evidence gate (4 points, 20 m, 40 %)
       ├─ baselineExplanation on-device
       ├─ buildTripEvidence (packet + allowed numbers)
       ├─ OverchargeAgent.explain (optional)
       │     ├─ 7 read-only tools
       │     ├─ validateExplanation
       │     └─ fallback to deterministic prose
       └─ render: map, ends, distance table, trail check, verdict, reading
```

---

## 10. Invariants

These are the rules a future change must not break. Each is enforced somewhere in code or data.

1. **No fifth basis.** An amount is printed, composed, formula-published, or contract. Otherwise
   it is not shown.
2. **The expected amount is rebuilt from row numbers, never taken from the app's estimate.**
   `expectedForTrip` sums the printed rows stored on the receipt.
3. **The verdict is computed on-device before the provider is contacted.**
4. **The model cannot set an amount, change a status, or name an unproposed cause.**
5. **Every number in the narrative must exist in the packet** (or be one of the expected row
   numbers, or a number printed inside a row label), within ±0.51.
6. **A receipt without a trail is not evidence.** Four breadcrumbs, 20 m of movement, 40 % route
   coverage.
7. **Tricycle and road-class geometries never mix.**
8. **`not_covered` and `contract` are never overcharges.**
9. **A composed ride is labeled as 2 or 3 rides**, never as one printed row.
10. **A label's own coordinate beats the containing polygon.**
11. **A barangay may stand in for its own row only if it prints a bare row for itself.**
12. **The shortest road route is diagnostic only.** It never changes a fare.
13. **The puck and the line share one clock**, and the line ends at the puck.
14. **The provider key never enters source control.** It is a build-time `--dart-define`.

---

## 11. Current state

### 11.1 Verified

- Release APK **77.8 MB** after excluding `lib/x86_64/**` from release packaging only.
- Installed and launched on Infinix X6525 (`com.ml.farefair`), no crash.
- Flutter: **197 tests pass**; only the two known admin goldens differ (`overview_wide`,
  `cities_wide`).
- Backend: **94 tests pass**.
- Live probe against real NVIDIA NIM and real Mapbox: route fetched in 756 ms, model replied in
  21.3 s, 4 tool calls, `FROM_MODEL=true`, all four required questions answered.
- Binary contains the new strings: `Shortest road route`, `shortest of`, `Analyze this ride`,
  `get_route_evidence`, `nemotron-3-ultra`, `within 150 m`.

### 11.2 Known limits

- **`paid` is self-reported.** A false figure produces a false verdict; the study must say so.
- **Place precision has a floor.** Four labels are survey-grade; the rest resolve at barangay
  level. A mis-picked sitio can look like an overcharge.
- **Direct hires are outside the comparison.** Pakyaw has no printed ceiling.
- **The instrument is time-bound.** S.C.O. 2020-012's sunset clause could revive C.O. 2009-17; the
  build cites the 17 July 2026 posting as operative.
- **Only Cabadbaran has a complete tricycle table.** The other 11 LGUs have an instrument title but
  no published amounts, so they cannot be priced.
- **No public source yet for ~32 printed labels**, and two MGB PDFs fail parsing.
- **The HTTP overcharge endpoint has no trail gate**; it assumes the stored trip came from a real
  recording. A batch run must filter on breadcrumb count.
- **The analysis window's paid field is not gated.** The receipt's overcharge card refuses a
  verdict without a real trail, but the analysis window opened from the receipt can still accept an
  amount and recompute the verdict. Re-running `overchargeEvidenceFor` there is the next hardening
  step.
- **Puck smoothness can only be judged on a real ride.** Phone fused GPS ignores ADB mock
  providers, so the rendering path is verified by code, tests and install, not by a simulated walk.
- **The exposed NVIDIA key should be rotated** after the study run.

### 11.3 Roadmap

1. Batch 2 purok extraction: ~11 name-verified pins, `precision: "purok"`, 300 m radius, and a
   bare-row fallback rung.
2. Mirror the trail/evidence gate server-side in `overcharge-service.js`.
3. Add a `fare_paid` column to `trips` (requires re-seed).
4. Add the remaining LGU numeric schedules as they are obtained.
5. Rotate the provider key and move to a server-side proxy for any public deployment.

---

## Appendix A — The whole system on one page

```
                         ┌───────────────────────────────┐
                         │        PRINTED INSTRUMENTS     │
                         │ S.C.O. 2020-012 + 17 Jul 2026  │
                         │ LTFRB guides · contracts       │
                         └───────────────┬───────────────┘
                                         │ transcription
                                         ▼
┌──────────────┐   identity    ┌───────────────────────┐   geometry    ┌──────────────────┐
│  GPS fix     │──────────────►│  PLACE GAZETTEER      │──────────────►│  COD-AB POLYGONS │
│  (Kalman)    │               │ 4 exact · 50 barangay │               │ 12 LGU · 31 BRGY │
└──────┬───────┘               │ 1 Poblacion cluster   │               └────────┬─────────┘
       │                       └───────────┬───────────┘                        │
       │ trail                             │ printed label                      │ jurisdiction
       ▼                                   ▼                                    ▼
┌──────────────┐               ┌───────────────────────┐               ┌──────────────────┐
│  RECORDING   │               │  FARE MATRIX SELECTOR │◄──────────────│  SERVICE AREA    │
│ trail · time │               │ row · 2 rides · 3 rides│              │  LOCATOR         │
└──────┬───────┘               │ no row · contract     │               └──────────────────┘
       │                       └───────────┬───────────┘
       │                                   │ fareRows + amount
       ▼                                   ▼
┌──────────────────────────────────────────────────────────────┐
│                        FARE RECEIPT                          │
│  amount × passengers · basis · rows · instrument · chosen?   │
└───────────────┬──────────────────────────────────────────────┘
                │ optional paid amount
                ▼
┌──────────────────────────────────────────────────────────────┐
│                    ON-DEVICE VERDICT                         │
│  rebuild expected from rows → status · severity · hypotheses │
│  evidence gate: 4 breadcrumbs · 20 m · 40 % route coverage    │
└───────────────┬──────────────────────────────────────────────┘
                │ verdict + evidence packet (never a blank page)
                ▼
┌──────────────────────────────────────────────────────────────┐
│                  NARRATIVE LAYER (AI)                        │
│  Mapbox shortest route → route/time/place packet             │
│  NVIDIA NIM + 7 read-only tools → JSON prose                 │
│  validateExplanation: numbers · status · hypothesis codes    │
│  reject → deterministic prose                                │
└──────────────────────────────────────────────────────────────┘
```

## Appendix B — File map

| Path | Role |
| --- | --- |
| `lib/screens/map_home_screen.dart` | Entry map, demo corridor, boundary layers |
| `lib/screens/choose_vehicle_screen.dart` | Six priced classes |
| `lib/screens/passenger_details_screen.dart` | Heads, discount, pakyaw |
| `lib/screens/live_trip_recording_screen.dart` | GPS recording, place choice, trip record |
| `lib/screens/fare_result_screen.dart` | Receipt, paid field, analysis entry |
| `lib/screens/trip_analysis_screen.dart` | Route comparison, verdict, AI reading |
| `lib/screens/trip_history_screen.dart` | Saved rides, replay |
| `lib/widgets/map_canvas_widget.dart` | Kalman trail, puck glide, Mapbox annotations |
| `lib/widgets/overcharge_check_card.dart` | Paid field + verdict card |
| `lib/widgets/route_comparison_map.dart` | Trail vs shortest road route |
| `lib/services/fare_matrix_selector.dart` | Identity-based row selection + composition |
| `lib/services/place_gazetteer.dart` | Printed-place identities and radii |
| `lib/services/service_area_locator.dart` | Point-in-polygon jurisdiction |
| `lib/services/fare_overcharge.dart` | Pure verdict, hypotheses, narrative guard |
| `lib/services/overcharge_check.dart` | Receipt → expected amount, evidence gate |
| `lib/services/trip_analysis.dart` | Deterministic trail findings |
| `lib/services/trip_route_reference.dart` | Mapbox shortest route + comparison |
| `lib/services/trip_evidence.dart` | Evidence packet + deterministic prose |
| `lib/services/overcharge_agent.dart` | NVIDIA tool loop |
| `lib/services/location_tracking_service.dart` | Kalman filter, trail, distance |
| `assets/data/agusan_del_norte_fares.json` | 66 rows, instruments, 12 LGUs, 249 places |
| `assets/data/cabadbaran_places.json` | 55 place identities |
| `backend/src/lib/overcharge.js` | Server-side mirror of the verdict engine |
| `backend/src/services/overcharge-service.js` | Server-side expected amount + model |
| `backend/docs/OVERCHARGE.md` | Method and defence for a panel |
| `tool/live_overcharge_probe_test.dart` | Real-network proof of the AI path |

## Appendix C — Glossary

| Term | Meaning |
| --- | --- |
| **Instrument** | The legal document that fixes fares (ordinance, posting, national guide) |
| **Row** | One printed origin–destination fare in the tricycle table |
| **Basis rows** | The row numbers the receipt's amount is rebuilt from |
| **Spoke** | A barangay/label priced from Poblacion or the Terminal |
| **Hub link** | The printed ₱9 Poblacion ↔ Terminal row |
| **Composition** | A sum of printed rows for a pair the matrix does not print directly |
| **Pakyaw** | Direct hire of the whole vehicle; priced by agreement |
| **Declared place** | A printed label the rider chooses when GPS resolves only its barangay |
| **Evidence packet** | The JSON of route, time and place facts handed to the model |
| **Narrative guard** | `validateExplanation`: the check that rejects invented numbers or statuses |
| **Verdict** | `compliant`, `overcharged`, `undercharged`, `not_covered`, `contract` |
| **Trail** | The recorded breadcrumb path |
| **Reference route** | Mapbox's shortest driving route between the first and last breadcrumb |
| **On-road share** | Share of trail samples within 150 m of the reference geometry |
