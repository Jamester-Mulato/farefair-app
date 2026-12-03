# The Ultimate Feature — Evidence-Bound Fare Analysis

> **What this document is.** A standalone specification and concept map of the one feature that
> makes FareFair more than a fare calculator: the receipt's **Analyze this ride** layer, which
> compares a recorded ride with the shortest road route, reconstructs the printed fare, and uses a
> language model only to explain what the deterministic engine has already decided.
>
> **Parent document:** [`FAREFAIR_CONTEXT_AND_CONCEPT_MAP.md`](FAREFAIR_CONTEXT_AND_CONCEPT_MAP.md) ·
> **Status:** working release, 3 November 2026 · model `nvidia/nemotron-3-ultra-550b-a55b` ·
> live probe passed (21.3 s, 4 tool calls) · 197 Flutter tests + 94 backend tests.

---

## 1. The idea in one paragraph

Most "AI fare checkers" ask a model a question and trust the answer. FareFair does the opposite.
It first reconstructs the **legally printed fare** from the ordinance row, records the **actual
ride**, fetches the **shortest road path** between the recorded endpoints, and computes a verdict
with pure arithmetic on the device. Only then does it ask a model to explain that verdict, and it
gives the model a closed evidence packet, seven read-only tools and a numeric guard that rejects
any sentence containing a number the packet does not contain. The model is the **last** layer, not
the first. That inversion is the feature.

---

## 2. Why an ordinary AI fare checker fails

There are four ways this kind of feature usually becomes indefensible.

| Failure | What it looks like | FareFair's answer |
| --- | --- | --- |
| **Hallucinated money** | The model writes "₱45 is the correct fare" for a row that prints ₱40 | The amount is computed before the call; the narrative is rejected if it contains a number outside the packet |
| **Circular ground truth** | The app compares the payment with its own earlier estimate, so an estimator bug looks like an overcharge | `expectedForTrip` re-reads the printed row numbers and rebuilds the amount; it never reuses `exact_fare` |
| **A receipt without a ride** | Start and stop produce a fare for any pair, then the app accuses a driver | The evidence gate refuses a verdict without 4 breadcrumbs, 20 m of movement and 40 % route coverage |
| **Model overrides the law** | The model "decides" the fare is unfair or applies a rate the instrument never printed | The model has no write tools, cannot change the status, and can only name a hypothesis that was already generated |

FareFair's design is a direct response to those four failure modes. Everything below exists to
keep them from happening.

---

## 3. Three layers, one direction

```
┌─────────────────────────────────────────────────────────────────────┐
│  LAYER 3 — NARRATIVE                                                │
│  NVIDIA NIM · 7 read-only tools · JSON prose                        │
│  May re-word, rank and connect. May not price, judge or invent.     │
└───────────────────────────────▲─────────────────────────────────────┘
                                │ evidence packet + computed verdict
┌───────────────────────────────┴─────────────────────────────────────┐
│  LAYER 2 — EVIDENCE                                                 │
│  Mapbox shortest route · deviation stats · time · places            │
│  trip_route_reference.dart · trip_evidence.dart                     │
└───────────────────────────────▲─────────────────────────────────────┘
                                │ recorded trail + fare rows
┌───────────────────────────────┴─────────────────────────────────────┐
│  LAYER 1 — DETERMINISTIC CORE                                       │
│  Expected amount · status · severity · hypotheses · gate            │
│  overcharge_check.dart · fare_overcharge.dart · trip_analysis.dart  │
└─────────────────────────────────────────────────────────────────────┘
```

Data flows **upward only**. No layer below ever reads a model output. The verdict on screen is the
same whether the provider is reachable or not.

---

## 4. The full pipeline

