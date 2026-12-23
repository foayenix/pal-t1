import policy from "./privacy.json" with { type: "json" };

export type Publisher = { name: string; email: string };

/** The privacy policy as a web page. App stores need a public address for it. */
export function privacyPage(publisher: Publisher): string {
  const fill = (text: string) =>
    escape(text)
      .replaceAll("{publisher}", escape(publisher.name))
      .replaceAll("{email}", `<a href="mailto:${escape(publisher.email)}">${escape(publisher.email)}</a>`);
  const sections = policy.sections
    .map(({ title, text }) => `<h2>${escape(title)}</h2>\n${text.map((part) => `<p>${fill(part)}</p>`).join("\n")}`)
    .join("\n");
  return `<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>PAL privacy policy</title>
<style>
  :root { color-scheme: light dark; }
  body { font: 17px/1.55 system-ui, sans-serif; max-width: 40rem; margin: 0 auto; padding: 2rem 1.25rem 4rem; }
  h1 { font-size: 1.75rem; margin: 0 0 .25rem; }
  h2 { font-size: 1.15rem; margin: 2rem 0 .25rem; }
  p { margin: 0 0 .75rem; }
</style>
<h1>Privacy policy of PAL, Point and Lift</h1>
<p>Last changed on ${escape(policy.updated)}.</p>
${sections}
</html>
`;
}

function escape(text: string): string {
  return text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}
