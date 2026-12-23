/**
 * The gym on the home page, drawn from the side in centimetres. The floor line
 * is at y = 0 of every machine. Colours come from the classes in site.css:
 * k black, b black in the shade, e its lit edge, s steel, l light steel,
 * p pad, q pad in the shade.
 */

type Shape = string;

const box = (tone: string, x: number, y: number, w: number, h: number, r = 0): Shape =>
  `<rect class="${tone}" x="${x}" y="${y}" width="${w}" height="${h}"${r ? ` rx="${r}"` : ""}/>`;

const disc = (tone: string, x: number, y: number, r: number): Shape =>
  `<circle class="${tone}" cx="${x}" cy="${y}" r="${r}"/>`;

const line = (tone: string, width: number, path: string): Shape =>
  `<path class="line ${tone}" stroke-width="${width}" d="${path}"/>`;

const area = (tone: string, path: string): Shape => `<path class="${tone}" d="${path}"/>`;

const times = (count: number, make: (i: number) => Shape): Shape =>
  Array.from({ length: count }, (_, i) => make(i)).join("");

/** A steel tube standing up, lit from the left. */
const post = (x: number, top: number, w: number, bottom = 0): Shape =>
  box("k", x, top, w, bottom - top) + box("e", x, top, w * 0.22, bottom - top);

/** A steel tube lying down, lit from above. */
const beam = (x: number, y: number, w: number, h: number): Shape =>
  box("k", x, y, w, h, 1.5) + box("e", x + 1, y, w - 2, h * 0.22);

/** A cushion with its shaded underside. */
const pad = (x: number, y: number, w: number, h: number): Shape =>
  box("q", x, y, w, h, h * 0.42) + box("p", x, y, w, h * 0.7, h * 0.35);

const shadow = (x: number, w: number): Shape =>
  `<ellipse class="shade" cx="${x}" cy="3" rx="${w / 2}" ry="8"/>`;

function pulldown(): Shape {
  return [
    shadow(16, 128),
    box("b", -15, -226, 30, 220),
    times(14, (i) => box(i < 5 ? "s" : "steel-dark", -13, -122 + i * 8.2, 26, 7)),
    times(14, (i) => box(i < 5 ? "l" : "s", -13, -122 + i * 8.2, 26, 1.2)),
    box("s", -8.5, -226, 1.6, 104),
    box("s", 7, -226, 1.6, 104),
    post(-27, -232, 10),
    post(17, -232, 10),
    beam(-31, -240, 62, 11),
    beam(-47, -7, 94, 7),
    disc("k", 0, -218, 9),
    disc("s", 0, -218, 6),
    disc("k", 0, -218, 2),
    box("l", -0.8, -212, 1.6, 30),
    area("s", "M-6 -178L0 -192L6 -178z"),
    line("l", 4.6, "M-63 -160L-47 -177H47L63 -160"),
    line("k", 7, "M-64 -159L-53 -170.700M64 -159L53 -170.7"),
    box("b", -4.5, -48, 9, 46),
    box("b", -2.5, -90, 5, 40),
    box("k", -40, -84.5, 80, 3.5),
    pad(-38, -91, 31, 15),
    pad(7, -91, 31, 15),
    pad(-25, -57, 50, 12),
  ].join("");
}

function dumbbells(): Shape {
  const row = (shelf: number, r: number, count: number, gap: number) =>
    times(count, (i) => {
      const x = (i - (count - 1) / 2) * gap;
      const y = shelf - r + 0.6;
      return (
        disc("k", x, y, r) +
        `<circle class="line e" stroke-width="${r * 0.11}" cx="${x}" cy="${y}" r="${r * 0.8}"/>` +
        disc("p", x, y, r * 0.4) +
        disc("k", x, y, r * 0.16)
      );
    });
  return [
    shadow(14, 172),
    box("b", -66, -92, 132, 88),
    row(-84, 7.6, 8, 16.8),
    beam(-74, -84.5, 148, 6.5),
    row(-52, 9.6, 7, 20.4),
    beam(-74, -52.5, 148, 6.5),
    row(-17, 12.2, 5, 26.5),
    beam(-74, -17.5, 148, 6.5),
    post(-79, -100, 8),
    post(71, -100, 8),
    beam(-86, -5, 22, 5),
    beam(64, -5, 22, 5),
  ].join("");
}

function rack(): Shape {
  const plates = (side: 1 | -1) => {
    const at = (x: number, w: number) => (side === 1 ? x : -x - w);
    return [
      box("s", at(68, 42), -143, 42, 6, 1),
      box("k", at(77, 7.5), -163.5, 7.5, 47, 2.4),
      box("e", at(77, 7.5), -162, 1.5, 44, 0.7),
      box("q", at(86, 7.5), -163.5, 7.5, 47, 2.4),
      box("p", at(86, 7.5), -163.5, 4.6, 47, 2.4),
      box("k", at(95, 5), -156, 5, 32, 1.8),
      box("e", at(95, 5), -155, 1.2, 30, 0.6),
    ].join("");
  };
  return [
    shadow(14, 178),
    box("b", -43, -222, 7, 216),
    box("b", 36, -222, 7, 216),
    box("b", -43, -222, 86, 7),
    box("b", -43, -34, 86, 6),
    post(-62, -234, 10),
    post(52, -234, 10),
    times(17, (i) => disc("e", -55.5, -214 + i * 12, 1.2) + disc("e", 58.5, -214 + i * 12, 1.2)),
    beam(-66, -240, 132, 9),
    beam(-74, -7, 32, 7),
    beam(42, -7, 32, 7),
    box("s", -65, -74, 16, 7, 1.5),
    box("s", 49, -74, 16, 7, 1.5),
    box("steel-dark", -65, -137, 16, 6, 1.5),
    box("steel-dark", 49, -137, 16, 6, 1.5),
    box("l", -110, -141.6, 220, 3.4, 1),
    plates(-1),
    plates(1),
    box("steel-dark", -65, -150, 4, 16, 1.5),
    box("steel-dark", 61, -150, 4, 16, 1.5),
  ].join("");
}

