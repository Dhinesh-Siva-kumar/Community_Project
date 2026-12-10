interface RegisterForm {
  userName: string;
  displayName: string;
  countryCode: string;
  mobile: string;
  password: string;
  confirmPassword: string;
}

export interface UserRegister {
  user_name: string;
  display_name: string;
  phone_no: string;
  password: string;
  country_id: number;
}

export interface Country {
  id: number;
  name: string;
  iso2: string;
  dial_code: string;
  flag_emoji: string;
}

export interface MasterState {
  id: number;
  name: string;
  countryId: number;
}

export interface MasterCity {
  id: number;
  name: string;
  stateId: number;
}

// ── Country-aware address hierarchy (Country → Division(s) → City → Postal) ──
// Backed by GeographyService / /api/geography/*. Division = a row from the
// generic, self-referential master_states table — a state, province,
// district, county, emirate, etc. depending on the country, at level 1 or 2.

export interface GeoCountry {
  id: number;
  name: string;
  iso2: string;
  dialCode: string;
  flagEmoji: string | null;
  postalCodeFormat: string | null;
  postalCodeRegex: string | null;
}

export interface AdministrativeLevelConfig {
  level: number;
  label: string;
}

export interface CountryAddressConfig {
  countryId: number;
  name: string;
  iso2: string;
  postalCode: { format: string | null; regex: string | null; required: boolean };
  divisionLevels: AdministrativeLevelConfig[];
}

export interface Division {
  id: number;
  name: string;
  type: string | null;
  level: number;
  parentId: number | null;
  countryId: number;
}

export interface GeoCity {
  id: number;
  name: string;
  stateId: number | null;
  countryId: number;
  latitude?: number | null;
  longitude?: number | null;
}

export interface interests {
  interest_id: number;
  interest_name: string;
}

export interface User {
  id: string;
  chatAllowed?: boolean;
  showPresence?: boolean;
  isPrivate?: boolean;
  email: string | null;
  userName: string;
  displayName: string;
  userRole?: string;
  roleLevel: number;
  phoneNo?: string;
  whatsappNo?: string;
  avatar?: string;
  role: 'ADMIN' | 'USER' | 'SUPER_ADMIN';
  countryId?: number;
  country: string;
  stateId?: number;
  state?: string;
  cityId?: number;
  /** Selected division's parent chain (top-level -> leaf) — only present on getProfile(), used to populate the edit form's division dropdowns from the stored leaf id alone. */
  stateChain?: Division[];
  location?: string;
  pincode?: string;
  interests: string[];
  professionalCategory?: string;
  occupation?: string;
  company?: string;
  website?: string;
  linkedinUrl?: string;
  occupationType?: 'PROFESSIONAL' | 'STUDENT';
  institution?: string;
  course?: string;
  graduationYear?: number;
  bio?: string;
  isTrusted: boolean;
  isBlocked: boolean;
  isActive: boolean;
  profileCompletion: number;
  /** Per-field Complete/Incomplete list the percentage above is derived from
   * (backend: users/profile-completion.ts). */
  profileCompletionBreakdown?: ProfileCompletionItem[];
  createdAt: string;
  updatedAt: string;
}

export type ProfileCompletionField =
  | 'name' | 'avatar' | 'country' | 'state' | 'city' | 'bio' | 'phone' | 'email';

export interface ProfileCompletionItem {
  field: ProfileCompletionField;
  complete: boolean;
}

export interface UserDetail extends User {
  /** Last authenticated request (ISO), or null if never recorded. Admin detail only. */
  lastActiveAt?: string | null;
  activity: {
    posts:       number;
    comments:    number;
    communities: number;
  };
}

export interface UserListResponse {
  data:       User[];
  total:      number;
  page:       number;
  limit:      number;
  totalPages: number;
  stats: {
    total:      number;
    active:     number;
    blocked:    number;
    /** Deactivated accounts; Active + Blocked + Deactivated = Total. */
    deactivated: number;
    trusted:    number;
    adminCount: number;
  };
}

