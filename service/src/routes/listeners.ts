import { Router, type Request, type Response } from "express";
import rateLimit from "express-rate-limit";
import { v4 as uuidv4 } from "uuid";
import { query } from "../db/pool.js";
import { requireAccount } from "../middleware/auth.js";
import { suggestTemplate, aiConfigured } from "../ai.js";
import { LISTENER_TOKEN_PREFIX } from "../constants.js";

const router = Router();
router.use(requireAccount);

// GET /listeners/me — lets a client (the Mac app's settings screen, a curl
// check) confirm a server URL + API key pair actually resolves to an account.
router.get("/me", (req: Request, res: Response) => {
  res.json({ id: req.account!.id, email: req.account!.email });
});

// AI template suggestion: bounded per account (Anthropic calls cost money).
const suggestLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  limit: 40,
  keyGenerator: (req) => req.account?.id ?? req.ip ?? "anon",
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: "Too many suggestions; try again later." },
});

// POST /listeners/suggest-template { sample } → { title, body, filter }
router.post("/suggest-template", suggestLimiter, async (req: Request, res: Response) => {
  if (!aiConfigured()) {
    res.status(503).json({ error: "AI suggestions not configured" });
    return;
  }
  const sample = (req.body as { sample?: unknown }).sample ?? req.body;
  try {
    const suggestion = await suggestTemplate(sample);
    res.json(suggestion);
  } catch (err) {
    console.error("Suggest-template error:", err);
    res.status(502).json({ error: "Failed to generate suggestion" });
  }
});

interface ListenerRow {
  id: string;
  listener_token: string;
  name: string;
  description: string | null;
  is_enabled: boolean;
  notification_config: Record<string, unknown>;
  created_at: string;
  updated_at: string;
}

interface ListenerRowWithCounts extends ListenerRow {
  undelivered_count: number;
  total_received: number;
}

interface NotificationConfig {
  title?: string;
  body?: string;
  filter?: string;
  sound?: string;
  persist?: boolean;
}

function shape(l: ListenerRowWithCounts | ListenerRow) {
  return {
    id: l.id,
    listener_token: l.listener_token,
    name: l.name,
    description: l.description,
    is_enabled: l.is_enabled,
    notification_config: l.notification_config,
    undelivered_count: "undelivered_count" in l ? l.undelivered_count : undefined,
    total_received: "total_received" in l ? l.total_received : undefined,
    created_at: l.created_at,
    updated_at: l.updated_at,
    hook_path: `/hook/${l.listener_token}`,
  };
}

router.get("/", async (req: Request, res: Response) => {
  try {
    const result = await query<ListenerRowWithCounts>(
      `SELECT l.*,
              COALESCE(u.count, 0)::int AS undelivered_count,
              COALESCE(t.count, 0)::int AS total_received
       FROM webhook_listeners l
       LEFT JOIN (
         SELECT listener_id, COUNT(*) AS count
         FROM webhook_payloads
         WHERE delivered_at IS NULL
         GROUP BY listener_id
       ) u ON u.listener_id = l.id
       LEFT JOIN (
         SELECT listener_id, COUNT(*) AS count
         FROM webhook_payloads
         GROUP BY listener_id
       ) t ON t.listener_id = l.id
       WHERE l.account_id = $1
       ORDER BY l.created_at DESC`,
      [req.account!.id]
    );
    res.json({ listeners: result.rows.map(shape) });
  } catch (err) {
    console.error("List listeners error:", err);
    res.status(500).json({ error: "Failed to list listeners" });
  }
});

router.post("/", async (req: Request, res: Response) => {
  const { name, description, notification_config, is_enabled } = req.body as {
    name?: string;
    description?: string;
    notification_config?: NotificationConfig;
    is_enabled?: boolean;
  };

  if (!name || typeof name !== "string" || !name.trim()) {
    res.status(400).json({ error: "name is required" });
    return;
  }

  try {
    const listenerToken = `${LISTENER_TOKEN_PREFIX}${uuidv4().replace(/-/g, "")}`;
    const result = await query<ListenerRow>(
      `INSERT INTO webhook_listeners
         (account_id, listener_token, name, description, notification_config, is_enabled)
       VALUES ($1, $2, $3, $4, $5, COALESCE($6, true))
       RETURNING *`,
      [
        req.account!.id,
        listenerToken,
        name.trim(),
        description ?? null,
        notification_config ?? {},
        is_enabled,
      ]
    );
    res.status(201).json(shape(result.rows[0]));
  } catch (err) {
    console.error("Create listener error:", err);
    res.status(500).json({ error: "Failed to create listener" });
  }
});

router.get("/:id", async (req: Request, res: Response) => {
  try {
    const result = await query<ListenerRowWithCounts>(
      `SELECT l.*,
              COALESCE(u.count, 0)::int AS undelivered_count,
              COALESCE(t.count, 0)::int AS total_received
       FROM webhook_listeners l
       LEFT JOIN (
         SELECT listener_id, COUNT(*) AS count
         FROM webhook_payloads
         WHERE delivered_at IS NULL
         GROUP BY listener_id
       ) u ON u.listener_id = l.id
       LEFT JOIN (
         SELECT listener_id, COUNT(*) AS count
         FROM webhook_payloads
         GROUP BY listener_id
       ) t ON t.listener_id = l.id
       WHERE l.id = $1 AND l.account_id = $2`,
      [req.params.id, req.account!.id]
    );

    if (result.rows.length === 0) {
      res.status(404).json({ error: "Listener not found" });
      return;
    }
    res.json(shape(result.rows[0]));
  } catch (err) {
    console.error("Get listener error:", err);
    res.status(500).json({ error: "Failed to get listener" });
  }
});

router.patch("/:id", async (req: Request, res: Response) => {
  const { name, description, notification_config, is_enabled } = req.body as {
    name?: string;
    description?: string;
    notification_config?: NotificationConfig;
    is_enabled?: boolean;
  };

  try {
    const result = await query<ListenerRow>(
      `UPDATE webhook_listeners
         SET name = COALESCE($2, name),
             description = COALESCE($3, description),
             notification_config = COALESCE($4, notification_config),
             is_enabled = COALESCE($5, is_enabled)
       WHERE id = $1 AND account_id = $6
       RETURNING *`,
      [req.params.id, name?.trim(), description, notification_config, is_enabled, req.account!.id]
    );

    if (result.rows.length === 0) {
      res.status(404).json({ error: "Listener not found" });
      return;
    }
    res.json(shape(result.rows[0]));
  } catch (err) {
    console.error("Update listener error:", err);
    res.status(500).json({ error: "Failed to update listener" });
  }
});

router.delete("/:id", async (req: Request, res: Response) => {
  try {
    const result = await query(
      "DELETE FROM webhook_listeners WHERE id = $1 AND account_id = $2 RETURNING id",
      [req.params.id, req.account!.id]
    );
    if (result.rowCount === 0) {
      res.status(404).json({ error: "Listener not found" });
      return;
    }
    res.status(204).send();
  } catch (err) {
    console.error("Delete listener error:", err);
    res.status(500).json({ error: "Failed to delete listener" });
  }
});

export default router;
