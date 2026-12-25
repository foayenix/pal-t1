import assert from "node:assert/strict";
import { describe, test } from "node:test";

import { createApp, type AppOptions } from "../src/app.ts";
import { Limiter, MemoryCounter } from "../src/limits.ts";
import { NoAnswer, type Ask } from "../src/model.ts";
import { fakeAsk, install, jpeg } from "./helpers.ts";

const plenty = () => new Limiter(new MemoryCounter(), { total: 100, address: 100, install: 100 });

function start(options: Partial<AppOptions> = {}) {
  const lines: string[] = [];
  const app = createApp({ limiter: plenty(), log: (line) => lines.push(line), ...options });
  const send = (path: string, body?: unknown, headers: Record<string, string> = {}) =>
    app(
      new Request(`https://pal.test${path}`, body === undefined
        ? {}
        : {
            method: "POST",
            headers: { "x-pal-install": install, ...headers },
            body: typeof body === "string" ? body : JSON.stringify(body),
          }),
      "203.0.113.9",
    );
  return { send, lines };
}

const legPress = { match: "sure", equipment: ["leg_press"], other: null };

describe("equipment", () => {
  test("names what is in the photo", async () => {
    const ask = fakeAsk(legPress);
    const response = await start({ ask }).send("/v1/equipment", { image: jpeg() });
    assert.equal(response.status, 200);
    assert.equal(response.headers.get("cache-control"), "no-store");
    assert.deepEqual(await response.json(), legPress);
    assert.match(ask.asked[0]!.instructions, /leg_press: Leg press/i);
  });

  test("two sure answers are a maybe, and doubles go", async () => {
    const ask = fakeAsk({ match: "sure", equipment: ["leg_press", "leg_press", "hack_squat"], other: null });
    const response = await start({ ask }).send("/v1/equipment", { image: jpeg() });
    assert.deepEqual(await response.json(), { match: "maybe", equipment: ["leg_press", "hack_squat"], other: null });
  });

  test("equipment the app does not know keeps a tidy name", async () => {
    const answer = (other: string) => ({ match: "none", equipment: [], other });
    const name = async (other: string) => {
      const response = await start({ ask: fakeAsk(answer(other)) }).send("/v1/equipment", { image: jpeg() });
      return ((await response.json()) as { other: string | null }).other;
    };
    assert.equal(await name("Vertical climber"), "Vertical climber");
    assert.equal(await name("<b>Climber</b>\n"), "b Climber /b");
    assert.equal(await name("x".repeat(200)), null);
    assert.equal(await name("  "), null);
  });

  test("an id that is not in the catalogue never gets out", async () => {
    const ask = fakeAsk({ match: "sure", equipment: ["flux_capacitor"], other: null });
    const response = await start({ ask }).send("/v1/equipment", { image: jpeg() });
    assert.equal(response.status, 502);
  });
});

describe("check-in", () => {
  const pair = { pose: "front", before: jpeg(), after: jpeg() };

  test("compares each pose, older photo first", async () => {
    const ask = fakeAsk({
      comparable: true,
      tips: ["light", "light", "distance", "pose"],
      areas: [
        { area: "chest", change: "more" },
        { area: "chest", change: "same" },
        { area: "legs", change: "unsure" },
      ],
    });
    const response = await start({ ask }).send("/v1/check-in", {
      days: 90,
      pairs: [pair, { ...pair, pose: "back" }],
    });
    assert.equal(response.status, 200);
    const answer = (await response.json()) as { tip: string; areas: unknown[] };
    assert.deepEqual(answer.areas, [
      { area: "chest", change: "more" },
      { area: "legs", change: "unsure" },
    ]);
    assert.match(answer.tip, /same light.*same distance/);
    assert.doesNotMatch(answer.tip, /same pose/);
    const parts = ask.asked[0]!.parts;
    assert.match(String(parts[0]), /90 days/);
    assert.deepEqual(parts.filter((part) => typeof part === "string").slice(1, 5), [
      "front, older:",
      "front, newer:",
      "back, older:",
      "back, newer:",
    ]);
  });

  test("photos that cannot be compared say nothing about muscles", async () => {
    const ask = fakeAsk({ comparable: false, tips: ["distance"], areas: [{ area: "arms", change: "more" }] });
    const response = await start({ ask }).send("/v1/check-in", { days: 30, pairs: [pair] });
    const answer = (await response.json()) as { comparable: boolean; areas: unknown[] };
    assert.equal(answer.comparable, false);
    assert.deepEqual(answer.areas, []);
  });

  test("refuses anything but up to three different poses", async () => {
    const ask = fakeAsk({ comparable: true, tips: [], areas: [] });
    const { send } = start({ ask });
    for (const body of [
      { days: 30, pairs: [] },
      { days: 30, pairs: [pair, pair] },
      { days: 30, pairs: [{ ...pair, pose: "legs" }] },
      { days: 30, pairs: [{ ...pair, after: "AAAA" }] },
      { days: 0, pairs: [pair] },
      { days: 1.5, pairs: [pair] },
      { pairs: [pair] },
      { days: 30, pairs: "front" },
      { days: 30, pairs: [null] },
    ]) {
      assert.equal((await send("/v1/check-in", body)).status, 400, JSON.stringify(body).slice(0, 80));
    }
    assert.equal(ask.asked.length, 0);
  });
});