export interface AuditLog {
  id:         string;
  action:     string;
  resource:   string | null;
  resourceId: string | null;
  metadata:   Record<string, unknown> | null;
  createdAt:  string;
  ipAddress:  string | null;
  userAgent:  string | null;
  actor: {
    id:          string;
    displayName: string;
    userName:    string;
    avatar:      string | null;
    role?:       string | null;
  } | null;
}

export interface AuditLogResponse {
  data:       AuditLog[];
  total:      number;
  page:       number;
  limit:      number;
  totalPages: number;
}

// Kept in sync with NotificationType in backend/src/modules/notifications/notifications.service.ts
export type NotificationType =
  | 'POST_APPROVED' | 'POST_REJECTED' | 'POST_PENDING'
  | 'NEW_COMMENT' | 'NEW_LIKE' | 'COMMUNITY_POST'
  | 'USER_BLOCKED' | 'USER_UNBLOCKED' | 'TRUST_GRANTED'
  | 'EVENT_CREATED' | 'JOB_POSTED'
  | 'COMMUNITY_PENDING' | 'COMMUNITY_APPROVED' | 'COMMUNITY_REJECTED'
  | 'BUSINESS_PENDING' | 'BUSINESS_APPROVED' | 'BUSINESS_REJECTED'
  | 'JOB_PENDING' | 'JOB_APPROVED' | 'JOB_REJECTED' | 'JOB_INTEREST'
  | 'EVENT_PENDING' | 'EVENT_APPROVED' | 'EVENT_REJECTED'
  | 'POST_NEEDS_INFO' | 'COMMUNITY_NEEDS_INFO' | 'BUSINESS_NEEDS_INFO' | 'JOB_NEEDS_INFO' | 'EVENT_NEEDS_INFO'
  // Phase 2: account/moderation transparency
  | 'TRUST_REVOKED' | 'ACCOUNT_DEACTIVATED' | 'PASSWORD_RESET_BY_ADMIN'
  | 'POST_REMOVED' | 'COMMUNITY_REMOVED' | 'BUSINESS_REMOVED' | 'EVENT_REMOVED' | 'JOB_REMOVED'
  // Phase 3: engagement
  | 'COMMUNITY_MEMBER_JOINED'
  // Phase 4
  | 'WELCOME'
  // Student Connect & Mentor
  | 'STUDENT_CONNECTION_REQUEST' | 'STUDENT_CONNECTION_ACCEPTED'
  | 'STUDENT_VERIFICATION_APPROVED' | 'STUDENT_VERIFICATION_REJECTED' | 'STUDENT_CHAT_MESSAGE'
  | 'STUDENT_MENTOR_APPROVED' | 'STUDENT_MENTOR_REJECTED'
  // One-to-one chat
  | 'CHAT_MESSAGE'
  // Community group chat: someone @mentioned you
  | 'COMMUNITY_CHAT_MENTION';

export const ALL_NOTIFICATION_TYPES: NotificationType[] = [
  'POST_APPROVED', 'POST_REJECTED', 'POST_PENDING',
  'NEW_COMMENT', 'NEW_LIKE', 'COMMUNITY_POST',
  'USER_BLOCKED', 'USER_UNBLOCKED', 'TRUST_GRANTED',
  'EVENT_CREATED', 'JOB_POSTED',
  'COMMUNITY_PENDING', 'COMMUNITY_APPROVED', 'COMMUNITY_REJECTED',
  'BUSINESS_PENDING', 'BUSINESS_APPROVED', 'BUSINESS_REJECTED',
  'JOB_PENDING', 'JOB_APPROVED', 'JOB_REJECTED', 'JOB_INTEREST',
  'EVENT_PENDING', 'EVENT_APPROVED', 'EVENT_REJECTED',
  'POST_NEEDS_INFO', 'COMMUNITY_NEEDS_INFO', 'BUSINESS_NEEDS_INFO', 'JOB_NEEDS_INFO', 'EVENT_NEEDS_INFO',
  'TRUST_REVOKED', 'ACCOUNT_DEACTIVATED', 'PASSWORD_RESET_BY_ADMIN',
  'POST_REMOVED', 'COMMUNITY_REMOVED', 'BUSINESS_REMOVED', 'EVENT_REMOVED', 'JOB_REMOVED',
  'COMMUNITY_MEMBER_JOINED', 'WELCOME',
  'STUDENT_CONNECTION_REQUEST', 'STUDENT_CONNECTION_ACCEPTED',
  'STUDENT_VERIFICATION_APPROVED', 'STUDENT_VERIFICATION_REJECTED', 'STUDENT_CHAT_MESSAGE',
  'STUDENT_MENTOR_APPROVED', 'STUDENT_MENTOR_REJECTED',
  'CHAT_MESSAGE', 'COMMUNITY_CHAT_MENTION',
];

