import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";

import { readPhoto } from "../src/photo.ts";
import { jpeg } from "./helpers.ts";

test("reads a photo made by the app", async () => {
  const bytes = await readFile(new URL("from-app.jpg", import.meta.url));
  const photo = readPhoto(bytes.toString("base64"));
  assert.deepEqual([photo?.width, photo?.height], [768, 1024]);
});

test("refuses everything else", () => {
  const png = Buffer.from("89504e470d0a1a0a0000000d49484452", "hex").toString("base64");
  for (const value of [undefined, 7, "", "data:image/jpeg;base64,AAAA", png, "/9j/", jpeg(2000, 1000), jpeg(20, 20), jpeg(768, 1024, 1_600_000)]) {
    assert.equal(readPhoto(value), null, String(value).slice(0, 40));
  }
});

test("a broken header does not hang or crash", () => {
  for (const hex of ["ffd8ffe00000", "ffd8ffe0ffff00", "ffd8ffffffffffffffff", "ffd8ffd0ffd0ffd0ffd0ffd9", "ffd8ffe00002ffe00002ffe00002"]) {
    assert.equal(readPhoto(Buffer.from(hex, "hex").toString("base64")), null);
  }
});
