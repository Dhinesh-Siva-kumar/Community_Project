# Project Memory — CLAUDE.md

Factual, stable context for this repository. Update only when something changes structurally
(new folder convention, new library, a rule worth not repeating). Day-to-day task details belong
in the prompt, not here.

---

## 1. Project Overview
- **What it is:** A full-stack community platform. Users join communities and post content (with an
  admin approval/moderation workflow), comment, and like; the app also covers businesses, events,
  job listings, notifications, and real-time features. Two surfaces: a user app and an admin console.
- **Stage:** Active development (functional, evolving).
- **Primary goal right now:** **Stabilize and refactor** — improve consistency and code quality of
  the existing Express + Knex backend and Angular frontend.

## 2. Tech Stack
- **Language(s):** TypeScript (backend `~5.7`, frontend `~5.9`).
- **Backend framework:** Express 5.
- **Frontend framework:** Angular 20 (standalone components) with Angular Material 20 + Bootstrap 5.3. Building it needs Node >= 20.19 (22.12+/24+), including on the production server (`scripts/deploy.sh` builds the frontend there).
- **Database:** PostgreSQL, accessed via **Knex 3** query builder over the raw `pg` driver.
  (There is **no ORM** — Prisma was fully removed.)
- **Key backend libraries:** `knex` + `pg` (DB & migrations/seeds), `zod` (validation of both env
  and request DTOs), `jsonwebtoken` (auth), `socket.io` (real-time), `helmet` +
  `express-rate-limit` (security), `multer` (uploads), `nodemailer` (email), `twilio`
  (WhatsApp OTP), `openai`, `google-auth-library` (Google sign-in), `bcryptjs`, `uuid`,
  `@aws-sdk/client-s3` + `lib-storage` + `s3-request-presigner` (Cloudflare R2).
- **Key frontend libraries:** `@angular/material`, `@angular/cdk`, `@angular/google-maps`,
  `bootstrap`, `@ngx-translate/core` (i18n), `socket.io-client`, `libphonenumber-js`, `rxjs`.
- **Package manager:** npm (separate `package.json` in `backend/` and `frontend/`).
- **Mobile app:** Flutter 3.47 / Dart 3.13 in `mobile-app/` (Android + iOS) — `flutter_riverpod` 3,
  `go_router`, `dio`, `flutter_secure_storage`, `freezed` + `json_serializable`, `flutter_svg`,
  `intl`, `fl_chart`, `image_picker`, `url_launcher`, `google_sign_in` (ID tokens for the backend's web
  client ID via `GOOGLE_WEB_CLIENT_ID`), `flutter_localizations` (EN/Tamil via `tr()`);
  dev: `mocktail`, `flutter_lints`, `flutter_launcher_icons`. Bundle ID `tech.infort.tamilya`.

## 3. Project Structure

### Backend (`backend/`)
```
backend/
  knexfile.ts            → Knex config (pg connection, migrations + seeds dirs)
  migrations/            → Knex migration files (timestamped .ts)
  seeds/                 → Knex seed files (e.g. 01_seed.ts: countries, interests, admin user)
  uploads/               → Public uploads with local storage (profiles/, posts/, videos/, reels/, …; not committed)
  private-uploads/       → Private files with local storage (chat/, reels/, student-verification/; not committed)
  src/
    server.ts            → Process entry: HTTP + Socket.IO bootstrap
    app.ts               → Express app: middleware order, router mounting, error handler
    config/              → env.ts (Zod-validated config), db.ts (Knex instance), multer.ts
    middleware/          → authenticate, authorize, rateLimiter, errorHandler
    services/            → cross-module services: email, otp, token, openai, whatsapp,
                           notifications.gateway (Socket.IO), audit
    common/dto/          → shared DTO helpers
    types/               → ambient types (e.g. express.d.ts request augmentation)
    modules/<feature>/   → feature modules (see pattern below)
```
Feature modules under `src/modules/` (auth, users, communities, posts, business, events, jobs,
notifications, master-data, otp, upload, chat, community-chat, reports) follow a consistent 4-file pattern:
```
<feature>.router.ts      → Express Router; wires routes + middleware to controller fns
<feature>.controller.ts  → thin HTTP layer: parse DTO with Zod, call service, send response
<feature>.service.ts     → business logic + Knex queries (the bulk of the code)
<feature>.dto.ts         → Zod schemas for request validation
```

### Frontend (`frontend/src/app/`)
```
core/
  services/      → API/domain services (api.service is the HTTP base; auth, user, post, job, ...)
  models/        → index.ts shared interfaces/types
  guards/        → auth.guard, admin.guard, guest.guard
  interceptors/  → auth.interceptor, error.interceptor
shared/
  components/    → reusable UI (file-upload, tag-input, toast, profile-*, etc.)
  pipes/ directives/ constants/ utils/
layouts/         → user-layout, admin-layout, public-layout (shells)
pages/
  landing/       → public landing page
  auth/          → login, register, forgot-password, admin-login
  user/          → user-facing pages (dashboard, profile, community, events, jobs, business)
  admin/         → admin console (dashboard, user-management, post-approval, ...)
  shared/        → pages shared across roles (e.g. community-detail)
app.routes.ts    → route table   app.config.ts → providers   app.component.* → root shell
```

### Mobile app (`mobile-app/`)
Feature-first clean architecture: `lib/core/` (config, network, storage, router, theme, utils,
widgets) and `lib/features/<feature>/{data,domain,presentation}/`. Consumes the **same** backend
API — never add mobile-only business logic or schema changes. Full guide: `mobile-app/README.md`.

### Where new code goes
- **New backend feature:** create `src/modules/<feature>/` with the four files above; mount its
  router in `app.ts` under `/api/<feature>`.
- **New backend cross-cutting helper:** `src/services/` (logic) or `src/middleware/` (request pipeline).
- **New Angular feature page:** under `pages/<role>/<feature>/`, with a matching service in
  `core/services/` for API calls and any types in `core/models`.
- **New reusable Angular UI:** `shared/components/`.
- **Avoid:** putting business logic/DB queries in controllers — keep controllers thin and push
  logic into services.

## 4. Build / Run / Test Commands

