import "dotenv/config";
import { renderNotification, type NotificationConfig, type PayloadContext } from "./render.js";
import { fireNotification } from "./notifier.js";

interface PolledWebhook {
  id: string;
  listener_id: string;
  listener_name: string;
  listener_token: string;
  notification_config: NotificationConfig;
  method: string;
  headers: Record<string, string> | null;
  query: Record<string, string> | null;
  body: unknown;
  raw_body: string | null;
  received_at: string;
}

const SERVICE_URL = (process.env.SERVICE_URL || "http://localhost:3100").replace(/\/$/, "");
const API_TOKEN = process.env.API_TOKEN;
const POLL_INTERVAL_MS = parseInt(process.env.POLL_INTERVAL_MS || "4000");
const POLL_LIMIT = parseInt(process.env.POLL_LIMIT || "25");

if (!API_TOKEN) {
  console.error("API_TOKEN is required");
  process.exit(1);
}

function auth(): HeadersInit {
  return { Authorization: `Bearer ${API_TOKEN}` };
}

async function poll(): Promise<PolledWebhook[]> {
  const res = await fetch(`${SERVICE_URL}/webhooks/poll?limit=${POLL_LIMIT}`, {
    headers: auth(),
  });
  if (!res.ok) {
    throw new Error(`poll failed: ${res.status} ${res.statusText}`);
  }
  const data = (await res.json()) as { webhooks: PolledWebhook[] };
  return data.webhooks;
}

async function markDelivered(id: string): Promise<void> {
  const res = await fetch(`${SERVICE_URL}/webhooks/${id}/delivered`, {
    method: "POST",
    headers: auth(),
  });
  if (!res.ok) {
    console.error(`mark delivered ${id} failed: ${res.status}`);
  }
}

async function handle(w: PolledWebhook): Promise<void> {
  const ctx: PayloadContext = {
    method: w.method,
    headers: w.headers,
    query: w.query,
    body: w.body,
    raw_body: w.raw_body,
    listener_name: w.listener_name,
  };

  const rendered = renderNotification(w.notification_config || {}, ctx);

  if (rendered) {
    await fireNotification(rendered);
    console.log(`[${w.listener_name}] ${rendered.title} — ${rendered.body.slice(0, 80)}`);
  } else {
    console.log(`[${w.listener_name}] ${w.id} suppressed by filter`);
  }

  await markDelivered(w.id);
}

let running = true;
process.on("SIGINT", () => {
  running = false;
  console.log("\nShutting down...");
});
process.on("SIGTERM", () => {
  running = false;
});

async function loop(): Promise<void> {
  console.log(`webhook-notify agent polling ${SERVICE_URL} every ${POLL_INTERVAL_MS}ms`);
  while (running) {
    try {
      const webhooks = await poll();
      for (const w of webhooks) {
        try {
          await handle(w);
        } catch (err) {
          console.error(`handle webhook ${w.id} failed:`, err);
        }
      }
    } catch (err) {
      console.error("poll cycle failed:", err);
    }
    await new Promise((r) => setTimeout(r, POLL_INTERVAL_MS));
  }
}

loop().then(() => process.exit(0));
