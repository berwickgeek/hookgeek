import pg from "pg";

const { Pool } = pg;

// TLS is opt-in via DATABASE_SSL, because whether the server speaks it is a property of the
// deployment, not something worth guessing from the connection string (a hostname substring
// check is a trap: it silently stops matching the moment you change hosting provider).
//
//   unset / "false"  no TLS. Correct when Postgres is reached over a private network (a
//                    Docker Compose network, a VPC) where nothing is in the path and the
//                    server does not serve TLS.
//   "true"           TLS with normal certificate verification.
//   "no-verify"      TLS without verifying the certificate. Needed by managed providers that
//                    present a self-signed cert. Encrypts, but does not authenticate the
//                    server, so only use it when the provider gives you no CA.
//
// A sslmode=require in DATABASE_URL is honoured as "no-verify", matching libpq, where require
// means encrypt but do not verify.
function sslConfig(): pg.PoolConfig["ssl"] {
  const mode = (process.env.DATABASE_SSL ?? "").toLowerCase();
  if (mode === "true" || mode === "verify") return {};
  if (mode === "no-verify") return { rejectUnauthorized: false };
  if (mode === "" && /[?&]sslmode=require\b/.test(process.env.DATABASE_URL ?? "")) {
    return { rejectUnauthorized: false };
  }
  return undefined;
}

export const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: sslConfig(),
});

export async function query<T extends pg.QueryResultRow = pg.QueryResultRow>(
  text: string,
  params?: unknown[]
): Promise<pg.QueryResult<T>> {
  return pool.query<T>(text, params as never);
}
