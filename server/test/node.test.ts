import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { request } from "node:http";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { install, jpeg } from "./helpers.ts";

/** Asks for a path as it is. `fetch` would tidy it first. */
function statusOf(port: number, path: string): Promise<number | undefined> {
  return new Promise((resolve, reject) => {
    request({ host: "127.0.0.1", port, path }, (response) => {
      response.resume();
      resolve(response.statusCode);
    })
      .on("error", reject)
      .end();
  });
}

test("starts with Node and answers over HTTP", async () => {
  const port = 20_000 + Math.floor(Math.random() * 20_000);
  const server = spawn(process.execPath, [fileURLToPath(new URL("../src/node.ts", import.meta.url))], {
    env: { PATH: process.env.PATH, PORT: String(port), PAL_PUBLISHER: "Tester", PAL_CONTACT_EMAIL: "t@pal.test" },
  });
  try {
    await once(server.stdout, "data");
    const base = `http://127.0.0.1:${port}`;
    assert.deepEqual(await (await fetch(`${base}/health`)).json(), { ok: true, recognition: false });
    assert.match(await (await fetch(`${base}/privacy`)).text(), /Tester publishes PAL/);
    // Pages name this address, files of the website come along, others do not.
    assert.match(await (await fetch(base)).text(), new RegExp(`content="${base}/img/social.png"`));
    const font = await fetch(`${base}/fonts/Barlow-400Regular.woff2?v=1`);
    assert.equal(font.headers.get("content-type"), "font/woff2");
    assert.ok((await font.arrayBuffer()).byteLength > 10_000);
    for (const path of ["/../package.json", "/%2e%2e/package.json", "/img/../../.env.example", "/fonts"]) {
      assert.equal(await statusOf(port, path), 404, path);
    }
    const response = await fetch(`${base}/v1/equipment`, {
      method: "POST",
      headers: { "x-pal-install": install, "content-type": "application/json" },
      body: JSON.stringify({ image: jpeg() }),
    });
    assert.equal(response.status, 503);
  } finally {
    server.kill();
    await once(server, "exit");
  }
});
