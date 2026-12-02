# hookgeek agent

A minimal CLI alternative to the Mac app. Reads undelivered payloads from the hookgeek
service, renders each through the listener's `notification_config`, fires a native macOS
notification via `osascript`, then marks the payload delivered. Useful if you want
notifications on a Mac without building the SwiftUI app, or want to run the polling loop
somewhere else entirely and swap `notifier.ts` for your own delivery (Slack, a log file,
anything).

## Run

```bash
cp .env.example .env
# SERVICE_URL = your hookgeek service URL (or http://localhost:3100)
# API_TOKEN   = an API key for an account on that service
npm install
npm start
```

Stays in the foreground. Logs each notification it fires and which payloads it suppresses
by filter.

## Notification context

Templates and filters run against:

```ts
{
  method: string,
  headers: { [k: string]: string } | null,
  query:   { [k: string]: string } | null,
  body:    unknown,           // JSON if the payload was JSON
  raw_body: string | null,    // raw text for non-JSON
  listener_name: string
}
```

Mustache examples:

- `{{ body.repository.full_name }}` — dot path into JSON body
- `{{ headers.x-github-event }}` — header by name (lowercased)
- `{{ listener_name }}` — fallback identifier

JSONPath filter examples:

- `$.body.action` — match if body has an `action` field at all
- `$.body[?(@.action=='opened')]` — match only when action equals `opened`
- `$.headers['x-github-event']` — match if a specific header was set

## Run on login

Easiest: open it in `tmux` so it survives across sessions, or wire a `launchd` plist
pointing at `npm start` in this directory.

## Why polling vs push

The service is the long-lived public endpoint that absorbs traffic while this process
is not running. The agent only fetches when it is running, so missed events queue up and
arrive in order once it is back. Push (WebSocket/SSE) would work too but isn't necessary
for personal-volume traffic.