### Backend (run from `backend/`)
```
install            npm install
dev                npm run dev              # nodemon + ts-node, watches src/
build              npm run build            # tsc -> dist/
test               npm test                 # security, text and storage unit tests (node:test, no DB)
test:integration   npm run test:integration # DB-backed; only runs on a *_test database (see README)
start              npm run start            # node dist/src/server.js
migrate            npm run migrate          # knex migrate:latest
migrate:rollback   npm run migrate:rollback # knex migrate:rollback
seed               npm run seed             # knex seed:run
backfill:business-latlng  npm run backfill:business-latlng # geocode existing businesses missing lat/lng
backfill:reel-dimensions  npm run backfill:reel-dimensions -- [--confirm] # re-probe processed reels missing width/height/aspect_ratio (dry run without --confirm)
delete:user        npm run delete:user -- <userId> [--confirm] # HARD delete one user + all their data (dry run without --confirm)
storage:migrate    npm run storage:migrate -- [--confirm] [--prune] | [--verify] # copy local uploads into R2 / check them (dry run without --confirm; --prune only while STORAGE_DRIVER=local; see README "File Storage")
create:tamilya-community  npm run create:tamilya-community [-- [--admin=<email>] [--repair]] # create the official Tamilya community if missing + enrol missing users (MANUAL, one-time: NOT run by scripts/deploy.sh; idempotent; --repair re-applies its settings)
```

### Mobile app (run from `mobile-app/`)
```
codegen   dart run build_runner build                        # after changing @freezed models
dev       flutter run --dart-define-from-file=env/dev.json   # env/dev.json is git-ignored
analyze   flutter analyze                                    # must be zero issues
test      flutter test
release   flutter build apk|appbundle|ipa --release --dart-define-from-file=env/prod.json
```

### Frontend (run from `frontend/`)
```
install   npm install
dev       npm start          # ng serve -> http://localhost:4200
build     npm run build      # ng build -> dist/
test      npm test           # ng test (Karma + Jasmine)
```

## 5. Coding Conventions
- **Backend layering:** router → controller → service. Controllers stay thin: parse input with a
  Zod DTO (`SomeDto.parse(...)`), call the service, send the response. Services own business logic
  and all Knex queries.
- **Validation:** Zod everywhere — request DTOs in `*.dto.ts`, and environment variables in
  `config/env.ts`. Access config only through the exported `env` object (never `process.env`
  directly in feature code).
- **Error handling:** throw `new AppError(statusCode, message, code?)` for expected errors. Let
  `ZodError` / `MulterError` propagate — the central `errorHandler` middleware formats them
  (responses include a `requestId`). Controllers wrap bodies in `try/catch` and call `next(err)`.
- **Auth:** JWT access/refresh via `jsonwebtoken`; `authenticate` middleware populates `req.user`
  (`{ sub, role, ... }`); `authorize` guards roles (e.g. `ADMIN`).
- **Frontend:** Angular **standalone components** (no NgModules). Domain/API access goes through
  services in `core/services/`; HTTP wiring (auth token, error handling) lives in interceptors.
  i18n via `@ngx-translate`. UI uses Angular Material + Bootstrap.
- **Naming:** camelCase for variables/functions, PascalCase for classes/components/Zod schemas;
  files use kebab/dotted feature names (`posts.service.ts`, `auth.guard.ts`).

## 6. Architectural Decisions (the "why")
- **Express, not NestJS.** The backend was migrated off NestJS to plain Express 5. The original
  NestJS URL structure was preserved: a global `/api` prefix plus per-feature segments
  (e.g. `/api/posts`), and the standalone OTP endpoints at `/api/send-otp` and `/api/verify-otp`.
- **Knex + raw `pg`, not Prisma.** The project moved **completely** to Knex; Prisma was fully
  removed (no `schema.prisma`, no Prisma client, no `DATABASE_URL`). Schema changes are made via
  Knex migration files in `backend/migrations/`; reference/admin data via Knex seeds in
  `backend/seeds/`. The DB connection is configured by discrete `DB_*` env vars.
- **Zod as the single validation tool** for both runtime config (`env.ts`) and request DTOs, so
  invalid config fails fast at startup and invalid requests fail uniformly at the edge.
- **Centralized error handling** via one `errorHandler` so all responses share a shape and a
  `requestId`.
- **Same-domain production deployment.** In production the Express app itself serves the built
  Angular app (from `FRONTEND_DIST_PATH`, default `../frontend/dist/frontend/browser`) and falls
  back to `index.html` for any non-`/api`, `/share`, `/uploads`, `/health` GET route, so
  `apiUrl: '/api'` / `wsUrl: ''` in `frontend/src/environments/environment.prod.ts` (and share
  links built from `window.location.origin`) resolve correctly on one origin. This is skipped
  automatically if that directory has no `index.html` (e.g. local dev, where `ng serve` runs on
  its own port) — see `backend/src/app.ts`.

## 7. Things Claude Should NEVER Do
- (No project-specific hard rules defined. Follow general good practice and confirm before
  destructive or irreversible actions.)

## 8. Things Claude Should ALWAYS Do
- Run the relevant build/tests before declaring a backend or frontend task done
  (`npm run build` in the affected package; `npm test` for frontend logic changes).
- Keep schema changes in Knex migrations and reference data in seeds — never hand-edit the DB to
  make code work.
- Follow the module pattern (router/controller/service/dto) for new backend features and keep
  controllers thin.
- Keep `README.md` and this file consistent when the stack or structure changes.

## 9. Known Issues / Quirks
- **Security hardening (done):** `.env.example` and `knexfile.ts` no longer carry/print secrets, and the
  default access-token TTL is 2h. `backend/.env` and `backend/uploads/` were tracked in git until the R2 storage
  change untracked them (until that reaches `main`, `main` still tracks them); **the old secrets stay in git history
  and must be rotated**. `scripts/deploy.sh` backs up/restores both around `git pull` for that reason; local edits to
  a tracked `.env` on the server make the pull abort (README "File Storage" has the manual steps).