export interface NotificationPreferences {
  mutedTypes: NotificationType[];
  emailDigestEnabled: boolean;
}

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

export type PostType = 'GENERAL' | 'HELP' | 'EMERGENCY' | 'ENQUIRY';
export type PostStatus = 'PENDING' | 'APPROVED' | 'REJECTED' | 'NEEDS_INFO';

export interface Post {
  id: string;
  content: string;
  images: string[];
  /** Mutually exclusive with `images` — a post carries one or the other. */
  video?: string | null;
  type: PostType;
  status: PostStatus;
  rejectionReason?: string | null;
  communityId: string;
  userId: string;
  community?: Community;
  user?: User;
  comments?: Comment[];
  likes?: Like[];
  _count?: {
    comments: number;
    likes: number;
  };
  isLiked?: boolean;
  isSaved?: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface Comment {
  id: string;
  content: string;
  postId: string;
  userId: string;
  user?: User;
  createdAt: string;
  updatedAt: string;
}

export interface Like {
  id: string;
  postId: string;
  userId: string;
  user?: User;
  createdAt: string;
}

export interface BusinessCategory {
  id: string;
  name: string;
  icon?: string;
  description?: string;
  /** Deprioritised categories (e.g. "Bar") are excluded from the Add/Edit
   * Business form's picker but still shown — and manageable — in Admin's
   * category list, since an existing business may still reference one. */
  isActive?: boolean;
  /** Lower sorts first — respected wherever categories are listed or filtered. */
  displayOrder?: number;
  /** Admin-flagged: businesses in this category are prioritised and
   * highlighted on the Admin Approval page's Business tab. */
  isCritical?: boolean;
  _count?: {
    businesses: number;
  };
  createdAt: string;
}

/** Mirrors BusinessCategory — the same admin-manageable, soft-disable
 * category pattern, applied to Events. `name` (not `id`) is what an event's
 * `eventCategory` field stores, so category selection/matching is by name. */
export interface EventCategory {
  id: string;
  name: string;
  icon?: string;
  description?: string;
  /** Disabled categories are excluded from the Add/Edit Event form's picker
   * but still shown — and manageable — in Admin's category list, since an
   * existing event may still reference one. */
  isActive?: boolean;
  /** Lower sorts first — respected wherever categories are listed or filtered. */
  displayOrder?: number;
  _count?: {
    events: number;
  };
  createdAt: string;
}

/** Who a listing is visible to — used by Business, Jobs, and Events. */
export type VisibilityType = 'COUNTRY' | 'WORLDWIDE';

export type OpeningDayKey = 'MON' | 'TUE' | 'WED' | 'THU' | 'FRI' | 'SAT' | 'SUN';

export interface OpeningHoursDay {
  /** 24h `HH:mm`. */
  open: string;
  /** 24h `HH:mm`. May be earlier than `open` for an overnight range. */
  close: string;
  /** Display-only — a 24-hour day still stores a real 00:00–23:59 range. */
  is24h?: boolean;
}

/**
 * Structured opening hours (`businesses.opening_hours_json`).
 *
 * `SAME` — one shared range applied to every selected day.
 * `PER_DAY` — each selected day carries its own range.
 *
 * The legacy `openingHours`/`openingDays` strings on `Business` are derived
 * from this by the backend and kept in sync; they remain the fallback for
 * businesses created before this field existed.
 */
export interface OpeningHoursJson {
  mode: 'SAME' | 'PER_DAY';
  days: Partial<Record<OpeningDayKey, OpeningHoursDay>>;
}

export interface Business {
  id: string;
  name: string;
  description?: string;
  /** Gallery Photos. */
  images: string[];
  /** Menu Card Images. */
  menuImages?: string[];
  /** Business Card Images. */
  cardImages?: string[];
  address?: string;
  pincode?: string;
  country: string;
  location?: string;
  city?: string;
  state?: string;
  latitude?: number;
  longitude?: number;
  phone?: string;
  email?: string;
  website?: string;
  whatsapp?: string;
  mapsLink?: string;
  openingHours?: string;
  openingDays?: string;
  openingHoursJson?: OpeningHoursJson | null;
  visibilityType?: VisibilityType;
  logo?: string;
  categoryId: string;
  userId: string;
  category?: BusinessCategory;
  user?: User;
  isActive: boolean;
  status: ApprovalStatus;
  rejectionReason?: string | null;
  createdAt: string;
  updatedAt: string;
  isSaved?: boolean;
  // Country-aware address hierarchy — additive alongside the free-text
  // country/state/city/pincode above (kept for backward compatibility with
  // records saved before this existed). `stateId` is whichever division
  // level was ultimately selected; `stateChain` (findOne only) is its
  // parent chain, top-level → leaf, for resurrecting the edit cascade by id.
  countryId?: number | null;
  stateId?: number | null;
  cityId?: number | null;
  countryName?: string | null;
  stateName?: string | null;
  cityName?: string | null;
  stateChain?: Division[];
}

export interface Event {
  id: string;
  title: string;
  description?: string;
  images: string[];
  eventEndTime?: string;
  eventCategory?: string;
  timezone?: string;
  eventMode?: 'Offline' | 'Online' | 'Hybrid';
  locationLink?: string;
  eventDate: string;
  eventTime?: string;
  address?: string;
  pincode?: string;
  location?: string;
  country: string;
  countryId?: number | null;
  stateId?: number | null;
  cityId?: number | null;
  visibilityType?: VisibilityType;
  /** Optional registration/booking link — the Event Details page shows it plus a QR code generated client-side from this same value. */
  bookingUrl?: string | null;
  userId: string;
  user?: User;
  isActive: boolean;
  status: ApprovalStatus;
  rejectionReason?: string | null;
  createdAt: string;
  updatedAt: string;
  isSaved?: boolean;
}

export interface Job {
  id: string;
  title: string;
  // ── Legacy fields (kept for backward compatibility) ──────────
  specification?: string;
  description?: string;
  images: string[];
  location?: string;
  pincode?: string;
  country: string;
  contactInfo?: string;
  salary?: string;
  jobType?: string;
  timing?: string;
  userId: string;
  user?: User;
  isActive: boolean;
  status: ApprovalStatus;
  rejectionReason?: string | null;
  createdAt: string;
  updatedAt: string;
  isSaved?: boolean;
  isInterested?: boolean;

