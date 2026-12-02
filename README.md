# Backline

Find bandmates and venues that fit your sound. Free for musicians, including messaging.
Phase 1 covers Dallas-Fort Worth.

Built with SvelteKit (static build for GitHub Pages) and Supabase (database, sign-in, live chat).

## What's in Phase 1

- Sign in with an email link or Google
- Musician profiles: instruments with skill level, genres, location and travel radius, availability, bio, and music/video embeds (YouTube, Spotify, SoundCloud)
- Musician search by instrument, skill, genre and distance
- Venue listings with genres, capacity, pay model and tech details
- "Best fit for me" venue matching with a score and the reasons it matched
- Free direct messages with live updates, plus block and report
- Ad slots that stay empty until ads are switched on (never on messaging or profile editing)

## Set up Supabase (one time)

1. Create a free project at [supabase.com](https://supabase.com).
2. Open **SQL Editor** and run `supabase/migrations/0001_init.sql`, then `0002_seed.sql`, then `0003_grants.sql`.
   The seed adds genres, instruments and 8 **sample** DFW venues (fictional, marked "Sample").
3. **Authentication > URL Configuration**: set the Site URL to where the app is hosted
   (for example `https://limelizardgames.github.io/backline/`) and add `http://localhost:5173/**` as a redirect URL for local work.
4. Optional: **Authentication > Providers > Google** to turn on Google sign-in.
5. Copy the project URL and the **publishable (anon)** key from **Project Settings > API Keys**. Never use the secret key; the build refuses it.

## Run it locally

```sh
cp .env.example .env   # paste your Supabase URL and anon key
npm install
npm run dev
```

## Deploy to GitHub Pages

1. In the repo, **Settings > Pages > Source: GitHub Actions**.
2. **Settings > Secrets and variables > Actions > Variables**: add `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
3. Push to `main`. The workflow in `.github/workflows/deploy.yml` builds and publishes the site.

With a custom domain, add a variable `CUSTOM_DOMAIN` = `true` so the site is served from the root instead of `/backline`.

Note: GitHub Pages on a private repository needs a paid GitHub plan. On GitHub Free, make the repo public or host the `build` folder elsewhere (Netlify and Cloudflare Pages both have free tiers).

## Matching

`match_venues()` in the database scores each venue from 0 to 100:

| Signal | Weight |
| --- | --- |
| Genre overlap (related sub-genres count half) | 40 |
| Distance within the musician's travel radius | 25 |
| Act size vs stage (neutral until profiles record band size) | 15 |
| Has a PA | 10 |
| Backline provided | 10 |

The weights live in one SQL function so they're easy to tune.

## Moving the repo later

Transfer it in **Settings > Danger Zone**, then turn Pages back on, re-add the Actions variables, and update the Supabase Site URL.
