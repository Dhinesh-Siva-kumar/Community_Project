import type { interests } from './user.models';

// ─────────────────────────────────────────────────────────────
// Discovery previews — the reduced, guest-safe shapes served by
// GET /api/discovery/*. Deliberately distinct from Job/Business/Event/
// Community above so a preview card can never accidentally bind to a field
// the backend doesn't actually send (e.g. contact info, full description).
// ─────────────────────────────────────────────────────────────
export interface JobPreview {
  id: string;
  title: string;
  companyName?: string;
  companyLogo?: string;
  city?: string;
  state?: string;
  country?: string;
  workMode?: string;
  jobType?: string;
  salaryMin?: number;
  salaryMax?: number;
  salaryType?: string;
  salaryCurrency?: string | null;
  salaryHidden?: boolean;
  isRemote?: boolean;
  expMin?: number | null;
  expMax?: number | null;
  openings?: number | null;
  isClosingSoon?: boolean;
  createdAt: string;
  user: { displayName?: string; avatar?: string } | null;
}

export interface BusinessPreview {
  id: string;
  name: string;
  category: { id: string; name: string; icon?: string } | null;
  city?: string;
  state?: string;
  country?: string;
  logo?: string;
  description?: string | null;
  cityName?: string | null;
  countryName?: string | null;
  createdAt: string;
}

export interface EventPreview {
  id: string;
  title: string;
  eventDate: string;
  eventTime?: string | null;
  eventMode?: 'Offline' | 'Online' | 'Hybrid';
  eventCategory?: string;
  location?: string | null;
  country?: string;
  coverImage?: string | null;
  createdAt: string;
  organizer?: { displayName?: string | null; avatar?: string | null } | null;
}

export interface CommunityPreview {
  id: string;
  name: string;
  description?: string | null;
  image?: string;
  country?: string;
  categoryName?: string | null;
  memberCount: number;
}

export interface PostPreview {
  id: string;
  content?: string;
  image?: string | null;
  type?: 'GENERAL' | 'HELP' | 'EMERGENCY' | 'ENQUIRY';
  createdAt: string;
  community: { id: string; name: string; image?: string } | null;
  user: { displayName?: string; avatar?: string } | null;
  likeCount: number;
  commentCount: number;
}

export interface MemberPreview {
  id: string;
  displayName: string;
  userName: string;
  avatar?: string | null;
  occupation?: string | null;
  city?: string | null;
  state?: string | null;
  country?: string | null;
  online?: boolean;
}

/** Public profile from GET /users/members/:id (explicit allow-list: no email/phone/role). */
export interface MemberProfile extends MemberPreview {
  chatAllowed?: boolean;
  joinedAt?: string | null;
  professionalCategory?: string | null;
  bio?: string | null;
  company?: string | null;
  website?: string | null;
  linkedinUrl?: string | null;
  occupationType?: 'PROFESSIONAL' | 'STUDENT' | null;
  institution?: string | null;
  course?: string | null;
  graduationYear?: number | null;
  interests?: string[];
  isTrusted?: boolean;
  isSelf?: boolean;
  isBlockedByMe?: boolean;
  isPrivate?: boolean;
  followStatus?: 'NONE' | 'PENDING' | 'ACCEPTED';
  isFollowing?: boolean;
  followsYou?: boolean;
  stats?: { posts: number; communities: number; followers: number; following: number; businesses?: number; jobs?: number };
}

/** A row in a Followers/Following/Requests list. */
export interface FollowListItem {
  id: string;
  userName: string;
  displayName: string;
  avatar?: string | null;
  isFollowing?: boolean;
  requestedAt?: string;
}

/** One community on a member's profile (GET /users/members/:id/communities). */
export interface ProfileCommunity {
  id: string;
  name: string;
  description: string | null;
  image: string | null;
  isPrivate: boolean;
  joinedAt: string;
}

/** One entry of a member's activity timeline (GET /users/members/:id/activity). */
export interface ProfileActivity {
  type: 'POST' | 'COMMENT' | 'JOINED';
  id: string;
  text: string;
  postId: string | null;
  communityId: string;
  communityName: string;
  createdAt: string;
}

export interface DiscoverySearchResult {
  query: string;
  jobs: JobPreview[];
  businesses: BusinessPreview[];
  events: EventPreview[];
  communities: CommunityPreview[];
  posts: PostPreview[];
  /** Empty for a guest — Members is deliberately login-gated (see discovery.service.ts). */
  members: MemberPreview[];
}

export interface DiscoveryPlatformStats {
  countries: number;
  communities: number;
  jobs: number;
  businesses: number;
  events: number;
  members: number;
  recentMemberInitials: string[];
  recentMembers: { initial: string; avatar: string | null }[];
}