  // ── Company ──────────────────────────────────────────────────
  companyName?: string;
  companyLogo?: string;
  companyWebsite?: string;

  // ── Location ─────────────────────────────────────────────────
  city?: string;
  state?: string;
  whatsapp?: string;
  mapsLink?: string;
  openingDays?: string;
  fullAddress?: string;
  isRemote?: boolean;
  workMode?: 'Remote' | 'Hybrid' | 'On-site';
  countryId?: number;
  stateId?: number;
  cityId?: number;
  countryName?: string;
  stateName?: string;
  cityName?: string;
  /** Who this job is listed for. `COUNTRY` is the default on create. */
  visibilityType?: VisibilityType;

  // ── Role details ─────────────────────────────────────────────
  expMin?: number;
  expMax?: number;
  education?: string;
  openings?: number;
  shiftType?: string;
  /** Kept separate from Employment Type — relevant to the Tamil diaspora
   * job audience without corrupting existing jobType values. */
  visaSponsorship?: 'Available' | 'Not Available' | 'Not Specified';
  referralAvailable?: boolean;
  /** Optional closing date — `isExpired`/`isClosingSoon` are computed
   * server-side (see jobs.service.ts computeDeadlineStatus()), so every
   * client sees the same answer rather than doing its own date math. */
  applicationDeadline?: string;
  isExpired?: boolean;
  isClosingSoon?: boolean;

