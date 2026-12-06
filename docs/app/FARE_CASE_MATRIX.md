# FareFair — Fare Case Matrix

**Companion:** the engine rules, authority model, permitted path space and
phase plan live in `docs/app/FARE_ORCHESTRATION_v2.md`. This file is the case
list; that file is the contract.

**Purpose.** Enumerate every endpoint topology the fare engine can encounter
for a Cabadbaran tricycle trip, state how each is priced today, and list the
cases where the outcome is a policy decision rather than a printed row.

**Repo:** Flutter app + Node API (`lib/`, `assets/`, `backend/`).

**Scope:** Cabadbaran City tricycle only. One matrix per audience. No other
vehicles, no intercity, no pakyaw UI.

---

## 0. Facts the engine must never contradict

### 0.1 Two tables, one per audience

| Audience | Instrument | Rows | Minimum | Discount | Tail |
| --- | --- | --- | --- | --- | --- |
| LGU personnel | Special City Ordinance No. 2020-012 | 66 | ₱9.00 | ₱7.20 (20% statutory) | none — closed table |
| Commuter | CTFRB board matrix, 24 September 2026 | 68 | ₱13.00 | ₱11.00 (printed, 15.38%) | +₱2.00/km beyond Poblacion |

Data files:
- `assets/data/agusan_del_norte_fares.json` → `routes` (66, LGU),
  `driverRoutes` (68, Commuter), `fareMatrix`, `driverMatrix`.
- `assets/data/cabadbaran_places.json` → 31 barangays, 55 printed places
  (cluster `poblacion` covers the 12 Poblacion barangays).
- `lib/services/fare_matrix_selector.dart` → selection logic.
- `lib/services/overcharge_check.dart` → expected amount + verdict.
- `backend/src/lib/overcharge.js` → server-side twin (must match).

**Rule:** the audience is taken from the receipt's `fareBasis`
(`CTFRB…` → Commuter, `S.C.O…` → LGU). A receipt without a basis is
**unassessable**, never guessed from the current picker.

### 0.2 Printed origins

Only four origins exist: `Anywhere in Poblacion`, `Poblacion`,
`Poblacion or Terminal`, `Land Transport Terminal`, plus row 14 `CALAMBA`.

Every row is bidirectional (`bidirectional: true` on all 66 and all 68 rows),
except that a row printed from one hub does **not** create a departure from
the other hub. Example: `Terminal → Mahaba Centro` is reversible as
`Mahaba → Terminal`, not as `Poblacion → Mahaba`.

### 0.3 Special rows

- **Origin-split destinations (4), different price per hub:**
  Mabini Plains, Mabini VCDU, Cabadbaran District Hospital (Tolosa),
  Catholic Cemetery (Poblacion 4).
  LGU: ₱10 from both hubs for all four.
  Commuter: Plains ₱17 Poblacion / ₱13 Terminal; VCDU ₱20 / ₱15;
  Hospital ₱13 / ₱15; Cemetery ₱13 / ₱15.
- **Terminal-only destinations (3):** Mahaba Centro, Puting Bato Centro,
  Sitio Pirada (Del Pilar). No Poblacion departure exists.
- **Poblacion-only departure (Bay-ang):** ₱20 LGU / ₱30 Commuter.
  No Terminal departure exists.
- **Direct non-hub row:** row 14 `CALAMBA → Crossing National Highway`.
- **Granularity difference:** Sanghan is one row in 2020 (Centro) but three
  in the 2026 matrix (Centro, Compact, Purok 7-8-9).

### 0.4 Evidence gate (downstream of fare)

A verdict requires a recorded trail. No trail, or a trail covering < 40% of
the priced distance → **no verdict**. Paid within ±₱1.00 of expected (coin-rounding tolerance; a policy leeway may widen it) →
compliant. Above → overcharged. Below → undercharged. No row → not covered.

---

## 1. Endpoint kinds

| Code | Kind | How it is known | Example |
| --- | --- | --- | --- |
| H1 | Poblacion (any point in the 12 Poblacion barangays) | GPS in cluster, or declared | Poblacion 11 |
| H2 | Land Transport Terminal | GPS at terminal, or declared | Terminal |
| P | Printed place with its own row | GPS resolved to gazetteer, or declared | Bugho, Bay-Ang |
| B1 | Bare barangay, one printed amount | GPS only to barangay | Bayabas |
| B2 | Bare barangay, several printed amounts | GPS only to barangay | Bay-ang (4 sitios) |
| B0 | Bare barangay with no row | GPS to a barangay never printed | none in Cabadbaran |
| X | Outside / unresolved | no polygon, outside city | Davao, GPS gap |
| S | Same identity as the other end | both ends equal | Bayabas → Bayabas |

All 31 barangays are reached by at least one row. There is no B0 case in
Cabadbaran today; B0 must still be handled defensively.

---

## 2. Complete case list

Amount rule explains how the peso value is produced. "Status" is what the
engine returns: **priced**, **range** (no amount, printed range), **note**
(no amount, reason), **blocked**.

