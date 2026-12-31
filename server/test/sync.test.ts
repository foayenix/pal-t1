import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";

import { catalogueFrom, equipment, privacy } from "../scripts/catalogue.ts";

test("the server's copies match the app's data (npm run sync)", async () => {
  assert.equal(await readFile(equipment.target, "utf8"), catalogueFrom(await readFile(equipment.source, "utf8")));
  assert.equal(await readFile(privacy.target, "utf8"), await readFile(privacy.source, "utf8"));
});
