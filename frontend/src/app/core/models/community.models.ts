import type { User } from './user.models';

export interface CommunityRequest {
  name: string;
  description?: string;
  image?: string;
  location?: string;
  pincode?: string;
  interest_id?: number;
  /** Up to 3 category ids — the multi-select source of truth for Individual communities; empty for Hub. */
  interest_ids?: number[];
  /** "Non Categories" — deliberately no category (interest_ids is then []). */
  no_category?: boolean;
  country?: string;
  country_id?: number;
  is_private?: boolean;
  is_global?: boolean;
  is_default?: boolean;
  /** Any combination of Help/Emergency/Enquire — which tabs the community offers. */
  community_modes?: CommunityMode[];
  community_type?: CommunityType;
  rules?: string[];
}

export type CommunityMode = 'HELP' | 'EMERGENCY' | 'ENQUIRE';
// Hub = an official, admin-managed country community; Individual = a
// regular user-interest group. Only admins can create/set Hub — non-admin
// (user-side) communities are always Individual.
export type CommunityType = 'HUB' | 'INDIVIDUAL';

/** Admin moderation status — same shape as PostStatus, now shared by Community/Business/Job/Event.
 * NEEDS_INFO is a non-terminal state: an admin asked for changes without rejecting outright —
 * the submitter can edit and resubmit, which flips it back to PENDING. */
export type ApprovalStatus = 'PENDING' | 'APPROVED' | 'REJECTED' | 'NEEDS_INFO';

export interface Community {
  id: string;
  name: string;
  description?: string;
  image?: string;
  location?: string;
  pincode?: string;
  isActive: boolean;
  status: ApprovalStatus;
  rejectionReason?: string | null;
  createdById: string;
  createdAt: string;
  updatedAt: string;
  createdBy?: { id: string; userName: string; displayName: string };
  _count?: { members: number; posts: number };
  // Computed/joined fields used in UI
  is_joined?: boolean;
  // Snake_case fields returned as-is from the DB via knex c.* spread.
  // isActive/createdAt/updatedAt above are camelCase aliases that are never
  // actually populated by the API; use these snake_case keys for reliable access.
  is_active?: boolean;
  created_at?: string;
  updated_at?: string;
  // Extended fields added in migration 20240003
  interest_id?: number;
  country?: string;
  country_id?: number;
  is_private?: boolean;
  is_global?: boolean;
  is_default?: boolean;
  // Added in migration 20240085 — official read-only community (e.g. Tamilya):
  // admin-only posting/likes/comments, and members can't leave.
  is_readonly?: boolean;
  // Joined field from interest_master (resolved via category JOIN in service)
  category_name?: string;
  // Added in migration 20240009, split into a multi-value array in
  // migration 20240035 — gates which tabs community-detail shows.
  community_modes?: CommunityMode[];
  // Added in migration 20240033 — Hub (official country community, admin-only)
  // vs Individual (user interest group).
  community_type?: CommunityType;
  // Added in migration 20240034 — up to 3 category ids for Individual
  // communities (empty for Hub); interest_id above mirrors the first entry.
  interest_ids?: number[];
  // Added in migration 20240011.
  rules?: string[];
  // Only populated by GET /communities/suggested — whether this suggestion
  // matches the requesting user's country / one of their interests.
  matchesCountry?: boolean;
  matchesInterest?: boolean;
}

export interface CommunityMember {
  id: string;
  userId: string;
  communityId: string;
  user?: User;
  community?: Community;
  joinedAt: string;
}

export interface CommunityAnalyticsCounts {
  total: number;
  global: number;
  private: number;
  default: number;
  totalMembers: number;
}
