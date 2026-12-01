/**
 * Tunable numbers for Reels. Ranking weights are the starting hypotheses from
 * the product spec — they are meant to be adjusted here, in one place, as real
 * usage data comes in.
 */

export const REEL_STATUSES = ['PROCESSING', 'FAILED', 'DRAFT', 'PENDING', 'APPROVED', 'REJECTED', 'HIDDEN'] as const;
export type ReelStatus = (typeof REEL_STATUSES)[number];

export const REEL_VISIBILITIES = ['PUBLIC', 'PRIVATE'] as const;
export type ReelVisibility = (typeof REEL_VISIBILITIES)[number];

export const REEL_TRACK_LICENCE_TYPES = ['ORIGINAL', 'ROYALTY_FREE', 'CC_BY', 'PURCHASED'] as const;
export type ReelTrackLicenceType = (typeof REEL_TRACK_LICENCE_TYPES)[number];
/** Case-insensitive, trimmed — rejected as a real artist name on a licensed track. */
export const REEL_TRACK_ARTIST_PLACEHOLDERS = ['unknown', 'n/a', 'na', 'none', '-', 'tbd', 'test', 'artist', 'various'] as const;

export const REEL_CAPTION_MAX = 2200;
export const REEL_HASHTAG_MAX_COUNT = 15;
export const REEL_HASHTAG_MAX_LENGTH = 50;
export const REEL_COMMENT_MAX = 1000;
export const REEL_LOCATION_MAX = 160;
/** Shortest reel accepted after trimming. */
export const REEL_MIN_DURATION_MS = 1000;

export const REEL_FEED_PAGE_DEFAULT = 10;
export const REEL_FEED_PAGE_MAX = 15;

// ── Views ───────────────────────────────────────────────────────────────────
/** A play counts as a view once it has run this long (or to the end). */
export const REEL_VIEW_MIN_WATCH_MS = 3000;
/** The same viewer watching the same reel again within this window is not a new view. */
export const REEL_VIEW_DEDUPE_HOURS = 24;
/** "For You" pushes reels the viewer watched within this window to the back. */
export const REEL_SEEN_WINDOW_DAYS = 3;

// ── Trending ────────────────────────────────────────────────────────────────
/** Only reels published within this window can trend. */
export const TRENDING_WINDOW_DAYS = 30;
export const TRENDING_WEIGHTS = { view: 1, completed: 2, like: 3, comment: 4, save: 4, share: 5 } as const;
/** Higher = older reels fall away faster (score / (ageHours + 2)^gravity). */
export const TRENDING_GRAVITY = 1.2;

// ── For You ─────────────────────────────────────────────────────────────────
export const FOR_YOU_WEIGHTS = {
  completion: 0.3,
  watchTime: 0.25,
  likes: 0.15,
  comments: 0.1,
  freshness: 0.1,
  categoryAffinity: 0.1,
} as const;
/** Added on top of the weighted score for admin-featured reels. */
export const FOR_YOU_FEATURED_BOOST = 0.15;
/** Freshness halves roughly every this many hours. */
export const FOR_YOU_FRESHNESS_HOURS = 72;
/**
 * Smoothing so a reel with 1 view and 1 like does not outrank everything:
 * every rate is computed as (events + PRIOR_HITS) / (views + PRIOR_VIEWS).
 */
export const FOR_YOU_PRIOR_HITS = 2;
export const FOR_YOU_PRIOR_VIEWS = 10;
/** At most this many reels from one creator before everyone else's are shown. */
export const FOR_YOU_PER_CREATOR = 2;

// ── Processing ──────────────────────────────────────────────────────────────
export const REEL_JOB_MAX_ATTEMPTS = 3;
// The source is scaled down to fit within these edge caps without upscaling,
// cropping, padding or distorting — the player, not ffmpeg, adapts a non-9:16
// result to the vertical feed (see reels.processing.ts's scale filter).
// Bounding by long/short edge rather than by width/height keeps a landscape
// reel's pixel budget comparable to a portrait one (a 1920x1080 source would
// otherwise collapse to 1080x607 against a positional 1080x1920 box).
export const REEL_OUTPUT_MAX_LONG_EDGE = 1920;
export const REEL_OUTPUT_MAX_SHORT_EDGE = 1080;
/** Below this on either side, the source is treated as too low quality to publish. */
export const REEL_MIN_WIDTH = 480;
export const REEL_MIN_HEIGHT = 480;
/** A single ffmpeg run is killed after this long. */
export const REEL_FFMPEG_TIMEOUT_MS = 5 * 60 * 1000;
/** Sources of FAILED reels are kept this long so the owner can retry. */
export const REEL_FAILED_SOURCE_RETENTION_HOURS = 48;
/** Media of deleted reels is removed from disk after this long. */
export const REEL_DELETED_MEDIA_RETENTION_DAYS = 30;
/** Originals of successfully processed reels are kept this long before deletion. */
export const REEL_SOURCE_RETENTION_DAYS = 30;
