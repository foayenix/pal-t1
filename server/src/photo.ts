/** A photo that is safe to pass on: a real JPEG of a sensible size. */
export type Photo = { base64: string; width: number; height: number };

/** The app sends photos of 1024 px. Bigger ones only cost more. */
export const maxSide = 1568;
export const maxPhotoBytes = 1_500_000;

/** Checks a base64 JPEG. Returns null when it is anything else. */
export function readPhoto(value: unknown): Photo | null {
  if (typeof value !== "string" || value.length > (maxPhotoBytes * 4) / 3 + 4) return null;
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(value)) return null;
  const size = jpegSize(Buffer.from(value, "base64"));
  if (!size || Math.max(size.width, size.height) > maxSide) return null;
  if (Math.min(size.width, size.height) < 64) return null;
  return { base64: value, ...size };
}

/** Reads width and height from the frame header of a JPEG. */
function jpegSize(bytes: Buffer): { width: number; height: number } | null {
  if (bytes.length < 4 || bytes[0] !== 0xff || bytes[1] !== 0xd8) return null;
  let at = 2;
  while (at + 9 <= bytes.length) {
    if (bytes[at] !== 0xff) return null;
    const marker = bytes[at + 1]!;
    // Padding, and markers that carry no data.
    if (marker === 0xff) {
      at += 1;
      continue;
    }
    if (marker === 0x01 || (marker >= 0xd0 && marker <= 0xd8)) {
      at += 2;
      continue;
    }
    // Every start-of-frame marker. C4, C8 and CC share the range but are not.
    if (marker >= 0xc0 && marker <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(marker)) {
      return { height: bytes.readUInt16BE(at + 5), width: bytes.readUInt16BE(at + 7) };
    }
    if (marker === 0xd9 || marker === 0xda) return null;
    at += 2 + bytes.readUInt16BE(at + 2);
  }
  return null;
}
