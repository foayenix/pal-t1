/** Runs the server on any machine with Node: `npm start`. */
import { readdirSync, readFileSync } from "node:fs";
import { createServer } from "node:http";
import { extname } from "node:path";
import { Readable } from "node:stream";

import { appFrom } from "./config.ts";

const app = appFrom(process.env);

const types: Record<string, string> = {
  ".css": "text/css; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".png": "image/png",
  ".svg": "image/svg+xml",
  ".txt": "text/plain; charset=utf-8",
  ".webp": "image/webp",
  ".woff2": "font/woff2",
};

/** The files of the website by address. Vercel serves them by itself. */
const folder = new URL("../public/", import.meta.url);
const files = new Map<string, { type: string; body: Buffer }>(
  readdirSync(folder, { recursive: true, encoding: "utf8" }).flatMap((name) => {
    const type = types[extname(name)];
    return type ? [[`/${name}`, { type, body: readFileSync(new URL(name, folder)) }] as const] : [];
  }),
);

const port = Number(process.env.PORT ?? 8787);
const addressHeader = process.env.PAL_ADDRESS_HEADER?.toLowerCase();

const server = createServer(async (incoming, outgoing) => {
  // Only trust a header about the address when the host says it sets one. The
  // last entry is the one the host added itself.
  const named = addressHeader ? String(incoming.headers[addressHeader] ?? "").split(",").at(-1)?.trim() : "";
  const address = named || (incoming.socket.remoteAddress ?? "unknown");
  const file = files.get(incoming.url?.split("?")[0] ?? "");
  if (file) {
    outgoing.writeHead(200, {
      "content-type": file.type,
      "content-length": file.body.length,
      "cache-control": "public, max-age=3600",
      "x-content-type-options": "nosniff",
    });
    outgoing.end(file.body);
    return;
  }
  try {
    const hasBody = incoming.method !== "GET" && incoming.method !== "HEAD";
    const request = new Request(new URL(incoming.url ?? "/", `http://${incoming.headers.host ?? "localhost"}`), {
      method: incoming.method ?? "GET",
      headers: Object.entries(incoming.headers).flatMap(([name, value]) =>
        value === undefined ? [] : [[name, String(value)] as [string, string]],
      ),
      ...(hasBody ? { body: Readable.toWeb(incoming) as ReadableStream, duplex: "half" } : {}),
    });
    const response = await app(request, address);
    outgoing.writeHead(response.status, Object.fromEntries(response.headers));
    outgoing.end(Buffer.from(await response.arrayBuffer()));
  } catch {
    if (!outgoing.headersSent) outgoing.writeHead(400);
    outgoing.end();
  }
});

server.requestTimeout = 60_000;
server.listen(port, () => console.log(`PAL server on port ${port}`));

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.on(signal, () => server.close(() => process.exit(0)));
}