### A. Hub ↔ hub

| # | Case | Fare source | Amount rule | Status |
| --- | --- | --- | --- | --- |
| C1 | H1 → H1, including two different Poblacion barangays | row 1 | printed minimum | priced |
| C2 | H1 → H2 | row 2 | printed | priced |
| C3 | H1 ↔ H2, reverse direction of C2 | same row 2 (bidirectional) | printed | priced — test alias, not a separate basis |
| C4 | H2 → H2 (two points inside the terminal) | row 2 via same-place lookup | printed | priced |

### B. Hub → printed place / barangay

| # | Case | Fare source | Amount rule | Status |
| --- | --- | --- | --- | --- |
| C5 | H1 → P with row naming Poblacion | that row | printed | priced |
| C6 | H1 → P with row "Poblacion or Terminal" | that row | printed | priced |
| C7 | H1 → P printed Terminal-only (Mahaba, Puting Bato Centro, Sitio Pirada) | none | — | note: no row |
| C8 | H2 → P with row naming Terminal | that row | printed | priced |
| C9 | H2 → P with row "Poblacion or Terminal" | that row | printed | priced |
| C10 | H2 → P printed Poblacion-only (Bay-ang) | none | — | note: no row |
| C11 | Hub → origin-split destination (4 places) | row whose origin is the actual hub | origin decides | priced |
| C12 | Hub → B1 (one amount) | barangay row | printed | priced |
| C13 | Hub → B2, GPS only to barangay | several sitio rows | ambiguous | range note |
| C14 | Hub → B2, rider declared the bare barangay | barangay-wide row | declaration wins | priced |

### C. Printed place → hub

| # | Case | Fare source | Amount rule | Status |
| --- | --- | --- | --- | --- |
| C15 | P → its printed hub | reverse of row | printed | priced |
| C16 | P → the other hub when only one origin printed | none | — | note: no row |
| C17 | P priced from both hubs → Poblacion | Poblacion row | origin decides | priced |
| C18 | P priced from both hubs → Terminal | Terminal row | origin decides | priced |

### D. Printed place ↔ printed place

| # | Case | Fare source | Amount rule | Status |
| --- | --- | --- | --- | --- |
| C19 | Two spokes priced from the same hub | 2 printed legs | sum of 2 rides | priced, `twoRide` |
| C20 | Two spokes from different hubs (Bay-ang / Mahaba) | 2 legs + Poblacion↔Terminal row | sum of 3 rides | priced, `multiRide` |
| C21 | One spoke priced from both hubs at the same amount | 2 legs via the other's hub | sum of 2 | priced |
| C22 | Either spoke is B2 | ambiguous leg | — | range note, no total |
| C23 | Either spoke has no hub fare (B0) | none | — | note, no total |
| C24 | Direct non-hub row exists (CALAMBA → Crossing) | row 14 | printed, direct | priced |
| C25 | S: same printed place (Bayabas → Bayabas) | hub row for that place | full one-way fare | priced — POLICY GAP G1 |
| C26 | Two sitios inside the same rural barangay | none | — | note: within barangay |
| C27 | Intra-Calamba, not Crossing | row 14 only if it applies | direct | priced or note |
| C28 | Intra-Poblacion | row 1 | minimum | priced |

### E. Scope and resolution

| # | Case | Status |
| --- | --- | --- |
| C29 | Pickup outside Cabadbaran | blocked with reason |
| C30 | Drop-off outside Cabadbaran | blocked with reason |
| C31 | Both inside but crossing an LGU boundary at barangay level | blocked |
| C32 | GPS returns no polygon / no place | blocked |
| C33 | Declared place id not in gazetteer | blocked |
| C34 | Poblacion barangay not flagged as Poblacion | must not be treated as bare barangay — guard needed |

### F. Audience effects

| # | Case | Behaviour |
| --- | --- | --- |
| C35 | Same pair under LGU vs Commuter | different rows and amounts; receipt keeps its basis |
| C36 | Sanghan: one row in 2020, three in 2026 | LGU unambiguous; Commuter bare-barangay trip ambiguous |
| C37 | Mabini Plains: ₱10/₱10 vs ₱17/₱13 | origin decides; amounts table-specific |
| C38 | Legacy receipt without `fareBasis` | unassessable, never re-priced by current picker |

### G. Assessment states

| # | Case | Result |
| --- | --- | --- |
| C39 | Row exists, no GPS trail | no verdict |
| C40 | Trail < 40% of priced distance | no verdict |
| C41 | Paid within ±₱1.00 | compliant |
| C42 | Paid above tolerance | overcharged |
| C43 | Paid below | undercharged |
| C44 | No printed row | not covered |
| C45 | Legacy direct-hire record | contract (feature removed; legacy only) |

---

## 3. Required decision order

The engine must evaluate in exactly this order; any reorder changes outcomes.

