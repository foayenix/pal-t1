import { createHmac, randomBytes } from "node:crypto";

/** Counts requests per key and day. */
export interface Counter {
  /** Adds one to every key and returns the new counts, in the same order. */
  add(day: string, keys: string[]): Promise<number[]>;
}

/** Fine for one server that keeps running. Forgets everything on a restart. */
export class MemoryCounter implements Counter {
  #day = "";
  readonly #counts = new Map<string, number>();

  async add(day: string, keys: string[]): Promise<number[]> {
    if (day !== this.#day) {
      this.#day = day;
      this.#counts.clear();
    }
    return keys.map((key) => {
      const count = (this.#counts.get(key) ?? 0) + 1;
      this.#counts.set(key, count);
      return count;
    });
  }
}

/** Shared between servers, through the REST API of Upstash Redis. */
export class UpstashCounter implements Counter {
  readonly #url: string;
  readonly #token: string;

  constructor(url: string, token: string) {
    this.#url = url;
    this.#token = token;
  }

  async add(day: string, keys: string[]): Promise<number[]> {
    const names = keys.map((key) => `pal:${day}:${key}`);
    const response = await fetch(`${this.#url}/pipeline`, {
      method: "POST",
      headers: { authorization: `Bearer ${this.#token}`, "content-type": "application/json" },
      body: JSON.stringify([
        ...names.map((name) => ["INCR", name]),
        ...names.map((name) => ["EXPIRE", name, 2 * 24 * 60 * 60]),
      ]),
      signal: AbortSignal.timeout(3000),
    });
    if (!response.ok) throw new Error(`Counter answered ${response.status}`);
    const results = (await response.json()) as { result?: unknown }[];
    return names.map((_, index) => {
      const count = Number(results[index]?.result);
      if (!Number.isFinite(count)) throw new Error("Counter gave no number");
      return count;
    });
  }
}

export type Limits = {
  /** Everyone together. This is what caps the bill. */
  total: number;
  /** One internet address. A whole gym can share one. */
  address: number;
  /** One install of the app. */
  install: number;
};

/**
 * Decides whether a request may go on. The total is counted first, so a flood
 * of made-up installs stops there.
 */
export class Limiter {
  readonly #counter: Counter;
  readonly #limits: Limits;
  readonly #secret: string;

  /** `secret` makes the stored address codes useless to anyone else. */
  constructor(counter: Counter, limits: Limits, secret = randomBytes(32).toString("hex")) {
    this.#counter = counter;
    this.#limits = limits;
    this.#secret = secret;
  }

  async allow(who: { address: string; install: string }, now = new Date()): Promise<boolean> {
    const day = now.toISOString().slice(0, 10);
    const [total] = await this.#counter.add(day, ["total"]);
    if (total! > this.#limits.total) return false;
    const [address, install] = await this.#counter.add(day, [
      `a:${this.#code(day, network(who.address))}`,
      `i:${this.#code(day, who.install)}`,
    ]);
    return address! <= this.#limits.address && install! <= this.#limits.install;
  }

  #code(day: string, value: string): string {
    return createHmac("sha256", this.#secret).update(`${day}|${value}`).digest("base64url").slice(0, 22);
  }
}

/** One home or phone gets a whole block of IPv6 addresses, so count the block. */
function network(address: string): string {
  if (!address.includes(":") || address.includes(".")) return address;
  const [head = "", tail = ""] = address.split("::");
  const start = head ? head.split(":") : [];
  const end = tail ? tail.split(":") : [];
  const missing = address.includes("::") ? 8 - start.length - end.length : 0;
  const parts = [...start, ...Array<string>(Math.max(0, missing)).fill("0"), ...end];
  return parts.slice(0, 4).map((part) => parseInt(part || "0", 16).toString(16)).join(":");
}
