# Hearts

The wallpapers hearted on x00, as a web app: a picker-style grid and a
full-screen viewer.
Mobile-first (swipe between wallpapers, swipe down to close), installable as a PWA, and styled after Apple's Human Interface
Guidelines (liquid glass only on the floating controls, never on content).

Only links are stored: the wallhaven page, the full image and thumbnail URLs,
size, purity, colours and tags. Images load straight from wallhaven.

## How the data gets here

```
~/Pictures/Wallhaven/Favorites ──(x00-wall-sync.path)──▶ x00-wall-sync ──▶ Neon (hearts table) ──▶ this app
                                     wallhaven API + key ─┘
```

- `x00-wall-sync` (in the dotfiles' `bin/`) runs on every heart or unheart. It
  looks up new wallpapers with the wallhaven key, upserts them, and deletes
  unhearted ones. It creates the `hearts` table on its first run.
- The app reads the table with `@neondatabase/serverless` on every visit (one
  small query, so a new heart shows at once and no cache storage is needed).

## Develop

```bash
x00-wall-sync --json .data/hearts.json   # your hearts, for local dev
npm install
npm run dev
```

Without `DATABASE_URL` the app reads `.data/hearts.json`; `HEARTS_JSON=path`
points it at another file (a SFW sample, for screenshots).

## Deploy (Cloudflare Workers, free plan)

The app runs on Cloudflare Workers through the OpenNext adapter
(`@opennextjs/cloudflare`); the compressed Worker is about 1 MiB, under the
free plan's 3 MiB. Wrangler needs Node 22.19+ (`.node-version`; on x00, run
it through `mise exec node@22 --`).

```bash
npx wrangler login                                   # once, in the browser
sed -n 's/^DATABASE_URL=//p' ~/.config/x00/neon.env | npx wrangler secret put DATABASE_URL
npm run deploy                                       # build + deploy
```

`npm run preview` runs the Worker build locally; it reads `DATABASE_URL`
from `.dev.vars` (gitignored). The database is a Neon project named `hearts`,
made with `neonctl`; its connection string lives only in
`~/.config/x00/neon.env` and the Worker's secret.

Every wallpaper in the list is rated sketchy or NSFW, so the app asks visitors
to confirm they're 18+ before it loads anything, and asks search engines not
to index it.
