# Phase Report — Media Downloader Pro

Date: 2026-12-31. Scope: downloader + social scheduler + file manager in one
app, FastAPI backend, Google Play Billing code, tests, build attempt.
Status key: ✅ done & verified · 🟡 partial · ⛔ blocked (with reason).

## Phase 1 — Flutter structure & UI ✅
- Scaffold `app/`, applicationId `com.mediadownloader.pro`, minSdk 24,
  Material 3 dark-default (black/charcoal, electric blue/purple) + light mode,
  Arabic/English localization with RTL, Riverpod, clean architecture
  (domain/data/presentation + features/), repository pattern.
- Screens: splash, onboarding, home (URL input, paste, analyze, platform
  chips, recent downloads, premium card, bottom nav), analysis + format
  selection, active downloads, history, library, favorites, premium,
  settings, language, storage, privacy, terms, help, video/audio players.
- Clipboard URL detection on open/resume (never prompts twice per link).
- Adaptive vector icon + splash. Bottom nav now 6 tabs:
  Home / Downloads / Library / Files / Scheduler / Settings.

## Phase 2 — Download engine & providers ✅ (code + unit tests)
- Real streaming downloads (dio), `.part` + rename, pause/resume via Range
  (clean restart if server ignores Range, 416 handling), cancel, FIFO queue
  (2 concurrent), auto-retry ×3 backoff, real progress/speed/ETA, 2 GiB cap,
  filename sanitization/dedupe, JSON persistence, restart restoration,
  Wi-Fi-only setting, throttled notifications, WorkManager resume.
- One provider class per platform (13) returning honest limitations with
  official guidance; direct-URL provider does a real HEAD/Range probe and
  rejects non-media. See README capability table.
- 🟡 No native foreground service yet (WorkManager + notifications only);
  no FFmpeg conversion/probing (documented, not faked).

## Phase 3 — Audio & media library 🟡
- Audio-only formats download as served; just_audio player, video_player
  with seek controls; library with All/Videos/Music/Favorites, search, sort,
  rename (display name), delete, share, info.
- 🟡 MP3 conversion/metadata editing/album art require FFmpeg — not included,
  not simulated.

## Phase 4 — Backend & database ✅
- FastAPI: auth (PBKDF2-hashed passwords, JWT), settings, download tasks CRUD
  + history, SSRF-guarded URL analysis (private/loopback/link-local/metadata
  IPs blocked incl. DNS-resolved, per-redirect re-validation), platform
  capability responses, rate limiting (429 + Retry-After), structured errors
  → `error_logs`, CORS via env, Redis-optional queue.
- All 9 tables (users, subscriptions, subscription_transactions,
  download_tasks, download_history, media_metadata, platform_providers,
  user_settings, error_logs) as SQLAlchemy models + `schema.sql` + migration.
  SQLite local default, PostgreSQL via `DATABASE_URL`. `.env.example`,
  OpenAPI at `/docs` (15 paths), 13 providers seeded.

## Phase 5 — Google Play Premium 🟡 (code done, store setup is Ahmed's)
- Flutter: `in_app_purchase`, monthly/annual (`premium_monthly` /
  `premium_annual`, marked TODO-configure), restore, prices only from Play,
  honest unavailable state, server-verification call, premium only on
  `{"verified": true}`, pending-verification state otherwise. A second
  billing service in `lib/data/billing/` implements the same contract —
  pick one listener path before release (noted in app/README).
- Backend: real Google Play Developer API verification
  (`subscriptionsv2.get`) when service-account env is set; otherwise clear
  501 not-configured (tested). Untested against real credentials; RTDN TODO.

## Phase 6 — Tests ✅
- Dart/Flutter: **142 passed, 0 failed** (`flutter test`): URL validation &
  platform detection (all platforms, short domains, lookalikes, CDNs),
  provider limitations, direct-provider probe (mock HTTP), download engine
  (queue, pause/resume, Range-ignoring server, cancel, retry, Wi-Fi-only,
  size limit, restart restore), billing verification outcomes, scheduler
  queue logic (auto-slots, recurrence incl. month clamp), caption limits,
  scheduler repository roundtrip, file-manager duplicates/sort/search/PIN/
  safe-folder, widget tests (splash→home, onboarding, Arabic RTL, premium).
- Backend: **52 passed** (`pytest`): auth, SSRF guard (17 cases), platform
  detection, rate limiting, subscription not-configured path.
- `flutter analyze`: **0 errors** (info-level deprecations only, mostly
  Flutter 3.50 `material.dart` deprecation notices).
- Not run: Android emulator/integration tests (no emulator installed;
  Java TCP block below also prevents Gradle builds here).

## Phase 7 — APK / AAB ⛔ blocked in this sandbox
- Toolchain installed & verified under `.tooling/` (~4.9 GB): Temurin JDK
  17.0.21, Flutter 3.50.4 / Dart 3.14.4, Android SDK 34/35/36,
  `flutter doctor` Android ✓, licenses accepted.
- Gradle wrapper added (9.5.0, matching Flutter 3.50 template; AGP 9.3.1,
  Kotlin 2.4.20, core-library desugaring for notifications).
  Distribution pre-fetched via curl; `gradlew --version` works.
- **Blocker:** Java TCP is intercepted in this sandbox ("other_tcp" denied),
  including localhost. Gradle 9 always forks a daemon communicating over
  localhost TCP (`Could not dispatch a message to the daemon`,
  `SocketConnection` broken pipe), and Maven/Google dependency downloads
  from Java fail the same way. So `flutter build apk --debug` cannot
  complete here. This is an environment permission issue, not a code error:
  analysis + 142 tests pass.
- Unblock: enable `other_tcp` = Ask in Muse settings → Permissions →
  Direct network protocols, then `flutter build apk --debug`; or build on
  Ahmed's machine/CI. Release AAB additionally needs Ahmed's upload keystore
  (debug signing placeholder with TODO in `app/android/app/build.gradle.kts`).

## Scope addition (2026-12-31) — Scheduler + File manager ✅
- Scheduler: compose (per-platform captions, real char limits, templates/
  hashtag sets, AI only with configured key), drafts, calendar, queue +
  auto-schedule slots, recurring, reminder + share-sheet publishing,
  connected-accounts (official OAuth URLs when client IDs configured,
  honest setup state otherwise, never faked), analytics (local counts only).
- File manager: scoped-storage + MediaStore browsing, categories, search/
  sort/grid, rename/move/copy/delete/share, multi-select, favorites,
  storage analysis, largest files, SHA-256 duplicate detection, cleanup
  suggestions, PIN safe folder (lock, not encryption — stated in UI).
- Integration: Files + Scheduler tabs in bottom nav; "Schedule post" from
  download/library items; "Send to scheduler" from file manager;
  downloads folder visible in file manager Downloads category.
- Manifest: READ_MEDIA_IMAGES/VIDEO/AUDIO, READ_MEDIA_VISUAL_USER_SELECTED,
  POST_NOTIFICATIONS, foreground-service permissions, FLN scheduled-
  notification receivers for reboot survival.

## Next steps for Ahmed
1. Enable `other_tcp` or build on his machine → debug APK; test on device.
2. Play Console: app, subscription products, testers, policy forms.
3. Upload keystore + release signing → AAB.
4. Deploy backend (HTTPS, PostgreSQL, secrets, Play service account);
   set `BACKEND_BASE_URL` dart-define.
5. Optional: social developer apps + backend OAuth exchange for direct
   auto-posting; `AI_API_KEY` for AI captions.
