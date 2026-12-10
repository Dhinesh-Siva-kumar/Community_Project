import type { ApprovalStatus } from './community.models';
import type { Division, User } from './user.models';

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