```
                         ┌──────────────────────────────┐
                         │ 1. EVIDENCE GATE             │
                         │ 4 breadcrumbs · 20 m · 40 %  │
                         └──────────────┬───────────────┘
                                        │ pass
                                        ▼
                         ┌──────────────────────────────┐
                         │ 2. EXPECTED AMOUNT           │
                         │ fareRows → printed row sum   │
                         │ × discount × passengers      │
                         └──────────────┬───────────────┘
                                        │
                                        ▼
                         ┌──────────────────────────────┐
                         │ 3. VERDICT                   │
                         │ compliant / overcharged /    │
                         │ undercharged / not_covered / │
                         │ contract + severity + causes │
                         └──────────────┬───────────────┘
                                        │
             ┌──────────────────────────┼──────────────────────────┐
             │                          │                          │
             ▼                          ▼                          ▼
  ┌────────────────────┐    ┌────────────────────┐    ┌────────────────────┐
  │ 4. ROUTE REFERENCE │    │ 5. TIME CONTEXT    │    │ 6. PLACE CONTEXT   │
  │ Mapbox shortest    │    │ local clock        │    │ pickup/drop labels │
  │ alternatives=true  │    │ weekday · day part │    │ coordinates · gaps │
  └─────────┬──────────┘    └─────────┬──────────┘    └─────────┬──────────┘
            └──────────────────────────┼──────────────────────────┘
                                       ▼
                         ┌──────────────────────────────┐
                         │ 7. EVIDENCE PACKET           │
                         │ route + time + places        │
                         │ + allowed numbers            │
                         └──────────────┬───────────────┘
                                        │
                                        ▼
                         ┌──────────────────────────────┐
                         │ 8. MODEL LOOP (optional)     │
                         │ 6 rounds · 12 calls · 240 s  │
                         │ 7 read-only tools            │
                         └──────────────┬───────────────┘
                                        │ JSON narrative
                                        ▼
                         ┌──────────────────────────────┐
                         │ 9. NARRATIVE GUARD           │
                         │ numbers · status · causes    │
                         └──────────────┬───────────────┘
                                        │
                         ┌──────────────┴───────────────┐
                         │ accept                       │ reject
                         ▼                              ▼
              ┌────────────────────┐        ┌────────────────────────┐
              │ model prose        │        │ deterministic prose    │
              │ + tool trace       │        │ + reason for rejection │
              └────────────────────┘        └────────────────────────┘
```

The rider sees the verdict and the deterministic route/time reading **immediately**. The model's
wording replaces the reading only if it arrives and passes the guard.

---

## 5. Stage 1 — The evidence gate

**File:** `lib/services/overcharge_check.dart`

A receipt is not a ride. The gate reuses the trail rules from `analyzeTripRecord`:

| Condition | Result |
| --- | --- |
| Fewer than 4 breadcrumbs | No verdict; explains that a start-and-stop receipt is not evidence |
| Trail moves 20 m or less | No verdict; explains that no ride was recorded |
| Trail covers less than 40 % of the priced route (when the route is ≥ 1 km) | No verdict; explains that the trail does not support the fare |

Why 40 %? A GPS trail can lose the beginning or end of a ride under a roof, in a pocket, or after a
signal gap. Forty percent is low enough to tolerate a partial trail but high enough to reject a
receipt that was made without moving. The threshold is deliberately generous in favour of the
driver, because a false overcharge is worse than a missed one.

The gate runs **before** the receipt's paid field is offered. If it fails, the UI shows a card
explaining why, not a disabled button with no reason. (The separate analysis window, opened from
the receipt, has its own paid field that does not re-run the gate; that is a known hardening item,
listed in §19.)

---

## 6. Stage 2 — Rebuilding the expected amount

**Files:** `lib/services/overcharge_check.dart` · `lib/services/fare_matrix_selector.dart`

The receipt stores the **row numbers** that produced its amount. The check does not trust the
amount the app displayed. It does this:

```
trip.fareRows
  → look up each FareRoute in the bundled pack
  → sum regular fares
  → sum discounted fares
  → choose discounted when the rider selected a discount
  → multiply by passenger count
  → OverchargeExpected { amount, unitFare, rowNumbers, ... }
```

Consequences:

- A bug in the app's distance estimate cannot create an overcharge.
- A composed 2- or 3-ride total is rebuilt from all of its rows, not from a single row.
- If the pack changed under the saved trip, the row lookup can fail; then the result is
  `not_covered`, never a guessed amount.
- A pakyaw returns `null`, so the verdict is `contract`, not an accusation.

The result is the **ground truth for the study**: the ordinance, recomputed.

---

## 7. Stage 3 — The verdict and its causes

**File:** `lib/services/fare_overcharge.dart` (mirrored by `backend/src/lib/overcharge.js`)

### 7.1 Five statuses

| Status | Meaning | What the app may claim |
| --- | --- | --- |
| `compliant` | Payment within tolerance of the printed total | The fare matches |
| `overcharged` | Payment above the total by more than tolerance | The payment exceeds the printed fare |
| `undercharged` | Payment below the total by more than tolerance | The payment falls short |
| `not_covered` | No printed row covers the pair | Nothing about the amount |
| `contract` | Pakyaw / direct hire | Nothing about the amount; priced by agreement |

`not_covered` and `contract` are **never** counted as overcharges. This is the single most
important classification rule in the project.

### 7.2 Tolerance and severity

- **Tolerance:** ₱1.00 coin-rounding allowance by default. A ₱1 gap on a ₱9 minimum is not an
  overcharge. The backend can read the active policy's leeway; the app currently passes the ₱1
  default.
