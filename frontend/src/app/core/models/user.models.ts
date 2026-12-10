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
  heard_about?: string;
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
  /** Registration answer (code) to "How did you hear about Tamilya"; admin views only. */
  heardAbout?: string | null;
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