describe("requests that go no further", () => {
  test("bad photos, bad JSON, bad installs and wrong paths", async () => {
    const ask = fakeAsk(legPress);
    const { send } = start({ ask });
    assert.equal((await send("/v1/equipment", { image: "not a photo" })).status, 400);
    assert.equal((await send("/v1/equipment", { image: jpeg(4000, 3000) })).status, 400);
    assert.equal((await send("/v1/equipment", {})).status, 400);
    assert.equal((await send("/v1/equipment", "{")).status, 400);
    assert.equal((await send("/v1/equipment", "[]")).status, 400);
    assert.equal((await send("/v1/equipment", { image: jpeg() }, { "x-pal-install": "me" })).status, 400);
    assert.equal((await send("/v1/equipment")).status, 405);
    assert.equal((await send("/v2/equipment", {})).status, 404);
    assert.equal((await send("/v1/equipment", { image: "A".repeat(3_000_000) })).status, 413);
    assert.equal(ask.asked.length, 0);
  });

  test("a body that grows too big is cut off without a length header", async () => {
    let sent = 0;
    const app = createApp({ ask: fakeAsk(legPress), limiter: plenty() });
    const response = await app(
      new Request("https://pal.test/v1/equipment", {
        method: "POST",
        headers: { "x-pal-install": install },
        duplex: "half",
        body: new ReadableStream({
          pull(controller) {
            sent += 1;
            controller.enqueue(new Uint8Array(100_000).fill(65));
          },
        }),
      } as RequestInit),
      "203.0.113.9",
    );
    assert.equal(response.status, 413);
    assert.ok(sent < 40, `${sent} chunks were read`);
  });

  test("the daily limit answers 429 before the model is asked", async () => {
    const ask = fakeAsk(legPress);
    const { send } = start({
      ask,
      limiter: new Limiter(new MemoryCounter(), { total: 100, address: 100, install: 2 }),
    });
    const codes = [];
    for (let i = 0; i < 3; i++) codes.push((await send("/v1/equipment", { image: jpeg() })).status);
    assert.deepEqual(codes, [200, 200, 429]);
    assert.equal(ask.asked.length, 2);
  });

  test("without a key every photo question answers 503", async () => {
    const { send } = start();
    assert.equal((await send("/v1/equipment", { image: jpeg() })).status, 503);
    assert.deepEqual(await (await send("/health")).json(), { ok: true, recognition: false });
  });
});

test("a failing model answers 502, and the log holds no private text", async () => {
  const failing = (error: Error): Ask => async () => {
    throw error;
  };
  const known = start({ ask: failing(new NoAnswer("RateLimitError 429")) });
  assert.equal((await known.send("/v1/equipment", { image: jpeg() })).status, 502);
  assert.match(known.lines[0]!, /^POST \/v1\/equipment 502 \d+ms \(RateLimitError 429\)$/);

  const unknown = start({ ask: failing(new TypeError(`bad ${install} 203.0.113.9`)) });
  const response = await unknown.send("/v1/equipment", { image: jpeg() });
  assert.deepEqual(await response.json(), { error: "no_answer" });
  assert.match(unknown.lines[0]!, /\(error TypeError\)$/);
  assert.doesNotMatch(unknown.lines[0]!, /203\.0|0123456789/);
});

test("the privacy page fills in who is responsible", async () => {
  const { send } = start({ publisher: { name: "Lift & Co", email: "hello@pal.test" } });
  const response = await send("/privacy");
  const page = await response.text();
  assert.match(response.headers.get("content-type")!, /text\/html/);
  assert.match(page, /Lift &amp; Co publishes PAL/);
  assert.match(page, /mailto:hello@pal\.test/);
  assert.doesNotMatch(page, /\{(publisher|email)\}/);
  assert.equal((await start().send("/privacy")).status, 404);
});
