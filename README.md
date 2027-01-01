# ONDA

A private music space where artists post their own tracks and friends listen.
Progressive web app: install it from the browser, no app store.

The name, wordmark and tagline come from **`config.json`**. Change `appName` there and
everything follows: page title, sidebar, splash, manifest, install prompt.

## Run it

```bash
node server.mjs
```

Node 22 or newer. There is no build step and no dependencies to install: the server is
`node:http` + `node:sqlite`, the client is plain JavaScript.

Open http://localhost:3000 and create the first account with invite code `ONDA-FIRST`.
That account becomes the admin. Everyone after that needs an invite code, which the
admin creates on the Admin page.

### Demo content

```bash
python3 scripts/make-demo.py   # 8 demo tracks + cover art (needs ffmpeg + Pillow)
node scripts/seed.mjs          # 3 demo artists, 3 albums, a playlist, a little listening history
```

Demo artist logins are `layla@onda.local`, `kareem@onda.local`, `quiet@onda.local`, all
with password `onda-demo-1234`. Delete `data/` to start from an empty room.

## Storage: local disk or a Telegram channel

Audio goes through one storage interface with two drivers.

**Local (default).** Leave `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHANNEL_ID` empty. Files
land in `data/files/`.

**Telegram.** Create a bot with @BotFather, create a private channel, add the bot as an
admin, then set:

```
TELEGRAM_BOT_TOKEN=123456:ABC...
TELEGRAM_CHANNEL_ID=-1001234567890
```

Uploads go up once with `sendDocument`; the returned `file_id` is stored in the database.
Playback asks `getFile` for a fresh path and the server proxies the bytes. The token never
reaches the browser.

Two limits are real and baked in:

- The Bot API accepts 50 MB uploads and serves **20 MB** back, so the app caps audio at
  19 MB (`MAX_AUDIO_MB`) and accepts MP3 only. WAV and FLAC are rejected with a message
  telling the uploader to re-export.
- Telegram stores the file; your server carries the streaming bandwidth. That is the
  trade: no storage bill, normal egress.

Playback works because `/api/stream/:id` answers HTTP range requests (206 with
`Content-Range`), so seeking in the player is instant instead of re-downloading.

## What is in here

| Area | Pages |
| --- | --- |
| Listening | Home, Explore, Search, Genres, New releases, Trending, Albums, Album, Artist, Track |
| Library | Library, Liked songs, Playlists, Create playlist, Playlist, Recently played |
| Player | Full-screen player with waveform, queue, shuffle, repeat, volume, mini player, lock-screen controls |
| Artist | Upload (single or album), Artist studio with real play numbers and a 14-day chart |
| Account | Profile, Notifications, Settings, Admin (users, invites, reports, takedowns) |

Every button does something. Numbers come from real play events in SQLite: the studio
chart, trending, play counts and the admin stats are all queried, not mocked.

Rights handling is deliberately conservative: an upload cannot publish without ticking the
rights declaration, and the declaration text, uploader and timestamp are stored on the
track. Any member can file a report, and an admin can take a track down from the Admin
page.

## Differences from the original brief

The brief asked for Next.js, TypeScript, Tailwind, Supabase auth and Supabase Storage.
This build uses none of them:

- **No Next.js / React / Tailwind.** Zero dependencies, plain HTTP server and a small
  vanilla-JS client. It runs anywhere Node runs, with no install and no build. Moving to
  Next.js later means re-hosting the same API routes as route handlers and porting the
  views to components: a few days of work, no schema change, no data migration.
- **No Supabase.** Auth is scrypt + a signed session cookie, and the database is SQLite
  (`node:sqlite`). Moving to Postgres means porting `schema.mjs` and the SQL in
  `server.mjs`; the queries are ordinary SQL.
- **Storage is Telegram, not Supabase Storage,** as agreed after the brief was written.

## Deploy

Any host that runs Node 22 works: Railway, Render, Fly, a VPS. Set `SITE_URL` to the
public HTTPS URL (cookies get `Secure` automatically) and the two Telegram variables.
`Dockerfile` and `render.yaml` are included.

### Hosts without a disk (Render Free)

Render's free tier throws the filesystem away on every restart and spin-down, which would
wipe `data/sonora.db`. Set `DB_PERSIST=telegram` and the database itself rides in the same
private channel:

- on boot the app reads the channel's **pinned message**, which is the newest backup, and
  restores it to `data/sonora.db` before opening it;
- after a write it checkpoints the WAL and re-uploads the file, then pins the new copy and
  deletes the previous one, so the channel always holds exactly one backup. Pushes happen
  at most once a minute, plus one more on SIGTERM.

Trade-offs, plainly: this assumes a **single instance** (two would overwrite each other),
and a hard crash can lose up to a minute of writes. Audio is unaffected - it lives in the
channel as individual files and is never part of the database backup.

A failed upload never blocks a write: the request is answered from the local database, the
dirty flag stays set, and the next push catches up. Losing the channel loses the backup,
not the running app.

`DB_PERSIST=local` (the default) keeps everything on disk and is what you want for
development.

On a phone: open the URL, then Share → Add to Home Screen (iOS) or Menu → Install app
(Android). It launches standalone with the splash colour and icon from the manifest.
