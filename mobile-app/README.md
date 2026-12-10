# Tamilya — mobile app (Flutter)

Android + iOS client for the Tamilya community platform. It talks to the
**same Express API and database** as the Angular web app (`../backend`,
`../frontend`) — no separate backend, no duplicated business logic.

**Phase 1 (done):** project setup, environment config, Splash, Greeting,
Login, Register (with phone OTP), Forgot/Reset password (with OTP).

**Phases 2–7 (done):** role-aware landing (**ADMIN → Admin Dashboard**, everyone
else → **Home**) inside bottom-navigation shells, then Community (browse, join,
post with photos, my posts), Notifications, admin Approval, Jobs / Business /
Events, Profile, admin tools (Users, Communities, listings, Analytics, Audit
log) and Student Connect. See §8a.

**Phases 8–11 (done):** feature parity with the web — Approval for all seven
queues (posts, communities, businesses, jobs, events, students, mentors);
create / edit / delete your own communities, posts (photos or video), jobs,
businesses and events; Student Connect registration, mentor application and
settings, in-app chat (when the server's chat model is on) and the admin
Students tools; English / தமிழ் switch; app icon.

**Web parity pass (Dec 2026):** the register form asks "How did you hear about
Tamilya?" (`heard_about`, shown to admins in user detail + filter); the member
profile (`/members/:id`) has the web's tabs — Photos, Reels, Posts, Activity,
Communities, About — plus Businesses / Jobs / Events / Saved on your own
profile; Edit profile covers category, interests, student/professional status,
state/city and postal code; "Fix grammar" in the post composer; student
verification documents accept a PDF or a photo (10 MB); `/admin/audit-log` is
Super Admin only. Still web-only: viewing a PDF verification document in the
admin app (images open in-app), QR codes in share dialogs and the public
landing / discover pages.

| | |
|---|---|
| App name / bundle ID | **Tamilya** / `tech.infort.tamilya` (Android `applicationId` and iOS bundle identifier) |
| Flutter / Dart | 3.47.5 stable / 3.13 |
| Min platforms | Android 7.0 (API **24**), iOS **15.0** |
| State / routing / HTTP | `flutter_riverpod` 3, `go_router`, `dio` |
| Token storage | `flutter_secure_storage` (Keychain / Android Keystore) — never SharedPreferences |
| Models | `freezed` + `json_serializable` (code-generated) |
| Other | `flutter_svg` (logo), `intl` (dates/numbers), `fl_chart` (admin growth chart), `image_picker` (photos / video / avatar), `url_launcher` (call / WhatsApp / email / maps / links), `flutter_localizations` (Tamil); dev-only: `mocktail`, `flutter_launcher_icons` |

---

## 1. One-time setup

```bash
cd mobile-app
flutter pub get
dart run build_runner build      # generates *.freezed.dart / *.g.dart
cp env/dev.example.json env/dev.json
```

> `build_runner` 2.16+ always overwrites conflicting outputs, so the old
> `--delete-conflicting-outputs` flag is no longer needed (it's ignored with
> a warning). Re-run the command after changing any `@freezed` model; use
> `dart run build_runner watch` while editing models.

## 2. Environment files (`env/`)

Nothing environment-specific is hard-coded — URLs come from
`--dart-define-from-file`:

| File | Committed? | Purpose |
|---|---|---|
| `env/dev.example.json` | yes | Template for local development |
| `env/dev.json` | **no** (git-ignored — holds your LAN IP) | Your laptop's backend |
| `env/prod.json` | yes (public URL only) | Published backend |

```json
{ "ENV": "dev", "API_BASE_URL": "http://10.0.2.2:3000/api" }
```

`API_BASE_URL` must include the `/api` prefix. If you forget
`--dart-define-from-file`, the app shows an "App configuration missing"
screen instead of crashing.

**Before the first release build, replace the placeholder in
`env/prod.json`** with your published domain, e.g.
`"https://tamilya.example.com/api"`. In production the backend serves the
web app and the API on the same origin, so this is the same domain users
visit in the browser, plus `/api`.

### Which `API_BASE_URL` for development?

The backend listens on `PORT` from `backend/.env` (default **3000**) on all
network interfaces (`httpServer.listen(PORT)` with no host — nothing to change).

| Running on | `API_BASE_URL` | Notes |
|---|---|---|
| Android emulator | `http://10.0.2.2:3000/api` | `10.0.2.2` is the emulator's alias for your laptop. `localhost` would be the emulator itself. |
| iOS simulator (Mac) | `http://localhost:3000/api` | The simulator shares the Mac's network. |
| Physical phone | `http://<laptop-LAN-IP>:3000/api` | Phone and laptop on the **same Wi-Fi**. Find the IP with `ipconfig` (Windows → "IPv4 Address") or `ipconfig getifaddr en0` (macOS). |

**Physical phone on Windows — allow the port through the firewall** (run once
in an *Administrator* PowerShell; it only applies to Private networks):

```powershell
New-NetFirewallRule -DisplayName "Tamilya backend (dev)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private
```

Then open `http://<laptop-LAN-IP>:3000/health` in the phone's browser — you
should see `{"status":"ok",...}`. If not, the app can't reach it either
(check same Wi-Fi, firewall, and that the Wi-Fi is marked *Private* in Windows).

If the app can't reach the server in a dev build, the error message shows
the exact URL it tried.

### Plain HTTP is allowed in DEBUG builds only

- **Android:** `android/app/src/debug/AndroidManifest.xml` +
  `src/debug/res/xml/network_security_config.xml` permit cleartext. Those
  files are merged into debug builds only; release/profile builds keep
  Android's default of **HTTPS only**.
- **iOS:** the Xcode build phase *Debug Network Exceptions*
  (`ios/scripts/debug_network_exceptions.sh`) adds ATS exceptions
  (`NSAllowsLocalNetworking`, `NSAllowsArbitraryLoads`) and a local-network
  usage description to the **built** `Info.plist` when
  `CONFIGURATION == Debug`. The source `Info.plist` has no exceptions, so
  release builds stay **HTTPS only**.

## 3. Develop (hot reload, local backend)

```bash
# Terminal 1 — backend (see ../backend/.env; PostgreSQL must be running)
cd backend
npm run dev

# Terminal 2 — start an emulator/simulator or plug in a phone, then:
cd mobile-app
flutter devices                                    # pick one if several
flutter run --dart-define-from-file=env/dev.json   # r = hot reload, R = restart
```

**VS Code:** use the Run and Debug configurations **"Mobile (dev)"** and
**"Mobile (prod)"**. They're defined in both `../.vscode/launch.json` (repo
root opened) and `mobile-app/.vscode/launch.json` (this folder opened).

