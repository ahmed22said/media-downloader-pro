# Media Downloader Pro

Three modules in one Android app (`com.mediadownloader.pro`), Flutter + FastAPI:

1. **Downloader** — analyze a link, download media you own or have rights to,
   with a real download manager (queue, pause/resume via HTTP Range, cancel,
   retry, progress/speed/ETA from real bytes, notifications, Wi‑Fi‑only).
2. **Social scheduler** (Publer-inspired feature set, own code/branding) —
   compose with per-platform captions and real character limits, drafts,
   content calendar, scheduling queue with auto-schedule slots, recurring
   posts, hashtag/caption templates, reminder + share-sheet publishing,
   connected-accounts and analytics screens that only claim what official
   APIs provide.
3. **File manager** — browse app storage + MediaStore categories
   (videos/music/images/documents/downloads), search/sort, rename/move/copy/
   delete/share, favorites, storage analysis, large-file and duplicate
   detection, cleanup suggestions, PIN-locked safe folder.

Downloaded media lands in the library/file manager and can be sent to the
scheduler compose screen in one tap ("Schedule post" / "Send to scheduler").

Arabic + English with full RTL, Material 3, dark theme by default
(black/charcoal, electric blue/purple), light mode available.

## Honesty constraints (by design)

- Only official/authorized download routes. No DRM, authentication, paywall,
  or private-account bypass. No scraping extractors.
- Platforms that prohibit third-party downloading return a clear limitation
  with official save/share/export guidance — never fake extraction.
- No simulated progress, no hardcoded success responses, no fake social
  connections or analytics numbers.
- Premium is granted only after server-side Google Play verification.

## Per-platform capability table (downloader)

| Platform | In-app download | Official route shown to the user |
|---|---|---|
| TikTok | ❌ limitation | In-app "Save video" when creator allows; favorites; own-data export |
| Instagram | ❌ limitation | Save/bookmark, share, own-data download |
| Facebook | ❌ limitation | Save video, share, own-data download |
| YouTube | ❌ limitation | YouTube Premium offline; YouTube Studio for own videos |
| X / Twitter | ❌ limitation | Bookmark/share; account archive for own media |
| Pinterest | ❌ limitation | Save Pin to board, share, creator's own site |
| Reddit | ❌ limitation | Save post, share, account-data route |
| Vimeo | ❌ limitation | Owner-enabled Download button; owner library |
| Dailymotion | ❌ limitation | Official player/share; creator studio export |
| Twitch | ❌ limitation | Twitch app/share; Creator Dashboard export (own) |
| SoundCloud | ❌ limitation | Artist-enabled Download; SoundCloud Go; own uploads |
| Telegram | ❌ limitation | Save in Telegram / forward to Saved Messages |
| Threads | ❌ limitation | Save/share; own-data download |
| Direct media file URL (MP4/WebM/MP3/M4A/WAV…) | ✅ real probe + download | — |
| Unknown non-media URL | ❌ honest error | Explains a direct authorized link is required |

Platform CDN URLs (e.g. googlevideo.com, cdninstagram.com, fbcdn.net) are
classified as their platform, not treated as authorized direct downloads.

### Scheduler publishing capability

| Route | Status |
|---|---|
| Reminder notification + copy caption + share sheet + mark published | ✅ works today, no accounts needed |
| Direct auto-posting via official APIs | ⏳ needs Ahmed's developer apps per platform + backend OAuth token-exchange endpoint (not yet implemented); UI says so, `connected` is never faked |
| Analytics | Local activity counts only until official APIs are connected |
| AI captions | Only with `--dart-define=AI_API_KEY=...` (OpenAI-compatible); otherwise honest disabled state |

## Repository layout

```
media-downloader-pro/
├── app/                  Flutter app (see app/README.md)
│   ├── lib/domain|data|core/        downloader engine, providers, billing
│   ├── lib/presentation/            downloader UI, theme, navigation shell
│   ├── lib/features/scheduler/      social scheduler module
│   ├── lib/features/files/          file manager module
│   ├── lib/l10n/                    Arabic/English localization
│   ├── android/                     com.mediadownloader.pro, minSdk 24
│   └── test/                        domain, scheduler, files, widget tests
├── backend/              FastAPI backend (see backend/README.md)
│   ├── app/  tests/  schema.sql  migrations/  .env.example
├── .tooling/             local JDK 17 + Flutter + Android SDK (env.sh)
├── README.md  PHASE_REPORT.md
```

