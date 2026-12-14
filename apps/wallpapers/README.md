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
- The app reads the table with `@neondatabase/serverless`, cached for about a
  minute (`"use cache"` + `cacheLife("minutes")`).

## Develop

```bash
x00-wall-sync --json .data/hearts.json   # your hearts, for local dev
npm install
npm run dev
```

Without `DATABASE_URL` the app reads `.data/hearts.json`; `HEARTS_JSON=path`
points it at another file (a SFW sample, for screenshots).

## Deploy

Vercel project with Root Directory `apps/wallpapers`. The Neon database is
created from Vercel's Storage tab, which adds `DATABASE_URL` to the project.
`vercel env pull` gives the laptop the same string for `~/.config/x00/neon.env`.

Every wallpaper in the list is rated sketchy or NSFW, so the app asks visitors
to confirm they're 18+ before it loads anything, and asks search engines not
to index it.
