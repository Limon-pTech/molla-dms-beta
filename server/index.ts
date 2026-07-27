/**
 * DMS REST API — Bun + PostgreSQL. Flutter APK calls this API; DB credentials stay on the server.
 *
 * Copy .env.example to .env (Bun loads it automatically).
 * Run: bun install && bun run start
 */

import { Pool } from "pg";
import { mkdirSync, existsSync, appendFileSync } from "fs";
import { join } from "path";
import { runRouter } from "./routes/index.js";
import { wrapPoolWithQueryLogger } from "./utils/queryLogger.js";

const API_DEBUG_PERSISTENT = process.env.API_DEBUG_PERSISTENT === "true";
const PORT = Number(process.env.PORT || 3000);
const API_KEY = process.env.API_KEY || "";

const LOG_DIR = process.env.LOG_DIR || "./logs";
const LOG_LEVEL = process.env.LOG_LEVEL || "INFO";

if (!existsSync(LOG_DIR)) {
  mkdirSync(LOG_DIR, { recursive: true });
}

let LOG_FILE = API_DEBUG_PERSISTENT
  ? join(LOG_DIR, `api-debug.log`)
  : join(LOG_DIR, `api-debug-${new Date().toISOString().slice(0, 10)}.log`);
let lastLogDate = new Date().toISOString().slice(0, 10);

function checkDateChange(): void {
  if (API_DEBUG_PERSISTENT) return;
  const today = new Date().toISOString().slice(0, 10);
  if (today !== lastLogDate) {
    lastLogDate = today;
    LOG_FILE = join(LOG_DIR, `api-debug-${today}.log`);
  }
}

type LogLevel = "DEBUG" | "INFO" | "WARN" | "ERROR";

const LOG_LEVELS: Record<LogLevel, number> = {
  DEBUG: 0,
  INFO: 1,
  WARN: 2,
  ERROR: 3,
};

function shouldLog(level: LogLevel): boolean {
  return LOG_LEVELS[level] >= LOG_LEVELS[LOG_LEVEL as LogLevel];
}

function formatLogMessage(level: LogLevel, message: string, meta?: Record<string, unknown>): string {
  const timestamp = new Date().toISOString();
  const metaStr = meta ? ` ${JSON.stringify(meta)}` : "";
  return `[${timestamp}] [${level}] ${message}${metaStr}\n`;
}

function log(level: LogLevel, message: string, meta?: Record<string, unknown>): void {
  if (!shouldLog(level)) return;
  checkDateChange();
  const logEntry = formatLogMessage(level, message, meta);
  try {
    appendFileSync(LOG_FILE, logEntry);
  } catch {
    // ignore file write failures
  }
}

const logger = {
  debug: (msg: string, meta?: Record<string, unknown>) => log("DEBUG", msg, meta),
  info: (msg: string, meta?: Record<string, unknown>) => log("INFO", msg, meta),
  warn: (msg: string, meta?: Record<string, unknown>) => log("WARN", msg, meta),
  error: (msg: string, meta?: Record<string, unknown>) => log("ERROR", msg, meta),
  request: (req: Request, path: string, statusCode: number, durationMs: number, error?: string) => {
    const meta: Record<string, unknown> = {
      method: req.method,
      path,
      status: statusCode,
      duration: `${durationMs}ms`,
      userAgent: req.headers.get("user-agent") || "unknown",
    };
    if (error) meta.error = error;
    log(statusCode >= 400 ? "ERROR" : "INFO", "API Request", meta);
  },
};

async function logResponse(req: Request, path: string, startTime: number, response: Response, error?: string): Promise<Response> {
  const duration = Date.now() - startTime;
  logger.request(req, path, response.status, duration, error);

  let responseBody: unknown = null;
  let finalResponse = response;

  try {
    const contentType = response.headers.get("Content-Type") || "";
    if (contentType.includes("application/json")) {
      const text = await response.text();
      try {
        responseBody = JSON.parse(text);
      } catch {
        responseBody = text;
      }
      finalResponse = new Response(JSON.stringify(responseBody), {
        status: response.status,
        headers: response.headers,
      });
    }
  } catch {
    // ignore body read failures
  }

  const responseMeta = {
    method: req.method,
    path,
    status: response.status,
    duration: `${duration}ms`,
    body: responseBody,
    ...(error ? { error } : {}),
  };
  log("INFO", "API Response", responseMeta);
  return finalResponse;
}

const pool = new Pool({
  host: process.env.PGHOST || "127.0.0.1",
  port: Number(process.env.PGPORT || 5432),
  database: process.env.PGDATABASE || "da_mstril",
  user: process.env.PGUSER || "dmsuser",
  password: process.env.PGPASSWORD || "",
  ssl: process.env.PGSSL === "true" ? { rejectUnauthorized: false } : false,
});

const wrappedPool = wrapPoolWithQueryLogger(pool, (sql, params) => {
  logger.debug("Query", { sql, params });
});

const corsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, PATCH, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, X-API-Key",
};

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...corsHeaders },
  });
}

function errMessage(e: unknown): string {
  return e instanceof Error ? e.message : String(e);
}

async function readJson(req: Request): Promise<Record<string, unknown>> {
  try {
    const t = await req.text();
    if (!t) return {};
    return JSON.parse(t) as Record<string, unknown>;
  } catch {
    return {};
  }
}

function requireApiKey(req: Request): Response | null {
  if (!API_KEY) return null;
  if (req.headers.get("x-api-key") !== API_KEY) {
    return json({ error: "Invalid or missing X-API-Key" }, 401);
  }
  return null;
}

async function handleFetch(req: Request): Promise<Response> {
  const startTime = Date.now();

  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  const url = new URL(req.url);
  const rawPath = url.pathname;
  const path = rawPath.replace(/\/+$/, "") || "/";

  logger.debug("Incoming request", { method: req.method, path, url: req.url });

  if (path === "/") {
    return json({
      ok: true,
      service: "dms-api",
      health: "/health",
      hint: "API routes are under /api/* (e.g. POST /api/login). Open /health to verify the server.",
    });
  }

  if (path === "/health" || path === "/api/health") {
    return json({ ok: true });
  }

  const denied = requireApiKey(req);
  if (denied) {
    logger.request(req, path, 401, Date.now() - startTime, "Invalid or missing API key");
    return denied;
  }

  try {
    const deps = {
      pool: wrappedPool,
      json,
      readJson,
      errMessage,
      logger,
    };

    const response = await runRouter(deps, req, url, path, startTime);
    return await logResponse(req, path, startTime, response);
  } catch (e) {
    const errorMsg = errMessage(e);
    logger.error("Unhandled exception", { error: errorMsg, path, method: req.method });
    logger.request(req, path, 500, Date.now() - startTime, errorMsg);
    return json({ error: errorMsg }, 500);
  }
}

try {
  await pool.query("SELECT 1");
  logger.info("PostgreSQL connection established");
} catch (err) {
  logger.error("PostgreSQL connection failed", { error: errMessage(err) });
  process.exit(1);
}

Bun.serve({
  hostname: "0.0.0.0",
  port: PORT,
  fetch: handleFetch,
});

logger.info(`DMS API (Bun) started`, { port: PORT, logLevel: LOG_LEVEL, logDir: LOG_DIR });
