/** Entry point on Vercel. vercel.json sends every path here. */
import { appFrom } from "../src/config.ts";

const app = appFrom(process.env);

export default {
  // Vercel replaces x-forwarded-for itself, so callers cannot fake it.
  fetch: (request: Request) => app(request, request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ?? "unknown"),
};
