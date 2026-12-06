# Hosting FareFair

Two things are being served: the API (which also serves the admin console and
the OpenAPI docs) and the PostgreSQL data behind it.

## What is running today

| Piece | Where | Survives |
| --- | --- | --- |
| API + console | This PC, `node src/server.js`, port 4000 | Nothing. Dies with the machine. |
| Database | PGlite file at `backend/.pglite` | Local disk only. No backup. |
| Public HTTPS | Cloudflare quick tunnel | Until `cloudflared` stops. URL changes. |
| Private HTTPS | Tailscale Serve | While the PC is on and on the tailnet. |

The public hostname and the tailnet hostname both forward to `localhost:4000`.
The laptop is the server.

### URLs

- Console: `https://<tunnel-host>/admin/`
- API docs: `https://<tunnel-host>/docs`
- Client sync: `POST https://<tunnel-host>/v1/sync`
- Seed: `GET https://<tunnel-host>/v1/cities/cabadbaran/seed`

The console, `/docs`, `/openapi.json` and `/v1/auth/*` sit behind HTTP Basic
auth (`ADMIN_BASIC_AUTH` in `backend/.env`). Without it, the seeded demo
password is public knowledge and anyone could rewrite the matrix.

## Updating the console after "hosting"

Nothing about the current setup changes how you edit it: `web/admin` is plain
HTML/CSS/JS served straight off disk with `Cache-Control: no-store`, so editing
a file and pressing **Ctrl+F5** is the whole workflow. Assets are versioned by
query string (`showcase.css?v=1`) to force a refresh after a change.

Once it moves to a real host, that loop becomes "deploy", not "save":

- Static admin changes: redeploy the image, or copy `web/admin` to the host.
- Server changes: redeploy, which restarts the process.
- Database schema changes: a migration, not a file edit.

Functionality is not frozen by hosting. Only the *mechanism* changes.

## Restarting the current setup

```powershell
powershell -ExecutionPolicy Bypass -File tools\host-local.ps1
```

That starts the API if it is down, points Tailscale Serve at it, opens a
Cloudflare quick tunnel, and prints both URLs.

## Moving to a real host

The API already speaks to a hosted PostgreSQL (`DB_DRIVER=pg` +
`DATABASE_URL`); PGlite is only the zero-setup default.

Required environment for any public deployment:

| Variable | Value |
| --- | --- |
| `NODE_ENV` | `production` |
| `DB_DRIVER` | `pg` |
| `DATABASE_URL` | managed Postgres connection string |
| `SEED_DEMO_PASSWORD` | a real password, not `farefair` |
| `ADMIN_BASIC_AUTH` | `user:long-random-password` |
| `ASSETS_DIR` | absolute path to the copied `assets/data` |
| `ADMIN_DIR` | absolute path to the copied `web/admin` |
| `PORT` | whatever the platform assigns |

The process reads `ASSETS_DIR` and `ADMIN_DIR` because a deploy does not keep
this repository's folder layout. Neither directory is tracked by the
`farefair-backend` GitHub repository, so a host that builds from that repo alone
will start with no datasets and no console. Either copy them into the image or
add them to the repository the host builds from.

Before a pilot, the remaining gaps are: device authentication on `/v1/sync`
(it currently trusts whatever `deviceId` is posted), rate limiting, and
scheduled database backups.
