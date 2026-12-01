# Community Project

A full-stack community platform built with **Express**, **Angular 20**, and **PostgreSQL**, plus a **Flutter** mobile app (Android + iOS) that uses the same API. It supports communities, posts (with an admin approval/moderation workflow), comments, likes, businesses, events, jobs, notifications, and real-time WebSocket features.

---

## Tech Stack

| Layer     | Technology                                      |
|-----------|-------------------------------------------------|
| Frontend  | Angular 20, Angular Material 20, Bootstrap 5.3  |
| Backend   | Express 5, TypeScript 5.7                       |
| Database  | PostgreSQL 14+                                  |
| DB access | Knex 3 query builder over the `pg` driver (no ORM) |
| Auth      | JWT (access + refresh tokens) via `jsonwebtoken`|
| Real-time | Socket.IO 4                                     |
| Maps      | Google Maps API (@angular/google-maps)          |
| Mobile    | Flutter 3.47 (Android + iOS) — see [`mobile-app/README.md`](mobile-app/README.md) |

---

## Prerequisites

Make sure the following are installed before starting:

- **Node.js** v20.19 or higher (or v22.12+ / v24+; required by Angular 20 and sharp) — https://nodejs.org
- **npm** v9 or higher (comes with Node.js)
- **PostgreSQL** v14 or higher — https://www.postgresql.org/download
- **Angular CLI** (optional, for `ng` commands)
  ```bash
  npm install -g @angular/cli
  ```

---

## 1. Clone the Repository

```bash
git clone <your-repo-url>
cd Community_Project
```

---

## 2. Configure the Backend Environment

The backend reads configuration from `backend/.env`. Copy the example and fill in your local values:

```bash
cd backend
cp .env.example .env
```

Environment variables are validated at startup with Zod (see `src/config/env.ts`) — the server
exits immediately if a required value is missing or malformed.

```env
# ── Application ───────────────────────────────────────────────────────
PORT=3000
NODE_ENV=development

# ── Database (PostgreSQL) ─────────────────────────────────────────────
DB_HOST=localhost
DB_PORT=5432
DB_NAME=community_db
DB_USER=postgres
DB_PASSWORD=your-db-password

# ── JWT (each secret must be at least 32 characters) ──────────────────
JWT_SECRET=your-access-token-secret-min-32-chars
JWT_ACCESS_EXPIRES_IN=2h
JWT_REFRESH_SECRET=your-refresh-token-secret-min-32-chars
JWT_REFRESH_EXPIRES_IN=30d

# ── OTP (secret must be at least 32 characters) ───────────────────────
OTP_TOKEN_SECRET=your-otp-token-secret-min-32-chars
OTP_TOKEN_EXPIRES_IN=10m
OTP_EXPIRES_MINUTES=5
OTP_MAX_ATTEMPTS=5

# ── CORS / URLs ───────────────────────────────────────────────────────
CORS_ORIGIN=http://localhost:4200
APP_URL=http://localhost:3000
FRONTEND_URL=http://localhost:4200

# ── File Uploads ──────────────────────────────────────────────────────
UPLOADS_PATH=uploads

# ── Email (SMTP) — optional, omit to use an Ethereal test account ─────
SMTP_HOST=
SMTP_PORT=
SMTP_SECURE=
SMTP_USER=
SMTP_PASS=
EMAIL_FROM=
ADMIN_EMAIL=

# ── Twilio (WhatsApp OTP) — optional, omit to disable ─────────────────
TWILIO_ACCOUNT_SID=
TWILIO_AUTH_TOKEN=
TWILIO_WHATSAPP_FROM=

# ── OpenAI — optional, omit to disable ────────────────────────────────
OPENAI_API_KEY=
OPENAI_MODEL=gpt-4o-mini

# ── Google OAuth 2.0 — optional, omit to disable Google sign-in ───────
GOOGLE_CLIENT_ID=
```

**Variable reference:**

