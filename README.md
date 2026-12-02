# hookgeek

Catch any inbound webhook at a unique URL and turn it into a native macOS notification,
with per-listener rules for what the notification says and when it fires. Self-hosted:
you run the service, on your own Postgres, on whatever platform you like.

<p align="center"><img src="docs/images/screenshot.png" width="720" alt="The hookgeek Mac app: a listener with its endpoint, notification template, JSONPath filter, sound and a live preview, above a payload tree for building templates by clicking values."></p>

> The name is provisional. See [Renaming](#renaming) if you want to change it.

## What it is

Point a webhook (GitHub, Stripe, Shopify, CI, Zapier, your own app, anything that can do
an HTTP POST) at a URL hookgeek gives you. The service stores the request. A client
(the Mac app, or the small CLI agent in `agent/`) polls for new ones, renders a title and
body from the payload using a Mustache template, optionally filters with a JSONPath
expression, and fires a notification.

Two pieces:

- **`service/`** — Express + Postgres. The only thing that has to run continuously
  somewhere reachable from the internet.
- **`mac/`** — SwiftUI menu-bar app. Settings holds a server URL and an API key; everything
  else (creating listeners, building templates, watching activity) happens in its window.
- **`agent/`** — a minimal Node CLI that does the same polling-and-notifying as the Mac
  app, for when you don't want to build the SwiftUI project at all.

## Quickstart (Docker Compose)

```bash
cd service
cp .env.example .env
# set ADMIN_API_TOKEN: openssl rand -hex 32
docker compose up -d
curl http://localhost:3100/health
```

That seeds a default account and API key from `ADMIN_API_TOKEN` on first boot. Create a
listener with it:

```bash
curl -X POST http://localhost:3100/listeners \
  -H "Authorization: Bearer $ADMIN_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name":"GitHub push","notification_config":{"title":"{{body.repository.full_name}}","body":"{{body.head_commit.message}}"}}'
```

POST anything to the `hook_path` the response returns, then `GET /webhooks/poll` with the
same bearer token to see it land. Point the Mac app or `agent/` at the same server URL and
key instead of polling by hand.

## Listener config

Each listener stores a `notification_config` JSON object:

```json
{
  "title":  "{{body.repository.full_name}}",
  "body":   "{{body.head_commit.message}}",
  "filter": "$.body.action",
  "sound":  "Glass",
  "persist": false
}
```

- `title`, `body` — Mustache templates. Context is
  `{ method, headers, query, body, raw_body, listener_name }`.
- `filter` — optional JSONPath against the same context. The notification only fires when
  it matches at least one value; omit it to fire on every request.
- `sound` — optional macOS notification sound name (e.g. `Glass`, `Ping`, `Hero`).
- `persist` — keep the notification on screen until dismissed, instead of auto-dismissing.

See `service/README.md` for the full route list.

## Self-hosting

### Docker Compose (recommended)

The quickstart above is the whole thing: `service/docker-compose.yml` builds the
`Dockerfile` and starts it next to a `postgres:16-alpine` container on an internal network.
Nothing platform-specific; this runs the same on a laptop, a VPS, or a managed container
host.

### Plain Node + Postgres + systemd

```bash
cd service
npm ci
npm run build
# DATABASE_URL, ADMIN_API_TOKEN etc. in the environment or a .env file
npm start
```

A minimal unit file:

```ini
[Unit]
Description=hookgeek service
After=network.target postgresql.service

[Service]
WorkingDirectory=/opt/hookgeek/service
EnvironmentFile=/opt/hookgeek/service/.env
ExecStart=/usr/bin/node dist/index.js
Restart=on-failure
User=hookgeek

[Install]
WantedBy=multi-user.target
```

### Any PaaS that runs a Dockerfile

`service/Dockerfile` is a standard multi-stage Node build with no platform assumptions.
Fly.io, Render, Coolify or similar: point the app at `service/` as the build
context, set the environment variables below, and attach a Postgres database (most of
these platforms offer one, or point `DATABASE_URL` at any reachable Postgres 13+).

### Reverse proxy / HTTPS

The service speaks plain HTTP on `PORT` (default 3100) and does not terminate TLS itself.
Put it behind a reverse proxy (Caddy, Nginx, Traefik, or your platform's built-in one) that
handles the certificate and forwards to it. `app.set("trust proxy", 1)` is already set, so
`X-Forwarded-For` is honoured for one hop; if you add another proxy in front of that one,
adjust the trust setting in `service/src/index.ts` accordingly.

### Environment variables

| Variable | Purpose |
|---|---|
| `DATABASE_URL` | Postgres connection string |
| `DATABASE_SSL` | `true` / `no-verify` / unset — see `.env.example` |
| `PORT` | HTTP port (default 3100) |
| `NODE_ENV` | `development` / `production` |
| `PAYLOAD_RETENTION_DAYS` | days before the hourly cleanup deletes old payloads (default 14) |
| `ADMIN_API_TOKEN` | bootstraps a default account + key at first startup |
| `ADMIN_EMAIL` | cosmetic email for that bootstrap account |
| `ANTHROPIC_API_KEY` | optional; enables AI-drafted notification templates |
| `HOOK_BURST_PER_MINUTE` | per-listener-token flood limit on `/hook/:token` (default 120) |

## Auth

There's no external identity provider. An account is just a row with an email, and an API
key is a random token whose SHA-256 hash is stored against it (the plaintext is only ever
shown once, when it's minted). `ADMIN_API_TOKEN` mints the first account and key on
startup, idempotently, so a fresh install works immediately. Add more keys, for more
accounts or more clients on the same account, with:

```bash
cd service
npm run create-key -- --email you@example.com --label "Mac app"
```

Every control-API request needs `Authorization: Bearer <key>`. `/hook/:token` (webhook
ingestion) is deliberately unauthenticated: the token in the URL is the credential, so
treat a listener's URL as a secret.

## Renaming

"hookgeek" is provisional. If you rename it, these are the places that need to change:

- `service/src/constants.ts` — `APP_NAME`, `API_KEY_PREFIX`, `LISTENER_TOKEN_PREFIX`.
- `service/package.json` and `agent/package.json` — `name`.
- `mac/project.yml` — `PRODUCT_NAME`, `PRODUCT_BUNDLE_IDENTIFIER`, the target name, and the
  `mac/WebhookNotify` source folder if you want the directory name to match.
- Window titles and notification strings in `mac/WebhookNotify/App.swift`,
  `Views/MainWindow.swift`, and `Views/MenuBarPopover.swift` (currently say "webhook-notify"
  as the product's working title; replace with your name).
- `docker-compose.yml` service/database names, if you want them to match.

## Contributing

See `CONTRIBUTING.md`.

## License

MIT, see `LICENSE`.
