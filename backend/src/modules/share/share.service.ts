import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';

const PREVIEW_MAX = 220;

function compact(value: string): string {
  return value.replace(/\s+/g, ' ').trim();
}

function toPreview(content: string, fallback: string): string {
  const cleaned = compact(content || '');
  if (!cleaned) return fallback;
  if (cleaned.length <= PREVIEW_MAX) return cleaned;
  return `${cleaned.slice(0, PREVIEW_MAX - 1).trimEnd()}...`;
}

/** Common shape every entity's share page renders from. */
export interface ShareData {
  id: string;
  title: string;
  description: string;
  image: string | null;
  /** Frontend SPA path a human visitor gets redirected into, e.g. `/user/jobs/<id>`. */
  redirectPath: string;
  /** Public video file, for entities that are a video (reels) — rendered as og:video. */
  video?: { path: string; width: number | null; height: number | null } | null;
}

type ReelRow = {
  id: string; caption: string; video_file: string | null; cover_file: string | null;
  width: number | null; height: number | null; display_name: string | null; user_name: string | null;
};

/**
 * Only a reel that is live for everyone gets a share page: approved, public,
 * not deleted, by an account in good standing — and with its files in the
 * public folder, since a link preview cannot carry a media token.
 */
export async function getReelShareData(reelId: string): Promise<ShareData> {
  const notFound = () => new AppError(404, 'Reel not found', 'REEL_NOT_FOUND');
  if (!/^[0-9a-f-]{36}$/i.test(reelId)) throw notFound();

  const row = await db('reels as r')
    .join('users as u', 'r.user_id', 'u.id')
    .where('r.id', reelId)
    .where({ 'r.status': 'APPROVED', 'r.visibility': 'PUBLIC', 'r.is_public_media': true, 'u.is_blocked': false, 'u.is_active': true })
    .whereNull('r.deleted_at')
    .select('r.id', 'r.caption', 'r.video_file', 'r.cover_file', 'r.width', 'r.height', 'u.display_name', 'u.user_name')
    .first() as ReelRow | undefined;
  if (!row || !row.video_file) throw notFound();

  const creator = row.display_name || row.user_name || 'a member';
  return {
    id: row.id,
    title: `Reel by ${creator}`,
    description: toPreview(row.caption, `Watch this reel by ${creator}.`),
    image: row.cover_file ? `/uploads/reels/${row.cover_file}` : null,
    redirectPath: `/user/reels/${row.id}`,
    video: { path: `/uploads/reels/${row.video_file}`, width: row.width, height: row.height },
  };
}

type PostRow = { id: string; content: string; images: string[] | null; community_id: string; community_name: string };

export async function getPostShareData(postId: string): Promise<ShareData> {
  const row = await db('posts as p')
    .join('communities as c', 'p.community_id', 'c.id')
    .where('p.id', postId)
    .andWhere('p.status', 'APPROVED')
    .select('p.id', 'p.content', 'p.images', 'p.community_id', 'c.name as community_name')
    .first() as PostRow | undefined;

  if (!row) throw new AppError(404, 'Post not found', 'POST_FOUND');

  const firstImage = Array.isArray(row.images) && row.images.length > 0 ? row.images[0] ?? null : null;

  return {
    id: row.id,
    title: `${row.community_name} - Community Post`,
    description: toPreview(row.content, 'View this post in the community.'),
    image: firstImage,
    // Posts have no standalone route — land in the community feed, scrolled
    // to and highlighted via this fragment (see community-detail.component.ts's
    // parseSharedPostId/highlightSharedPost).
    redirectPath: `/user/community/${row.community_id}#post-${row.id}`,
  };
}

type JobRow = { id: string; title: string; description: string | null; specification: string | null; images: string[] | null; company_name: string | null; company_logo: string | null };

export async function getJobShareData(jobId: string): Promise<ShareData> {
  const row = await db('jobs')
    .where({ id: jobId, is_active: true, status: 'APPROVED' })
    .select('id', 'title', 'description', 'specification', 'images', 'company_name', 'company_logo')
    .first() as JobRow | undefined;

  if (!row) throw new AppError(404, 'Job not found', 'JOB_FOUND');

  const firstImage = Array.isArray(row.images) && row.images.length > 0 ? row.images[0] ?? null : null;

  return {
    id: row.id,
    title: row.company_name ? `${row.title} at ${row.company_name}` : row.title,
    description: toPreview(row.description || row.specification || '', 'View this job listing.'),
    image: row.company_logo || firstImage,
    redirectPath: `/user/jobs/${row.id}`,
  };
}

type BusinessRow = { id: string; name: string; description: string | null; images: string[] | null; logo: string | null };

export async function getBusinessShareData(businessId: string): Promise<ShareData> {
  const row = await db('businesses')
    .where({ id: businessId, is_active: true, status: 'APPROVED' })
    .select('id', 'name', 'description', 'images', 'logo')
    .first() as BusinessRow | undefined;

  if (!row) throw new AppError(404, 'Business not found', 'BUSINESS_FOUND');

  const firstImage = Array.isArray(row.images) && row.images.length > 0 ? row.images[0] ?? null : null;

  return {
    id: row.id,
    title: row.name,
    description: toPreview(row.description || '', 'View this business.'),
    image: row.logo || firstImage,
    redirectPath: `/user/business/${row.id}`,
  };
}

type CommunityRow = { id: string; name: string; description: string | null; image: string | null };

export async function getCommunityShareData(communityId: string): Promise<ShareData> {
  // Same guest-visibility rule communities.service.ts's own findOne enforces:
  // only Hub/global communities are shareable to someone without an account.
  const row = await db('communities')
    .where({ id: communityId, is_active: true, status: 'APPROVED' })
    .andWhere(function () {
      this.where('community_type', 'HUB').orWhere('is_global', true);
    })
    .select('id', 'name', 'description', 'image')
    .first() as CommunityRow | undefined;

  if (!row) throw new AppError(404, 'Community not found', 'COMMUNITY_FOUND');

  return {
    id: row.id,
    title: row.name,
    description: toPreview(row.description || '', 'Join this community.'),
    image: row.image,
    redirectPath: `/user/community/${row.id}`,
  };
}

type EventRow = { id: string; title: string; description: string | null; images: string[] | null };

export async function getEventShareData(eventId: string): Promise<ShareData> {
  // Same guest-visibility rule events.service.ts's own findOne enforces:
  // only Worldwide events are shareable to someone without an account.
  const row = await db('events')
    .where({ id: eventId, is_active: true, status: 'APPROVED', visibility_type: 'WORLDWIDE' })
    .select('id', 'title', 'description', 'images')
    .first() as EventRow | undefined;

  if (!row) throw new AppError(404, 'Event not found', 'EVENT_FOUND');

  const firstImage = Array.isArray(row.images) && row.images.length > 0 ? row.images[0] ?? null : null;

  return {
    id: row.id,
    title: row.title,
    description: toPreview(row.description || '', 'View this event.'),
    image: firstImage,
    redirectPath: `/user/events/${row.id}`,
  };
}
