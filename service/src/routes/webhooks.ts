import { Router, type Request, type Response } from "express";
import rateLimit from "express-rate-limit";
import { query } from "../db/pool.js";
import { requireAccount } from "../middleware/auth.js";

const router = Router();

// Per-token burst limiter for the public ingest route — flood protection only.
// Keyed by token (not IP) so one noisy source can't exhaust another listener's budget.
const HOOK_BURST_PER_MINUTE = parseInt(process.env.HOOK_BURST_PER_MINUTE || "120");
const hookBurstLimiter = rateLimit({
  windowMs: 60_000,
  limit: HOOK_BURST_PER_MINUTE,
  keyGenerator: (req) => req.params.token,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: "Too many requests" },
});

const HEADER_ALLOWLIST = [
  "content-type",
  "user-agent",
  "x-github-event",
  "x-github-delivery",
  "x-gitlab-event",
  "x-slack-signature",
  "x-request-id",
  "x-webhook-id",
];

interface PayloadRow {
  id: string;
  listener_id: string;
  method: string;
  headers: Record<string, string> | null;
  query_params: Record<string, string> | null;
  body: unknown;
  raw_body: string | null;
  source_ip: string | null;
  received_at: string;
  delivered_at: string | null;
}

interface PayloadWithListener extends PayloadRow {
  listener_name: string;
  listener_token: string;
  notification_config: Record<string, unknown>;
}

async function ingest(req: Request, res: Response): Promise<void> {
  const { token } = req.params;
  try {
    const listenerResult = await query<{
      id: string;
      is_enabled: boolean;
      account_id: string;
    }>(
      `SELECT l.id, l.is_enabled, l.account_id
         FROM webhook_listeners l
        WHERE l.listener_token = $1`,
      [token]
    );

    if (listenerResult.rows.length === 0) {
      res.status(404).json({ error: "Webhook endpoint not found" });
      return;
    }
    const listener = listenerResult.rows[0];
    if (!listener.is_enabled) {
      res.status(403).json({ error: "Webhook endpoint is disabled" });
      return;
    }

    let jsonBody: unknown = null;
    let rawBody: string | null = null;
    if (req.body !== null && typeof req.body === "object" && Object.keys(req.body).length > 0) {
      jsonBody = req.body;
    } else if (typeof req.body === "string" && req.body.length > 0) {
      try {
        jsonBody = JSON.parse(req.body);
      } catch {
        rawBody = req.body;
      }
    }

    const safeHeaders: Record<string, string> = {};
    for (const key of HEADER_ALLOWLIST) {
      const v = req.headers[key];
      if (v) safeHeaders[key] = String(v);
    }

    const result = await query<{ id: string; received_at: string }>(
      `INSERT INTO webhook_payloads
         (listener_id, method, headers, query_params, body, raw_body, source_ip)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id, received_at`,
      [
        listener.id,
        req.method,
        Object.keys(safeHeaders).length > 0 ? safeHeaders : null,
        Object.keys(req.query).length > 0 ? req.query : null,
        jsonBody,
        rawBody,
        req.ip || req.socket.remoteAddress || null,
      ]
    );

    res.status(200).json({
      received: true,
      id: result.rows[0].id,
      timestamp: result.rows[0].received_at,
    });
  } catch (err) {
    console.error("Webhook ingest error:", err);
    res.status(500).json({ error: "Failed to process webhook" });
  }
}

router.all("/hook/:token", hookBurstLimiter, ingest);

router.get("/webhooks/poll", requireAccount, async (req: Request, res: Response) => {
  const limit = Math.min(parseInt(String(req.query.limit)) || 25, 100);
  try {
    const result = await query<PayloadWithListener>(
      `SELECT p.*,
              l.name AS listener_name,
              l.listener_token,
              l.notification_config
       FROM webhook_payloads p
       JOIN webhook_listeners l ON l.id = p.listener_id
       WHERE p.delivered_at IS NULL AND l.account_id = $1
       ORDER BY p.received_at ASC
       LIMIT $2`,
      [req.account!.id, limit]
    );

    res.json({
      webhooks: result.rows.map((p) => ({
        id: p.id,
        listener_id: p.listener_id,
        listener_name: p.listener_name,
        listener_token: p.listener_token,
        notification_config: p.notification_config,
        method: p.method,
        headers: p.headers,
        query: p.query_params,
        body: p.body,
        raw_body: p.raw_body,
        received_at: p.received_at,
      })),
      count: result.rows.length,
    });
  } catch (err) {
    console.error("Poll error:", err);
    res.status(500).json({ error: "Failed to poll webhooks" });
  }
});

router.post("/webhooks/:id/delivered", requireAccount, async (req: Request, res: Response) => {
  try {
    const result = await query(
      `UPDATE webhook_payloads p
         SET delivered_at = NOW()
        FROM webhook_listeners l
       WHERE p.listener_id = l.id
         AND p.id = $1
         AND l.account_id = $2
         AND p.delivered_at IS NULL
       RETURNING p.id`,
      [req.params.id, req.account!.id]
    );
    if (result.rowCount === 0) {
      res.status(404).json({ error: "Webhook not found or already delivered" });
      return;
    }
    res.json({ delivered: true, id: req.params.id });
  } catch (err) {
    console.error("Delivered error:", err);
    res.status(500).json({ error: "Failed to mark delivered" });
  }
});

router.get(
  "/webhooks/recent",
  requireAccount,
  async (req: Request, res: Response) => {
    const limit = Math.min(parseInt(String(req.query.limit)) || 50, 200);
    try {
      const result = await query<
        PayloadRow & {
          listener_name: string;
          listener_token: string;
          notification_config: Record<string, unknown>;
        }
      >(
        `SELECT p.*,
                l.name           AS listener_name,
                l.listener_token AS listener_token,
                l.notification_config AS notification_config
         FROM webhook_payloads p
         JOIN webhook_listeners l ON l.id = p.listener_id
         WHERE l.account_id = $1
         ORDER BY p.received_at DESC
         LIMIT $2`,
        [req.account!.id, limit]
      );
      res.json({
        webhooks: result.rows.map((p) => ({
          id: p.id,
          listener_id: p.listener_id,
          listener_name: p.listener_name,
          listener_token: p.listener_token,
          notification_config: p.notification_config,
          method: p.method,
          headers: p.headers,
          query: p.query_params,
          body: p.body,
          raw_body: p.raw_body,
          received_at: p.received_at,
          delivered_at: p.delivered_at,
        })),
      });
    } catch (err) {
      console.error("Recent activity error:", err);
      res.status(500).json({ error: "Failed to load activity" });
    }
  }
);

router.get(
  "/webhooks/listener/:listenerId/recent",
  requireAccount,
  async (req: Request, res: Response) => {
    const limit = Math.min(parseInt(String(req.query.limit)) || 20, 100);
    try {
      const result = await query<PayloadRow>(
        `SELECT p.*
         FROM webhook_payloads p
         JOIN webhook_listeners l ON l.id = p.listener_id
         WHERE p.listener_id = $1 AND l.account_id = $2
         ORDER BY p.received_at DESC
         LIMIT $3`,
        [req.params.listenerId, req.account!.id, limit]
      );
      res.json({
        webhooks: result.rows.map((p) => ({
          id: p.id,
          method: p.method,
          headers: p.headers,
          query: p.query_params,
          body: p.body,
          raw_body: p.raw_body,
          received_at: p.received_at,
          delivered_at: p.delivered_at,
        })),
      });
    } catch (err) {
      console.error("Recent error:", err);
      res.status(500).json({ error: "Failed to load recent webhooks" });
    }
  }
);

export default router;
