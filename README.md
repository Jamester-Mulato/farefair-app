# FareFair

**Fare transparency and overcharging detection for Cabadbaran City tricycle commuters.**

FareFair is a Flutter mobile app, an admin console, and a PostgreSQL-backed REST API. It shows the published fare for a route, records a live trip with GPS breadcrumbs, explains an overcharge finding, and lets an LGU publish a new ordinance as a versioned fare seed. The commuter interface always uses the bundled CTFRB matrix; the LGU interface follows the newest published ordinance.

## Why it exists

Tricycle fares in Cabadbaran are printed in ordinances and board matrices, but riders cannot easily see the legal amount for their exact origin and destination. FareFair turns those documents into a searchable, auditable fare reference and gives the passenger an evidence-based assessment instead of a guess.

| User | What they can do |
| --- | --- |
| Commuter | Search the CTFRB matrix, record a live trip, see the fare range and an overcharge analysis, work offline |
| LGU personnel | Switch to the LGU interface, read the published ordinance in the Laws tab, see its routes, record a trip |
| Administrator | Sign in, review trips, upload an ordinance, review AI-read rows, apply them, compile/publish/roll back a seed, read the audit trail |

## Architecture

![FareFair architecture](docs/defense/diagrams/architecture.png)

```text
Flutter mobile  ──►  Express 5 REST API  ──►  PostgreSQL 17 (Neon)
Admin console   ──►  bearer auth + RBAC  ──►  append-only audit
Swagger /docs   ──►  OpenAPI 3.1

External: OpenCode Go (DeepSeek V4.1 Flash) for ordinance reading
          Mapbox style + vector tiles, TileStore for offline Agusan del Norte
          PyMuPDF + Tesseract.js for PDF/DOCX/OCR extraction
```

## Core features

- **Printed fare authority.** The app reads the published route row first; it never invents a fare from distance when a row exists.
- **Two audiences.** Commuter = bundled CTFRB 24 Sep 2026 matrix (68 rows). LGU = the newest published ordinance seed, with a Laws tab whose title/number come from the uploaded document.
- **Live trip evidence.** GPS breadcrumbs, distance, duration, passenger count, discount, quoted fare, paid fare, every printed basis row, and a composed flag.
- **Assessment session.** Deterministic overcharge rules + an optional AI narrative that is validated against the evidence packet.
- **AI ordinance reader.** Typed PDFs, DOCX tables, and scanned PDFs are classified as `fare_matrix`, `ordinance_text`, or `other`; the model reads page images directly and rows go to admin review before apply.
- **Seed governance.** Validate, compile, publish, roll back. Every version is hashed and audited; rollback publishes the older payload as a **new** version so clients cannot ignore it.
- **Instant seed delivery.** The app health-pings every 500 ms; `/health?cityId=...&vehicleId=...` returns the published seed version; the app syncs and reloads the LGU reference immediately.
- **Offline map.** A one-time Mapbox TileStore pack for the Agusan del Norte bounds; the map reads downloaded tiles before the network.
- **Security.** scrypt password hashes, opaque bearer sessions stored as SHA-256 digests, persistent lockout, role/city-scope checks, parameterized SQL, append-only audit, security headers, no secrets in the repo.

## Screens

| Commuter matrix | Live trip | Fare assessment |
| --- | --- | --- |
| ![Commuter matrix](docs/paper/figures/fig1-trip-recording.png) | ![Live trip](docs/paper/figures/fig2-origin-destination.png) | ![Fare assessment](docs/paper/figures/fig3-fare-assessment.png) |

| Trip analysis | AI explanation | Admin console |
| --- | --- | --- |
| ![Trip analysis](docs/paper/figures/fig4-trip-analysis.png) | ![AI explanation](docs/paper/figures/fig5-ai-explanation.png) | ![Admin fares](test/admin/goldens/fares_wide.png) |

## Quick start

### Backend

```bash
cd backend
npm install
npm run db:reset      # schema + Cabadbaran dataset
npm start             # http://localhost:4000
```

Open:

