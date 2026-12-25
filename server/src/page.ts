/** What every page of the website shares. */

/** Without an email address the site is a trial: it takes no testers, and search engines leave it out. */
export type Publisher = { name: string; email?: string };

export function escape(text: string): string {
  return text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}

/** A date such as 2026-12-23 in words. */
export function written(date: string, form: Intl.DateTimeFormatOptions): string {
  return new Date(date).toLocaleDateString("en-GB", { timeZone: "UTC", ...form });
}

/**
 * Keeps a number and its unit on one line, as the app does, and curls the
 * apostrophes in everything that people read, but not in an email address.
 */
function typeset(html: string): string {
  return html
    .replace(/(\d) (kg|reps|sets)\b/g, "$1\u00a0$2")
    .replace(/>[^<]+/g, (text) => text.replace(/(\w)'(?=\w)(?![\w.+-]*@)/g, "$1\u2019"));
}

export type Page = {
  title: string;
  description: string;
  /** Where the site runs, such as https://example.com. Previews of a shared link need it. */
  origin: string;
  publisher: Publisher;
  /** Links next to the name of the app. */
  menu?: string;
  /** Pictures at the top that the browser should not discover late. */
  early?: string[];
  body: string;
};

export function page({ title, description, origin, publisher, menu = "", early = [], body }: Page): string {
  const mail = publisher.email && escape(publisher.email);
  return typeset(`<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(title)}</title>
<meta name="description" content="${escape(description)}">
<meta name="theme-color" content="#f1f4f4">
<meta property="og:type" content="website">
<meta property="og:title" content="${escape(title)}">
<meta property="og:description" content="${escape(description)}">
<meta property="og:image" content="${escape(origin)}/img/social.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="A weight stack with an orange pin at 50">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/img/icon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/img/icon.png">
<link rel="preload" href="/fonts/Figtree.woff2" as="font" type="font/woff2" crossorigin>
${early.map((picture) => `<link rel="preload" href="${picture}" as="image">\n`).join("")}<link rel="stylesheet" href="/site.css">
<noscript><style>.scripted{display:none}</style></noscript>
<script src="/site.js" defer></script>
</head>
<body>
<a class="skip" href="#main">Skip to the text</a>
<header class="top"><a class="name" href="/" aria-label="PAL, Point and Lift">PAL</a>${menu}</header>
<main id="main">
${body}
</main>
<footer>
<p><strong>PAL</strong> Point and Lift, by ${escape(publisher.name)}</p>
<p class="links"><a href="/#questions">Questions</a> <a href="/privacy">Privacy policy</a>${mail ? ` <a href="mailto:${mail}">${mail}</a>` : ""}</p>
<p><a href="https://repdb.co" rel="nofollow">Exercise data by RepDB (repdb.co)</a>. The body in the app's drawings is from <a href="https://github.com/melihcolpan/MuscleMap" rel="nofollow">MuscleMap</a>. The typeface is <a href="/fonts/OFL.txt">Figtree</a>.</p>
</footer>
</body>
</html>
`);
}

export function notFoundPage(publisher: Publisher, origin: string): string {
  return page({
    title: "Page not found",
    description: "There is no page at this address.",
    origin,
    publisher,
    body: `<article class="text">
<h1>There is no page here</h1>
<p>The address may have a typo. <a href="/">Go to the start</a>.</p>
</article>`,
  });
}