- **File storage (`services/storage/`):** every stored file goes through the exported `storage` driver, chosen by
  `STORAGE_DRIVER=local|r2` (default `local`). **Never use `fs`/`UPLOADS_PATH` directly for an uploaded file.** A file is
  an `ObjectRef {scope: public|private, key}`; the key is its path under `uploads/` or `private-uploads/`, and the DB
  keeps the same `/uploads/...` and `chat-private/<file>` values in both modes. Write with `putBuffer`, or write to
  `stagingPath(ref)` (multer, ffmpeg) and then `commitFile(ref)` after validation; read with `withLocalFile`/`read`;
  serve with `send` (R2: signed redirect, or `stream: true` for verification documents). With R2, `/uploads/*` is a 302
  to `MEDIA_PUBLIC_URL` (`middleware/mediaRedirect.ts`), staging lives in `tmp-uploads/` (swept by
  `storage-sweeper.service.ts`, except reel sources awaiting processing), public deletes/moves purge Cloudflare's cache
  when configured, and storage failures are 502 `STORAGE_UNAVAILABLE`. New media hosts must be added to the CSP via
  `storage.mediaOrigins()`. A new DB column that names a file must be added to `storage/references.ts` (used by
  `npm run storage:migrate -- --verify`). Dev and production need separate buckets (sweepers delete unknown files).
  Tests force `local`; `tests/storage.test.ts` runs the R2 driver against `tests/fake-s3.ts`.
- **Uploads ownership:** `saveBufferToFile` records each stored file in `upload_ownership` (user bound via
  `services/user-context.ts` by `authenticate`). Services that accept client-supplied `/uploads/...` paths call
  `assertOwnsUploads()`; non-admins can only reference files they uploaded or that are already on the record.
- **Re-moderation:** a non-admin edit that changes moderated fields of an APPROVED post/business/job/event sends
  it back to PENDING (`common/moderation.ts`). Rejecting an APPROVED business/job returns 409 (reject hard-deletes).