- **Severity**, only for overcharges:
  - `minor` — gap ≤ ₱5 or ≤ 10 %
  - `moderate` — gap ≤ ₱20 or ≤ 25 %
  - `serious` — anything larger
- Severity is descriptive; it never changes the status.

### 7.3 Thirteen hypothesis codes

The engine produces ranked, evidenced statements about the **table**, not about the driver's
intent.

| Code | Evidence | Real example |
| --- | --- | --- |
| `matched_other_row` | Paid amount equals another printed fare | Bugho ₱40, paid ₱50 = Puting Bato Centro |
| `matched_adjacent_sitio` | …and the matching row is in the same barangay | Bugho ₱40, paid ₱35 = Dal-As / Bung-Aw |
| `matched_unit_row` | Paid ÷ passengers equals another row's fare | Charged the Calamba rate per head |
| `hub_link_added` | Paid = row + the Poblacion ↔ Terminal ₱9 link | Bay-ang ₱20 + ₱9 = ₱29 |
| `composed_as_single_hire` | Paid = row + a second printed row | Bugho ₱40 + Caasinan ₱15 = ₱55 |
| `discount_missed` | Paid = the undiscounted total | ₱40 charged where the student fare is ₱32 |
| `per_passenger_double` | Paid = total × passengers | A group total multiplied by the head count |
| `solo_double` | Paid = 2 × fare for one passenger | ₱80 for a ₱40 row |
| `rounded_up` | Small gap landing on a round amount | ₱40 → ₱45 |
| `surcharge_added` | Gap matches no printed row | ₱40 → ₱47 |
| `unlisted_place` | No row exists for the pair | Any pair outside the 66 rows |
| `contract_hire` | Direct hire | Pakyaw outside the table |
| `unexplained` | No rule matched | A gap the table cannot explain |

Two conventions keep the hypotheses honest:

- **`solo_double` is named and denied in the same breath.** The "special/solo trip = two passenger
  fares" clause belongs to Cabanatuan City, not Cabadbaran. The doubling is a practice, not a rule.
- **A hypothesis is a statement about the table.** "₱50 is the Puting Bato Centro fare" is a fact.
  "The driver overcharged on purpose" is not in the data.

When several rows print the same amount, the hypothesis names up to three of them rather than
picking one arbitrarily. The table reuses round numbers, so a single "matching row" would be
false precision.

---

## 8. Stage 4 — The shortest road route

**File:** `lib/services/trip_route_reference.dart`

The route reference does **not** use the place labels. It uses the first and last breadcrumb — the
actual start and end of the recorded GPS trail.

```
GET https://api.mapbox.com/directions/v5/mapbox/driving/{lng},{lat};{lng},{lat}
    ?geometries=geojson
    &overview=full
    &steps=false
    &alternatives=true
    &access_token={public token}
```

`alternatives=true` makes the router return the fastest line plus plausible alternatives. The
parser keeps the **shortest by distance**, which is the closest thing the driving profile has to
"the shortest path between these two points". The source string records how many alternatives were
considered.

### 8.1 What is computed

| Statistic | Meaning |
| --- | --- |
| `actualKm` | Recorded ride distance |
| `referenceKm` | Shortest road route distance |
| `straightKm` | Great-circle distance between the trail ends |
| `extraKm`, `extraRatio` | Recorded minus reference, in km and percent |
| `deviationKm` | Mean point-to-segment distance from the trail to the road |
| `maxDeviationKm` | The farthest excursion |
| `deviationAtFraction` | Where that excursion happens (0 = pickup, 1 = drop-off) |
| `onRouteShare` | Share of trail samples within 150 m of the road |
| `startGapKm` / `endGapKm` | Distance from each trail end to the route's ends |
| `trailMinutes` | Recorded duration |
| `durationRatio` | Recorded time ÷ router time |

Deviation is **point-to-segment**, not point-to-vertex, so a straight road with few vertices is not
reported as a detour. The trail is sampled to at most ~48 points, enough to find the worst
excursion without an O(n²) walk over every breadcrumb and every road vertex.

### 8.2 Classification

| Ratio (recorded ÷ reference) | Class | Reading |
| --- | --- | --- |
| ≤ 1.10 | `matches` | Close to the road route |
| 1.10 – 1.35 | `longer` | Detour, stop, or slower way round |
| > 1.35 | `muchLonger` | Check whether the ride went where the fare says |
| < 0.75 | `shorter` | Incomplete trail, not a shortcut |
| no route | `unknown` | Only the recorded distance is shown |

