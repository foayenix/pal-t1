/**
 * Measures how often the model names equipment correctly.
 *
 *   npm run eval -- eval/photos
 *
 * The folder holds one folder per equipment id with JPEGs of at most 1568 px,
 * and `none` for photos of anything that is not in the list. A machine that is
 * two things at once goes into a folder with both ids, such as
 * `leg_extension+seated_leg_curl`. Every photo is a paid request.
 */
import { readdir, readFile } from "node:fs/promises";
import { join } from "node:path";

import catalogue from "../src/catalogue.json" with { type: "json" };
import { nameEquipment } from "../src/equipment.ts";
import { createAsk, defaultModel } from "../src/model.ts";
import { readPhoto } from "../src/photo.ts";

const folder = process.argv[2];
if (!folder) throw new Error("Name the folder with photos: npm run eval -- eval/photos");

const known = new Set(["none", ...catalogue.map((item) => item.id)]);
const model = process.env.PAL_MODEL || defaultModel;
const ask = createAsk({ model });

type Sample = { right: string[]; file: string };

const photos: Sample[] = [];
for (const entry of await readdir(folder, { withFileTypes: true })) {
  if (!entry.isDirectory()) continue;
  const right = entry.name.split("+");
  const unknown = right.find((id) => !known.has(id));
  if (unknown !== undefined) throw new Error(`Unknown equipment id: ${unknown}`);
  for (const file of await readdir(join(folder, entry.name))) {
    if (/\.jpe?g$/i.test(file)) photos.push({ right, file: join(folder, entry.name, file) });
  }
}

const outcomes = {
  right: "sure and right",
  wrong: "sure but WRONG",
  offered: "right answer among the options",
  missed: "options without the right answer",
  unnamed: "no answer",
  failed: "request failed",
};
const counts = Object.fromEntries(Object.keys(outcomes).map((key) => [key, 0])) as Record<keyof typeof outcomes, number>;
const seconds: number[] = [];

async function check({ right, file }: Sample): Promise<void> {
  let outcome: keyof typeof outcomes;
  let detail = "";
  const photo = readPhoto((await readFile(file)).toString("base64"));
  if (!photo) {
    outcome = "failed";
    detail = "not a JPEG of at most 1568 px";
  } else {
    try {
      const start = performance.now();
      const { match, equipment, other } = await nameEquipment(ask, photo);
      seconds.push((performance.now() - start) / 1000);
      detail = [match, ...equipment, other].filter(Boolean).join(" ");
      const hit = equipment.some((id) => right.includes(id));
      if (match === "none") outcome = right.includes("none") ? "right" : "unnamed";
      else if (match === "sure") outcome = hit ? "right" : "wrong";
      else outcome = hit ? "offered" : "missed";
    } catch (error) {
      outcome = "failed";
      detail = (error as Error).message;
    }
  }
  counts[outcome] += 1;
  console.log(`${outcome.padEnd(8)} ${right.join("+").padEnd(24)} ${detail}  ${file}`);
}

const waiting = [...photos];
await Promise.all(
  Array.from({ length: 4 }, async () => {
    for (let next = waiting.shift(); next; next = waiting.shift()) await check(next);
  }),
);

console.log(`\n${photos.length} photos, model ${model}`);
for (const [key, label] of Object.entries(outcomes)) {
  const count = counts[key as keyof typeof outcomes];
  console.log(`${label.padEnd(34)} ${String(count).padStart(4)}  ${photos.length ? Math.round((100 * count) / photos.length) : 0}%`);
}
if (seconds.length > 0) {
  seconds.sort((a, b) => a - b);
  const within = (share: number) => seconds[Math.ceil(share * seconds.length) - 1]!.toFixed(1);
  console.log(`\nHalf of the answers came within ${within(0.5)} s, 9 out of 10 within ${within(0.9)} s.`);
}