- **Registration source (`users.heard_about`, migration 20240115):** answer to "How did you hear about Tamilya" (codes in `backend/src/common/dto/heard-about.ts` + `frontend/src/app/shared/constants/heard-about.ts`, kept in sync). The web register page requires it; the API field is **optional on purpose** (Google sign-up doesn't send it, and mobile accounts created before the mobile register form asked for it are `null` too, so those users and all older ones show "Not provided"; the mobile register form now asks for it, codes in `mobile-app/lib/features/auth/domain/entities/heard_about.dart`, kept in sync). Admins see it in the user detail drawer, the list column and `heardAbout` filter (`GET /api/users?heardAbout=`), and the Super Admin CSV export ("Heard about").
- **Seeds:** `npm run seed` creates the `admin` user in production only if `SEED_ADMIN_PASSWORD` (>= 12 chars) is set.
- **OTP on screen:** the code is returned as `devOtp` only in `development`, or in other environments while the opt-in
  `OTP_ECHO_ON_SCREEN=true` bridge is set AND no Twilio sender is configured (`shouldEchoOtp()` in `otp.service.ts`). While
  it is on, anyone can pass phone verification and reset accounts whose username+phone they know; remove it once Twilio exists.
- Some frontend files are very large (e.g. `pages/landing/landing.component.*` and several
  `*.scss`); refactor with care.
- `GOOGLE_MAPS_API_KEY` is a **frontend-only** value (set in `frontend/src/environments/`), not a
  backend env var. Google **OAuth** uses the backend `GOOGLE_CLIENT_ID`.
- There are now **two separate** Google Maps API keys — don't conflate them: the frontend's
  `GOOGLE_MAPS_API_KEY` above (Maps JavaScript API, HTTP-referrer-restricted, browser-only)
  and the backend's `GOOGLE_MAPS_GEOCODING_API_KEY` (Geocoding API, IP-restricted,
  server-only — used by `backend/src/services/geocoding.service.ts` to auto-fill a
  business's `latitude`/`longitude` from its address on create/update).

- **Mobile app API URL** comes only from `mobile-app/env/*.json` via `--dart-define-from-file`
  (Android emulator → `10.0.2.2`, physical phone → laptop LAN IP). Plain HTTP is allowed in
  **debug builds only** (Android `src/debug` network config; iOS "Debug Network Exceptions" build
  phase). Release Android builds are signed only via the git-ignored `android/key.properties`
  (upload keystore); without it the release build fails on purpose. Never re-add debug signing:
  Play Protect flags it as harmful. Store-compliance checklist: `mobile-app/README.md` §4.
- **One-to-one chat (`modules/chat`)** is generic: `chat_conversations` (one row per user pair, stored sorted) +
  `chat_messages` (`delivered_at`/`read_at`), REST under `/api/chat` and a Socket.IO `/chat` namespace
  (`chat.gateway.ts`, same JWT handshake as `/notifications`; events `chat:send|read|typing` in, `chat:message|read|
  delivered|typing` out). Every action re-checks participation (`assertParticipant`); new conversations are gated by
  `canStartConversation` per `contextType`: `direct` (default; any active member can message any other, blocked pairs
  refused, 30 new conversations/hour) and `student_connect` (accepted connection + `STUDENT_CONNECT_MODEL=IN_APP_CHAT`).
  One conversation per user pair regardless of context. **Message requests (migration 20240103):** a new `direct` conversation starts `PENDING` (`chat_conversations.status`/`requested_by`/`responded_at`; older rows are `ACCEPTED`). The requester may send one plain text message (no photo/reel; 409 `CHAT_REQUEST_PENDING` after that); the recipient sees it only under `GET /chat/conversations?box=requests` (never in the unread badge; `/chat/unread-count` returns `requestCount`) and can `POST /conversations/:id/accept|decline|block` (`DELETE .../block` unblocks). Replying also accepts. `DECLINED` refuses the requester (403 `CHAT_REQUEST_DECLINED`) until the decliner writes to them. `student_connect` conversations are born `ACCEPTED`. Socket events `chat:request` / `chat:request-updated`; a request push never contains the message text. Web: Requests filter on `/user/messages` + `chat-panel`, banner in `chat-thread`; mobile: Requests chip in `ChatInboxList`, banner/Block in `chat_thread_screen.dart`. Sends are idempotent: clients pass a `clientId` (stored in `chat_messages.client_message_id`) so a REST retry after a socket ack timeout returns the stored message. `GET /chat/conversations/:id/messages` pages with `beforeId`/`afterId` (message ids compared as `(created_at, id)`; `afterId` is the reconnect resync), not timestamps. Socket events skip the Express limiters, so `chat.gateway.ts` has its own per-connection budget; `sendMessage` re-checks both accounts' `is_active`/`is_blocked` (open sockets outlive the handshake) and `disconnectChatUser` runs wherever `disconnectUser` does. Presence/typing/edit honour blocks. Per-user conversation settings live in `chat_conversation_settings` (`PUT /chat/conversations/:id/mute` silences push; `DELETE /chat/conversations/:id` hides it from that user's inbox until a newer message arrives, nothing is deleted). A received message can be reported with `POST /api/reports` `targetType: CHAT_MESSAGE` (recipient only; admins see a 80-char snippet). **Videos and documents (migration 20240104):** `attachment.type` is `image|video|file`. Photos stay public under `/uploads/chat`; videos (mp4/webm/mov, `CHAT_VIDEO_MAX_BYTES` 50 MB) and documents (pdf/doc(x)/xls(x)/ppt(x)/txt/csv/zip, `CHAT_FILE_MAX_BYTES` 20 MB) are uploaded with `POST /api/chat/uploads` into `private-uploads/chat/` (allow-list + magic-byte check in `services/chat-storage.service.ts`; `attachment_url` holds `chat-private/<file>`, size/mime come from the server's copy) and are streamed by `GET /api/chat/attachments/:messageId?token=` (signed 6 h token, minted per message in `mapMessage`, so participants only; 404 otherwise). One file per message (deleting the message deletes the file). Expired links are renewed with `GET /api/chat/messages/:id/attachment` (web refreshes on a video error / near-expiry document click; mobile asks each time it opens one). Chat photos are removed with their message (unless another message uses the same file) and unsent ones are swept too. A video's preview frame (migration 20240105, `attachment_thumb`, a `data:image/jpeg` URI returned as `attachment.thumbnail`) is extracted with ffmpeg (`FFMPEG_PATH`) at upload and moved into the message on send; without ffmpeg there is simply no preview. Files uploaded but never sent are deleted after `CHAT_ORPHAN_UPLOAD_HOURS` (default 24) by `startChatUploadSweeper()` (start-up + every 6 h, started from `server.ts`). Web: paperclip menu in `chat-thread`; mobile: attach sheet in `chat_thread_screen.dart` (`ChatVideoScreen`, `_FileAttachment`). Still single-process (presence and limits are in memory: a Redis adapter is needed before running several API instances). Clients: web `/user/messages[/:id]` + `/user/members/:id`
  (`GET /api/users/members/:id` public card), mobile `/messages[/:id]` + `/members/:userId`; the mobile chat (`features/chat`, screen in `chat_thread_screen.dart`) matches the web: photos (`/upload` folder `chat`), edit/delete own messages (long-press), older pages on scroll, day labels, online/last-seen via `chat:presence`, live `chat:updated`, inbox search and a New message screen (`/users/members` search + suggestions); both open chats via the
  shared inbox, and the Student Connect Chat tab reuses the same component (`shared/components/chat-panel`, `ChatInboxList`). Student Connect's old `/chat/threads` endpoints are gone; its `student_chat_*` tables are no longer written
  (history was copied into the chat tables by migration 20240088 with ids preserved) and can be dropped later.
  **Forward (migration 20240113, `forwarded_from_id`):** `POST /chat/messages/:id/forward` `{ conversationIds: uuid[] (1-5), clientId? }` fans one message out to several conversations; each target is independently validated through the same `sendMessage` rules (block/`chatAllowed`/request-state/reel-shareable) via shared helpers (`assertActiveAndUnblocked`, `resolveRequestState`, `insertAndEmit`) and reported per-target (`{ conversationId, status: 'sent'|'error', message?, error? }`) — one failing target never aborts the others. A text or shared-reel message is simply re-sent; a photo is reused by URL (no new `upload_ownership` row — `path` is a one-owner primary key); a video/document is byte-copied server-side to a brand-new `chat-private/` file the forwarder owns (`copyChatFile` in `chat-storage.service.ts`), since those are one-file-per-message. Every mapped message carries `forwardedFrom: { id } | null` (no sender/conversation attribution) for the "Forwarded" label. Fan-out rate limiting is in-process (`consumeForwardBudget`, mirrors the 60/min send limiter but weighted by target count, since `express-rate-limit` only counts the one HTTP request). Audit `CHAT_MESSAGE_FORWARDED` records ids only. Web: message menu (now shown on every message, not just your own) in `chat-thread`, picker in `shared/components/forward-picker`; mobile: "Forward" in the long-press sheet, picker in `forward_picker_screen.dart`.
  **Hide online/last seen (migration 20240114, `users.show_presence`, default true):** set via `PUT /api/users/chat-settings` alongside `chatAllowed` (`{ chatAllowed?, showPresence? }`, at least one required). Reciprocal, WhatsApp-style: a viewer sees a target's online/last-seen only if **both** sides have `show_presence` true (`summariseMany`'s `presenceAllowed` and `broadcastPresence` in `chat.service.ts`); hiding your own status also hides everyone else's from you. Internal push-routing (`isUserOnline`) always sees the true connection state regardless of this setting — a hidden-but-online user still doesn't get a push. Toggle in Settings > Chat next to `chatAllowed`, web and mobile. **Chat settings inside Messages:** a gear on the Messages page opens the same settings (allow chats, show online/last seen, message notifications = muting `CHAT_MESSAGE` in notification preferences, message requests, blocked members) — web `shared/components/chat-settings` shown in the Messages centre pane via `?settings=1`, mobile `features/chat/presentation/chat_settings_screen.dart` (its Message requests row switches the inbox filter through `inboxRequestsJumpProvider`).
  **Member search ordering** (`searchMembers`, `users.service.ts`): exact display-name/username match, then prefix match, then word-start match, then contains, then alphabetical by display name — applies to the chat New-message search on both clients with no client-side re-sorting.