The route is **diagnostic only**. It never changes a fare. If Mapbox is unreachable, the screen
says so and still analyzes what it has.

### 8.3 Why the shortest path matters

The fare table prices a pair of places, not a road. A driver who takes a longer path is not
automatically overcharging: traffic, one-way streets and drop-off order change the path. What the
shortest path gives the analysis is a **baseline for the trail**: if the recorded ride is 15 %
shorter than the shortest road route, the likely explanation is a partial trail, not a discount.
If it is 60 % longer, the likely explanation is a detour or a very different route. The model can
then say which pattern the evidence supports.

---

## 9. Stage 5 — The evidence packet

**File:** `lib/services/trip_evidence.dart`

The model never receives a blank page. It receives this JSON, plus the already-computed fare
result:

```json
{
  "route": {
    "recordedKm": 5.81,
    "roadRouteKm": 6.85,
    "roadRouteMinutes": 18,
    "roadRouteKind": "shortest driving route between the recorded pickup and drop-off points",
    "straightLineKm": 4.1,
    "differenceKm": -1.04,
    "differencePercent": -15,
    "meanDeviationM": 533,
    "maxDeviationM": 1185,
    "farthestPointPercent": 50,
    "onRouteSharePercent": 40,
    "onRouteThresholdM": 150,
    "pickupGapM": 46,
    "dropoffGapM": 3,
    "recordedMinutes": 9,
    "durationRatio": 0.5,
    "reading": "Recorded 5.81 km against a 6.85 km shortest road route ...",
    "averageSpeedKph": 38.7,
    "referenceSource": "Mapbox Directions (driving)"
  },
  "time": {
    "recordedAt": "2026-11-02T20:30:00.000",
    "localTime": "20:30",
    "localHour": 20,
    "localMinute": 30,
    "dayOfWeek": "Monday",
    "dayPart": "evening",
    "isWeekend": false
  },
  "places": {
    "pickup":  { "label": "Poblacion", "lat": 8.9836, "lng": 125.5344 },
    "dropoff": { "label": "Bugho, Bay-Ang", "lat": 9.0200, "lng": 125.5250 }
  }
}
```

Three properties matter:

1. **The packet is generated from the same facts the screen shows.** The model cannot describe a
   route the rider cannot see.
2. **Every numeric leaf is collected into `TripEvidence.numbers`.** Those numbers are added to the
   narrative guard's allowed set.
3. **The packet includes a deterministic `reading`.** Even if the model never answers, the screen
   can print a precise paragraph about the route.

The packet is built by `buildTripEvidence`, not by the model and not by the UI.

---

## 10. Stage 6 — The tool loop

**File:** `lib/services/overcharge_agent.dart`

### 10.1 Provider configuration

| Setting | Value |
| --- | --- |
| Provider | NVIDIA NIM |
| Base URL | `https://integrate.api.nvidia.com/v1` |
| Model | `nvidia/nemotron-3-ultra-550b-a55b` |
| Temperature | 0.2 |
| Max output tokens | 1,200 |
| Tool rounds | 6 |
| Tool calls | 12 |
| Timeout | 240 s |
| Reasoning trace | `chat_template_kwargs: { thinking: false }` |
| `tool_choice` | omitted |

Two provider quirks are handled deliberately:

- **`tool_choice` is omitted.** Sending `"auto"` explicitly makes the NVIDIA gateway answer 503 as
  soon as the model decides to call a tool. Omitting it lets the provider default to auto.
- **`thinking: false`.** Without it, one evidence round costs ~60 s; with it, ~6 s. The 550B model
  can still spend 90–180 s on a long narrative under load; the live probe returned a complete
  reading in 21.3 s.

The key is a build-time `--dart-define` read from `.secrets/nvidia_key.txt` (git-ignored). It is
never written into source. Without the key, the app runs rules-only and never touches the network.

### 10.2 The seven read-only tools

| Tool | Input | What it returns |
| --- | --- | --- |
| `list_published_rows` | optional `contains` text | Every printed row, optionally filtered by origin/destination |
| `find_rows_with_fare` | `amount` | Every row whose regular or discounted column equals that amount |
| `get_trip_assessment` | — | The computed verdict, expected amount, payment, difference, tolerance, row numbers |
| `get_ranked_hypotheses` | — | The rule-derived causes, evidence and the rows that print the paid amount |
| `get_instrument_provenance` | — | Ordinance, effective date, provisional status, excluded instruments, scope |
| `get_route_evidence` | — | The route section of the evidence packet |
| `get_time_context` | — | The time section + pickup/drop-off labels and coordinates |

Every tool is dispatched by `_runTool`, which returns a plain map. Unknown names return an error
the model can read and correct, rather than throwing and losing the round.