## Setup

Toolchain already installed locally (JDK 17.0.21, Flutter 3.50.4 / Dart 3.14.4,
Android SDK 34/35/36, licenses accepted):

```bash
source ~/workspace/media-downloader-pro/.tooling/env.sh
cd ~/workspace/media-downloader-pro/app
flutter pub get
flutter analyze        # 0 errors (info-level deprecations only)
flutter test           # 142 tests
flutter build apk --debug
```

> **Build blocker in this sandbox:** Java processes cannot open TCP
> connections here (intercepted, "other_tcp" denied), and Gradle 9 always
> forks a daemon that talks over localhost TCP — so `assembleDebug` cannot
> run in this environment even though the Gradle distribution was pre-fetched
> via curl and `gradlew --version` works. Fix options: enable
> `other_tcp` (Ask) in Muse settings → Permissions → Direct network
> protocols, or build on a normal machine/CI with the commands above.
> Dart/pub networking works; analysis and all tests run.

Backend:

```bash
cd ~/workspace/media-downloader-pro/backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # set a long JWT_SECRET
uvicorn app.main:app --reload --port 8000   # OpenAPI docs at /docs
python -m pytest tests/ -q  # 52 tests
```

PostgreSQL in production via `DATABASE_URL=postgresql+psycopg://…`
(schema in `backend/schema.sql`, migration in `backend/migrations/`);
SQLite is the zero-config local default. Redis is optional
(`REDIS_URL`) for the queue/rate limiter across instances.

## What Ahmed must configure (cannot be done for him)

1. **Google Play Console**: create app `com.mediadownloader.pro`, subscription
   products `premium_monthly` / `premium_annual` with base plans (+ trial
   offer if wanted), license testers, internal-testing track, policy forms
   (data safety, permissions declarations).
2. **Signing keystore**: generate upload key, add `key.properties`, wire
   `signingConfigs.release` in `app/android/app/build.gradle.kts`
   (currently debug-signed with a TODO — Play will reject debug-signed AABs).
3. **Backend hosting**: deploy FastAPI + PostgreSQL (+Redis) over HTTPS,
   set env secrets, point the app at it
   (`--dart-define=BACKEND_BASE_URL=https://…`, replacing the
   `https://api.example.com` placeholder), and give the backend a Google
   Play service-account JSON for purchase verification
   (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `GOOGLE_PLAY_PACKAGE_NAME`).
4. **Social developer apps** (only if direct auto-posting is wanted):
   register apps with Meta/X/TikTok/Google/LinkedIn/Telegram BotFather,
   pass client IDs via `--dart-define` (FB_CLIENT_ID, IG_CLIENT_ID,
   X_CLIENT_ID, TIKTOK_CLIENT_KEY, YT_CLIENT_ID, LINKEDIN_CLIENT_ID,
   THREADS_CLIENT_ID, TELEGRAM_BOT_USERNAME, OAUTH_REDIRECT_URI), and
   implement the backend OAuth token-exchange endpoint.
5. Optional: `AI_API_KEY` dart-define for AI caption generation.

## Known limitations

- No FFmpeg: audio-only formats download as served; no MP4→MP3 conversion,
  thumbnail/duration/resolution probing. Metadata comes from URL + headers.
- Downloads live in app-private storage (`<app docs>/downloads`); share/export
  via share sheet. File-manager browsing is scoped-storage compliant
  (app dirs + MediaStore with permission; no `MANAGE_EXTERNAL_STORAGE`).
- Safe folder is a PIN lock, not encryption (stated in UI).
- Background downloads: WorkManager resume + notifications; a native
  foreground service for very long downloads is a documented TODO.
- Provider limitation messages are English; UI chrome is Arabic/English.
- Backend: no refresh tokens/email verification/RTDN yet; rate limiter and
  fallback queue are per-process without Redis.
