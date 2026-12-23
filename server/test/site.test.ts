import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { describe, test } from "node:test";

import { createApp, type AppOptions } from "../src/app.ts";
import { appFrom } from "../src/config.ts";
import { Limiter, MemoryCounter } from "../src/limits.ts";

const publisher = { name: "Tom & <b>Ann</b>", email: "hello@pal.test" };

function site(options: Partial<AppOptions> = { publisher }) {
  const app = createApp({ limiter: new Limiter(new MemoryCounter(), { total: 1, address: 1, install: 1 }), ...options });
  return async (path: string, init?: RequestInit) => {
    const response = await app(new Request(`https://pal.test${path}`, init), "203.0.113.9");
    return { response, text: await response.text() };
  };
}

const matches = (text: string, pattern: RegExp) => [...text.matchAll(pattern)].map((match) => match[1]!);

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
    assert.deepEqual(matches(text, /<dt>(\d+)<\/dt>/g), [count("equipment"), count("exercises")]);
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

  test("a store address has to be one", () => {
    const env = { PAL_PUBLISHER: "Tester", PAL_CONTACT_EMAIL: "t@pal.test" };
    assert.throws(() => appFrom({ ...env, PAL_PLAY_URL: "javascript:alert(1)" }), /Not a web address/);
    assert.doesNotThrow(() => appFrom({ ...env, PAL_PLAY_URL: "" }));
  });
});