- **Community group chat (`modules/community-chat`):** one chat room per community, mounted at `/api/community-chat`; 1:1 `chat_conversations` can't be reused (user-pair CHECK, single-row read state), so it has its own tables (migration 20240106): `community_chat_messages` (uuid ids, `reply_to_id`, `mentions uuid[]`, same attachment/`shared_reel_id`/`client_message_id` columns as 1:1, `deleted_by_id` for moderator removals) and `community_chat_members` (per-member `last_read_at` cursor, `muted`, `chat_banned_at`), plus `communities.chat_enabled`. Migration 20240107 adds enum values `report_target_type COMMUNITY_CHAT_MESSAGE` and `notification_type COMMUNITY_CHAT_MENTION` (`transaction: false`). **Access rule (`assertCanChat`, re-checked on every REST call and socket event):** community APPROVED + active + **not `is_readonly`** (the official Tamilya community never has a chat) + `chat_enabled`, and the user is an admin or has a `community_members` row and is not chat-banned. Moderators = the community owner (`created_by_id`) + `isAdminRole`; they can delete any message, chat-ban a member (`POST|DELETE .../members/:userId/chat-ban`, the member stays in the community) and switch the chat off (`PUT .../settings`). Realtime reuses the `/chat` namespace and its JWT handshake + per-connection limiter (`community-chat.gateway.ts`, registered from `chat.gateway.ts`): room `cchat:<communityId>` (max 10 per socket), events in `cchat:join|leave|send|read|typing`, out `cchat:message|updated|read|typing|closed|banned`; eviction on leave (`communities.service.ts`) and on ban. Read state is a cursor, not per-message: unread = others' messages after `COALESCE(last_read_at, joined_at)`, `seenCount` is derived in SQL, `cchat:read` carries `previousReadAt` so clients bump `seenCount` locally. Replies (`replyToId`, snippet in `replyTo`), @mentions (`mentionIds` must be current members; the mentioned get a `COMMUNITY_CHAT_MENTION` notification + push that bypass the room mute), idempotent sends (`clientId`), edit/delete, reports (`COMMUNITY_CHAT_MESSAGE`, reporter must be a member and not the sender) and push (`type: COMMUNITY_CHAT`; only offline, un-muted, non-banned members with a device token, capped at 2000 recipients) mirror 1:1. Attachments use the same private storage/upload (`POST /api/chat/uploads`) and the same signed stream route `GET /api/chat/attachments/:messageId` (ids are uuids, so it falls back to `community_chat_messages`); the orphan sweepers check both tables; `GET /api/community-chat/messages/:id/attachment` renews a link. Blocked user pairs are hidden in lists (`user_blocks` only). Single-process like 1:1 chat (rooms/presence in memory: Redis adapter needed for several API instances). Web: `core/services/community-chat.service.ts` + `shared/components/community-chat` as the `chat` tab of `pages/shared/community-detail` (`?tab=chat` deep link, unread badge, owner can turn a switched-off chat back on). Mobile: `features/community_chat` (`CommunityChatSocket` binds onto `ChatSocket` via `bind()`; `CommunityChatScreen` at `/community/:id/chat` and `/admin/community/:id/chat`, opened from the forum icon in the community app bar); the widgets shared with 1:1 chat live in `features/chat/presentation/chat_widgets.dart`. Known limits: the unread badge only covers the community being viewed (rooms are joined per community page), no auto-translation, student-block pairs aren't filtered, no reel sharing *into* a group from the share sheet (received reel cards do render).
- **Public profile page:** web `/profile/:userId` (`pages/user/public-profile`, inside `UserLayoutComponent`, `userGuard` + `noAdminGuard`; `/user/members/:id` redirects to it). Tabs Overview/About/Posts/Activity/Communities/Media, URL-synced via `?tab=`. Any name/avatar becomes a link with the `[appProfileLink]="userId"` directive (`shared/directives/profile-link.directive.ts`; inert for admins). Backend: `GET /api/users/members/:id` is an explicit allow-list (bio, occupation, company, website, LinkedIn, institution/course, interests, trusted flag, stats; **never** email/phone/WhatsApp/pincode/role/last-active/profile-completion), 404 for inactive/admin-blocked users and for a `user_blocks` pair in either direction; `GET /users/members/:id/communities` and `/activity` apply `applyNonAdminVisibilityRestriction` so private communities never leak; posts/media tabs reuse `GET /posts?userId=&hasMedia=true`. The one privacy toggle is `users.chat_allowed` (Settings > Chat, `PUT /api/users/chat-settings`; migration 20240101): when false the member is hidden from `/users/members` search + suggestions, `getOrCreateConversation`/`sendMessage` refuse both ways with 403 `CHAT_DISABLED`, and the card/inbox expose `chatAllowed` so clients hide Message and lock the composer. `users.is_private` (migration 20240109) is the other profile-level toggle — see **Follows** below. There are still no cover images or education-history fields: add a migration + DTO fields before exposing anything beyond the allow-list.
- **Follows (one-directional, Instagram-style; lives in `modules/users`, not a separate module):** `user_follows` (migration 20240108, composite PK `(follower_id, following_id)` shaped like `user_blocks`, `status` `PENDING`/`ACCEPTED`, `CHECK follower_id <> following_id`) plus `users.is_private` (migration 20240109, `PUT /api/users/privacy`). A public target's follow row is inserted `ACCEPTED` immediately; a private target's is `PENDING` until the owner calls `POST /users/follow-requests/:userId/accept` (transactional `WHERE status='PENDING'` guard against a double-accept race) or `.../reject` (which **deletes** the row — rejecting leaves no sticky state, so the requester can try again later, unlike chat's permanent `DECLINED`). Endpoints: `POST`/`DELETE /users/members/:userId/follow` (follow/request, and unfollow/cancel-my-own-request — same row, same direction), `DELETE /users/followers/:userId` (owner removes an existing follower — the opposite direction), `GET /users/members/:userId/followers|following` (paginated + `search`), `GET /users/follow-requests` (my own incoming `PENDING` rows). The follow insert is idempotent (`onConflict(['follower_id','following_id']).ignore()`): a notification/push only fires on a genuinely new row, never on a repeat/raced click. `getMember()`'s existing allow-list response carries the follow fields (`isFollowing`, `followsYou`, `followStatus`, `isPrivate`, `stats.followers/following` — all live `COUNT(*)`, not denormalized). Admin/super-admin accounts are entirely outside the follow graph (same rule as `blockMember`). Blocking someone (`blockMember`) deletes any `user_follows` row between the pair in both directions. Switching `is_private` true→false auto-accepts every pending incoming request in one transaction so nobody is left stuck pending. A private account's followers/following lists are visible only to its owner, an accepted follower, or an admin — everyone else gets 403. New notification types `FOLLOW_REQUEST`/`FOLLOW_ACCEPTED`/`NEW_FOLLOWER` (migration 20240110) push via `sendPushToUser` only when the recipient has no live `/chat` socket (`isUserOnline`), mirroring `chat.service.ts`'s `pushIncoming`. `followLimiter` (60/hour per user) guards the follow endpoint only. Web: Follow/Following/Requested/Follow-Back button + Followers/Following stats on `/profile/:userId` (`pages/user/public-profile`); dedicated routes `/profile/:userId/followers|following|requests` (`pages/user/follow-list`, `FollowListComponent`) — Requests is self-only. The private-account toggle lives in Settings next to the chat-allowed one (`pages/user/profile`). Mobile: `features/follows` (`FollowRepository`, same interface+impl+provider shape as `admin_tools_repository.dart`) wired into `features/members/presentation/member_profile_screen.dart` (stats row + Follow button) and nested routes `/members/:userId/followers|following|requests` (`app_router.dart`). **On reel videos**: every `reel.user` carries `role`-derived `isAdmin`/`isPrivate`/`isFollowing`/`followStatus` too (batched per-author in `reels.service.ts::hydrate`, one `user_follows` query per feed page keyed by the page's distinct author ids — not N+1). An Instagram-style Follow pill sits next to the creator's name on the video overlay, hidden for `isOwner`/`isAdmin` authors and once `followStatus==='ACCEPTED'`; toggling it patches every visible reel by that author in the same list (web: `patchByAuthor` in `reels-feed.component.ts`; mobile: `replaceByAuthor`/`toggleFollow` added to the shared `ReelListController` base in `reels_providers.dart`, wired once in `reel_sheets.dart::reelActionsFor`) — separate mobile list instances (feed vs. explore vs. the single-reel viewer) don't sync with each other until reloaded.
- **Chat feature flag (`CHAT_ENABLED`, default off):** hides one-to-one chat and community group chat everywhere without removing anything. Backend: `chat.router.ts` / `community-chat.router.ts` answer 404 `CHAT_DISABLED` (except public `GET /api/chat/config`), the `/chat` socket namespace refuses connections, chat notification types (`CHAT_MESSAGE`, `COMMUNITY_CHAT_MENTION`, `STUDENT_CHAT_MESSAGE`) are filtered from the list and unread count, and Student Connect's `chatEnabled` is ANDed with it. Clients read `/chat/config` once: web `core/services/feature-flags.service.ts` (loaded by an app initializer; fails closed) + `chatEnabledGuard` on the Messages routes, flag checks on the nav item/header button, profile and search Message buttons, community Chat tab, settings chat cards, share-to-chat and `ChatService` (no socket/polling); mobile `chatEnabledProvider` (`chat_repository.dart`) gating `MessagesButton`, the More menu item, `chatOff` route redirects, the socket, unread badge, member Message button, community chat icon, chat settings and the reel share-to-message section. The tests set `CHAT_ENABLED=true` in `tests/setup-env*.ts`. To bring chat back: set `CHAT_ENABLED=true` and restart the backend; no client release is needed.
- **Chat push (FCM):** `services/push.service.ts` (`firebase-admin`, no-op unless `FCM_SERVICE_ACCOUNT_JSON` is set) sends to
  `device_tokens` when the recipient has no live `/chat` socket. The mobile app only starts Firebase when built with
  `--dart-define=PUSH_ENABLED=true` AND `google-services.json` + the google-services Gradle plugin (Android) /
  `GoogleService-Info.plist` + Push capability (iOS) are added; starting it on iOS without the plist aborts the app.
- **Reels (`modules/reels`, flag `REELS_ENABLED`, default off):** short vertical videos (<= 90 s, source upload capped by
  `REEL_MAX_UPLOAD_BYTES`, default 400 MB — a ceiling on the raw file before ffmpeg compresses it, not on the output).
  There is no draft resting state for a new upload: `POST /api/reels/uploads` (multipart) takes the trim/mute/cover/music
  choices **and** the publish details (caption, hashtags, categoryId, location, visibility, `rightsConfirmed`) all at
  once, queues a `reel_processing_jobs` row polled by an in-process worker (`reels.processing.ts`, started from
  `server.ts`, needs **ffmpeg + ffprobe on the server**; without them uploads 503), and auto-publishes the moment ffmpeg
  finishes (`publish_when_ready` is always set at creation now): public reels wait for admin approval (PENDING ->
  APPROVED), private ones go live for the owner only. The `DRAFT` status still exists for a `FAILED` reel's retry and for
  any pre-existing draft rows (My Reels -> "Finish" still uses the old `PATCH /api/reels/:id` + `POST /:id/publish` two-step
  for those). Files are stored by name; **only APPROVED+PUBLIC reels sit under `/uploads/reels/`** -
  every other state lives in `private-uploads/reels/` and is streamed by `GET /api/reels/:id/media|cover?token=` with a short-lived
  signed token (`reel-storage.service.ts`). `syncMediaLocation()` moves the files whenever status/visibility changes - call it after
  any change to those. **Aspect ratio is never forced to 9:16:** ffmpeg (`reels.processing.ts`) only ever downscales to fit within
  `REEL_OUTPUT_MAX_LONG_EDGE`/`REEL_OUTPUT_MAX_SHORT_EDGE` (bound by the source's own long/short edge, not by width/height
  positionally, so landscape and portrait get the same pixel budget) - never crop or pad. `reels.width/height/aspect_ratio` (plus
  `source_width/source_height` from the pre-transcode probe) are stored and returned on every reel; both clients pick `cover` (fills
  the frame, crops) vs. `contain` + a blurred cover backdrop (shows the whole frame) from that ratio - see
  `frontend/src/app/shared/utils/reel-fit.ts` and `mobile-app/lib/features/reels/domain/reel_fit.dart` (kept in sync, same
  0.62 threshold). The original upload is kept (not deleted) after a successful transcode, so a reel can be re-processed later;
  `sweepExpiredFiles()` removes it after `REEL_SOURCE_RETENTION_DAYS`. Existing rows from before these columns existed can be
  backfilled with `npm run backfill:reel-dimensions`. Cursor pagination (not offset) for feeds/comments; denormalised counters on `reels`; soft delete (`deleted_at`).
  **Category is required for PUBLIC reels** (not for PRIVATE): enforced by a `superRefine` on `UploadReelDto`/`UpdateReelDto`
  and again in `update()`/`publish()` (covers a PATCH that doesn't touch `categoryId` while flipping visibility, and the
  old two-step DRAFT finish flow) — `REEL_CATEGORY_REQUIRED`. Both clients mark Category required and show an inline error
  once Public is selected with none chosen; pre-existing public reels without a category are left alone.
  Reports reuse `/api/reports` (`REEL`, `REEL_COMMENT`, reason `COPYRIGHT`); admin actions are audit-logged. **Report drawer:**
  a reel's "N open reports" badge (admin list + admin preview) opens a drawer (web `reel-reports-panel`) / bottom sheet
  (mobile `reel_reports_sheet.dart`) listing that reel's reports (`GET /reports?targetType=REEL&targetId=`, a new `targetId`
  filter) with per-report Mark reviewed/Dismiss and reel-level Hide/Remove; deep link `/admin/reels?reel=<id>` (new `id`
  filter on `AdminListReelsQueryDto`) opens it directly, and the Reported Content page's Reel button goes there instead of
  the generic reported-reels list. Hide and an admin's Remove require a reason (min 3 chars, `RequiredModerationReasonDto` /
  `reels.service.ts::remove` — a member's own delete still doesn't); hiding or removing a reel auto-resolves its pending
  reports as REVIEWED (`reportsService.resolvePendingReportsForTarget`) with an audit row, so a report never sits open
  against a reel already dealt with. **Sharing in Messages:** `chat:send` / `POST /chat/.../messages` take an optional `reelId` (published public reels only; counts as a share); `chat_messages.shared_reel_id` stores just the id and every read rebuilds the card via `sharedReelCards()`, so a reel hidden or deleted later shows as unavailable. Web: "Send in a message" in the reel share popup (`shared/components/send-in-chat`); mobile: `reel_share_sheet.dart` (recent chats only). Web: `/user/reels[/create|/explore|/:id]`,
  profile "Reels" tab, `/admin/reels`; the user layout has an `immersive` mode (`LayoutService.immersive`) for full-bleed pages.
  **Music:** admin-curated licensed library only (`reel_tracks`, `reels.tracks.ts`, files in public `/uploads/reel-tracks/`; members cannot upload audio -
  copyright). The upload carries `trackId`, `trackStartMs`, `originalVolume`, `musicVolume`; the worker mixes it in with ffmpeg
  (`amix ... normalize=0`, needs ffmpeg >= 4.4; track looped if shorter than the clip) so the published MP4 already contains the music. Title/artist
  are copied onto the reel (`track_title/artist`); soft-deleting a track never changes published reels. Editing a reel's music later means re-uploading.
  **Licence fields** (migration `20240112_reel_track_licence`): every track needs a `source` (free text) and a `licence_type`
  (`ORIGINAL`/`ROYALTY_FREE`/`CC_BY`/`PURCHASED`), enforced on create by `CreateReelTrackDto`/`UpdateReelTrackDto`; `credit` is
  required when `licence_type === 'CC_BY'`; `artist` rejects placeholders (unknown/n-a/none/-/tbd/test/artist/various,
  case-insensitive — `REEL_TRACK_ARTIST_PLACEHOLDERS`). On an edit the *final* row must end up with both fields set (checked
  against the existing row, not just the payload). Pre-existing tracks missing either field (or with a placeholder artist)
  show `needsLicenceInfo: true` from `reels.tracks.ts::format` — a "Needs licence info" badge + filter chip on both admin UIs —
  but are never deactivated; editing a track to add the missing fields clears the flag. `addedBy`/`createdAt` are also admin-only
  fields on the track (joined from `created_by`).
  Tests: `npm run test:reels` (real ffmpeg; set `FFMPEG_PATH`/`FFPROBE_PATH` if not on PATH). Flutter app (`mobile-app/lib/features/reels`, `video_player`):
  Reels bottom tab (immersive: the shell hides its app bar), For you/Trending/Latest, like/save/comment/share/report, explore + search,
  Profile > My reels / Saved, `/reels/:id` from notifications; creating at `/reels/create` (record/pick -> trim/music/cover -> multipart upload with
  progress, streamed from disk on phones -> poll -> details -> save draft/publish) and `/reels/:id/edit` (drafts, failed = retry, rejected, owner menu).
  The phone only sends edit decisions; ffmpeg still does the cut/mix. On Flutter web the `<video>` platform view swallows pointer events -
  `pointer_interceptor` wraps the player's gesture layer. Mobile admin moderation exists (see **Mobile admin parity** below:
  review queue, music library, categories, report drawer). Not built yet: crop/rotate/text/filters, HLS/CDN.