- `http://localhost:4000/admin/` — admin console
- `http://localhost:4000/docs` — Swagger UI
- `http://localhost:4000/health` — liveness + database

Production: <https://farefair-api.onrender.com>

### Flutter app

```bash
flutter pub get
flutter run --dart-define=FAREFAIR_API_BASE=https://farefair-api.onrender.com
```

Release APK:

```bash
flutter build apk --release \
  --dart-define=FAREFAIR_API_BASE=https://farefair-api.onrender.com
```

## Database

![Core ERD](docs/defense/diagrams/erd-core.png)

- 28 tables, 310 columns, 7 views, 4 PL/pgSQL/SQL functions, 2 trigger families.
- Versioned fare policy + fare matrix; one active row per city enforced by partial unique indexes.
- `fn_calculate_fare` is the single arithmetic source shared by API and app.
- `fn_lookup_fare_route` resolves aliases, `or` labels, and vice versa rows.
- `fn_predict_fare` performs ridge-regression inference from the active model.
- `audit_events` is append-only at the database layer.
- Full data dictionary: [`docs/defense/DATA_DICTIONARY.md`](docs/defense/DATA_DICTIONARY.md).

## AI ordinance pipeline

```text
Upload PDF/DOCX
  → create processing row (202)
  → background extractor
  → text PDF: AI text reader
  → scanned PDF: 150-dpi page images → DeepSeek V4.1 Flash vision
  → classify fare_matrix / ordinance_text / other + typed / scanned
  → editable review rows
  → apply (replace rows, delete rows no longer printed, update ordinance title/number)
  → validate → compile hashed seed → publish
  → app health ping sees new version → sync → LGU Laws tab updates
```

The model is not allowed to price a trip; it only transcribes the printed document. Every AI row needs admin review before apply.

## Testing

```bash
# backend
cd backend
FAREFAIR_LLM_DISABLED=true npm test          # 113 passing
npm run security:check                       # 10/10 privilege checks

# app
flutter test                                 # 194 passing
flutter analyze lib                          # 0 errors / 0 warnings
```

See [`docs/defense/07_TEST_EVIDENCE.md`](docs/defense/07_TEST_EVIDENCE.md) for the full matrix.

## Team and course evidence

- **Jamester C. Mulato** — backend, database, fare engine, seed governance, AI pipeline, deployment
- **Aira Sandigan** — LGU workflow, ordinance review, seed publishing, QA
- **Sam Yangao** — mobile app, fare reference, trip evidence, offline map, UI/UX

Defense artifacts:

- [Rubric crosswalk](docs/defense/01_RUBRIC_CROSSWALK.md)
- [IT 108 database pack](docs/defense/02_IT108_DATABASE_DEFENSE.md)
- [IT 110 web systems pack](docs/defense/03_IT110_WEB_SYSTEMS_DEFENSE.md)
- [IT 120 presentation pack](docs/defense/04_IT120_PRESENTATION_DEFENSE.md)
- [Demo script](docs/defense/05_DEMO_SCRIPT.md)
- [Q&A bank](docs/defense/06_QA_BANK.md)
- [Gap analysis and mitigations](docs/defense/08_GAP_ANALYSIS_AND_MITIGATIONS.md)

## Mapbox token

The repository does not contain the Mapbox token. Pass it at build/run time:

```bash
flutter run --dart-define=ACCESS_TOKEN=pk.your-public-token
flutter build apk --release --dart-define=ACCESS_TOKEN=pk.your-public-token
```

## Project repositories and defense pack

- **App (this repo):** `https://github.com/Jamester-Mulato/farefair-app`
- **API, database, admin console and defense pack:** `https://github.com/Jamester-Mulato/farefair-backend`
- **Rubric evidence:** `https://github.com/Jamester-Mulato/farefair-backend/tree/main/docs/defense`

The Mapbox **Maps SDK** also needs its private Maven downloads token. Put it in your global Gradle file, never in the repository:

```properties
# ~/.gradle/gradle.properties
MAPBOX_DOWNLOADS_TOKEN=sk.your-downloads-token
```
