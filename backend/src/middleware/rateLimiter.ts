import rateLimit from 'express-rate-limit';

export const authLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many requests, please try again later.' },
});

export const apiLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 200,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many requests, please try again later.' },
});

// OTP send/verify is a Twilio-cost and brute-force vector; kept as its own
// bucket rather than reusing authLimiter so it doesn't share a quota with
// unrelated /api/auth/* traffic.
export const otpLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many requests, please try again later.' },
});

// Guest-facing unified search fans out to 4x the DB work of a single list
// call (one query+count pair per content type) and has no auth friction to
// slow down abuse — tighter than the general apiLimiter it sits alongside.
export const discoverySearchLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many search requests, please try again later.' },
});

// Student Connect — connection requests and chat messages are the two
// write-heavy endpoints worth a tighter cap than the general apiLimiter,
// same reasoning as discoverySearchLimiter above.
export const studentConnectionRequestLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many connection requests, please try again later.' },
});


// Generic one-to-one chat REST sends (socket sends go through the same service
// but not this limiter). Keyed per user, falling back to IP.
export const chatMessageLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 60,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many messages, please slow down.' },
});

// Opening a new conversation is the cold-message spam vector (anyone can message
// anyone); get-or-create of an existing one counts too, which is fine at this cap.
export const chatStartLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many new conversations, please try again later.' },
});

// Following strangers at scale is the mass-follow spam/bot vector, same
// reasoning as chatStartLimiter above.
export const followLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 60,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many follow requests, please try again later.' },
});

// Public contact form — no auth friction, so a tight per-IP cap is the main
// defense against spam/abuse (plus the honeypot field at the DTO layer).
export const contactLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many messages sent, please try again later.' },
});

// Each OpenAI call costs real money and this endpoint sits behind
// `authenticate`, so key by user id (falling back to IP for the rare case
// req.user is unset) rather than the shared apiLimiter's per-IP bucket —
// 20/min is enough for one bulk-translate call per visible page section.
export const translationLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many translation requests, please try again later.' },
});

// Credential guessing (login, admin login, OTP-based password reset). Counts
// only FAILED attempts, per account identifier AND per IP, over 15 minutes, so
// one attacker can't spray passwords at an account from many requests, and a
// shared IP doesn't lock out unrelated users who log in successfully.
// Same cost rationale as translationLimiter: one OpenAI call per request,
// keyed per user. 30/10min is enough for a comment or a post box, not a bot.
export const writingLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many grammar check requests, please try again later.' },
});

export const credentialLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  skipSuccessfulRequests: true,
  keyGenerator: (req) => {
    const body = (req.body ?? {}) as Record<string, unknown>;
    const id = String(body['identifier'] ?? body['phoneNumber'] ?? body['usernameOrEmail'] ?? '').toLowerCase().slice(0, 100);
    return `${req.ip ?? 'unknown'}|${id}`;
  },
  message: { statusCode: 429, message: 'Too many failed attempts, please try again later.', code: 'TOO_MANY_ATTEMPTS' },
});

// User-generated reports are an abuse/spam vector (one write plus admin attention each).
export const reportLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: (req) => req.user?.sub ?? req.ip ?? 'unknown',
  message: { statusCode: 429, message: 'Too many reports submitted, please try again later.' },
});

// Pre-login "does this account exist" helpers (forgot-password dial-code prefill,
// registration username check) cannot require auth, so cap them per IP to make
// bulk enumeration impractical while normal typing/debounced use still works.
export const accountLookupLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 30,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many lookups, please try again later.' },
});

export const usernameCheckLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 90,
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many requests, please try again later.' },
});

// Uploads are CPU-heavy (sharp) and write to disk; cap them per user (IP when unauthenticated).
export const uploadLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 60,
  keyGenerator: (req) => (req as unknown as { user?: { sub?: string } }).user?.sub ?? req.ip ?? 'unknown',
  standardHeaders: true,
  legacyHeaders: false,
  message: { statusCode: 429, message: 'Too many uploads, please try again later.' },
});

// ── Reels ───────────────────────────────────────────────────────────────────
// Keyed per user (IP for guests) so one busy network does not share a bucket.
const reelKey = (req: { user?: { sub?: string }; ip?: string }): string => req.user?.sub ?? req.ip ?? 'unknown';

// A reel upload is up to 100MB on the wire plus an ffmpeg transcode, so it gets
// a far tighter cap than uploadLimiter (the daily quota is the long-run limit).
export const reelUploadLimiter = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: reelKey,
  message: { statusCode: 429, message: 'Too many uploads, please try again later.' },
});

// Likes, saves, shares and edits.
export const reelEngagementLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 90,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: reelKey,
  message: { statusCode: 429, message: 'You are doing that too fast, please slow down.' },
});

export const reelCommentLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 15,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: reelKey,
  message: { statusCode: 429, message: 'Too many comments, please slow down.' },
});

// One view report per reel watched; generous enough for fast swiping.
export const reelViewLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 120,
  standardHeaders: true,
  legacyHeaders: false,
  keyGenerator: reelKey,
  message: { statusCode: 429, message: 'Too many requests, please try again later.' },
});
