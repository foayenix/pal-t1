import assert from "node:assert/strict";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { test } from "node:test";

import { Limiter, MemoryCounter, UpstashCounter, type Counter } from "../src/limits.ts";

const monday = new Date("2026-03-02T10:00:00Z");
const tuesday = new Date("2026-03-03T10:00:00Z");

test("each limit counts on its own and starts again the next day", async () => {
  const limiter = new Limiter(new MemoryCounter(), { total: 6, address: 3, install: 2 });
  const ask = (address: string, install: string, now = monday) => limiter.allow({ address, install }, now);
  assert.equal(await ask("a", "one"), true);
  assert.equal(await ask("a", "one"), true);
  assert.equal(await ask("a", "one"), false); // install
  assert.equal(await ask("a", "two"), false); // address
  assert.equal(await ask("b", "two"), true);
  assert.equal(await ask("c", "three"), true);
  assert.equal(await ask("d", "four"), false); // total
  assert.equal(await ask("a", "one", tuesday), true);
});

test("addresses and installs are never stored as they are", async () => {
  const seen: string[] = [];
  const counter: Counter = {
    add: async (_, keys) => {
      seen.push(...keys);
      return keys.map(() => 1);
    },
  };
  await new Limiter(counter, { total: 9, address: 9, install: 9 }).allow({ address: "203.0.113.9", install: "abc" }, monday);
  assert.equal(seen.length, 3);
  assert.ok(!seen.join().includes("203.0") && !seen.join().includes("abc"));
});

test("a block of IPv6 addresses counts as one", async () => {
  const limiter = new Limiter(new MemoryCounter(), { total: 99, address: 2, install: 99 });
  const ask = (address: string) => limiter.allow({ address, install: "x" }, monday);
  assert.equal(await ask("2001:db8:1:2:aaaa::1"), true);
  assert.equal(await ask("2001:0db8:0001:0002::ffff"), true);
  assert.equal(await ask("2001:db8:1:2::3"), false);
  assert.equal(await ask("2001:db8:1:3::3"), true);
  assert.equal(await ask("::ffff:192.0.2.1"), true);
  assert.equal(await ask("::1"), true);
});

test("the shared counter speaks Upstash's pipeline format", async () => {
  const bodies: unknown[] = [];
  const server = createServer((request, response) => {
    let text = "";
    request.on("data", (part) => (text += part));
    request.on("end", () => {
      assert.equal(request.url, "/pipeline");
      assert.equal(request.headers.authorization, "Bearer token");
      const commands = JSON.parse(text) as unknown[][];
      bodies.push(commands);
      response.end(JSON.stringify(commands.map((_, index) => ({ result: index + 4 }))));
    });
  });
  await new Promise<void>((done) => server.listen(0, "127.0.0.1", done));
  const url = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  try {
    const counts = await new UpstashCounter(url, "token").add("2026-03-02", ["total", "a:1"]);
    assert.deepEqual(counts, [4, 5]);
    assert.deepEqual(bodies[0], [
      ["INCR", "pal:2026-03-02:total"],
      ["INCR", "pal:2026-03-02:a:1"],
      ["EXPIRE", "pal:2026-03-02:total", 172800],
      ["EXPIRE", "pal:2026-03-02:a:1", 172800],
    ]);
  } finally {
    server.close();
  }
});
