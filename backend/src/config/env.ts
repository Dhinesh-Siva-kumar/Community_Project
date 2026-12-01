import { z } from 'zod';

/** A setting that may be left out; an empty `NAME=` line counts as left out. */
const optionalText = z
  .string()
  .optional()
  .transform((v) => v?.trim() || undefined);

const envSchema = z.object({
  PORT: z.coerce.number().default(3000),
  NODE_ENV: z.enum(['development', 'production', 'test']).default('development'),

  // Database
  DB_HOST: z.string().min(1),
  DB_PORT: z.coerce.number().default(5432),
  DB_NAME: z.string().min(1),
  DB_USER: z.string().min(1),
  DB_PASSWORD: z.string(),

  // JWT
  JWT_SECRET: z.string().min(32),
  JWT_ACCESS_EXPIRES_IN: z.string().default('2h'),
  JWT_REFRESH_SECRET: z.string().min(32),
  JWT_REFRESH_EXPIRES_IN: z.string().default('30d'),

  // OTP
  OTP_TOKEN_SECRET: z.string().min(32),
  OTP_TOKEN_EXPIRES_IN: z.string().default('10m'),
  OTP_EXPIRES_MINUTES: z.coerce.number().default(5),
  OTP_MAX_ATTEMPTS: z.coerce.number().default(5),
  OTP_RESEND_COOLDOWN_SECONDS: z.coerce.number().default(30),
  // Temporary bridge for deployments with no OTP sender (Twilio) yet: return the
  // code in the API response so the screens can show it. Anyone can then verify any
  // phone number, so leave it unset once real delivery is configured.
  OTP_ECHO_ON_SCREEN: z
    .string()
    .optional()
    .transform((v) => v === 'true'),

  // CORS / URLs
  // Comma-separated list, e.g. "http://localhost:4200,http://localhost:5050"
  // (the second being the Flutter mobile app run in Chrome for dev).
  CORS_ORIGIN: z
    .string()
    .default('http://localhost:4200')
    .transform((v) => v.split(',').map((o) => o.trim()).filter(Boolean)),
  APP_URL: z.string().default('http://localhost:3000'),
  FRONTEND_URL: z.string().default('http://localhost:4200'),

  // File uploads — resolved via path.resolve(), so a relative value (the
  // default) resolves against the backend process's cwd, fine for local
  // dev. In production, set an ABSOLUTE path to a persistent, mounted
  // volume/disk outside the deployed app directory (e.g.
  // /var/data/community-uploads) — otherwise every uploaded file is lost
  // on the next redeploy/rebuild, since a relative path just recreates an
  // empty folder inside whatever fresh app directory gets deployed.
  UPLOADS_PATH: z.string().min(1).default('uploads'),

  // Where uploaded files are kept: this machine's disk ('local') or Cloudflare R2 ('r2').
  // The R2_* values are required for 'r2'; the migration script also reads them while the
  // app still runs on 'local'. With 'r2', UPLOADS_PATH only locates the temporary work
  // folder (tmp-uploads, next to it). Never point a development machine at production
  // buckets: the clean-up jobs delete files its database does not know about.
  STORAGE_DRIVER: z.enum(['local', 'r2']).default('local'),
  R2_ACCOUNT_ID: optionalText,
  R2_ACCESS_KEY_ID: optionalText,
  R2_SECRET_ACCESS_KEY: optionalText,
  R2_PUBLIC_BUCKET: optionalText,
  R2_PRIVATE_BUCKET: optionalText,
  // Custom domain attached to the public bucket, e.g. https://media.example.com
  MEDIA_PUBLIC_URL: optionalText.refine((v) => !v || /^https?:\/\/[^/]+/.test(v), 'must be an http(s) URL'),
  // Only for a non-default S3 endpoint (an R2 jurisdiction, or a local test server).
  R2_ENDPOINT: optionalText,
  // Optional: removes hidden/deleted files from Cloudflare's edge cache at once.
  CLOUDFLARE_ZONE_ID: optionalText,
  CLOUDFLARE_PURGE_TOKEN: optionalText,

  // Image uploads. IMAGE_MAX_UPLOAD_BYTES is the largest file multer will
  // ACCEPT — a DoS ceiling, not a UX limit: anything larger than
  // IMAGE_TARGET_BYTES is downscaled/re-encoded by Sharp on the way to disk
  // (see saveBufferToFile) rather than rejected, so raising this does not
  // grow what we actually store. IMAGE_MAX_DIMENSION is the long-edge cap
  // applied by that same resize.
  IMAGE_MAX_UPLOAD_BYTES: z.coerce.number().default(25 * 1024 * 1024),
  IMAGE_TARGET_BYTES: z.coerce.number().default(2 * 1024 * 1024),
  IMAGE_MAX_DIMENSION: z.coerce.number().default(2048),

  // Post videos. Unlike images there is no server-side shrink step (that
  // would need ffmpeg), so this is a hard cap rather than a ceiling before
  // compression. Duration is enforced in the browser only.
  VIDEO_MAX_UPLOAD_BYTES: z.coerce.number().default(100 * 1024 * 1024),

  // Built Angular app (same-domain production deployment) — resolved relative
  // to the backend process's cwd. If the directory doesn't contain an
  // index.html, the backend simply skips serving it (e.g. local dev, where
  // `ng serve` runs separately).
  FRONTEND_DIST_PATH: z.string().default('../frontend/dist/frontend/browser'),

  // Email (optional)
  SMTP_HOST: z.string().optional(),
  SMTP_PORT: z.coerce.number().optional(),
  SMTP_SECURE: z
    .string()
    .optional()
    .transform((v) => v === 'true'),
  SMTP_USER: z.string().optional(),
  SMTP_PASS: z.string().optional(),
  EMAIL_FROM: z.string().optional(),
  ADMIN_EMAIL: z.string().optional(),

  // Twilio (optional). TWILIO_SMS_FROM is a separate, SMS-capable Twilio
  // number used as an SMS fallback when the WhatsApp send fails.
  TWILIO_ACCOUNT_SID: z.string().optional(),
  TWILIO_AUTH_TOKEN: z.string().optional(),
  TWILIO_WHATSAPP_FROM: z.string().optional(),
  TWILIO_SMS_FROM: z.string().optional(),

  // OpenAI (optional)
  OPENAI_API_KEY: z.string().optional(),
  OPENAI_MODEL: z.string().default('gpt-4o-mini'),

  // Google OAuth (optional)
  GOOGLE_CLIENT_ID: z.string().optional(),

  // Google Maps Geocoding (optional) — a SEPARATE, server-side key from the
  // frontend's GOOGLE_MAPS_API_KEY (that one is restricted by HTTP referrer
  // for browser use and won't authenticate server-to-server calls). Enable
  // the Geocoding API on this key and restrict it by server IP instead.
  GOOGLE_MAPS_GEOCODING_API_KEY: z.string().optional(),

  // Student Connect & Mentor — which of the two candidate concepts is live
  // (see STUDENT_CONNECT_SPEC.md §2). CONTACT_SHARING reveals email/phone
  // once two students connect; IN_APP_CHAT never shares contact details and
  // unlocks an in-app chat thread instead. Flipping this and restarting the
  // process is the entire "hide manually if needed" mechanism — no rebuild,
  // no migration, the frontend reads it live via GET /api/student-connect/config.
  STUDENT_CONNECT_MODEL: z.enum(['CONTACT_SHARING', 'IN_APP_CHAT']).default('CONTACT_SHARING'),

  // Mobile push (optional). Firebase service-account JSON, inline or base64;
  // push is a silent no-op when unset.
  FCM_SERVICE_ACCOUNT_JSON: z.string().optional(),

  // Chat (one-to-one messages and community group chat). CHAT_ENABLED is the feature flag: while it is
  // not 'true' every /api/chat and /api/community-chat route answers 404, the /chat socket namespace
  // refuses connections, chat notifications are hidden, and the web and mobile apps hide every chat
  // entry point (they read GET /api/chat/config). Nothing is deleted: turning it on restores everything.
  CHAT_ENABLED: z
    .string()
    .optional()
    .transform((v) => v === 'true'),

  // Reels (short vertical videos). REELS_ENABLED is the feature flag: while it
  // is not 'true' every /api/reels route answers 404 and the clients hide the
  // section (they read GET /api/reels/config). REELS_PUBLISHING_ENABLED is the
  // softer rollback switch: set it to 'false' to stop NEW uploads/publishing
  // while already-published reels stay watchable.
  REELS_ENABLED: z
    .string()
    .optional()
    .transform((v) => v === 'true'),
  REELS_PUBLISHING_ENABLED: z
    .string()
    .optional()
    .transform((v) => v !== 'false'),
  // Largest source file accepted, and the longest reel after trimming. This
  // caps the RAW upload before ffmpeg ever runs — ffmpeg's compressed output
  // is never size-checked, so a generous ceiling here just gives higher-
  // bitrate source clips room to be accepted before compression shrinks them.
  REEL_MAX_UPLOAD_BYTES: z.coerce.number().default(400 * 1024 * 1024),
  // Chat attachments other than photos (private storage, streamed to participants only).
  CHAT_VIDEO_MAX_BYTES: z.coerce.number().default(50 * 1024 * 1024),
  CHAT_FILE_MAX_BYTES: z.coerce.number().default(20 * 1024 * 1024),
  // A chat video/document uploaded but never attached to a message is deleted after this many hours.
  CHAT_ORPHAN_UPLOAD_HOURS: z.coerce.number().min(1).default(24),
  REEL_MAX_DURATION_SEC: z.coerce.number().default(90),
  // Uploads one member may start per rolling 24h (admins are exempt).
  REEL_DAILY_UPLOAD_LIMIT: z.coerce.number().default(10),
  // Reels are transcoded with ffmpeg, which must be installed on the server.
  // Leave these as bare command names when ffmpeg is on PATH; otherwise give
  // absolute paths. Without a working ffmpeg, uploads answer 503.
  FFMPEG_PATH: z.string().min(1).default('ffmpeg'),
  FFPROBE_PATH: z.string().min(1).default('ffprobe'),
});

let env: z.infer<typeof envSchema>;

try {
  env = envSchema.parse(process.env);
} catch (err) {
  if (err instanceof z.ZodError) {
    console.error('[Config] Environment validation failed:');
    for (const issue of err.issues) {
      console.error(`  ${issue.path.join('.')}: ${issue.message}`);
    }
  } else {
    console.error('[Config] Unknown error during env validation:', err);
  }
  process.exit(1);
}

// Production safety net: signing secrets must be distinct, otherwise a token
// minted for one purpose (e.g. an OTP token) could be replayed as another.
if (env.NODE_ENV === 'production') {
  const secrets = [env.JWT_SECRET, env.JWT_REFRESH_SECRET, env.OTP_TOKEN_SECRET];
  if (new Set(secrets).size !== secrets.length) {
    console.error('[Config] JWT_SECRET, JWT_REFRESH_SECRET and OTP_TOKEN_SECRET must all be different in production.');
    process.exit(1);
  }
  if (env.OTP_ECHO_ON_SCREEN) {
    console.warn(
      '[Config] WARNING: OTP_ECHO_ON_SCREEN=true - one-time codes are returned to clients, so phone verification ' +
      'and password reset can be bypassed. Configure Twilio and remove this flag.',
    );
  }
}

export { env };
