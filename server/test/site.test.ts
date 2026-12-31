import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { describe, test } from "node:test";

import { createApp, type AppOptions } from "../src/app.ts";
import { appFrom } from "../src/config.ts";
import { Limiter, MemoryCounter } from "../src/limits.ts";
import pulldown from "../src/pulldown.json" with { type: "json" };

const publisher = { name: "Tom & <b>Ann</b>", email: "hello@pal.test" };

function site(options: Partial<AppOptions> = { publisher }) {
  const app = createApp({ limiter: new Limiter(new MemoryCounter(), { total: 1, address: 1, install: 1 }), ...options });
  return async (path: string, init?: RequestInit) => {
    const response = await app(new Request(`https://pal.test${path}`, init), "203.0.113.9");
    return { response, text: await response.text() };
  };
}

const matches = (text: string, pattern: RegExp) => [...text.matchAll(pattern)].map((match) => match[1]!);

/** What people read, without the marks around it. */
const words = (html: string) => html.replace(/<[^>]*>/g, "").replaceAll("\u00a0", " ").replaceAll("\u2019", "'").trim();

describe("website", () => {
  test("stays off until the settings name a publisher", async () => {
    const get = site({});
    for (const path of ["/", "/privacy", "/support", "/start"]) {
      const { response } = await get(path);
      assert.equal(response.status, 404, path);
      assert.match(response.headers.get("content-type")!, /json/);
    }
  });

  test("shows who makes the app, and nobody can sneak code in", async () => {
    const get = site();
    for (const path of ["/", "/privacy"]) {
      const { response, text } = await get(path);
      assert.equal(response.status, 200);
      assert.match(text, /Tom &amp; &lt;b&gt;Ann&lt;\/b&gt;/);
      assert.doesNotMatch(text, /<b>Ann/);
      assert.match(text, /mailto:hello@pal\.test/);
      assert.match(response.headers.get("content-security-policy")!, /default-src 'none'.*script-src 'self'/);
      assert.equal(response.headers.get("set-cookie"), null);
    }
  });

  test("loads its own files only, and they all exist", async () => {
    for (const path of ["/", "/privacy", "/start"]) {
      const { text } = await site()(path);
      const styles = readFileSync(new URL("../public/site.css", import.meta.url), "utf8");
      const loaded = [
        ...matches(text, /<(?:img|script|source|iframe)[^>]* src="([^"]*)"/g),
        ...matches(text, /<link[^>]* href="([^"]*)"/g),
        ...matches(text, /content="https:\/\/pal\.test(\/[^"]*)"/g),
        ...matches(styles, /url\(([^)]*)\)/g),
        "/fonts/OFL.txt",
      ];
      assert.ok(loaded.length > 9);
      for (const file of loaded) assert.ok(file.startsWith("/") && existsSync(new URL(`../public${file}`, import.meta.url)), file);
    }
  });

  test("every link on the page leads somewhere", async () => {
    const get = site();
    const { text } = await get("/");
    const ids = matches(text, / id="([^"]*)"/g);
    assert.equal(new Set(ids).size, ids.length);
    for (const link of matches(text, /<a[^>]* href="([^"]*)"/g)) {
      if (/^(https|mailto):/.test(link)) continue;
      const [path, id] = link.split("#");
      if (id) assert.ok(ids.includes(id) || id === "main", link);
      else if (!path!.startsWith("/fonts/")) assert.equal((await get(path!)).response.status, 200, link);
    }
    const support = await get("/support");
    assert.equal(support.response.headers.get("location"), "/#questions");
    assert.equal((await get("/start")).response.status, 404);
  });

  test("counts what the app has", async () => {
    const { text } = await site()("/");
    const count = (file: string) => {
      const data = JSON.parse(readFileSync(new URL(`../../assets/data/${file}.json`, import.meta.url), "utf8"));
      return String((Array.isArray(data) ? data : data[file]).length);
    };
    assert.match(text, new RegExp(`PAL knows ${count("equipment")} kinds of equipment and ${count("exercises")} exercises`));
  });

  test("has the app's answer for every choice, and starts with the one it shows", async () => {
    const { text } = await site()("/");
    const answers = JSON.parse(matches(text, / data-answers="([^"]*)"/g)[0]!.replaceAll("&quot;", '"').replaceAll("\u00a0", " "));
    const last = pulldown.log.at(-2)!.kg;
    assert.equal(Object.keys(answers).length, pulldown.answers.length);
    for (const reps of matches(text, /name="reps" value="(\d+)"/g)) {
      for (const felt of matches(text, /name="felt" value="(\w+)"/g)) {
        const { kg, why } = pulldown.answers.find((answer) => answer.reps === Number(reps) && answer.felt === felt)!;
        const say = kg > last ? "Move the pin to" : kg < last ? "Drop the pin to" : "Leave the pin at";
        assert.deepEqual(answers[`${reps} ${felt}`], { say, kg, why });
      }
    }
    const [reps, felt] = matches(text, /name="(?:reps|felt)" value="(\w+)" checked/g);
    const { say, kg, why } = answers[`${reps} ${felt}`];
    assert.equal(words(matches(text, /<h1>(.*)<\/h1>/g)[0]!), `${say} ${kg}.`);
    assert.equal(words(matches(text, /<output for="try">(.*)<\/output>/g)[0]!), `${say} ${kg} kg. ${why}`);
    // The pin sticks in the plate with that number.
    const plate = Number(matches(text, /class="open" style="--at:(\d+)"/g)[0]);
    assert.deepEqual(matches(text, /<li style="--i:(\d+)" class="on">/g), [String(plate)]);
    assert.equal(matches(text, /<li style="--i:\d+"[^>]*>(\d+)<\/li>/g)[plate], String(kg));
  });

  test("tells the half year as it was", async () => {
    const { text } = await site()("/");
    const steps = pulldown.log.slice(1).map(({ date, kg }, i) => {
      const before = pulldown.log[i]!;
      return { kg: kg - before.kg, weeks: (Date.parse(date) - Date.parse(before.date)) / (7 * 24 * 60 * 60 * 1000) };
    });
    const count = ["none", "once", "twice", "three times", "four times", "five times"];
    const up = count[steps.filter(({ kg }) => kg > 0).length];
    const down = count[steps.filter(({ kg }) => kg < 0).length];
    assert.match(text, new RegExp(`one dot for every Tuesday\\. PAL moved the pin up ${up} and down ${down},`));
    assert.ok(pulldown.log.every(({ date }) => new Date(date).getUTCDay() === 2));
    assert.ok(steps.every(({ weeks }) => Number.isInteger(weeks)));
    assert.equal(steps.reduce((missing, { weeks }) => missing + weeks - 1, 0), 2);
    assert.match(text, /Two Tuesdays are missing/);
  });

  test("looks for testers until the app is in a store", async () => {
    const before = await site()("/");
    assert.match(before.text, /Become a tester/);
    assert.match(before.text, /mailto:hello@pal\.test\?subject=I%20want%20to%20test%20Point%20and%20Lift&amp;body=Hi%2C/);
    const play = "https://play.google.com/store/apps/details?id=test&hl=en";
    const after = await site({ publisher, stores: { play } })("/");
    assert.match(after.text, /href="https:\/\/play\.google\.com\/store\/apps\/details\?id=test&amp;hl=en"/);
    assert.doesNotMatch(after.text, /tester|App Store"|before it is in the stores/);
  });

  test("sends iPhone testers to TestFlight until the app is in a store", async () => {
    const testflight = "https://testflight.apple.com/join/test?a=1&b=2";
    const { text } = await site({ publisher, stores: { testflight } })("/");
    assert.match(text, /href="https:\/\/testflight\.apple\.com\/join\/test\?a=1&amp;b=2">Test it on your iPhone/);
    assert.match(text, /On Android\? <a href="mailto:hello@pal\.test/);
    assert.doesNotMatch(text, /iPhone comes later|have an Android phone/);
    const quiet = await site({ publisher: { name: "Tester" }, stores: { testflight } })("/");
    assert.match(quiet.text, /Test it on your iPhone/);
    assert.doesNotMatch(quiet.text, /mailto:|undefined|You cannot sign up yet/);
    const live = await site({ publisher, stores: { testflight, apple: "https://apps.apple.com/app/id1" } })("/");
    assert.doesNotMatch(live.text, /testflight/i);

    const env = { PAL_PUBLISHER: "Tester", PAL_TESTFLIGHT_URL: testflight };
    const page = await appFrom(env)(new Request("https://pal.test/"), "203.0.113.9");
    assert.match(await page.text(), /testflight\.apple\.com/);
  });

  test("without an address it takes no testers, and search engines leave it out", async () => {
    const get = site({ publisher: { name: "Tester" } });
    for (const path of ["/", "/privacy", "/start"]) {
      const { response, text } = await get(path);
      assert.equal(response.status, path === "/start" ? 404 : 200, path);
      assert.equal(response.headers.get("x-robots-tag"), "noindex");
      assert.doesNotMatch(text, /mailto:|undefined|\{email\}|id="copy"/);
    }
    assert.match((await get("/")).text, /You cannot sign up yet/);
    assert.match((await get("/privacy")).text, /Tester publishes PAL\. An address for questions follows/);
    assert.equal((await site()("/")).response.headers.get("x-robots-tag"), null);

    const page = await appFrom({ PAL_PUBLISHER: "Tester", PAL_CONTACT_EMAIL: "" })(new Request("https://pal.test/"), "203.0.113.9");
    assert.equal(page.status, 200);
  });

  test("a store address has to be one", () => {
    const env = { PAL_PUBLISHER: "Tester", PAL_CONTACT_EMAIL: "t@pal.test" };
    assert.throws(() => appFrom({ ...env, PAL_PLAY_URL: "javascript:alert(1)" }), /Not a web address/);
    assert.doesNotThrow(() => appFrom({ ...env, PAL_PLAY_URL: "" }));
  });
});
