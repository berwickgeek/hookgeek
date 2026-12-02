import Mustache from "mustache";
import { JSONPath } from "jsonpath-plus";

export interface NotificationConfig {
  title?: string;
  body?: string;
  filter?: string;
  sound?: string;
  persist?: boolean;
}

export interface PayloadContext {
  method: string;
  headers: Record<string, string> | null;
  query: Record<string, string> | null;
  body: unknown;
  raw_body: string | null;
  listener_name: string;
}

export interface Rendered {
  title: string;
  body: string;
  sound?: string;
}

export function passesFilter(config: NotificationConfig, ctx: PayloadContext): boolean {
  if (!config.filter) return true;
  try {
    const matches = JSONPath({ path: config.filter, json: ctx, wrap: true });
    return Array.isArray(matches) && matches.length > 0;
  } catch (err) {
    console.error("Filter evaluation failed:", err);
    return false;
  }
}

function safeRender(template: string | undefined, ctx: PayloadContext, fallback: string): string {
  if (!template) return fallback;
  try {
    // Disable HTML escaping — notifications are plain text
    return Mustache.render(template, ctx, undefined, { escape: (v) => String(v) });
  } catch (err) {
    console.error("Template render failed:", err);
    return fallback;
  }
}

export function renderNotification(
  config: NotificationConfig,
  ctx: PayloadContext
): Rendered | null {
  if (!passesFilter(config, ctx)) return null;
  const title = safeRender(config.title, ctx, ctx.listener_name);
  const body = safeRender(config.body, ctx, summarize(ctx));
  return { title, body, sound: config.sound };
}

function summarize(ctx: PayloadContext): string {
  if (ctx.body && typeof ctx.body === "object") {
    return JSON.stringify(ctx.body).slice(0, 200);
  }
  if (ctx.raw_body) return ctx.raw_body.slice(0, 200);
  return `${ctx.method} hook received`;
}
