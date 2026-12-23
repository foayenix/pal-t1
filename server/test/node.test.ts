import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { install, jpeg } from "./helpers.ts";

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