**OTP in development:** registration and password reset text a 6-digit code
via Twilio. When the backend runs with `NODE_ENV=development` **or** has no
Twilio credentials, it returns the code as `devOtp`, and the app shows it in
a "Development code" banner — no real SMS needed.

**Rate limits:** the backend allows 10 requests/min per IP to `/api/auth/*`
and to the OTP endpoints. Rapid manual testing can hit `429 Too many
requests` — wait a minute.

## 4. Release builds (published backend)

```bash
# Android APK (sideload / testers). Add --split-per-abi for ~3× smaller APKs.
flutter build apk --release --dart-define-from-file=env/prod.json

# Android App Bundle (Google Play)
flutter build appbundle --release --dart-define-from-file=env/prod.json

# iOS (macOS + Xcode only)
flutter build ipa --release --dart-define-from-file=env/prod.json
```

Outputs: `build/app/outputs/flutter-apk/`, `build/app/outputs/bundle/release/`,
`build/ios/ipa/`.

### Android release signing (required)

Release builds are signed **only** with your upload keystore. With no
`android/key.properties`, `flutter build apk|appbundle --release` **fails on
purpose**. It never falls back to the debug key, which Play Console rejects and
Play Protect flags as harmful or unknown.

1. Create an upload keystore **once**, outside the repo. Back up the file and
   its passwords: if you lose them you need a Play support upload-key reset.
   `keytool -genkey -v -keystore C:/Users/<you>/keys/tamilya-upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
2. Copy `android/key.properties.example` → `android/key.properties`
   (git-ignored) and fill in the passwords and the absolute `storeFile` path.
3. Release builds then use R8 shrinking (`proguard-rules.pro`), have backups
   off (`data_extraction_rules.xml`), and allow **HTTPS only**.

### Why sideloaded APKs show "harmful app" / "unsafe app" warnings

Play Protect warns about apps that are **debug-signed**, or signed by a key it
has never seen, and installed outside Play. The fix is distribution, not code:

- **Publish through Google Play** (start with *Internal testing*: testers get
  it from Play within minutes, with no warning). Enrol in **Play App
  Signing**: Google re-signs installs with the app signing key, and your
  keystore stays the *upload* key.
- For APKs shared directly, Play Protect may still prompt for an unknown
  developer. Register the package name and signing key under **Android
  developer verification** in Play Console so sideloaded installs are trusted too.
- Google sign-in: add the SHA-1 of **both** the upload key and the Play App
  Signing key (Play Console ▸ *Test and release ▸ App integrity*) to the
  Android OAuth client.

### Store submission checklist

Already in the app: account deletion in the app (Profile ▸ Delete account),
public pages at `/privacy`, `/terms` and `/account-deletion` (web app),
terms accepted at sign-up, report post + block user (UGC policy), targetSdk =
Flutter's current (36), minimal permissions (INTERNET only, plus the
biometric permissions `flutter_secure_storage` declares), iOS
`PrivacyInfo.xcprivacy`, `ITSAppUsesNonExemptEncryption=false`, and Google
sign-in turned off on iOS (guideline 4.8).

In the consoles:

- **Play:** Data safety form (name, email, phone, coarse location,
  photos/videos, user content, user ID; encrypted in transit; deletion
  available), privacy policy URL `https://<domain>/privacy`, account-deletion
  URL `https://<domain>/account-deletion`, content rating questionnaire (UGC,
  user interaction), target audience 13+ (not designed for children), and a
  demo reviewer account in *App access* (OTP login needs one).
