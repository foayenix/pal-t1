import { escape, page, written, type Publisher } from "./page.ts";
import policy from "./privacy.json" with { type: "json" };

/** The privacy policy as a web page. App stores need a public address for it. */
export function privacyPage(publisher: Publisher, origin: string): string {
  const mail = publisher.email && escape(publisher.email);
  const fill = (text: string) => {
    const known = mail ? text : text.replace(/ [^.]*\{email\}\./, " An address for questions follows before the test starts.");
    return escape(known)
      .replaceAll("{publisher}", escape(publisher.name))
      .replaceAll("{email}", `<a href="mailto:${mail}">${mail}</a>`);
  };
  const sections = policy.sections
    .map(({ title, text }) => `<h2>${escape(title)}</h2>\n${text.map((part) => `<p>${fill(part)}</p>`).join("\n")}`)
    .join("\n");
  return page({
    title: "PAL privacy policy",
    description: "What PAL keeps on your phone, when a photo leaves it, and who gets to see it.",
    origin,
    publisher,
    body: `<article class="text">
<h1>Privacy policy of PAL, Point and Lift</h1>
<p>Last changed on ${written(policy.updated, { day: "numeric", month: "long", year: "numeric" })}.</p>
${sections}
</article>`,
  });
}
