# PAL server

Phones send a photo here, and this server asks Claude about it. It exists for one reason: an AI key inside an app can be copied by anyone who downloads it.

It keeps no photos, answers or accounts. It logs one line per request, without anything about the person.

| Address | What it does |
| --- | --- |
| `POST /v1/equipment` | Names the gym equipment in one photo |
| `POST /v1/check-in` | Says in which muscle areas growth is visible between photos of the same pose |
| `GET /privacy` | The privacy policy as a web page. App stores need this address |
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

## Put it online

- **One machine that keeps running** (Fly.io, Render, Railway, a VPS): start `node src/node.ts`. The daily limits are counted in memory. Set `PAL_ADDRESS_HEADER` to the header in which your host passes on the caller's address, or everyone shares one limit.
- **Vercel**: set `server` as the root directory. Many copies run at once there, so the limits only hold with a shared counter: add Upstash Redis and set its two variables.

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
