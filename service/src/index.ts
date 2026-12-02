import "dotenv/config";
import express, { type Request, type Response, type NextFunction } from "express";
import cors from "cors";
import helmet from "helmet";
import { createServer } from "http";
import { pool, query } from "./db/pool.js";
import { runMigrations } from "./db/migrate.js";
import { ensureBootstrapAccount } from "./db/bootstrap.js";
import listenersRouter from "./routes/listeners.js";
import webhooksRouter from "./routes/webhooks.js";
import { APP_NAME } from "./constants.js";

const app = express();
const port = parseInt(process.env.PORT || "3100");

// Behind a reverse proxy: trust one hop so req.ip reflects X-Forwarded-For
// (correct source_ip on stored payloads + satisfies express-rate-limit).
app.set("trust proxy", 1);

app.use(helmet());
app.use(
  cors({
    origin: process.env.NODE_ENV === "production" ? false : "*",
    credentials: true,
  })
);

app.use(express.json({ limit: "1mb" }));
app.use(express.urlencoded({ extended: true }));
app.use(express.text({ type: "text/*" }));

if (process.env.NODE_ENV !== "production") {
  app.use((req: Request, _res: Response, next: NextFunction) => {
    console.log(`${req.method} ${req.path}`);
    next();
  });
}

app.get("/health", async (_req: Request, res: Response) => {
  try {
    await query("SELECT 1");
    res.json({ status: "healthy", timestamp: new Date().toISOString() });
  } catch {
    res.status(503).json({ status: "unhealthy" });
  }
});

app.use("/listeners", listenersRouter);
app.use("/", webhooksRouter);

app.use((_req: Request, res: Response) => {
  res.status(404).json({ error: "Not found" });
});

app.use((err: Error, _req: Request, res: Response, _next: NextFunction) => {
  console.error("Unhandled error:", err);
  res.status(500).json({ error: "Internal server error" });
});

async function cleanupExpiredPayloads(): Promise<void> {
  const days = parseInt(process.env.PAYLOAD_RETENTION_DAYS || "14");
  try {
    const result = await query(
      `DELETE FROM webhook_payloads
         WHERE received_at < NOW() - INTERVAL '1 day' * $1
       RETURNING id`,
      [days]
    );
    if (result.rowCount && result.rowCount > 0) {
      console.log(`Cleaned up ${result.rowCount} expired payloads`);
    }
  } catch (err) {
    console.error("Cleanup error:", err);
  }
}

const server = createServer(app);

async function shutdown(): Promise<void> {
  console.log("Shutting down...");
  server.close(() => {
    pool.end().then(() => process.exit(0));
  });
}

process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

async function start(): Promise<void> {
  try {
    await query("SELECT 1");
    console.log("Database connected");
    await runMigrations();
    await ensureBootstrapAccount();
    await cleanupExpiredPayloads();
    setInterval(cleanupExpiredPayloads, 60 * 60 * 1000);
    server.listen(port, () => {
      console.log(`${APP_NAME} service listening on :${port}`);
      console.log(`Env: ${process.env.NODE_ENV || "development"}`);
    });
  } catch (err) {
    console.error("Startup failed:", err);
    process.exit(1);
  }
}

start();