- **App Store:** App Privacy answers matching `PrivacyInfo.xcprivacy`, a demo
  account in review notes, and the support/privacy URLs.
- Bump `version:` in `pubspec.yaml` (the `+N` build number) on **every** upload.

## 5. iOS on Windows

You develop on Windows, so you can build and run **Android** locally, but
**iOS simulators and iOS builds need macOS + Xcode** (Apple's restriction).
The iOS project is fully configured so it builds as-is on a Mac or a CI
service such as **Codemagic** or GitHub Actions (`macos-latest`):

- Bundle ID `tech.infort.tamilya`, display name **Tamilya**, deployment target iOS 15.0
- Plugins via Swift Package Manager (Flutter's default; CocoaPods is used
  automatically only if a plugin needs it)
- Debug-only ATS / local-network exceptions (see §2)
- Keychain items use `first_unlock_this_device`

On the Mac (or in CI) you still need to: open `ios/Runner.xcworkspace` →
*Runner* target → *Signing & Capabilities* → choose your **Apple Developer
Team**, then run the `flutter build ipa` command above. On Codemagic, set the
build arguments to `--dart-define-from-file=env/prod.json` and configure
automatic code signing with an App Store Connect API key.

## 6. Quality checks

```bash
flutter analyze          # must report "No issues found!"
flutter test             # unit + widget tests
```

Tests cover the validators (mirroring the backend's Zod rules), `ApiException`
parsing of all backend error shapes, the router's auth guard, the auth
repository end-to-end through the real Dio pipeline (Dio's HTTP transport is
mocked with `mocktail`; includes token refresh, concurrent-401 single refresh,
session expiry and offline-refresh behaviour), and widget flows on a small
phone with large text in dark mode. Phase 2 adds repository tests for the
feed / home / admin endpoints (query parameters and response parsing), the
feed controller's optimistic like/save with rollback, role-based redirects,
and `shell_flow_test.dart` (both dashboards, tabs, More sheet, logout, small
dark screen). Shared helpers live in `test/helpers/` (`api_harness.dart` = real
Dio over a scripted fake backend, `fakes.dart`, `fixtures.dart`).

## 7. Project structure

```
mobile-app/
  env/                     dev.example.json, dev.json (ignored), prod.json
  assets/
    fonts/                 Poppins + Inter (static TTFs, SIL OFL 1.1 — see OFL-*.txt)
    images/logo.svg        mobile copy of frontend/public/logo.svg (flutter_svg-safe)
  lib/
    main.dart              config check → ProviderScope → TamilyaApp
    app.dart               MaterialApp.router, light/dark themes
    core/
      config/              AppConfig (reads --dart-define values)
      constants/           app-wide constants (OTP timings mirror backend .env)
      network/             Dio client, AuthInterceptor (bearer + refresh), ApiException, endpoints
      storage/             TokenStorage (flutter_secure_storage wrapper)
      router/              go_router: role-aware redirect guard + user/admin bottom-nav shells
      theme/               colours/typography copied from the web app
      utils/               validators, phone rules, extensions, date_utils, media_url
      widgets/             logo, form scaffold, buttons, banners, dashboard building blocks,
                           grid_card (GridCard/CoverArt/InfoPill), view_mode (grid/list toggle)
                           (SectionCard, AsyncSection, StatTile, DashboardHero, ComingSoon…)
    features/
      greeting/presentation/   splash_screen, greeting_screen
      auth/
        domain/            entities (AppUser, Country, …), AuthRepository interface
        data/              DTOs (freezed/json), remote data source, repository impl
        presentation/      AuthController (session state), screens, widgets
      shell/presentation/  AppShell (app bar, bell, account menu, NavigationBar), NavConfig, More sheet
      feed/                community stream: posts, like/save, comments (reused by later Community tab)
      home/                user Home: activity stats, stream, jobs, suggested communities, events, businesses
      admin_dashboard/     admin Dashboard: overview, queues, growth chart, activity, audit log
      notifications/       bell count + notifications page (tap → post / community / approval)
      community/           community list (All / Joined / Trending / Mine; card grid or list, Suggested rail), detail (posts / my posts / members / about), new post
      listings/            jobs, businesses, events: list (All / Saved / Mine), detail, save
      profile/             my profile, edit (+ photo), saved posts, notification settings
      reels/               Reels tab (full-screen swipe feed, video_player), viewer, explore/search, My reels / Saved, create (trim / music / cover, upload, publish)
      approval/            admin Approval queues (posts, communities)
      admin_tools/         admin Users, Communities, Analytics, Audit log
      student_connect/     discover students / mentors, requests, connections, saved
  test/
```

## 8. How auth works (same API as the web app)

| Screen | Calls |
|---|---|
| Splash | stored token? → `GET /api/auth/me` → Home, else Greeting |
| Login | `POST /api/auth/login` `{ identifier, password }` (username **or** email) |
| Register | `GET /api/master-data/countries`, `GET /api/auth/check-username/:u` → `POST /api/send-otp` `{ mobile }` → `POST /api/verify-otp` → `POST /api/auth/register` `{ user_name, display_name, phone_no, password, country_id, email? }` |
| Forgot password | `GET /api/auth/lookup-user?q=` → `POST /api/auth/forgot-password/send-otp` → `POST /api/auth/reset-password/verify` |
| Account menu / More → Logout | `POST /api/auth/logout`, then local tokens cleared |

- Tokens come back in the JSON body (`accessToken` 7 d, `refreshToken` 30 d by
  default) and are sent as `Authorization: Bearer …`. No cookies.
- On a `401` the interceptor calls `POST /api/auth/refresh` once (shared by
  concurrent requests) and replays the request. If the server rejects the
  refresh token, the user is returned to Greeting with a "session expired"
  message. If the refresh fails because you're offline, the session is kept.
- Server errors are shown under the matching field (Zod `fields`, or codes
  like `USERNAME_ALREADY_TAKEN`) or as a banner.
- Requests send `Accept-Language: en` (Phase 1 is English-only).

## 8a. After sign-in

`AppRoutes.redirect` sends an ADMIN to `/admin/dashboard` and everyone else to
`/home`, and keeps each role out of the other's paths (`/admin/*` vs the rest),
like the web `adminGuard` / `noAdminGuard`. `/notifications` and `/posts/:id`
are open to both. The router only re-runs redirects when sign-in state or role
changes (not on profile edits).

| Role | Bottom tabs | "More" sheet |
|---|---|---|
| User | **Home**, **Community**, **Reels**, **Business** | Messages (when chat is on), Jobs, Events, My posts, Student Connect, Profile, Logout |
| Admin | **Dashboard**, **Community**, **Approval** (badge = pending total), **Users** | Reels, Reports, Messages, Business, Jobs, Events, Students, Analytics, Audit Log (Super Admin only), Profile, Logout |

| Screen | API (under `/api`) |
|---|---|
| Bell / Notifications | `GET /notifications`, `/notifications/unread-count`, `PUT /notifications/:id/read`, `/read-all` |
| Home | `GET /users/dashboard`, `/posts?joined=true`, `/jobs`, `/communities/suggested`, `/events`, `/business`; like/save/comment on posts |
| Community | `GET /communities[?joined=true&search]`, `/communities/:id`, `/:id/members`, `POST /:id/join`, `/:id/leave`, `GET /posts?communityId`, `/posts/mine`, `POST /posts` (JSON, or multipart `images[]`), `DELETE /posts/:id` |
| Jobs / Business / Events | `GET /{jobs,business,events}[/saved|/mine]`, `/:id`, `POST|DELETE /:id/save`, `POST|DELETE /jobs/:id/interest`, `GET /business/categories` |
| Profile | `GET|PUT /users/profile` (multipart `avatar`), `GET /posts/saved`, `GET|PUT /notifications/preferences` |
| Reels | `GET /reels/config`, `/reels/feed?tab=forYou|trending|latest&cursor`, `/reels/explore`, `/reels/search?q|hashtag|categoryId`, `/reels/:id`, `/reels/me`, `/reels/me/saved`, `POST|DELETE /reels/:id/like|save`, `GET|POST /reels/:id/comments`, `DELETE /reels/comments/:id`, `POST /reels/:id/view|share`, `POST /reports` (`REEL`); creating: `GET /reels/tracks`, `/reels/categories`, `POST /reels/uploads` (multipart `video` + trim/cover/music fields), `PATCH /reels/:id`, `POST /reels/:id/publish|retry`, `DELETE /reels/:id` |
| Student Connect | `GET /student-connect/me`, `/search`, `/profile/:userId`, `POST /saved/:userId`, `GET /saved`, `POST /connections/requests`, `GET /connections/requests`, `POST /connections/requests/:id/accept|decline`, `GET /connections` |
| Admin Dashboard / Analytics | `GET /users/dashboard`, `/users/charts`, `/communities/analytics`, `/users/audit-logs` |
| Admin Approval | `GET /posts/pending`, `/communities/pending`, `PUT /{posts,communities}/:id/{approve,reject,request-more-info}`; other queue counts |
| Admin Users / Community | `GET /users`, `PUT /users/:id/{block,unblock,trust,untrust}`, `GET /communities?approvalStatus` |

- Every list pages in from the API (pull to refresh, loads more near the end);
  each dashboard section loads independently with its own retry.
- Like / save / interest update instantly and roll back if the server refuses
  ("already done" 409/404 answers count as success).
- Non-admin posts are always **pending** until an admin approves them; authors
  see the status (and the admin's reason) under **My posts**.
- Uploaded images come back as `/uploads/...` paths and are loaded from the API
  origin (`API_BASE_URL` without `/api`), like the web `ImageUrlPipe`.
- `GET /users/audit-logs` returns JS `Date.toString()` timestamps rather than
  ISO-8601; `parseServerDate` (`core/utils/date_utils.dart`) reads both.
- Android declares `<queries>` for https / tel / mailto so the contact buttons
  work on Android 11+; iOS has photo-library and camera usage strings.

## 8b. Language (English / தமிழ்)

- Switch from the account menu, the Profile page or the welcome screen; the
  choice is stored on the device and sent to the API as `Accept-Language`.
- UI strings are wrapped in `tr('English text')` (`lib/core/i18n/i18n.dart`);
  Tamil comes from `lib/core/i18n/ta_strings.dart`. Add a new string by
  wrapping it in `tr()` and adding the same English key there — anything
  without an entry stays in English.
- Dates / "5m ago" have Tamil forms in `core/utils/date_utils.dart`.
  Server-provided text (notification messages, names) is shown as sent.

## 8b-2. Grid / list views

Browse pages — Community, Jobs, Business, Events, Student Connect Discover
and the admin Community / Business / Jobs / Events lists — have a grid/list
toggle next to Filters (`core/widgets/view_mode.dart`, remembered per page
while the app runs). User pages open as a card grid (2 columns on phones,
3 on tablets, 1 under 300 px); admin pages open as the denser list. Grid
cards are built from `GridCard` + `CoverArt` (image, or a gradient seeded
by the name) in `core/widgets/grid_card.dart`, and laid out by
`PagedListView(gridColumns: gridColumnsFor)` in equal-height rows — so
never put a `LayoutBuilder` inside a grid card (it can't report intrinsic
sizes). Feeds, notifications, queues and logs stay lists.

## 8c. App icon

`assets/icon/*.png` are rendered from `assets/images/logo.svg`:
`flutter test tool/render_launcher_icon_test.dart && dart run flutter_launcher_icons`.

## 9. Known limitations

- **One refresh token per user (backend design).** `users.refresh_token` holds
  a single value, so signing in on the phone invalidates the web session's
  refresh token and vice versa. Access tokens last 7 days, so it's rarely
  noticeable. Fixing it needs a schema change (out of scope).
- **Google sign-in** (Login + Register step 1) needs `GOOGLE_WEB_CLIENT_ID`
  in `env/*.json` — the backend's `GOOGLE_CLIENT_ID` (web OAuth client). The
  app asks Google for ID tokens issued to that client, so the backend needs
  no change. Empty → the button is hidden. Per platform, in the **same**
  Google Cloud project:
  - **Chrome (dev):** add `http://localhost:5050` to the web client's
    *Authorized JavaScript origins*.
  - **Android:** create an *Android* OAuth client for `tech.infort.tamilya`
    with the SHA-1 of the signing key (`cd android && ./gradlew signingReport`).
  - **iOS:** create an *iOS* OAuth client, set `GOOGLE_IOS_CLIENT_ID`, and add
    its reversed client ID as a URL scheme in `ios/Runner/Info.plist`.
- Tamil translations were written for this app — have a native speaker review
  them; sentences built from numbers or names stay partly English.
- Student Connect chat refreshes by polling every 5 s (no socket yet).
- The native splash screen is still the Flutter default.
