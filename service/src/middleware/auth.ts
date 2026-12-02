import type { Request, Response, NextFunction } from "express";
import { createHash } from "crypto";
import { query } from "../db/pool.js";

export interface Account {
  id: string;
  email: string;
}

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      account?: Account;
    }
  }
}

// Resolves a Bearer key to its owning account and attaches it as req.account.
// Every control-API query must filter by req.account.id so one account can
// never read or write another account's listeners or payloads.
export async function requireAccount(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  const auth = req.header("authorization");
  const provided = auth?.toLowerCase().startsWith("bearer ") ? auth.slice(7).trim() : null;
  if (!provided) {
    res.status(401).json({ error: "Unauthorized" });
    return;
  }

  const hash = createHash("sha256").update(provided).digest("hex");
  try {
    const { rows } = await query<Account & { key_id: string }>(
      `SELECT a.id, a.email, k.id AS key_id
         FROM api_keys k
         JOIN accounts a ON a.id = k.account_id
        WHERE k.token_hash = $1 AND k.revoked_at IS NULL`,
      [hash]
    );
    if (rows.length === 0) {
      res.status(401).json({ error: "Unauthorized" });
      return;
    }

    req.account = { id: rows[0].id, email: rows[0].email };
    // fire-and-forget last_used_at bump
    void query(`UPDATE api_keys SET last_used_at = NOW() WHERE id = $1`, [rows[0].key_id]);
    next();
  } catch (err) {
    console.error("Auth lookup error:", err);
    res.status(500).json({ error: "Auth check failed" });
  }
}