| Variable                | Required | Description                                                  |
|-------------------------|----------|--------------------------------------------------------------|
| `PORT`                  | no (3000)| Port the Express server listens on                           |
| `NODE_ENV`              | no       | `development` / `production` / `test`                        |
| `DB_HOST`               | yes      | PostgreSQL host                                              |
| `DB_PORT`               | no (5432)| PostgreSQL port                                             |
| `DB_NAME`               | yes      | Database name (e.g. `community_db`)                          |
| `DB_USER`               | yes      | Database user                                               |
| `DB_PASSWORD`           | yes      | Database password                                           |
| `JWT_SECRET`            | yes      | Access-token signing secret (min 32 chars)                  |
| `JWT_ACCESS_EXPIRES_IN` | no (2h)  | Access token expiry (e.g. `2h`, `15m`); clients refresh automatically |
| `JWT_REFRESH_SECRET`    | yes      | Refresh-token signing secret (min 32 chars)                 |
| `JWT_REFRESH_EXPIRES_IN`| no (30d) | Refresh token expiry                                        |
| `OTP_TOKEN_SECRET`      | yes      | OTP token signing secret (min 32 chars)                     |
| `OTP_TOKEN_EXPIRES_IN`  | no (10m) | OTP token expiry                                            |
| `OTP_EXPIRES_MINUTES`   | no (5)   | OTP validity window in minutes                              |
| `OTP_MAX_ATTEMPTS`      | no (5)   | Max OTP verification attempts                               |
| `CORS_ORIGIN`           | no       | Allowed CORS origin (default `http://localhost:4200`)       |
| `APP_URL`               | no       | Public backend URL                                          |
| `FRONTEND_URL`          | no       | Frontend URL used in links/redirects                        |
| `UPLOADS_PATH`          | no       | Directory for uploaded files (default `uploads`). With R2 it still anchors the sibling `private-uploads/` and `tmp-uploads/` folders |
| `CHAT_ENABLED`          | no (off)  | `true` shows one-to-one and community group chat; otherwise chat is hidden in the web and mobile apps and its API answers 404 (nothing is deleted) |
| `STORAGE_DRIVER`        | no (local)| Where files are stored: `local` or `r2` (see [File Storage](#file-storage-local-disk-or-cloudflare-r2)) |
| `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_PUBLIC_BUCKET`, `R2_PRIVATE_BUCKET`, `MEDIA_PUBLIC_URL` | with `r2` | Cloudflare R2 credentials, the two buckets and the public bucket's custom domain (also needed by `npm run storage:migrate`) |
| `CLOUDFLARE_ZONE_ID`, `CLOUDFLARE_PURGE_TOKEN` | no | Purge Cloudflare's cache when a public file is deleted or hidden |
| `R2_ENDPOINT`           | no       | Override the S3 endpoint (default `https://<R2_ACCOUNT_ID>.r2.cloudflarestorage.com`) |
| `FRONTEND_DIST_PATH`    | no       | Path to the built Angular app (`ng build` output) for same-domain production deployment; skipped if it has no `index.html` |
| `SMTP_*`, `EMAIL_FROM`, `ADMIN_EMAIL` | no | Email delivery; omit to fall back to an Ethereal test account (**development only** - in other environments email is not sent without SMTP) |
| `DB_SSL_REJECT_UNAUTHORIZED` | no (true) | Production DB TLS certificate verification; set `false` only for a self-signed DB certificate |
| `SEED_ADMIN_PASSWORD`   | prod seed | Password (min 12 chars) for the initial `admin` user created by `npm run seed`; in production the admin is **not** created without it. Remove it from `.env` after the first run |
| `OTP_ECHO_ON_SCREEN`    | no (off) | **Temporary, insecure bridge:** `true` returns the OTP in the API response (shown on screen) when no Twilio sender is configured; always on in `development`. Remove once Twilio is set up |
| `TWILIO_*`              | no       | WhatsApp OTP via Twilio; omit to disable                    |
| `OPENAI_API_KEY`, `OPENAI_MODEL` | no | OpenAI integration; omit to disable                       |
| `GOOGLE_CLIENT_ID`      | no       | Google OAuth client ID; omit to disable Google sign-in      |

> **Note:** the Google **Maps** key is a *frontend* value (set in `frontend/src/environments/`), not
> a backend variable. The backend only uses Google **OAuth** via `GOOGLE_CLIENT_ID`.

---

## 3. Configure the Frontend Environment

Open `frontend/src/environments/environment.ts` and set your API/WebSocket URLs and Google Maps key:

```ts
export const environment = {
  production: false,
  apiUrl: 'http://localhost:3000/api',
  wsUrl: 'http://localhost:3000',
  googleMapsApiKey: 'YOUR_GOOGLE_MAPS_API_KEY',  // <-- replace this
};
```

> The app works without a Google Maps key, but map features will not render.

---

## 4. Create the PostgreSQL Database

Connect to PostgreSQL and create the database:

```bash
# Using psql
psql -U postgres -c "CREATE DATABASE community_db;"
```

Or create it via **pgAdmin** or any PostgreSQL GUI tool.

---

## 5. Install Backend Dependencies

```bash
cd backend
npm install
```

---

## 6. Run Database Migrations

Apply the Knex migrations to create all tables:

```bash
cd backend
npm run migrate
```

> This runs all migration files in `backend/migrations/` (configured via `knexfile.ts`) against the
> database defined by your `DB_*` variables. To undo the most recent batch, use
> `npm run migrate:rollback`.

---

## 7. Seed the Database

Populate the database with initial master data and an admin user:

```bash
cd backend
npm run seed
```

This runs the Knex seed files in `backend/seeds/`.

**What gets seeded:**

| Data        | Details                                              |
|-------------|------------------------------------------------------|
| Countries   | country master data (name, ISO code, dial code, flag)|
| Interests   | interest master data (Art, Sports, etc.)             |
| Admin user  | 1 admin account — see default credentials below      |

---

## 8. Default Admin Credentials

After seeding, use these credentials to log in as admin:

| Field    | Value                   |
|----------|-------------------------|
| Username | `admin`                 |
| Password | `Admin@123`             |
| Email    | `admin@community.local` |
| Role     | `ADMIN`                 |

> **Change the admin password after first login in a production environment.**

---

## 9. Run the Backend

```bash
cd backend
npm run dev
```

The API will be available at: **http://localhost:3000/api**

| Script                     | Description                                  |
|----------------------------|----------------------------------------------|
| `npm run dev`              | Development mode with hot reload (nodemon)   |
| `npm run build`            | Compile TypeScript to `dist/`                |
| `npm test`                 | Security unit tests (Node test runner, no DB needed) |
| `npm run test:integration` | DB-backed security tests; runs only against a database whose name ends in `_test` (default `tamilya_security_test`, migrated first with `DB_NAME=tamilya_security_test npm run migrate`) |
| `npm run test:reels` | Reels end-to-end tests (real video through ffmpeg); same `_test` database rule; needs ffmpeg/ffprobe (set `FFMPEG_PATH` / `FFPROBE_PATH` if not on PATH) |
| `npm run start`            | Run the compiled server (`dist/src/server.js`) |
| `npm run migrate`          | Apply pending Knex migrations                |
| `npm run migrate:rollback` | Roll back the last migration batch           |
| `npm run seed`             | Run Knex seed files                          |

---

## 10. Install Frontend Dependencies

```bash
cd frontend
npm install
```

---

## 11. Run the Frontend

```bash
cd frontend
npm start
```

The app will be available at: **http://localhost:4200**

| Script          | Description                              |
|-----------------|------------------------------------------|
| `npm start`     | Development server with live reload      |
| `npm run build` | Production build (output to `dist/`)     |
| `npm test`      | Run unit tests with Karma                |

---

## Quick Start (Summary)

```bash
# 1. Create the database
psql -U postgres -c "CREATE DATABASE community_db;"

# 2. Backend setup
cd backend
cp .env.example .env      # then edit .env with your values
npm install
npm run migrate
npm run seed
npm run dev

# 3. Frontend setup (new terminal)
cd frontend
npm install
npm start

# 4. Mobile app (optional, new terminal) — full guide in mobile-app/README.md
cd mobile-app
cp env/dev.example.json env/dev.json   # set API_BASE_URL for your device
flutter pub get && dart run build_runner build
flutter run --dart-define-from-file=env/dev.json
```

---

## Knex Utility Commands

Run these from the `backend/` directory:

| Command                     | Description                                        |
|-----------------------------|----------------------------------------------------|
| `npm run migrate`           | Apply all pending migrations (`knex migrate:latest`) |
| `npm run migrate:rollback`  | Roll back the most recent migration batch          |
| `npm run seed`              | Run all seed files (`knex seed:run`)               |
| `npx knex migrate:make <name> --knexfile knexfile.ts` | Create a new migration file in `migrations/` |
| `npx knex seed:make <name> --knexfile knexfile.ts`    | Create a new seed file in `seeds/`           |
| `npx knex migrate:status --knexfile knexfile.ts`      | Show applied vs. pending migrations          |

---

## File Storage (local disk or Cloudflare R2)

`STORAGE_DRIVER` chooses where uploaded files live. The database stores the same values either way
(`/uploads/...` paths and `chat-private/...` references), so switching needs no migration and no web or
mobile release.

| | `local` (default) | `r2` |
|---|---|---|
| Public files | `UPLOADS_PATH/` | public bucket; `/uploads/<key>` answers `302` to `MEDIA_PUBLIC_URL/<key>` |
| Private files (chat videos and documents, unpublished reels, verification documents) | `private-uploads/` | private bucket; the API checks permission, then redirects to a signed link or streams the file |
| Uploads | written in place | received by the API into `tmp-uploads/`, checked and processed, then sent to R2 |

Object keys are the paths inside those two folders. Use **separate buckets for development and
production**: the clean-up jobs delete files their database does not know about.

### One-time Cloudflare setup

1. Create a public and a private bucket (plus a second pair for development).
2. Create an R2 API token with **Object Read & Write**, limited to those buckets (one token for
   development, one for production).
3. Public bucket only: connect a custom domain such as `media.example.com` and leave the `r2.dev` URL
   disabled. Never give the private bucket a public domain.
4. CORS policy on both buckets (replace the origin with the web app's):
   ```json
   [{ "AllowedOrigins": ["https://app.example.com"], "AllowedMethods": ["GET", "HEAD"],
      "AllowedHeaders": ["Range"], "ExposeHeaders": ["Content-Length", "Content-Range", "Accept-Ranges"],
      "MaxAgeSeconds": 3600 }]
   ```
   On development buckets use `"*"` as the origin if a web client runs on a different origin than the API
   (Flutter web): the browser sends `Origin: null` after such a redirect.
5. A *Modify response header* rule for the media domain:
   - `X-Content-Type-Options: nosniff`
   - `Content-Security-Policy: default-src 'none'; img-src 'self' data:; media-src 'self'; style-src 'unsafe-inline'; sandbox`
6. Optional but recommended: an API token with **Cache Purge** on the zone, as `CLOUDFLARE_PURGE_TOKEN`.
   Without it a hidden or deleted file can stay in Cloudflare's cache until its cache time ends
   (1 hour for reels, up to 30 days for other files).

If nginx (not the backend) serves the web app and sends its own Content-Security-Policy, allow the media
domain and `https://<account id>.r2.cloudflarestorage.com` in `img-src` and `media-src`.

### Moving a running server to R2

**First deploy of this change.** `backend/.env` and old files in `backend/uploads/` used to be tracked
in git, so pulling the commit that untracks them removes them from the working tree. `scripts/deploy.sh`
restores them, but take your own copy first. If `git status` shows local changes to those files, `git pull`
refuses to run; do this instead:

```bash
mkdir -p ~/pre-r2 && cp -p backend/.env ~/pre-r2/ && cp -a backend/uploads ~/pre-r2/
git checkout -- backend/.env backend/uploads     # discards the local edits that were just copied
git pull origin main
cp -p ~/pre-r2/.env backend/.env
mkdir -p backend/uploads && cp -a ~/pre-r2/uploads/. backend/uploads/
bash scripts/deploy.sh
```

Then, from `backend/`:

1. Back up the database (`pg_dump`) and both upload folders. Check whether nginx serves `/uploads` from
   disk: `sudo nginx -T | grep -n -B3 -A8 uploads`.
2. Add the R2 settings to `.env`, keeping `STORAGE_DRIVER=local`. Rehearse against the development
   buckets first.
3. With the site still running, copy and check:
   ```bash
   npm run storage:migrate                      # dry run
   npm run storage:migrate -- --confirm         # upload; repeatable, never touches local files
   npm run storage:migrate -- --verify          # files uploaded meanwhile may show as missing
   ```
4. **Downtime starts:** `pm2 stop tamilya-backend`
5. Final pass. `--prune` removes objects whose file has since been deleted or moved (for example a reel
   hidden after the first copy). It treats the buckets as belonging to this app alone.
   ```bash
   npm run storage:migrate -- --confirm --prune
   npm run storage:migrate -- --verify          # must exit cleanly
   ```
   `--verify` also lists database references whose file was already missing from disk; these do not fail
   the check, because the migration cannot recover them.
6. Set `STORAGE_DRIVER=r2`. If nginx served `/uploads` from disk, proxy that location to the backend.
7. `pm2 restart tamilya-backend --update-env` and `sudo systemctl reload nginx`. **Downtime ends.**
   The backend refuses to start unless it can list, write and delete in both buckets (it writes and removes
   a tiny file under `_healthcheck/`).
8. Test: avatar, post image and video (with seeking), chat photo, video and document, a reel from upload
   to approval and hiding, a music track, a student verification document, a share link preview, and the
   browser console for blocked content. On a development bucket, also confirm that a wrong key makes
   uploads fail with `502 STORAGE_UNAVAILABLE`.

### Rolling back

The database needs no change. Stop the backend, copy the buckets back (using an
[rclone](https://rclone.org/) remote, here `r2:`), set `STORAGE_DRIVER=local`, undo the nginx change and
restart. Use `sync`, so files hidden or deleted since the switch stay that way, and preview it first:

```bash
rclone sync r2:<public-bucket>  <UPLOADS_PATH>    --backup-dir <folder-outside-both> --dry-run
rclone sync r2:<private-bucket> <private-uploads> --backup-dir <another-folder>      --dry-run
# then run both again without --dry-run
cp -a tmp-uploads/private/reels/source/. private-uploads/reels/source/   # reels still waiting to be processed, if any
```

### Afterwards

After a few stable weeks, archive the old folders off the server and delete them. R2 keeps no copy of a
deleted object, so schedule an `rclone copy` of both buckets to another location.

---

## Project Structure

```
Community_Project/
├── backend/                    # Express API server
│   ├── knexfile.ts             # Knex config (pg connection, migrations + seeds dirs)
│   ├── migrations/             # Knex migration files
│   ├── seeds/                  # Knex seed files (countries, interests, admin user)
│   ├── uploads/                # Public uploaded files with local storage (auto-created, not committed)
│   ├── private-uploads/        # Private files with local storage (not committed)
│   ├── src/
│   │   ├── server.ts           # Process entry (HTTP + Socket.IO)
│   │   ├── app.ts              # Express app: middleware + router mounting + error handler
│   │   ├── config/             # env.ts (Zod-validated), db.ts (Knex), multer.ts
│   │   ├── middleware/         # authenticate, authorize, rateLimiter, errorHandler
│   │   ├── services/           # email, otp, token, openai, whatsapp, notifications, audit, storage/ (local or R2)
│   │   ├── common/             # shared DTO helpers
│   │   ├── types/              # ambient types (e.g. express.d.ts)
│   │   └── modules/            # feature modules (router/controller/service/dto each)
│   │       ├── auth/           # Authentication (JWT, login, register, refresh)
│   │       ├── users/          # User management
│   │       ├── communities/    # Community CRUD & membership
│   │       ├── posts/          # Posts with approval workflow + comments/likes
│   │       ├── events/         # Community events
│   │       ├── jobs/           # Job listings
│   │       ├── business/       # Business directory
│   │       ├── notifications/  # Real-time notifications
│   │       ├── master-data/    # Countries & interests lookup
│   │       ├── otp/            # OTP send/verify endpoints
│   │       └── upload/         # File upload handling
│   └── .env                    # Environment variables (not committed)
│
├── mobile-app/                 # Flutter app (Android + iOS) — same API, see mobile-app/README.md
│   ├── env/                    # dev.example.json, dev.json (not committed), prod.json
│   └── lib/
│       ├── core/               # config, network (Dio + auth/refresh), storage, router, theme
│       └── features/           # greeting, auth (data/domain/presentation), home
│
└── frontend/                   # Angular 20 app (standalone components)
    └── src/
        ├── app/
        │   ├── core/           # services, models, guards, interceptors
        │   ├── shared/         # reusable components, pipes, directives, constants, utils
        │   ├── layouts/        # user / admin / public shell layouts
        │   └── pages/
        │       ├── landing/    # Public landing page
        │       ├── auth/       # Login & registration
        │       ├── user/       # User-facing pages
        │       ├── admin/      # Admin dashboard & management
        │       └── shared/     # Pages shared across roles
        └── environments/       # Environment config files
```

---

## Troubleshooting

### Server exits at startup with `[Config] Environment validation failed`
A required environment variable is missing or invalid (see the listed field). Common causes: a JWT
or OTP secret shorter than 32 characters, or a missing `DB_*` value. Fix `backend/.env` and restart.

### Backend can't connect to the database
- Ensure PostgreSQL is running.
- Verify the `DB_HOST` / `DB_PORT` / `DB_NAME` / `DB_USER` / `DB_PASSWORD` values in `backend/.env`.
- Confirm the database (`community_db`) has been created.

### `npm run migrate` fails
- Confirm the database exists and the `DB_*` credentials are correct.
- Migration files live in `backend/migrations/` and are configured in `knexfile.ts`.

### CORS errors in the browser
Check that `CORS_ORIGIN` (and `FRONTEND_URL`) in `backend/.env` match the URL your Angular app runs
on (default: `http://localhost:4200`).

### Port already in use
- Backend default port is `3000`. Change it via `PORT` in `backend/.env`.
- Frontend default port is `4200`. Change it with: `npm start -- --port 4201`

### Google Maps not rendering
Set a valid API key in `frontend/src/environments/environment.ts` (`googleMapsApiKey`) and ensure
the Maps JavaScript API is enabled in your Google Cloud Console project. (This is a frontend-only
setting — there is no backend Maps key.)
