// Mint an additional API key, for a new or existing account.
//
//   npm run create-key -- --email you@example.com [--label "CI"] [--name "Your Name"]
//
// Finds the account by email (case-insensitive) or creates one, inserts a new
// api_keys row, and prints the plaintext key once. Only the hash is stored.
import "dotenv/config";
import { randomBytes, createHash } from "crypto";
import { pool, query } from "../db/pool.js";
import { runMigrations } from "../db/migrate.js";
import { API_KEY_PREFIX } from "../constants.js";

function arg(name: string): string | undefined {
  const i = process.argv.indexOf(`--${name}`);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

async function main(): Promise<void> {
  const email = arg("email");
  if (!email) {
    console.error('Usage: npm run create-key -- --email you@example.com [--label "CI"] [--name "Your Name"]');
    process.exitCode = 1;
    return;
  }
  const label = arg("label") || "CLI-generated key";
  const name = arg("name") || null;

  await runMigrations();

  const found = await query<{ id: string }>(
    `SELECT id FROM accounts WHERE lower(email) = lower($1)`,
    [email]
  );
  let accountId: string;
  if (found.rows.length > 0) {
    accountId = found.rows[0].id;
  } else {
    const created = await query<{ id: string }>(
      `INSERT INTO accounts (email, name) VALUES ($1, $2) RETURNING id`,
      [email, name]
    );
    accountId = created.rows[0].id;
    console.log(`Created account for ${email}`);
  }

  const apiKey = API_KEY_PREFIX + randomBytes(24).toString("base64url");
  const hash = createHash("sha256").update(apiKey).digest("hex");
  await query(
    `INSERT INTO api_keys (account_id, token_hash, label) VALUES ($1, $2, $3)`,
    [accountId, hash, label]
  );

  console.log(`\nAPI key for ${email} (${label}):\n`);
  console.log(`  ${apiKey}\n`);
  console.log("This is shown once. Store it now (Mac app Settings, or your client's config).");
}

main()
  .catch((err) => {
    console.error("create-key failed:", err);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