```
1  scope blocked?                        → blocked (C29–C33)
2  declared place?                       → use it instead of GPS (C14)
3  GPS → printed place, else bare barangay
4  both ends same identity?              → same-place row (C1, C4, C25)
5  both barangay-wide, same rural brgy?  → within-barangay note (C26)
6  direct row hits?
     a exactly one distinct amount       → priced (C5–C12, C24)
     b several amounts                   → range note, no amount (C13)
7  spoke ↔ spoke?
     a one hub serves both               → 2-ride sum (C19)
     b two hubs plus link row            → 3-ride sum (C20)
     c ambiguous leg                     → no total (C22)
8  otherwise                             → "no printed row" (C7, C10, C16)
```

**Normative addition (v2):** in step 7, filter to **viable complete paths
first**, then decide ambiguity. Ambiguity exists only when two or more viable
references remain.

---

## 4. Gap register (decisions, not bugs)

| ID | Gap | Current | Required decision |
| --- | --- | --- | --- |
| G1 | Same place (C25) | charges the full hub fare | decide: keep as minimum local ply, or abstain with "within destination" note |
| G2 | Hub asymmetry (C7, C10, C16) | no row | decide: abstain, or compose via the hub that prints it |
| G3 | B2 detected (C13, C22) | range note | guarantee the printed-place picker is offered before any verdict |
| G4 | Audience granularity (C36, C37) | table-specific | run every case twice; never share row numbers across tables |
| G5 | Legacy basis (C38) | falls back to current audience | change to unassessable |
| G6 | Composed tolerance | ±₱1.00 inherited | confirm whether multi-leg sums keep the same tolerance |
| G7 | Declared vs detected precedence | declared wins | keep, but log provenance on the receipt |
| G8 | Poblacion flag (C34) | relies on `isPoblacion` | assert cluster membership from the gazetteer, not the label |
| G9 | Composed amount as expected (C19–C21) | stored rows summed without a composed flag | persist `isComposed`; withhold overcharge verdicts for composed amounts |
| G10 | False ambiguity (Mabini Plains → Mahaba) | ambiguity checked before viable-path filtering | filter complete paths first, then decide ambiguity |

### G9 in detail

`FareMatrixChoice` knows `twoRide` / `multiRide`, but `TripRecord` stores only
`fareRows` and `fareBasis`. `expectedForTrip()` then sums those rows and the
assessor treats the total as the expected fare. A 2- or 3-leg alternative can
therefore become a compliance threshold the ordinance never prints. Fix:
store the composition flag with the trip and gate the verdict on it.

### G10 in detail

`_twoRide()` computes the distinct amounts for each end across both hubs and
returns "ambiguous" when either end has more than one amount, before
confirming a complete path. Mabini Plains (₱17 Poblacion / ₱13 Terminal) to
Mahaba Centro (Terminal-only) is falsely ambiguous; the only viable path is
Terminal → Mahaba.

---

## 5. Appendix — C46 to C60

Testing prompts from the external audit brief, deduplicated against C1–C45.

| # | Scenario | Expected behaviour | Our equivalent |
| --- | --- | --- | --- |
| C46 | Unnamed landmark inside a printed sitio | Resolve only with verified evidence, else ask or mark unresolved | new |
| C47 | Landmark in a barangay with several separately priced destinations | Do not inherit a fare; request a more precise destination | C13/C22 |
| C48 | Two landmarks resolve to the same verified identity | Same identity only if the gazetteer supports it | C25 |
| C49 | Neighbouring barangays, no direct row | Compose if a viable hub path exists; otherwise not covered | new |
| C50 | Two known places with no direct row | Search permitted complete compositions, else no reference | C19–C23 |
| C51 | GPS fix near a barangay boundary | Represent uncertainty; request confirmation if the fare identity changes | new |
| C52 | GPS conflicts with declared destination | Preserve both; apply explicit precedence and confirm | new |
| C53 | Two landmark records overlap geographically | Do not choose arbitrarily; surface ambiguity | new |
| C54 | Intra-barangay trip | Apply only a printed or approved local rule | C26 |
| C55 | One end recognised, one unresolved | No definitive fare; ask for the missing end | C32/C33 |
| C56 | Multiple hub paths connect the ends | Filter viable paths before declaring ambiguity | C21, G10 |
| C57 | One valid path, one restricted path | Invalid path must not create ambiguity | G10 |
| C58 | No applicable reference | Clear not-covered state, not a guessed amount | C44 |
| C59 | Destination just outside coverage | Do not snap into the covered area | C29–C31 |
| C60 | Unverified new landmark | Safe unresolved/report flow; never auto-create an alias | new |

---

## 6. Truth table

- Endpoints: 55 places + 31 barangay names + Poblacion + Terminal ≈ 88.
- Ordered pairs: 88 × 88 = 7,744; both audiences → 15,488 results.
- Record: classification, reason code, amount(s), range, path rows, transfer
  hubs, provenance, precision, assessment authority.
- Freeze as a golden test; regenerate only with review.