The tools are **read-only**. There is no tool to set an amount, change a status, add a row, or
write a hypothesis. The model's only write action is its JSON answer.

### 10.3 Loop behaviour

```
system prompt
  + opening message (trip, expected, paid, hypotheses, evidence packet)
  → model
      ├─ tool_calls?  → run tools → append results → model (up to 6 rounds / 12 calls)
      └─ content?     → parse JSON → validate → return
```

If the model returns no answer, non-JSON, or keeps calling tools past the budget, the agent
returns the deterministic reading with a note explaining why. A rejection is not an error: the
rider still gets a complete analysis.

---

## 11. Stage 7 — The narrative contract

### 11.1 The prompt in four questions

The system prompt is explicit about the job and the limits. The model must answer, in order:

1. **Fare** — what the printed row requires, what was paid, and the exact gap.
2. **Route** — what the shortest driving route between the recorded pickup and drop-off is, how
   the trail compares (longer/shorter, mean and maximum deviation, where the maximum falls, how
   much stays on the road), and whether the pattern looks like a detour, a one-way system, an
   ordinary stop, or an incomplete trail.
3. **Time** — what the local hour, weekday and day part mean for this ride, including traffic and
   visibility. It must say plainly when the matrix prints no night, weekend or peak surcharge.
4. **Pickup place** — what the recorded pickup label and coordinates say, whether the first fix
   sits on the road route, and whether the drop-off lines up with the end.

Then it must say which fact, if any, actually explains the gap, and which fact does not change the
reading.

Hard rules in the prompt:

- The tools and the opening packet are the only source of truth.
- Never re-price the trip; the expected amount is already computed.
- Never state a number that is not already in the tool results or the packet.
- Explain only the hypotheses given; do not invent a cause.
- Do not decide whether the driver broke a law; do not speculate about intent.
- Write for a Filipino commuter: short sentences, no jargon, no legalese.
- Reply with a single JSON object and nothing else.

### 11.2 The required shape

```json
{
  "headline": "one sentence, at most 180 characters",
  "explanation": "six to ten sentences",
  "routeReading": "two to four sentences, or \"\"",
  "timeReading": "one to three sentences, or \"\"",
  "mostLikely": "one of the proposed hypothesis codes, or \"none\"",
  "reasoning": ["up to five short bullets"],
  "whatToCheck": ["up to four verifiable steps"]
}
```

`routeReading` and `timeReading` are optional in the sense that the model may return `""`, but the
screen still fills them from the deterministic evidence. That is why the analysis never looks
empty.

---

## 12. Stage 8 — The narrative guard

**Function:** `validateExplanation` in `lib/services/fare_overcharge.dart`

The guard runs on the parsed JSON before anything reaches the screen. It rejects the whole
response if any of these hold:

| Check | Rule |
| --- | --- |
| Headline | Must be present, non-empty, ≤ 200 characters |
| Explanation | Must be present, non-empty, ≤ 2,400 characters |
| `mostLikely` | Must be one of the proposed hypothesis codes, or `none` |
| Numbers | Every number in the headline, explanation, reasoning, checks and readings must exist in the fare record or the evidence packet, within ±0.51 |
| `verdict` | If present, must equal the computed status |
| Lists | Reasoning ≤ 5 items × 240 chars; checks ≤ 4 items × 200 chars |

The ±0.51 tolerance exists because the model rounds. It is not a loophole for a different fare: a
₱45 claim against a ₱40 row is still 5 away, and is rejected. The expected row numbers and the
numbers printed inside row labels are allowed so the model can cite "row 6" or "Poblacion 4"
without the guard treating them as amounts; a row number that was not part of the evidence is not
automatically allowed.

If the guard rejects, the result carries the reason (first three problems) and the UI shows the
deterministic reading with a small note. The rider is never left with a blank panel or a silently
different verdict.

### 12.1 What the model can and cannot do

| Action | Allowed? |
| --- | --- |
| Re-word the computed verdict | Yes |
| Rank the proposed causes | Yes |
| Quote any number in the packet | Yes |
| Cite a printed row number | Yes |
| Add a cause that was not proposed | No |
| Change `overcharged` to `compliant` | No |
| State a fare that is not in the packet | No |
| Decide that the driver broke a law | No |
| Add a night/weekend surcharge | No |
| Set the amount on the receipt | No |
| Remove the evidence gate | No |

---

## 13. Stage 9 — Deterministic prose and fallback

**Files:** `lib/services/trip_evidence.dart` · `lib/services/fare_overcharge.dart`

Two paragraphs are written by the app itself, not by the model:

