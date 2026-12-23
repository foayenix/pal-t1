/**
 * Draws the two progress photos of the website into public/img:
 *
 *     npm run pictures
 *
 * Nobody poses for these. The body is the app's own drawing, and "now" has the
 * same body with somewhat fuller muscles.
 */
import { readFile, writeFile } from "node:fs/promises";

type Figure = { w: number; h: number; parts: { m: string; d: string }[] };

const read = (path: string) => readFile(new URL(`../../${path}`, import.meta.url), "utf8");
const write = (name: string, text: string) => writeFile(new URL(`../public/img/${name}`, import.meta.url), text);

const figure = (JSON.parse(await read("assets/data/body_map.json")) as { male: { back: Figure } }).male.back;
const licence = (await read("assets/licenses/musclemap.txt")).trim();
const middle = figure.w / 2;

/** How much each muscle grows, and how far that pushes it outwards. */
const growth: Record<string, { by: number; out: number }> = {
  traps: { by: 1.08, out: 0 },
  upper_back: { by: 1.05, out: 2 },
  lats: { by: 1.12, out: 7 },
  rear_delts: { by: 1.2, out: 11 },
  triceps: { by: 1.2, out: 17 },
  forearms: { by: 1.12, out: 18 },
  glutes: { by: 1.04, out: 1 },
  hamstrings: { by: 1.08, out: 3 },
  calves: { by: 1.1, out: 2 },
};

/** The muscles as separate paths. [grown] is the same body a year later. */
function body(grown: boolean): { skin: string; hands: string; hair: string } {
  let hands = "";
  const paths = figure.parts.map(({ m, d }) => {
    const moved = d.replace(/M[^M]+/g, (piece) => {
      const numbers = piece.match(/-?\d*\.?\d+/g)!.map(Number);
      const center = (axis: number) => {
        const values = numbers.filter((_, i) => i % 2 === axis);
        return (Math.min(...values) + Math.max(...values)) / 2;
      };
      const [x, y] = [center(0), center(1)];
      const hand = m === "" && Math.abs(x - middle) > 170 && y < 800;
      const { by, out } = (grown && growth[hand ? "forearms" : m]) || { by: 1, out: 0 };
      let i = 0;
      const path = piece.replace(/-?\d*\.?\d+/g, (number) => {
        const across = i++ % 2 === 0;
        const from = across ? x : y;
        // Muscles get thicker, not longer. Hands only move along.
        const size = hand ? 1 : across ? by : 1 + (by - 1) * 0.3;
        const to = from + (Number(number) - from) * size + (across ? Math.sign(x - middle) * out : 0);
        return String(Math.round(to * 10) / 10);
      });
      if (!hand) return path;
      hands += path;
      return "";
    });
    return { hair: m === "hair", path: `<path d="${moved}"/>` };
  });
  const join = (hair: boolean) => paths.filter((item) => item.hair === hair).map(({ path }) => path).join("");
  return { skin: join(false), hands, hair: join(true) };
}

/** Shorts, from the waist to above the knee. */
function shorts(wider: number): string {
  const at = (x: number) => Math.round((middle + Math.sign(x) * (Math.abs(x) + (Math.abs(x) > 60 ? wider : 0))) * 10) / 10;
  return [
    `M${at(-101)} 512`,
    `C${at(-40)} 524 ${at(40)} 524 ${at(101)} 512`,
    `C${at(130)} 580 ${at(142)} 690 ${at(143)} 812`,
    `C${at(100)} 828 ${at(52)} 828 ${at(15)} 814`,
    `C${at(14)} 770 ${at(9)} 734 ${at(0)} 712`,
    `C${at(-9)} 734 ${at(-14)} 770 ${at(-15)} 814`,
    `C${at(-52)} 828 ${at(-100)} 828 ${at(-143)} 812`,
    `C${at(-142)} 690 ${at(-130)} 580 ${at(-101)} 512z`,
  ].join("");
}

function photo(grown: boolean): string {
  const { skin, hands, hair } = body(grown);
  const cut = shorts(grown ? 4 : 0);
  const [cloth, fold] = grown ? ["#ff5a1f", "#cf400c"] : ["#343b45", "#22272e"];
  const lockers = Array.from({ length: 7 }, (_, i) => {
    const x = -70 + i * 110;
    const vents = [96, 112, 128].map((y) => `M${x + 24} ${y}h54v6h-54z`).join("");
    return `<path fill="#d0d6dd" d="M${x} 60h102v640h-102z"/><path fill="#b7bfca" d="${vents}M${x + 82} 380h8v30h-8z"/>`;
  }).join("");
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 800">
<!--
The body is from MuscleMap:

${licence}
-->
<defs>
<g id="skin">${skin}</g>
<linearGradient id="light"><stop stop-color="#bf7a55"/><stop offset="1" stop-color="#94522f"/></linearGradient>
<filter id="whole" x="-5%" y="-5%" width="110%" height="110%"><feMorphology operator="erode" radius="10"/></filter>
<clipPath id="shorts"><path d="${cut}"/></clipPath>
</defs>
<path fill="#e4e8ed" d="M0 0h600v800H0z"/>
${lockers}
<path fill="#8a93a0" d="M0 700h600v100H0z"/>
<path fill="#a5adb9" d="M0 700h600v8H0z"/>
<ellipse cx="322" cy="750" rx="140" ry="14" fill="#69727f"/>
<g transform="translate(300 32) scale(.565) translate(${-middle} 0)">
<path fill="#8a4c2e" stroke="#8a4c2e" stroke-width="9" stroke-linejoin="round" d="${hands}"/>
<g filter="url(#whole)"><path fill="#8a4c2e" d="M${middle - 16} 170h32v320h-32z"/><use href="#skin" fill="#8a4c2e" stroke="#8a4c2e" stroke-width="25" stroke-linejoin="round"/></g>
<use href="#skin" fill="url(#light)"/>
<path fill="url(#light)" d="${hands}"/>
<g fill="#1d1a19">${hair}</g>
<path fill="${fold}" d="${cut}"/>
<path fill="${cloth}" clip-path="url(#shorts)" d="${cut}" transform="translate(-16 -3)"/>
<path fill="${fold}" clip-path="url(#shorts)" d="M${middle - 160} 500h320v34h-320z"/>
</g>
</svg>
`;
}

await write("then.svg", photo(false));
await write("now.svg", photo(true));