- **Emoji picker:** one dataset for web and mobile, `emoji.json` (Emoji <= 14, 8 groups, English names/keywords, 5 skin tones), generated by `tools/build-emoji-data.mjs` (`cd tools && npm i && node build-emoji-data.mjs`; writes `frontend/public/assets/emoji/` and `mobile-app/assets/emoji/`; never edit by hand). Web: `shared/components/emoji-picker` + `EmojiDataService` (lazy-loaded, recents/skin in localStorage) used in chat, reel comments and the community post box; mobile: `chat/presentation/emoji_panel.dart` (recents/skin in secure storage; `showEmojiSheet` for comments/posts). Search ranking is duplicated in `emoji-search.ts` and `emoji_panel.dart`: keep them in sync. Server-side previews cut text with `truncateText` (`backend/src/common/text.ts`), never `.slice()`, so emojis are not split.
- **Writing (`modules/writing`):** `POST /api/writing/grammar` (`{ text (1-1000) }` -> `{ corrected, changed }`) corrects grammar/spelling only (same
  language and meaning) via `services/openai.service.ts::generateText`, same pattern as `modules/translation`. Needs `authenticate` + its own limiter
  (`writingLimiter`, 30/10min per user); 503 `WRITING_UNAVAILABLE` without `OPENAI_API_KEY` (checked in the controller before calling the service, same as
  translation), 502 `WRITING_FAILED` if the AI call itself fails. "Fix grammar" button (web `core/services/writing.service.ts`; mobile
  `core/writing/writing.dart`) in reel comments (web+mobile) and the community post box (web only) — replaces the draft with an Undo link, or says
  "No changes needed" if unchanged; spellcheck is also turned on for both those text inputs.
