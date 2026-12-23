import { comparePhotos, poses, type Pair } from "./check-in.ts";
import { nameEquipment } from "./equipment.ts";
import type { Limiter } from "./limits.ts";
import { NoAnswer, type Ask } from "./model.ts";
import { maxPhotoBytes, readPhoto } from "./photo.ts";
import { privacyPage, type Publisher } from "./privacy.ts";

export type App = (request: Request, address: string) => Promise<Response>;

export type AppOptions = {
  /** Missing when no API key is set. Photo questions then answer 503. */
  ask?: Ask;
  limiter: Limiter;
  publisher?: Publisher;
  /** Gets one line per request. Never anything about the person or photo. */
  log?: (line: string) => void;
};

const maxBody = { "/v1/equipment": maxPhotoBytes * 1.4, "/v1/check-in": 4_400_000 };

class Refused extends Error {
  readonly status: number;

  constructor(status: number, code: string) {
    super(code);
    this.status = status;
  }
}

export function createApp({ ask, limiter, publisher, log = () => {} }: AppOptions): App {
  async function answer(request: Request, address: string): Promise<Response> {
    const path = new URL(request.url).pathname.replace(/(.)\/$/, "$1");
    if (path === "/health") return json({ ok: true, recognition: ask !== undefined });
    if (path === "/privacy" && publisher) {
      return new Response(privacyPage(publisher), {
        headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=3600" },
      });
    }
    if (path !== "/v1/equipment" && path !== "/v1/check-in") throw new Refused(404, "not_found");
    if (request.method !== "POST") throw new Refused(405, "use_post");
    if (!ask) throw new Refused(503, "not_configured");

    const install = request.headers.get("x-pal-install") ?? "";
    if (!/^[0-9a-f]{32}$/.test(install)) throw new Refused(400, "bad_install");
    const body = await readJson(request, maxBody[path]);
    if (path === "/v1/equipment") {
      const photo = readPhoto(body.image);
      if (!photo) throw new Refused(400, "bad_photo");
      await allow(address, install);
      return json(await nameEquipment(ask, photo));
    }
    const pairs = readPairs(body.pairs);
    const days = body.days;
    if (!pairs || !Number.isInteger(days) || (days as number) < 1 || (days as number) > 20_000) {
      throw new Refused(400, "bad_photos");
    }
    await allow(address, install);
    return json(await comparePhotos(ask, pairs, days as number));
  }

  async function allow(address: string, install: string): Promise<void> {
    if (!(await limiter.allow({ address, install }))) throw new Refused(429, "daily_limit");
  }

  return async (request, address) => {
    const started = performance.now();
    let response: Response;
    let note = "";
    try {
      response = await answer(request, address);
    } catch (error) {
      if (error instanceof Refused) {
        note = error.message;
        response = json({ error: error.message }, error.status);
      } else {
        // The reason of a NoAnswer is written by this server. Any other error
        // could carry private text, so only its kind is logged.
        note = error instanceof NoAnswer ? error.message : `error ${(error as Error)?.name}`;
        response = json({ error: "no_answer" }, 502);
      }
    }
    const path = new URL(request.url).pathname.slice(0, 40).replace(/[^\w/.-]/g, "?");
    const time = Math.round(performance.now() - started);
    log(`${request.method} ${path} ${response.status} ${time}ms${note ? ` (${note})` : ""}`);
    return response;
  };
}

function readPairs(value: unknown): Pair[] | null {
  if (!Array.isArray(value) || value.length < 1 || value.length > poses.length) return null;
  const pairs: Pair[] = [];
  for (const item of value) {
    if (typeof item !== "object" || item === null) return null;
    const { pose, before, after } = item as Record<string, unknown>;
    const known = poses.find((name) => name === pose);
    const first = readPhoto(before);
    const second = readPhoto(after);
    if (!known || !first || !second || pairs.some((pair) => pair.pose === known)) return null;
    pairs.push({ pose: known, before: first, after: second });
  }
  return pairs;
}

/** Reads a JSON object and stops as soon as it gets too big. */
async function readJson(request: Request, limit: number): Promise<Record<string, unknown>> {
  if (Number(request.headers.get("content-length") ?? 0) > limit) throw new Refused(413, "too_big");
  const chunks: Uint8Array[] = [];
  let size = 0;
  for await (const chunk of (request.body ?? []) as AsyncIterable<Uint8Array>) {
    size += chunk.byteLength;
    if (size > limit) throw new Refused(413, "too_big");
    chunks.push(chunk);
  }
  try {
    const value: unknown = JSON.parse(Buffer.concat(chunks).toString("utf8"));
    if (typeof value === "object" && value !== null && !Array.isArray(value)) return value as Record<string, unknown>;
  } catch {
    // Falls through to the same answer.
  }
  throw new Refused(400, "bad_json");
}

function json(value: unknown, status = 200): Response {
  return Response.json(value, { status, headers: { "cache-control": "no-store" } });
}
