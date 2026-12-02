// Self-hoster auth bootstrap: turns ADMIN_API_TOKEN into a working account + key
// at startup, so a fresh install is usable with zero manual setup. Idempotent —
// safe to run on every boot.
import { createHash } from "crypto";
import { query } from "./pool.js";
import { APP_NAME } from "../constants.js";

export async function ensureBootstrapAccount(): Promise<void> {
  const token = process.env.ADMIN_API_TOKEN || process.env.API_TOKEN;
  if (!token) {
    console.log(
      "ADMIN_API_TOKEN not set — no bootstrap account created. " +
        "Set it to a long random value, or mint a key with `npm run create-key`."
    );
    return;
  }

  const hash = createHash("sha256").update(token).digest("hex");
  const existing = await query<{ id: string }>(
    `SELECT id FROM api_keys WHERE token_hash = $1 AND revoked_at IS NULL`,
    [hash]
  );
  if (existing.rows.length > 0) return; // already bootstrapped with this token

  const email = process.env.ADMIN_EMAIL || `admin@${APP_NAME}.local`;
  const accountResult = await query<{ id: string }>(
    `INSERT INTO accounts (email, name)
          VALUES ($1, $2)
     ON CONFLICT (lower(email)) DO UPDATE SET email = EXCLUDED.email
       RETURNING id`,
    [email, "Default account"]
  );
  const accountId = accountResult.rows[0].id;

  await query(
    `INSERT INTO api_keys (account_id, token_hash, label)
          VALUES ($1, $2, $3)
     ON CONFLICT (token_hash) DO NOTHING`,
    [accountId, hash, "Bootstrap token (ADMIN_API_TOKEN)"]
  );
  console.log(`Bootstrap account ready (${email}); API key seeded from ADMIN_API_TOKEN.`);
}