  // ── Structured salary ─────────────────────────────────────────
  salaryMin?: number;
  salaryMax?: number;
  /** 'Negotiable' hides the amount and shows a plain "Negotiable" label. */
  salaryType?: 'Fixed' | 'Hourly' | 'Monthly' | 'Annual' | 'Negotiable' | string;
  salaryCurrency?: string;
  salaryHidden?: boolean;

  // ── Schedule ─────────────────────────────────────────────────
  workStartTime?: string;
  workEndTime?: string;
  workingDays?: string[];

  // ── Structured contact ────────────────────────────────────────
  contactPerson?: string;
  contactEmail?: string;
  contactPhone?: string;
  applicationUrl?: string;

  // ── Skills & unified content ───────────────────────────────────
  skills?: string[];
  // Legacy fields (kept for backward compatibility on old records)
  responsibilities?: string;
  qualifications?: string;
  requirements?: string;
  benefits?: string;
  // Note: description is also declared in the legacy block above — unified field
}

export interface Notification {
  id: string;
  type: NotificationType;
  message: string;
  isRead: boolean;
  /** Repeat-event aggregation count (likes/comments) — see notifications.service.ts create(). */
  count?: number;
  /**
   * Interpolation values for the `notification.<TYPE>` catalog entry, so the
   * text renders in the reader's language. Absent on rows written before the
   * params column existed — those fall back to the stored English `message`.
   */
  params?: Record<string, unknown>;
  relatedEntityId?: string;
  userId: string;
  createdAt: string;
}

export interface AuthResponse {
  accessToken: string;
  refreshToken: string;
  user: User;
}

/** `/auth/google/initiate`: either asks for a username (new account) or carries the session. */
export interface GoogleAuthResponse extends Partial<AuthResponse> {
  needsUsername?: boolean;
  suggestedUsername?: string;
  isNewUser?: boolean;
}

/** `/auth/google/complete` */
export type GoogleCompleteResponse = AuthResponse & { isNewUser?: boolean };

/** `/auth/check-username/:username` */
export interface UsernameCheckResponse {
  exists: boolean;
}

export interface PaginatedResponse<T> {
  data: T[];
  total: number;
  page: number;
  limit: number;
  totalPages: number;
}

export interface DashboardStats {
  // Admin fields
  totalUsers?: number;
  totalCommunities?: number;
  totalPosts?: number;
  pendingPosts?: number;
  totalBusinesses?: number;
  totalEvents?: number;
  totalJobs?: number;
  totalStudents?: number;
  blockedUsers?: number;
  pendingUserVerification?: number;
  pendingBusinessVerification?: number;
  pendingJobApproval?: number;
  pendingCommunityApproval?: number;
  pendingEventApproval?: number;
  activeToday?: number;
  activeWeek?: number;
  activeMonth?: number;
  pendingStudentVerification?: number;
  reportsToReview?: number;
  communityEmergencyRequests?: number;
  recentActivity?: { type: string; message: string; createdAt: string }[];
  newestUsers?: { id: string; displayName: string | null; userName: string | null; createdAt: string }[];
  // User fields (returned by backend for USER role)
  joinedCommunities?: number;
  userPosts?: number;
  userBusinesses?: number;
  userEvents?: number;
  userJobs?: number;
}

export interface ChartData {
  labels:          string[];
  users:           number[];
  communities:     number[];
  posts:           number[];
  eventsUpcoming:  number;
  eventsPast30d:   number;
  businessActive:  number;
  businessTotal:   number;
  jobActive:       number;
  jobTotal:        number;
}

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

// ============================================================
// Student Connect & Mentor (see STUDENT_CONNECT_SPEC.md)
// ============================================================
export type StudentConnectModel = 'CONTACT_SHARING' | 'IN_APP_CHAT';

export interface StudentConnectConfig {
  model: StudentConnectModel;
  chatEnabled: boolean;
  paidMentoringSelectable: boolean;
  /** Category → guidance-area keys. Server-driven so new areas need no redesign. */
  guidanceAreaGroups?: Record<string, string[]>;
}

/** prospective = planning to study abroad (no verification, never a mentor, not listed in discovery). */
export type GraduateStatus = 'prospective' | 'current_student' | 'graduate';
/** none = ordinary student; only `verified` is ever shown as a Verified Student Mentor. */
export type MentorStatus = 'none' | 'pending' | 'verified' | 'rejected' | 'inactive';
export type AvailabilityStatus = 'available' | 'busy' | 'unavailable';
/** How closely a result matches the selected destination/university/course. */
export type MatchLevel = 'course' | 'university' | 'city' | 'country' | 'other';

export type StudyLevel = "Bachelor's" | "Master's" | 'PhD' | 'Diploma';
export type MentoringType = 'free_chat' | 'paid_chat' | 'paid_call';
export type VerificationStatus = 'pending' | 'verified';
export type ReportReason = 'SPAM' | 'FAKE_SCAM' | 'INAPPROPRIATE_CONTENT' | 'HARASSMENT' | 'COPYRIGHT' | 'OTHER';
export type StudentReportReason = ReportReason;

export interface StudentProfile {
  id: string;
  userId: string;
  firstName: string;
  photoUrl?: string | null;
  countryId: number;
  regionId?: number | null;
  cityId?: number | null;
  cityFreeText?: string | null;
  universityId?: number | null;
  universityFreeText?: string | null;
  course: string;
  courseId?: number | null;
  studyLevel: StudyLevel;
  yearOfStudy: string;
  graduateStatus: GraduateStatus;
  languages: string[];
  shortIntro: string;
  previousCountryId?: number | null;
  academicBackground?: string | null;
  areasOfHelp: string[];
  mentorAvailable: boolean;
  mentorStatus: MentorStatus;
  /** Owner / admin views only. */
  mentorRejectionReason?: string | null;
  mentorVerifiedAt?: string | null;
  mentorBio?: string | null;
  guidanceAreas: string[];
  availabilityStatus: AvailabilityStatus | null;
  mentoringType: MentoringType | null;
  consultationPrice?: number | null;
  verificationStatus: VerificationStatus;
  verificationMethod?: string | null;
  lastRejectionReason?: string | null;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
  /** Joined master-data names (present on the owner's view, search results and public profiles). */
  regionName?: string | null;
  cityName?: string | null;
  /** Owner's own view only (GET /student-connect/me). */
  universityName?: string | null;
  countryName?: string | null;
  previousCountryName?: string | null;
  /** Attached proof of student status — metadata only; the file is fetched via
   * StudentConnectService.openVerificationDocument(). Owner/admin views only. */
  verificationDocument?: StudentVerificationDocument | null;
}

export interface StudentVerificationDocument {
  name: string;
  mimeType: string;
}

export interface UploadedVerificationDocument extends StudentVerificationDocument {
  /** Opaque reference sent back on register/update. */
  document: string;
  size: number;
}

/** Search-result / directory shape — adds derived fields the profile row
 * itself doesn't carry (joined display names, viewer-relative state). */
export interface StudentDirectoryEntry extends StudentProfile {
  universityName?: string | null;
  countryName?: string | null;
  /** Null when no destination/university/course was selected. */
  matchLevel?: MatchLevel | null;
  isConnected: boolean;
  isSaved: boolean;
}

/** Public profile view shape — email/phone only ever present under the
 * Contact Sharing model once connected; chatUnlocked only under In-App Chat. */
export interface StudentPublicProfile extends StudentDirectoryEntry {
  email?: string;
  phone?: string;
  chatUnlocked?: boolean;
}

export interface StudentConnectionRequest {
  id: string;
  fromUserId: string;
  toUserId: string;
  message: string;
  /** Guidance-area key the sender wants help with. */
  topic?: string | null;
  status: 'pending' | 'accepted' | 'declined';
  createdAt: string;
  respondedAt?: string | null;
  firstName?: string;
  course?: string;
  photoUrl?: string | null;
  verified?: boolean;
}

export interface StudentConnection {
  id: string;
  userAId: string;
  userBId: string;
  connectedAt: string;
  otherUserId?: string;
  firstName?: string | null;
  course?: string | null;
  photoUrl?: string | null;
  verified?: boolean;
}

/** Public, aggregate-only counts for the Student Connect landing. */
export interface StudentConnectShowcase {
  students: number;
  verified: number;
  mentors: number;
  countries: number;
  universities: number;
  /** Newest students (max 4), initial + photo only — for avatar stacks. */
  recentStudents?: { initial: string; photo: string | null }[];
}

export interface StudentReport {
  id: string;
  status: string;
}

/** One-to-one chat (generic module, /api/chat). */
export interface ChatConversation {
  id: string;
  contextType: string | null;
  otherUser: { id: string; displayName: string | null; avatar: string | null; online?: boolean; lastActiveAt?: string | null; chatAllowed?: boolean };
  lastMessagePreview: string | null;
  lastMessageAt: string | null;
  unreadCount: number;
  /** Push is silenced for this conversation (this user only). */
  muted?: boolean;
  /** Message-request state: PENDING until the recipient accepts (or replies); DECLINED refuses the sender. */
  requestStatus?: 'PENDING' | 'ACCEPTED' | 'DECLINED';
  /** True when this user sent the request (so it is waiting on the other member). */
  requestedByMe?: boolean;
}

/** `image` is public and re-encoded; `video` and `file` are private, streamed through a short-lived tokenised URL. */
export interface ChatAttachment {
  url: string;
  type: 'image' | 'video' | 'file';
  name: string | null;
  size?: number | null;
  mime?: string | null;
  /** Preview frame of a video as a data URI (only when the server could extract one). */
  thumbnail?: string | null;
}

export interface ChatMessage {
  id: string;
  conversationId: string;
  senderId: string;
  text: string;
  createdAt: string;
  deliveredAt: string | null;
  readAt: string | null;
  editedAt?: string | null;
  deletedAt?: string | null;
  clientId?: string | null;
  attachment?: ChatAttachment | null;
  /** A reel sent from its Share menu. `available` is false once it is no longer public. */
  sharedReel?: SharedReelCard | null;
  /** Set when this message was created by forwarding another one; no sender/conversation attribution is exposed. */
  forwardedFrom?: { id: string } | null;
}

export interface SharedReelCard {
  id: string;
  available: boolean;
  caption?: string | null;
  coverUrl?: string | null;
  durationMs?: number | null;
  aspectRatio?: number | null;
  user?: { id: string; userName: string | null; displayName: string | null; avatar: string | null };
}

/** One message of a community's group chat (`/api/community-chat`). */
export interface CommunityChatMessage {
  id: string;
  communityId: string;
  senderId: string;
  sender: { id: string; displayName: string | null; avatar: string | null };
  text: string;
  createdAt: string;
  replyToId?: string | null;
  /** Snippet of the message this one answers (blank text once that message was deleted). */
  replyTo?: { id: string; senderId: string; senderName: string | null; text: string; attachmentType: string | null; deleted: boolean } | null;
  mentionIds: string[];
  /** The @mentioned members with their names, for highlighting. */
  mentions?: Array<{ id: string; displayName: string | null }>;
  attachment?: ChatAttachment | null;
  sharedReel?: SharedReelCard | null;
  editedAt?: string | null;
  deletedAt?: string | null;
  /** Removed by the community owner/an admin rather than the sender. */
  deletedByModerator?: boolean;
  /** How many other members have read up to this message (only filled for the viewer's own messages). */
  seenCount: number;
  clientId?: string | null;
}

/** GET /community-chat/communities/:id/state: drives the Chat tab. */
export interface CommunityChatState {
  available: boolean;
  reason: 'NOT_AVAILABLE' | 'NOT_MEMBER' | 'BANNED' | 'DISABLED' | null;
  chatEnabled: boolean;
  isModerator: boolean;
  muted: boolean;
  unread: number;
  mentions: number;
}

export interface CommunityChatMentionable { id: string; displayName: string | null; userName: string; avatar: string | null }
export interface CommunityChatSeen { id: string; displayName: string | null; avatar: string | null; seenAt: string }

/** One row of GET /users/members/suggestions. */
export interface MemberSuggestion extends Pick<MemberPreview, 'id' | 'displayName' | 'userName' | 'avatar' | 'occupation'> {
  sharedCommunities: number;
  online: boolean;
}

/** Admin moderation view of a Student Connect conversation. */
export interface StudentChatMessage {
  id: string;
  threadId: string;
  senderUserId: string;
  text: string;
  createdAt: string;
  readAt?: string | null;
}

// ── Admin — Student Verification (Approval page tab) ──
export interface StudentVerificationQueueRow extends StudentProfile {
  /** NEEDS_INFO = admin requested more info; waiting on the student. */
  status: 'PENDING' | 'NEEDS_INFO';
  /** Which queue the row came from: profile verification or a mentor application. */
  queueType?: 'student' | 'mentor';
  user: { id: string; userName?: string; displayName?: string; avatar?: string | null };
  displayName: string;
  avatar: string | null;
  email?: string | null;
  universityName: string | null;
  countryName: string | null;
  previousCountryName?: string | null;
  regionName?: string | null;
  cityName?: string | null;
}

// ── Admin — Student Module ──
export type AdminStudentStatus = 'verified' | 'pending' | 'needs_info' | 'prospective';

export interface AdminStudentStats {
  total: number;
  verified: number;
  pending: number;
  needsInfo: number;
  inactive: number;
  mentors: number;
  connections: number;
  pendingRequests: number;
  openReports: number;
  chatThreads: number | null;
  pendingMentors: number;
  chatEnabled: boolean;
  topCountries: { name: string; count: number }[];
  studyLevels: { name: string; count: number }[];
}

export interface AdminStudentRow extends StudentProfile {
  status: AdminStudentStatus;
  displayName: string | null;
  userName: string | null;
  email: string | null;
  avatar: string | null;
  universityName: string | null;
  countryName: string | null;
}

export interface AdminStudentDetail extends AdminStudentRow {
  previousCountryName: string | null;
  regionName: string | null;
  cityName: string | null;
  connectionsCount: number;
  reportsReceivedCount: number;
  reportsFiledCount: number;
}

export type StudentReportStatus = 'open' | 'reviewed' | 'dismissed';

export interface AdminStudentReport {
  id: string;
  reason: StudentReportReason;
  status: StudentReportStatus;
  createdAt: string;
  resolvedAt: string | null;
  resolvedByName: string | null;
  adminNote: string | null;
  messageId: string | null;
  messageThreadId: string | null;
  messagePreview: string | null;
  reporter: { id: string; displayName: string | null; userName: string | null; avatar: string | null };
  target: {
    id: string; displayName: string | null; userName: string | null; avatar: string | null;
    firstName: string | null; isActive: boolean | null;
  };
}

export interface AdminUniversity {
  id: number;
  name: string;
  countryId: number;
  countryName: string | null;
  regionId: number | null;
  regionName: string | null;
  cityId: number | null;
  cityName: string | null;
  studentCount: number;
  courseCount: number;
}

export interface AdminUniversityCourse {
  id: number;
  courseId: number;
  courseName: string;
  studyLevel: StudyLevel | null;
}

export interface AdminCourse {
  id: number;
  name: string;
  studentCount: number;
}

export type ReportTargetType = 'USER' | 'POST' | 'BUSINESS' | 'JOB' | 'COMMUNITY' | 'EVENT' | 'REEL' | 'REEL_COMMENT' | 'CHAT_MESSAGE' | 'COMMUNITY_CHAT_MESSAGE';
export type ReportStatus = 'PENDING' | 'REVIEWED' | 'DISMISSED';

export interface Report {
  id: string;
  targetType: ReportTargetType;
  targetId: string;
  targetLabel: string | null;
  reason: ReportReason;
  details: string | null;
  status: ReportStatus;
  createdAt: string;
  resolvedAt: string | null;
  resolvedByName: string | null;
  adminNote: string | null;
  reporter: { id: string; displayName: string | null; userName: string | null };
}

/** GET /api/users/blocks — a member the signed-in user has blocked. */
export interface BlockedMember {
  id: string;
  userName: string;
  displayName: string;
  avatar: string | null;
  blockedAt: string;
}

// ---------------------------------------------------------------------------
// Reels — short vertical videos (backend: /api/reels)
// ---------------------------------------------------------------------------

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