function legPress(): Shape {
  return [
    shadow(8, 222),
    beam(-108, -9, 206, 9),
    box("b", -74, -60, 7, 54),
    box("b", -26, -34, 7, 28),
    post(82, -160, 10, -6),
    beam(70, -7, 36, 7),
    // The rails and the sled that runs on them.
    line("b", 7, "M-16 -36L92 -144"),
    line("k", 9, "M-24 -36L86 -146"),
    line("e", 2, "M-33 -32.500L83 -148.5"),
    area("b", "M22 -88L60 -126L34 -142L4 -112z"),
    line("q", 9, "M37 -85L-12 -134"),
    line("p", 6.5, "M35 -83.500L-13.5 -132"),
    disc("k", 54, -117, 23.5),
    `<circle class="line e" stroke-width="2" cx="54" cy="-117" r="19"/>`,
    disc("p", 54, -117, 9.5),
    disc("k", 54, -117, 3.4),
    // Where the person lies.
    line("k", 6, "M-30 -22L-94 -73"),
    line("q", 13, "M-37 -31L-95 -77"),
    line("p", 9.5, "M-36 -33.500L-94.5 -79.5"),
    line("q", 11, "M-31 -30L-10 -38"),
    line("p", 8, "M-31 -31.500L-10 -39.5"),
    line("s", 3, "M-12 -28L-3 -50"),
    line("k", 6, "M-5.5 -46L-1.5 -56"),
  ].join("");
}

/** Things far away, in the colour of the wall. Nobody points at these. */
function background(): Shape {
  const treadmill = (x: number) =>
    `<g transform="translate(${x} 0)">${area("far", "M-60 0h118v-9h-118z")}${line("far-line", 7, "M40 -8L56 -128")}${line("far-line", 9, "M58 -128h-26")}${line("far-line", 5, "M50 -84h-44")}</g>`;
  const crossover = [
    box("far", -150, -236, 13, 236),
    box("far", 137, -236, 13, 236),
    box("far", -150, -244, 300, 12),
    box("far", -166, -118, 45, 118),
    box("far", 121, -118, 45, 118),
    line("far-line", 2.5, "M-134 -214L-88 -120M134 -214L88 -120"),
    line("far-line", 4, "M-94 -121l12 6M94 -121l-12 6"),
  ].join("");
  const clock = [
    disc("far", 0, 0, 24),
    disc("glow", 0, 0, 19),
    line("far-line", 3, "M0 -13V0L9 5"),
  ].join("");
  return [
    `<g transform="translate(-330 520) scale(1.75)">${treadmill(0)}${treadmill(-150)}</g>`,
    `<g transform="translate(700 520) scale(1.65)">${crossover}</g>`,
    `<g transform="translate(330 108) scale(1.8)">${clock}</g>`,
    `<g transform="translate(2190 520) scale(-1.75 1.75)">${treadmill(0)}${treadmill(-150)}</g>`,
  ].join("");
}

export type Machine = "leg_press" | "dumbbells" | "lat_pulldown" | "squat_rack";

/** Height and width of the drawing, and how far down people stand. */
const stage = { width: 2000, height: 660, floor: 582, scale: 2.28 };

const machines: Record<Machine, { name: string; at: number; draw: () => Shape; box: [left: number, top: number, right: number] }> = {
  leg_press: { name: "Leg press", at: 345, draw: legPress, box: [-118, -170, 116] },
  dumbbells: { name: "Dumbbells", at: 843, draw: dumbbells, box: [-96, -112, 96] },
  lat_pulldown: { name: "Lat pulldown", at: 1232, draw: pulldown, box: [-77, -250, 77] },
  squat_rack: { name: "Squat rack", at: 1690, draw: rack, box: [-120, -250, 120] },
};

export type Spot = { name: string; x: number; y: number; w: number; h: number };

/** Where the camera frame goes for each machine, in percent of the drawing. */
export const spots = Object.fromEntries(
  Object.entries(machines).map(([id, { name, at, box: [left, top, right] }]) => {
    const share = (length: number, whole: number) => Math.round((length / whole) * 1000) / 10;
    const y = stage.floor + top * stage.scale;
    return [
      id,
      {
        name,
        x: share(at + left * stage.scale, stage.width),
        y: share(y, stage.height),
        w: share((right - left) * stage.scale, stage.width),
        h: share(stage.floor + 20 - y, stage.height),
      },
    ];
  }),
) as Record<Machine, Spot>;

export function gym(): string {
  const drawn = Object.values(machines).map(
    ({ at, draw }) => `<g transform="translate(${at} ${stage.floor}) scale(${stage.scale})">${draw()}</g>`,
  );
  return `<svg class="gym" viewBox="0 0 ${stage.width} ${stage.height}" aria-hidden="true">
${background()}
${drawn.join("\n")}
</svg>`;
}
