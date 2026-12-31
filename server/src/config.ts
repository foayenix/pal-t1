import { createApp, type App } from "./app.ts";
import { Limiter, MemoryCounter, UpstashCounter } from "./limits.ts";
import { createAsk, defaultModel } from "./model.ts";

/** Builds the app from environment variables. See .env.example. */
export function appFrom(env: Record<string, string | undefined>): App {
  const url = env.UPSTASH_REDIS_REST_URL ?? env.KV_REST_API_URL;
  const token = env.UPSTASH_REDIS_REST_TOKEN ?? env.KV_REST_API_TOKEN;
  const counter = url && token ? new UpstashCounter(url, token) : new MemoryCounter();
  const limits = {
    total: count(env.PAL_DAILY_TOTAL, 500),
    address: count(env.PAL_DAILY_PER_ADDRESS, 200),
    install: count(env.PAL_DAILY_PER_INSTALL, 40),
  };
  const { PAL_PUBLISHER: name, PAL_CONTACT_EMAIL: email } = env;
  const stores = { play: link(env.PAL_PLAY_URL), apple: link(env.PAL_APP_STORE_URL), testflight: link(env.PAL_TESTFLIGHT_URL) };
  return createApp({
    ask: env.ANTHROPIC_API_KEY ? createAsk({ model: env.PAL_MODEL || defaultModel }) : undefined,
    limiter: new Limiter(counter, limits, token),
    publisher: name ? { name, email: email || undefined } : undefined,
    stores,
    log: console.log,
  });
}

function count(text: string | undefined, fallback: number): number {
  if (!text) return fallback;
  const value = Number(text);
  if (!Number.isInteger(value) || value < 0) throw new Error(`Not a whole number: ${text}`);
  return value;
}

function link(text: string | undefined): string | undefined {
  if (!text) return undefined;
  if (!/^https:\/\/\S+$/.test(text)) throw new Error(`Not a web address: ${text}`);
  return text;
}
