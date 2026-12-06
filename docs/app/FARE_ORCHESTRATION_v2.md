# FareFair — Out-of-Reference Fare Engine: Orchestration Brief v2

**Purpose.** This brief governs how FareFair handles trips that are **not**
covered by a single hub–spoke printed row, and how such trips are measured,
classified, and (only when justified) priced. It merges the audit scaffolding
of the previous ChatGPT brief with the case taxonomy in
`docs/app/FARE_CASE_MATRIX.md` and the corrections agreed on 28 November 2026.

**This supersedes the pricing model in the earlier brief.** The earlier
document's phase gating, evidence labels, legal-status caution, and C46–C60
scenarios are retained. Its unconstrained graph model, its treatment of
composed fares, and its preserve-list are replaced.

**Core principle.** Recognize everything. Price only what a printed row
supports. Compose only within the permitted path space. Never let a composition
become a compliance threshold.

---

## 0. Scope and non-negotiables

- Cabadbaran City tricycle only. No other vehicle classes, no intercity, no
  Province window. Pakyaw/direct-hire is a **legacy record state** only; do not
  reintroduce the UI.
- Two tables, never mixed:
  - LGU personnel — S.C.O. 2020-012, 66 rows, ₱9.00 / ₱7.20.
  - Commuter — CTFRB board matrix 24 Sep 2026, 68 rows, ₱13.00 / ₱11.00,
    +₱2.00/km beyond Poblacion.
- Every amount is a printed row or a sum of printed rows. No distance
  interpolation, no nearby-fare scaling, no averages, no ML prediction.
- The AI explains a computed result; it never computes, selects, or changes a
  fare.
- The receipt's audience comes from its stored basis (`CTFRB…` → Commuter,
  `S.C.O…` → LGU). No basis → unassessable.

---

## 1. Authority model (the part the earlier brief lacked)

| Outcome | Authority for overcharge |
| --- | --- |
| **Direct printed row** | **Authoritative** — the lawful amount for the pair |
| **Composed (2 or 3 legs)** | **Contextual only** — a published alternative, never the yardstick |
| **Same place / intra-barangay** | None until policy is set |
| **Ambiguous / not covered / unresolved / blocked** | None — explain, do not judge |

Consequence: a receipt whose expected amount was composed must carry
`isComposed: true` (or an equivalent field) and the assessor must withhold an
overcharge verdict. Today `TripRecord` stores `fareRows` and `fareBasis` but
not whether the amount was composed, so `expectedForTrip()` can turn a 3-leg
sum into an "expected" fare. This is a verified reliability gap (G9).

---

## 2. Endpoint resolution

Kinds: H1 Poblacion, H2 Terminal, P printed place, B1 bare barangay with one
amount, B2 bare barangay with several amounts, B0 no row (none in Cabadbaran),
X outside/unresolved, S same identity.

Order:
1. scope gate — outside city, unresolved polygon, cross-LGU at barangay level
   → blocked with reason;
2. declared place beats GPS;
3. GPS resolves to a printed place, else a bare barangay;
4. keep provenance (`gps` / `declared` / `mixed`) and precision with the end.

---

## 3. Permitted path space (replaces the general graph)

Allowed fare paths only:

1. **Direct row** — any printed row, either direction (all rows in both tables
   are `bidirectional: true`; reverse is the same row, not a new basis).
2. **One-hub composition** — leg A→hub + leg hub→B, where the hub is Poblacion
   or Terminal and both legs are printed for this audience.
3. **Two-hub composition** — leg A→hub1 + printed Poblacion↔Terminal row +
   leg hub2→B, with hub1 ≠ hub2.

Prohibited:
- transfers at a printed place (spoke→spoke→spoke),
- paths longer than three legs,
- reusing a row twice,
- mixing audiences,
- any edge not backed by a row in the active table.

A path is **viable** only if every leg exists, direction is permitted, and the
transfer is a hub. **Filter for viable complete paths before deciding
ambiguity** — this ordering is mandatory (see G10).

---

## 4. Classification and reason codes

```
direct          printed row applies                         R0
composed        viable path, 2–3 legs, disclosed             R0c
local_unpriced  same place or intra-barangay, no policy      R6 / R7
ambiguous       ≥2 viable complete references remain         R3 / R4
not_covered     recognised end, no viable reference          R1 / R2 / R5
unresolved      an end cannot be identified                  R8
blocked         service-area restriction                     R9 / R10
unassessable    no stored basis or insufficient evidence     R11 / R12
contract        legacy direct-hire record                    R13
```

| Code | Meaning |
| --- | --- |
| R0 | direct printed row |
| R0c | composed from printed rows, disclosed as multi-ride |
| R1 | destination printed only from the other hub |
| R2 | departure hub never printed for this destination |
| R3 | one end has multiple printed amounts after origin is fixed |
| R4 | more than one complete viable path remains |
| R5 | no viable path connects the ends |
| R6 | same-place trip, policy not set |
| R7 | intra-barangay trip, no printed local row |
| R8 | endpoint unresolved (no polygon / no verified place) |
| R9 | outside the service area |
| R10 | crosses an LGU boundary |
| R11 | receipt has no stored fare basis |
| R12 | evidence gate failed (no trail, <40% coverage) |
| R13 | legacy contract/direct-hire record |

Output record per trip:

```
classification, reasonCode, amount?, range?, path[], transferHubs[],
provenance{origin,destination}, precision{origin,destination},
audience, assessmentAuthority (authoritative|contextual|none)
```