- **`routeReading`** — "From Poblacion to Bugho, Bay-Ang. The shortest road route between the
  recorded pickup and drop-off is 6.85 km and 18 min; the ride recorded 5.81 km, 15 % shorter.
  40 % of the trail stays within 150 m of that road, 533 m off it on average and 1,185 m at its
  farthest, around 50 % of the ride. The first breadcrumb is 46 m from the start of the road route,
  and the last is 3 m from its end."
- **`timeReading`** — "The ride began at 20:30 on a Monday, in the evening. The clock is context,
  not a fare input: no printed row in this matrix charges a night, weekend or peak-hour surcharge,
  so the hour matters only through the traffic and the visibility of the ride."

`withTripEvidence` fills these two fields into any baseline explanation when the model did not
supply them. It touches nothing else: the verdict, amounts, statuses and hypotheses stay exactly
as computed.

This is the feature's safety net for the two measured panels:

- Provider unreachable → road and time panels still render, written by the app.
- Provider timeout → same.
- Narrative rejected → the reason is shown, with a retry.
- No key built in → the screen says the model is not configured.

The **reading card itself is never filled by the app**. If the model cannot answer, the card shows
"No reading" and a retry action rather than prose the app wrote in the model's place. The route and
time panels are labelled "Measured by the app" whenever they fall back, so a measurement is never
mistaken for an analysis.

---

## 14. The screen

**File:** `lib/screens/trip_analysis_screen.dart`

The analysis lives on the **fare receipt**, after the ride is recorded — not in the live recording
screen. Stopping a trip offers only **Continue Riding** and **Finalize Receipt**. The receipt then
carries the entry:

- **"Read this ride back"** when there is no overcharge verdict.
- **"Analyze this ride"**, filled and error-coloured, when the verdict is `overcharged`.

The window contains:

| Panel | Content |
| --- | --- |
| Maps | Two live Mapbox panels on one shared camera: the recorded breadcrumbs on the left, the shortest road route on the right. Both are fitted to the union of the two geometries, so a bend in one sits at the same place in the other. Under `flutter test` there is no platform view, so the panels fall back to the schematic painter. |
| Ends | First and last breadcrumb, place label and coordinates |
| Distance | Recorded, road route, straight line, difference, mean/farthest deviation, where the farthest falls, on-road share, end gaps, recorded time, router time |
| Trail check | On-device findings: GPS gaps, sparse trail, detour, speed, zero duration |
| Analyze | Paid field, verdict, explanation, **The route**, **The time**, evidence bullets, what to check |

The paid field is prefilled from the receipt and remains editable. Nothing on the screen is
editable except that amount. There is no "analyze" button: typing a valid amount starts the
reading by itself, and changing it recomputes the verdict and asks the model again.

The page unfolds in order rather than appearing at once: the verdict card, then the chain of
evidence, then the reading shell, then the route and time panels, then the trail check, and finally
the cause and the checklist once the model's answer has been accepted.

---

## 15. Concept map

```
                              ┌─────────────────────────────┐
                              │     RECORDED TRIP           │
                              │ trail · duration · places   │
                              │ passengers · discount       │
                              └──────────────┬──────────────┘
                                             │
             ┌───────────────────────────────┼───────────────────────────────┐
             │                               │                               │
             ▼                               ▼                               ▼
  ┌────────────────────┐        ┌────────────────────────┐        ┌────────────────────┐
  │ EVIDENCE GATE      │        │ EXPECTED AMOUNT        │        │ ROUTE REFERENCE    │
  │ 4 pts · 20 m · 40% │        │ fareRows → printed sum │        │ Mapbox shortest    │
  └─────────┬──────────┘        │ × discount × heads     │        │ alternatives=true  │
            │                   └───────────┬────────────┘        └─────────┬──────────┘
            │ pass                          │                               │
            └───────────────────────────────┼───────────────────────────────┘
                                            ▼
                              ┌─────────────────────────────┐
                              │   DETERMINISTIC VERDICT     │
                              │ status · severity · causes  │
                              │ allowed numbers             │
                              └──────────────┬──────────────┘
                                             │
                                             ▼
                              ┌─────────────────────────────┐
                              │     EVIDENCE PACKET         │
                              │ route · time · places       │
                              │ + baseline readings         │
                              └──────────────┬──────────────┘
                                             │
                              ┌──────────────┴──────────────┐
                              │                             │
                              ▼                             ▼
                 ┌────────────────────────┐     ┌────────────────────────┐
                 │  NVIDIA NIM TOOL LOOP  │     │  DETERMINISTIC PROSE   │
                 │  7 tools · 6 rounds    │     │  routeReading          │
                 │  12 calls · 240 s      │     │  timeReading           │
                 └───────────┬────────────┘     └───────────┬────────────┘
                             │ JSON                         │
                             ▼                              │
                 ┌────────────────────────┐                 │
                 │  NARRATIVE GUARD       │                 │
                 │ numbers · status       │                 │
                 │ hypothesis codes       │                 │
                 └───────────┬────────────┘                 │
                             │                              │
                    accept ──┴── reject ─────────────────────┤
                             │                              │
                             ▼                              ▼
                 ┌─────────────────────────────────────────────────┐
                 │              ANALYSIS SCREEN                    │
                 │  map · ends · distance table · trail check      │
                 │  verdict · explanation · route · time · checks  │
                 └─────────────────────────────────────────────────┘
```

