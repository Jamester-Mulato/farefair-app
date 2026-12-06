# FareFair Case Study

The engineering evidence behind FareFair: how the fare authority, seed
governance, offline map, and overcharge analysis fit together.

## Start here

| Document | What it answers |
| --- | --- |
| [Architecture diagram](diagrams/architecture.png) | How the Flutter app, API, PostgreSQL, map, and AI reader connect. |
| [DATA_DICTIONARY.md](DATA_DICTIONARY.md) | Every table, column, view, function, and trigger. |
| [07_TEST_EVIDENCE.md](07_TEST_EVIDENCE.md) | Test commands and the evidence matrix. |
| [09_TEST_CASES.md](09_TEST_CASES.md) | Functional, API, integration, browser, acceptance, and security cases. |
| [FareFair_Case_Study_Deck.pdf](FareFair_Case_Study_Deck.pdf) | Presentation deck (editable `.pptx` alongside). |
| [FareFair_Case_Study_Pack.pdf](FareFair_Case_Study_Pack.pdf) | Full written case study. |

## Diagrams

All `.mmd` sources and rendered `.png` files are in [`diagrams/`](diagrams/).
Edit a source and re-render with:

```bash
npx --yes @mermaid-js/mermaid-cli -i diagrams/erd-core.mmd -o diagrams/erd-core.png --size 2200 -b white
```

Key images:

- [`erd-core.png`](diagrams/erd-core.png) — fares, routes, trips, and evidence.
- [`erd-governance.png`](diagrams/erd-governance.png) — auth, audit, seeds, uploads, and the model registry.
- [`architecture.png`](diagrams/architecture.png)
- [`dfd-level1.png`](diagrams/dfd-level1.png)
- [`use-cases.png`](diagrams/use-cases.png)
- [`flow-seed-pipeline.png`](diagrams/flow-seed-pipeline.png)
- [`flow-rollback.png`](diagrams/flow-rollback.png)

## SQL and database evidence

- [`sql/case_study_demo.sql`](sql/case_study_demo.sql) — joins, CTEs, views, functions, transactions, privileges, and `EXPLAIN`.
- [`sql/procedure_trigger_demo.sql`](sql/procedure_trigger_demo.sql) — procedure and trigger proof.
- [`sql/backup_restore.ps1`](sql/backup_restore.ps1) and [`sql/backup_restore.sh`](sql/backup_restore.sh) — restore drill into a scratch database.
- [`EXPLAIN_PLANS.txt`](EXPLAIN_PLANS.txt) — captured query plans.

## Screens

- [`assets/`](assets/) — commuter and admin screens used in the deck.
- `docs/paper/figures/fig1–fig5` — trip recording, origin/destination, fare
  assessment, analysis, and AI explanation.
- `test/admin/goldens/` — admin surfaces at wide and narrow sizes.

## The one story

> The document is the authority. The app is the evidence. The seed is the release.

1. The LGU uploads the ordinance.
2. The AI reads the document; the admin reviews every row.
3. Apply replaces the matrix; compile/publish creates a hashed seed.
4. The app health-pings the seed version, syncs, and reloads the LGU routes and
   Laws tab in about a second.
5. The commuter sees the printed fare and records evidence; the analysis
   explains overcharge without inventing a price.
6. Rollback publishes the older ordinance as a **new** version, so the app
   cannot ignore it.

## Related repository

- **API, database, and admin console:**
  <https://github.com/Jamester-Mulato/farefair-backend>
