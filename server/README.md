# PAL server

It does two things:

- **Answers photos.** Phones send a photo here, and this server asks Claude about it. An AI key inside an app could be copied by anyone who downloads it.
- **Shows the website**, with the privacy policy and the support address that the app stores ask for. This part needs no AI key.

It keeps no photos, answers or accounts. It logs one line per request, without anything about the person.

| Address | What it does |
| --- | --- |
| `POST /v1/equipment` | Names the gym equipment in one photo |
| `POST /v1/check-in` | Says in which muscle areas growth is visible between photos of the same pose |
| `GET /` | The website. It looks for testers, on iPhone with the link in `PAL_TESTFLIGHT_URL`, or offers the app once `PAL_PLAY_URL` or `PAL_APP_STORE_URL` is set |
| `GET /privacy` | The privacy policy. App stores need this address |
| `GET /support` | Leads to the questions on the website. The App Store needs this address |
| `GET /health` | Says whether the server runs and has a key |

## Run it

```bash
npm install
```

```bash
cp .env.example .env
```

Fill in `ANTHROPIC_API_KEY` in `.env`, then:

```bash
node --env-file=.env src/node.ts
```

Build the app with `--dart-define=PAL_API_URL=https://your-server` to connect it.

To see the website, set `PAL_PUBLISHER` and `PAL_CONTACT_EMAIL` in `.env` too and open `http://localhost:8787`. It is off until there is a publisher. Without an address it is a trial: nobody can sign up as a tester, and search engines are told to leave it out.

## The website

| File | What is in it |
| --- | --- |
| `src/home.ts` | The words, the week and the answers of the four machines |
| `src/pulldown.json` | Where the pin goes for every answer, and the half year. The app's own rule writes it: `flutter test tool/build_website.dart` |
| `src/page.ts` | Top, footer and what every page shares |
| `public/site.css`, `public/site.js` | Looks and movement. The page also works without the script |
| `public/img` | The pictures, see below |

[DESIGN.md](DESIGN.md) says what each colour, size and material is for. Read it before you change the looks.

Every picture can be made again:

| Picture | Where it comes from |
| --- | --- |
| `plates`, `rods`, `pin`, `knob`, `bar-…`, `machines` | `tool/build_steel.py` renders them with Blender from its own shapes. No model, photo or AI picture is in them |
| `app-…` | The app's real screens: `flutter test tool/build_screenshots.dart --name website` |
| `icon` | The app's icon |
| `social.png` | The top of the page at 1200 × 630, without menu and button, for links in chats |

It sets no cookies and loads nothing from anyone else. The privacy policy says so, so change that first if you add a visitor counter or a form.

What the page quotes from the app is checked by the app's `test/screens/website_test.dart`, and the page against `pulldown.json` by `npm test`.

## Put it online

- **One machine that keeps running** (Fly.io, Render, Railway, a VPS): start `node src/node.ts`. It also serves the files in `public`. The daily limits are counted in memory. Set `PAL_ADDRESS_HEADER` to the header in which your host passes on the caller's address, or everyone shares one limit.
- **Vercel**: set `server` as the root directory. Many copies run at once there, so the limits only hold with a shared counter: add Upstash Redis and set its two variables. The free plan is not for the scanner: see step 2 of [the launch checklist](../docs/LAUNCH.md).

Set a monthly spend limit in the Claude Console as well. The limits here stop ordinary overuse, not someone determined.

## Costs

`PAL_DAILY_TOTAL` caps the number of paid requests per day. One scan is one photo of about 1,000 tokens, the list of equipment of about 2,000 tokens, and a short answer. The model is the biggest lever: compare models on your own photos with the test below before you pick a cheaper one.

## Check it

```bash
npm test
```

```bash
npm run check
```

To measure how well it names equipment, put photos in `eval/photos/<equipment id>/` and run the line below. A machine that is two things at once goes into a folder with both ids, such as `leg_extension+seated_leg_curl`, and everything that is not in PAL's list into `none`. Every photo is a paid request. The number that matters most is "sure but WRONG": it should be close to zero, because that is when someone gets the wrong instructions.

```bash
node --env-file=.env scripts/eval.ts eval/photos
```

After changing `assets/data/equipment.json` or `assets/data/privacy.json` in the app, run `npm run sync`.