---

## 16. Provider profile and operational reality

| Property | Value |
| --- | --- |
| Provider | NVIDIA NIM (OpenAI-compatible) |
| Model | `nvidia/nemotron-3-ultra-550b-a55b` |
| Route fetch | Mapbox Directions, ~0.7–1 s on a good connection |
| Evidence round | ~5–15 s with `thinking: false` |
| Full narrative | ~20–180 s depending on length and load |
| Failure mode | Timeout / socket / HTTP → deterministic reading |
| Key storage | `.secrets/nvidia_key.txt`, passed as `--dart-define` |
| App without key | Rules-only; no network call |

The live probe (`tool/live_overcharge_probe_test.dart`) is the acceptance test. It performs a real
Mapbox fetch, builds the real evidence packet, calls the real provider, and prints:

```
ROUTE_FETCH_MS=756
ROUTE_KM=6.851474
ROUTE_MINUTES=17.532716
ROUTE_SOURCE=Mapbox Directions (driving)
FROM_MODEL=true
LATENCY_MS=21323
TOOL_TRACE=find_rows_with_fare,get_ranked_hypotheses,get_route_evidence,get_time_context
MOST_LIKELY=matched_other_row
```

The run also proves the four-question contract: the `ROUTE_READING` names the 6.85 km shortest
route and the 15 % shortfall, the `TIME_READING` names the evening and says the matrix prints no
surcharge, and the explanation names the pickup gap and drop-off gap.

---

## 17. Security and privacy

| Concern | Mitigation |
| --- | --- |
| API key in source | Build-time define from a git-ignored file; never committed |
| Key in logs | The agent does not log headers; release builds print no logcat |
| Location privacy | Only the first/last coordinates and aggregate stats are sent, not the full trail |
| Prompt injection from tool data | Tools return fixed JSON from the bundled pack; no user text is executed |
| Model writing a fare | No write tools; guard rejects any number outside the packet |
| Model changing a verdict | `verdict` must equal the computed status |
| Malicious provider response | Strict JSON parse; unknown fields ignored; validation before display |
| Offline use | All pricing and verdicts run on-device; the AI layer is optional |

One honest caveat: the recorded pickup/drop-off coordinates **are** sent to Mapbox and NVIDIA. The
app should say so in its privacy note. The full breadcrumb trail is not sent; only the endpoints
and aggregate comparison stats.

---

## 18. Evaluation and proof

### 18.1 What is tested

| Layer | Tests |
| --- | --- |
| Route parsing and comparison | 17 tests: alternatives, geometry, deviation, classification, timeouts |
| Evidence packet | Route/time numbers, allowed-number set, no-route case |
| Analysis screen | Renders without a model, route/time paragraphs, verdict, paid field |
| Overcharge engine | 23 backend + matching Dart tests: statuses, severity, hypotheses, guard |
| Agent | Prompt shape, tool dispatch, rejection paths, outage fallback |
| Live path | Real Mapbox + real NVIDIA probe |

### 18.2 What the live probe proved

- The route fetch is independent of the model and completes in under a second.
- The model calls the right tools without being told which ones.
- The returned narrative cites the shortest route, the deviation, the hour and the pickup gap.
- The narrative passes the number guard.
- `FROM_MODEL=true` means the prose really came from the provider, not the fallback.

### 18.3 What is not proven yet

- **Real-world puck smoothness** needs a real ride; phone fused GPS ignores ADB mock providers.
- **Place precision** for the 50 barangay-level labels is a known floor, not a solved problem.
- **The HTTP overcharge endpoint** has no trail gate; a batch run must filter on breadcrumb count.
- **Model consistency** at temperature 0.2 is not deterministic; the verdict is, the prose is not.
- **Cost and rate limits** for the 550B model at study scale are not yet measured.

---

## 19. Limits, stated plainly

