import type { PaginatedResponse } from './common.models';

/**
 * PROCESSING → being transcoded · FAILED → could not be processed ·
 * DRAFT → ready, not published · PENDING → waiting for admin approval ·
 * APPROVED → live · REJECTED → admin said no · HIDDEN → taken down by an admin.
 */
export type ReelStatus = 'PROCESSING' | 'FAILED' | 'DRAFT' | 'PENDING' | 'APPROVED' | 'REJECTED' | 'HIDDEN';
export type ReelVisibility = 'PUBLIC' | 'PRIVATE';
export type ReelFeedTab = 'forYou' | 'trending' | 'latest';

export interface ReelCategory {
  id: number;
  name: string;
  slug: string;
  isActive: boolean;
  sortOrder: number;
  reelCount?: number;
}

export interface ReelUser {
  id: string;
  userName: string;
  displayName: string | null;
  avatar: string | null;
  isTrusted: boolean;
  /** Admins/super admins can't be followed — the client hides the Follow button entirely. */
  isAdmin: boolean;
  isPrivate: boolean;
  isFollowing: boolean;
  followStatus: 'NONE' | 'PENDING' | 'ACCEPTED';
}

export interface Reel {
  id: string;
  caption: string;
  hashtags: string[];
  category: { id: number; name: string; slug: string } | null;
  location: string | null;
  visibility: ReelVisibility;
  status: ReelStatus;
  rejectionReason: string | null;
  /** Machine code for a FAILED reel, e.g. REEL_TOO_LONG (owner/admin only). */
  processingError: string | null;
  publishWhenReady: boolean;
  /** Null until processed, and for viewers who may not watch it. */
  videoUrl: string | null;
  coverUrl: string | null;
  durationMs: number | null;
  width: number | null;
  height: number | null;
  /** width / height of the processed video; null when unknown. Near-9:16 sources fill the player (cover); wider sources show the whole frame (contain) — see shared/utils/reel-fit.ts. */
  aspectRatio: number | null;
  /** Pre-transcode source dimensions (owner/admin only). */
  sourceWidth?: number | null;
  sourceHeight?: number | null;
  /** Percentage (0-100) of the frame to keep centered when the player crops it (cover mode only). */
  coverFocusX: number;
  coverFocusY: number;
  isMuted: boolean;
  /** Background music mixed into the video (credit only; the audio is baked in). */
  music: { id: string | null; title: string; artist: string; credit: string | null } | null;
  isFeatured: boolean;
  counts: { likes: number; comments: number; saves: number; views: number; shares: number };
  isLiked: boolean;
  isSaved: boolean;
  isOwner: boolean;
  user: ReelUser;
  publishedAt: string | null;
  createdAt: string;
  updatedAt: string;
  deletedAt?: string | null;
  /** Admin list only. */
  pendingReports?: number;
}

/** Cursor-paginated list (feeds, search, comments). */
export interface CursorPage<T> {
  data: T[];
  nextCursor: string | null;
}

export interface ReelComment {
  id: string;
  content: string;
  reelId: string;
  parentId: string | null;
  createdAt: string;
  user: ReelUser;
  canDelete: boolean;
}

export interface ReelConfig {
  enabled: boolean;
  uploadsEnabled: boolean;
  maxDurationSec: number;
  maxUploadBytes: number;
  captionMaxLength: number;
  commentMaxLength: number;
  maxHashtags: number;
  acceptedMimeTypes: string[];
  viewMinWatchMs: number;
  minWidth: number;
  minHeight: number;
}

export interface ReelExplore {
  categories: ReelCategory[];
  trending: Reel[];
  featured: Reel[];
  hashtags: { tag: string; reelCount: number }[];
}

export interface MyReelsResponse extends PaginatedResponse<Reel> {
  statusCounts: Partial<Record<ReelStatus, number>>;
  totals: { views: number; likes: number; comments: number; saves: number; shares: number };
}

export interface ReelAdminStats {
  byStatus: Partial<Record<ReelStatus, number>>;
  total: number;
  totals: { views: number; likes: number; comments: number; shares: number; saves: number };
  uploadsLast7Days: number;
  pendingReports: number;
  processingFailuresLast7Days: number;
  processingQueue: number;
  ffmpegAvailable: boolean;
}

/**
 * Edit decisions sent with the source file (the server does the actual cut),
 * plus the publish details. There is no separate draft step for a new
 * upload: this is the only payload the create flow ever sends, and the
 * reel auto-publishes once processing finishes.
 */
export interface ReelUploadOptions {
  trimStartMs: number;
  trimEndMs: number;
  muted: boolean;
  coverTimeMs: number;
  /** Percentage (0-100), default 50 (center). Only meaningful on the axis object-fit: cover crops. */
  coverFocusX?: number;
  coverFocusY?: number;
  trackId?: string | null;
  trackStartMs?: number;
  /** 0–100 */
  originalVolume?: number;
  /** 0–100 */
  musicVolume?: number;
  caption?: string;
  hashtags?: string[];
  categoryId?: number | null;
  location?: string | null;
  visibility: ReelVisibility;
  rightsConfirmed: true;
}

export type ReelTrackLicenceType = 'ORIGINAL' | 'ROYALTY_FREE' | 'CC_BY' | 'PURCHASED';

/** A licensed track in the admin-curated music library. */
export interface ReelTrack {
  id: string;
  title: string;
  artist: string;
  mood: string | null;
  credit?: string | null;
  durationMs: number;
  url: string;
  isActive?: boolean;
  createdAt?: string;
  /** Admin view only. */
  source?: string | null;
  licenceType?: ReelTrackLicenceType | null;
  addedBy?: { id: string; displayName: string | null } | null;
  /** True when source/licenceType are missing, or the artist is a placeholder like "Unknown". */
  needsLicenceInfo?: boolean;
}

export interface ReelUpdate {
  caption?: string;
  hashtags?: string[];
  categoryId?: number | null;
  location?: string | null;
  visibility?: ReelVisibility;
}
