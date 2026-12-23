/** What every page of the website shares. */

export type Publisher = { name: string; email: string };

export function escape(text: string): string {
  return text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}

/** The mark of the app, with the measures of `MarkShape` in its reticle.dart. */
export const mark = `<svg class="mark" viewBox="0 0 100 100" aria-hidden="true"><path class="corners" d="M6 30V18A12 12 0 0 1 18 6H30M70 6H82A12 12 0 0 1 94 18V30M94 70V82A12 12 0 0 1 82 94H70M30 94H18A12 12 0 0 1 6 82V70"/><circle cx="50" cy="50" r="25.4" stroke-width="7.2"/><circle cx="50" cy="50" r="13.35" stroke-width="11.7"/></svg>`;

const brand = `<a class="brand" href="/">${mark}<span>Point and Lift</span></a>`;

export type Page = {
  title: string;
  description: string;
  /** Where the site runs, such as https://example.com. Previews of a shared link need it. */
  origin: string;
  publisher: Publisher;
  /** Links next to the name of the app. */
  menu: string;
  body: string;
};

export function page({ title, description, origin, publisher, menu, body }: Page): string {
  const mail = escape(publisher.email);
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escape(title)}</title>
<meta name="description" content="${escape(description)}">
<meta name="theme-color" content="#ff5a1f">
<meta property="og:type" content="website">
<meta property="og:title" content="${escape(title)}">
<meta property="og:description" content="${escape(description)}">
<meta property="og:image" content="${escape(origin)}/img/social.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="/img/icon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/img/icon.png">
<link rel="preload" href="/fonts/BarlowCondensed-700Bold.woff2" as="font" type="font/woff2" crossorigin>
<link rel="preload" href="/fonts/Barlow-400Regular.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/site.css">
<script src="/site.js" defer></script>
</head>
<body>
<a class="skip" href="#main">Skip to the text</a>
<header class="top">
<div class="wrap">
${brand}
${menu}
</div>
</header>
<main id="main">
${body}
</main>
<footer>
<div class="wrap">
${brand}
<p class="lines"><span>${escape(publisher.name)} makes Point and Lift.</span> <a href="mailto:${mail}">${mail}</a></p>
<p class="lines"><a href="/#questions">Questions</a> <a href="/privacy">Privacy policy</a></p>
<p class="credits"><a href="https://repdb.co" rel="nofollow">Exercise data by RepDB (repdb.co)</a>. The body in the photo drawings is from <a href="https://github.com/melihcolpan/MuscleMap" rel="nofollow">MuscleMap</a>. The typeface is <a href="/fonts/OFL.txt">Barlow</a>.</p>
</div>
</footer>
</body>
</html>
`;
}

export function notFoundPage(publisher: Publisher, origin: string): string {
  return page({
    title: "Page not found",
    description: "There is no page at this address.",
    origin,
    publisher,
    menu: "",
    body: `<article class="wrap">
<h1>There is no page here</h1>
<p>The address may have a typo. <a href="/">Go to the start</a>.</p>
</article>`,
  });
}