- **Angular production build + CSP:** `ng build` inlines critical CSS and loads the main stylesheet via an inline `onload` handler; helmet's default CSP
  (`script-src-attr 'none'`) blocks it when the Express app serves the build, leaving the stylesheet at `media="print"` (icons/styles missing). Pre-existing; check
  how production serves it (nginx headers) before assuming a Reels bug.
- **Roles:** `SUPER_ADMIN` is an admin everywhere. Never compare a role to `'ADMIN'`: use `isAdminRole()` (backend `common/roles.ts`, web
  `shared/utils/roles.ts`, mobile `core/utils/roles.dart`). Only a Super Admin may create admins and block/delete/reset admins; Super Admins
  can't be blocked, deleted or reset by anyone (mobile `canManageAccount()` mirrors this). Unblock follows the same tier rules as block and
  also restores a deactivated account (`is_active`); sign-in (password and Google) refuses `is_active=false`. There is no Employee role: staff
  = Admin; the read-only matrix is `permissions-modal.component.ts` / mobile `admin_permissions_screen.dart` (keep both in sync with the server).
- **Super Admin only:** the full audit log (`/api/audit-logs`, incl. `/export`) and user data export (`GET /api/users/export`, server-built
  CSV via `common/csv.ts`). Admins get `GET /api/users/audit-logs` only with `?userId=` (one member's history). Both exports write audit rows
  (`AUDIT_EXPORTED`, `USER_DATA_EXPORTED`). Audit list filters live in `services/audit.service.ts::applyAuditFilters` (shared by rows and count,
  columns qualified `al.*`): `actorId`, `q` search, `scope=admin` (staff actors, no USER_LOGIN/LOGOUT), dates as ISO instants or YYYY-MM-DD;
  `createdAt` is ISO UTC. Socket handlers run inside a request context built from the handshake (`chat.gateway.ts`), so chat audit rows get IP/device.
- **Case-insensitive identity:** usernames and emails are matched on `LOWER(...)` (no unique index: migration 20240111 was removed because production has case-variant duplicates, so a duplicated name matches both accounts at login until they are renamed; new sign-ups are still checked case-insensitively). Always look users up through `common/user-lookup.ts` (`whereUserName`,
  `whereEmail`, `whereIdentifier`), never `where({ user_name })`. Username rule `usernameSchema()` (3–20, letters incl. Tamil, digits, `_`);
  password rule `strongPassword()` (`common/password.ts`) for register, self reset and admin reset. Admin-created accounts: ADMIN needs an email,
  anyone needs email or phone. Trusted is a member-only badge with no extra rights (staff targets refused).
- **User status is disjoint:** Active (`is_active && !is_blocked`), Blocked (`is_blocked && is_active`), Deactivated (`!is_active`); stats,
  filters and the dashboard use these. Retention cohort = `role='USER' AND is_active`. "Upcoming"/"past" events use `events/event-time.ts`.
- **Mobile admin parity:** the Flutter admin More menu has Reels (`/admin/reels`: review queue with approve/reject/hide/feature/remove,
  music library incl. upload via `file_picker`, categories), Reports (`/admin/reports`) and Send notification (Users tab, `/users/broadcast`).
  Admins can't open member routes (`/reels/:id`), so admin reel previews have their own player screen.
- **One refresh token per user:** `users.refresh_token` is a single column, so a login on mobile
  invalidates the web session's refresh token and vice versa.

- **Private uploads:** student verification documents (ID card / enrolment letter) are stored in
  `backend/private-uploads/student-verification/<userId>/` (the private R2 bucket with `STORAGE_DRIVER=r2`; the
  `private-uploads/...` paths in the notes above are likewise object keys then), **outside** the public `/uploads` static
  root, and are only streamed by `GET /api/student-connect/verification-document/:userId` to the owner
  or an ADMIN. Never move them under `uploads/` or link them directly.

## 10. Glossary / Domain Terms
- **Community:** a group users join; the primary container for posts/events/members.
- **Tamilya community / read-only community:** the single official worldwide community, created once by
  `scripts/create-tamilya-community.ts`. Flags: `is_default` + `is_global` (so `autoJoinDefaultCommunities`
  in `auth.service.ts` enrols every new user) and `is_readonly` (migration 20240085). In an `is_readonly`
  community only ADMIN can post/like/comment (`assertCommunityMember` in `posts.service.ts`) and nobody
  can leave (`leave()` in `communities.service.ts`); no category/country.
  **It is identified by those three flags, never by its name** (admins may rename it): the manual script
  `ensureTamilyaCommunity()` (not run by deploy) finds it by `is_readonly`+`is_default`+`is_global` (oldest first), falls back to the
  name only if the flags were removed, and creates one only if neither exists. It warns, but never deletes, if
  several flagged communities exist. The app refuses to delete a read-only community (403), so an accidental
  duplicate must be removed with SQL. Matching by name once created a duplicate after a rename.
- **Post approval workflow:** user posts can require admin approval before becoming visible
  (pending → approved/rejected), surfaced in the admin console's post-approval page.
- **Master data:** reference lookups seeded into the DB (countries, interests) exposed via
  `/api/master-data`.
- **Student Connect:** study-abroad guidance journey (Country → Region → City → University →
  Course → Mentor). The Universities & Courses catalogue is admin-managed (`master-data`:
  `master_universities`, `master_courses`, and the `master_university_courses` link carrying study
  level) and independent of registrations. A student is **not** a mentor by default:
  `student_profiles.mentor_status` (`none|pending|verified|rejected|inactive`) moves to `verified`
  only via admin approval (Approval page ▸ Students ▸ Mentor applications); only `verified` ever
  shows the Verified Mentor badge. Guidance areas are constants in
  `student-connect.constants.ts` (+ i18n labels). Discover ranks by `matchLevel`
  (course > university > city > country) instead of hiding broader matches.
- **OTP:** one-time-password verification (email and/or WhatsApp via Twilio) used in auth flows.
- **ADMIN:** elevated role enforced by the `authorize` middleware / `admin.guard`.
