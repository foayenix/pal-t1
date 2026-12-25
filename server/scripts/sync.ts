/** Copies what the server needs from the app's data. Run it after a change there. */
import { copyFile, readFile, writeFile } from "node:fs/promises";

import { catalogueFrom, equipment, privacy } from "./catalogue.ts";

await writeFile(equipment.target, catalogueFrom(await readFile(equipment.source, "utf8")));
await copyFile(privacy.source, privacy.target);
