# Media Downloader Pro — Backend

FastAPI backend for the Media Downloader Pro Android app
(package `com.mediadownloader.pro`).

**Policy, up front:** this service does **not** scrape or extract media from
platforms in ways that bypass DRM, authentication, paywalls, or private
accounts, and does not circumvent platform terms. Authorized downloading is
supported for **direct media URLs** the user has the right to download
(their own files, openly-licensed/public-domain files, direct download links
a service provides). For TikTok, Instagram, Facebook, YouTube, X/Twitter,
Pinterest, Reddit, Vimeo, Dailymotion, Twitch, SoundCloud, Telegram and
Threads, the API detects the platform and returns an honest
`official_export_only` capability with the platform's official
save/share/export guidance. There is no fake "downloadable" success anywhere:
unconfigured subscription verification returns **501**, blocked URLs return
**422**, unknown pages return `capability: "unknown"`.

## Stack

- FastAPI + Pydantic v2 (OpenAPI docs at `/docs`)
- SQLAlchemy 2.0 — SQLite by default for local dev/tests, PostgreSQL in
  production via `DATABASE_URL`
- JWT access tokens (PyJWT), passwords hashed with PBKDF2-HMAC-SHA256
  (600k iterations, per-password salt, via `hashlib` — never plaintext)
- Custom in-memory rate limiter (Redis option documented below)
- Redis-optional task queue with in-process fallback
- SSRF-hardened URL analysis (see `app/ssrf.py`)

## Run locally

```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # edit JWT_SECRET at minimum
export $(grep -v '^#' .env | xargs)   # or use your process manager / direnv
uvicorn app.main:app --reload --port 8000
# Open http://127.0.0.1:8000/docs  and  http://127.0.0.1:8000/health
```

Tables are created automatically on startup (and platform providers seeded),
so SQLite works with zero setup. Tests need no Postgres and no network:

```bash
python -m pytest tests/ -q
```

## API summary

| Method | Path | Auth | Notes |
|---|---|---|---|
| GET | `/health` | – | DB + queue status |
| POST | `/auth/register` | – | email + password (≥8 chars) |
| POST | `/auth/login` | – | returns JWT bearer token |
| GET | `/auth/me`, `/users/me` | ✓ | current user |
| GET/PUT | `/users/me/settings` | ✓ | language ar/en, theme, quality, wifi-only, notifications |
| POST | `/analyze` | ✓ | platform detection or direct-media HEAD probe |
| POST/GET | `/download-tasks` | ✓ | create (direct media only) / list |
| GET/PATCH/DELETE | `/download-tasks/{id}` | ✓ | own tasks only; terminal status writes history |
| GET/POST | `/download-history` | ✓ | list / add |
| DELETE | `/download-history/{id}` | ✓ | |
| GET | `/platform-providers` | – | platforms + honest capability + guidance |
| POST | `/subscriptions/verify` | ✓ | Google Play verify; **501 if not configured** |
| GET | `/subscriptions/me` | ✓ | verified subscriptions |

Errors are JSON `{"detail": ...}` and are also written to `error_logs`.

## Database

Tables: `users`, `subscriptions`, `subscription_transactions`,
`download_tasks`, `download_history`, `media_metadata`,
`platform_providers`, `user_settings`, `error_logs`
(models in `app/models.py`, Postgres DDL in `schema.sql`,
Alembic-style migration in `migrations/001_init.py`).

Production Postgres:

```bash
DATABASE_URL=postgresql+psycopg://user:password@host:5432/media_downloader \
  python migrations/001_init.py
DATABASE_URL=postgresql+psycopg://... JWT_SECRET=<long-random> \
  uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 4
```

Put it behind HTTPS (reverse proxy / platform TLS). Set `CORS_ORIGINS` to
your real origins — do not use `*` with credentials in production.

## Security notes

- **SSRF** (`app/ssrf.py`): http/https only, no embedded credentials,
  localhost/`*.local`/`*.internal` blocked, literal IPs and *every*
  DNS-resolved address must be globally routable (private, loopback,
  link-local incl. cloud metadata `169.254.169.254`, multicast, reserved
  blocked; IPv4-mapped IPv6 unwrapped). Redirects are followed manually
  (max 3) with re-validation per hop. Probe has a timeout
  (`ANALYSIS_TIMEOUT_SECONDS`) and a content-length cap
  (`ANALYSIS_MAX_CONTENT_LENGTH_BYTES`); only HEAD (or a 1-byte range GET
  fallback) is used, never a full download.
  *Residual risk:* DNS-rebinding TOCTOU between validation and connect —
  mitigate with an egress firewall/proxy blocking private ranges.
- **Rate limiting** (`app/rate_limit.py`): in-memory sliding window per
  client IP + route group, `429` + `Retry-After`. Per-process only; for
  multi-instance production use a Redis-backed limiter (e.g. slowapi with
  Redis storage) — same response contract.
- **Queue** (`app/queue.py`): if `REDIS_URL` is set and `redis` is
  installed, task IDs go to a Redis list for a separate worker; otherwise
  an in-process queue is used (dev/single-instance; lost on restart). The
  backend coordinates/records tasks — the Android client downloads the
  authorized direct-media file on-device.
- **Auth**: generic login errors (no account enumeration), tokens expire
  (`ACCESS_TOKEN_EXPIRE_MINUTES`). Add refresh tokens / email verification
  before a public launch if needed.

## Google Play subscriptions

Verification is real but requires your own Play Console setup — it cannot
work without it, and returns 501 until configured:

1. In Google Play Console, create the subscription products
   (e.g. `premium_monthly`, `premium_yearly`) for `com.mediadownloader.pro`.
2. Create a Google Cloud service account, grant it access in Play Console
   (Users and permissions → invite the service-account email with
   "View financial data / Manage orders" as appropriate), download its JSON key.
3. Set `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON=/path/to/key.json` and
   `GOOGLE_PLAY_PACKAGE_NAME=com.mediadownloader.pro`, restart.
4. The app sends `{product_id, purchase_token}` to `POST /subscriptions/verify`;
   the server calls the Play Developer API
   (`purchases.subscriptionsv2.get`), stores the subscription + a
   transaction row with the raw response for audit, and returns the status.
5. Also configure **Real-time Developer Notifications (RTDN)** via Pub/Sub
   for renewals/cancellations — not included here; polling `/verify` on app
   launch is the interim approach. Acknowledge purchases in the app/server
   flow per Play Billing requirements.

## Deployment checklist

- [ ] `JWT_SECRET` long random value, secrets via env/secret manager only
- [ ] Postgres `DATABASE_URL`, migration applied, backups on
- [ ] HTTPS in front, `CORS_ORIGINS` restricted
- [ ] Redis for queue + rate limiting if running >1 instance
- [ ] Egress rules blocking private IP ranges (SSRF defence in depth)
- [ ] Play service account configured; RTDN set up
- [ ] Log aggregation / monitoring on `/health` and `error_logs`