1. **`paid` is self-reported.** The system knows what the rider says they handed over. A false
   report produces a false verdict; the study must disclose this.
2. **A receipt is not a ride.** The gate reduces the risk but cannot prove the rider was on the
   vehicle.
3. **The instrument is time-bound.** S.C.O. 2020-012's sunset clause could revive C.O. 2009-17.
   The build cites the 17 July 2026 posting as operative and excludes the voided 2026-011 and the
   never-posted board matrix.
4. **Direct hires are outside the comparison.** Pakyaw has no printed ceiling.
5. **Multi-ride trips are sums, not single fares.** A composed total is labeled as 2 or 3 rides.
6. **The shortest road route is a baseline, not a judgment.** A longer path can be legitimate.
7. **The model can still be wrong in tone.** The guard protects numbers and statuses, not
   interpretation. That is why the deterministic reading is always available.
8. **The guard's ±0.51 tolerance** means a nearby figure can slip through as wording. It cannot
   change the verdict, and it cannot introduce a figure far from the evidence.
9. **The analysis window's paid field is not gated.** The receipt's overcharge card refuses a
   verdict without a real trail, but the analysis window opened from the receipt can still accept
   an amount and recompute the verdict. Re-running `overchargeEvidenceFor` inside that window is the
   next hardening step.

---

## 20. Why this is the ultimate feature

A fare calculator answers "how much?" A fare **analysis** answers:

- What does the law print for this ride?
- Did the ride go where the fare says it went?
- Was the payment above, below or within the printed amount?
- If it was wrong, which table fact explains it?
- What can the rider verify?

FareFair's AI layer is the only part that can speak to all five in plain language, and it does so
without being trusted with any of the numbers. The deterministic engine owns the truth. The
evidence layer owns the context. The model owns the prose. That separation is what makes the
feature defensible in front of a rider, a driver, an LGU officer or a panel — and it is why the
feature is more than "an LLM in a fare app".

---

## Appendix A — Files that make the feature

| File | Responsibility |
| --- | --- |
| `lib/services/overcharge_check.dart` | Evidence gate, expected amount, trip → result |
| `lib/services/fare_overcharge.dart` | Pure status/severity/hypotheses, narrative guard, baseline prose |
| `lib/services/trip_analysis.dart` | Deterministic trail findings |
| `lib/services/trip_route_reference.dart` | Mapbox shortest route, deviation stats, route reading |
| `lib/services/trip_evidence.dart` | Evidence packet, allowed numbers, deterministic route/time prose |
| `lib/services/overcharge_agent.dart` | NVIDIA loop, seven tools, prompt, fallback |
| `lib/screens/trip_analysis_screen.dart` | The analysis window |
| `lib/widgets/route_comparison_map.dart` | Trail vs shortest route |
| `lib/widgets/overcharge_check_card.dart` | Paid field and verdict on the receipt |
| `backend/src/lib/overcharge.js` | Server-side mirror of the verdict engine |
| `backend/src/services/overcharge-service.js` | Server-side expected amount + model |
| `backend/docs/OVERCHARGE.md` | Method, defence, paper paragraph |
| `tool/live_overcharge_probe_test.dart` | Real-network proof |

## Appendix B — A walk through one real analysis

1. Rider records Poblacion → Bugho, Bay-Ang, 5.81 km, 9 minutes, one passenger, 20:30 on a Monday.
2. Receipt shows ₱40 from row 6, `Poblacion or Terminal → Bugho, Bay-Ang`.
3. Rider enters ₱50.
4. Evidence gate passes (the trail has enough points and coverage).
5. Expected amount is rebuilt: row 6 regular ₱40 × 1 passenger = ₱40.
6. Verdict: `overcharged`, ₱10, 25 %, `moderate`.
7. Hypothesis: `matched_other_row` — ₱50 is printed for Malico, Calamba (row 13) and Puting Bato
   Centro (row 56), among others.
8. Mapbox returns 6.85 km / 17.5 min; the trail is 15 % shorter, mean deviation 533 m, max 1,185 m
   at 50 %, 40 % on-road; pickup gap 46 m, drop-off gap 3 m.
9. The model receives the packet and calls `find_rows_with_fare`, `get_ranked_hypotheses`,
   `get_route_evidence`, `get_time_context`.
10. It answers: the ₱50 matches other destinations; the trail looks incomplete rather than a
    detour; the hour carries no surcharge; the endpoints line up with the printed pair.
11. The guard accepts the narrative because every number is in the packet and `mostLikely` is a
    proposed code.
12. The screen shows the verdict, the shortest route, the deviation table, the route reading, the
    time reading and what the rider can check.
