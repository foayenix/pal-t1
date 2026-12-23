/** Runs the server on any machine with Node: `npm start`. */
import { createServer } from "node:http";
import { Readable } from "node:stream";

import { appFrom } from "./config.ts";

const app = appFrom(process.env);
const port = Number(process.env.PORT ?? 8787);
const addressHeader = process.env.PAL_ADDRESS_HEADER?.toLowerCase();

const server = createServer(async (incoming, outgoing) => {
  // Only trust a header about the address when the host says it sets one. The
  // last entry is the one the host added itself.
  const named = addressHeader ? String(incoming.headers[addressHeader] ?? "").split(",").at(-1)?.trim() : "";
  const address = named || (incoming.socket.remoteAddress ?? "unknown");
  try {
    const hasBody = incoming.method !== "GET" && incoming.method !== "HEAD";
    const request = new Request(new URL(incoming.url ?? "/", "http://pal.local"), {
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
