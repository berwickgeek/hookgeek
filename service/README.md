# hookgeek service

Express + Postgres webhook receiver. Stores per-listener `notification_config` (JSONPath
filter + Mustache title/body templates + macOS sound name) alongside payloads. Consumers
are the Mac app (`../mac`) or the CLI agent (`../agent`), both of which poll and fire
native notifications.

## Run locally

```bash
cp .env.example .env
# set ADMIN_API_TOKEN — generate with: openssl rand -hex 32
docker compose up -d
curl http://localhost:3100/health
```

## API

Public:

- `ANY /hook/:token` — webhook ingestion endpoint. Returns `{ received: true, id, timestamp }`.

Authenticated with `Authorization: Bearer <api key>`:

| Method | Path | Purpose |
|---|---|---|
| `GET` | `/listeners/me` | confirm this key resolves to an account (`{ id, email }`) |
| `GET` | `/listeners` | list listeners with undelivered + total counts |
| `POST` | `/listeners` | create a listener |
| `GET` | `/listeners/:id` | get a listener |
| `PATCH` | `/listeners/:id` | update (name/description/notification_config/is_enabled) |
| `DELETE` | `/listeners/:id` | delete (cascades payloads) |
| `POST` | `/listeners/suggest-template` | AI-drafted title/body/filter from a sample payload (needs `ANTHROPIC_API_KEY`) |
| `GET` | `/webhooks/poll?limit=25` | pull undelivered payloads |
| `POST` | `/webhooks/:id/delivered` | mark a payload delivered |
| `GET` | `/webhooks/recent?limit=50` | recent payloads across all listeners, for debugging |
| `GET` | `/webhooks/listener/:id/recent` | recent payloads for one listener |

## notification_config shape

```json
{
  "title":  "{{ body.repository.full_name }}",
  "body":   "{{ body.head_commit.message }}",
  "filter": "$.body.action",
  "sound":  "Glass",
  "persist": false
}
```

- `title`, `body` — Mustache templates rendered against the full payload context:
  `{ method, headers, query, body, raw_body, listener_name }`.
- `filter` — optional JSONPath. The notification fires only if the path returns one or
  more matches against the same context. Use it for things like
  `$.body[?(@.action=='opened')]`.
- `sound` — optional macOS notification sound (e.g. `Glass`, `Ping`, `Hero`).
- `persist` — keep the notification on screen until dismissed.

Omit `title` or `body` and the client falls back to the listener name and a JSON snippet
respectively.

## Auth and accounts

See the top-level README's "Auth" section. In short: `ADMIN_API_TOKEN` bootstraps one
account and key at startup; `npm run create-key -- --email you@example.com` mints more.

## Deploying

See the top-level README's "Self-hosting" section for Docker Compose, plain
Node + systemd, and generic PaaS instructions.
