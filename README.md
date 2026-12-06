<div align="center">

# FareFair

**Know the legal tricycle fare before you pay.**

A Flutter app that turns Cabadbaran City's printed fare matrix into a
searchable, auditable reference — then lets a commuter record a live trip and
see whether the amount charged matches the printed fare.

[![Flutter](https://img.shields.io/badge/Flutter-3.29+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![CI](https://github.com/Jamester-Mulato/farefair-app/actions/workflows/ci.yml/badge.svg)](https://github.com/Jamester-Mulato/farefair-app/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-2F6F4E.svg)](LICENSE)
[![API](https://img.shields.io/badge/API-farefair--backend-1F4E79)](https://github.com/Jamester-Mulato/farefair-backend)

</div>

| Commuter matrix | Live trip | Fare assessment |
| --- | --- | --- |
| ![Commuter matrix](docs/paper/figures/fig1-trip-recording.png) | ![Live trip](docs/paper/figures/fig2-origin-destination.png) | ![Fare assessment](docs/paper/figures/fig3-fare-assessment.png) |

| Trip analysis | AI explanation | Admin console |
| --- | --- | --- |
| ![Trip analysis](docs/paper/figures/fig4-trip-analysis.png) | ![AI explanation](docs/paper/figures/fig5-ai-explanation.png) | ![Admin fares](test/admin/goldens/fares_wide.png) |

## Why it exists

Tricycle fares in Cabadbaran are printed in ordinances and board matrices, but
riders cannot easily see the legal amount for their exact origin and
destination. FareFair turns those documents into a searchable fare reference
and gives the passenger evidence instead of a guess.

| User | What they can do |
| --- | --- |
| Commuter | Search the CTFRB matrix, record a live trip, see the fare range and an overcharge analysis, work offline |
| LGU personnel | Switch to the LGU interface, read the published ordinance in the Laws tab, see its routes, record a trip |
| Administrator | Sign in, review trips, upload an ordinance, review AI-read rows, apply them, compile/publish/roll back a seed, read the audit trail |

## Architecture

![FareFair architecture](docs/case-study/diagrams/architecture.png)

```text
Flutter mobile  ──►  Express 5 REST API  ──►  PostgreSQL 17 (Neon)
Admin console   ──►  bearer auth + RBAC  ──►  append-only audit
Swagger /docs   ──►  OpenAPI 3.1
```

External services: Mapbox style + vector tiles with a TileStore offline pack
for Agusan del Norte; PyMuPDF + Tesseract.js for PDF/DOCX/OCR extraction; an
optional LLM that explains a verdict but never prices a trip.

## Core features

- **Printed fare authority.** The app reads the published route row first; it
  never invents a fare from distance when a row exists.
- **Two audiences.** Commuter = bundled CTFRB 24 Sep 2026 matrix (68 rows). LGU
  = the newest published ordinance seed, with a Laws tab whose title and number
  come from the uploaded document.
- **Live trip evidence.** GPS breadcrumbs, distance, duration, passenger count,
  discount, quoted fare, paid fare, every printed basis row, and a composed flag.
- **Assessment session.** Deterministic overcharge rules plus an optional AI
  narrative validated against the evidence packet.
- **AI ordinance reader.** Typed PDFs, DOCX tables, and scanned PDFs are
  classified as `fare_matrix`, `ordinance_text`, or `other`; rows go to admin
  review before apply.
- **Seed governance.** Validate, compile, publish, roll back. Every version is
  hashed and audited; rollback publishes the older payload as a **new** version
  so clients cannot ignore it.
- **Instant seed delivery.** The app health-pings `/health`; the published seed
  version changes, the app syncs, and the LGU reference reloads.
- **Offline map.** A one-time Mapbox TileStore pack for the Agusan del Norte
  bounds; the map reads downloaded tiles before the network.
- **Security.** scrypt password hashes, opaque bearer sessions stored as SHA-256
  digests, persistent lockout, role/city-scope checks, parameterized SQL,
  append-only audit, security headers, and no secrets in the repo.

## Quick start

### App

```bash
flutter pub get
flutter run \
  --dart-define=FAREFAIR_API_BASE=https://farefair-api.onrender.com \
  --dart-define=ACCESS_TOKEN=pk.your-public-mapbox-token
```

Release APK:

```bash
flutter build apk --release \
  --dart-define=FAREFAIR_API_BASE=https://farefair-api.onrender.com \
  --dart-define=ACCESS_TOKEN=pk.your-public-mapbox-token
```

### API and database

The API lives in the companion repository:

```bash
git clone https://github.com/Jamester-Mulato/farefair-backend.git
cd farefair-backend
npm install
npm run db:reset
npm start
```

Then open:

- `http://localhost:4000/admin/` — admin console
- `http://localhost:4000/docs` — Swagger UI
- `http://localhost:4000/health` — liveness + database

The Mapbox **Maps SDK** also needs a private Maven downloads token. Put it in
your global Gradle file, never in the repository:

```properties
# ~/.gradle/gradle.properties
MAPBOX_DOWNLOADS_TOKEN=sk.your-downloads-token
```

## Testing

```bash
flutter analyze
flutter test
```

The Android admin golden tests live under `test/admin/goldens/`.

## Project structure

```text
lib/
  admin/          LGU console: auth, fares, ordinances, trips, audit
  data/           bundled CTFRB matrix, places, and offline datasets
  models/         fare, trip, route, and evidence models
  routing/        app routes
  screens/        commuter screens
  services/       API, sync, location, fare, and map services
  state/          app state
  theme/          design tokens and theme
  widgets/        shared UI
assets/           fare data, places, geojson, images
docs/             app notes, case study, paper, and screenshots
test/             unit, widget, and admin golden tests
```

## Documentation

- [Documentation index](docs/README.md)
- [Case study](docs/case-study/README.md) — architecture, ERD, data dictionary, test evidence, deck
- [App notes](docs/app/) — fare orchestration, case matrix, hosting, and product notes
- [Research paper](docs/paper/) — final paper and figures

## Related repositories

- **API, database, and admin console:** [farefair-backend](https://github.com/Jamester-Mulato/farefair-backend)

## Team

- **Jamester C. Mulato** — backend, database, fare engine, seed governance, AI pipeline, deployment
- **Aira Sandigan** — LGU workflow, ordinance review, seed publishing, QA
- **Sam Yangao** — mobile app, fare reference, trip evidence, offline map, UI/UX

## License

MIT — see [LICENSE](LICENSE).