---

## 5. Decision order (fixed)

```
1  blocked?                                → blocked (R9/R10)
2  declared place?                         → use it
3  GPS → printed place / bare barangay
4  same identity?                          → local_unpriced (R6) — policy
5  both barangay-wide, same rural barangay?→ local_unpriced (R7)
6  direct rows?
     one distinct amount                   → direct (R0)
     several                               → ambiguous (R3)
7  viable paths?
     exactly one                           → composed (R0c), contextual
     more than one                         → ambiguous (R4), no amount
     none                                  → not_covered (R1/R2/R5)
8  otherwise                               → unresolved (R8)
```

Rule order is normative. Reordering changes outcomes.

---

## 6. Case coverage

`docs/app/FARE_CASE_MATRIX.md` holds C1–C45 with examples. This brief adds the
testing prompts C46–C60 from the earlier document, after removing duplicates:

| New | Scenario | Our equivalent |
| --- | --- | --- |
| C46 | unnamed landmark inside a printed sitio | new |
| C47 | landmark in a barangay with several priced destinations | B2, C13/C22 |
| C48 | two landmarks resolve to the same verified identity | C25 |
| C49 | neighboring barangays, no direct row | new (compose or not covered) |
| C50 | no direct row for two known places | C19–C23 |
| C51 | GPS near a barangay boundary | new |
| C52 | GPS conflicts with declared destination | precedence rule |
| C53 | overlapping landmark records | new |
| C54 | intra-barangay trip | C26 |
| C55 | one end recognised, one unresolved | C32/C33 |
| C56 | multiple hub paths connect the ends | C21 / R4 |
| C57 | one valid path, one restricted path | **G10** — must not be ambiguous |
| C58 | no applicable reference | C44 |
| C59 | destination just outside coverage | C29–C31 |
| C60 | unverified new landmark | new — reporting flow, no auto-alias |

C2 and C3 are the same row in opposite directions; C3 is retained as the
reverse test alias. C4 (terminal→terminal) and C25 (spoke→itself) are distinct.

---

## 7. Truth table specification

- Endpoints: 55 gazetteer places + 31 barangay names + Poblacion + Terminal
  ≈ 88 ends.
- Ordered pairs: 88 × 88 = 7,744. Evaluated for **both audiences** → 15,488
  results.
- Fields per result: origin, destination, audience, classification,
  reasonCode, amount(s), range, path rows, transfer hubs, provenance,
  precision, assessment authority.
- Deliverable: generated `docs/FARE_CASE_MATRIX.tsv` (or JSON) plus a summary
  of counts per classification and per reason code, and the list of pairs
  whose classification **shape** differs between audiences.
- Freeze as a golden test: any diff fails. Regenerate only with review.

---

## 8. Phases

### Phase 1 — read-only audit (no edits)
Audit the supplied ZIP against this brief and `FARE_CASE_MATRIX.md`.
Deliver `docs/FARE_AUDIT.md`:
1. repository map;
2. source governance and legal-status handling;
3. endpoint resolution;
4. fare selection and composition;
5. C1–C45 verification (yes / no / partial, with file and line ranges);
6. C46–C60 current behaviour;
7. assessment and receipt integrity (stored basis, composed flag, evidence);
8. Flutter/backend parity;
9. verified defects only;
10. assumptions and policy decisions;
11. recommended minimal changes;
12. test plan.
Label every claim **Verified / Inferred / Unresolved / Policy decision**.
Stop for review.

### Phase 2 — truth table
After approval, generate the table and counts. No code changes outside the
generator and test file. Stop for review.

### Phase 3 — minimal implementation
Present policy decisions first (G1, G2, G9, G10). After approval:
- fix viability-before-ambiguity;
- add and persist `isComposed` (G9);
- make missing-basis receipts unassessable (G5);
- any approved same-place rule (G1);
- add the case tests that fail before and pass after.

### Phase 4 — parity and regression
Run `flutter test` and `npm test`; feed identical trips through the app and
the backend; report changed files, commands, results, divergences, limits.

---

## 9. Definition of done

- Every endpoint has provenance and precision.
- Every amount traces to a printed row.
- Composed amounts are labelled and **never** drive an overcharge verdict.
- Ambiguity exists only when two or more **viable complete** references remain.
- Invalid or incomplete paths never create ambiguity.
- Reverse travel uses the same row, flagged by direction.
- The audience is stored and used; legacy receipts without a basis are
  unassessable.
- The truth table is frozen and diffable.
- App and backend agree on identical inputs.
- Unsupported, ambiguous, and unresolved trips fail safely and say why.

---

## 10. Phase 1 prompt (paste with the ZIP)

> You are auditing the FareFair repository in the attached ZIP. Read
> `docs/app/FARE_ORCHESTRATION_v2.md` and `docs/app/FARE_CASE_MATRIX.md` first.
> Perform **Phase 1 only**: a read-only, evidence-based audit against those two
> documents. Do not edit any file, data, or configuration. For every case
> C1–C60 report whether the code implements it as described, with exact file
> paths and line ranges, and label claims Verified, Inferred, Unresolved, or
> Policy decision. Pay particular attention to: (a) composition producing an
> overcharge yardstick, (b) ambiguity decided before viable-path filtering,
> (c) receipts without a stored fare basis, (d) audience mixing, (e) app/
> backend divergence. Finish with a list of verified defects, open policy
> decisions, and a proposed test plan. Stop and wait for review.
