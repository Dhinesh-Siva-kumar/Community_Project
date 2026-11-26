import { z } from 'zod';
import {
  REEL_CAPTION_MAX,
  REEL_COMMENT_MAX,
  REEL_FEED_PAGE_DEFAULT,
  REEL_FEED_PAGE_MAX,
  REEL_HASHTAG_MAX_COUNT,
  REEL_HASHTAG_MAX_LENGTH,
  REEL_LOCATION_MAX,
  REEL_STATUSES,
  REEL_TRACK_ARTIST_PLACEHOLDERS,
  REEL_TRACK_LICENCE_TYPES,
  REEL_VISIBILITIES,
} from './reels.constants';

// Control characters (other than newline/tab) have no business in user text and
// are a classic way to smuggle odd rendering into a caption.
// eslint-disable-next-line no-control-regex
const CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g;
const cleanText = (value: string): string => value.replace(CONTROL_CHARS, '').trim();

// multipart/form-data and query strings deliver booleans as text.
const booleanish = z
  .union([z.boolean(), z.enum(['true', 'false'])])
  .transform((v) => v === true || v === 'true');

// A hashtag is letters/digits/underscore in any script (Tamil included). A
// leading '#' is accepted and dropped.
const hashtag = z
  .string()
  .transform((v) => v.trim().replace(/^#+/, ''))
  .pipe(
    z
      .string()
      .min(1)
      .max(REEL_HASHTAG_MAX_LENGTH)
      .regex(/^[\p{L}\p{M}\p{N}_]+$/u, 'Hashtags may only contain letters, numbers and underscores'),
  );

/**
 * Edit decisions sent with the source file (the cut itself happens in
 * ffmpeg), plus the details that used to be collected in a separate
 * publish step. There is no draft resting state for a new upload: the
 * reel auto-publishes the moment processing finishes, so everything
 * needed for that has to arrive with the file up front.
 */
export const UploadReelDto = z
  .object({
    trimStartMs: z.coerce.number().int().min(0).default(0),
    trimEndMs: z.coerce.number().int().positive().optional(),
    muted: booleanish.default(false),
    coverTimeMs: z.coerce.number().int().min(0).optional(),
    // Where to keep framed when the source doesn't match the 9:16 player box
    // (object-fit: cover crops the rest). 50/50 = center = previous behaviour.
    coverFocusX: z.coerce.number().int().min(0).max(100).default(50),
    coverFocusY: z.coerce.number().int().min(0).max(100).default(50),
    // Optional background music from the admin library, mixed in by ffmpeg.
    trackId: z.string().uuid().optional(),
    trackStartMs: z.coerce.number().int().min(0).default(0),
    originalVolume: z.coerce.number().int().min(0).max(100).default(100),
    musicVolume: z.coerce.number().int().min(0).max(100).default(70),
    // Details, collected up front instead of in a later "finish" step.
    caption: z.string().max(REEL_CAPTION_MAX).transform(cleanText).optional(),
    hashtags: z.array(hashtag).max(REEL_HASHTAG_MAX_COUNT).optional(),
    categoryId: z.coerce.number().int().positive().optional(),
    location: z
      .string()
      .max(REEL_LOCATION_MAX)
      .transform(cleanText)
      .transform((v) => (v === '' ? undefined : v))
      .optional(),
    visibility: z.enum(REEL_VISIBILITIES).default('PUBLIC'),
    // The creator has to confirm they hold the rights to the video and its
    // audio. Multipart fields always arrive as strings, so this can't be a
    // plain `z.literal(true)` (that only matches an actual boolean, which a
    // multipart body never sends) — coerce first, then require true.
    rightsConfirmed: booleanish.refine((v) => v === true, {
      message: 'You must confirm you have the rights to this video and its audio',
    }),
  })
  .refine((v) => v.trimEndMs === undefined || v.trimEndMs > v.trimStartMs, {
    message: 'trimEndMs must be after trimStartMs',
    path: ['trimEndMs'],
  })
  .refine((v) => v.visibility !== 'PUBLIC' || v.categoryId !== undefined, {
    message: 'A category is required for public reels',
    path: ['categoryId'],
  });

export const UpdateReelDto = z
  .object({
    caption: z.string().max(REEL_CAPTION_MAX).transform(cleanText).optional(),
    hashtags: z.array(hashtag).max(REEL_HASHTAG_MAX_COUNT).optional(),
    categoryId: z.coerce.number().int().positive().nullable().optional(),
    location: z
      .string()
      .max(REEL_LOCATION_MAX)
      .transform(cleanText)
      .transform((v) => (v === '' ? null : v))
      .nullable()
      .optional(),
    visibility: z.enum(REEL_VISIBILITIES).optional(),
  })
  .refine((v) => v.visibility !== 'PUBLIC' || v.categoryId !== null, {
    message: 'A category is required for public reels',
    path: ['categoryId'],
  });

export const PublishReelDto = z.object({
  // The creator has to confirm they hold the rights to the video and its audio.
  rightsConfirmed: z.literal(true, {
    errorMap: () => ({ message: 'You must confirm you have the rights to this video and its audio' }),
  }),
});

const cursor = z.string().max(400).optional();
const feedLimit = z.coerce.number().int().min(1).max(REEL_FEED_PAGE_MAX).default(REEL_FEED_PAGE_DEFAULT);

export const FeedQueryDto = z.object({
  tab: z.enum(['forYou', 'trending', 'latest']).default('forYou'),
  categoryId: z.coerce.number().int().positive().optional(),
  cursor,
  limit: feedLimit,
});

export const SearchReelsQueryDto = z.object({
  q: z.string().trim().max(100).optional(),
  hashtag: hashtag.optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  userId: z.string().uuid().optional(),
  cursor,
  limit: z.coerce.number().int().min(1).max(30).default(18),
});

export const MyReelsQueryDto = z.object({
  status: z.enum(REEL_STATUSES).optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

export const PaginationQueryDto = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

export const CommentsQueryDto = z.object({
  cursor,
  limit: z.coerce.number().int().min(1).max(50).default(20),
});

export const AddReelCommentDto = z.object({
  content: z
    .string()
    .max(REEL_COMMENT_MAX, 'Comment is too long')
    .transform(cleanText)
    .pipe(z.string().min(1, 'Comment content is required')),
});

export const RecordViewDto = z.object({
  watchMs: z.coerce.number().int().min(0).max(10 * 60 * 1000),
  completed: booleanish.default(false),
  // Opaque per-browser id so guests can be de-duplicated without an account.
  sessionId: z.string().regex(/^[A-Za-z0-9_-]{8,64}$/).optional(),
});

export const AdminListReelsQueryDto = z.object({
  id: z.string().uuid().optional(),
  status: z.enum(REEL_STATUSES).optional(),
  visibility: z.enum(REEL_VISIBILITIES).optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  userId: z.string().uuid().optional(),
  search: z.string().trim().max(100).optional(),
  featured: booleanish.optional(),
  reported: booleanish.optional(),
  includeDeleted: booleanish.optional(),
  dateFrom: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateFrom must be YYYY-MM-DD').optional(),
  dateTo: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateTo must be YYYY-MM-DD').optional(),
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
});

export const ModerationReasonDto = z.object({
  reason: z.string().trim().max(500).optional(),
});

// Hide and an admin's Remove must explain themselves to the creator; a
// member deleting their own reel still goes through ModerationReasonDto.
export const RequiredModerationReasonDto = z.object({
  reason: z.string().trim().min(3, 'A reason is required').max(500),
});

export const FeatureReelDto = z.object({
  featured: z.boolean(),
});

const slug = z
  .string()
  .trim()
  .toLowerCase()
  .min(1)
  .max(80)
  .regex(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, 'Slug may only contain lowercase letters, numbers and hyphens');

export const CreateReelCategoryDto = z.object({
  name: z.string().trim().min(1).max(80),
  slug: slug.optional(),
  isActive: z.boolean().optional(),
  sortOrder: z.coerce.number().int().min(0).max(10000).optional(),
});

export const UpdateReelCategoryDto = CreateReelCategoryDto.partial();

export type UploadReelDtoType = z.infer<typeof UploadReelDto>;
export type UpdateReelDtoType = z.infer<typeof UpdateReelDto>;
export type FeedQueryDtoType = z.infer<typeof FeedQueryDto>;
export type SearchReelsQueryDtoType = z.infer<typeof SearchReelsQueryDto>;
export type MyReelsQueryDtoType = z.infer<typeof MyReelsQueryDto>;
export type RecordViewDtoType = z.infer<typeof RecordViewDto>;
export type AdminListReelsQueryDtoType = z.infer<typeof AdminListReelsQueryDto>;
export type CreateReelCategoryDtoType = z.infer<typeof CreateReelCategoryDto>;
export type UpdateReelCategoryDtoType = z.infer<typeof UpdateReelCategoryDto>;

// ── Music library (admin) ───────────────────────────────────────────────────
const isPlaceholderArtist = (v: string): boolean => REEL_TRACK_ARTIST_PLACEHOLDERS.includes(v.trim().toLowerCase() as never);

const trackArtist = z
  .string()
  .max(120)
  .transform(cleanText)
  .pipe(z.string().min(1))
  .refine((v) => !isPlaceholderArtist(v), { message: 'Enter the real artist or creator — "Unknown" is not accepted' });

const trackCredit = z
  .string()
  .max(400)
  .transform(cleanText)
  .transform((v) => (v === '' ? null : v))
  .nullable()
  .optional();

const trackMood = z
  .string()
  .max(40)
  .transform(cleanText)
  .transform((v) => (v === '' ? null : v))
  .nullable()
  .optional();

const trackSource = z.string().max(200).transform(cleanText).pipe(z.string().min(1, 'Source / provider is required'));
const trackLicenceType = z.enum(REEL_TRACK_LICENCE_TYPES);

export const CreateReelTrackDto = z
  .object({
    title: z.string().max(120).transform(cleanText).pipe(z.string().min(1)),
    artist: trackArtist,
    credit: trackCredit,
    mood: trackMood,
    source: trackSource,
    licenceType: trackLicenceType,
  })
  .superRefine((v, ctx) => {
    if (v.licenceType === 'CC_BY' && !v.credit) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['credit'], message: 'A licence credit is required for CC BY tracks' });
    }
  });

export const UpdateReelTrackDto = z
  .object({
    title: z.string().max(120).transform(cleanText).pipe(z.string().min(1)).optional(),
    artist: trackArtist.optional(),
    credit: trackCredit,
    mood: trackMood,
    source: trackSource.optional(),
    licenceType: trackLicenceType.optional(),
    isActive: booleanish.optional(),
  })
  .superRefine((v, ctx) => {
    if (v.licenceType === 'CC_BY' && v.credit === undefined) {
      ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['credit'], message: 'A licence credit is required for CC BY tracks' });
    }
  });

export type CreateReelTrackDtoType = z.infer<typeof CreateReelTrackDto>;
export type UpdateReelTrackDtoType = z.infer<typeof UpdateReelTrackDto>;
