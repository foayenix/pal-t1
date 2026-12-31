export const equipment = {
  source: new URL("../../assets/data/equipment.json", import.meta.url),
  target: new URL("../src/catalogue.json", import.meta.url),
};
export const privacy = {
  source: new URL("../../assets/data/privacy.json", import.meta.url),
  target: new URL("../src/privacy.json", import.meta.url),
};

type Item = { id: string; name: string; aka?: string[]; looks: string };

/** Only what is needed to recognise equipment. */
export function catalogueFrom(equipmentJson: string): string {
  const items = JSON.parse(equipmentJson) as Item[];
  const lines = items.map(({ id, name, aka = [], looks }) => JSON.stringify({ id, name, aka, looks }));
  return `[\n  ${lines.join(",\n  ")}\n]\n`;
}
